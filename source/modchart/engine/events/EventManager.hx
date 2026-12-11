package modchart.engine.events;

import haxe.ds.StringMap;
import haxe.ds.IntMap;
import modchart.engine.PlayField;
import modchart.engine.events.types.*;

#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:allow(modchart.engine.events.Event)
class EventManager {
	private var table:StringMap<IntMap<Array<Event>>> = new StringMap();
	private var eventList:Array<Event> = [];
	public var totalEvents(get, never):Int;
	inline function get_totalEvents():Int return eventList.length;

	private var pf:PlayField;

	public function new(pf:PlayField) {
		this.pf = pf;
	}

	public function add(event:Event) {
		if (event == null || !Math.isFinite(event.beat)) throw 'Modchart event beat must be finite';
		if (event.name != null) {
			final lwr = event.name.toLowerCase();
			var player = event.player;

			var entry = table.get(lwr);
			if (entry == null) {
				entry = new IntMap();
				table.set(lwr, entry);
			}
			var timeline = entry.get(player);
			if (timeline == null) {
				timeline = [];
				entry.set(player, timeline);
			}
			var index = insertSorted(timeline, event);
			event.prev = index > 0 ? timeline[index - 1] : null;
			if (index + 1 < timeline.length) timeline[index + 1].prev = event;
		}

		insertSorted(eventList, event);
	}

	public function update(curBeat:Float) {
		if (!Math.isFinite(curBeat)) return;
		for (ev in eventList) {
			ev.active = ev.beat <= curBeat;
			if (ev.active && !ev.fired) ev.update(curBeat);
		}
	}

	public function getLastEventBefore(event:Event):Event {
		return event.prev;
	}

	public inline function setModPercent(name:String, value:Float, player:Int):Void {
		pf.setPercent(name, value, player);
	}

	public inline function getModPercent(name:String, player:Int):Float {
		return pf.getPercent(name, player);
	}

	private function insertSorted(timeline:Array<Event>, event:Event):Int {
		var low = 0;
		var high = timeline.length;
		while (low < high) {
			var middle = (low + high) >> 1;
			if (timeline[middle].beat <= event.beat) low = middle + 1;
			else high = middle;
		}
		// Equal-beat events retain script declaration order. No fixed queue limit.
		timeline.insert(low, event);
		return low;
	}
}
