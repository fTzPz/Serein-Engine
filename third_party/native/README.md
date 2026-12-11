# Supplied native libraries

`v2.0.1/` preserves all 224 files from the owner-provided library ZIP without byte changes: 213 Windows and 11 Android files. The archive SHA-256 is `8f755754a17ca65f6f576d9bc38f461094dc71ed7fd4f8db882babedcbe014ab`.

All 210 PE files in the Windows directory identify as AMD64 (0x8664). This architecture check is not an ABI or runtime compatibility test. The kit contains Lime/VLC binaries and plugins; it is not a full Haxelib cache.

The original included notices are preserved. Dependency-specific Lime/VLC license and source-distribution requirements still need the full dependency/release audit; the kit's FNF license text is not treated as a blanket license for every native binary. Keep this repository private. No public binary release is prepared.

See `provenance/native-files.json` for original paths, repository paths, sizes, CRCs and SHA-256 values. Build setup must verify the selected dependency versions before consuming these binaries.

## Large-file storage

Two supplied Android libApplicationMain.so binaries exceed GitHub's 100 MiB per-file limit. Their exact bytes are stored as deterministic lossless `.so.gz` files, with stored and decoded SHA-256 values in provenance/native-files.json. Windows files remain uncompressed. Run `python tools/restore_native_kit.py` after cloning, or `python tools/restore_native_kit.py --verify-only` to verify every stored payload without writing decoded files. Existing different files are never overwritten. This uses standard Python and no Git LFS service.
