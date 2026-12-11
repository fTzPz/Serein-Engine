package backend.chartgen;

import backend.SongAudio;
import haxe.io.Bytes;
import haxe.io.Path;
import haxe.Json;
import sys.FileSystem;
import sys.io.File;

typedef GeneratedSongFile = {var path:String; var bytes:Bytes;}
typedef GeneratedSongPlan = {
    var mod:String;
    var slug:String;
    var chartPath:String;
    var files:Array<GeneratedSongFile>;
    var overwrites:Array<String>;
}

/** Save the chart and its actual audio together. Stage every file first, then
 * replace destinations; a failed commit restores the previous project. */
class GeneratedSongProject
{
    static var sequence:Int = 0;

    public static function component(value:String):String
    {
        if (value == null) throw 'Enter a project folder name.';
        value = StringTools.trim(value);
        if (value == '' || value == '.' || value == '..' || value.length > 100
            || ~/[\\\/:\x00-\x1f<>"|?*]/.match(value)
            || StringTools.endsWith(value, '.') || StringTools.endsWith(value, ' '))
            throw 'Use a single folder name without slashes or special filename characters.';
        var first = value.split('.')[0].toUpperCase();
        if (['CON', 'PRN', 'AUX', 'NUL', 'COM1', 'COM2', 'COM3', 'COM4', 'COM5', 'COM6', 'COM7', 'COM8', 'COM9',
            'LPT1', 'LPT2', 'LPT3', 'LPT4', 'LPT5', 'LPT6', 'LPT7', 'LPT8', 'LPT9'].indexOf(first) >= 0)
            throw 'That name is reserved by Windows. Choose another folder name.';
        return value;
    }

    public static function plan(root:String, mod:String, slug:String, song:Dynamic, audio:Map<String, Bytes>):GeneratedSongPlan
    {
        mod = component(mod); slug = component(slug);
        if (root == null || root == '' || song == null) throw 'A generated chart and a writable mods folder are required.';
        if (song.audioMode != 'mixed' && song.audioMode != 'split') throw 'The generated chart has no audio mode.';
        var directory = Path.join([root, mod]);
        var chartPath = Path.join([directory, 'data', slug, slug + '.json']);
        var result:GeneratedSongPlan = {mod:mod, slug:slug, chartPath:chartPath, files:[], overwrites:[]};
        function append(path:String, bytes:Bytes):Void
        {
            if (FileSystem.exists(path))
            {
                if (FileSystem.isDirectory(path)) throw 'A folder blocks this file: ' + path;
                result.overwrites.push(path);
            }
            result.files.push({path:path, bytes:bytes});
        }
        append(chartPath, Bytes.ofString(Json.stringify({song:song}, null, '\t') + '\n'));
        var roles = song.audioMode == 'mixed' ? ['inst', 'mixed'] : ['inst', 'player', 'opponent', 'girlfriend'];
        var vocalCount = 0;
        for (role in roles)
        {
            var bytes = audio.get(role);
            if (bytes == null)
            {
                if (role == 'inst' || role == 'mixed') throw 'Missing required audio: ' + SongAudio.fileName(role);
                continue;
            }
            AudioAnalysis.inspectOgg(bytes);
            if (role != 'inst') vocalCount++;
            append(Path.join([directory, 'song', slug, SongAudio.fileName(role)]), bytes);
        }
        if (vocalCount == 0) throw 'Load at least one vocal track before saving.';

        // A separate generated week exposes the song in Freeplay. Existing
        // authored week/pack metadata remains owned by the user's editors.
        var weekPath = Path.join([directory, 'weeks', 'serein-generated-' + slug + '.json']);
        if (!FileSystem.exists(weekPath))
            append(weekPath, Bytes.ofString(Json.stringify({songs:[[song.song, 'face', [98, 217, 243]]],
                weekCharacters:[song.player2, song.player1, song.gfVersion], weekBackground:'stage', weekBefore:'',
                storyName:'Generated: ' + song.song, weekName:song.song, startUnlocked:true, hiddenUntilUnlocked:false,
                hideStoryMode:true, hideFreeplay:false, difficulties:'Normal'}, null, '\t') + '\n'));
        var packPath = Path.join([directory, 'pack.json']);
        if (!FileSystem.exists(packPath))
            append(packPath, Bytes.ofString(Json.stringify({name:mod, description:'Charts created with the Serein Chart Generator.',
                restart:false, runsGlobally:false, color:[98, 217, 243]}, null, '\t') + '\n'));
        return result;
    }

    public static function commit(plan:GeneratedSongPlan, allowOverwrite:Bool = false):String
    {
        if (plan == null || plan.files.length == 0) throw 'There is no project to save.';
        if (!allowOverwrite)
            for (file in plan.files) if (FileSystem.exists(file.path)) throw 'Confirm replacement before overwriting ' + file.path;
        var token = Std.string(Date.now().getTime()) + '-' + (++sequence);
        var staged:Array<{path:String, temporary:String, backup:String, previous:Bool, installed:Bool}> = [];
        try
        {
            for (file in plan.files)
            {
                var item = {path:file.path, temporary:file.path + '.serein-pending-' + token,
                    backup:file.path + '.serein-previous-' + token, previous:false, installed:false};
                FileSystem.createDirectory(Path.directory(file.path));
                staged.push(item);
                File.saveBytes(item.temporary, file.bytes);
                if (FileSystem.stat(item.temporary).size != file.bytes.length) throw 'Incomplete file write: ' + file.path;
            }
            for (item in staged)
            {
                if (FileSystem.exists(item.path))
                {
                    if (FileSystem.isDirectory(item.path)) throw 'A folder blocks the project file: ' + item.path;
                    FileSystem.rename(item.path, item.backup); item.previous = true;
                }
                FileSystem.rename(item.temporary, item.path); item.installed = true;
            }
        }
        catch (error:Dynamic)
        {
            var rollbackErrors:Array<String> = [];
            staged.reverse();
            for (item in staged)
            {
                try
                {
                    if (item.installed && FileSystem.exists(item.path)) FileSystem.deleteFile(item.path);
                    if (item.previous && FileSystem.exists(item.backup)) FileSystem.rename(item.backup, item.path);
                    if (FileSystem.exists(item.temporary)) FileSystem.deleteFile(item.temporary);
                }
                catch (_:Dynamic) rollbackErrors.push(item.backup);
            }
            throw Std.string(error) + (rollbackErrors.length == 0 ? '' : '\nRecovery copies remain at: ' + rollbackErrors.join(', '));
        }
        for (item in staged) if (item.previous) try FileSystem.deleteFile(item.backup) catch (_:Dynamic) {}
        return plan.chartPath;
    }
}
