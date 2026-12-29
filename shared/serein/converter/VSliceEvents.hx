package serein.converter;

/** Convert only explicit event shapes with matching Serein semantics.
 * Unknown values/easing remain intact in the manual-port report.
 */
class VSliceEvents {
    /** Classic character focus can use the existing follow-camera implementation.
     * Never silently downgrade timed/instant movement or authored offsets. */
    public static function classicFocus(v:Dynamic):Null<Int> {
        // Use the same validator for section focus and serialized gameplay events.
        // Unrecognized fields must reach the unsupported-event report unchanged.
        var payload=VSliceEventPayload.focus(v);
        if(payload==null||payload.ease!='CLASSIC'||payload.x!=0||payload.y!=0)return null;
        var target:Int=payload.char;
        return target>=0&&target<=2?target:null;
    }
    public static function convert(raw:Array<Dynamic>,speed:Float):Dynamic {
        var events:Array<Dynamic>=[],unsupported:Array<Dynamic>=[];
        function add(t:Float,name:String,a:String,b:String):Void events.push([t,[[name,a,b]]]);
        if (raw == null) return {events:events,unsupported:unsupported};
        for(e in raw) {
            if (!VSliceEventPayload.object(e) || !(Std.isOfType(e.t, Int) || Std.isOfType(e.t, Float)) || !Math.isFinite(e.t)) {
                unsupported.push(e);
                continue;
            }
            var v:Dynamic=e.v,t:Float=e.t,ok=false;
            var name=ModContent.text(e.e);
            var object=VSliceEventPayload.object(v);
            switch(name) {
                case 'FocusCamera':
                    var target=classicFocus(v);
                    if(target!=null){
                        add(t,'V-Slice Camera Focus', ['player','opponent','girlfriend'][target], '');ok=true;
                    } else {
                        var payload=VSliceEventPayload.focus(v);
                        if(payload!=null){add(t,'V-Slice Focus Camera',haxe.Json.stringify(payload),'');ok=true;}
                    }
                case 'PlayAnimation':
                    if(object&&(v.force==null||Std.isOfType(v.force,Bool))) {
                        var target=ModContent.text(v.target,'boyfriend').toLowerCase(),who=switch(target){
                            case 'bf','boyfriend','player':'BF';case 'dad','opponent':'Dad';case 'gf','girlfriend':'GF';default:null;};
                        if ((v.anim==null || Std.isOfType(v.anim,String)) && (v.target==null || Std.isOfType(v.target,String))) {
                            var anim = ModContent.text(v.anim,'idle');
                            if (who!=null) {
                                add(t,'V-Slice Play Animation',anim,who+','+(v.force==true?'true':'false'));ok=true;
                            } else if (target!='') {
                                add(t,'V-Slice Prop Animation',v.target,haxe.Json.stringify({anim:anim,force:v.force==true}));ok=true;
                            }
                        }
                    }
                case 'ScrollSpeed':
                    var payload=VSliceEventPayload.scroll(v);
                    if(payload!=null){
                        add(t,'V-Slice Scroll Speed',haxe.Json.stringify(payload),'');ok=true;
                    }
                case 'ScrollVelocity':
                    var payload = VSliceEventPayload.velocity(v);
                    if (payload != null) {
                        add(t, 'V-Slice Scroll Velocity', haxe.Json.stringify(payload), '');
                        ok = true;
                    }
                case 'RenderDistance':
                    if(object || v==null) {
                        var target = v==null?'both':ModContent.text(v.strumline,'both').toLowerCase();
                        var distance:Dynamic = v==null || v.distance==null ? 1000 : v.distance;
                        var reset = v!=null && v.useDefault==true;
                        if(['player','opponent','both'].contains(target) && (reset || Std.isOfType(distance,Int) || Std.isOfType(distance,Float))) {
                            add(t,'Render Distance',reset?'default':Std.string(Math.max(0,ModContent.number(distance))),target);ok=true;
                        }
                    }
                case 'ZoomCamera':
                    var payload=VSliceEventPayload.zoom(v);
                    if(payload!=null){add(t,'V-Slice Zoom Camera',haxe.Json.stringify(payload),'');ok=true;}
                case 'BopCameraOnce':
                    var payload=VSliceEventPayload.once(v);
                    if(payload!=null){add(t,'V-Slice Bop Camera Once',haxe.Json.stringify(payload),'');ok=true;}
                case 'SetCameraBop':
                    var payload=VSliceEventPayload.bop(v);
                    if(payload!=null){add(t,'V-Slice Camera Bop',haxe.Json.stringify(payload),'');ok=true;}
                case 'SetHealthIcon':
                    var payload=VSliceEventPayload.healthIcon(v);
                    if(payload!=null){add(t,'V-Slice Set Health Icon',haxe.Json.stringify(payload),'');ok=true;}
                case 'SetTargetBopSpeed':
                    var payload=VSliceEventPayload.dance(v);
                    if(payload!=null){add(t,'V-Slice Target Bop Speed',haxe.Json.stringify(payload),'');ok=true;}
                case 'EnableMask':
                    if (object && Reflect.fields(v).length == 0) {
                        add(t, 'EnableMask', '', '');
                        ok = true;
                    }
                case 'DisableMask':
                    if (object && Reflect.fields(v).length == 0) {
                        add(t, 'DisableMask', '', '');
                        ok = true;
                    }
                case 'CustomEvent':
                    // The dedicated stage hook receives the authored name and complete data.
                    var customName = VSliceEventPayload.customName(v);
                    if (customName != null) {
                        add(t, 'V-Slice Custom Event', customName, haxe.Json.stringify(v));
                        // Unbound mod names remain in the manual review list.
                        ok = serein.play.DinerEvents.names.contains(customName) && VSliceEventPayload.custom(v) != null;
                    }
                case 'PsychEvent':
                    if(object&&ModContent.text(v.name)!=''){
                        var command:Array<Dynamic> = [v.name,v.value1,v.value2];
                        var row:Array<Dynamic> = [t,[command]];
                        events.push(row);ok=true;
                    }
            }
            if(!ok)unsupported.push(e);
        }
        haxe.ds.ArraySort.sort(events,(a,b)->Reflect.compare(a[0],b[0]));return {events:events,unsupported:unsupported};
    }
}
