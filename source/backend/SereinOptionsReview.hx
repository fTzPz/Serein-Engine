package backend;

import flixel.FlxG;
import flixel.util.FlxTimer;
import states.SereinOptionsState;
import sys.io.File;

/** Native-only regression driver for the actual dashboard and section states. */
@:access(states.SereinOptionsState)
class SereinOptionsReview
{
    static var sections = ['Graphics','Visuals','Gameplay','Controls','Scripts','Legacy','Modchart','Language'];
    static var at = 0;
    static var checks = 0;

    static function check(ok:Bool, message:String):Void
    {
        if (!ok) fail(message);
        checks++;
    }
    static function fail(message:String):Void
    {
        File.saveContent('logs/review-options.json', haxe.Json.stringify({ok:false,mode:'options',error:message}));
        Sys.println('Options review failed: ' + message);
        Sys.exit(2);
    }
    public static function start(root:SereinOptionsState):Void
    {
        for (page in root.pages) for (row in page) if (row.key != null)
            check(root.isAvailable(row), 'Native preference is unavailable: ' + row.key);
        var original = ClientPrefs.data.lowQuality;
        root.category = 1; root.selected = root.offset = 0; root.query = '';
        root.refresh();
        root.pointer(740, SereinOptionsState.ROW_Y + 10);
        check(ClientPrefs.data.lowQuality != original, 'Pointer must change Low Quality');
        ClientPrefs.data.lowQuality = original;
        ClientPrefs.loadPrefs();
        check(ClientPrefs.data.lowQuality != original, 'Changed preference must reload from disk');
        ClientPrefs.data.lowQuality = original; ClientPrefs.saveSettings(); SettingsRuntime.apply();
        check(!root.fromGameplay, 'Main-menu dashboard must retain main-menu origin');
        FlxG.signals.postStateSwitch.add(entered);
        next(root);
    }
    static function next(root:SereinOptionsState):Void
    {
        if (at >= sections.length)
        {
            FlxG.signals.postStateSwitch.remove(entered);
            objects.GlobalLoadingOverlay.hide(true);
            File.saveContent('logs/review-options.json', haxe.Json.stringify({ok:true,mode:'options',
                native_checks:checks,section_roundtrips:at,pointer_change_and_reload:true,
                source_commit:Sys.getEnv('GITHUB_SHA'),physical_android_tested:false,
                visual_offsets_verified:false,full_song_tested:false}, null, '  '));
            File.saveContent('serein-ci-review-ready.txt', 'options');
            return;
        }
        root.openAction({name:sections[at],kind:'action',target:sections[at],key:null,variable:null});
    }
    static function entered():Void
    {
        if (Std.isOfType(FlxG.state, options.OptionsState))
        {
            new FlxTimer().start(1, function(_)
            {
                check(Std.isOfType(FlxG.state, options.OptionsState), 'Section host changed unexpectedly');
                check(FlxG.state.subState != null, 'Requested settings section must open');
                at++;
                FlxG.state.subState.close();
            });
        }
        else if (Std.isOfType(FlxG.state, SereinOptionsState))
        {
            new FlxTimer().start(0.2, function(_)
            {
                check(Std.isOfType(FlxG.state, SereinOptionsState), 'Back must return to Serein Options');
                check(!options.OptionsState.onPlayState, 'Section must preserve the menu origin');
                next(cast FlxG.state);
            });
        }
        else fail('Options navigation reached an unrelated state');
    }
}
