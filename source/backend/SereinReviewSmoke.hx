package backend;

import flixel.FlxG;
import flixel.FlxState;
import flixel.util.FlxTimer;
import sys.io.File;
import haxe.io.Path;

/** Explicit CI entry point; normal launches never select this path. */
class SereinReviewSmoke
{
    public static function launchIfRequested():Bool
    {
        #if desktop
        var args = Sys.args();
        var checkShaders = args.contains('--serein-review-shaders');
        var mode:String = null;
        for (arg in args) if (StringTools.startsWith(arg, '--serein-review='))
            mode = arg.substr('--serein-review='.length);
        if (mode == null) return false;
        if (!~/^[a-z0-9()_-]+$/.match(mode)) throw 'Invalid review mode';
        FlxG.stage.window.resize(960, 540);
        FlxG.stage.window.move(0, 0);
        sys.FileSystem.createDirectory('logs');
        Mods.currentModDirectory = '';
        ClientPrefs.data.autoPause = false;
        ClientPrefs.data.serein3DMode = false;
        if (checkShaders) ClientPrefs.data.shaders = true;
        var check3D = checkShaders && mode == 'thorns';
        var checkIntro = mode == 'darnell-intro';
        #if SEREIN_3D
        if (check3D) ClientPrefs.data.scene3dEnabled = true;
        #end
        FlxG.autoPause = false;
        var song = !['menu','story-mode','freeplay','freeplay-psych','awards','credits','codename','mods',
            'loading-screen','options','options-picker','mods-hub','editors','character-editor','stage-editor','chart-editor','camera-editor','event-editor','generator','scene-preview'].contains(mode);
        var next:FlxState;
        if (song)
        {
            var songName = mode;
            var difficulty = 'Normal';
            if (checkIntro) songName = 'darnell';
            else if (mode == 'bopeebo-easy' || mode == 'bopeebo-hard' || mode == 'bopeebo-nightmare')
            {
                songName = 'bopeebo';
                difficulty = mode.substr('bopeebo-'.length);
            }
            else if (mode == 'bopeebo-erect')
            {
                songName = 'bopeebo';
                difficulty = 'erect';
            }
            Difficulty.copyFrom([difficulty]);
            states.PlayState.storyDifficulty = 0;
            states.PlayState.isStoryMode = checkIntro;
            if (checkIntro)
            {
                WeekData.reloadWeekFiles(true);
                var storyIndex = -1;
                for (i => weekId in WeekData.weeksList)
                {
                    var week = WeekData.weeksLoaded.get(weekId);
                    if (week != null && Lambda.exists(week.songs, row -> Paths.formatToSongPath(Std.string(row[0])) == songName))
                    {
                        storyIndex = i;
                        break;
                    }
                }
                if (storyIndex < 0) throw 'No Story Mode week contains ' + songName;
                states.PlayState.storyWeek = storyIndex;
                states.PlayState.storyPlaylist = [songName];
                WeekData.setDirectoryFromWeek(WeekData.getCurrentWeek());
            }
            states.PlayState.seenCutscene = !checkIntro;
            states.PlayState.chartingMode = false;
            states.PlayState.startOnTime = 0;
            ClientPrefs.data.gameplaySettings.set('botplay', true);
            states.PlayState.SONG = Song.loadFromJson(songName + Difficulty.getFilePath(0), songName);
            if (states.PlayState.SONG == null) throw 'Review chart is unavailable: ' + mode;
            next = new states.PlayState();
        }
        else
        {
            if (FlxG.sound.music == null) FlxG.sound.playMusic(Paths.music('freakyMenu'));
            next = switch (mode)
            {
                case 'menu': new states.MainMenuState();
                case 'story-mode': new states.StoryMenuState();
                case 'freeplay': new states.FreeplayState();
                case 'freeplay-psych': new states.FreeplayState_Psych();
                #if ACHIEVEMENTS_ALLOWED
                case 'awards': new states.AchievementsMenuState();
                #end
                case 'credits': new states.CreditsState();
                case 'codename': new states.CodenameModsState();
                #if MODS_ALLOWED
                case 'mods': new states.ModsMenuState();
                case 'mods-hub': new states.SereinModsHubState();
                #end
                case 'loading-screen': new SereinLoadingReviewState();
                case 'options': new states.SereinOptionsState();
                case 'options-picker': new states.SereinOptionsState(false, true);
                case 'editors': new states.editors.MasterEditorMenu();
                case 'character-editor': new states.editors.CharacterEditorState('bf', false);
                case 'stage-editor': new states.editors.StageEditorState();
                case 'chart-editor': new states.editors.ChartingState();
                case 'camera-editor': new states.editors.ChartingState(true, 'camera');
                case 'event-editor': new states.editors.ChartingState(true, 'event');
                case 'generator': new states.editors.ChartGeneratorState();
                #if SEREIN_3D
                case 'scene-preview': new states.editors.Scene3DPreviewState(true, false);
                #end
                default: throw 'Unknown review screen';
            };
        }
        var expected = Type.getClass(next);
        var entered:Void->Void = null;
        entered = function()
        {
            if (Type.getClass(FlxG.state) != expected) return;
            FlxG.signals.postStateSwitch.remove(entered);
            if (mode == 'options') { SereinOptionsReview.start(cast FlxG.state); return; }
            new FlxTimer().start(checkIntro ? 10 : song ? 15 : 3, function(_)
            {
                var ok = Type.getClass(FlxG.state) == expected && FlxG.state.members.length > 0;
                if (ok && mode == 'options-picker')
                {
                    var state:states.SereinOptionsState = cast FlxG.state;
                    var portraits = @:privateAccess state.pickerPortraits;
                    ok = portraits.length == 3 && portraits.filter(p -> p.visible).length == 3
                        && portraits[1].animation.getByName('idle').numFrames > 1;
                }
                if (ok && (mode == 'camera-editor' || mode == 'event-editor'))
                {
                    var chartEditor:states.editors.ChartingState = cast FlxG.state;
                    var selectedTab = @:privateAccess chartEditor.mainBox.selectedName;
                    ok = selectedTab == (mode == 'camera-editor' ? 'Event Lab' : 'Events');
                }
                var introPlaying:Null<Bool> = null;
                if (checkIntro) {
                    #if VIDEOS_ALLOWED
                    var video = states.PlayState.instance?.videoCutscene?.videoSprite?.bitmap;
                    introPlaying = video != null && video.isPlaying && video.time > 250 && video.bitmapData != null;
                    #else
                    introPlaying = false;
                    #end
                    ok = ok && introPlaying == true;
                }
                else if (song) ok = ok && states.PlayState.instance.boyfriend != null
                    && states.PlayState.instance.dad != null && FlxG.sound.music != null
                    && FlxG.sound.music.playing && Conductor.songPosition > 1000;
                var shaders = ok && song && checkShaders ? linkedStageShaders(states.PlayState.instance) : [];
                var scene3DReady:Null<Bool> = null;
                if (check3D)
                {
                    #if SEREIN_3D
                    var scene = states.PlayState.instance?.scene3D;
                    scene3DReady = scene != null && scene.ready && scene.modelState('portalCrystal') == 'ready'
                        && scene.modelState('satelliteCrystal') == 'ready' && !FlxG.renderBlit;
                    #else
                    scene3DReady = false;
                    #end
                    ok = ok && scene3DReady == true;
                }
                else if (checkShaders)
                {
                    var expectedShaders = switch (mode)
                    {
                        case 'bopeebo-erect', 'bopeebo-(pico-mix)', 'stress-(pico-mix)': ['CampaignLightShader'];
                        case 'darnell-(bf-mix)', 'lit-up-(bf-mix)': ['CampaignLightShader', 'RainShader'];
                        case 'lit-up': ['RainShader'];
                        default: [];
                    };
                    ok = ok && expectedShaders.length > 0 && Lambda.foreach(expectedShaders, shaders.contains);
                }
                var filename = ~/[^a-z0-9_-]/g.replace(mode, '_');
                File.saveContent(Path.join(['logs', 'review-' + filename + '.json']),
                    haxe.Json.stringify({ok:ok,mode:mode,state:Type.getClassName(expected),
                        source_commit:Sys.getEnv('GITHUB_SHA'),song_position_ms:song ? Conductor.songPosition : null,
                        renderer: FlxG.renderBlit ? 'blit' : 'tiles', linked_stage_shaders: shaders, scene_3d_ready:scene3DReady,
                        intro_video_playing:introPlaying,
                        full_song_tested:false,visual_offsets_verified:false,physical_android_tested:false}, null, '  '));
                if (!ok) Sys.exit(2);
                File.saveContent('serein-ci-review-ready.txt', mode);
            });
        };
        FlxG.signals.postStateSwitch.add(entered);
        if (song) states.LoadingState.loadAndSwitchState(cast next, true);
        else MusicBeatState.switchState(cast next);
        return true;
        #else
        return false;
        #end
    }

    #if desktop
    static function linkedStageShaders(play:states.PlayState):Array<String>
    {
        if (FlxG.renderBlit || FlxG.stage.context3D == null) return [];
        #if !lime_bgfx
        var gl = @:privateAccess FlxG.stage.context3D.gl;
        #end
        var candidates:Array<openfl.display.Shader> = [play.dad.shader, play.boyfriend.shader];
        if (play.camGame.filtersEnabled && play.camGame.filters != null)
            for (filter in play.camGame.filters)
                if (Std.isOfType(filter, openfl.filters.ShaderFilter))
                    candidates.push((cast filter:openfl.filters.ShaderFilter).shader);

        var linked:Array<String> = [];
        for (shader in candidates)
        {
            #if lime_bgfx
            @:privateAccess
            if (shader == null || shader.program == null || shader.program.__shaderProgram == null) continue;
            #else
            if (shader == null || shader.glProgram == null || gl.getProgramParameter(shader.glProgram, gl.LINK_STATUS) == 0) continue;
            #end
            var name = Type.getClassName(Type.getClass(shader)).split('.').pop();
            if (!linked.contains(name)) linked.push(name);
        }
        return linked;
    }
    #end
}

/** Explicit preview mode only: freeze progress to make the UI reviewable. */
private class SereinLoadingReviewState extends backend.MusicBeatState
{
    override function create():Void
    {
        super.create();
        var view = new objects.SereinLoadingView(FlxG.width, FlxG.height);
        view.setProgress(37, 100);
        add(view);
        var x = FlxG.width * 0.08, y = FlxG.height * 0.78;
        var width = Std.int(FlxG.width * 0.50);
        add(new flixel.FlxSprite(x, y).makeGraphic(width, 4, objects.SereinLoadingView.TRACK));
        add(new flixel.FlxSprite(x, y).makeGraphic(Std.int(width * 0.37), 4, objects.SereinLoadingView.BLUE));
    }
}
