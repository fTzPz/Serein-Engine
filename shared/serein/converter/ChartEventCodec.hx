package serein.converter;

import haxe.Json;
import serein.chart.ChartEvents;

typedef AuthoredEvent = { var t:Float; var e:String; var v:Dynamic; }

/** Event-only bridge shared by single-chart and multi-difficulty editor exports. */
class ChartEventCodec {
	static final nativeNames = [
		'V-Slice Focus Camera'=>'FocusCamera','V-Slice Zoom Camera'=>'ZoomCamera',
		'V-Slice Scroll Speed'=>'ScrollSpeed','V-Slice Scroll Velocity'=>'ScrollVelocity',
		'V-Slice Camera Bop'=>'SetCameraBop','V-Slice Bop Camera Once'=>'BopCameraOnce',
		'V-Slice Set Health Icon'=>'SetHealthIcon','V-Slice Target Bop Speed'=>'SetTargetBopSpeed'
	];

	/** Unknown events remain inert JSON, in place among simultaneous commands. */
	public static function importRows(raw:Array<Dynamic>):Array<Dynamic> {
		var rows:Array<Dynamic> = [];
		if (raw == null) return rows;
		for (event in raw) {
			if (!VSliceEventPayload.object(event) || !ChartEvents.validTime(event.t) || !Std.isOfType(event.e,String))
				throw 'Malformed V-Slice event';
			var mapped = VSliceEvents.convert([event],1);
			if (mapped.events.length == 1) rows.push(mapped.events[0]);
			else rows.push([event.t,[['V-Slice Raw Event',event.e,Json.stringify(event.v)]]]);
		}
		haxe.ds.ArraySort.sort(rows,(a,b) -> Reflect.compare(a[0],b[0]));
		return rows;
	}

	public static function exportRows(raw:Array<Dynamic>):Array<AuthoredEvent> {
		var events = new Array<AuthoredEvent>();
		for (row in ChartEvents.normalize(raw)) {
			var time:Float = row[0];
			for (cmd in (cast row[1]:Array<Dynamic>)) {
				var name:String = cmd[0];
				var one = ChartEvents.text(cmd[1]), two = ChartEvents.text(cmd[2]);
				var kind = nativeNames.get(name);
				var value:Dynamic = null;
				try {
					if (kind != null) {
						value = Json.parse(one);
						if (VSliceEventPayload.object(value)) {
							splitEase(value);
							if (kind=='SetTargetBopSpeed') value.target = actor(value.target);
						}
					} else switch (name) {
						case 'V-Slice Camera Focus':
							var target = ['player','opponent','girlfriend'].indexOf(one);
							if (target >= 0) { kind='FocusCamera'; value={char:target}; }
						case 'V-Slice Play Animation':
							var args = two.split(',');
							kind='PlayAnimation';
							value={target:actor(args[0]),anim:one,force:args[1]=='true'};
						case 'V-Slice Prop Animation':
							kind='PlayAnimation';
							value=Json.parse(two);
							value.target=one;
						case 'Render Distance':
							kind='RenderDistance';
							value = {strumline:two,useDefault:one=='default'};
							if (one!='default') {
								var distance = ChartEvents.decimal(one);
								if (Math.isFinite(distance)) value.distance=distance; else kind=null;
							}
						case 'EnableMask', 'DisableMask':
							// Only the empty command maps to a native empty payload.
							// Preserve off/false/0 and other arguments as typed Psych events.
							if (one == '' && two == '') { kind=name; value={}; }
						case 'V-Slice Custom Event': kind='CustomEvent'; value=Json.parse(two); value.name=one; splitEase(value);
						case 'V-Slice Raw Event': kind=one; value=Json.parse(two);
					}
				} catch (_:Dynamic) { kind=null; }
				if (kind == null) {
					kind='PsychEvent';
					value={name:name,value1:cmd[1],value2:cmd[2]};
				}
				events.push({t:time,e:kind,v:value});
			}
		}
		haxe.ds.ArraySort.sort(events,(a,b)->Reflect.compare(a.t,b.t));
		return events;
	}

	static function splitEase(value:Dynamic):Void {
		// Native charts store the interpolation family and direction separately.
		var ease:String = value.ease;
		if (Std.isOfType(ease,String) && ~/^(sine|quad|cube|quart|quint|expo|smoothStep|smootherStep|elastic|back|bounce|circ)(InOut|In|Out)$/.match(ease)) {
			var dir = StringTools.endsWith(ease,'InOut') ? 'InOut' : StringTools.endsWith(ease,'Out') ? 'Out' : 'In';
			value.ease = ease.substr(0,ease.length-dir.length);
			value.easeDir = dir;
		}
	}

	static function actor(name:String):String return switch (name) {
		case 'BF':'boyfriend'; case 'Dad':'dad'; case 'GF':'girlfriend'; default:name;
	}
}
