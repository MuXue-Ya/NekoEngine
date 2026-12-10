package states;

import ui.md3.FrostPanel;
import ui.md3.MD3Rounded;
import ui.md3.MD3Theme;

/**
 * 制作组 (MD3, 与设置/选曲同一套风格):
 *   左侧名单卡片列表(组标题单独成行) + 右侧详情面板(头像/名字/职责/打开主页)
 * 操作: 上下键或滑动选人, 回车/再点一次打开链接, ESC 或左上角返回.
 * 名单与链接逻辑与原版完全一致, 仅重写 UI 层.
 */
class CreditsState extends MusicBeatState
{
	var creditsStuff:Array<Array<String>> = [];

	// ===== 列表布局 =====
	var listX:Float = 36;
	var rowW:Float = 620;
	var rowH:Float = 54;
	var rowGap:Float = 8;
	var listY:Float = 250;		// 选中项停的纵向位置
	var listTop:Float = 92;		// 可视区上边界(别盖住标题)
	var listBottom:Float = 652;	// 可视区下边界

	// 渲染顺序: 空行丢掉, 组标题保留(只画文字不画卡片)
	var order:Array<Int> = [];
	var isHeader:Array<Bool> = [];

	var cards:Array<FlxSprite> = [];
	var nameTexts:Array<FlxText> = [];
	var subTexts:Array<FlxText> = [];
	var rowBar:Array<FlxSprite> = [];
	var rowK:Array<Float> = [];
	var rowDelay:Array<Float> = [];
	var rowSeen:Array<Bool> = [];

	var curSelected:Int = -1;	// creditsStuff 下标
	var selOrder:Int = 0;		// 在 order 里的位置
	var lerpSelected:Float = 0;
	var holdTime:Float = 0;
	var quitting:Bool = false;

	// ===== 顶部 =====
	var backBtn:FlxSprite;
	var backIcon:FlxSprite;
	var titleText:FlxText;
	var titleLine:FlxSprite;
	var hintText:FlxText;
	var listAccent:FlxSprite;

	// ===== 详情面板 =====
	var panelX:Float = 690;
	var panelW:Float = 554;
	var panelY:Float = 100;
	var panelH:Float = 584;
	var panelCard:FlxSprite;
	var iconBg:FlxSprite;
	var detailIcon:FlxSprite;
	var detailName:FlxText;
	var detailRole:FlxText;
	var detailLink:FlxText;
	var accentBar:FlxSprite;
	var openBtn:FlxSprite;
	var openText:FlxText;
	var panelSprites:Array<FlxSprite> = [];
	var panelTexts:Array<FlxText> = [];
	var panelK:Float = 0;
	var detK:Float = 1;

	var bg:FlxSprite;

	inline function stride():Float return rowH + rowGap;

	override function create():Void
	{
		#if DISCORD_ALLOWED
		DiscordClient.changePresence("In the Menus", null);
		#end

		persistentUpdate = true;

		// ===== 名单(与原版一致) =====
		#if MODS_ALLOWED
		for (mod in Mods.parseList().enabled) pushModCreditsToList(mod);
		#end

		var defaultList:Array<Array<String>> = [ //Name - Icon name - Description - Link - BG Color
			["Funkin' Porting Mobile Team"],
			['StarNova',		'starnova',		'Lead Programmer for Port Mobile',		'https://youtube.com/@starnovaoficial', 		'AA4060'],
			['FNF BR',				'fnfbr',			'Lead Programmer for Port Mobile',						 'https://youtube.com/@fnf-br',		'A2DCF8'],
			['GaboXey',				'gaboxey',			"Made the credit icons",						 'https://youtube.com/@gaboxey',		'775EF3'],
			[''],
			['Psych Engine Team'],
			['Shadow Mario',		'shadowmario',		'Main Programmer and Head of Psych Engine',					 'https://ko-fi.com/shadowmario',		'444444'],
			['Riveren',				'riveren',			'Main Artist/Animator of Psych Engine',						 'https://twitter.com/riverennn',		'14967B'],
			[''],
			['Former Engine Members'],
			['bb-panzu',			'bb',				'Ex-Programmer of Psych Engine',							 'https://twitter.com/bbsub3',			'3E813A'],
			['shubs',				'',					'Ex-Programmer of Psych Engine\nI don\'t support them.',	 '',									'A1A1A1'],
			[''],
			['Engine Contributors'],
			['CrowPlexus',			'crowplexus',		'Input System v3, Major Help and Other PRs',				 'https://twitter.com/crowplexus',		'A1A1A1'],
			['Keoiki',				'keoiki',			'Note Splash Animations and Latin Alphabet',				 'https://twitter.com/Keoiki_',			'D2D2D2'],
			['SqirraRNG',			'sqirra',			'Crash Handler and Base code for\nChart Editor\'s Waveform', 'https://twitter.com/gedehari',		'E1843A'],
			['EliteMasterEric',		'mastereric',		'Runtime Shaders support',									 'https://twitter.com/EliteMasterEric',	'FFBD40'],
			['PolybiusProxy',		'proxy',			'.MP4 Video Loader Library (hxCodec)',						 'https://twitter.com/polybiusproxy',	'DCD294'],
			['Tahir',				'tahir',			'Implementing & Maintaining SScript and Other PRs',			 'https://twitter.com/tahirk618',		'A04397'],
			['iFlicky',				'flicky',			'Composer of Psync and Tea Time\nMade the Dialogue Sounds',	 'https://twitter.com/flicky_i',		'9E29CF'],
			['KadeDev',				'kade',				'Fixed some issues on Chart Editor and Other PRs',			 'https://twitter.com/kade0912',		'64A250'],
			['superpowers04',		'superpowers04',	'LUA JIT Fork',												 'https://twitter.com/superpowers04',	'B957ED'],
			['CheemsAndFriends',	'face',	'Creator of FlxAnimate\n(Icon will be added later, merry christmas!)',	 'https://twitter.com/CheemsnFriendos',	'A1A1A1'],
			[''],
			["Funkin' Crew"],
			['ninjamuffin99',		'ninjamuffin99',	"Programmer of Friday Night Funkin'",						 'https://twitter.com/ninja_muffin99',	'CF2D2D'],
			['PhantomArcade',		'phantomarcade',	"Animator of Friday Night Funkin'",							 'https://twitter.com/PhantomArcade3K',	'FADC45'],
			['evilsk8r',			'evilsk8r',			"Artist of Friday Night Funkin'",							 'https://twitter.com/evilsk8r',		'5ABD4B'],
			['kawaisprite',			'kawaisprite',		"Composer of Friday Night Funkin'",							 'https://twitter.com/kawaisprite',		'378FC7']
		];
		for (i in defaultList) creditsStuff.push(i);

		// ===== 渲染顺序 =====
		for (i in 0...creditsStuff.length)
		{
			var e = creditsStuff[i];
			if (e == null || e.length == 0 || e[0] == null || e[0].length == 0) continue;
			var header:Bool = (e.length <= 1 || unselectableCheck(i));
			order.push(i);
			isHeader.push(header);
			if (!header && curSelected < 0) curSelected = i;
		}
		if (curSelected < 0) curSelected = 0;

		// ===== 背景 =====
		var __bgG = Paths.menuBackground();
		bg = new FlxSprite().loadGraphic(__bgG != null ? __bgG : Paths.image('menuBG'));
		bg.antialiasing = ClientPrefs.data.antialiasing;
		Paths.fitBackground(bg);
		add(bg);

		var shade:FlxSprite = new FlxSprite().makeGraphic(1, 1, MD3Theme.surface);
		shade.scale.set(FlxG.width + 10, FlxG.height + 10);
		shade.updateHitbox();
		shade.screenCenter();
		shade.scrollFactor.set();
		shade.alpha = FrostPanel.shadeAlpha(0.7);
		add(shade);

		// ===== 顶部标题 =====
		backBtn = new FlxSprite(36, 18);
		backBtn.pixels = FrostPanel.skin(44, 44, 22);
		backBtn.color = MD3Theme.surfaceContainerHigh;
		add(backBtn);
		backIcon = new FlxSprite(backBtn.x + 8, backBtn.y + 8);
		backIcon.pixels = MD3Rounded.createBackArrow(28, 3);
		backIcon.color = 0xFFFFFFFF;
		add(backIcon);

		titleText = new FlxText(104, 18, 0, '制作组', 24);
		titleText.setFormat(Paths.font('vcr.ttf'), 24, MD3Theme.onSurface);
		add(titleText);
		titleLine = new FlxSprite(106, 52);
		titleLine.pixels = MD3Rounded.createBitmap(34, 3, 1);
		titleLine.color = MD3Theme.primary;
		titleLine.alpha = 0.8;
		add(titleLine);
		hintText = new FlxText(104, 62, 0, '', 12);
		hintText.setFormat(Paths.font('vcr.ttf'), 12, MD3Theme.onSurfaceVariant);
		hintText.alpha = 0.8;
		hintText.text = '共 ' + countEntries() + ' 人 · 上下滑动选人, 再点一次打开主页';
		add(hintText);

		// ===== 名单列表 =====
		rowK = [for (i in 0...order.length) 0.0];
		rowDelay = [for (i in 0...order.length) 0.0];
		rowSeen = [for (i in 0...order.length) false];

		listAccent = new FlxSprite(listX - 16, listY + (rowH - 44) / 2);
		listAccent.pixels = MD3Rounded.createBitmap(4, 44, 2);
		listAccent.color = MD3Theme.primary;
		listAccent.origin.set(2, 22);
		add(listAccent);

		for (oi in 0...order.length)
		{
			var idx:Int = order[oi];
			var e = creditsStuff[idx];
			var header:Bool = isHeader[oi];
			var cy:Float = listY + oi * stride();

			var card:FlxSprite = new FlxSprite(listX, cy);
			card.pixels = FrostPanel.skin(rowW, rowH, 14);
			card.color = MD3Theme.surfaceContainer;
			card.alpha = 0;
			card.visible = card.active = false;
			add(card);
			cards.push(card);

			if (!header)
			{
				var bar:FlxSprite = new FlxSprite(listX + 16, cy + (rowH - 26) / 2);
				bar.pixels = MD3Rounded.createBitmap(4, 26, 2);
				bar.color = safeColor(e);
				bar.alpha = 0;
				bar.visible = false;
				add(bar);
				rowBar.push(bar);
			}
			else rowBar.push(null);

			var nameT:FlxText = new FlxText(listX + (header ? 16 : 34), cy + (header ? 16 : 9), rowW - 60, e[0], header ? 15 : 18);
			nameT.setFormat(Paths.font('vcr.ttf'), header ? 15 : 18, header ? MD3Theme.primary : MD3Theme.onSurface);
			nameT.visible = nameT.active = false;
			add(nameT);
			nameTexts.push(nameT);

			var subT:FlxText = new FlxText(listX + 34, cy + 31, rowW - 60, '', 11);
			subT.setFormat(Paths.font('vcr.ttf'), 11, MD3Theme.onSurfaceVariant);
			subT.visible = subT.active = false;
			if (!header)
			{
				var desc:String = (e[2] != null) ? e[2].split('\n')[0] : '';
				if (desc.length > 42) desc = desc.substr(0, 42) + '…';
				subT.text = desc;
			}
			add(subT);
			subTexts.push(subT);
		}

		// ===== 详情面板 =====
		panelCard = new FlxSprite(panelX, panelY);
		panelCard.pixels = FrostPanel.skin(panelW, panelH, 24);
		panelCard.color = MD3Theme.surfaceContainer;
		panelCard.alpha = 0;
		add(panelCard);
		panelSprites.push(panelCard);

		iconBg = new FlxSprite(panelX + (panelW - 132) / 2, panelY + 34);
		iconBg.pixels = FrostPanel.skin(132, 132, 26);
		iconBg.color = MD3Theme.surfaceContainerHigh;
		add(iconBg);
		panelSprites.push(iconBg);

		detailIcon = new FlxSprite(iconBg.x, iconBg.y);
		detailIcon.antialiasing = ClientPrefs.data.antialiasing;
		add(detailIcon);

		detailName = new FlxText(panelX + 24, panelY + 186, panelW - 48, '', 24);
		detailName.setFormat(Paths.font('vcr.ttf'), 24, MD3Theme.onSurface, CENTER);
		add(detailName);

		accentBar = new FlxSprite(panelX + (panelW - 56) / 2, panelY + 224);
		accentBar.pixels = MD3Rounded.createBitmap(56, 3, 1);
		accentBar.color = MD3Theme.primary;
		add(accentBar);
		panelSprites.push(accentBar);

		detailRole = new FlxText(panelX + 32, panelY + 242, panelW - 64, '', 14);
		detailRole.setFormat(Paths.font('vcr.ttf'), 14, MD3Theme.onSurfaceVariant, CENTER);
		detailRole.wordWrap = true;
		add(detailRole);

		detailLink = new FlxText(panelX + 32, panelY + 344, panelW - 64, '', 11);
		detailLink.setFormat(Paths.font('vcr.ttf'), 11, MD3Theme.primary, CENTER);
		detailLink.wordWrap = true;
		add(detailLink);
		panelTexts.push(detailLink);

		// 打开主页按钮
		openBtn = new FlxSprite(panelX + 16, panelY + 492);
		openBtn.pixels = MD3Rounded.createBitmap(Std.int(panelW - 32), 64, 18);
		openBtn.color = MD3Theme.primary;
		add(openBtn);
		panelSprites.push(openBtn);

		openText = new FlxText(openBtn.x, openBtn.y + 18, panelW - 32, '打开主页', 22);
		openText.setFormat(Paths.font('vcr.ttf'), 22, MD3Theme.onPrimary, CENTER);
		add(openText);
		panelTexts.push(openText);

		var tip:FlxText = new FlxText(panelX + 16, panelY + 462, panelW - 32, '回车 / 再点一次 = 打开链接', 11);
		tip.setFormat(Paths.font('vcr.ttf'), 11, MD3Theme.onSurfaceVariant, CENTER);
		tip.alpha = 0.55;
		add(tip);
		panelTexts.push(tip);

		// 初始选中
		selOrder = Math.round(Math.max(0, order.indexOf(curSelected)));
		lerpSelected = selOrder;
		refreshDetail();
		updateList(0);
		super.create();
	}

	// 模组 credits 行字段可能不全, 统一兜底取色
	function safeColor(e:Array<String>):Int
	{
		var str:String = (e != null && e.length > 4 && e[4] != null) ? e[4] : 'A1A1A1';
		try return CoolUtil.colorFromString(str);
		catch (err:Dynamic) return 0xFFA1A1A1;
	}

	function countEntries():Int
	{
		var n:Int = 0;
		for (oi in 0...order.length) if (!isHeader[oi]) n++;
		return n;
	}

	// ===== 详情 =====
	function refreshDetail():Void
	{
		var e = creditsStuff[curSelected];
		if (e == null) return;
		detailName.text = (e[0] != null) ? e[0] : '';
		detailRole.text = (e[2] != null) ? e[2] : '';
		var col:Int = safeColor(e);
		accentBar.color = col;
		iconBg.color = FlxColor.interpolate(col, 0xFF000000, 0.55);

		var link:String = (e.length > 3 && e[3] != null) ? e[3] : '';
		var hasLink:Bool = (link.length > 4);
		detailLink.visible = hasLink;
		detailLink.text = hasLink ? link : '';
		// 没有链接的人: 按钮置灰、文字改成提示
		openBtn.color = hasLink ? MD3Theme.primary : MD3Theme.surfaceContainerHigh;
		openText.text = hasLink ? '打开主页' : '没有主页';
		openText.color = hasLink ? MD3Theme.onPrimary : MD3Theme.onSurfaceVariant;

		// 头像
		var key:String = iconKeyFor(curSelected);
		var g = null;
		try g = Paths.image(key) catch (err:Dynamic) g = null;
		if (g != null)
		{
			detailIcon.visible = true;
			detailIcon.loadGraphic(g);
			detailIcon.antialiasing = !key.endsWith('-pixel');
			var m:Float = Math.max(detailIcon.width, detailIcon.height);
			var s:Float = 104 / (m > 0 ? m : 1);
			if (s > 1) s = 1;	// 像素图标别放大
			detailIcon.setGraphicSize(Std.int(detailIcon.width * s), Std.int(detailIcon.height * s));
			detailIcon.updateHitbox();
			detailIcon.x = iconBg.x + (iconBg.width - detailIcon.width) / 2;
			detailIcon.y = iconBg.y + (iconBg.height - detailIcon.height) / 2;
		}
		else detailIcon.visible = false;

		detK = 0.35;
	}

	function iconKeyFor(i:Int):String
	{
		var entry = creditsStuff[i];
		var key:String = 'credits/missing_icon';
		if (entry != null && entry.length > 1 && entry[1] != null && entry[1].length > 0)
		{
			var fileName:String = 'credits/' + entry[1];
			if (Paths.fileExists('images/$fileName.png', IMAGE)) key = fileName;
			else if (Paths.fileExists('images/$fileName-pixel.png', IMAGE)) key = fileName + '-pixel';
		}
		return key;
	}

	// ===== 选择 =====
	function setSelected(i:Int):Void
	{
		if (i == curSelected) return;
		curSelected = i;
		selOrder = Math.max(0, order.indexOf(i));
		FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
		refreshDetail();
	}

	function changeSelection(delta:Int):Void
	{
		if (delta == 0) return;
		var i:Int = curSelected;
		var guard:Int = 0;
		do
		{
			i += delta;
			if (i < 0) i = creditsStuff.length - 1;
			else if (i >= creditsStuff.length) i = 0;
			guard++;
		}
		while (unselectableCheck(i) && guard < creditsStuff.length);
		setSelected(i);
	}

	function openSelected():Void
	{
		var e = creditsStuff[curSelected];
		var link:String = (e != null && e.length > 3 && e[3] != null) ? e[3] : '';
		if (link.length > 4)
		{
			FlxG.sound.play(Paths.sound('confirmMenu'));
			CoolUtil.browserLoad(link);
		}
		else FlxG.sound.play(Paths.sound('cancelMenu'), 0.6);
	}

	function goBack():Void
	{
		if (quitting) return;
		quitting = true;
		FlxG.sound.play(Paths.sound('cancelMenu'));
		MusicBeatState.switchState(new MainMenuState());
	}

	// ===== 列表更新与动画 =====
	function updateList(elapsed:Float):Void
	{
		lerpSelected = FlxMath.lerp(selOrder, lerpSelected, Math.exp(-elapsed * 9.6));
		var st:Float = stride();
		for (oi in 0...order.length)
		{
			var cy:Float = listY + (oi - lerpSelected) * st;
			var inView:Bool = (cy >= listTop && cy + rowH <= listBottom);
			setRowVisible(oi, inView);
			if (!inView) continue;

			var header:Bool = isHeader[oi];
			var sel:Bool = (order[oi] == curSelected);
			cards[oi].y = cy;
			cards[oi].visible = !header;
			nameTexts[oi].y = cy + (header ? 16 : 9);
			nameTexts[oi].x = listX + (header ? 16 : 34);
			subTexts[oi].y = cy + 31;
			if (rowBar[oi] != null) rowBar[oi].y = cy + (rowH - 26) / 2;

			// 出现动画
			if (rowDelay[oi] > 0) rowDelay[oi] -= elapsed;
			else if (rowK[oi] < 1)
			{
				rowK[oi] += (1 - rowK[oi]) * (1 - Math.exp(-elapsed * 12));
				if (rowK[oi] > 0.99) rowK[oi] = 1;
			}
			var k:Float = rowK[oi];

			if (!header)
			{
				var targetCol:Int = sel ? MD3Theme.primaryContainer : MD3Theme.surfaceContainer;
				cards[oi].color = FlxColor.interpolate(cards[oi].color, targetCol, 1 - Math.exp(-elapsed * 14));
				cards[oi].alpha = (sel ? 1.0 : FrostPanel.cardAlpha(0.85)) * k;
				nameTexts[oi].color = sel ? MD3Theme.onSurface : MD3Theme.onSurfaceVariant;
				nameTexts[oi].alpha = (sel ? 1 : 0.85) * k;
				subTexts[oi].alpha = (sel ? 0.85 : 0.55) * k;
				if (rowBar[oi] != null) rowBar[oi].alpha = (sel ? 1 : 0.45) * k;
			}
			else
			{
				nameTexts[oi].alpha = 0.9 * k;
				subTexts[oi].alpha = 0;
			}
		}
	}

	function setRowVisible(oi:Int, v:Bool):Void
	{
		if (v && !cards[oi].visible && !rowSeen[oi])
		{
			rowSeen[oi] = true;
			rowK[oi] = 0;
			rowDelay[oi] = Math.abs(oi - selOrder) * 0.02;
		}
		cards[oi].visible = cards[oi].active = v;
		nameTexts[oi].visible = nameTexts[oi].active = v;
		subTexts[oi].visible = subTexts[oi].active = v;
		if (rowBar[oi] != null)
		{
			rowBar[oi].visible = v;
			rowBar[oi].active = v;
		}
	}

	// ===== 更新 =====
	override function update(elapsed:Float):Void
	{
		if (FlxG.sound.music.volume < 0.7)
			FlxG.sound.music.volume += 0.5 * FlxG.elapsed;

		// 面板入场 / 详情淡入
		if (panelK < 1)
		{
			panelK += (1 - panelK) * (1 - Math.exp(-elapsed * 9));
			if (panelK > 0.995) panelK = 1;
			for (sp in panelSprites)
				if (sp != null && sp != panelCard) sp.alpha = panelK;
			panelCard.alpha = FrostPanel.cardAlpha(0.9) * panelK;
		}
		if (detK < 1)
		{
			detK += (1 - detK) * (1 - Math.exp(-elapsed * 14));
			if (detK > 0.995) detK = 1;
		}
		var swapA:Float = panelK * detK;
		detailName.alpha = swapA;
		detailRole.alpha = swapA;
		detailIcon.alpha = swapA;
		for (t in panelTexts)
			if (t != null) t.alpha = panelK;
		detailLink.alpha = swapA;

		updateList(elapsed);

		if (!quitting)
		{
			if (order.length > 1)
			{
				var shiftMult:Int = 1;
				if (FlxG.keys.pressed.SHIFT) shiftMult = 3;

				if (controls.UI_UP_P) { changeSelection(-shiftMult); holdTime = 0; }
				if (controls.UI_DOWN_P) { changeSelection(shiftMult); holdTime = 0; }

				if (controls.UI_DOWN || controls.UI_UP)
				{
					var checkLastHold:Int = Math.floor((holdTime - 0.5) * 10);
					holdTime += elapsed;
					var checkNewHold:Int = Math.floor((holdTime - 0.5) * 10);
					if (holdTime > 0.5 && checkNewHold - checkLastHold > 0)
						changeSelection((checkNewHold - checkLastHold) * (controls.UI_UP ? -shiftMult : shiftMult));
				}
			}

			if (controls.ACCEPT) openSelected();
			if (controls.BACK) goBack();

			#if mobile
			handleTouch();
			#end
		}

		super.update(elapsed);
	}

	#if mobile
	function handleTouch():Void
	{
		for (touch in FlxG.touches.list)
		{
			if (!touch.justPressed) continue;

			// 返回
			if (touch.x >= backBtn.x - 8 && touch.x <= backBtn.x + backBtn.width + 8
				&& touch.y >= backBtn.y - 8 && touch.y <= backBtn.y + backBtn.height + 8)
			{
				goBack();
				return;
			}
			// 打开主页按钮
			if (hitBtn(touch.x, touch.y, openBtn))
			{
				openSelected();
				return;
			}
			// 名单行: 点未选中的选中它, 点已选中的打开链接
			var oi:Int = hitRow(touch.x, touch.y);
			if (oi >= 0 && !isHeader[oi])
			{
				if (order[oi] == curSelected) openSelected();
				else setSelected(order[oi]);
				return;
			}
		}
	}

	inline function hitBtn(tx:Float, ty:Float, btn:FlxSprite):Bool
	{
		if (btn == null || !btn.visible) return false;
		return tx >= btn.x - 6 && tx <= btn.x + btn.width + 6 && ty >= btn.y - 6 && ty <= btn.y + btn.height + 6;
	}

	function hitRow(tx:Float, ty:Float):Int
	{
		if (tx < listX || tx > listX + rowW) return -1;
		var st:Float = stride();
		for (oi in 0...order.length)
		{
			var cy:Float = listY + (oi - lerpSelected) * st;
			if (cy < listTop || cy + rowH > listBottom) continue;
			if (ty >= cy && ty <= cy + rowH) return oi;
		}
		return -1;
	}
	#end

	#if MODS_ALLOWED
	function pushModCreditsToList(folder:String)
	{
		var creditsFile:String = null;
		if(folder != null && folder.trim().length > 0) creditsFile = Paths.mods(folder + '/data/credits.txt');
		else creditsFile = Paths.mods('data/credits.txt');

		if (FileSystem.exists(creditsFile))
		{
			var firstarray:Array<String> = File.getContent(creditsFile).split('\n');
			for(i in firstarray)
			{
				var arr:Array<String> = i.replace('\\n', '\n').split("::");
				if(arr.length >= 5) arr.push(folder);
				creditsStuff.push(arr);
			}
			creditsStuff.push(['']);
		}
	}
	#end

	private function unselectableCheck(num:Int):Bool
	{
		return num < 0 || num >= creditsStuff.length || creditsStuff[num] == null || creditsStuff[num].length <= 1;
	}
}
