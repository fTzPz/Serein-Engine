#!/usr/bin/env python3
"""Prepare the pinned Plus Java/Kotlin runtime and its actual Android dependencies."""
from pathlib import Path
import shutil,os,xml.etree.ElementTree as ET
from android_config import app_config,android_config
ROOT=Path(__file__).resolve().parents[1];p=ROOT/'export/release/android/bin'
app=app_config();locked=android_config()
app_title=app['title'];app_file=app['file']
app_version=app['version'];app_package=app['packageName']
app_build=app['build_number']
if not all(c.isalnum() or c in '._' for c in app_package+app_file):raise ValueError('Invalid application identifier')
if not all(c.isdigit() or c=='.' for c in app_version):raise ValueError('Invalid application version')
lime=Path((ROOT/'.haxelib/lime/.dev').read_text().strip())
shutil.copytree(ROOT/'source/mobile/android/java',p/'app/src/main/java',dirs_exist_ok=True)
shutil.copytree(lime/'templates/android/template/app/src/main/kotlin',p/'app/src/main/kotlin',dirs_exist_ok=True)
(p/'build.gradle.kts').write_text('''plugins {
    id("com.android.application") version "8.10.1" apply false
    id("com.android.library") version "8.10.1" apply false
    id("org.jetbrains.kotlin.android") version "2.2.20" apply false
    id("org.jetbrains.kotlin.plugin.compose") version "2.2.20" apply false
}
allprojects { repositories { google(); mavenCentral() } }
''')
(p/'settings.gradle.kts').write_text('''pluginManagement { repositories { google(); mavenCentral(); gradlePluginPortal() } }
rootProject.name="APP_FILE"
include(":app", ":deps:extension-api", ":deps:androidtools")
'''.replace('APP_FILE',app_file))
(p/'app/build.gradle.kts').write_text('''plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
}
android {
    namespace="APP_PACKAGE"
    compileSdk=36
    buildToolsVersion="36.0.0"
    defaultConfig {
        applicationId="APP_PACKAGE"
        minSdk=23;targetSdk=36;versionCode=20003;versionName="2.0.1"
        ndk {
            val supported = listOf("armeabi-v7a", "arm64-v8a")
            val single = providers.gradleProperty("sereinAbi").orNull
            require(single == null || single in supported) { "Unsupported Serein ABI" }
            abiFilters += if (single == null) supported else listOf(single)
        }
    }
    signingConfigs {
        if (System.getenv("SEREIN_KEYSTORE") != null) create("sereinRelease") {
            storeFile=file(System.getenv("SEREIN_KEYSTORE"))
            storePassword=System.getenv("SEREIN_KEYSTORE_PASSWORD")
            keyAlias=System.getenv("SEREIN_KEY_ALIAS")
            keyPassword=System.getenv("SEREIN_KEY_PASSWORD")
        }
    }
    buildTypes { release {
        isMinifyEnabled=false
        if (System.getenv("SEREIN_KEYSTORE") != null) signingConfig=signingConfigs.getByName("sereinRelease")
    } }
    buildFeatures { buildConfig=true;compose=true }
    compileOptions { sourceCompatibility=JavaVersion.VERSION_17;targetCompatibility=JavaVersion.VERSION_17 }
    kotlinOptions { jvmTarget="17" }
    packaging { jniLibs { useLegacyPackaging=true;keepDebugSymbols.add("**/*.so") } }
    androidResources { noCompress += listOf("ogg","mp3","wav","mp4") }
}
dependencies {
    implementation("androidx.activity:activity:1.10.1")
    implementation("androidx.core:core:1.15.0")
    implementation("androidx.documentfile:documentfile:1.1.0")
    implementation("androidx.appcompat:appcompat:1.7.0")
    implementation("com.google.android.material:material:1.12.0")
    implementation(platform("androidx.compose:compose-bom:2026.03.00"))
    implementation("androidx.activity:activity-compose:1.10.1")
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.material3:material3:1.4.0")
    implementation("androidx.compose.material:material-icons-extended")
    implementation("androidx.compose.foundation:foundation")
    implementation(project(":deps:extension-api"))
    implementation(project(":deps:androidtools"))
}
'''.replace('APP_PACKAGE',app_package).replace('versionCode=20003;versionName="2.0.1"',f'versionCode={app_build};versionName="{app_version}"'))
for name,namespace in [('extension-api','org.haxe.extension'),('androidtools','org.haxe.extension.androidtools')]:
 (p/'deps'/name/'build.gradle.kts').write_text('''plugins { id("com.android.library") }
android {
 namespace="NAMESPACE";compileSdk=36;buildToolsVersion="36.0.0"
 defaultConfig { minSdk=23 }
 compileOptions { sourceCompatibility=JavaVersion.VERSION_17;targetCompatibility=JavaVersion.VERSION_17 }
}
'''.replace('NAMESPACE',namespace)+('dependencies { implementation(project(":deps:extension-api"));implementation("androidx.core:core:1.15.0") }\n' if name=='androidtools' else ''))
(p/'gradle.properties').write_text('''org.gradle.jvmargs=-Xmx3072m -Dfile.encoding=UTF-8
org.gradle.workers.max=2
org.gradle.parallel=false
org.gradle.daemon=false
android.useAndroidX=true
android.nonTransitiveRClass=false
kotlin.compiler.execution.strategy=in-process
'''+('systemProp.javax.net.ssl.trustStore='+os.environ['SEREIN_JAVA_TRUSTSTORE']+'\n' if os.environ.get('SEREIN_JAVA_TRUSTSTORE') else ''))
(p/'local.properties').write_text('sdk.dir='+os.environ['ANDROID_SDK_ROOT']+'\n')
(p/'gradle/wrapper/gradle-wrapper.properties').write_text('distributionUrl=https\\://services.gradle.org/distributions/gradle-8.11.1-bin.zip\ndistributionSha256Sum='+locked['downloads']['gradle']['checksum']+'\n')
manifest=p/'app/src/main/AndroidManifest.xml';s=manifest.read_text().replace('android:theme="@android:style/Theme.NoTitleBar.Fullscreen"','android:theme="@style/LimeAppMainThemeFullscreen"')
if 'androidx.core.content.FileProvider' not in s:
 s=s.replace('</application>','''<activity android:name="org.haxe.lime.LimeCrashActivity" android:exported="false" android:process=":lime_crash" android:excludeFromRecents="true" android:theme="@style/LimeAppMainTheme" />
 <provider android:name="androidx.core.content.FileProvider" android:authorities="APP_PACKAGE.fileprovider" android:exported="false" android:grantUriPermissions="true">
 <meta-data android:name="android.support.FILE_PROVIDER_PATHS" android:resource="@xml/file_paths" />
 </provider>
 </application>'''.replace('APP_PACKAGE',app_package))
manifest.write_text(s)
ET.register_namespace('android','http://schemas.android.com/apk/res/android')
tree=ET.parse(manifest);document=tree.getroot();seen=set()
for permission in list(document.findall('uses-permission')):
 name=permission.get('{http://schemas.android.com/apk/res/android}name')
 if name in seen:document.remove(permission)
 else:seen.add(name)
document.find('application').attrib.pop('{http://schemas.android.com/apk/res/android}extractNativeLibs',None)
tree.write(manifest,encoding='utf-8',xml_declaration=True)
res=p/'app/src/main/res/values'
strings=ET.Element('resources');ET.SubElement(strings,'string',name='app_name').text=app_title
ET.ElementTree(strings).write(res/'strings.xml',encoding='utf-8',xml_declaration=True)
f=res/'themes.xml';s=f.read_text().replace('@android:style/Theme.Material.NoActionBar.Fullscreen','Theme.MaterialComponents.DayNight.NoActionBar').replace('@android:style/Theme.Material.NoActionBar','Theme.MaterialComponents.DayNight.NoActionBar');f.write_text(s)
print('Plus AndroidX runtime, Kotlin crash recovery, theme and file provider prepared')
