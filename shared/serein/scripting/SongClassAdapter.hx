package serein.scripting;

#if HSCRIPT_ALLOWED
import hscript.Expr;
import hscript.Tools;
import hscript.Parser;
import hscript.Interp;
import hscript.CustomClass;
using StringTools;

/**
 * Opt-in interpreter for one trusted, self-contained Song class. The vendored
 * hscript parser handles inheritance, fields and super calls. No auto-imports
 * from another pack, no source rewriting, no implicit Psych fallback.
 * A mod script is executable code. This adapter is not a security sandbox.
 */
class SongClassAdapter {
    static final routes = [
        {event:'CREATE', method:'onCreate'},
        {event:'COUNTDOWN_START', method:'onCountdownStart'},
        {event:'SONG_RETRY', method:'onSongRetry'},
        {event:'CUTSCENE_START', method:'onCutsceneStart'},
        {event:'CUTSCENE_END', method:'onCutsceneEnd'},
        {event:'CUTSCENE_PAUSE', method:'onCutscenePause'},
        {event:'CUTSCENE_RESUME', method:'onCutsceneResume'},
        {event:'SONG_START', method:'onSongStart'},
        {event:'UPDATE', method:'onUpdate'},
        {event:'SONG_STEP_HIT', method:'onStepHit'},
        {event:'SONG_BEAT_HIT', method:'onBeatHit'},
        {event:'NOTE_HIT', method:'onNoteHit'},
        {event:'NOTE_MISS', method:'onNoteMiss'},
        {event:'CUSTOM_EVENT', method:'onCustomEvent'},
        {event:'PAUSE', method:'onPause'},
        {event:'RESUME', method:'onResume'},
        {event:'GAME_OVER', method:'onGameOver'},
        {event:'SONG_END', method:'onSongEnd'},
        {event:'DESTROY', method:'onDestroy'}
    ];
    static final baseSource = 'class Song { public var id:String; public function new(id:String) { this.id = id; } '
        + [for (route in routes) 'public function ' + route.method + '(event:Dynamic) {}'].join('\n') + '}';
    final disconnect:Array<Void->Void> = [];
    var instance:CustomClass;

    public static function bind(bus:VSliceEventBus, file:String, code:String,
            id:String, bindings:Map<String,Dynamic>):SongClassAdapter {
        var started = bus.diagnostics.begin();
        try {
            var script = new SongClassAdapter(bus,file,code,id,bindings);
            bus.diagnostics.finish('hxc-song', file, 'load', started);
            return script;
        } catch (error:Dynamic) {
            bus.diagnostics.finish('hxc-song', file, 'load', started);
            bus.diagnostics.report('hxc-song', file, 'load', error);
            throw error;
        }
    }

    function new(bus:VSliceEventBus, file:String, code:String, id:String, bindings:Map<String,Dynamic>) {
        if (code == null || code.trim() == '' || id == null || id == '') throw 'Expected a Song class and a song ID';
        var parser = new Parser();
        parser.allowTypes = parser.allowJSON = parser.allowMetadata = parser.allowRegex = true;
        parser.preprocessorValues = [
            'windows' => #if windows true #else false #end,
            'android' => #if android true #else false #end,
            'mobile' => #if mobile true #else false #end,
            'desktop' => #if desktop true #else false #end,
            'SEREIN' => true
        ];
        var tree = parser.parseString(code + '\n', file);
        var declarations = switch (Tools.expr(tree)) {
            case EBlock(items): items;
            default: [tree];
        };
        var runtime = new Interp();
        runtime.importEnabled = false;
        runtime.variables.set('Math',Math);
        runtime.variables.set('Std',Std);
        runtime.variables.set('songId',id);
        for (name => value in bindings) runtime.variables.set(name,value);

        var className:String = null;
        var definition:Expr = null;
        var methods:Map<String,Int> = [];
        var constructorArgs:Array<Dynamic> = [id];
        for (decl in declarations) switch (Tools.expr(decl)) {
            case EPackage(_):
            case EImport(path,alias,isUsing):
                if (isUsing || alias != null) throw 'Unsupported import modifier on ' + path;
                if (path == 'funkin.play.song.Song' || path.startsWith('funkin.modding.events.')) continue;
                var shortName = path.split('.').pop();
                if (path=='funkin.play.event.CustomSongEvent') runtime.variables.set(shortName,VSliceCustomEvent);
                else if (bindings.exists(path)) runtime.variables.set(shortName,bindings.get(path));
                else throw 'Unsupported HXC import ' + path;
            case EClass(name,fields,base,interfaces,_,_):
                if (className != null || name == 'Song' || (base != 'Song' && base != 'funkin.play.song.Song')
                    || (interfaces != null && interfaces.length > 0)) throw 'Expected one class extending Song';
                className = name;
                for (field in fields) switch (Tools.expr(field)) {
                    case EVar(_):
                    case EFunction(args,_,method,_,_,isStatic,isOverride):
                        if (method == null || methods.exists(method)) throw 'Invalid or duplicate method ' + method;
                        var hook = Lambda.exists(routes, route -> route.method == method);
                        if (!hook && isOverride == true) throw 'Unsupported Song override ' + method;
                        if ((hook || method == 'new') && (isStatic == true || args.length > 1))
                            throw 'Expected zero or one parameter for ' + method;
                        if (method == 'new' && args.length == 0) constructorArgs = [];
                        methods.set(method,args.length);
                    default: throw 'Unsupported member in ' + name;
                }
                definition = Tools.mk(EClass(name,fields,'Song',[],false,false),decl);
            default: throw 'Top-level code is not supported in a Song class';
        }
        if (definition == null) throw 'Missing Song class';
        runtime.execute(parser.parseString(baseSource,'SereinSongBase'));
        runtime.execute(definition);
        instance = cast runtime.customClasses.get(className).hnew(constructorArgs);
        for (route in routes) {
            if (!methods.exists(route.method)) continue;
            var method = route.method;
            var withEvent = methods.get(method) == 1;
            disconnect.push(bus.subscribe(route.event, function(event) {
                if (instance != null) instance.call(method,withEvent ? [event] : []);
            },'hxc-song',file,method));
        }
    }

    public function destroy():Void {
        for (unsubscribe in disconnect) unsubscribe();
        disconnect.resize(0);
        instance = null;
    }
}
#end
