package states;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxBasic;
import flixel.group.FlxSpriteGroup;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.math.FlxMath;
import backend.ClientPrefs;
import backend.NekoChat;
import ui.md3.MD3Rounded;
import ui.md3.MD3Theme;
import ui.md3.FrostPanel;
import flixel.addons.ui.FlxInputText;

/**
 * AI 聊天页(毛玻璃):
 *   顶部: 标题 + 清空按钮 + 返回
 *   中部: 气泡列表(可滚动, 用户右紫/AI左灰), 思考中显示"…"
 *   底部: 输入框(FlxInputText 原生软键盘) + 发送按钮
 * 请求经 NekoChat 走后台线程, 回调回到 update 主线程处理(mainThread)。
 */
class ChatState extends MusicBeatState
{
	inline static var BUBBLE_W:Float = 560;
	inline static var PAD:Float = 24;
	inline static var INPUT_H:Float = 56;

	var listGroup:FlxSpriteGroup;
	var bubbleSprites:Array<FlxSprite> = [];
	var bubbleTexts:Array<FlxText> = [];

	var inputBox:FlxInputText;
	var sendBtn:FlxSprite;
	var sendLabel:FlxText;
	var statusText:FlxText;
	var listY:Float = 96;
	var listBottom:Float = 0;

	override function create():Void
	{
		#if DISCORD_ALLOWED
		DiscordClient.changePresence("AI Chat", null);
		#end

		// 背景(与主菜单一致, 自定义背景优先)
		var bgG = Paths.menuBackground();
		var bg:FlxSprite = new FlxSprite(-80).loadGraphic(bgG != null ? bgG : Paths.image('menuBG'));
		bg.antialiasing = ClientPrefs.data.antialiasing;
		bg.setGraphicSize(Std.int(bg.width * 1.175));
		bg.updateHitbox();
		bg.screenCenter();
		bg.scrollFactor.set();
		add(bg);
		var shade:FlxSprite = new FlxSprite().makeGraphic(1, 1, MD3Theme.surface);
		shade.scale.set(FlxG.width + 10, FlxG.height + 10);
		shade.updateHitbox();
		shade.screenCenter();
		shade.scrollFactor.set();
		shade.alpha = FrostPanel.shadeAlpha(0.65);
		add(shade);

		// 顶部标题 + 返回
		var title:FlxText = new FlxText(PAD, 18, 0, 'AI 聊天', 26);
		title.setFormat(Paths.font('vcr.ttf'), 26, MD3Theme.onSurface);
		add(title);

		var backBtn:FlxSprite = new FlxSprite(FlxG.width - 36 - 44, 14);
		backBtn.pixels = FrostPanel.skin(44, 44, 22);
		backBtn.color = MD3Theme.surfaceContainerHigh;
		add(backBtn);
		var backIcon:FlxSprite = new FlxSprite(backBtn.x + 10, backBtn.y + 10);
		backIcon.pixels = MD3Rounded.createBackArrow(24, 3);
		backIcon.color = MD3Theme.onSurface;
		add(backIcon);
		#if mobile
		touchables.push({spr: backBtn, act: goBack});
		#end

		// 清空会话按钮(标题旁)
		var clearBtn:FlxText = new FlxText(FlxG.width - 36 - 44 - 130, 24, 120, '清空会话', 18);
		clearBtn.setFormat(Paths.font('vcr.ttf'), 18, MD3Theme.primary, RIGHT);
		add(clearBtn);
		#if mobile
		touchables.push({spr: clearBtn, act: function():Void { NekoChat.clear(); rebuildBubbles(); }});
		#end

		listBottom = FlxG.height - INPUT_H - 18;

		// 气泡容器
		listGroup = new FlxSpriteGroup();
		add(listGroup);

		// 状态行(输入框上方)
		statusText = new FlxText(PAD, listBottom - 30, FlxG.width - PAD * 2, '', 15);
		statusText.setFormat(Paths.font('vcr.ttf'), 15, MD3Theme.onSurfaceVariant);
		add(statusText);

		// 输入框
		inputBox = new FlxInputText(Std.int(PAD), Std.int(FlxG.height - INPUT_H - 8), Std.int(FlxG.width - PAD * 2 - 96), '', 18);
		inputBox.setFormat(Paths.font('vcr.ttf'), 18, FlxColor.WHITE, LEFT, OUTLINE_FAST, FlxColor.BLACK);
		inputBox.backgroundColor = 0xCC211F26;
		inputBox.borderColor = 0x55FFFFFF;
		inputBox.fieldBorderColor = MD3Theme.primary;
		inputBox.fieldBorderThickness = 2;
		inputBox.background = true;
		inputBox.maxLength = 500;
		inputBox.antialiasing = true;
		add(inputBox);

		// 发送按钮
		sendBtn = new FlxSprite(FlxG.width - PAD - 72, FlxG.height - INPUT_H - 4);
		sendBtn.pixels = MD3Rounded.createBitmap(72, 48, 24);
		sendBtn.color = MD3Theme.primary;
		add(sendBtn);
		sendLabel = new FlxText(sendBtn.x, sendBtn.y + 12, 72, '发送', 20);
		sendLabel.setFormat(Paths.font('vcr.ttf'), 20, MD3Theme.onPrimary, CENTER);
		add(sendLabel);
		#if mobile
		touchables.push({spr: sendBtn, act: doSend});
		#end

		rebuildBubbles();
		super.create();
	}

	/** 简单触控目标 */
	var touchables:Array<{spr:FlxBasic, act:Void->Void}> = [];

	function goBack():Void
	{
		FlxG.sound.play(Paths.sound('cancelMenu'));
		MusicBeatState.switchState(new MainMenuState());
	}

	function doSend():Void
	{
		var text:String = inputBox.text;
		if (text == null || text.trim().length == 0 || NekoChat.busy) return;
		FlxG.sound.play(Paths.sound('scrollMenu'), 0.5);
		inputBox.text = '';
		NekoChat.push('user', text.trim());
		rebuildBubbles();
		scrollToBottom();
		statusText.text = '思考中…';
		NekoChat.send(
			function(reply:String):Void
			{
				NekoChat.push('assistant', reply);
				new flixel.util.FlxTimer().start(0.01, function(t:flixel.util.FlxTimer) refreshAfterReply());
			},
			function(err:String):Void
			{
				new flixel.util.FlxTimer().start(0.01, function(t:flixel.util.FlxTimer)
				{
					statusText.text = err;
					FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
				});
			}
		);
	}

	function refreshAfterReply():Void
	{
		statusText.text = '';
		rebuildBubbles();
		scrollToBottom();
	}

	function scrollToBottom():Void
	{
		var contentH:Float = lastBubbleBottom();
		var viewH:Float = listBottom - listY;
		if (contentH > viewH) listGroup.y = viewH - contentH;
	}

	/** 全量重建气泡列表(消息不多, 简单可靠) */
	function rebuildBubbles():Void
	{
		for (s in bubbleSprites) s.destroy();
		for (t in bubbleTexts) t.destroy();
		listGroup.clear();
		listGroup.y = 0;
		bubbleSprites.resize(0);
		bubbleTexts.resize(0);

		var y:Float = listY;
		for (m in NekoChat.history)
		{
			if (m.role == 'system') continue;
			var mine:Bool = (m.role == 'user');
			var t:FlxText = new FlxText(0, 0, BUBBLE_W - 32, m.content, 18);
			t.setFormat(Paths.font('vcr.ttf'), 18, mine ? MD3Theme.onPrimaryContainer : MD3Theme.onSurface, LEFT, OUTLINE_FAST, FlxColor.BLACK);
			var h:Float = Math.max(44, t.height + 22);
			t.fieldWidth = BUBBLE_W - 32;

			var card:FlxSprite = new FlxSprite(0, y);
			card.pixels = FrostPanel.skin(BUBBLE_W, h, 16);
			card.color = mine ? MD3Theme.primaryContainer : MD3Theme.surfaceContainer;
			card.alpha = FrostPanel.cardAlpha(1.0);

			var bx:Float = mine ? (FlxG.width - PAD - BUBBLE_W) : PAD;
			card.setPosition(bx, y);
			t.setPosition(bx + 16, y + 11);
			listGroup.add(card);
			listGroup.add(t);
			bubbleSprites.push(card);
			bubbleTexts.push(t);

			y += h + 12;
		}
		if (NekoChat.history.length == 0)
		{
			var hint:FlxText = new FlxText(0, listY + 60, FlxG.width, '和猫娘聊聊吧喵～\n(先到 设置 → AI 填 API 地址和密钥)', 18);
			hint.setFormat(Paths.font('vcr.ttf'), 18, MD3Theme.onSurfaceVariant, CENTER);
			listGroup.add(hint);
			bubbleTexts.push(hint);
		}
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);

		// 触控按钮
		#if mobile
		for (item in touchables)
		{
			var spr:FlxSprite = Std.isOfType(item.spr, FlxSprite) ? cast(item.spr, FlxSprite) : null;
			var txt:FlxText = Std.isOfType(item.spr, FlxText) ? cast(item.spr, FlxText) : null;
			if (spr == null && txt == null) continue;
			var x:Float = spr != null ? spr.x : txt.x;
			var y:Float = spr != null ? spr.y : txt.y;
			var w:Float = spr != null ? spr.width : txt.width;
			var h:Float = spr != null ? spr.height : txt.height;
			for (touch in FlxG.touches.list)
			{
				if (touch.justReleased
					&& touch.x >= x - 8 && touch.x <= x + w + 8
					&& touch.y >= y - 8 && touch.y <= y + h + 8)
					item.act();
			}
		}
		#end

		// 键盘: ESC 返回, ENTER 发送
		if (controls.BACK && !inputBox.hasFocus) goBack();
		#if desktop
		if (FlxG.keys.justPressed.ENTER) doSend();
		#end

		// 气泡列表滚动(滚轮/拖动)
		#if mobile
		for (touch in FlxG.touches.list)
			if (touch.justPressed && touch.y < listBottom && touch.y > listY && !inputBox.hasFocus)
				dragBaseY = listGroup.y;
		#end
		var contentH:Float = lastBubbleBottom();
		var viewH:Float = listBottom - listY;
		if (contentH > viewH)
		{
			#if mobile
			for (touch in FlxG.touches.list)
			{
				if (touch.pressed && touch.y < listBottom && touch.y > listY && !inputBox.hasFocus)
				{
					var dy:Float = touch.y - touch.justPressedPosition.y;	// 本指从按下起的位移
					listGroup.y = dragBaseY + dy;
					if (listGroup.y > 0) listGroup.y = 0;
					if (listGroup.y < viewH - contentH) listGroup.y = viewH - contentH;
				}
			}
			#else
			if (FlxG.mouse.wheel != 0)
			{
				listGroup.y += FlxG.mouse.wheel * 24;
				if (listGroup.y > 0) listGroup.y = 0;
				if (listGroup.y < viewH - contentH) listGroup.y = viewH - contentH;
			}
			#end
		}
		else listGroup.y = 0;
	}

	var lastBottom:Float = 0;
	var dragBaseY:Float = 0;

	function lastBubbleBottom():Float
	{
		var max:Float = 0;
		for (s in bubbleSprites)
			if (s.y + s.height > max) max = s.y + s.height;
		return max - listY + 12;
	}
}
