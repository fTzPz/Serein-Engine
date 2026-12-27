package serein.play;

/** Clip IDs are public script keys. Only these exact pairs can read a pack's song folder. */
class PackVideos {
    public static function tankIntro(song:String, mix:String, cursing:Bool):String {
        if (mix != '') {
            if (song != 'stress' || mix != 'pico') return null;
            return cursing ? 'stressPicoCutscene.mkv' : 'stressPicoCutsceneCensored.mkv';
        }
        return switch (song) {
            case 'ugh': 'ughCutscene.mkv';
            case 'guns': 'gunsCutscene.mkv';
            case 'stress': cursing ? 'stressCutscene.mkv' : 'stressCutsceneCensored.mkv';
            case 'stress-(pico-mix)', 'stress-pico-mix', 'stress-pico':
                cursing ? 'stressPicoCutscene.mkv' : 'stressPicoCutsceneCensored.mkv';
            default: null;
        };
    }

    public static function relative(song:String, mix:String, key:String):String {
        if (mix == 'pico' && song == 'stress') {
            return switch (key) {
                case 'stressPicoCutscene.mkv': 'pico/cutscene.mkv';
                case 'stressPicoCutsceneCensored.mkv': 'pico/cutscene-censored.mkv';
                default: null;
            };
        }
        if (mix != '') return null;
        return switch (key) {
            case 'ughCutscene.mkv' if (song == 'ugh'): 'cutscene.mkv';
            case 'gunsCutscene.mkv' if (song == 'guns'): 'cutscene.mkv';
            case 'stressCutscene.mkv' if (song == 'stress'): 'story/cutscene.mkv';
            case 'stressCutsceneCensored.mkv' if (song == 'stress'): 'story/cutscene-censored.mkv';
            case 'darnellCutscene' if (song == 'darnell'): 'story/cutscene.mp4';
            case 'darnellCutsceneCensored' if (song == 'darnell'): 'story/cutscene-censored.mp4';
            case '2hotCutscene' if (song == '2hot'): 'cutscene.mp4';
            case 'blazinCutscene' if (song == 'blazin'): 'cutscene.mp4';
            default: null;
        };
    }
}
