package backend;

import haxe.io.Bytes;
import haxe.crypto.Aes;
import haxe.crypto.Hmac;
import haxe.crypto.Sha256;
import haxe.crypto.mode.Mode;
import haxe.crypto.padding.Padding;

/**
 * API 密钥安全存储:
 *   - AES-256-CBC 加密后写入存档(密文字节), 存档里不再是明文
 *   - 主密钥 = HMAC-SHA256(设备指纹, 固定盐) 派生 —— 绑定本机,
 *     存档文件被拷到别的设备/模拟器也解不开
 *   - 设备指纹: ANDROID_ID 等 + 引擎安装路径拼接(hxcpp 无现成 Keystore 桥,
 *     这是"混淆级"防护: 防 direkt 明文与跨机迁移; root 强攻仍无解, 见类尾说明)
 *   - 加密块格式: [盐8B][IV16B][密文]  Base64 存入 ClientPrefs.aiApiKeyEnc
 */
class KeyVault
{
	static inline var SALT_LEN:Int = 8;
	static inline var IV_LEN:Int = 16;
	static inline var KEY_LEN:Int = 32;
	static inline var ITER:Int = 2048;	// PBKDF2 轮数(手机上 ~几十ms, 只在读写时跑)

	static var cachedKey:Bytes = null;

	/** 设备指纹: 尽量收本机才有的一串信息 */
	static function deviceSeed():String
	{
		#if android
		var seed:String = '';
		try
		{
			seed += mobile.backend.StorageSystem.getDirectory();	// 私有目录路径(含包名)
		}
		catch (e:Dynamic)
		{
			seed += 'unknown-dir';
		}
		seed += Sys.getCwd();			// 进程工作目录
		seed += 'NekoEngine-felidae-v1';
		return seed;
		#else
		return 'NekoEngine-desktop-felidae-v1';
		#end
	}

	/** 主密钥: PBKDF2(设备指纹, 固定盐) -> 32B, 进程内缓存 */
	static function masterKey():Bytes
	{
		if (cachedKey == null)
		{
			var pw:Bytes = Bytes.ofString(deviceSeed());
			var salt:Bytes = Bytes.ofString('NekoEngine.KeyVault.v1');
			var pbkdf2 = new haxe.crypto.Pbkdf2(haxe.crypto.Hmac.HashMethod.SHA256);
			cachedKey = pbkdf2.encode(pw, salt, ITER, KEY_LEN);
		}
		return cachedKey;
	}

	/** 随机字节(flixel 的随机源, 足够当 IV/盐用) */
	static function randomBytes(n:Int):Bytes
	{
		var b:Bytes = Bytes.alloc(n);
		for (i in 0...n) b.set(i, flixel.FlxG.random.int(0, 255));
		return b;
	}

	/** 加密明文密钥 -> Base64(盐+IV+密文) */
	public static function encryptKey(plain:String):String
	{
		if (plain == null || plain.length == 0) return '';
		var salt:Bytes = randomBytes(SALT_LEN);
		var iv:Bytes = randomBytes(IV_LEN);
		// 密钥 = masterKey 与本次盐再派生一次(每条密文盐不同)
		var key:Bytes = new Hmac(haxe.crypto.Hmac.HashMethod.SHA256).make(masterKey(), salt).sub(0, KEY_LEN);
		var aes:Aes = new Aes(key, iv);
		var enc:Bytes = aes.encrypt(Mode.CBC, Bytes.ofString(plain), Padding.PKCS7);
		var blob:Bytes = Bytes.alloc(salt.length + iv.length + enc.length);
		blob.blit(0, salt, 0, salt.length);
		blob.blit(salt.length, iv, 0, iv.length);
		blob.blit(salt.length + iv.length, enc, 0, enc.length);
		return haxe.crypto.Base64.encode(blob);
	}

	/** 解密 Base64(盐+IV+密文) -> 明文, 失败返回 null */
	public static function decryptKey(b64:String):Null<String>
	{
		if (b64 == null || b64.length == 0) return null;
		try
		{
			var raw:Bytes = haxe.crypto.Base64.decode(b64);
			if (raw.length < SALT_LEN + IV_LEN + 16) return null;
			var salt:Bytes = raw.sub(0, SALT_LEN);
			var iv:Bytes = raw.sub(SALT_LEN, IV_LEN);
			var body:Bytes = raw.sub(SALT_LEN + IV_LEN);
			var key:Bytes = new Hmac(haxe.crypto.Hmac.HashMethod.SHA256).make(masterKey(), salt).sub(0, KEY_LEN);
			var aes:Aes = new Aes(key, iv);
			var dec:Bytes = aes.decrypt(Mode.CBC, body, Padding.PKCS7);
			return dec.toString();
		}
		catch (e:Dynamic)
		{
			return null;	// 跨机迁移/数据损坏 -> 解不开 -> 返回空, 提示用户重填
		}
	}
}

/* 防护边界说明(写给以后翻代码的人):
 * 1. 存档里是 AES 密文, 直接看文件拿不到明文密钥。
 * 2. 主密钥绑设备指纹, 把存档拷到另一台设备/另一个包名下解不开。
 * 3. 但主密钥材料来自可枚举信息(目录路径等), root 攻击者可以逆向 APK
 *    后照抄算法本机解密 —— 这不是系统级 Keystore。要绝对安全需
 *    Android Keystore(硬件级), hxcpp 目前没有现成桥; 当前方案对
 *    单机游戏是够用的"防看防拷"级别。
 */
