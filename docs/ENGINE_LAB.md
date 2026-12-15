# Serein Engine Lab — timing workbench

Open Editors > Engine Lab. The first module edits independent early/late hit windows, validates their ordering, compares a signed timing offset against a fixed 45/90/135/160 ms reference, and compares judgment distributions using the same 401 offsets (-200 through +200 ms) for both profiles. Open and Export use the existing native editor file picker. The draft schema is deliberately separate from runtime mod configuration.

The reference is a timing-window illustration, not a complete PBOT1 implementation or accuracy/health simulation. It does not change player preferences, chart data, original songs, score rules or mod adapters. Exported drafts are not loaded by gameplay yet. No source, interface or assets from MultiSlice are copied.

Next acceptance: run tools/test_timing_profile_lab.py, compile Windows and Android, verify input and file round-trip in the actual editor. Only after these tests add runtime opt-in, profile precedence, song preview, score/health comparison and compatibility profiles.

No native tests or builds were executed for this checkpoint.

The first UI uses whole milliseconds (1-500). Imports with fractional windows are rejected instead of silently rounding. The reference profile is immutable because each call returns fresh arrays.
