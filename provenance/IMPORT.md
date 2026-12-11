# Source import provenance

The `import/serein-v2.0.1` branch preserves exactly the 3880 recovered archive paths and bytes at commit `4eb92bafcd3b2275b2d2956da027b83630207fae`. Every remote Git blob was checked against the validated local content before integration into develop.

The development branch retains the maintained English root README. The original source README remains byte-identical at `docs/upstream/README.imported-v2.0.1.md`, and at its original path on the import branch. Other imported source/resource paths retain their original bytes.

In `source-files.json`, `path` is the archive path and `repository_path` is its checkout location. Native files are preserved under `third_party/native/v2.0.1/` and mapped in `native-files.json`. `.gitattributes` disables line-ending conversion so imported hashes remain stable.

The damaged ZIP, its verified backup and the recovered ZIP remain in the local task archive/output directories. They are not committed as giant single Git blobs. Their fingerprints and all 120 restored entries are documented in RECOVERY_REPORT.md and recovery-manifest.json.

The import does not claim successful native compilation or interactive gameplay tests. Main remains unchanged until baseline verification.

## Large-file storage

Two supplied Android libApplicationMain.so binaries exceed GitHub's 100 MiB per-file limit. Their exact bytes are stored as deterministic lossless `.so.gz` files, with stored and decoded SHA-256 values in provenance/native-files.json. Windows files remain uncompressed. Run `python tools/restore_native_kit.py` after cloning, or `python tools/restore_native_kit.py --verify-only` to verify every stored payload without writing decoded files. Existing different files are never overwritten. This uses standard Python and no Git LFS service.
