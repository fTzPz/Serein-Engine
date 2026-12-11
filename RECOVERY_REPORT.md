# Serein Engine v2.0.1 — Recovery Report

Date: 2026-12-11. Recovery result: **all 120 damaged entries reconstructed and validated against their original ZIP sizes and CRC-32 values**. The repository/source import has since completed. The original Windows build remains unverified.

## Deliverables

- `SereinEngine-v2.0.1-Recovered-Source.zip`: separate, fully CRC-valid source archive containing the original 3880 paths.
- `Serein-Engine-Recovered/`: extracted recovered project. Original historical documentation is retained unchanged.
- `Serein-Engine-v2.0.1-Libraries.zip`: unchanged, verified native-library archive.
- `recovery/provenance/recovery-manifest.json`: per-file donors, immutable revisions where available, transformations, SHA-256 values, and every changed header/payload interval.
- `recovery/provenance/recovered-files-sha256.json`: SHA-256, CRC-32 and size for all 3880 recovered-project files.
- `recovery/provenance/licenses/` and `recovery/provenance/license-sources.json`: retained upstream license texts and their provenance.
- `recovery/validation/`: raw checks, logs, static-audit results and reconciliation evidence.
- `recovery/audio-fragments/`: explicitly incomplete diagnostic WAV prefixes. These are not original audio and are not used in the recovered source ZIP.

## Downloads and backup

Both archives were downloaded in the local Windows x64 environment. The Drive connector rejected the 657 MB source ZIP with HTTP 413 because its per-file limit is 268435456 bytes. Direct gdown downloading succeeded. The library ZIP was downloaded separately.

| File | Bytes | SHA-256 | Result |
| --- | ---: | --- | --- |
| Original source ZIP | 657074333 | `e75e48e4623f11be1f3bd1f8b73b47146da3c83ea8f0ef7bea28c555734bcb30` | Matches Drive size, SHA-256 and MD5; ZIP damaged |
| Original source backup | 657074333 | `e75e48e4623f11be1f3bd1f8b73b47146da3c83ea8f0ef7bea28c555734bcb30` | Separate byte-identical backup verified |
| Recovered source ZIP | 657074333 | `b6db31c40a38057bdcce519ad6945e890e510a2889e590c9fc6de26855a4bbbf` | All 3880 entries pass CRC |
| Library ZIP | 172157383 | `8f755754a17ca65f6f576d9bc38f461094dc71ed7fd4f8db882babedcbe014ab` | Matches Drive; all 224 entries pass CRC |

The original source MD5 is `b2b9c68fd48cc9ab74b4cdc8de954bec`; the library MD5 is `73fe613a64862574a15b2ab8c07c2948`. Matching Drive fingerprints establish download fidelity, not the health of the provided source ZIP.

The original ZIP and its backup are retained at:

```text
C:\Users\phear\Documents\Codex\2026-12-11\readme-md-building-md-contributing-md\work\downloads\SereinEngine-v2.0.1-Full-Source.zip
C:\Users\phear\Documents\Codex\2026-12-11\readme-md-building-md-contributing-md\work\downloads\backups\SereinEngine-v2.0.1-Full-Source.original.zip
```

## Damage analysis

The central directory was intact. All 3880 entries use ZIP_STORED, so file data boundaries can be derived independently from the central offsets and declared lengths. Archive paths passed traversal, Windows reserved-name, duplicate and case-collision checks.

- 3760 entries originally passed CRC checks and were preserved byte-for-byte.
- 118 local headers were unavailable; no matching local headers were found elsewhere in the archive.
- Two additional OGG entries retained readable headers but had incorrect payload CRCs.
- 116 damaged payloads were entirely zero. Four OGG payloads retained a prefix or suffix.
- Damaged entries declare 68945072 content bytes in total.

Two long runs of zero bytes were found, using zero-based offsets and exclusive end positions:

| Start | End | Length |
| ---: | ---: | ---: |
| 219024777 | 237632128 | 18607351 |
| 438049554 | 486796160 | 48746606 |

These are overwritten data regions, not merely missing directory records. Header reconstruction alone cannot regenerate their original contents.

Damaged file types: 76 OGG, 34 JSON, 6 GLSL fragment shaders, 2 runtime Haxe scripts, 1 dialogue XML and 1 text document.

## Recovery methods and actual results

### Central-directory header reconstruction

The canonical local-header representation matched all 3760 intact entries. A separate diagnostic ZIP was created by reconstructing the 118 missing headers from the central metadata. All entries then became addressable, but all 120 damaged payloads still failed CRC. Python and 7-Zip agreed. The diagnostic archive remains under `work/recovery/` and is not presented as a healthy original.

### 7-Zip

Official portable 7-Zip 26.06 was used. The original source test exited 2 with 120 errors. The header-reconstructed diagnostic also exited 2 with 120 CRC errors. The final recovered source test exited 0 and reported 3880 files with no archive errors. The logs are retained.

### Info-ZIP zip -FF

Info-ZIP 3.0 was obtained from the official MSYS2 package repository. Its package SHA-256 was checked against the repository database before use. `zip -FF original.zip --out diagnostic.zip` exited 0, but its log reported the 118 missing local entries. Independent 7-Zip testing of that output still failed on both damaged OGG files. A successful zip -FF exit code was therefore **not** accepted as a successful complete recovery.

### Direct payload extraction and audio salvage

The central directory and adjacent entry offsets allowed all 120 raw damaged data ranges to be copied separately for analysis, without pretending that zero-filled bytes were valid original content.

Ogg page checksums were validated before decoding surviving data. The resultsNORMAL stream retained 53 complete beginning pages; a 19.470-second WAV prefix was decoded. The Satin Panties Erect opponent-vocal stream retained 174 complete beginning pages; a 71.853-second WAV prefix was decoded. Neither prefix contained a valid original end page. Two other partially surviving OGG files had intact suffix pages but no original codec headers.

These fragments were labeled PARTIAL_PREFIX and kept outside the project. Later, complete donor OGG files matched the original sizes and CRCs, so the final archive uses the complete matching files, not these fragments or re-encoded approximations.

### Identical donors and text restoration

Every accepted donor had to match the original entry's size and CRC-32. Upstream downloads were additionally checked against their Git blob SHA-1, and against Git LFS SHA-256 where applicable. When several donors matched an entry, their recovered SHA-256 values also had to agree.

| Method | Files |
| --- | ---: |
| Intact same-archive duplicates | 4 |
| Exact upstream bytes | 85 |
| Current/pinned upstream text with CRLF restored | 20 |
| Historical upstream text with CRLF restored | 10 |
| Intact same-archive text with CRLF restored | 1 |
| **Total** | **120** |

Text transformations were limited to deterministic LF/CRLF normalization. No text fields, script logic, shader code, timestamps or CRC values were invented to force a match. Both runtime Haxe scripts and all six damaged shaders were recovered under the original size/CRC criteria.

### Library archive search

The library ZIP contains 213 Windows and 11 Android files: native binaries and VLC plugins, totaling 489163354 uncompressed bytes. None of the damaged entries has a matching file name or even a matching declared byte size in that archive. It supplied no donor for the 120 damaged entries. It is not a full Haxelib dependency cache.

## Engine lineage and source provenance

`Project.xml`, `SOURCE_BUILD.json` and `source/backend/EngineInfo.hx` identify the supplied source as Serein Engine 2.0.1, build 20011. EngineInfo declares the direct upstream as Plus Engine 1.3 at commit `f8716b57ad46c54230af44384786c946407b3522`. The [Plus Engine project](https://github.com/LeninAsto/FNF-PlusEngine) identifies its Psych Engine 1.0.4 lineage. The source also contains P-Slice components, Codename compatibility code and base-game resources. It is not an unmodified Psych Engine checkout.

Recovery sources were:

- [Plus Engine at the declared upstream revision](https://github.com/LeninAsto/FNF-PlusEngine/tree/f8716b57ad46c54230af44384786c946407b3522).
- [P-Slice at the supplied provenance revision](https://github.com/Psych-Slice/P-Slice/tree/500e3ef25c44737ae85cb1e6e2184c5edb24bcc7).
- [P-Slice revision containing the Pico player and alternate album definitions](https://github.com/Psych-Slice/P-Slice/tree/98e75a5af375b42e5adc5cc9e0b8459fa5f2a413), accepted only after matching the original checksums.
- [Funkin assets](https://github.com/FunkinCrew/funkin.assets/tree/724eba9de9e76761d9cefd52169926bc51c760a5), plus specific earlier file revisions recorded in the manifest.
- [Codename Engine](https://github.com/CodenameCrew/CodenameEngine/tree/cb28cbd68105b6ab47752fe3addf5e1fc53a118b), for checksum-matching song resources and scripts.

The historical Serein URL embedded in EngineInfo returned 404 through the connected GitHub service. That does not prove that the repository was deleted. No unavailable Serein file was replaced solely because another engine had a similarly named file.

Original license and attribution files were preserved. Upstream license texts were also saved as sidecars. The Funkin assets license states that the assets are proprietary and restricts public redistribution; this recovery creates local task deliverables and does not publish a public asset distribution. Repository visibility remains private. An engine source license is not treated as a blanket license for its assets.

## Final archive differences and validation

The final ZIP has the same 3880 names, entry order and total byte size as the damaged input. The original central directory, CRC metadata, timestamps and untouched regions were retained. Only the 118 damaged local-header regions and 120 damaged payload regions were patched. No new file was inserted into this ZIP and no original entry was removed.

- All 3880 entries passed Python CRC verification.
- Independent 7-Zip testing passed with exit code 0.
- All 3760 originally healthy file SHA-256 values remained unchanged.
- All 120 restored entries matched their original sizes and CRC-32 values.
- Every byte outside the documented patch intervals was compared and remained unchanged.
- Original input and backup SHA-256 values remained unchanged.
- All 1599452 surviving payload bytes outside the zero-filled spans matched the reconstructed contents.
- Both initially CRC-failing complete OGG files decoded fully with FFmpeg exit code 0 and no diagnostics.

The recovered SHA-256 is `b6db31c40a38057bdcce519ad6945e890e510a2889e590c9fc6de26855a4bbbf`. A cryptographic comparison with the undamaged original is unavailable: the original ZIP records CRC-32, not the pre-damage SHA-256 of each lost entry. Donor hashes and the reconstructed file hashes are recorded so the result can be checked against a healthy original if one becomes available. CRC matching is not described as proof of cryptographic identity with an unavailable original.

## Compilation-critical versus runtime resources

All 534 Haxe files under `source/` passed the original archive CRC checks; no compile-time source file or Project.xml record was among the damaged entries. The two damaged `.hx` files were external Stress song/cutscene scripts under `assets/`, loaded as runtime content. GLSL files, charts, audio, player/freeplay registry data and music metadata affect runtime features; their absence would not be acceptable for a complete baseline even if a compiler could produce an executable. The text readme is documentation only.

All 120 damaged entries are now restored under the stated acceptance criteria. This is not a claim that native compilation, shader compilation, script execution or gameplay has succeeded.

## Checks on the healthy/recovered source

| Check | Actual result |
| --- | --- |
| Haxe compiler | Official Windows 4.3.7 binary unpacked locally; pinned ZIP hash matched; version command returned 4.3.7 |
| Production Startup/ScriptDiagnostics helper test | 14 checks passed under the Haxe interpreter; this did not launch the game |
| Existing content/conversion unit tests | 6 tests run: 5 passed, 1 skipped because the original P-Slice provenance manifest is absent |
| Raw Windows static content audit | Parsed 697 JSON files; cataloged 181 runtime charts, 16 weeks, 50 characters, 22 stages, 39 scripts and 35 shaders |
| Static audit exit status | 1: raw output contains 18 error-level findings, 65 warnings and 13 informational findings |
| Review of all 18 error-level findings | Each claimed missing stage renderer is actually registered in grouped `switch (curStage)` cases in PlayState.hx and has an existing class source; recorded as static-auditor false positives |
| Remaining 65 warning-level findings | Require follow-up; they have not been marked resolved or equated with confirmed runtime defects |
| Secret-marker preflight | No matching common token/private-key marker found by the recorded preliminary text scan; not a comprehensive secret audit |
| Full Windows x64 game compilation | NOT ATTEMPTED |
| Game launch, menus, Story Mode, Freeplay, settings, saves, gameplay, editors, mods, Lua/HScript, shaders, fullscreen, long session | NOT RUN |

The original static-audit failure and its logs are retained. The source was not modified to hide the failure. Initial Windows Python execution also exposed an encoding limitation in the bundled audit tool; UTF-8 mode allowed it to run without altering the source.

## Files still required from the original project folder

**None of the 120 damaged entries remains unresolved under the original ZIP size/CRC acceptance criteria.** No unique Serein file remains replaced by a random analogue or a placeholder.

For stronger independent authenticity verification, an intact original ZIP or the original per-file SHA-256 manifest is still useful. It is not being represented as available. Native dependency setup, a real Windows build and runtime testing remain separate tasks.

## Repository and phase status

The private repository is [fTzPz/Serein-Engine](https://github.com/fTzPz/Serein-Engine). Local Git is authenticated. The exact recovered source is preserved on `import/serein-v2.0.1` at [4eb92ba](https://github.com/fTzPz/Serein-Engine/commit/4eb92bafcd3b2275b2d2956da027b83630207fae), with all 3880 remote Git blobs verified against the validated local bytes.

Develop integrates those files with maintained English documentation and all 224 supplied native-library files. The original source README is preserved separately and all other original source/resource bytes remain unchanged. Main and previous documentation history are retained. See provenance/IMPORT.md and the per-file manifests.

Phase 1 repository/source import is complete; Phase 2 full source audit is in progress. No full native game compilation or interactive test has been claimed. No next release number, force push, visibility change or paid action occurred.

## Complete damaged-entry inventory

Every row below is restored and passes its original expected size and CRC. Exact donors and hashes are in `recovery/provenance/recovery-manifest.json`.

| # | Original path | Bytes | File type | Original damage | Recovery method |
| ---: | --- | ---: | --- | --- | --- |
| 1 | `assets/shared/music/resultsNORMAL-pico/resultsNORMAL-pico-metadata.json` | 256 | JSON data | Local header unavailable | Historical upstream + CRLF |
| 2 | `assets/shared/music/resultsNORMAL-pico/resultsNORMAL-pico.ogg` | 1148596 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 3 | `assets/shared/music/resultsNORMAL/resultsNORMAL.ogg` | 394963 | Ogg audio | CRC mismatch | Verified upstream bytes |
| 4 | `assets/shared/music/resultsPERFECT-pico/resultsPERFECT-pico-intro.ogg` | 919471 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 5 | `assets/shared/music/resultsPERFECT-pico/resultsPERFECT-pico-metadata.json` | 268 | JSON data | Local header unavailable | Historical upstream + CRLF |
| 6 | `assets/shared/music/resultsPERFECT-pico/resultsPERFECT-pico.ogg` | 1141957 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 7 | `assets/shared/music/resultsPERFECT/resultsPERFECT-metadata.json` | 262 | JSON data | Local header unavailable | Upstream + CRLF restoration |
| 8 | `assets/shared/music/resultsPERFECT/resultsPERFECT.ogg` | 398306 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 9 | `assets/shared/music/resultsSHIT-pico/resultsSHIT-pico-metadata.json` | 255 | JSON data | Local header unavailable | Historical upstream + CRLF |
| 10 | `assets/shared/music/resultsSHIT-pico/resultsSHIT-pico.ogg` | 648346 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 11 | `assets/shared/music/resultsSHIT/resultsSHIT-intro.ogg` | 238352 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 12 | `assets/shared/music/resultsSHIT/resultsSHIT-metadata.json` | 259 | JSON data | Local header unavailable | Upstream + CRLF restoration |
| 13 | `assets/shared/music/resultsSHIT/resultsSHIT.ogg` | 1686005 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 14 | `assets/shared/music/stayFunky/stayFunky-intro.ogg` | 85962 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 15 | `assets/shared/music/stayFunky/stayFunky-metadata.json` | 245 | JSON data | Local header unavailable | Upstream + CRLF restoration |
| 16 | `assets/shared/music/stayFunky/stayFunky.ogg` | 1533344 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 17 | `assets/shared/music/tea-time.ogg` | 7844067 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 18 | `assets/shared/readme.txt` | 76 | Text documentation | Local header unavailable | Same-archive text + CRLF |
| 19 | `assets/shared/registry/players/bf.json` | 6315 | JSON data | Local header unavailable | Upstream + CRLF restoration |
| 20 | `assets/shared/registry/players/pico.json` | 3618 | JSON data | Local header unavailable | Upstream + CRLF restoration |
| 21 | `assets/shared/registry/ui/freeplay/albums/expansion1.json` | 208 | JSON data | Local header unavailable | Historical upstream + CRLF |
| 22 | `assets/shared/registry/ui/freeplay/albums/expansion2.json` | 208 | JSON data | Local header unavailable | Historical upstream + CRLF |
| 23 | `assets/shared/registry/ui/freeplay/albums/volume1.json` | 190 | JSON data | Local header unavailable | Historical upstream + CRLF |
| 24 | `assets/shared/registry/ui/freeplay/albums/volume2.json` | 190 | JSON data | Local header unavailable | Historical upstream + CRLF |
| 25 | `assets/shared/registry/ui/freeplay/albums/volume2alt.json` | 205 | JSON data | Local header unavailable | Upstream + CRLF restoration |
| 26 | `assets/shared/registry/ui/freeplay/albums/volume3.json` | 190 | JSON data | Local header unavailable | Historical upstream + CRLF |
| 27 | `assets/shared/registry/ui/freeplay/albums/volume4.json` | 190 | JSON data | Local header unavailable | Historical upstream + CRLF |
| 28 | `assets/shared/registry/ui/freeplay/styles/bf.json` | 313 | JSON data | Local header unavailable | Upstream + CRLF restoration |
| 29 | `assets/shared/registry/ui/freeplay/styles/pico.json` | 333 | JSON data | Local header unavailable | Historical upstream + CRLF |
| 30 | `assets/shared/shaders/adjustColor.frag` | 1019 | GLSL shader | Local header unavailable | Upstream + CRLF restoration |
| 31 | `assets/shared/shaders/gaussianBlur.frag` | 4755 | GLSL shader | Local header unavailable | Upstream + CRLF restoration |
| 32 | `assets/shared/shaders/grayscale.frag` | 1097 | GLSL shader | Local header unavailable | Upstream + CRLF restoration |
| 33 | `assets/shared/shaders/hsv.frag` | 1222 | GLSL shader | Local header unavailable | Upstream + CRLF restoration |
| 34 | `assets/shared/shaders/mosaic.frag` | 202 | GLSL shader | Local header unavailable | Upstream + CRLF restoration |
| 35 | `assets/shared/shaders/wiggle.frag` | 2199 | GLSL shader | Local header unavailable | Upstream + CRLF restoration |
| 36 | `assets/shared/sounds/ANGRY.ogg` | 5204 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 37 | `assets/shared/sounds/ANGRY_TEXT_BOX.ogg` | 39236 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 38 | `assets/shared/sounds/CS_Lights.ogg` | 64341 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 39 | `assets/shared/sounds/CS_confirm.ogg` | 36359 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 40 | `assets/shared/sounds/CS_hihat.ogg` | 39328 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 41 | `assets/shared/sounds/CS_locked.ogg` | 15714 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 42 | `assets/shared/sounds/CS_select.ogg` | 15854 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 43 | `assets/shared/sounds/CS_unlock.ogg` | 171982 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 44 | `assets/shared/sounds/GF_1.ogg` | 9094 | Ogg audio | Local header unavailable | Same-archive duplicate |
| 45 | `assets/shared/sounds/GF_2.ogg` | 9125 | Ogg audio | Local header unavailable | Same-archive duplicate |
| 46 | `assets/shared/sounds/GF_3.ogg` | 9862 | Ogg audio | Local header unavailable | Same-archive duplicate |
| 47 | `assets/shared/sounds/GF_4.ogg` | 9671 | Ogg audio | Local header unavailable | Same-archive duplicate |
| 48 | `assets/shared/sounds/JingleBB.ogg` | 102026 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 49 | `assets/shared/sounds/JinglePessy.ogg` | 371753 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 50 | `assets/shared/sounds/JingleRiver.ogg` | 115674 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 51 | `assets/shared/sounds/JingleShadow.ogg` | 141479 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 52 | `assets/shared/sounds/Metronome_Tick.ogg` | 7012 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 53 | `assets/shared/sounds/badnoise1.ogg` | 19356 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 54 | `assets/shared/sounds/badnoise2.ogg` | 18672 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 55 | `assets/shared/sounds/badnoise3.ogg` | 20065 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 56 | `assets/shared/sounds/cancelMenu.ogg` | 11419 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 57 | `assets/shared/sounds/cartoons/191815.ogg` | 504630 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 58 | `assets/shared/sounds/cartoons/376197.ogg` | 93783 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 59 | `assets/shared/sounds/cartoons/402450.ogg` | 584004 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 60 | `assets/shared/sounds/cartoons/420994.ogg` | 459691 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 61 | `assets/songs/satin-panties-erect/Voices-Opponent.ogg` | 1173742 | Ogg audio | CRC mismatch | Verified upstream bytes |
| 62 | `assets/songs/satin-panties-erect/Voices-Player.ogg` | 1234034 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 63 | `assets/songs/senpai-(pico-mix)/Inst.ogg` | 1402466 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 64 | `assets/songs/senpai-(pico-mix)/Voices-Opponent.ogg` | 1009133 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 65 | `assets/songs/senpai-(pico-mix)/Voices-Player.ogg` | 862992 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 66 | `assets/songs/senpai-erect/Inst.ogg` | 1451484 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 67 | `assets/songs/senpai-erect/Voices-Opponent.ogg` | 1169094 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 68 | `assets/songs/senpai-erect/Voices-Player.ogg` | 1172606 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 69 | `assets/songs/senpai/Inst.ogg` | 1256476 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 70 | `assets/songs/senpai/Voices-Opponent.ogg` | 1092832 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 71 | `assets/songs/senpai/Voices-Player.ogg` | 1119625 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 72 | `assets/songs/senpai/charts/easy.json` | 9060 | JSON data | Local header unavailable | Verified upstream bytes |
| 73 | `assets/songs/senpai/charts/hard.json` | 10811 | JSON data | Local header unavailable | Verified upstream bytes |
| 74 | `assets/songs/senpai/charts/normal.json` | 10049 | JSON data | Local header unavailable | Verified upstream bytes |
| 75 | `assets/songs/senpai/dialogue.xml` | 528 | Dialogue XML | Local header unavailable | Upstream + CRLF restoration |
| 76 | `assets/songs/senpai/meta.json` | 142 | JSON data | Local header unavailable | Upstream + CRLF restoration |
| 77 | `assets/songs/senpai/song/Inst.ogg` | 1928300 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 78 | `assets/songs/senpai/song/Voices.ogg` | 1442490 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 79 | `assets/songs/south-(pico-mix)/Inst.ogg` | 1169835 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 80 | `assets/songs/south-(pico-mix)/Voices-Opponent.ogg` | 593035 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 81 | `assets/songs/south-(pico-mix)/Voices-Player.ogg` | 818439 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 82 | `assets/songs/south-erect/Inst.ogg` | 1455090 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 83 | `assets/songs/south-erect/Voices-Opponent.ogg` | 1231805 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 84 | `assets/songs/south-erect/Voices-Player.ogg` | 1254172 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 85 | `assets/songs/south/Inst.ogg` | 1165878 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 86 | `assets/songs/south/Voices-Opponent.ogg` | 809923 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 87 | `assets/songs/south/Voices-Player.ogg` | 805528 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 88 | `assets/songs/south/charts/easy.json` | 8452 | JSON data | Local header unavailable | Verified upstream bytes |
| 89 | `assets/songs/south/charts/hard.json` | 10187 | JSON data | Local header unavailable | Verified upstream bytes |
| 90 | `assets/songs/south/charts/normal.json` | 10114 | JSON data | Local header unavailable | Verified upstream bytes |
| 91 | `assets/songs/south/meta.json` | 141 | JSON data | Local header unavailable | Upstream + CRLF restoration |
| 92 | `assets/songs/south/song/Inst.ogg` | 1545121 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 93 | `assets/songs/south/song/Voices.ogg` | 839187 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 94 | `assets/songs/spookeez-(pico-mix)/Inst.ogg` | 1289859 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 95 | `assets/songs/spookeez-(pico-mix)/Voices-Opponent.ogg` | 1046069 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 96 | `assets/songs/spookeez-(pico-mix)/Voices-Player.ogg` | 1366249 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 97 | `assets/songs/spookeez-erect/Inst.ogg` | 1960639 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 98 | `assets/songs/spookeez-erect/Voices-Opponent.ogg` | 1826040 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 99 | `assets/songs/spookeez-erect/Voices-Player.ogg` | 1781086 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 100 | `assets/songs/spookeez/Inst.ogg` | 1137216 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 101 | `assets/songs/spookeez/Voices-Opponent.ogg` | 957195 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 102 | `assets/songs/spookeez/Voices-Player.ogg` | 955002 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 103 | `assets/songs/spookeez/charts/easy.json` | 8893 | JSON data | Local header unavailable | Verified upstream bytes |
| 104 | `assets/songs/spookeez/charts/hard.json` | 10723 | JSON data | Local header unavailable | Verified upstream bytes |
| 105 | `assets/songs/spookeez/charts/normal.json` | 10043 | JSON data | Local header unavailable | Verified upstream bytes |
| 106 | `assets/songs/spookeez/meta.json` | 144 | JSON data | Local header unavailable | Upstream + CRLF restoration |
| 107 | `assets/songs/spookeez/song/Inst.ogg` | 1570886 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 108 | `assets/songs/spookeez/song/Voices.ogg` | 1118540 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 109 | `assets/songs/stress/Inst.ogg` | 1593579 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 110 | `assets/songs/stress/Voices-Opponent.ogg` | 711286 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 111 | `assets/songs/stress/Voices-Player.ogg` | 924255 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 112 | `assets/songs/stress/charts/easy.json` | 49881 | JSON data | Local header unavailable | Verified upstream bytes |
| 113 | `assets/songs/stress/charts/hard.json` | 68199 | JSON data | Local header unavailable | Verified upstream bytes |
| 114 | `assets/songs/stress/charts/normal.json` | 61201 | JSON data | Local header unavailable | Verified upstream bytes |
| 115 | `assets/songs/stress/cutscene.hx` | 4773 | Runtime Haxe script | Local header unavailable | Upstream + CRLF restoration |
| 116 | `assets/songs/stress/events.json` | 88 | JSON data | Local header unavailable | Verified upstream bytes |
| 117 | `assets/songs/stress/meta.json` | 143 | JSON data | Local header unavailable | Upstream + CRLF restoration |
| 118 | `assets/songs/stress/scripts/tankmenRun.hx` | 4004 | Runtime Haxe script | Local header unavailable | Upstream + CRLF restoration |
| 119 | `assets/songs/stress/song/Inst.ogg` | 1946431 | Ogg audio | Local header unavailable | Verified upstream bytes |
| 120 | `assets/songs/stress/song/Voices.ogg` | 1541099 | Ogg audio | Local header unavailable | Verified upstream bytes |
