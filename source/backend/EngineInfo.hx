package backend;

/** This is a user fork, not an upstream Psych Engine release. */
class EngineInfo
{
	public static inline var NAME:String = 'Serein Engine';
	public static inline var APP_VERSION:String = '2.0.1';
	public static inline var DISPLAY_VERSION:String = APP_VERSION;
	public static inline var VERSION:String = APP_VERSION;
	public static inline var REPOSITORY_URL:String = 'https://github.com/giova355/Serein-engine-v1.5';
	public static inline var RELEASES_URL:String = REPOSITORY_URL + '/releases';
	public static inline var SUPPORT_URL:String = REPOSITORY_URL + '/issues';
	static inline var RELEASE_METADATA_URL:String = 'https://raw.githubusercontent.com/giova355/Serein-engine-v1.5/refs/heads/feature/serein-v2.0.1-build20007/build20007/';
	public static inline var UPDATE_VERSION_URL:String = RELEASE_METADATA_URL + 'release-version.txt';
	public static inline var RELEASE_NOTES_URL:String = RELEASE_METADATA_URL + 'release-notes.txt';
	public static inline var UPSTREAM_VERSION:String = 'Plus Engine 1.3';
	public static inline var UPSTREAM_COMMIT:String = 'f8716b57ad46c54230af44384786c946407b3522';
}
