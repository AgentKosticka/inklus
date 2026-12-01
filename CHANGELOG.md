# Changelog

Versions follow [Semantic Versioning](https://semver.org/).

## [2.5.1] — 2026-12-01

**Added**
- **Circle it, and it is read.** The functions bar and the geometry bar each have a tool that is the lasso and "to function graph" or "to geometry" in one: circle what you wrote and it is converted at once. The graph editor has "From handwriting" next to "Add function": the editor steps aside, a written function is circled and read, and the editor comes back with it.
- **Axes you can see.** The graph editor shows a small picture of the axes with a letter at the end of each, and a 2D/3D switch above it. Drag a letter onto an axis, or tap an axis to pick one; the letters left over are sliders. With both axes of a plane chosen, a statement is read as a relation between those two letters: `x² − y² = a` over x and y is a curve, with a to slide.
- **Locks.** A graph's view can be locked (its menu, its editor, and the bar of the selection): two fingers on it then move the page. A parameter can be locked in the editor: the graph shows it as `a = 2` with a lock instead of a slider.
- **Copy and paste formulas.** Hold a function field for Copy, Cut and Paste. A formula is copied as LaTeX, and LaTeX that is pasted in is converted.
- **Page styles in one place.** The pattern of a page and how far it goes (a single sheet, a long page, a wide page, infinite) are chosen separately, from pictures of what they give; hexagons are a new pattern.

**Changed**
- **Typing a formula follows the formula.** The name of a function gets its brackets at once (`abs` → `abs(…)`, `log_2(…)`), and `^` opens a power that `)` leaves again, so the cursor has a place inside a power and a place behind it. The arrows step over a whole name or sign, and deleting takes a whole one (`abs(…)`, `≤`). `2x = y` is shown as it was typed.
- **A finger's tap is the same whatever the pen does.** With the lasso, the eraser or the bucket in hand, a finger tap on a graph or a construction selects it, as it does while writing.
- **The lasso takes what it touches.** A graph, a picture or a text box is picked up by a loop that crosses its frame or goes around a corner of it; it no longer has to be inside whole. A loop drawn wholly inside a graph still leaves the graph out, so what is written on it can be picked up alone.
- **More points are marked:** on inequalities, on statements that are not solved for y (`2y = 4x`), and where a curve such as `x² + y² = a²` crosses the axes or a function. They stay marked while a slider is dragged or the view is moved, and a coordinate that is shown follows its point.
- **Finer curves.** Graphs are sampled about twice as finely, in the plane and in space. While a parameter is slid only the statements it is in are worked out again; the others keep their full detail.
- In a view of space a surface is named for both letters it lies over: `f(x, y)`.
- The bar of the selection opens with a badge that says what is selected, where a bare number stood.
- An update fetches the APK built for the device's processor, which is less than half the size.

**Fixed**
- **Surfaces end cleanly.** Where a surface leaves the box or its domain it is cut there, in a straight line, instead of in steps the size of a grid cell. Towards a pole it rises or falls to the side of the box where it used to leave a hole.
- A tap on a function field brings the keyboard back when it had gone away.

## [2.5.0] — 2026-12-01

**Added**
- **Function graphs.** A graph is a small coordinate system on the page. Write `f(x) = …`, `y = …`, `x = 2`, an inequality such as `y ≤ x²`, or a curve like `x² + y² = 4`; functions may carry any name (`f1`, `g`) and any variable, and may call each other (`g(x) = f(x) + 1`, `f'(x)`). Other letters become sliders, in the editor and in the graph itself. Zeros, extremes and intersections are marked, and a tap on one shows its coordinates (`(π/2 + 2kπ, 1)` for a function that repeats). Gaps of one point are drawn as empty circles, and the statements are typeset in the corner.
- **More mathematics in graphs:** logarithms with any base, roots of any index, fractional powers of negative numbers, `Re`/`Im`, derivatives, integrals, limits and sums, with the derivative or the area under a curve shown on request. A basic 3D view draws functions of two variables as surfaces; which letters are axes and which are sliders can be chosen.
- **One editor for a graph:** its functions, their styles, sliders, axes, range, background and the 3D switch in a single dialog, with the page following every change. Formulas are shown as mathematics while they are typed.
- **Two fingers inside a graph** move and zoom what it shows; side by side they stretch only the horizontal axis, one above the other only the vertical.
- **Written formulas are read.** Lasso a handwritten formula to turn it into a graph. A downloaded formula model reads the whole layout (fractions in fractions, roots, limits); a second reader takes the strokes apart, and the two are combined. The app remembers how you write each symbol from every reading you confirm or correct, on the device only.
- **Check steps.** Lasso a derivation: every line is compared with the one above it. A wrong step is named where it happens, with the solution it loses or adds, or the values for which two expressions differ. It finds wrong steps by trying values; it does not prove right ones.
- **A long page:** A4 wide, growing downwards as its end is reached (Templates → Long page).
- **Notes open where they were left:** the same page, zoom and position.
- **Hold for a menu.** Holding a finger or the pen on an empty place offers Paste (there) and Select all; holding an object opens its menu.
- **Zoom lock**, on the zoom control: two fingers then only move the page.
- **Three-finger tap to redo**, with the two-finger undo gesture (still off unless switched on).
- Regular polygons are built from real points and segments that stay regular and move as one; their side lengths can be shown together.
- Greek letters in formulas, typed or by name (`theta`, `alpha`).

**Changed**
- **One app, two downloads.** There is no light variant any more. Handwriting recognition is fetched when the app is first opened, in two parts: reading handwriting as text (from Google), and reading formulas (32 MB, from the Inklus releases on GitHub, checked against a fingerprint built into the app). Each can be cancelled, with what is lost without it said first, and fetched again from Settings.
- **One cursor** for geometry and graphs: tap to select, drag to move, hold for the menu.
- **The pen writes, everywhere.** A pen stroke that starts on a point, a line or inside a graph is ink; a pen tap on an object selects it, a pen hold opens its menu. The pen still drags a graph's slider.
- **A finger moves what is selected.** While writing, a finger that lands on an object scrolls the page unless the object is selected; tap it first. Two fingers on a selection scale and turn it, each only once it is clearly meant, so a twist does not resize.
- **Turning shows its angle** and snaps to 0° and every 45°.
- **Two fingers scroll without zooming** until they have clearly spread or closed, and a pinch that ends near 100% or the size at which the page fits settles there.
- **A flick lets the page run on**; any touch stops it.
- A lasso or a carried selection held at the edge of the screen scrolls the page under it.
- The clipboard belongs to the app, not to one note: what is copied in one notebook can be pasted in another, and lands in view.
- A tap no longer opens an object's menu; holding it does.

**Fixed**
- **Graphs are drawn once.** A graph used to be worked out again on every repaint of the page; it is now kept as a picture until it changes. Dragging a graph on a 90 Hz tablet runs at 90 frames a second.
- What a resting hand dragged or scrolled is put back when the pen lands.
- A pen whose press opened a menu no longer counts as resting on the page, which had blocked all finger input afterwards.
- Of two points in the same place, the one that can be moved is picked.
- The empty-library message scrolls on a low window instead of running over its edge.

## [2.4.0] — 2026-11-30

**Added**
- **A menu for pictures.** Tap a picture with a finger and a small bar opens above it: crop, lock in place, duplicate, delete. Cropping never cuts the file, so a crop can be widened again later. A locked picture cannot be moved, resized or caught by the lasso until it is unlocked, and ink written over it can still be selected.
- **The pen writes, a finger handles.** A finger tap picks a picture and a finger drag moves the picked one instead of scrolling the page; the pen always writes straight over pictures and puts the menu away.
- **Lock a shape's proportions.** A selected construction can be locked from the selection bar: dragging one of its points then keeps the figure's shape instead of bending it.
- **Arrange the palette.** The colours shown in the toolbar have their own row in the palette; hold a colour to pin it, edit it or move it earlier or later.

**Changed**
- **One look for everything that floats.** Bars, popovers, menus, dialogs and sheets share the same corners, border and shadow. In the dark theme each layer nearer to you is a little lighter than the one behind it; in the light theme a popover dims the page slightly and a dialog dims it more.
- The layers panel and the pages panel use the same surface.

**Fixed**
- **A dark page is as fast as a light one.** The page is now painted in its dark colours directly instead of being filtered afterwards. On a 90 Hz tablet, scrolling a dark page went from about 38 to about 88 frames a second and dragging a locked figure from about 21 to about 90.
- **Photos keep their colours on a dark page**, on the page itself, in page and note thumbnails and on flashcards. Flashcards follow the dark page too.
- The box a text is typed in follows the dark page.
- The frame and handles of a rotated picture turn with it, and resizing a rotated picture keeps the opposite corner in place.
- Two fingers zoom the page even when one of them lands on a point or a line of a construction.
- A construction under the ruler can no longer be grabbed through it.

## [2.3.1] — 2026-11-30

**Fixed**
- **Any colour, exactly.** A hex code typed into the colour dialog is applied as it is typed and returned digit for digit; before, it only counted after pressing Enter and could shift by a step. Eight-digit codes are accepted too.
- **No more clamped colours on a dark page.** The dark page now turns the lightness of every colour round exactly, keeping its hue and vividness: black ink is white, white paper is black, and a pure red, blue or orange is shown as it is. Every colour you pick or type therefore appears on the page as chosen. Where the renderer cannot run the exact filter, the previous approximation is used.
- The colour dialog no longer touches a disposed text field while it closes.

## [2.3.0] — 2026-11-30

- A regular polygon now gets a named point at every corner. The extra corners follow the two defining points and can be used by other tools.
- While the geometry bar is only standing by (the pen has the page), the geometry button closes it.
- "To geometry" understands right-angle marks: a small square or a quarter circle with a dot in a corner makes that corner exactly 90°, and squares up a loosely drawn four-sided figure. Right angles are drawn with that mark instead of a number.
- When a sketched triangle cannot be built from what was written on it, a dialog shows the triangle with a button on every side and corner: tap one to give or correct its length or angle, build once the values settle it, or use the sketch for the rest.
- The lasso bar sits under the geometry bar when both are showing.
- **The colour wheel works**: the hue is picked where the ring shows it (it was a quarter turn off), the wheel no longer stutters while dragging, and going through grey or black no longer snaps it back to red. On a dark page the colour you pick is the colour that appears on the page.
- **One palette everywhere**: pens, text and geometry share the same personal palette, with the "+" swatch for any colour, press and hold to pin or change a colour, and colours you keep using replacing unused ones. Colours you write with count too.
- "Show length" and "Show radius" moved from the tool list into the menu of the segment or circle itself, where they can also be hidden again.
- The toolbar no longer shows the note's name, and shows the page number only for notes made of sheets. Rename a note from ⋮ → Note → Rename note.

## [2.2.0] — 2026-11-30

**Changed**
- **Geometry lives in the toolbar.** The geometry button opens a geometry bar under the toolbar with every construction tool, the current colour and line style, polygon sides, the radius option and a close button. Tapping the button again opens the toolbox, which stays open while you pick a tool and adjust its style. A hint at the bottom says what the next tap does.
- **Construction tools hand the page back to the pen** after one object, so writing simply continues; the geometry bar stays for the next object until you close it. Lock the tool ("Keep tool active") to build several objects in a row.
- **One tool for existing objects.** "Select and edit" replaces Move point, Rename and Delete: drag a free point to move it, tap any object to rename, restyle or delete it.
- **Points respond while you write.** With a pen tool active, drag a point with the pen or a finger to move it, or tap it for Rename, Style and Delete.
- **Dark theme covers the page.** In the dark theme the page and its thumbnails are shown dark (inverted lightness, same hues). ⋮ → "Light page" / "Dark page" overrides it. Stored colours and exports do not change.
- A finger that is not allowed to draw scrolls the page while a construction tool is active.

**Added**
- **Sketch to geometry**: lasso a rough figure and choose "To geometry". It recognises circles, ellipses and polygons with up to six sides, whether drawn in one stroke or side by side, and gives the construction the colour of the pen. Rectangles and squares are squared up and five- and six-sided figures with similar sides become regular. Letters at the corners name the points; a number beside a side sets its length in centimetres and a single length simply resizes the figure. A triangle is drawn exactly to its written sides and angles; when two sides leave the angle open, Inklus asks before taking it from the sketch, and says so when no such triangle exists.
- **To ink**: a selected construction becomes exact pen strokes whose corners still meet, with a dot for every point and a text box for every name and measurement.
- **Fill for constructions**: the fill tool colours circles, ellipses, regular polygons and any area enclosed by segments. The fill belongs to the construction and follows its points; filling again with the same colour removes it.
- **Ellipse** (two foci and a point) joins the geometry tools.
- **More geometry tools** under "More tools": midpoint, perpendicular line, perpendicular bisector, angle bisector, tangents, ray, vector, segment with given length, polygon, polyline, circle through three points, compass, semicircle, circular arc, arc through three points, angle, angle with given size, show length or radius, reflect (in a point, a line or a circle), rotate, dilate and translate.
- **Pin the tools you use**: the geometry bar shows your pinned tools. Press and hold any tool in the toolbox (second tap on the geometry button) to add it to the bar or take it off.
- **Circle by radius**: choose the centre, then "Radius" and type a length in centimetres, the same centimetres the ruler shows. The radius can be changed later from the circle's menu.
- **Names for lines, segments, circles and polygons**, not only points.
- **Names stay readable**: each name is placed where the fewest lines, circles and other names pass, and moves when the construction changes.

- **The move tool picks up constructions**: tap a point, line or circle to select it with the points it hangs on, then drag it.
- **The eraser cuts lines where it touches them**: everything from that spot outwards goes, and dragging inwards keeps shortening the line. The part between its two defining points always stays.
- **After a lasso selection is let go, the previous tool comes back** instead of the move tool.
- **Tool choices are remembered** across notebooks and launches: the pen in hand with its colour and sizes, the eraser's kind, shape straightening, haptics, and the geometry colour, pattern, polygon sides and last tool.
- New lasso and eraser icons, a lasso that looks like a rope, and one shared look for every bar that floats over the page.
- Geometry colours are shown as the page will draw them (on a dark page black ink is drawn light). Colour and pattern open as a small popover next to what is being styled: the bar's colour dot, a single object, or a whole lasso selection, which is restyled together.
- **Pens the Samsung Notes way**: the toolbar has one pen and one highlighter, followed by five saved colours and three saved thicknesses. One touch writes with a saved colour or thickness (picking the pen up from any other tool); a second touch on the one in use changes what is saved there, and a second touch on the pen changes its type. Pen colours from earlier versions become the first saved colours.
- Pen colours in the toolbar and popovers are shown as the page draws them, so on a dark page the black pen is shown light, as it writes.
- **A geometry palette of your own**: pick any colour with the "+" swatch, press and hold a swatch to pin it or change it, and colours you keep using take the place of the ones you never use. It is remembered like the other tool choices.

**Removed**
- The marketplace (template, palette and sticker catalog). Palettes and stickers installed by an earlier version keep working.
- Google Drive backup and Google sign-in, together with the unused encrypted-backup format.
- The pen cursor circle shown under a hovering pen.

**Fixed**
- "Next" and "Create notebook" were hard to read in the dark theme.
- A line break shown as the characters `\n` in the empty library hint and the restore-version dialog.

## [2.1.0] — 2026-11-30

- Draw a line or segment by tapping two points or dragging a preview into place. Pan and pinch with two fingers while a construction tool is active.
- Tap a crossing to mark it, or select two lines, segments, or circles to mark their intersections.
- Rename and delete objects from the geometry palette or their Move-tool context menu. Touch an infinite extension with Delete or the notebook eraser to trim that side.
- Lasso diagrams and handwriting together. Copy or duplicate a diagram with its original point names or assign fresh names to the copy.
- Choose geometry colors and solid, dotted, or dashed outlines before drawing, on an existing object, or for a lasso selection.

## [2.0.2] — 2026-11-30

- Construct points, lines, circles, regular polygons, parallels, and named intersections alongside handwriting. Drag a defining point to update its dependent constructions.
- Snap construction points to the ruler and protractor. Insert geometric notation in editable text boxes.
- Use English as the source language for interface translations and contributor documentation.
- Reuse Android toolchain caches and publish signed Android and Linux packages from CI build artifacts.

## [2.0.0] — 2026-11-26

**Added**
- **Audio synced with your writing**: microphone button in the editor toolbar. While playing, writing that hasn't happened yet is faded and tapping a stroke with a finger jumps to that moment. Recordings travel in `.inklus` copies, Drive and the full backup.
- **Study cards with spaced repetition**: lasso-select the question → “Study card” (and the answer, if you want); review them in ⋮ → Note → Study with “Again / Good / Easy”.
- **New version notice**: the app checks GitHub once a day and offers to download the latest release's installer (can be turned off in Settings; also “Check for updates now”).
- **Tabs**: ⋮ → Note → “Open in tab” opens another note from the notebook; switch between them from the strip under the toolbar (up to 8).
- **Study tape** (tools menu): cover an answer and tap it with a finger to reveal or hide it again.
- **Links between pages**: lasso-select → “Link to page”; a finger tap jumps to that page (great for planners).
- **Notebook contents**: give pages a title and see them, along with bookmarked pages, in the “Contents” view of the pages panel.
- **Pen cursor**: when the pen is near, a circle with the pen's (or eraser's) size and colour shows under the tip.
- Per-tool **pen sensitivity** in the stroke options.
- **View → Ignore fingers while the pen is near** option to bring back strict palm rejection (translated into all 5 languages).
- Marketplace: 4 sticker packs, 2 template packs (printable planner, engineering/isometric/polar paper) and new palettes.

**Accessibility**
- With very large system text (200%) the editor toolbar, the library navigation and the theme selector no longer overflow.
- The “100 %” zoom button has the minimum touch size (48 dp) and the close button in “New notebook” is announced by TalkBack.
- Automated accessibility checks (labels and touch size) on the editor, library, Settings, Marketplace, Study and New notebook, plus golden tests for canvas painting.

**Fixed**
- A notebook's `.inklus` copy lost page bookmarks.
- With a pen **hovering** near the screen (e.g. TCL NXTPAPER + T-Pen 2), a finger now **scrolls and zooms** in pen-only mode; it used to be blocked until the pen moved away. A pen that is touching or was just lifted still blocks the palm. Thanks to the reporter (#11).

**Changed**
- Flutter 3.50 (`material_ui`), Android Gradle Plugin 9.1.1, `googleapis` 19, `file_picker` 13, ML Kit 1.0 and `archive` 4.7.

## [1.10.1] — 2026-11-06

**Fixed**
- Advanced stroke settings (pressure, smoothing and stabilization) are now **saved per tool** and kept after leaving the note and reopening the app (they used to reset to their defaults). Thanks to the reporter (#10).
- The **paint bucket** grouped connected strokes incorrectly when the stroke joining them was earlier in drawing order.
- Importing a damaged or unexpected `.inklus` now shows the “invalid file” message instead of a technical error.

**Added**
- **Reset settings** button in stroke options (pressure, smoothing and stabilizer return to the tool's defaults), translated into all 5 languages.

**Changed**
- `googleapis` updated to version 17 and CI dependencies up to date.
- More tests: random canvas operations, pointer storm, hostile/corrupt files and a 5,000-stroke load test.

## [1.10.0] — 2026-11-01

**Added**
- **A real desktop experience**: mouse wheel scrolls (Shift = horizontal) and **Ctrl+wheel zooms** at the cursor, **trackpad** gestures (pan and pinch), middle-button drag pans the page and **right click erases**.
- **New shortcuts**: Ctrl+A select all, Ctrl+X cut, Ctrl+S save now, Ctrl+F search the note, F5/F11 presentation mode (Esc exits), `[` and `]` for a thinner/thicker pen.
- **Better integrated AppImage**: window icon, minimum window size, a menu entry with the `.inklus` MIME type, and `.inklus` files passed as an argument open on launch (double click / “Open with”). Packaging lives in `linux/packaging/`.
- **Six new sheets**, drawn in code (no images, identical on screen and in exports): **Cornell**, **weekly planner**, **monthly calendar**, **to-do list**, **storyboard** and **graph paper** (infinite, 1 mm / 5 mm / 1 cm). Available when creating a notebook, a note and in the template picker.
- **Accessibility**: the canvas and page thumbnails have screen-reader labels; the create-notebook screen is tested with system text at 200 %.
- **Lite build** (`inklus-lite-arm64-v8a.apk`): no handwriting recognition (ML Kit), ~17 MB smaller (45.7 → 28.8 MB). Built with `--dart-define=INKLUS_LITE=true`.
- **Battery & memory saver** (Settings): smaller images and cache for modest tablets and phones.
- **PDF on desktop**: importing a PDF to annotate now works on Linux too (PDFium).
- **`.deb` package**, AppStream metadata and fastlane descriptions (es/en) for free app stores.
- **Marketplace**: “Structured sheets”, “Accessible palette (colour-blind safe, Okabe-Ito)” and “High-contrast palette” packs.

**Changed**
- Dependencies updated within their ranges (archive, file_picker, pdf, printing…) and the unused `cupertino_icons` removed.

## [1.9.1] — 2026-10-20

**Changed**
- **Live eraser**: strokes vanish while you erase (a single undo on release), interpolated so fast pen movement leaves no gaps; the eraser path bounds are computed once per move instead of once per stroke.
- Universal APK (32+64 bit) in releases for phones with a 32-bit userland on arm64 CPUs.

**Fixed**
- A right triangle is no longer straightened into a rectangle (all 4 corners are required).
- The stylus side button works as an eraser whether reported as primary or secondary.

## [1.9.0] — 2026-10-15

**Added**
- **Brazilian Portuguese, French and German**: the app is translated into five languages and follows the system language (anything else falls back to English).
- **Temporary eraser**: after erasing with the toolbar tool you go back to the previous tool (configurable in the eraser popover).
- Cover title plates readable on any color, a floating editor toolbar, a thickness indicator on pens and touch feedback on cards.
- Community files: contribution guide, code of conduct, security policy and issue/PR templates.

**Changed**
- Shape straightening on hold needs almost a second and a long stroke: pausing while writing no longer turns it into a shape.
- Two-finger-tap undo is off by default (⋮ menu → View).
- UI built on design tokens (spacing, radii, text, shadows); 48 dp touch targets and a 12 pt minimum text size.

**Fixed**
- The latest strokes are no longer lost if the app goes to the background (saved immediately), and a warning shows when saving fails (e.g. disk full).
- Notes now store a schema version (`schemaVersion`) for future migrations.

## [1.8.0] — 2026-10-01

**Added**
- **Rich text in text boxes**: bold, italic, underline, alignment and 8 bundled fonts (Lato, Lora, Caveat, Oswald, Playfair Display, Pacifico, Indie Flower, Source Code Pro; OFL licenses in `third_party_licenses/`). Formatting applies to the selection or the whole box and looks the same on the canvas, in the editor and in exports.
- **Open `.inklus` files from outside the app (Android)**: from Drive, Files or "Share", Inklus shows up as an option and the notebook or note is imported into the library.
- **Whole app in Spanish and English**: every screen and error message is translated and follows the system language.
- **More precise shapes**: nearly horizontal or vertical lines snap to the axis (±4°, highlighter ±8°) and the highlighter only straightens lines.

**Changed**
- Redesigned notebook creation, covers, the Marketplace and the templates sheet.
- Unified user-facing errors (`AppError`): services no longer return UI text.
- Improvements to Google Drive sync and backup import.

**Fixed**
- Tapping a text box's formatting bar no longer reaches the page underneath.
- Undo in text boxes: a single action is recorded per edit.
- CI: the secret scan no longer flags local graphify caches (now git-ignored).

## [1.7.0] — 2026-09-27

### Added
- **Filling between sheets * *: The fixed leaves are stacked vertically and as you move from one to another with no leaps and start writing at the bottom of the paper activates them. It can be disabled at the)))) See.
- **Undo by page * *: change page no longer removes what could be undone.
- **Privacy policy * * (`docs/privacy.md`), linked from Configure next to the source code.
- **Local bug registration * *: Fits are saved only to device and Setup → "Fills register" allows them to be shared or deleted. Without analytics and third party services.
- **Languages * *: translation infrastructure (Spanish and Spanish). The date and time selectors and system texts come out in Spanish and are currently translated (the other screens currently under way).
- **Integration tests * * (welcome → notebook → pencil → saved), also in the CI and device test script (`docs/testing.md`).
- **Reforms * *: the notes of each release of GitHub they leave the CHANGELOG and the CI checks that the tag matches the version.

### Cambiado
- `CanvasController` divided into parts (viewing, selection, layers) without changing your API.
- Data routes in a single `AppPaths`and export code from old format that was no longer used.
- The reminders created from the editor are linked to the notebook, as are those from the reminders screen.

## [1.6.0] — 2026-09-27

### Added
- **Full * *: scale, rotate, copy, paste and double images and text boxes (before only strokes) with a single action to undo.
- **Google Drive's revisions to the * * version history: The "Version History" sheet shows local copies and revisions Drive keeps from each uploading and are restored as well (currently currently saved earlier). The encrypted copies demand the password.
- **Loan paper * *: A deleted note returns to its notebook by restoring it (or to a new one with the same name if the notebook no longer exists). Each item shows what it is, where it comes from and how many days have been left.

### Cambiado
- **All screens with the same design * *: bin, reminders, statistics, note list, welcome, labels, smart folders, pull options, layers and select templates use the colors and measures of the topic (clear and dark).
- Redesigned statistics: total cards, pits and a graph that suits the width.
- Welcome up to date (a finger moves in pencil only mode, tools up, local notes).

### Corregido
- **Paper * *: To clear a notebook and create "No title" (his notes) with date 31 / 12 / 1969 and to clear his notes with his final note and his 30-day automatic purge that his screen had been advertised did not exist.
- **Reminiscations * *: slide to erase did not erase (and hurl an Fletter error).
- The lower leaves shown two drag handles.
- The rotation of a selection "derived" (the pivot was recalculated at every frame) and selection handles drawn and detected at the same place.
- Smart Folders: Failed Color Names ("Other") and The Fold Fold pallet is unique throughout the app.

## [1.5.0] — 2026-09-27

### Rendimiento
- **To move and zoom with full pages * *: during the gesture the canvas is drawn from an instant (a single quad for frame) and only the fringes that the gesture lays out are painted live and at release it reprints clear. Before they were drawn back all the strokes at each frame.
- **Photos on the canvas to screen resolution * * (max. 2560 px per side): a photo of 12 MP goes from ~ 48 MB to ~ 20 MB in memory. High resolution exports decode images to their resolution, page by page.

### Corregido
- **Infinite bread on a fixed sheet * *: The leaf can no longer be lost from sight (its edges stop at 48 px from the edge of the screen).
- Exporting the complete notebook (PDF / PPTX) could omit images from unopen or evicted pages from cache.
- Smart Folders: The touch effect of the options was not seen (it was covered with the bottom of the sheet).

### Herramientas
- `tool/stress/stress_note_test.dart` generates a stress notebook (5.100 strokes + 10 photos of 12 PM) to measure on a device.

## [1.4.3] — 2026-09-27

### Corregido
- **Undated saving date * *: each note was written with the `updatedAt` from the saving * earlier *, which could have earned the wrong copy in the Drive sync. Retiring copies of Drive retain its original date.
- **Import a loose note * * (copies) `.inklus` Drive or ".inklus" from the editor) failed with "It's not a valid .inklus v2 notebook": the format is detected by its content (`notebook.json` / `document.json`).
- **`.inklus` old imported empty * *: note was saved outside of the created notebook and now remains inside with a new id.

### Rendimiento
- To create, rename, double or delete a note and to change title / color / labels from a notebook, and * * do not read or rewrite all notes from the notebook * *.
- The big notes (more than ~ 20,000 points) are encoded and written into another isolate: the autosaved does not block the writing.

## [1.4.2] — 2026-09-26

### Added
- **Rewind from Drive * * (Setup): brings the most recent version of each note (* last-write-wines *) and gathers those that do not exist in the device in the "Rejected Drive" notebook.
- **Unified importation * *: a single "Import .inklus or backrest" detects the type by the content (notebook) `.inklus` v1 / v2 or complete backup `.zip`), including `.inklus` that Android renews a `.zip`.

### Corregido
- **Closing up at opening up the app (release) * *: R8 was eliminating `WorkDatabase_Impl` of WorkManager (Room creates it by reflection) `-keep` in `proguard-rules.pro`.
- **Loan with Google * * ("serverClientId have to be provided "): `google_sign_in` 7 initializes once with the web client before any call.
- **The following information will be available:
- **Work loss after an unexpected closure * *: The autosaving interval can be set up (up to 30 min) and every change will be saved at once.

### Cambiado
- **New icon * *: stylic pumbling with golden ink strap on blue degradation (SVG sources at `assets/icon/`).
- **Redesigned configuration with the design system (components shared with `ui/widgets/page_scaffold.dart`) and a visible version of the app.

## [1.4.0] — 2026-09-26

### Added
- **Redesigned editor * *: unique top bar, options for each tool in popvers, ppg, page and compact zoom.
- **Favorite * * (3 + highlight) with its own and its own and recent colors.
- **A complete pallet Rejection * *: stick supported / close (hold), grace window, contact size, mode * single automatic * pencil and shift with a finger and 3-3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3) 3)) 3) 3) 3) 3)) 3) 3) 3) 3))) 3) 3)) 3)) 3))))))))))))))) 3)) 3))))) 3))))) 3))) 3))) 3))))))))))))))))))))))))))))))))))))))))))))))))))))))))))
- **Retirement and conveyor * * usable: fixed size, cm / mm of leaf, live angle, drag and rotate with fingers, strap attached to the edge / arch.
- **Log * * for strokes, images and text: move, remove, recolor, change thickness, double and convert text.
- **Loan * * with partial modes / complete strap / only highlight.
- **Figures * *: Keep to straighten, triangle and ellipse.
- **Laser pointer * *, * * magnifying glass * following the pencil.
- **Expand text * *: bold, itapic, emphasized, alignment, family, size.
- **Search * * in all notes (text and recognized writing), with no accents from the library.
- **Page markers * *, go to page, keyboard shortcuts.
- **Import PDF to score * * (one page of note by page from PDF).
- **History of local versions * * and * * Night mode of writing * *.
- **Biblioteca * * nuevo: navigation side, favorites, noveles, viewing grid / list.
- **A free package (templates, paddles, stickers) with a Sha256 check.
- Licencia **GPL-3.0-or-later**.

### Corregido
- Exports and cut miniatures (only a quarter of the sheet was out).
- Fixed blade moved at opening and scrape margin at the centre.
- A screen that stopped responding to the touch after moving a selection with the pencil.
- Double touch with the pencil gum that erased the page without being able to undo.
- Retiches with an open (without the fourth) and circle-forced ovens.
- Loan of cape / figure / adjustments at gluing, processing or filling and order of strokes at disposal.
- Local back that did not include notebooks or notes; nonatomic writings; zip-slip.

### Cambiado
- Central design system (theme, tokens, colors) and clear and dark theme remembered.
- Performance of the canvas: cueling, pits, active or (1), level of detail in templates.
