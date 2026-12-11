package states;

import backend.WeekData;
import backend.Highscore;
import backend.Song;

import flixel.math.FlxRect;

import substates.GameplayChangersSubstate;
import substates.ResetScoreSubState;

import ui.md3.MD3Page;
import ui.md3.MD3Rounded;
import ui.md3.MD3Theme;
import ui.md3.FrostPanel;
import mobile.backend.utils.TouchMenuUtil;

/**
 * 故事模式 (MD3, 以设置页为准):
 *   左面板 = 周目列表卡片(选中高亮/锁定态/错峰入场)
 *   右面板 = 周目标题 + 曲目列表 + 难度切换 + 本周分数 + 开始按钮
 *   背景/氛围/页头/按钮/行卡片全部走 MD3Page 统一规格。
 */
class StoryMenuState extends MusicBeatState
{
	public static var weekCompleted:Map<String, Bool> = new Map<String, Bool>();

	private static var lastDifficultyName:String = '';
	var curDifficulty:Int = 1;

	private static var curWeek:Int = 0;

	var loadedWeeks:Array<WeekData> = [];

	// ===== 版式常量(与设置页一致) =====
	static inline var PANEL_Y:Float = 92;
	static inline var PANEL_H:Float = 560;
	static inline var LEFT_X:Float = 36;
	static inline var LEFT_W:Float = 520;
	static inline var RIGHT_X:Float = 572;
	static inline var RIGHT_W:Float = 672;
	static inline var ROW_X:Float = 56;
	static inline var ROW_W:Float = 480;
	static inline var ROW_H:Float = 48;
	static inline var ROW_PITCH:Float = 56;
	static inline var ROW_TOP:Float = 136;
	static inline var VISIBLE_ROWS:Int = 8;

	// ===== MD3 元素 =====
	var titleText:FlxText;
	var backBtn:FlxSprite;
	var backIcon:FlxSprite;
	var leftPanel:FlxSprite;
	var rightPanel:FlxSprite;
	var leftCap:FlxText;
	var rightTitle:FlxText;
	var headLine:FlxSprite;
	var weekNameText:FlxText;
	var trackText:FlxText;
	var scoreText:FlxText;
	var diffText:FlxText;
	var diffBtnL:FlxSprite;
	var diffBtnR:FlxSprite;
	var startBtn:FlxSprite;
	var startText:FlxText;
	var lockText:FlxText;

	var rowCards:Array<FlxSprite> = [];
	var rowLabels:Array<FlxText> = [];
	var rowLocks:Array<FlxText> = [];

	// ===== 动画 =====
	var titleK:Float = 0;
	var headK:Float = 0;
	var lineRect:FlxRect;
	var rightK:Float = 0;
	var rowK:Array<Float> = [];
	var rowDelay:Array<Float> = [];
	var scrollOffset:Int = 0;

	var lerpScore:Int = 0;
	var intendedScore:Int = 0;
	var movedBack:Bool = false;
	var selectedWeek:Bool = false;
	var stopspamming:Bool = false;

	override function create()
	{
		Paths.clearStoredMemory();
		Paths.clearUnusedMemory();

		PlayState.isStoryMode = true;
		WeekData.reloadWeekFiles(true);
		if (curWeek >= WeekData.weeksList.length) curWeek = 0;
		persistentUpdate = persistentDraw = true;

		MD3Page.backdrop(this);
		MD3Page.ambient(this);

		titleText = MD3Page.title(this, '故事模式');

		// 右上角返回
		var backPair = MD3Page.backButton(this);
		backBtn = backPair.bg;
		backIcon = backPair.icon;

		// 左面板: 周目列表
		leftPanel = new FlxSprite(LEFT_X, PANEL_Y);
		leftPanel.pixels = FrostPanel.skin(LEFT_W, PANEL_H, 22);
		leftPanel.color = MD3Theme.surfaceContainer;
		leftPanel.alpha = FrostPanel.cardAlpha(1.0);
		add(leftPanel);
		leftCap = new FlxText(ROW_X, PANEL_Y + 12, 0, '周目', 14);
		leftCap.setFormat(Paths.font('vcr.ttf'), 14, MD3Theme.onSurfaceVariant);
		leftCap.alpha = 0.9;
		add(leftCap);

		// 右面板: 周目详情
		rightPanel = new FlxSprite(RIGHT_X, PANEL_Y);
		rightPanel.pixels = FrostPanel.skin(RIGHT_W, PANEL_H, 22);
		rightPanel.color = MD3Theme.surfaceContainer;
		rightPanel.alpha = FrostPanel.cardAlpha(1.0);
		add(rightPanel);

		rightTitle = new FlxText(RIGHT_X + 28, PANEL_Y + 14, RIGHT_W - 56, '', 24);
		rightTitle.setFormat(Paths.font('vcr.ttf'), 24, MD3Theme.primary, flixel.text.FlxTextAlign.LEFT);
		add(rightTitle);

		headLine = new FlxSprite(RIGHT_X + 28, PANEL_Y + 50);
		headLine.pixels = MD3Rounded.createBitmap(46, 3, 1);
		headLine.color = MD3Theme.primary;
		lineRect = FlxRect.get(0, 0, 46, 3);
		headLine.clipRect = lineRect;
		add(headLine);

		weekNameText = new FlxText(RIGHT_X + 28, PANEL_Y + 72, RIGHT_W - 56, '', 16);
		weekNameText.setFormat(Paths.font('vcr.ttf'), 16, MD3Theme.onSurfaceVariant);
		add(weekNameText);

		trackText = new FlxText(RIGHT_X + 28, PANEL_Y + 118, RIGHT_W - 56, '', 20);
		trackText.setFormat(Paths.font('vcr.ttf'), 20, MD3Theme.onSurface);
		trackText.lineSpacing = 6;
		add(trackText);

		// 难度切换: < 难度名 > (圆形小按钮 + 居中文字)
		diffBtnL = new FlxSprite(RIGHT_X + 28, PANEL_Y + 352);
		diffBtnL.pixels = MD3Rounded.createBitmap(40, 40, 10);
		diffBtnL.color = MD3Theme.primaryContainer;
		add(diffBtnL);
		var diffLText:FlxText = new FlxText(diffBtnL.x, diffBtnL.y + 9, 40, '<', 16);
		diffLText.setFormat(Paths.font('vcr.ttf'), 16, MD3Theme.onPrimaryContainer, flixel.text.FlxTextAlign.CENTER);
		add(diffLText);

		diffText = new FlxText(RIGHT_X + 76, PANEL_Y + 361, RIGHT_W - 152, '', 20);
		diffText.setFormat(Paths.font('vcr.ttf'), 20, MD3Theme.onSurface, flixel.text.FlxTextAlign.CENTER);
		add(diffText);

		diffBtnR = new FlxSprite(RIGHT_X + RIGHT_W - 68, PANEL_Y + 352);
		diffBtnR.pixels = MD3Rounded.createBitmap(40, 40, 10);
		diffBtnR.color = MD3Theme.primaryContainer;
		add(diffBtnR);
		var diffRText:FlxText = new FlxText(diffBtnR.x, diffBtnR.y + 9, 40, '>', 16);
		diffRText.setFormat(Paths.font('vcr.ttf'), 16, MD3Theme.onPrimaryContainer, flixel.text.FlxTextAlign.CENTER);
		add(diffRText);

		scoreText = new FlxText(RIGHT_X + 28, PANEL_Y + 412, RIGHT_W - 56, '', 18);
		scoreText.setFormat(Paths.font('vcr.ttf'), 18, MD3Theme.onSurfaceVariant, flixel.text.FlxTextAlign.LEFT);
		add(scoreText);

		// 开始按钮
		startBtn = new FlxSprite(RIGHT_X + 28, PANEL_Y + 470);
		startBtn.pixels = FrostPanel.skin(RIGHT_W - 56, 60, 18);
		startBtn.color = MD3Theme.primary;
		add(startBtn);
		startText = new FlxText(startBtn.x, startBtn.y + 18, RIGHT_W - 56, '开始游戏', 22);
		startText.setFormat(Paths.font('vcr.ttf'), 22, MD3Theme.onPrimary, flixel.text.FlxTextAlign.CENTER);
		add(startText);

		lockText = new FlxText(startBtn.x, startBtn.y + 20, RIGHT_W - 56, '', 20);
		lockText.setFormat(Paths.font('vcr.ttf'), 20, MD3Theme.onPrimaryContainer, flixel.text.FlxTextAlign.CENTER);
		lockText.visible = false;
		add(lockText);

		// ===== 周目卡片 =====
		var num:Int = 0;
		for (i in 0...WeekData.weeksList.length)
		{
			var weekFile:WeekData = WeekData.weeksLoaded.get(WeekData.weeksList[i]);
			var isLocked:Bool = weekIsLocked(WeekData.weeksList[i]);
			if(!isLocked || !weekFile.hiddenUntilUnlocked)
			{
				loadedWeeks.push(weekFile);

				var cy:Float = ROW_TOP + num * ROW_PITCH;
				var card:FlxSprite = new FlxSprite(ROW_X, cy);
				card.pixels = FrostPanel.skin(ROW_W, ROW_H, 14);
				card.color = MD3Theme.surfaceContainerHigh;
				add(card);
				rowCards.push(card);

				var label:FlxText = new FlxText(ROW_X + 20, cy + 13, ROW_W - 120, (weekFile.storyName != null ? weekFile.storyName : WeekData.weeksList[i]), 18);
				label.setFormat(Paths.font('vcr.ttf'), 18, MD3Theme.onSurface);
				add(label);
				rowLabels.push(label);

				var lk:FlxText = new FlxText(ROW_X + ROW_W - 100, cy + 14, 84, '', 14);
				lk.setFormat(Paths.font('vcr.ttf'), 14, MD3Theme.onSurfaceVariant, flixel.text.FlxTextAlign.RIGHT);
				add(lk);
				rowLocks.push(lk);

				rowK.push(0);
				rowDelay.push(0.02 + num * 0.03);
				num++;
			}
		}

		if (curWeek >= loadedWeeks.length) curWeek = 0;

		Difficulty.resetList();
		changeWeek();
		changeDifficulty();

		#if mobile
		addVirtualPad('LEFT_FULL', 'A_B_C');
		#end

		super.create();
	}

	override function update(elapsed:Float)
	{
		// ===== 入场动画(与设置页同款: 标题淡入/短线展开/行错峰/右栏淡入) =====
		if (titleK < 1)
		{
			titleK += (1 - titleK) * (1 - Math.exp(-elapsed * 15));
			if (titleK > 0.995) titleK = 1;
			titleText.alpha = titleK;
		}
		if (headK < 1)
		{
			headK += (1 - headK) * (1 - Math.exp(-elapsed * 13));
			if (headK > 0.995) headK = 1;
			lineRect.width = 46 * headK;
			headLine.clipRect = lineRect;
		}
		if (rightK < 1)
		{
			rightK += (1 - rightK) * (1 - Math.exp(-elapsed * 14));
			if (rightK > 0.995) rightK = 1;
			rightTitle.alpha = rightK;
			weekNameText.alpha = rightK;
			trackText.alpha = rightK;
		}
		for (i in 0...rowCards.length)
		{
			if (rowDelay[i] > 0)
			{
				rowDelay[i] -= elapsed;
				continue;
			}
			if (rowK[i] < 1)
			{
				rowK[i] += (1 - rowK[i]) * (1 - Math.exp(-elapsed * 17));
				if (rowK[i] > 0.995) rowK[i] = 1;
			}
		}
		layoutWeeks(elapsed);

		// score 平滑
		lerpScore = Math.floor(FlxMath.lerp(intendedScore, lerpScore, Math.exp(-elapsed * 30)));
		if (Math.abs(intendedScore - lerpScore) < 10) lerpScore = intendedScore;
		scoreText.text = '本周分数: ' + lerpScore;

		if (!movedBack && !selectedWeek)
		{
			if (controls.UI_UP_P)
			{
				changeWeek(-1);
				changeDifficulty();
				FlxG.sound.play(Paths.sound('scrollMenu'));
			}
			if (controls.UI_DOWN_P)
			{
				changeWeek(1);
				changeDifficulty();
				FlxG.sound.play(Paths.sound('scrollMenu'));
			}

			if (controls.UI_RIGHT_P)
				changeDifficulty(1);
			else if (controls.UI_LEFT_P)
				changeDifficulty(-1);

			// 玩法调整入口(原版 C 键 / 虚拟按键 C 位)
			if(FlxG.keys.justPressed.CONTROL #if mobile || virtualPad.getButton('buttonC').justPressed #end)
			{
				persistentUpdate = false;
				openSubState(new GameplayChangersSubstate());
				#if mobile removeVirtualPad(); #end
			}
			else if(controls.RESET)
			{
				persistentUpdate = false;
				openSubState(new ResetScoreSubState('', curDifficulty, '', curWeek));
			}
			else if(controls.ACCEPT)
				selectWeek();

			#if mobile
			handleTouch();
			#end
		}

		if (controls.BACK && !movedBack && !selectedWeek)
		{
			FlxG.sound.play(Paths.sound('cancelMenu'));
			movedBack = true;
			MusicBeatState.switchState(new MainMenuState());
		}

		super.update(elapsed);
	}

	override function closeSubState() {
		persistentUpdate = true;
		changeWeek();
		super.closeSubState();

		#if mobile
		removeVirtualPad();
		addVirtualPad('LEFT_FULL', 'A_B_C');
		#end
	}

	// ===== 周目卡片布局: 可视窗口内滑动 =====
	function layoutWeeks(elapsed:Float):Void
	{
		if (loadedWeeks.length == 0) return;
		if (curWeek < scrollOffset) scrollOffset = curWeek;
		if (curWeek > scrollOffset + VISIBLE_ROWS - 1) scrollOffset = curWeek - VISIBLE_ROWS + 1;
		if (scrollOffset < 0) scrollOffset = 0;
		if (scrollOffset > loadedWeeks.length - VISIBLE_ROWS) scrollOffset = loadedWeeks.length - VISIBLE_ROWS;
		if (scrollOffset < 0) scrollOffset = 0;

		for (i in 0...rowCards.length)
		{
			var card:FlxSprite = rowCards[i];
			var slot:Int = i - scrollOffset;
			var vis:Bool = slot >= 0 && slot < VISIBLE_ROWS;
			card.visible = vis;
			rowLabels[i].visible = vis;
			rowLocks[i].visible = vis;
			if (!vis) continue;

			var k:Float = rowK[i];
			var targetY:Float = ROW_TOP + slot * ROW_PITCH;
			card.y = FlxMath.lerp(targetY, card.y, Math.exp(-elapsed * 14));
			rowLabels[i].y = card.y + 13;
			rowLocks[i].y = card.y + 14;
			var slide:Float = (1 - k) * 24;

			var sel:Bool = (i == curWeek);
			card.color = sel ? MD3Theme.primaryContainer : MD3Theme.surfaceContainerHigh;
			card.alpha = (sel ? 1.0 : FrostPanel.cardAlpha(0.85)) * k;
			card.x = ROW_X + slide;
			rowLabels[i].x = ROW_X + 20 + slide;
			rowLocks[i].x = ROW_X + ROW_W - 100 + slide;
			rowLabels[i].alpha = (sel ? 1 : 0.75) * k;
			rowLabels[i].color = sel ? MD3Theme.onPrimaryContainer : MD3Theme.onSurface;

			var locked:Bool = weekIsLocked(loadedWeeks[i].fileName);
			rowLocks[i].text = locked ? '未解锁' : '';
		}
	}

	#if mobile
	function handleTouch():Void
	{
		for (touch in FlxG.touches.list)
		{
			if (!touch.justPressed) continue;

			if (hitRect(touch.x, touch.y, backBtn))
			{
				FlxG.sound.play(Paths.sound('cancelMenu'));
				movedBack = true;
				MusicBeatState.switchState(new MainMenuState());
				return;
			}
			if (hitRect(touch.x, touch.y, diffBtnL)) { changeDifficulty(-1); FlxG.sound.play(Paths.sound('scrollMenu')); return; }
			if (hitRect(touch.x, touch.y, diffBtnR)) { changeDifficulty(1); FlxG.sound.play(Paths.sound('scrollMenu')); return; }
			if (hitRect(touch.x, touch.y, startBtn))
			{
				if (!weekIsLocked(loadedWeeks[curWeek].fileName)) selectWeek();
				else FlxG.sound.play(Paths.sound('cancelMenu'));
				return;
			}

			for (i in 0...rowCards.length)
			{
				if (!rowCards[i].visible) continue;
				if (hitRect(touch.x, touch.y, rowCards[i]))
				{
					if (i == curWeek)
					{
						if (!weekIsLocked(loadedWeeks[curWeek].fileName)) selectWeek();
						else FlxG.sound.play(Paths.sound('cancelMenu'));
					}
					else
					{
						curWeek = i;
						changeWeek(0);
						changeDifficulty();
						FlxG.sound.play(Paths.sound('scrollMenu'));
					}
					return;
				}
			}
		}
	}

	function hitRect(tx:Float, ty:Float, spr:FlxSprite, pad:Float = 6):Bool
	{
		if (spr == null || !spr.visible) return false;
		return tx >= spr.x - pad && tx <= spr.x + spr.width + pad
			&& ty >= spr.y - pad && ty <= spr.y + spr.height + pad;
	}
	#end

	// ===== 逻辑(与原版一致) =====

	function selectWeek()
	{
		if (!weekIsLocked(loadedWeeks[curWeek].fileName))
		{
			var songArray:Array<String> = [];
			var leWeek:Array<Dynamic> = loadedWeeks[curWeek].songs;
			for (i in 0...leWeek.length) {
				songArray.push(leWeek[i][0]);
			}

			try
			{
				PlayState.storyPlaylist = songArray;
				PlayState.isStoryMode = true;
				selectedWeek = true;

				var diffic = Difficulty.getFilePath(curDifficulty);
				if(diffic == null) diffic = '';

				PlayState.storyDifficulty = curDifficulty;

				PlayState.SONG = Song.loadFromJson(PlayState.storyPlaylist[0].toLowerCase() + diffic, PlayState.storyPlaylist[0].toLowerCase());
				PlayState.campaignScore = 0;
				PlayState.campaignMisses = 0;
			}
			catch(e:Dynamic)
			{
				trace('ERROR! $e');
				return;
			}

			if (stopspamming == false)
			{
				FlxG.sound.play(Paths.sound('confirmMenu'));
				if (curWeek < rowCards.length) rowCards[curWeek].color = MD3Theme.primary;
				stopspamming = true;
			}

			new FlxTimer().start(1, function(tmr:FlxTimer)
			{
				LoadingState.loadAndSwitchState(new PlayState(), true);
				FreeplayState.destroyFreeplayVocals();
			});

			#if (MODS_ALLOWED && DISCORD_ALLOWED)
			DiscordClient.loadModRPC();
			#end
		}
		else FlxG.sound.play(Paths.sound('cancelMenu'));
	}

	function changeDifficulty(change:Int = 0):Void
	{
		curDifficulty += change;

		if (curDifficulty < 0)
			curDifficulty = Difficulty.list.length-1;
		if (curDifficulty >= Difficulty.list.length)
			curDifficulty = 0;

		WeekData.setDirectoryFromWeek(loadedWeeks[curWeek]);

		var diff:String = Difficulty.getString(curDifficulty);
		diffText.text = diff.toUpperCase();
		lastDifficultyName = diff;

		#if !switch
		intendedScore = Highscore.getWeekScore(loadedWeeks[curWeek].fileName, curDifficulty);
		#end
	}

	function changeWeek(change:Int = 0):Void
	{
		curWeek += change;

		if (curWeek >= loadedWeeks.length)
			curWeek = 0;
		if (curWeek < 0)
			curWeek = loadedWeeks.length - 1;

		var leWeek:WeekData = loadedWeeks[curWeek];
		WeekData.setDirectoryFromWeek(leWeek);

		rightTitle.text = leWeek.storyName;
		PlayState.storyWeek = curWeek;

		Difficulty.loadFromWeek();
		var unlocked = !weekIsLocked(leWeek.fileName);
		startBtn.color = unlocked ? MD3Theme.primary : MD3Theme.surfaceContainerHigh;
		startText.visible = unlocked;
		lockText.text = unlocked ? '' : '未解锁';
		lockText.visible = !unlocked;

		if(Difficulty.list.contains(Difficulty.getDefault()))
			curDifficulty = Math.round(Math.max(0, Difficulty.defaultList.indexOf(Difficulty.getDefault())));
		else
			curDifficulty = 0;

		var newPos:Int = Difficulty.list.indexOf(lastDifficultyName);
		if(newPos > -1)
		{
			curDifficulty = newPos;
		}
		updateText();
	}

	function weekIsLocked(name:String):Bool {
		var leWeek:WeekData = WeekData.weeksLoaded.get(name);
		return (!leWeek.startUnlocked && leWeek.weekBefore.length > 0 && (!weekCompleted.exists(leWeek.weekBefore) || !weekCompleted.get(leWeek.weekBefore)));
	}

	function updateText()
	{
		var leWeek:WeekData = loadedWeeks[curWeek];
		var stringThing:Array<String> = [];
		for (i in 0...leWeek.songs.length) {
			stringThing.push(leWeek.songs[i][0]);
		}

		trackText.text = '';
		for (i in 0...stringThing.length)
		{
			trackText.text += (i > 0 ? '\n' : '') + '♪  ' + stringThing[i].toUpperCase();
		}

		weekNameText.text = '共 ' + stringThing.length + ' 首';

		#if !switch
		intendedScore = Highscore.getWeekScore(loadedWeeks[curWeek].fileName, curDifficulty);
		#end
	}
}
