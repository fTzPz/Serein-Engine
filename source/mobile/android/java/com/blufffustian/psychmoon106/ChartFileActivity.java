package com.blufffustian.psychmoon106;

/** JNI compatibility for existing Serein converter scripts; the Activity lives in org.serein.engine. */
@Deprecated
public final class ChartFileActivity {
    private ChartFileActivity() {}
    public static void openJson() { org.serein.engine.ChartFileActivity.openJson(); }
    public static void openZip() { org.serein.engine.ChartFileActivity.openZip(); }
    public static void saveZip(String path) { org.serein.engine.ChartFileActivity.saveZip(path); }
    public static String takeResult() { return org.serein.engine.ChartFileActivity.takeResult(); }
    public static void openAudio() { org.serein.engine.ChartFileActivity.openAudio(); }
    public static void openAudioFile(String token) { org.serein.engine.ChartFileActivity.openAudioFile(token); }
    public static void openJsonFile(String token) { org.serein.engine.ChartFileActivity.openJsonFile(token); }
    public static void saveFile(String path, String name, String mime, String token) { org.serein.engine.ChartFileActivity.saveFile(path, name, mime, token); }
    public static void saveJson(String path, String name, String token) { org.serein.engine.ChartFileActivity.saveJson(path, name, token); }
    public static String takeRequestResult(String token) { return org.serein.engine.ChartFileActivity.takeRequestResult(token); }
    public static void cancelRequest(String token) { org.serein.engine.ChartFileActivity.cancelRequest(token); }
}
