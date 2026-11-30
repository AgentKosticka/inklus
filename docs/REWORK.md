# Inklus) Rework Plan (base, community and IU premium)

> Status (2026-10-15): * * Fases A ″ D executed * * and the * Ronda 2 * and the marked "pounding") down. Audit of 2026-10-14. Transfer document: whoever takes up work can start here. `ROADMAP.md`architecture `docs/ARCHITECTURE.md` (A phase creates from the current technical guide).

## Objetivo
Let Inklus ready for partners and make library, cover and bar of the editor feel as a premium product (level GoodNotes/ Notability), while maintaining: free, offlinesfirst, GPL-3.0-or -later, multilingual.

## Project rules (apply to all implementation)
- All in the name of the maintainer (Peter, `Pedroj-64`) with his git / gh identity. Without trailer or code generation tools mentioned in commits, PR, docs or code.
- Do not make commit / push / PR without explicit request from the maintainer.
- Nunca versionar secretos (`key.properties`, `*.jks`, `client_secret*.json`).
- Target languages: es, in, pt-BR, fr, from. New text always by ARB (`context.l10n`).
- Git History: Do not rewrite (decision made).

> **To be completed with phases A and D: * * `Hero` → editor card (did not: the editor is a heavy canvas, does not have an equivalent destination item); native review of pt / fr / de and Readms sts / fr / de (lt's been put at / at) and default titings saved in data ('Without title') and a passing of `dart format` (The repo isn't formatted and to do so would get his record dirty).

## Phase A) Cleanup and governance (without touching an app code)
1. **Clean up the tree * *: `ROADMAP.md` (lines 3 and 5, "for IA" → "for partners") `.gitignore` (attendance block, L154-187: leave neutral rules; local goes to the developers' global ignore) `.github/modernize/`; `AGENTS.md` and its contents are moved to `docs/ARCHITECTURE.md` as a guide for contributors.
2. **Community archives * * (es / where public):
   - `CONTRIBUTING.md` (+ `.es.md`): situp, `flutter analyze` in 0, tests, conventional commits, branches, DCO (`Signed-off-by`without a), PR flow, how to translate.
   - `CODE_OF_CONDUCT.md` (contributor Covenant 2.1), `SECURITY.md` (private report via GitHub Security Advisories), `SUPPORT.md`, `GOVERNANCE.md` shortterm (main maintainer, how to decide), `CODEOWNERS`.
   - `.github/ISSUE_TEMPLATE/{bug,feature,translation}.yml` + `config.yml`, `.github/pull_request_template.md`, `dependabot.yml`.
   - License: maintain GPL-3.0-or-later and document OFL sources (`third_party_licenses/`) and CC0 / CC-BY rule for the market place.
3. **Docs * *: `docs/ARCHITECTURE.md`, `docs/DESIGN_SYSTEM.md` (tokens, IU rules, premium checklist), `docs/TRANSLATING.md`, `docs/RELEASING.md` (sign, tags, CHANGELOG, without secrets). `ROADMAP.md` a status + next rounds.

## Reportable data
- `WidgetsBindingObserver` → `flush()` in `paused/inactive/detached` (`lib/logic/canvas_controller.dart`, `lib/ui/home_screen.dart`).
- Visible notice if the saved fails (today only `debugPrint` in `saveNow`) and routing them with `catch (_)` and `storage_service.dart` a `ErrorLog`.
- `schemaVersion` by note (`Note.toJson/fromJson`) with trivial migration and back and forth.
- `analysis_options.yaml`: `strict-casts`, `strict-raw-types`, `unawaited_futures`, `use_build_context_synchronously`, `prefer_const_constructors`Retiring anything that goes without abolishing.

## phase C) Conformity of IU and premium sensation
Reutilizar `ui/theme/tokens.dart`, `inklus_colors.dart`, `ui/widgets/page_scaffold.dart`, `dialogs.dart`.
1. Delete Dead Code `lib/utils/design_tokens.dart` and `lib/utils/theme_colors.dart`.
2. New Tokens: elevations / shadows (today 6 `BoxShadow` and 12 `elevation:` and text roles for ~ 58 `fontSize:` inline; unify the branded blue (`app_theme.dart:19` 0xFF3B6FF6 vs `constants.dart:135` 0xFF3B82F6; `kAccentDark`).
3. To migrate to tokens: `create_notebook_screen.dart` (45 literal), `template_picker_sheet.dart` (36), `notebook_library.dart` (17), `custom_color_dialog.dart`, `layers_sidebar.dart` (L160 breaks dark mode). Remove text < 12 sts and targets < 48 dp.
4. Unique components: library uses `EmptyState`with a `SheetHeader`and card menu with `MenuAnchor` (`note_list_screen.dart:339`) and a single snack helper `showConfirmDialog/showTextPrompt` with required l10N labels.
5. **Stylish note * *: with miniature cover of page 1 or tipboard (packed sources), title color with automatic contrast, pinterlight = card radius, layers shadows, `Hero` → editor, pounding and daptic feedback card and floating and rounded editor bar with its own gloves (end, thickness and live color) `textScaler` and flexible cells, maximum width of contents on broad screens and weekly with swatches, gates and miniatures.
6. Visual check: `flutter test tool/screenshots/screenshots_test.dart` in light / dark, it's / in and a long (from) language.

## Fase D — Multilingüe
- Add `app_pt.arb` (pt-BR), `app_fr.arb`, `app_de.arb` from `app_es.arb` (603 keys) Extender `test/l10n_test.dart` to all five languages.
- To put the remaining literals to lt (`Half Ltr`, `Hex`, names `kCoverColors`). The default titings saved in data ("Without title," "My notebook") are as documented debt: neutral key and migration at a later round.
- Readms pt / fr / minimum or leave es / in and demand Community assistance at `docs/TRANSLATING.md`.

## Round 2 (after)
Ink latency (`getCoalescedEvents`, preset points, incremental active strap, pressure curve / calibration), divide `StorageService` (1606 l.) and `HomeScreen` (1783 l.); paper, loop, undo, painters with golds; PDF vector; complete accessibility; market place with real content.

## Verification
- `flutter analyze` → 0 issues; `flutter test`; `flutter test integration_test -d linux`.
- clear and dark capture and manual library tour → notebook → editor (`flutter run -d linux`) and tablet testing `docs/testing.md`.
- Search in the tree (excluding `.git`, `build`, `.dart_tool`) from references to code generation tools or to "IA" with no results, except for recognition of on-device (ML Kit), which is legitimate.

---

# Annex Audit findings (2026-10-14)

## Gobernanza
- There are: `LICENSE` (GPL-3.0), `CHANGELOG.md`, `ROADMAP.md`, `docs/{privacy,testing}.md`, `third_party_licenses/` (8 OFL), `marketplace/`, `.github/workflows/ci.yml`.
- Failed: CONTRIBUTING, CODE_OF_CONDUCT, SECURITY, SUpport, GOVERNANCE, CODEOWNERS, issue / PR templates, dependent.
- Seven old commitments (v1.1) have automatic trailer from an outside tool and are put as they are (do not rewrite history).
- i18N (while listening): only is / in, 603 keys each, and they are now 5 languages with parity required by `test/l10n_test.dart`.

## Code and canvas
1. Without autosaved flush while pausing the app → you can miss the last strokes (< 600 ms).
2. `saveNow` Just do `debugPrint` if it fails, 19 `catch (_)` Silent.
3. Without `schemaVersion` by note.
4. Ink: without `getCoalescedEvents` and preset points and pressures 0 / > 1 → 0.5, with no curve or tilt; `getStroke` recalculates the whole active frame (`world_painter.dart:466-476`); `CanvasPainter.shouldRepaint` create lists by call (`drawing_canvas.dart:230-241`).
5. Archivos grandes: `home_screen.dart` 1783, `storage_service.dart` 1606, `canvas_controller.dart` 1544, `drawing_canvas.dart` 1273, `notebook_library.dart` 1195.
6. No tests of: draft, loop, undo_stack, bucket_fill, stroke_engine, painters (without golds), Drive, OCR, PDF.
7. Alone `flutter_lints`and export and export of ppg and pg `cupertino_icons` and `_discoveryapis_commons` and possibly unnecessary; only anything at `world_painter.dart:61`.

## UI
- Existing design system: `ui/theme/{app_theme,inklus_colors,tokens}.dart`, `ui/widgets/{page_scaffold,dialogs}.dart`. Adoption: Spating211 uses, Radii 37, Motion 7, ~ 58 `fontSize:` inline, ~ 69 `Color(0x..)`, 51 `Colors.x`.
- IU rule violations: `layers_sidebar.dart:160`, `text_edit_overlay.dart:295,712`, `notebook_library.dart:968`, `create_notebook_screen.dart:449,463`, `template_picker_sheet.dart:806`, `tool_popovers.dart:298,351`. Text < 12 pt: `note_list_screen.dart:509`, `layers_sidebar.dart:195,286`, `custom_color_dialog.dart:61,82`, `template_picker_sheet.dart:374,907`. Objectives < 48 dp: `editor_toolbar.dart:382`, `notebook_library.dart:986`.
- Inconstrictions: empty state duplicated (`notebook_library.dart:750-821`) and sheets without `SheetHeader` (`notebook_library.dart:293,455`, `home_screen.dart:659,1408`, `template_picker_sheet.dart`); `MenuAnchor` vs `PopupMenuButton`To accept and cancel as established at `dialogs.dart:19-20,113-114`• 33 snackbars without a helper.
- Brechas versus GoodNotes/ Notability / Samsung Notes: No miniature and no material bearing `Hero`Non-floating bar, generic icons, without multiselection or drag to folders, without `textScaler`No maximum width, incomplete weekies.

## Retirees (only ideas and with respect to licences)
Know (Flutter, GPL-3.0, github.com / saber -notes / know), Xournal + + (format `.xopp`, audio, LaTeX), GoodNotes and Notability (UX). Flutter and DevTools as model of CONTRIBUTING and CODE_OF_CONDUCT.
