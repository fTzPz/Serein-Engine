# Editors

## Current inventory

No editor has been confirmed from the source or launched. Chart, character, stage, event, and animation editors are investigation targets only; this list does not assert that v2.0.1 includes them.

## Inventory procedure

For each editor actually present, record its visible name, access route or launch command, source files, editable resource types, file formats, save locations, keyboard shortcuts, preview behavior, and limitations.

Trace its load, edit, save, and reopen paths. Check whether saving changes the format or drops unknown fields. Identify dependencies and any original example files.

## Manual validation

Use copies of resources in a disposable test directory.

1. Open a known valid original resource and compare the displayed content with the file.
2. Change a small observable value and preview it.
3. Save to a new file, reopen it, and verify that the change survives.
4. Load the saved resource in the game and verify the intended result.
5. Check navigation, zoom/scroll, undo/redo if implemented, cancellation, and unsaved-change behavior.
6. Try an invalid or missing resource and record the actual error handling.
7. Verify that opening and closing an editor without saving does not modify the original fixture.

For chart editors, inspect note timing, tempo changes, events, and audio preview only where those features exist. Record unsupported operations as confirmed limitations with source evidence.

All editor test results are currently **NOT RUN**.
