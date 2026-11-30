# Inklus architecture

Inklus is a Flutter handwriting notebook for Android tablets and Linux desktops. It uses Flutter 3.50, Dart 3.13 or later, and Material 3. Use the English catalog for new messages.

## Development commands

```sh
flutter pub get
flutter analyze
flutter test
flutter test integration_test -d linux
flutter gen-l10n
flutter run -d linux
flutter build apk --debug
dart run flutter_launcher_icons
```

## Source map

| Location | Responsibility |
| --- | --- |
| `lib/models/` | Notebooks, notes, pages, layers, ink, text, images, templates, geometry, and legacy documents. |
| `lib/logic/canvas_controller.dart` | Editor state and gestures, per-page undo, page navigation, selection, layers, and saving. |
| `lib/logic/` | Stroke rendering, shape detection, point snapping, palm rejection, ruler geometry, erasing, and pen presets. |
| `lib/services/storage_service.dart` | Notebook and note files, serialized index updates, atomic writes, trash, and recovery. |
| `lib/services/` | Import and export, encrypted backups, search, reminders, OCR, Google Drive, audio, and version history. |
| `lib/services/marketplace/` | Bundled and remote catalogs, pack installation, and file integrity checks. |
| `lib/ui/canvas/` | Canvas input, painting, live overlays, and geometric construction tools. |
| `lib/ui/editor/` | Toolbars, tool settings, selection controls, page navigation, and audio controls. |
| `lib/ui/notebook_library.dart` | Library navigation, search, folders, favorites, grid and list views. |
| `lib/ui/home_screen.dart` | Notebook editor and its toolbar, canvas, selection bar, and pages panel. |
| `lib/l10n/` | Message catalogs and generated localization classes. |
| `tool/screenshots/`, `tool/stress/` | UI captures and notebooks for performance testing. |
| `marketplace/` | Pack sources, validator, and catalog build workflow. |

See the [design system](DESIGN_SYSTEM.md), [translation guide](TRANSLATING.md), [release guide](RELEASING.md), and [roadmap](../ROADMAP.md).

## Interface rules

Summary [`DESIGN_SYSTEM.md`](DESIGN_SYSTEM.md).

## Critical editor workflows

### 1. Stylus and palm rejection `drawing_canvas.dart` + `logic/palm_rejection.dart`
- A `Listener` ** raw ** receives ALL events (does not participate in the management sand), including `onPointerHover` (the pint's pint sign "pint close").
- `PalmRejection` (pure, tested): a touch is ruled out if there's a stick, floating close, up about < 400 ms, or if `radiusMajor` The lover ** only ** blocks if the finger can edit (finger drawing, selection or text) or with `strictPalmRejection`The finger sails with a single pencil but the pencil goes up (# 11: TCL T-Pen sends a lover from far and without pause). `_rejectPalmInProgress()` Cancel the sign / bread that's fingering.
- The status of the pencil is updated ** at the beginning ** of `_onPointerUp/_onPointerCancel` (before any `return`): otherwise, she remained "supported" forever.
- `invertedStylus` or `kSecondaryStylusButton` (S-Pen button) = draft for that figure. ** No ** there are destructive shortcuts with the pencil.
- `controller.onStylusDetected()`: first time goes to * just pencil * (`fingerDrawingEnabled=false`, persisting); then ** a finger moves ** the page (`_oneFingerPans`) and two fingers do zoom. The zoom is incremental (with no leaping as fingers come in and out).
- Rule (`logic/ruler.dart`): a fixed size on screen, a finger onto it drags and a second finger broken (`_rulerPointers`) and the strap's attached to an edge only if ** starts ** at < 26 px from it (`RulerGeometry.snapFor/project`).
- Fixed sheet: `_setView` clamp with `clampToWorldRect` (The leaf and its neighbours stacked)
  lose sight) and an infinite canvas with no limit.
- **Continuous displacement ** (`continuousScroll`, persistent): the fixed leaves are stacked
  (`_neighbor(±1)`, separation `pageGap`); `CanvasPainter.neighbors` pines (only first sheet)
  pics the desk: `paintWorld(paintDesk:)`). When the centre of the sight enters a neighbor,
  `_enterNeighborPage` and makes them currently moving `translate` same (without a leap) `beginStroke`
  takes the neighbor if the sign starts with her. Undo is ** by page ** (`_undoStacks[page.id]`).
- Conversion: `world = (local - translate) / scale` (methods `viewportToWorld`/`worldToViewport` The fixed sheet is ** focused on the origin ** of the world (`fitView`, `paintWorld`and rule).

### 2. Canvas paint layers `drawing_canvas.dart` (CanvasPainter / ActiveLayerPainter)
- **Reconfirmed cape ** (template + images + strokes) inside `RepaintBoundary`His. `shouldRepaint` Comparison `contentVersion` (increased) `_touch()`) + `scale`/`translate`/`sheetSize`/`imageCache`: if you only change the active figure, Do NOT recite (there's optimization).
- **Bread / zoom by composition **: while `_viewGesture` (bread / zoom) is active, `CanvasPainter` draw a `ViewSnapshot` (`toImageSync` from the viewing at first) transformed and paints only the outpitted fringes (`uncoveredStrips`) and re-takes it if the content changes or the zoom varies by × 1.6 and free it as it drops (clear repainted). Any other gesture that moves the view continuously should be activated `_transforming`.
- **Active cape ** (currently in progress, draft cursor, selection) above `shouldRepaint => true` The current figure uses a list of mutable points (add = O (1)) and as you drop them, it freezes (`List.unmodifiable`).
- `page` It moves into place (the instance never replaced), so the versioner's by an accountant, and not an identity. `_touch()` = actual change (recapes + saved agenda) `_touchLive()` = live drag (only reprints and keeps in the commit).
- `paintWorld` does ** culling ** with `stroke.paintBounds` and applying layer opacity with a `saveLayer` by phase (`_LayerPainter`). The cache of images exposes `version` so that `CanvasPainter` Repint after complete decode.
- The editor does NOT rebuild the screen at every point: `ControllerSelector` + granular (`toolContextNotifier`/`bottomBarContextNotifier`That's what I'm talking about. `notifyListeners()` and only if they have been shown).

### 3. Undo / Redo `undo_stack.dart` + `canvas_controller._applyAction`
- Each operation pushes a `CanvasAction` with `strokesAdded/Removed` + `imagesAdded/Removed` + `textItemsAdded/Removed`. `_applyAction` use `applyOrderedSwap`:: if an added has the same id that a remove will be replaced ** in its position ** and if the action brings `strokesRemovedAt/AddedAt` (draft, remove selection → `CanvasAction.strokeDiff`) Reinserted by index. `addAll` at the end (change the z-order). Images: `updateImageLive` during trawling (without action) and `commitImageChange(before, after)` as they have been released (a single action).
- When creating derivative strokes use ALSO `copyWith`/`translated` (retain cape, figure, pilling and adjustments) `Stroke(...)` He's a man with his own bad and bad.

### 4. Exportation `export_service.dart`
- `paintWorld` (g) `world_painter.dart`) paints template and images and strokes into a given rect and the canvas calls with the transformed rect and export with the rect of the contents → what you see = what you export.
- `renderPagePng` I have to do `canvas.translate(-bounds.left, -bounds.top)`: boundaries start at negative (focused sheet).`test/export_test.dart`).
- `paintWorld(viewScale:)`: constant template line thickness at display and level of detail (`_lodSpacing`) for infinite patterns as you get away from the zoom.

### 5. Editor, pens and selection
- `EditorToolbar`: play a tool and play it ** again ** open its pound.
- `PenPresetsController.activate()` apply pen (with storage `_applying` to avoid copying the color of
  previous); `HomeScreen` Listen `bottomBarContextNotifier` and call `syncFrom` to save changes.
- Lace: strokes by instance, images and text ** by id ** and move / scale / rotate keep instant at
  first frame and `commitMoveStrokes`/`commitTransformSelection` push a single action with the three
  (text doesn't rotate: only move). Copy / paste / double: all three types. Color and thickness:
  Just strokes. `selectionHandles` (same source for painting and detection).
- Paper (`StorageService.loadTrash` → `TrashEntry`): notebooks (his notes go in `noteIds`No.
  sueltas), notas sueltas (marca `_trash.notebookId` → vuelven a su cuaderno) y legacy; `_trash.deletedAt`
  (or date of file) and purge automatic 30 days.

### 5b. Rich text boxes
- `TextItem.runs` (`TextRun` in `models/text_item.dart`): by instalment `[start,end)` about that of the box, `applyRunStyle`/`adjustRunsForEdit` are pura (tested). `models/text_layout.dart` = ** unique source ** of style / height (`textItemStyle`, `buildTextItemSpan`, `measureTextItemHeight`): canvas, export and editor share. `assets/fonts` (OFL) `third_party_licenses/`).
- `TextEditOverlay` ** brother ** (no son) of `Listener` of the canvas `DrawingCanvas`: if you become a child, touch your bar gets to the original bug. `TextField` with `RichTextController` (Refixes sections at each text change) and the bar acts on selection (or the whole box without selection) and lives with `TextFieldTapRegion` + `ExcludeFocus`. Fixed top strap while typing (`_topWorld`).
- Undo: `addTextItem` Do not push action. `commitEditingText()` (idempowerful) push A (add / replace / remove). with text tool, touch an existing box the edit (`textItemAt`).
- Figures: the only straight and straight (`ShapeDetector.detect(lineOnly:)`, greater tolerance), every nearly horizontal / vertical line conforms to the axis (± 4 °, highlight ± 8 °).

### 6. Marketplace and search
- `MarketplaceService.validatePack` = rules of `marketplace/bin/build_catalog.dart` (keep them).
- Install: download → check size and sham56 → `writeAtomic`If something goes wrong, the package will be deleted.
- `SearchService.indexNote` as they open and leave a note and have been recognised (OCR, "Indexate
  write, "" Convert to text ") is saved with `setHandwriting` and remains at regresdexing.

### 7. sync `drive_sync_service.dart` (Google Drive, offlinesfirst)
- **Singleton ** `DriveSyncService.instance` (`ChangeNotifier`): the session is shared between library and editor and the pic) listen with `Listenable.merge([controller, service])`.
- `signIn()`: `GoogleSignIn.instance.authenticate(scopeHint: [drive.file])`The ** access token does NOT come at `authentication`** (v7 only brings idToken): requested with `account.authorizationClient.authorizeScopes([drive.file])` (interactive) or `authorizationForScopes` (silent, can come back null).
- Any call to `GoogleSignIn.instance` been `await _ensureInitialized()` (`initialize(serverClientId:)` once only and retiring if it fails).
- `restoreSession()` (silent, One Tap) is called as they start up `NotebookLibraryScreen`.
- `restoreLibrary(storage)` (Setup → "Rewind from Drive"): last-write-wins per note, those that do not exist at local level go to a new "Drive Recovery" notebook. `_BearerClient` 60 r timeout
- Backup: `Inklus/<Cuaderno>/<Nota>.inklus` at Drive (folder per notebook and file per note, both identified by `appProperties` `notebookId`/`noteId`, and by name: rename only renombra, old copies `<id>.inklus` from the root are found and re-placed as they come up). `restoreLibrary` returns every note to his notebook as per his folder. `lastSignInIssue` keeps the details when Android reports "cancelled" (usually SHA-1 without registration) and the IU shows them. Upsert does not double in its own format `InklusFormat` (document + ** embodying images ** → backup is autocontained). Rewind: list folder, matter every `.inklus` (Expand images to `<appSupport>/inklus/restored/<id>/`) and select the most recent by `updatedAt`. `googleapis` 16 (`drive/v3.dart`): `files.create/update` with `uploadMedia: commons.Media`and with PET `alt=media` track `_BearerClient` (http).
- Automatic Backup = silent (if the scope isn't authorized to be omitted, the place already protects); 'Up Now' uses `promptForConsent: true` (may show consent).
- The IU's been found by `controller.onRemoteSync` (callback at each local storage place) `HomeScreen` It brings it together: max. an up every 20 s + as you leave) and `controller.replaceNote(note)` after we have restored.
- Retiring from the editor: `_goBack()`/`PopScope` Do `await controller.flush()` before `pop` (library reads up to date) `HomeScreen.dispose` Do `controller.dispose()`.
- Exportation (an editor's menu): PNG / PDF page, ** PDF notebook ** (`renderNotebookPdf`) and ** .inklus ** (`InklusFormat.exportBytes` → `FilePicker.saveFile`).

## Secrets

- Never read / print / write passwords from `android/key.properties`or `client_secret*.json`. For prints use `keytool -list` passing the password by replacing commands and filtering only `SHA1`.
- The client ids OAuth and SHA-1 are public. `allowBackup=false` and `usesCleartextTraffic=false` The CI has a job. `secret-scan` (Gitleaks).

## Version-specific behavior

- **file_picker 13 **: Static API `FilePicker.pickFiles()` → `List<PlatformFile>` (multi- select by default) `allowMultiple`/`withData` ), `FilePicker.pickFile()` → `PlatformFile?`, `FilePicker.saveFile({fileName, bytes})` → `Uri?`♪ No ♪ `FilePicker.platform`.
- **Flutter 3.50 / `material_ui`**: mattered `package:material_ui/material_ui.dart` (No `flutter/material.dart`). Delegates: **`kLocalizationsDelegates`** (`lib/l10n/l10n.dart`), never `AppLocalizations.localizationsDelegates` (gen-l10N generates those of `flutter_localizations`and they do not serve `material_ui`: the app was without text from Material). `l10n.yaml` Silves the notice in the code generated. AGP ≥ 9.1.1.
- **google_sign_in 7 **: requires `GoogleSignIn.instance.initialize(serverClientId: <cliente web>)` ** once and after ** before any other call (if not: "serverClientId have to be provided "). `GoogleSignIn.instance.authenticate({scopeHint})` / `attemptLightweightAuthentication()` (One Tap). `authentication` Just get `idToken`and access token are requested with `authorizationClient.authorizeScopes/authorizationForScopes`. `default_web_client_id` is ** manually ** `android/app/src/main/res/values/strings.xml` (lt's no longer generated by Google-services and does not use Firebase).
- **Googleapis 16 / `_discoveryapis_commons`**: `drive.DriveApi(client)` with `uploadMedia: commons.Media(Stream.value(bytes), len, contentType:)`; `files.update(File request, String fileId, ...)` (request goes first!) googleapis_auth does not export its `AuthenticatedClient` → use `_BearerClient` and its `http`.
- **No Firebase **: The app does not initialise or depend on Firebase (it was deleted). If reintroduced, `main.dart` you have to call `Firebase.initializeApp()` before we play `FirebaseAuth.instance` (cause of crash at startup).
- **perfect_freehand 2.5.2**: `getStroke(List<PointVector>, options:)` → `List<Offset>` (polygon). `StrokeOptions` has `size/thinning/smoothing/streamline/simulatePressure/start/end/isComplete` (without `roughness`). `stroke_engine.dart` care about `hide StrokePoint` (collision with our model).
- **pdf 3.x**: `pw.Document`, `pw.Page(pageFormat: PdfPageFormat...)`, `pw.MemoryImage(pngBytes)`.
- **Google Drive API ** should be enabled in the Google Cloud project (`inklus`) and scope `drive.file` on the OAuth consent screen and without that sign-in gives error `403 accessNotConfigured`.
- `MaterialApp` Flutter export `Page` (navigation): where our `models/page.dart` with material, use `hide Page`.

## Data model (JSON)

`Notebook{id,title,noteIds[],color,coverStyle,coverImagePath,tags}` → `Note{id,title,createdAt,updatedAt,pages[],recordings[{id,path,startedAt,durationMs}],flashcards[{id,page,front,back,due,iv,ease,reps}]}` → `Page{id,name,template,strokes[],images[],textItems[],layers[],bookmarked,links[{x,y,w,h,to}]}` → `Stroke{id,tool,color,size,points[{x,y,p}],fillColor,layer,shape,th,sm,sl,ts}` (`ts` = instant if audio was recorded `tool: tape` = tape, `shape: tapeOpen` Unfilled), (`Document` = legacy format, migration only), `ImageItem{id,path,x,y,w,h,rotation,layer}`, `TextItem{id,x,y,w,text,fontSize,color,layer}`, `PageTemplate{type,lineColor,spacing,imagePath,infiniteFill,customW,customH}`, `Layer{name,visible,locked}`. Stretch and images at ** world coordinates ** and layers leak visibility.

## Business rules

- The ** library ** (`NotebookLibraryScreen`) is the start screen → `NoteListScreen` → `HomeScreen(note:, notebookId:)`and that receives `Note` Loaded (doesn't read them from disc). Reforms and miniatures are refreshed.
- `StorageService`: `index.json` (`formatVersion: 2`, metadata by `updatedAt`) + `notebooks/<id>.json` (only) `noteIds`) + `notes/<id>.json`. Any writing goes through `writeAtomic`and any changes to the `_updateIndex` (Retirement tail). Changes of a notebook that do not touch the content (create / rename / double / delete note, title, color, labels) go by `_editNotebook` (only) `notebooks/<id>.json` + index, ** without * Loading and Rewriting) `saveNotebook` Rewrite all and it's just for new / imported notebooks. `saveNote` Do `touch()` ** before ** to write (`touch: false` for restored copies: they have their date). `.inklus`: v2 = has `notebook.json`and / or v1 / note = `document.json` (also leads) `format.json`The images live in `inklus/images/` shared `collectOrphanedImages` clear the nonreferred (active notes, paper and versions) with 10 min of grace.
- Migration: `current_document.json` or an index v1 (`documents/`) they become Notebook + Note automatically.
- Infinite canvas: templates `blank/ruled/grid/custom+infiniteFill`with a finite leaf: `sheet/custom sin relleno` (cut to leaf).
- `fitView` The finite leaf focuses or puts an infinity of 1.0 zoom.

## Design decisions (made and open an issue before propose to change them)

- **All free, without premium. ** Inklus is open source and will have no pay functions. GoodNotes/ Samsung Notes / Notability are implemented here free of charge.
- **Drive conflicts: last-write-win.** When two devices edit the same notebook, the document with `updatedAt` more recent wins. It's easier to get worse and avoid loss of unintended content. The user can watch all versions in Drive (menu) and restore them as they wish.
- **Backup matching: AES-256-GCM + PBKDF2-HMAC-SHA256 (100k) ** with `cryptography` (replaced the original XOR). `[salt 16][nonce 12][ciphertext][tag 16]`, `BackupCrypto`The key is derived from the UTF-8 bytes of the password and the decipher reacts with `codeUnits` To open old backups.
- **Selective Sync **: `NotebookMeta.syncEnabled` (null = true by default for compatibility). The automatic backup only uploads notebooks with enabled sync.
