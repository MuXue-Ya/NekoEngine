package ui.md3;

import flixel.FlxG;
import flixel.FlxState;
import flixel.FlxSprite;
import flixel.text.FlxText;
import backend.ClientPrefs;
import backend.Paths;

/**
 * 引擎菜单页统一版式组件。
 * 全引擎的菜单/子菜单共用同一套页头、按钮、提示与氛围层:
 *   - 页标题: 左上角 (36,14) 26px + 主色短强调线
 *   - 图标按钮: 右上角 44px 圆形, 间距 20, 靠右 36
 *   - 底部提示: 居中 14px (仅内容区放得下的页面)
 *   - 背景: 菜单背景图 + 暗罩(毛玻璃开关联动); 子状态只用暗罩+氛围层
 * 目的: 暂停/玩法调整/设置/选曲/主菜单的标题、按钮、字号、间距一致。
 */
class MD3Page
{
	/** 页面左右边距 */
	public static inline var MARGIN:Float = 36;
	/** 页标题 */
	public static inline var TITLE_X:Float = 36;
	public static inline var TITLE_Y:Float = 14;
	public static inline var TITLE_SIZE:Int = 26;
	/** 标题下主色强调线 */
	public static inline var LINE_W:Float = 30;
	public static inline var LINE_H:Float = 3;
	/** 右上角圆形图标按钮 */
	public static inline var BTN:Float = 44;
	public static inline var BTN_TOP:Float = 18;
	public static inline var BTN_GAP:Float = 20;
	/** 底部操作提示 */
	public static inline var HINT_SIZE:Int = 14;

	/** 页标题 + 主色强调线; 返回新建的标题文字(用于定位角标) */
	public static function title(parent:FlxState, text:String, ?x:Float, ?y:Float, ?size:Int):FlxText
	{
		var tx:Float = (x == null) ? TITLE_X : x;
		var ty:Float = (y == null) ? TITLE_Y : y;
		var ts:Int = (size == null) ? TITLE_SIZE : size;

		var t:FlxText = new FlxText(tx, ty, 0, text, ts);
		t.setFormat(Paths.font('vcr.ttf'), ts, MD3Theme.onSurface);
		parent.add(t);

		var line:FlxSprite = new FlxSprite(tx + 1, ty + ts + 8);
		line.pixels = MD3Rounded.createBitmap(Std.int(LINE_W), Std.int(LINE_H), 1);
		line.color = MD3Theme.primary;
		line.alpha = 0.8;
		parent.add(line);
		return t;
	}

	/** 底部操作提示(居中, 内容区放得下的页面才用) */
	public static function hint(parent:FlxState, text:String, ?y:Float):FlxText
	{
		var hy:Float = (y == null) ? FlxG.height - 40 : y;
		var t:FlxText = new FlxText(0, hy, FlxG.width, text, HINT_SIZE);
		t.setFormat(Paths.font('vcr.ttf'), HINT_SIZE, MD3Theme.onSurfaceVariant, flixel.text.FlxTextAlign.CENTER);
		parent.add(t);
		return t;
	}

	/**
	 * 圆形图标按钮: 底卡 + 自绘图标(居中)。
	 * 返回底卡精灵作为点击判定目标; 需要整体淡出时同时改 bg 与 icon 的 alpha。
	 */
	public static function button(parent:FlxState, x:Float, y:Float, icon:openfl.display.BitmapData, ?size:Float, ?bgColor:Int, ?iconColor:Int):{bg:FlxSprite, icon:FlxSprite}
	{
		var s:Float = (size == null) ? BTN : size;

		var circle:FlxSprite = new FlxSprite(x, y);
		circle.pixels = FrostPanel.skin(s, s, s / 2);
		circle.color = (bgColor == null) ? MD3Theme.surfaceContainerHigh : bgColor;
		parent.add(circle);

		var ic:FlxSprite = new FlxSprite(x + (s - icon.width) / 2, y + (s - icon.height) / 2);
		ic.pixels = icon;
		ic.color = (iconColor == null) ? MD3Theme.onSurface : iconColor;
		parent.add(ic);

		return {bg: circle, icon: ic};
	}

	/** 右上角返回按钮 */
	public static function backButton(parent:FlxState):{bg:FlxSprite, icon:FlxSprite}
	{
		return button(parent, FlxG.width - MARGIN - BTN, BTN_TOP, MD3Rounded.createBackArrow(28, 3));
	}

	/** 菜单背景图 + 暗罩(毛玻璃开启时更透, 让背景透出来) */
	public static function backdrop(parent:FlxState, ?shadeAlpha:Float):Void
	{
		var bgPath = Paths.menuBackground();
		var bg:FlxSprite = new FlxSprite(-80).loadGraphic(bgPath != null ? bgPath : Paths.image('menuBG'));
		bg.antialiasing = ClientPrefs.data.antialiasing;
		Paths.fitBackground(bg);
		bg.scrollFactor.set();
		parent.add(bg);

		var shade:FlxSprite = new FlxSprite().makeGraphic(1, 1, MD3Theme.surface);
		shade.scale.set(FlxG.width + 10, FlxG.height + 10);
		shade.updateHitbox();
		shade.screenCenter();
		shade.scrollFactor.set();
		shade.alpha = FrostPanel.shadeAlpha(shadeAlpha == null ? 0.78 : shadeAlpha);
		parent.add(shade);
	}

	/**
	 * 氛围层: 顶部主色辉光 + 底部压暗。
	 * 渲染优化: 两张渐变先合成一张 8px 宽竖条, 再横向拉伸 —— 全屏混合从两次减到一次。
	 */
	public static function ambient(parent:FlxState):Void
	{
		var h:Int = Std.int(FlxG.height);
		var topH:Int = Std.int(FlxG.height * 0.55);
		var botH:Int = Std.int(FlxG.height * 0.4) + 1;

		var bd = new openfl.display.BitmapData(8, h, true, 0x00000000);
		bd.draw(MD3Rounded.createVerticalGradient(8, topH, MD3Theme.primary, 0.12, 0.0));
		var bot = MD3Rounded.createVerticalGradient(8, botH, 0x000000, 0.0, 0.22);
		bd.draw(bot, new openfl.geom.Matrix(1, 0, 0, 1, 0, FlxG.height * 0.6));

		var layer:FlxSprite = new FlxSprite(0, 0);
		layer.pixels = bd;
		layer.origin.set(0, 0);
		layer.scale.x = FlxG.width / 8.0;
		layer.scrollFactor.set();
		parent.add(layer);
	}
}
