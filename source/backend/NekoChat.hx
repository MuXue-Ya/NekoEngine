package backend;

import haxe.Http;

/**
 * AI 聊天核心(OpenAI 兼容 /chat/completions):
 *   - 服务端任填: DeepSeek / OpenAI / GLM / Kimi 等兼容接口
 *   - 请求在 haxe.Http 内部线程执行, 回调回主线程后由调用方渲染
 *   - 会话历史只存内存, 不落盘不进日志(隐私)
 * 用法:
 *   NekoChat.push('user', '你好');
 *   NekoChat.send(onOk, onErr);
 */
class NekoChat
{
	/** 本轮会话历史 [{role, content}] */
	public static var history:Array<{role:String, content:String}> = [];

	/** 忙碌标志: 一次只允许一个在途请求 */
	public static var busy:Bool = false;

	/** 每侧保留的最大历史条数(超出裁掉最旧的, 不含 system) */
	public static inline var MAX_HISTORY:Int = 40;

	/** 清空会话 */
	public static function clear():Void
	{
		history.resize(0);
		busy = false;
	}

	/** 追加一条历史并裁剪超限 */
	public static function push(role:String, content:String):Void
	{
		history.push({role: role, content: content});
		trimHistory();
	}

	static function trimHistory():Void
	{
		var system:Null<{role:String, content:String}> = null;
		if (history.length > 0 && history[0].role == 'system')
		{
			system = history[0];
			history.shift();
		}
		while (history.length > MAX_HISTORY) history.shift();
		if (system != null) history.unshift(system);
	}

	static function urlEncode(s:String):String
	{
		return StringTools.urlEncode(s);
	}

	/**
	 * 发起一次补全请求。
	 * onOk(reply) 成功(主线程回调); onErr(msg) 失败。
	 */
	public static function send(onOk:String->Void, onErr:String->Void):Void
	{
		if (busy) { if (onErr != null) onErr('上一条还没回复完喵'); return; }
		var key:String = ClientPrefs.data.getAiKey();
		if (key == null || key.trim().length == 0) { if (onErr != null) onErr('请先到 设置 → AI 填写 API 密钥'); return; }

		// 请求体
		var msgs:Array<Dynamic> = [];
		var sys:String = ClientPrefs.data.aiSystem;
		if (sys != null && sys.trim().length > 0)
			msgs.push({role: 'system', content: sys});
		for (m in history) msgs.push({role: m.role, content: m.content});

		var body:String = haxe.Json.stringify({
			model: ClientPrefs.data.aiModel,
			messages: msgs,
			stream: false,
			temperature: 0.8,
			max_tokens: 1024
		});

		// 地址: 根地址(可带 /v1) 统一拼 /chat/completions
		var base:String = ClientPrefs.data.aiApiUrl;
		if (base == null || base.length == 0) base = 'https://api.deepseek.com';
		while (base.length > 0 && base.substr(-1) == '/') base = base.substr(0, base.length - 1);
		if (!StringTools.endsWith(base, '/v1')) base += '/v1';
		var url:String = base + '/chat/completions';

		busy = true;
		var http:Http = new Http(url);
		http.addHeader('Authorization', 'Bearer ' + key);
		http.addHeader('Content-Type', 'application/json');
		http.setPostData(body);

		http.onData = function(raw:String):Void
		{
			busy = false;
			var reply:String = extractReply(raw);
			if (reply == null)
			{
				if (onErr != null) onErr('返回格式无法解析:\n' + raw.substr(0, 200));
				return;
			}
			if (onOk != null) onOk(reply);
		};
		http.onError = function(err:String):Void
		{
			busy = false;
			if (onErr != null) onErr(prettyError(err));
		};
		#if (sys && mobile)
		// haxe.Http 在 sys 目标走异步队列, 这里再垫一层线程确保网络不占主线程
		sys.thread.Thread.create(function():Void {
			try { http.request(false); }
			catch (e:Dynamic) { busy = false; if (onErr != null) onErr('网络请求失败: ' + e); }
		});
		#else
		http.request(false);
		#end
	}

	/** 解析 /chat/completions 响应, 取 choices[0].message.content */
	static function extractReply(raw:String):Null<String>
	{
		try
		{
			var o:Dynamic = haxe.Json.parse(raw);
			if (o == null || o.choices == null || o.choices.length == 0) return null;
			var c:Dynamic = o.choices[0];
			var msg:Dynamic = c.message != null ? c.message : c.delta;
			if (msg == null || msg.content == null) return null;
			return '' + msg.content;
		}
		catch (e:Dynamic)
		{
			return null;
		}
	}

	/** 把 haxe.Http 的错误串翻译成人话 */
	static function prettyError(err:String):String
	{
		var e:String = '' + err;
		if (e.indexOf('401') >= 0) return '密钥无效(401)：检查 API 密钥';
		if (e.indexOf('402') >= 0) return '余额不足(402)：去服务商充值喵';
		if (e.indexOf('404') >= 0) return '接口不存在(404)：检查 API 地址是否正确';
		if (e.indexOf('429') >= 0) return '请求太频繁(429)：稍后再试';
		if (e.indexOf('timed out') >= 0 || e.indexOf('timeout') >= 0) return '连接超时：检查网络或换个地址';
		if (e.indexOf('Unknown host') >= 0 || e.indexOf('resolve') >= 0) return '域名解析失败：检查 API 地址/网络';
		return '请求失败: ' + e.substr(0, 160);
	}
}
