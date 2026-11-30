# Inklus design system

Use the shared Material 3 theme and components in `lib/ui/theme/` and `lib/ui/widgets/` to keep the editor and secondary screens consistent.

- Use `context.colors` and `context.inklus` for interface colors. Content colors, such as ink, covers, template lines, and swatches, can use their own palettes.
- Use `Spacing`, `Radii`, `Sizes`, and `Motion` for layout and animation. Give touch controls at least 48 dp.
- Use `context.text` for typography. Keep text at least 12 pt and respect the system text scale.
- Build secondary screens with `InklusPage`, `SectionCard`, `SettingsTile`, and `EmptyState`. Use `SheetHeader` for bottom sheets and `showConfirmDialog` for confirmations.
- Open tool settings with `showAnchoredPopover`. Use `ControllerSelector` to listen only to the state each widget displays during drawing.
- Put interface text in the localization catalog. Use flexible layouts for longer translations.
- Label icon-only buttons, swatches, covers, and thumbnails with semantics or tooltips.

Check light and dark themes, German text, and a 1.3 text scale. Verify empty, loading, and error states, along with press feedback and transitions. Capture the interface with `flutter test tool/screenshots/screenshots_test.dart`.

The white pen nib and gold stroke sit on a blue gradient. Icon sources are in `assets/icon/`. Use `rsvg-convert` to generate PNGs for `flutter_launcher_icons`. Update README animations through `tool/docs_assets/generate.py`. Add each animation as a `scene_*` function and put the English and Spanish labels in `TXT`. [Translation guide](TRANSLATING.md)
