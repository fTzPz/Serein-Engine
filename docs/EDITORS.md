# Editors

## Source inventory

`source/states/editors/` contains ChartingState, CharacterEditorState, StageEditorState, WeekEditorState, SongEditorState, CutsceneEditorState, DialogueEditorState, DialogueCharacterEditorState, MenuCharacterEditorState, NoteSplashEditorState, Scene3DPreviewState, chart/mod/modchart converter states, ChartGeneratorState and MasterEditorMenu. Toolbar, theme and workspace helper files are also present.

This confirms implemented source files and entry-point candidates, not that every tool launches or works. No editor has been launched in the current work.

## Audit and manual tests

For each real tool, record its visible name/access route, source class, resource format, save location, shortcuts, preview behavior and limitations.

1. Open a copied original resource and compare the displayed data.
2. Change a small observable value and preview it.
3. Save to a new file, close, reopen and verify the change.
4. Load the saved resource in the game and check the intended effect.
5. Exercise navigation, supported undo/redo and unsaved-change behavior.
6. Try invalid/missing input in the test copy and retain the actual error.
7. Verify that opening and closing without saving does not change the original fixture.

For charts, inspect timing, BPM changes, events, note types and audio preview only where implemented. Verify that round trips retain unrelated fields. All interactive editor cases remain **NOT RUN**.
