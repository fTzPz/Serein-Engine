#!/usr/bin/env python3
"""Package Lime's compiled Android project with SDK tools, without Gradle downloads.

This engine has only framework Java dependencies. Run after Lime has generated
the Android project and compiled both native architectures. A development signing
key is generated locally if absent; preserve it to install updates of that APK.
"""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import zipfile


def run(*args):
    subprocess.run([str(arg) for arg in args], check=True)


def main():
    root = Path(__file__).resolve().parents[1]
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", type=Path, default=root / "export/release/android/bin")
    parser.add_argument("--output", type=Path, default=root / "export/JSliceEngine-v2.apk")
    parser.add_argument("--keystore", type=Path, default=root / "android-development.keystore")
    parser.add_argument("--skip-native-example", action="store_true",
                        help="Keep the separately supplied Codename example pack in the PC release only")
    options = parser.parse_args()
    sdk = Path(os.environ.get("ANDROID_SDK_ROOT", os.environ.get("ANDROID_HOME", "")))
    java_home = Path(os.environ["JAVA_HOME"])
    build = sdk / "build-tools/36.0.0"
    android_jar = sdk / "platforms/android-36/android.jar"
    main_dir = options.project / "app/src/main"
    manifest = main_dir / "AndroidManifest.xml"
    if "ModImportActivity" not in manifest.read_text():
        raise RuntimeError("Mobile manifest missing: run lime update android first")
    libraries = sorted((main_dir / "jniLibs").glob("*/*.so"))
    for abi in ("armeabi-v7a", "arm64-v8a"):
        if not (main_dir / "jniLibs" / abi / "libApplicationMain.so").is_file():
            raise RuntimeError(f"Native engine missing for {abi}")
    options.output.parent.mkdir(parents=True, exist_ok=True)
    options.keystore.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="psych-apk-") as directory:
        temp = Path(directory)
        generated = temp / "generated"
        classes = temp / "classes"
        dex = temp / "dex"
        for folder in (generated, classes, dex):
            folder.mkdir()
        run(build / "aapt2", "compile", "--dir", main_dir / "res", "-o", temp / "resources.zip")
        run(build / "aapt2", "link", "-I", android_jar, "--manifest", manifest,
            "--min-sdk-version", "23", "--target-sdk-version", "36", "--java", generated,
            "-o", temp / "base.apk", "--auto-add-overlay", "-R", temp / "resources.zip")
        sources = sorted((main_dir / "java").rglob("*.java"))
        sources += sorted((options.project / "deps/extension-api/src/main/java").rglob("*.java"))
        sources += sorted(generated.rglob("*.java"))
        sources_file = temp / "java-sources.txt"
        sources_file.write_text("\n".join('"' + str(p).replace("\\", "\\\\") + '"' for p in sources))
        javac = java_home / "bin/javac"
        compiler = [javac] if javac.exists() else [java_home / "bin/java", "-m", "jdk.compiler/com.sun.tools.javac.Main"]
        run(*compiler, "-encoding", "UTF-8", "-source", "8", "-target", "8",
            "-classpath", android_jar, "-d", classes, "@" + str(sources_file))
        classes_jar = temp / "classes.jar"
        with zipfile.ZipFile(classes_jar, "w", zipfile.ZIP_DEFLATED) as archive:
            for path in sorted(classes.rglob("*.class")):
                archive.write(path, path.relative_to(classes).as_posix())
        run(java_home / "bin/java", "-cp", build / "lib/d8.jar", "com.android.tools.r8.D8",
            "--release", "--min-api", "23", "--lib", android_jar, "--output", dex, classes_jar)
        unsigned = temp / "unsigned.apk"
        shutil.copyfile(temp / "base.apk", unsigned)
        # Installation extracts native libraries. Compress them to keep the beta
        # smaller; keep audio/video streamable in the APK assets.
        streamable = {".ogg", ".mp3", ".wav", ".mp4"}
        with zipfile.ZipFile(unsigned, "a", zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
            for path in sorted(dex.glob("*.dex")):
                archive.write(path, path.name)
            assets_dir = main_dir / "assets"
            for path in sorted(assets_dir.rglob("*")):
                if path.is_file():
                    if options.skip_native_example and path.relative_to(assets_dir).as_posix().startswith("codename_mods/Codename-User-Files/"):
                        continue
                    if path.relative_to(assets_dir).as_posix().startswith("assets/videos/commercials/"):
                        continue
                    kind = zipfile.ZIP_STORED if path.suffix.lower() in streamable else zipfile.ZIP_DEFLATED
                    archive.write(path, "assets/" + path.relative_to(assets_dir).as_posix(), compress_type=kind)
            for path in libraries:
                archive.write(path, "lib/" + path.relative_to(main_dir / "jniLibs").as_posix(),
                              compress_type=zipfile.ZIP_DEFLATED)
        aligned = temp / "aligned.apk"
        run(build / "zipalign", "-P", "16", "-f", "4", unsigned, aligned)
        if not options.keystore.exists():
            run(java_home / "bin/keytool", "-genkeypair", "-noprompt", "-keystore", options.keystore,
                "-storepass", "android", "-keypass", "android", "-alias", "androiddebugkey",
                "-keyalg", "RSA", "-keysize", "2048", "-validity", "10000",
                "-dname", "CN=Psych Engine Android Development,O=Psych Engine,C=US")
        signed = temp / "signed.apk"
        run(java_home / "bin/java", "-jar", build / "lib/apksigner.jar", "sign",
            "--ks", options.keystore, "--ks-key-alias", "androiddebugkey", "--ks-pass", "pass:android",
            "--key-pass", "pass:android", "--v4-signing-enabled", "false", "--out", signed, aligned)
        run(java_home / "bin/java", "-jar", build / "lib/apksigner.jar", "verify", "--verbose", signed)
        run(build / "zipalign", "-c", "-P", "16", "4", signed)
        with zipfile.ZipFile(signed) as archive:
            bad = archive.testzip()
            if bad:
                raise RuntimeError("Corrupted APK entry: " + bad)
        staged_output = options.output.with_suffix(options.output.suffix + ".partial")
        with signed.open("rb") as incoming, staged_output.open("wb") as outgoing:
            shutil.copyfileobj(incoming, outgoing, length=1024 * 1024)
        os.replace(staged_output, options.output)
    print(f"APK ready: {options.output} ({options.output.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
