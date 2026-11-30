# ) Roadmap) Inklus

> Project status and next steps. * * Rework (governance, secure data, IU premium, 5 languages): run, see [`docs/REWORK.md`](docs/REWORK.md)* * (his Ronda 2 remains and his earrings listed).`README.md`](README.md).

## How to read this Roadmap (for partners)

- Each row is an independent * * task with its * why / how *: the * why * * justifies the value, the * how * * points to concrete code files and APIs (isn't an implementation order, it's the track).
- Markers: * *`✅`* * = made and integrated and * *`🔧`* * = partial / studio and the rest are * * ordered by value * * within each phase.
- **Gold rule: offlines--first. * * All should continue to run 100% without network or account; Google Drive is an optional * backup.
- **Open source philosophy / free. * * No "premium" functions. The outside dependencies should be free.

---

## What the app offers today

> Check against source code (~ 27,800 Dart lines) `lib/`, ~ 250 tests, version 1.9.0).

### ✨ UX y Onboarding
- **The following information can be found at the first start of the paper: `SharedPreferences`.
- **Redesigned library * *: empty state with call-to-action, menus) with theme / order / configuration, smart folders, labels.
- **Configure screen * *: Google Drive (connect / disconnect), clear / dark theme, local backup, access to statistics and reminders.
- **Toolbar (tool rail) * *: floating design with rounded edges, visual separators, selection animations.
- **Redesigned * * bottle bar: color pallet + slider size in two rows, toggle icons for shape / finger, loop actions.
- **Template picker * *: sections "Infinite Pig" and "Fixed Leaf," tiles with preview, format selector while creating Note.
- **Fan cover * *: cover styles (color / master / own image) in the library.

### ✍️ Escritura y herramientas (10 herramientas)
- **Stylus * *: actual pressure, * * palm rejection * * with supported pencil, * gain * with pencil (S-Pen / Apple Pencil), grace window after lifting and contact size (`PalmRejection`) and with his support his pencil his palm's been been been ruled out.
- **Mode only automatic pencil * *: while detecting a pencil, his finger stops drawing and * * moves his page with a finger * * (remembered and can be moved to his bar).
- **Hardware purifier * *: pencil gum (`invertedStylus`) and * * side button of the S-Pen * * held = delete.
- **Zoom / bread with two fingers * * (the stylus never panes); smooth with `perfect_freehand`.
- **Tools * *: pen (`pen`), pencil (`pencil`), speaker (`highlighter`), * * calligraphy * * (`calligraphy`), * * brush * * (`brush`), draft (`eraser`), selection / move (`select`), billing (`lasso`), picket (`bucket`), text boxes (`text`).
- **Moulds and custom color (HSV) * *, size per tool, Undo / Redo (60 levels).
- **Pencil * * (subtle vibration while writing, configurable).
- **Detection of figure * *: line, rectangle, circle, * * arrow * * (with triangular head).
- **Copy & past of strokes * * (internal clipboard).
- **Snapping / magnetic guides * * while dragging images.
- **Filling of areas * * (picket fill).
- **Transform selection * *: scale / rotation and und handlees.

### 🎨 Plantillas (9 tipos)
- **Infinite tizo * *: blank, ruled, grid, dates, music, planner, haven all infinities by default.
- **Fixed sheet * *: sheet (A4), custom (user image, fixed or infinite pilling).
- **Toggle "Infinite Pig" * *: check box at the picker suit for ruled / grid / dotes / planner (can be finite).
- **Customization * *: line color (9 colors), separation, leaf size (A4, Letter, B5, Half Ltr).
- **Biblioteca de primides suibiles * *: sugarar / carga en `inklus/templates/`.
- **Stretch Markplace * *: 12 baked + remote catalogue via GitHub (`fetchRemoteCatalog()`).

### ) Loan and Page Management
- **Hierarchy Loadage → Note * *: `Notebook` contains `Note[]`, every note has `Page[]`.
- **Library * *: Notebook cards with miniature, CRUD (create / rename / double / delete).
- **Display `NoteListScreen`* *: list of Notes inside a Notebook, create / rename / remove / double with template selector.
- **Search and order * * notebooks (title + labels, order by date / title).
- **Cover color * * by Notebook (9 colors).
- **Tags / tags * * by Notebook + tag editor.
- **Smart Folders * * (dynamic folders): they filter by tags, color, date.
- **Miniature of pages * * at the editor (lower with drag & drop).
- **Papelera** (recuperar cuadernos eliminados, vaciar).
- **Import `.inklus`* * from library.

### 💾 Persistencia y formato
- **Local saving * * JSON automatic (debepple 600 ms).
- **Formatting `.inklus`* *: autocontained ZIP (`document.json` + embodying images) `.goodnotes`/`.sdoc`.
- **Automatic migration * *: old format (`current_document.json`) → `Notebook + Note`.
- **Full local backup * * (ZIP with `notebooks/` + `notes/` + images + paper + reminders / statistics). When imported * * fusiona * * with local, re-mapia image routes between devices and rejects unsafe (zip-slip) routes.
- **Atomic Scriptures * * (temporary and `rename`) and a serialised index tail: an unexpected closure never leaves a JSON truncated; if `index.json` It's been corrupted, rebuilt from `notebooks/`.
- **History of local versions * * (`VersionHistoryService`): gzip snapshots at `inklus/versions/<noteId>/` When opening / closing note (max. 20) and menu) → "Version History" to restore (currently currently currently saved).

### been synonymous with Google Drive
- **Offlines--first * *: signIn with `drive.file`, quiet session (One Tap), quiet automatic backup.
- **Individual Sync by Note * *: Each Note will be synchronized as `.inklus` The automatic rise is grouped (max. 1 every 20 s + after leaving the editor).
- **Visibility status * *: icons by Notebook (synchronized / synchronized / error / disabled).
- **AES-256-GCM * * (`BackupCrypto`): `cryptography` v2.9, PBKDF2 100k iteration at an isolate and UTF-8-derived key (supported with old backups and `codeUnits`).
- **Conflicts * *: version selection when there are multiple copies on Drive.
- **History of Drive Reactions * *: `DriveSyncService.downloadVersion` (without your own IU but with an * local * history).
- **Selective sync * *: flag `syncEnabled` by Notebook.
- **Rewrite * * / sign up.
- **Subir/bajar `.inklus` manual**.
- **Notifications * * (snackbar as complete).

### 📤 Exportar y compartir
- **NPG * * with previewing before saving.
- **PDF * * (full page or notebook).
- **PowerPoint** (`.pptx` with images by slide).
- **SVG * * (strokes as editable pashes).
- **`.inklus`* * (copies of the notebook).
- **Configure * *: DPI (1024) 8192 px), transparent background, only strokes, custom region.
- **Compartir** (PNG/PDF/.inklus a otras apps via `share_plus`).

### ROR and search
- **Ink OCR * *: on-device recognition with ML Kit (Android /iOS).
- **OCR on-demand * * (`recognizeStrokes()`): give up → ML kit to recognize the last write.
- **Search in content * *: `SearchService` Index textItems + OCR.

### Retirement tools
- **Capes per page * *: visibility, block, * * opacity per layer * * (0 ″ 100%).
- **Doped * * (~ 240px, cava pattern, push the cams).
- **Text boxes * * (`TextItem` + `TextEditOverlay`).
- **Reg and transporter * * (button: rule → transporter → hide): fixed size on screen, scale * * cm / mm of leaf * *, live angle with magnet at 0 / 45 / 90 °, scrape with a finger and broken with two; pencil * * attached to the edge * * close (or to the arch of the transporter as compass).
- **Lupa * * (floating overlay, closed at release).
- **Mode presentation / slate * * (hidden all bars).
- **Night mode of writing * *: challenges light from the canvas while keeping tone (only on screen and export does not change). It's remembered between sessions.

### Reg. Community and ecosystem functions
- **Backlinks between pages * * (`TextItem.linkToPageId` + `BacklinkService`).
- **Writing statistics * * (`WritingStatsService` + display with graphic, pits).
- **Recordatorios** vinculados a cuadernos (`ReminderService`).
- **Integration with schedule * * (`CalendarService`).

### ) Import
- **Import PDF to score * * (`PdfImportService.importPages`): each PDF page becomes a note page (set with background PDF, actual ratio), processing page by page (Android /iOS).

### Mng keyboard shortcuts
- **Ctrl + Z * *: Undo.
- **Ctrl+Shift+Z / Ctrl+Y**: rehacer.
- **Ctrl + C * *: copy selection.
- **Ctrl+V**: pegar.

### 🧪 Calidad y DevOps
- **~ 250 tests * * (models, storage, backup, encryption, migration, CRUD, formats, canvas logic, history).
- **CI (GitHub Acts) * *: `flutter analyze` + `flutter test --coverage` + ABK debug + build Linux and in tags `v*` and ABS * * signed * (secrets) `ANDROID_KEYSTORE_*`) and published them at the release.
- **Reg sign * * from `android/key.properties` (non-versioned) and without them, release uses the debug key.
- **Tema oscuro** adaptado (scaffold, top bar, bottom bar, tool rail, biblioteca).
- *** * smooth transition cheesebooks.
- **Performance of the canvas * *: applying by rectangle (only visible), `Path`/ polygon caked at the instance of a strobe (`Expando`and without leaking), and pitted spray as `Picture`, an active Y (1) step per point, a draft with rectangle prefilter, compact decomptionthat preserves order (z-order), rebuilt with attached to the editor (`ControllerSelector`), memory-bound LRU photo cache.

---

## ) Roadway to release 2.0 (program by versions)

> Retirement status (seg. 2026): solid technical base (atomic persistence, complete backup, canvas performance, palm rejection, rule, PDF multipage, export without cuts). GoodNotes/ Notability / Samsung Notes now is especially * * experience * * (IU, page flow, search, loop) and * * distribution * * (tent, legal, market place).

### )))))))))))))))))))))))))))))))))))))))))))))))))))))))))))) ( `optimizacion`)
- A complete palm Rejection + single-mode pencil + bread with a finger + button S-Pen and a bug that left the screen without responding to the touch after a selection with the pencil.
- Eliminate double touch with the gum that * * removes the page without undoing * *. Delete page → "Undo" in an alert and clear page with Ctrl + Z.
- Fitted sheet at opening (moved), scrape margin at its place, with no invisible strokes outside the sheet, presets A4 / Carta / B5 / Half Letter functioning.
- **Exportation and miniature without cuts * * (earlier only a quarter of the sheet was added to PNG / PDF / PPTX / OCR and library miniatures).
- Infinite models: clear lines at any zoom and level of detail (as far as remote are no longer generated > 150,000 circle by frame with points / habits) and place of conduct with contour.
- Redesigned and usable rule / carrier. Multipage PDF to score. Clear / dark theme remembered and functional from any screen. Editor with ~ 15% more visible canvas (lower bar in a row, default folding miniatures).

### p1)))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))) ( `optimizacion`)
- **U1 Design system * *: `ui/theme/` (ThemeData power station, `InklusColors`), scheme `fidelity` That respects the brand blue.
- **U2 Editor * *: unique upper bar with pens, tools, undo, pages, layers, and)) and options with * * anchored povers * * and with a side page panel, an indicator "″ 2 / 5 ›" and a compact zoom. The lateral rails, lower bar and the tidal strip were removed.
- **U3 Favorite pens * *: 3 pens + highlight with own color / thickness and recent (persistent) colors.
- **U4 Menu) * * grouped into submenus (Export and share · Page · Note · See · Data).
- **U5 Biblioteca * *: logo itself, side navigation (All, Recent, Favors, Folders, Market), M3 search machine with content search, grid / list, favorites.
- **F1 Log * *: select strokes, images and text; move / remove together (unbeatable); recolor, thickness, double and * * convert to text * * (Android /iOS).
- **F2 Loan * *: partial, complete and only highlight.
- **F3 F3 Fages * *: markers (+ filter), go to N page, earlier / next, keyboard shortcuts.
- **F4 Search * *: v2 index per note (title, text, recognized writing), with no accents, global from library and "Indexing writing."
- **F5 Expand text * *: bold, itapic, emphasized, alignment, family, size.
- **F6 Figures * *: "Keep to straighten" (by default), triangle, actual ellipse, closed rectangle.
- **F8 (partial) * *: The magnifying glass follows the pencil and its increase relative to the zoom.
- **F9 Laser * * (also in presentation mode).
- **A dedicated market place * *: display, checked installation, catalogue included without network and paddle template (`marketplace/`).

### Reg stability (fact)
- Reg-start (R8 rules) WorkManager), login with Google (`initialize(serverClientId)`), 60 s timeout on Drive.
- **Rewind from Drive * * (last-write-wines by note + "Rejected from Drive").
- **Unified importation by content * * (`ImportService`): `.inklus` v1 / v2, complete backup and `.inklus.zip` Relegated.
- Fixed autosaving (with no configurable interval), new icon, Reported configuration to the design system.

### p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.@@
- A text enriched by sections (bold / cursive / emphasized / alignment) with 8 pitted sources, identical with canvas, editor and export.
- Open `.inklus` from Drive / Files / Share (Android). Full app at es / as per system language; consolidated errors (`AppError`).
- Figure with an axis setting and redesign of production of notebooks, gates, Marketplace and spreadsheet.

### ✅ v1.9.0 — Base sana, UI premium y 5 idiomas (hecho)
- **Secure data * *: saved immediately as you get to background, notice and registration if the saved fails, `schemaVersion` by note, strict analysis (`strict-casts`, `unawaited_futures`…).
- **Retirement and tidal and high-end and high-level high-end and high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high-end high and high-end high-end high-end high-end high-end high-end high high-end high-end high-end high and high-end high-end high-end high and `EmptyState`/`SheetHeader`/`showSnack` unique, 48 dp and 12 minimum sts.
- **Languages * *: es, in, * * pt-BR, fr, de * * (parity test in the five and another → English).
- **Community * *: CONTRIBUTING, code of conduct, security, governance, issue templates / PR, `docs/{ARCHITECTURE,DESIGN_SYSTEM,TRANSLATING,RELEASING}.md`.
- Temporary purifier (back to the previous tool), straighten more conservative figures, undo with two optional fingers.

### p.v1.10.0 .esp.desks and sheets with structure (fact)
- Wheel, ctrl + wheel, trackpad, central button and right-click on the canvas and shortcuts ctrl + A / X / S / F, F5 / F11, `[`/`]`.
- AppImage with icon, MIME `.inklus` and opening by argument (`linux/packaging/`) and the IQ builds with `build_appimage.sh`.
- Cornell, week, month, homework, storyboard and militarized (`drawStructuredSheet`, `_drawMillimeter` in `world_painter.dart`).
- Accessibility: canvas labels and miniatures. * * Still outstanding * *: TalkBack actual with tablet and double view with paving (`_neighbor` returns only `dy`: should be widely referred to `(dx, dy)` and redefining / navigation by folds and making them with a tablet to validate the touch).
- Distribution: variant `lite`, `.deb`, metadata AppStream and phaslane (ready). * * Earrings * *: Flatpak / Flathub, IzzyOnDroid (require sending an application) and a variant without Google Sign-In / ML Main F-Droid Kit.

### ) A phase plan (historic and already implemented) (revised against code 2026-09-27)
> Priorities: * * 1) do not lose data, 2) fluidity with big notes, 3) consistent interface, 4) public distribution. * * Each phase is a published version.

**Findings that motivate order * *
- `StorageService.saveNote` write the file and * * after * * call `note.touch()`: JSON's disc holds `updatedAt` from the previous storage (affects * last-write-wines * from Drive and "Recent").
- `createNote`/`renameNote`Do `loadNotebook` (read * * all * * notes) + `saveNotebook` (rewrite * * all *): rename a note rewrite the whole notebook.
- The autoheld does `jsonEncode` from complete note to IU yarn (reading already uses `decodeJsonAsync`).
- `CanvasPainter.shouldRepaint` Comparison `scale`/`translate`: When you move or zoom, you re-draw all the strokes at every frame.
- `ImageService.decode` Decodifies to complete resolution (photo of 12 MP ю 48 MB and cache of 192 MB holds ~ 4).
- The "Reread signed (tags v *)" job of `ci.yml` That's how we have been with them. That's how we have been with them.
- *(Found while making phase 0) * copies of a single note (Drive, ".inklus copies") are `.inklus` v1 with `format.json`and `importAuto` He sent them to the importer v2 → and they failed.

#### phase 0) v1.4.3 "Secure data" (been 0.1) 0.3 facts and missing 0.4, manual)
| # | Cambio | Dónde | Hecho cuando |
|---|---|---|---|
| 0.1 | ✅ `note.touch()` **antes** de escribir (`saveNote(touch: false)` para copias restauradas). | `storage_service.dart` `saveNote` | Test: el `updatedAt` leído del archivo = el de memoria. |
| 0.2 | ✅ `_editNotebook()`: escribe solo `notebooks/<id>.json` + índice; crear/renombrar/mover/borrar una nota toca solo esa nota. | `storage_service.dart` | Test: renombrar no modifica los archivos de las otras notas. |
| 0.3 | ✅ `writeJsonAtomic(background:)`: `toJson()` en el hilo principal (instantánea) y `jsonEncode` + escritura en `Isolate.run`, como `decodeJsonAsync`. | `file_utils.dart`, `saveNote` | Sin tirones al guardar una nota de 100 páginas (perfilado). |
| 0.4 | Keystore de release + secretos `ANDROID_KEYSTORE_BASE64/…PASSWORD/KEY_ALIAS/KEY_PASSWORD` (**manual**). Fijar la clave antes de repartir APKs: cambiarla obliga a desinstalar. | GitHub → Settings → Secrets | `git tag v1.4.3 && git push --tags` publica APKs firmados. |

#### phase 1) v1.5 "Flow with large notes" (been made with the exception of device measurement)
| # | Cambio | Dónde |
|---|---|---|
| 1.1 | ✅ **Pan/zoom por composición** (`ViewSnapshot`, `toImageSync`; se vuelve a tomar si el zoom varía ×1,6): durante el gesto, reproducir la capa confirmada grabada una vez como `ui.Picture` (por `contentVersion`) aplicando solo la transformación; rasterizar a la escala final al soltar. | `drawing_canvas.dart` (`CanvasPainter`, `_onScaleUpdate/End`) |
| 1.2 | ⏸️ **Trazo activo incremental — descartado tras medir**: `getStroke` cuesta ~0,5 ms con 3.000 puntos (≈25 s de trazo continuo) frente a 8–16 ms por frame; trocearlo metería saltos en uniones y puntas con presión simulada. Reabrir solo si 1.5 lo muestra en el dispositivo. | `stroke_engine.dart` |
| 1.3 | ✅ **Imágenes a resolución de pantalla** (`kCanvasImageMaxSide` = 2560) en el lienzo; `imagesForExport` decodifica a la resolución de la exportación, página a página. | `image_service.dart`, `export_service.dart` |
| 1.4 | ✅ **Pan acotado** en hoja fija (`clampSheetTranslate`, margen 48 px). | `canvas_controller.dart` |
| 1.5 | 🔧 Medir en la tablet con `flutter run --profile`: cuaderno de prueba generado por `flutter test tool/stress/stress_note_test.dart` → `build/inklus_stress.inklus`. | — |

#### Phase 2 p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.p.@@
- The following information shall be available: `ui/widgets/page_scaffold.dart` + tokens (`InklusPage` applying the lateral margin `showConfirmDialog` for destructive confirmations). The only literary colors are where they are * * content * * (cover paddles / labels / templates, color selector, canvas).
- The scale / broken / copies / stick / double images and text (`transformSelectedStrokes`, 3-type clipboard, `selectionHandles` as the only source of the handles).
- ) * * p8 * *: Drive's revisions to his history (`DriveSyncService.listRevisions/downloadRevision`, `ui/editor/version_history_sheet.dart`).
- Extra: Rewritten bin (`TrashEntry`, loose notes, purge 30 days).

#### Phase 3) v1.7 "Health base" (been made with the exception of file pages)
- ✅ `CanvasController` with `part` + mixins about `_CanvasCore`: `canvas_view.dart` (zoom / bread, continuous displacement), `canvas_selection.dart` (link, clipboard, transform), `canvas_layers.dart`. Public API intact.
- ✅ `AppPaths` unique (`lib/services/app_paths.dart`): No service builds `appSupport/inklus` by hand.
- Hey, Legacy out: `backupDocument/restoreDocument/RestoreResult`, `listVersions/downloadVersion`, `BacklinkService` and the adapter `controller.document` (export and reminders use `Note`).
- The number of copies and copies of the information referred to in Article 3 (3) and (3) and with a number of copies and copies of information and information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information and information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information and information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information and information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about information about `notes/<id>.json` (metadata + `pageIds`) + `notes/<id>/pages/<pageId>.json`, Loan Loan and adapt those five points with back and forth tests.

#### Phase 4) v2.0 "Public Release"
- ) * * R2 * * privacy policy (`docs/privacy.md`, linked to Setup). * * R3 * * (manual): at Google Cloud → consent screen → policy URL + * Publish app *.
- ) * * R4 * * releases at GitHub: notes from the CHANGELOG, check tag = version, installation instructions to README and every release.
- ♪ R5 ♪ `integration_test/app_test.dart` (also in CI with Xvfb) + manual script `docs/testing.md`.
- Replaced with local bug registration`ErrorLog`) that users share by hand: consistent with "without analytics or third parties."
- ) * * p3 * * continuous displacement between fixed sheets (+ undo per page).
- ) * * p2 * * i18n (2026-10): all screens and warnings at `lib/l10n/app_{es,en,pt,fr,de}.arb`The app follows the system's language (other →).`AppError`/`userError`), results with `message(l10n)`. They are Spanish by design: contents saved in data (default titrates, page names / layers) and translated with `displayTitle`), remote catalogue of the market and technical diagnoses (`validatePack`, login).
- **v2.0 * * = Fitted p2 + R3 made + script of `docs/testing.md` That's a better place to get his best job.

#### Aparcado (poco valor ahora o coste alto)
A synchronized audio p4, a zoom window, a native latency R7 plugin (only if the 1.5's are necessary), and an other R8 platforms.

### Ronda 2026-10 (text, Drive, IU)
- Dics text: select format (bold / cursive / emphasized / beamed / color / highlighted / source), 11 sources interlined, move and tighten box, get rid of right and set to play the bar move the page.
- Figurines: straight highlight, axis setting. Drive: folder by notebook, select sync from Setup and notebook menu, login diagnosis. IU: new portades + "Your image" visible, redesigned marketplace.
- To be checked by tablet: text editing with S-Pen / keyboard and Drive login (register SHA-1 debug and release to Google Cloud).

### ) Visual identity of the Readme (2026-10)
- Icon Animated (`docs/assets/icon-animated.svg`) and four animations) how it works (pressure, palm rejection, figure, loop) in es / en, generated by `tool/docs_assets/generate.py` and linked from both README.
- The icon of the app * * already existed * * `assets/icon/` (Android adaptive) and conserves as that; there's no icon iOS/ Linux / desk (see below).

### To 2.0 (only that's missing)
> Distribution * * without Google Play * *: GitHub Reactions (APK signed by the IC in tags `v*`) and optionally IzzyOnDroid (F-Droid main does not support ML Kit / Google Sign-In). GPL-3.0-or-later.License

| # | Tarea | Detalle |
|---|---|---|
| R3 | **OAuth en producción** (manual) | Google Cloud → pantalla de consentimiento: URL de `docs/privacy.md` + *Publish app* (si no: 100 usuarios de prueba y tokens de 7 días). |
| T1 | **Prueba en tablet** | Superar `docs/testing.md`; verificar texto con S-Pen/teclado e inicio de sesión de Drive (SHA-1 debug y release registrados). |
| 1.5 | **Medir rendimiento** | `flutter run --profile` con `build/inklus_stress.inklus`; decide R7 y "páginas en archivos". |
| 0.4 | ✅ **Keystore de release** | Secretos `ANDROID_KEYSTORE_*` configurados en GitHub. |

| R3b | ✅ **Icono de escritorio** (hecho en 1.10.0) | `linux/` no tiene icono (la ventana sale sin él): copiar `docs/assets/icon.png` y fijarlo con `gtk_window_set_icon_from_file` en `my_application.cc`. |
| A1 | **Accesibilidad** | TalkBack/`Semantics` en biblioteca y barra, escala de texto del sistema (hoy solo hay tooltips). |
| L1 | **Latencia de tinta** («Ronda 2» del rework) | `getCoalescedEvents`, puntos predichos, curva de presión; solo si 1.5 la muestra alta. |
| Q1 | **Tests de lienzo** | Borrador, lazo, deshacer y painters con goldens (pendiente de la Ronda 2). |
| M1 | **Marketplace con contenido real** | Portadas, plantillas con imagen/PDF, planners y stickers; hoy solo plantillas paramétricas y paletas. |
| I1 | **Revisión nativa pt/fr/de** y READMEs pt/fr/de | Las traducciones son correctas pero sin revisión de hablantes nativos. |

Made from p1 p3, p7, p8, p1, R1, R2, R4 p6, R9: see versions 1.4 p1.8.

### ) after 2.0 (proposed, by value)
| Prioridad | Idea | Notas |
|---|---|---|
| Alta | **Vista doble en apaisado** | Continuación de P3 (`_neighbor`, desplazamiento continuo). |
| Alta | **Marketplace con contenido real** (P6) | Portadas, plantillas con imagen/PDF, planners y stickers en el catálogo; hoy solo hay plantillas paramétricas y paletas. |
| Alta | **Accesibilidad** | TalkBack/Semantics en biblioteca y barra, escala de texto del sistema. |
| Alta | **Reconocimiento de escritura en escritorio** | ML Kit solo existe en Android/iOS; evaluar alternativa gratuita on-device. |
| Media | **Latencia del lápiz** (R7) | Plugin nativo con *front-buffered rendering* + predicción, solo si 1.5 la muestra alta. |
| Media | **Páginas en archivos separados** | Solo si la medición con notas de cientos de páginas lo exige (ver Fase 3). |
| Media | **Varias notas abiertas / pestañas**, atajos ampliados, IzzyOnDroid | |
| Baja | Audio sincronizado (P4), ventana de zoom (P5), iPadOS/Windows (R8) | Aparcado: coste alto. |

### ) Inklus's own market

**Current status: * * `TemplateMarketplaceService` It's * * dead code * * (no screen uses it). It just handles * parameters * of integrated templates (type, color, spacing), and does not file, without validation, and points to an external repo (`nicblo/inclus-templates`). The cache / parseus structure can be re-used but the format has to be re-used.

**Proposal (cost 0 €, consistent with "all free"): * *

1. **Repository of its own * * `inklus-marketplace` (in your account or organisation of GitHub). Each package is a folder `packs/<id>/` with `manifest.json` + files `preview.webp`.
2. **Fingerprints and pallet pallet pallet with pallet and pallet pallet and pallet pallet pallet with pallet pallet and pallet pallet pallet and pallet pallet pallet and pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet pallet p@@
3. **Catalogue generated by CI * *: a GitHub Action valid each PR (JSON scheme, maximum sizes, image dimensions, permitted types), declared license CC0 / CC-BY, author) and published `catalog.json` v2 with * * sha256 * * from each file and `minAppVersion`.
4. **Free CDN distribution * *: `https://cdn.jsdelivr.net/gh/<usuario>/inklus-marketplace@<tag>/…` (global cache, with tag) or GitHub Reforms. The app checks the sha256 before installing.
5. **On the app * *: display * Market * (categories, search, preview, install / uninstall), installation at `inklus/marketplace/<packId>/`, offline use and installed packages appear in the templates selector, stick panel and cover.
6. **To publish * *: phase A by Pull Request (moderation with `CODEOWNERS`) and phase B, "Publish" button on an app that opens an * issue form * from GitHub or a free Cloudflare Worker that creates the PR and reactions or KV Workers.
7. **Legal * *: content standards, retirement process and required license by package.

Suggested initial content: actual weekly / monthly agenda (with days and header, current "planner" template is only a grid), Cornell, spreadsheet / engineering, millimetric paper, key pentagram, storyboard, calendar, 31 day custom tracker, portades and 3-4 stick packages.

### Retirement and financial assistance
| Tarea | Descripción |
|---|---|
| ✅ **Dividir `CanvasController` (estado)** | Hecho en 1.7.0: `canvas_view.dart`, `canvas_selection.dart`, `canvas_layers.dart` (`part` + mixins). |
| ✅ **Consolidar Drive legacy** | Hecho en 1.7.0: Drive y exportación solo trabajan con `Note`; `Document` queda para migración e importar `.inklus` v1. |
| ✅ **`AppPaths` único** | Hecho en 1.7.0: `lib/services/app_paths.dart`. |
| ✅ **Papelera de Notes sueltas** | Resuelto en 1.6.0 (`TrashEntry`, vuelve a su cuaderno). |
| ✅ **Timeouts de Drive** | Resuelto en 1.4.2: `_BearerClient` corta a los 60 s (todas las llamadas pasan por él). |
| ✅ **Pan sin límites** | Resuelto en 1.5.0 (Fase 1.4). |
| **Trazo activo incremental** | Medido en 1.5.0: no compensa (ver Fase 1.2). |

## Reg.

| Métrica | Valor |
|---|---|
| Archivos Dart (lib/) | ~96 |
| Líneas de código | ~27,800 |
| Tests | ~250 (23 archivos en `test/`) + integración + capturas |
| Modelos | 9 (`document`, `note`, `notebook`, `page`, `stroke`, `template`, `image_item`, `text_item`, `id`) |
| Servicios | 17 (+ `file_utils`) |
| Herramientas de escritura | 10 (pen, pencil, highlighter, calligraphy, brush, eraser, select, lasso, bucket, text) |
| Tipos de plantilla | 9 (blank, sheet, ruled, grid, custom, music, planner, habit, dots) |
| Pantallas | 8 (library, note_list, home, settings, onboarding, trash, reminder, writing_stats) |
| Widgets | 11 |

---

## ) Conventions to continue

- UI language and comments: * * Spanish * *.
- Track coordinates: * * world * * (independent from zoom) and the view applies `scale`+`translate`.
- Any mutation of the document goes through `CanvasController` (only source of truth, `ChangeNotifier`).
- Automatic local saving with 600 mt debebut and Drive individually copies each Note in format `.inklus`.
- The app is * * offlines--first * *: never break local flow by a network / account dependence.
- It's all * * free and open source * *: do not create premium functions and pay units.
- Icones: `dart run flutter_launcher_icons` (source at `assets/icon/`). Reread: `flutter build apk --release --split-per-abi`.
- CI: `flutter analyze` + `flutter test --coverage` + ABK debug + Linux and release signed in tags `v*`.
- Onboarding: lt's saved at `SharedPreferences('onboarding_seen')` = false after complete.
- **ToolType* * has 10 values: `pen`, `pencil`, `highlighter`, `calligraphy`, `brush`, `eraser`, `select`, `lasso`, `bucket`, `text`.
- **Stroke.shapeType* * remains as detected (`line`, `arrow`, `rectangle`, `circle`).
- **Data Hierarchy * *: `Notebook` → `Note` → `Page` → `Stroke/ImageItem/TextItem`.
- **Sync * *: Each Note is individually synchronized as `<noteId>.inklus` Drive.
