# Built-in mod converter

Reference: [BrenninhoTools/V-Converter v0.0.2](https://github.com/BrenninhoTools/V-Converter/releases/tag/v0.0.2), source tag `v0.0.2`, commit `f25116400e37ce8d00c0ea677959e8454b8a11e1`.

This implementation is native Haxe inside Serein. It does not bundle or launch the Kotlin application, connect to its gallery/server, or claim all of its features. Sparrow placement formulas are adapted under MIT; the copyright and license are included in the source, application resources and converted mod ZIP.

Open **Editor's -> Mod Converter**, or run `SereinEngine.exe --mod-converter`. Choose one V-Slice mod folder on desktop, or a ZIP on desktop/Android. Analysis runs in a worker thread. Export writes a new ZIP without changing the original folder/archive. Extract that ZIP into one folder under `mods/`.

Implemented:

- Detect a single V-Slice mod root, including a wrapper folder. Ambiguous multiple mods are rejected.
- Convert chart/metadata pairs, all difficulties and song variations. Song filenames use stable folder IDs.
- Map instrumental offsets and explicit compatible camera, animation and instant scroll/zoom events. Unsupported event values and easing are preserved in the report.
- Map OGG instrumentals, player/opponent vocals and variation suffixes; preserve unused audio.
- Copy images, music, sounds, fonts, video and shader resources without editing their bytes.
- Convert Sparrow character data using atlas frame dimensions, animation offsets and character slot anchors.
- Convert stage JSON with prop/character z ordering, transforms, animations, zoom and camera anchors.
- Convert level song lists into weeks, and add a hidden story week containing all converted songs/variations for freeplay.
- Produce a disposition for every input file, preserve original data and inactive script sources, and report script line numbers plus PC/Android port requirements.
- Read standard stored/deflated ZIPs, including data descriptors; reject path traversal, duplicate paths, unsupported compression and CRC mismatch. Write UTF-8 ZIP names one file at a time.

Limits are explicit: ZIP64/multi-disk/encrypted archives are unsupported; folder import is available for larger desktop inputs. ZIP extraction allows at most 20,000 entries, 128 MiB per expanded file and 1.5 GiB in total; export uses standard ZIP below 2 GB.

Not implemented: automatic HScript/Lua translation, Animate/packer character conversion, custom menu character props, gallery/co-editing/PlayTest, or complete Codename/Psych modpack conversion in this new screen. Psych/Codename chart conversion remains available in Chart Converter. Script, atlas and stage behaviors requiring manual work are listed rather than declared compatible.

Validation: 100 executable chart/mod/archive/manifest checks passed locally with Haxe 4.3.3; the mod tests also passed as compiled Neko bytecode. Native Haxe 4.3.7 builds run the same checks. These tests use fixtures; they do not establish gameplay compatibility for arbitrary real mods. Fresh EXE/APK and UI smoke results are tracked separately in Actions.
