package backend;

/** This is a user fork, not an upstream Psych Engine release. */
class EngineInfo
{
	public static inline var NAME:String = 'Serein Engine';
	public static inline var APP_VERSION:String = '2.0.4';
	public static inline var BUILD_NUMBER:Int = 20014;
	public static inline var RELEASE_CHANNEL:String = 'candidate';
	public static inline var DISPLAY_VERSION:String = APP_VERSION;
	public static inline var VERSION:String = APP_VERSION;
	public static inline var REPOSITORY_SLUG:String = 'fTzPz/Serein-Engine';
	public static inline var REPOSITORY_URL:String = 'https://github.com/' + REPOSITORY_SLUG;
	public static inline var RELEASES_URL:String = REPOSITORY_URL + '/releases';
	public static inline var SUPPORT_URL:String = REPOSITORY_URL + '/issues';
	// Only publish stable update metadata after owner-approved acceptance.
	// Candidate branches never advertise themselves as stable releases.
	static inline var RELEASE_METADATA_URL:String = 'https://raw.githubusercontent.com/' + REPOSITORY_SLUG + '/refs/heads/main/docs/';
	public static inline var UPDATE_VERSION_URL:String = RELEASE_METADATA_URL + 'release-version.txt';
	public static inline var RELEASE_NOTES_URL:String = RELEASE_METADATA_URL + 'release-notes.txt';
	public static inline var UPSTREAM_VERSION:String = 'Plus Engine 1.3';
	public static inline var UPSTREAM_COMMIT:String = 'f8716b57ad46c54230af44384786c946407b3522';
}
