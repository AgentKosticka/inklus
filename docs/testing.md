# Pre-release device tests

Allow about 15 minutes. Use a Galaxy Tab with S Pen, a USI stylus tablet, and a phone without a stylus when available. Automated tests cover data, logic, and core workflows; use these checks for hardware behavior, rendering, and network access.

## Installation

- [ ] Install the signed APK over the previous release and open an existing note.
- [ ] Check the version in Settings.

## Handwriting

- [ ] Draw with the pencil and brush. Check pressure variation and visible latency.
- [ ] Rest your palm on the screen while writing and check for stray marks.
- [ ] After stylus detection, pan with one finger and zoom smoothly with two.
- [ ] Hold the S Pen side button or use the stylus eraser to erase.
- [ ] Hold the stylus still at the end of a line, rectangle, or circle to straighten it.
- [ ] Move the ruler with one finger, rotate it with two, and draw along its edge.

## Canvas performance

Generate the stress notebook with `flutter test tool/stress/stress_note_test.dart` and import `build/inklus_stress.inklus`. Run the app with `flutter run --profile` and press `P` for the frame chart.

- [ ] Pan and zoom the 1,700-stroke page. It should move smoothly and sharpen when released.
- [ ] Check for seams between cached and live content while panning.
- [ ] Open a page with five 12-megapixel photos and pan without a memory crash.
- [ ] Drag a fixed sheet toward the edge and check that scrolling stops there.

## Selection and storage

- [ ] Lasso ink, an image, and text together. Move the selection, scale it with the lower-right handle, and rotate with the top handle. Undo each operation in one step.
- [ ] Copy and paste. The copy should be offset and selected.
- [ ] Force-close the app immediately after writing. Reopen and check the stroke.
- [ ] Restore a deleted note from Trash to its notebook.
- [ ] Export and reimport a full backup in Settings. Check the notebooks.
- [ ] Export a page to PNG and PDF, then a notebook to high-quality PDF. Check the photos.

## Google Drive

- [ ] Connect the test account. A registered signing fingerprint should allow sign-in without `DEVELOPER_ERROR`.
- [ ] Write and leave the editor. Check the green cloud upload indicator.
- [ ] Inspect local and Drive version history and restore a revision.
- [ ] Restore the notes from Drive on a second device.

## Theme and accessibility

- [ ] Check readability in dark mode across the library, notes, settings, trash, statistics, and sheets.
- [ ] Switch the device to Spanish and check the reminder date picker.

When reporting a failure, include the device and Android version. For a crash, review and share the log from Settings.
