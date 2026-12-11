package serein.converter;

import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;

/** Expose an extracted FNFC package through the V-Slice mod converter's paths. */
class FnfcImport {
    public static function index(root:String, files:Array<String>):{name:String, paths:Map<String, String>} {
        var available:Map<String, String> = [];
        for (file in files) available.set(file.toLowerCase(), file);

        function read(file:String):Dynamic {
            var actual = available.get(file.toLowerCase());
            if (actual == null) throw 'FNFC is missing ' + file;
            var path = Path.join([root, actual]);
            if (FileSystem.stat(path).size > 64 * 1024 * 1024) throw 'FNFC JSON exceeds 64 MiB: ' + file;
            return ChartConverter.parse(File.getContent(path));
        }

        var manifest = read('manifest.json');
        var id = identifier(manifest.songId, 'song ID');
        if (manifest.version != null && !~/^1\.[0-9]+\.[0-9]+$/.match(Std.string(manifest.version)))
            throw 'Unsupported FNFC manifest version: ' + Std.string(manifest.version);

        var defaultMetadata = read(id + '-metadata.json');
        if (defaultMetadata.playData == null) throw 'FNFC song metadata is missing playData.';
        var variations = [''];
        for (value in ModContent.list(defaultMetadata.playData.songVariations)) {
            var variation = identifier(value, 'variation');
            if (variation != 'default' && !variations.contains(variation)) variations.push(variation);
        }

        var mapped:Map<String, String> = [];
        var used:Map<String, Bool> = [];
        var chartFolder = 'data/songs/' + id + '/';
        var audioFolder = 'songs/' + id + '/';
        function map(source:String, destination:String):Void {
            var actual = available.get(source.toLowerCase());
            if (actual == null) return;
            mapped.set(destination, actual);
            used.set(actual, true);
        }

        for (variation in variations) {
            var suffix = variation == '' ? '' : '-' + variation;
            var chart = id + '-chart' + suffix + '.json';
            var meta = id + '-metadata' + suffix + '.json';
            if (!available.exists(chart.toLowerCase())) throw 'FNFC is missing ' + chart;
            var metadata = variation == '' ? defaultMetadata : read(meta);
            if (metadata.playData == null) throw 'FNFC song metadata is missing playData: ' + meta;
            map(chart, chartFolder + chart);
            map(meta, chartFolder + meta);

            var characters = metadata.playData.characters;
            var instrumental = characters == null ? '' : ModContent.text(characters.instrumental);
            var instSuffix = instrumental == '' ? '' : '-' + identifier(instrumental, 'instrumental ID');
            map('Inst' + instSuffix + '.ogg', audioFolder + 'Inst' + suffix + '.ogg');
            // FNFC applies the variation suffix after the vocal ID. Its legacy shared track has no suffix.
            for (role in ['player', 'opponent']) {
                var voices = characters == null ? null : Reflect.field(characters, role + 'Vocals');
                if (voices == null) {
                    var character = characters == null ? null : Reflect.field(characters, role);
                    voices = [ModContent.text(character, role == 'player' ? 'bf' : 'dad')];
                }
                for (voice in ModContent.list(voices)) {
                    var file = 'Voices-' + identifier(voice, 'vocal ID') + suffix + '.ogg';
                    map(file, audioFolder + file);
                }
            }
            map('Voices.ogg', audioFolder + 'Voices' + suffix + '.ogg');
        }

        for (file in files) {
            if (!used.exists(file)) mapped.set('fnfc-source/' + file, file);
        }
        return {name:ModContent.text(defaultMetadata.songName, id), paths:mapped};
    }

    static function identifier(value:Dynamic, label:String):String {
        if (!Std.isOfType(value, String)) throw 'Invalid FNFC ' + label;
        var id:String = cast value;
        if (ModArchive.safe(id) != id || id.indexOf('/') != -1) throw 'Invalid FNFC ' + label + ': ' + id;
        return id;
    }
}
