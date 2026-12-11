package backend;

/** Apply saved display settings at the same boundary for both options menus. */
class SettingsRuntime
{
    public static function apply():Void
    {
        ClientPrefs.normalizeFPSCounterPrefs();
        ClientPrefs.applyFramePacing();
        if (Main.fpsVar != null) Main.fpsVar.applyPrefs();
        FlxG.sound.defaultMusicGroup.volume = FlxMath.bound(ClientPrefs.data.musicVolume, 0, 1);
        FlxG.sound.defaultSoundGroup.volume = FlxMath.bound(ClientPrefs.data.sfxVolume, 0, 1);
    }
}
