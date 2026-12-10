package debug;

import backend.PerfProbe;
import flixel.FlxG;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.text.TextField;
import openfl.text.TextFormat;
import openfl.system.System;

/**
	引擎信息面板(屏幕空间, 画在游戏画布之外的最上层):
	  标题 / 大号帧数 + 状态点 / 帧数曲线 / 内存 + 曲线 / GC 堆 + 曲线
	设计: 深色半透明圆角卡片 + 极淡描边 + 顶部高光, 曲线改为"面积填充 + 折线"的走势图,
	比原来的柱状图更干净; 数值改变时只重画曲线, 文本 200ms 刷一次, 开销与旧版相当。
**/
class FPSCounter extends Sprite
{
	public var currentFPS(default, null):Int;
	public var memoryMegas(get, never):Float;

	// ===== 尺寸 =====
	static inline var W:Int = 168;			// 卡片宽
	static inline var H:Int = 184;			// 卡片高
	static inline var PAD:Int = 10;			// 内边距
	static inline var GRAPH_W:Int = W - PAD * 2;	// 曲线宽

	// ===== 配色(与 MD3 深色主题一致) =====
	static inline var C_BG:Int = 0x0C0D12;
	static inline var C_BG_A:Float = 0.76;
	static inline var C_LINE:Int = 0xFFFFFF;
	static inline var C_TEXT:Int = 0xE6E0E9;
	static inline var C_DIM:Int = 0x9C99A6;
	static inline var C_GOOD:Int = 0x8CF0A8;
	static inline var C_BAD:Int = 0xFF7A7A;
	static inline var C_MEM:Int = 0x74C7F7;
	static inline var C_GC:Int = 0xFFBE6E;

	// ===== 采样 =====
	static inline var SAMPLE_MS:Float = 150;
	static inline var POINTS:Int = 96;		// 96 × 150ms ≈ 14 秒走势

	// ===== 组件 =====
	var card:Shape;
	var fpsSpark:Shape;
	var memSpark:Shape;
	var gcSpark:Shape;
	var dot:Shape;
	var title:TextField;
	var fpsNum:TextField;
	var fpsUnit:TextField;
	var memLabel:TextField;
	var memVal:TextField;
	var gcLabel:TextField;
	var gcVal:TextField;

	// ===== 数据 =====
	var fpsVals:Array<Float> = [];
	var memVals:Array<Float> = [];
	var gcVals:Array<Float> = [];
	var memMax:Float = 1;
	var gcMax:Float = 1;
	var lastGcMem:Float = 0;
	var sampleAcc:Float = 0;
	var textCooldown:Float = 0;
	var frameCount:Int = 0;		// 本秒已渲染帧数
	var frameAcc:Float = 0;		// 本秒计时(ms)
	var baseColor:Int;

	public function new(x:Float = 10, y:Float = 10, color:Int = 0xFFFFFF)
	{
		super();

		this.x = x #if ios + 50 #end;
		this.y = y;
		baseColor = color;

		currentFPS = 0;
		mouseEnabled = false;
		mouseChildren = false;

		// 背板
		card = new Shape();
		card.graphics.beginFill(C_BG, C_BG_A);
		card.graphics.drawRoundRect(0, 0, W, H, 18, 18);
		card.graphics.endFill();
		// 极淡描边
		card.graphics.lineStyle(1, C_LINE, 0.10);
		card.graphics.drawRoundRect(0.5, 0.5, W - 1, H - 1, 18, 18);
		// 顶部高光(磨砂玻璃上缘)
		card.graphics.lineStyle(1, C_LINE, 0.06);
		card.graphics.moveTo(14, 1.5);
		card.graphics.lineTo(W - 14, 1.5);
		addChild(card);

		// 曲线(先加, 垫在文字下面)
		fpsSpark = newShape(PAD, 64);
		memSpark = newShape(PAD, 116);
		gcSpark = newShape(PAD, 160);

		// 状态点
		dot = new Shape();
		dot.x = W - PAD - 7;
		dot.y = 34;
		addChild(dot);

		// 文字
		title = mkText(11, C_DIM);
		title.text = 'NekoEngine v0.01';
		title.x = PAD;
		title.y = 8;
		addChild(title);

		fpsNum = mkText(30, C_TEXT);
		fpsNum.text = '0';
		fpsNum.x = PAD;
		fpsNum.y = 22;
		addChild(fpsNum);

		fpsUnit = mkText(12, C_DIM);
		fpsUnit.text = 'FPS';
		fpsUnit.x = PAD;
		fpsUnit.y = 44;
		addChild(fpsUnit);

		memLabel = mkText(11, C_DIM);
		memLabel.text = '内存';
		memLabel.x = PAD;
		memLabel.y = 98;
		addChild(memLabel);

		memVal = mkText(12, C_TEXT);
		memVal.text = '-';
		memVal.y = 97;
		addChild(memVal);

		gcLabel = mkText(11, C_DIM);
		gcLabel.text = 'GC 堆';
		gcLabel.x = PAD;
		gcLabel.y = 140;
		addChild(gcLabel);

		gcVal = mkText(12, C_TEXT);
		gcVal.text = '-';
		gcVal.y = 139;
		addChild(gcVal);

		lastGcMem = getGcCurrent();

		#if mobile
		setScale();
		#end
	}

	inline function newShape(px:Float, py:Float):Shape
	{
		var s:Shape = new Shape();
		s.x = px;
		s.y = py;
		addChild(s);
		return s;
	}

	function mkText(size:Float, color:Int):TextField
	{
		var fmt:TextFormat = new TextFormat('_sans', size, color);
		fmt.bold = false;
		var t:TextField = new TextField();
		t.selectable = false;
		t.mouseEnabled = false;
		t.defaultTextFormat = fmt;
		t.autoSize = LEFT;
		t.multiline = false;
		t.text = '';
		return t;
	}

	private override function __enterFrame(deltaTime:Float):Void
	{
		// 隐藏时彻底不干活
		if (!visible) return;

		// 每秒统计一次真实帧数(与原实现同义: 最近一秒内渲染了多少帧)
		frameCount++;
		frameAcc += deltaTime;
		if (frameAcc >= 1000)
		{
			currentFPS = frameCount;
			frameCount = 0;
			frameAcc -= 1000;
		}

		textCooldown += deltaTime;
		if (textCooldown >= 200)
		{
			textCooldown = 0;
			updateTexts();
		}

		sampleAcc += deltaTime;
		while (sampleAcc >= SAMPLE_MS)
		{
			sampleAcc -= SAMPLE_MS;
			sample();
		}

		#if mobile
		setScale();
		#end
	}

	// 采样一次: 帧数 / 内存 / GC 堆, 归一化后进环形数组
	function sample():Void
	{
		var cap:Float = Math.max(FlxG.drawFramerate, 1);
		push(fpsVals, Math.min(1, currentFPS / cap));

		var mem:Float = memoryMegas;
		memMax = Math.max(mem, memMax * 0.9985);
		if (memMax < 1) memMax = 1;
		push(memVals, Math.min(1, mem / memMax));

		var curMem:Float = getGcCurrent();
		var drop:Float = lastGcMem - curMem;
		lastGcMem = curMem;
		if (drop >= 2 * 1024 * 1024) PerfProbe.onGc(drop);	// 堆显著下降 = 发生了一次回收
		gcMax = Math.max(curMem, gcMax * 0.9985);
		if (gcMax < 1) gcMax = 1;
		push(gcVals, Math.min(1, curMem / gcMax));

		var fpsCol:Int = (currentFPS < FlxG.drawFramerate * 0.5) ? C_BAD : C_GOOD;
		drawSpark(fpsSpark, fpsVals, 30, fpsCol);
		drawSpark(memSpark, memVals, 22, C_MEM);
		drawSpark(gcSpark, gcVals, 22, C_GC);
		drawDot(fpsCol);
	}

	inline function push(arr:Array<Float>, v:Float):Void
	{
		arr.push(v);
		if (arr.length > POINTS) arr.shift();
	}

	// 曲线: 面积填充 + 折线, 右侧为最新值
	function drawSpark(s:Shape, vals:Array<Float>, h:Float, col:Int):Void
	{
		s.graphics.clear();
		var n:Int = vals.length;
		if (n < 2) return;

		var step:Float = GRAPH_W / (POINTS - 1);
		var x0:Float = GRAPH_W - (n - 1) * step;

		// 面积
		s.graphics.beginFill(col, 0.18);
		s.graphics.moveTo(x0, h);
		for (i in 0...n)
			s.graphics.lineTo(x0 + i * step, h - vals[i] * (h - 2));
		s.graphics.lineTo(x0 + (n - 1) * step, h);
		s.graphics.lineTo(x0, h);
		s.graphics.endFill();

		// 折线
		s.graphics.lineStyle(1.4, col, 0.95);
		for (i in 0...n)
		{
			var px:Float = x0 + i * step;
			var py:Float = h - vals[i] * (h - 2);
			if (i == 0) s.graphics.moveTo(px, py);
			else s.graphics.lineTo(px, py);
		}
	}

	function drawDot(col:Int):Void
	{
		dot.graphics.clear();
		dot.graphics.beginFill(col, 0.22);
		dot.graphics.drawCircle(3.5, 3.5, 7);	// 外圈微光
		dot.graphics.endFill();
		dot.graphics.beginFill(col, 1);
		dot.graphics.drawCircle(3.5, 3.5, 3.5);
		dot.graphics.endFill();
	}

	public dynamic function updateText():Void
	{
		updateTexts();
	}

	dynamic function updateTexts():Void
	{
		var fpsBad:Bool = currentFPS < FlxG.drawFramerate * 0.5;
		fpsNum.text = '' + currentFPS;
		fpsNum.textColor = fpsBad ? C_BAD : baseColor;
		fpsUnit.textColor = fpsBad ? C_BAD : C_DIM;
		fpsUnit.x = PAD + fpsNum.width + 4;

		memLabel.text = '内存';
		memVal.text = flixel.util.FlxStringUtil.formatBytes(memoryMegas);
		memVal.x = W - PAD - memVal.width;

		gcLabel.text = 'GC 堆';
		gcVal.text = (Math.round(getGcCurrent() / 104857.6) / 10) + ' MB';
		gcVal.x = W - PAD - gcVal.width;
	}

	// GC 当前堆内存(含未回收垃圾); 非 cpp 目标退化为总内存
	inline function getGcCurrent():Float
	{
		#if cpp
		return cpp.vm.Gc.memInfo64(cpp.vm.Gc.MEM_INFO_CURRENT);
		#else
		return memoryMegas;
		#end
	}

	#if mobile
	public inline function setScale(?scale:Float):Void
	{
		if (scale == null)
		{
			var screenW:Float = FlxG.stage.window.width;
			var screenH:Float = FlxG.stage.window.height;
			scale = Math.min(screenW / FlxG.width, screenH / FlxG.height);
		}

		#if android
		var finalScale:Float = (scale > 1) ? scale : 1;
		#else
		var finalScale:Float = (scale < 1 ? scale : 1);
		#end

		scaleX = scaleY = finalScale;
	}
	#end

	inline function get_memoryMegas():Float
		return cast(System.totalMemory, UInt);
}
