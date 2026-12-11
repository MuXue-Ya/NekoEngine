package mobile.backend.input;

import lime.ui.Touch;

/**
 * 真实触屏按下时刻登记: 订阅 lime.ui.Touch.onStart(需带 timestamp 透传补丁的 lime fork),
 * 每根手指按下时记录 SDL_GetTicks 毫秒 —— 与 System.getTimer() 完全同钟, 可直接喂给
 * PlayState.asyncSongTimeAt 做帧内精确插值。
 */
class TouchPressTime
{
	/** 最近一次触屏按下事件的引擎时刻(毫秒); 无记录/后端未透传时为 0 */
	public static var lastPressWall:Int = 0;

	static var inited:Bool = false;

	public static function init():Void
	{
		if (inited) return;
		inited = true;
		Touch.onStart.add(onTouchStart);
	}

	static function onTouchStart(touch:Touch):Void
	{
		var ts:Int = Std.int(touch.timestamp);
		if (ts > 0) lastPressWall = ts;
	}
}
