package options;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import backend.ClientPrefs;
import ui.md3.MD3Rounded;
import ui.md3.MD3Theme;
import ui.md3.FrostPanel;
import flixel.addons.ui.FlxInputText;

/**
 * AI 设置页(设置 → AI):
 *   API 地址 / API 密钥 / 模型名 / 系统提示词 四个输入框
 *   + 保存按钮。密钥只存本机存档(FlxG.save), 不进日志不上传。
 */
class AISettingsSubState extends MusicBeatSubstate
{
	inline static var BOX_W:Float = 900;
	inline static var BOX_H:Float = 52;

	var apiUrlBox:FlxInputText;
	var apiKeyBox:FlxInputText;
	var modelBox:FlxInputText;
	var systemBox:FlxInputText;
	var saveBtn:FlxSprite;
	var saveLabel:FlxText;
	var savedFlash:FlxText;
	var blockPress:Bool = false;

	override function create():Void
	{
		super.create();
		cameras = [flixel.FlxG.cameras.list[flixel.FlxG.cameras.list.length - 1]];

		// 毛玻璃底板
		var overlay:FlxSprite = new FlxSprite().makeGraphic(1, 1, 0xCC141218);
		overlay.scale.set(FlxG.width + 10, FlxG.height + 10);
		overlay.updateHitbox();
		overlay.screenCenter();
		add(overlay);

		var panel:FlxSprite = new FlxSprite(0, 0);
		panel.pixels = FrostPanel.skin(FlxG.width - 120, FlxG.height - 100, 22);
		panel.color = MD3Theme.surfaceContainer;
		panel.alpha = FrostPanel.cardAlpha(1.0);
		panel.screenCenter();
		add(panel);

		var px:Float = panel.x;
		var py:Float = panel.y;

		var title:FlxText = new FlxText(px + 32, py + 20, 0, 'AI 设置', 26);
		title.setFormat(Paths.font('vcr.ttf'), 26, MD3Theme.onSurface);
		add(title);
		var sub:FlxText = new FlxText(px + 32, py + 54, panel.width - 64, '填 OpenAI 兼容接口(DeepSeek/GLM/Kimi 等)。密钥只保存在本机存档。', 15);
		sub.setFormat(Paths.font('vcr.ttf'), 15, MD3Theme.onSurfaceVariant);
		add(sub);

		var y:Float = py + 100;
		apiUrlBox = addField('API 地址', '例如 https://api.deepseek.com', px, y); y += BOX_H + 64;
		apiKeyBox = addField('API 密钥', 'sk-...', px, y); y += BOX_H + 64;
		modelBox = addField('模型名', 'deepseek-chat', px, y); y += BOX_H + 64;
		systemBox = addField('人设(系统提示词)', '猫娘人格随意写喵', px, y); y += BOX_H + 56;

		// 预填(密钥从内存/存档密文解密取)
		apiUrlBox.text = ClientPrefs.data.aiApiUrl;
		apiKeyBox.text = ClientPrefs.data.getAiKey();
		modelBox.text = ClientPrefs.data.aiModel;
		systemBox.text = ClientPrefs.data.aiSystem;

		// 保存
		saveBtn = new FlxSprite(px + panel.width - 32 - 160, y);
		saveBtn.pixels = MD3Rounded.createBitmap(160, 50, 25);
		saveBtn.color = MD3Theme.primary;
		add(saveBtn);
		saveLabel = new FlxText(saveBtn.x, saveBtn.y + 13, 160, '保 存', 20);
		saveLabel.setFormat(Paths.font('vcr.ttf'), 20, MD3Theme.onPrimary, CENTER);
		add(saveLabel);

		savedFlash = new FlxText(px + 32, y + 14, 200, '', 18);
		savedFlash.setFormat(Paths.font('vcr.ttf'), 18, MD3Theme.primary);
		add(savedFlash);
	}

	function addField(label:String, hint:String, px:Float, y:Float):FlxInputText
	{
		var t:FlxText = new FlxText(px + 32, y, 400, label, 16);
		t.setFormat(Paths.font('vcr.ttf'), 16, MD3Theme.onSurfaceVariant);
		add(t);
		var box:FlxInputText = new FlxInputText(Std.int(px + 32), Std.int(y + 22), Std.int(BOX_W), '', 17);
		box.setFormat(Paths.font('vcr.ttf'), 17, FlxColor.WHITE, LEFT, OUTLINE_FAST, FlxColor.BLACK);
		box.background = true;
		box.backgroundColor = 0xCC211F26;
		box.borderColor = 0x55FFFFFF;
		box.fieldBorderColor = MD3Theme.primary;
		box.fieldBorderThickness = 2;
		box.maxLength = 300;
		add(box);
		return box;
	}

	function saveAll():Void
	{
		ClientPrefs.data.aiApiUrl = apiUrlBox.text.trim();
		ClientPrefs.data.setAiKey(apiKeyBox.text);	// 加密入存档, 内存留明文
		ClientPrefs.data.aiModel = modelBox.text.trim().length > 0 ? modelBox.text.trim() : 'deepseek-chat';
		ClientPrefs.data.aiSystem = systemBox.text;
		ClientPrefs.saveSettings();
		savedFlash.text = '已保存';
		saveLabel.text = '保 存';
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);

		// 保存按钮: 触控
		#if mobile
		for (touch in FlxG.touches.list)
		{
			if (touch.justReleased
				&& touch.x >= saveBtn.x - 8 && touch.x <= saveBtn.x + saveBtn.width + 8
				&& touch.y >= saveBtn.y - 8 && touch.y <= saveBtn.y + saveBtn.height + 8)
				saveAll();
		}
		#end
		// 保存按钮: 键盘回车(任一输入框有焦点时)
		#if desktop
		if (FlxG.keys.justPressed.ENTER && (apiUrlBox.hasFocus || apiKeyBox.hasFocus || modelBox.hasFocus || systemBox.hasFocus))
			saveAll();
		#end

		// 返回: 无输入框聚焦时 BACK 关页
		if (controls.BACK && !anyFocus())
		{
			close();
		}
	}

	function anyFocus():Bool
	{
		return apiUrlBox.hasFocus || apiKeyBox.hasFocus || modelBox.hasFocus || systemBox.hasFocus;
	}
}
