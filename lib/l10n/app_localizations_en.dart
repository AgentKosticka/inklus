// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get mdlTitle => 'Handwriting recognition';

  @override
  String get mdlIntro =>
      'Inklus reads handwriting on your device. Two downloads have started; you can cancel either one.';

  @override
  String get mdlHandwriting => 'Handwriting as text';

  @override
  String get mdlHandwritingSource => 'About 20 MB, from Google';

  @override
  String get mdlHandwritingLose =>
      'Without it, handwriting cannot be turned into text or searched, and names and measurements written on a sketch are not read.';

  @override
  String get mdlMath => 'Written formulas';

  @override
  String get mdlMathSource => '32 MB, from the Inklus page on GitHub';

  @override
  String get mdlMathLose =>
      'Without it, fractions, roots, limits and other written formulas are read by a simpler method that makes more mistakes.';

  @override
  String get mdlCancel => 'Cancel download';

  @override
  String get mdlRemove => 'Remove';

  @override
  String get mdlDownload => 'Download';

  @override
  String get mdlDownloading => 'Downloading…';

  @override
  String get mdlReady => 'Ready';

  @override
  String get mdlFailed =>
      'The download did not finish. Check the connection and try again.';

  @override
  String get mdlDeclined => 'Not downloaded';

  @override
  String get selCheckSteps => 'Check steps';

  @override
  String get chkTitle => 'Step check';

  @override
  String get chkHint =>
      'Each line is compared with the one above it. If a line was misread, correct it here.';

  @override
  String get chkStart => 'Starting point';

  @override
  String get chkFollows => 'Follows from the line above';

  @override
  String get chkDiffers => 'Not equal to the line above';

  @override
  String get chkLoses => 'Loses a solution of the line above';

  @override
  String get chkGains => 'Has a solution the line above does not have';

  @override
  String get chkUnread => 'Could not be read as a formula';

  @override
  String get chkUnknown => 'Could not be checked';

  @override
  String get chkNothing => 'Nothing could be read from the selection.';

  @override
  String get zoomLock => 'Lock zoom';

  @override
  String get zoomUnlock => 'Unlock zoom';

  @override
  String get tplLongPage => 'Long page (A4 width)';

  @override
  String get tplLongPageHint => 'Grows downwards as you reach its end';

  @override
  String get fnAxisVariables => 'On the axes (the rest are sliders)';

  @override
  String get fnCursorLeft => 'Cursor left';

  @override
  String get fnCursorRight => 'Cursor right';

  @override
  String get fnEditGraph => 'Edit graph';

  @override
  String get fnTabFunctions => 'Functions';

  @override
  String get fnTabAxes => 'Axes and style';

  @override
  String get fnDerivative => 'Show derivative';

  @override
  String get fnArea => 'Shade area (integral)';

  @override
  String get fnAreaFrom => 'from';

  @override
  String get fnAreaTo => 'to';

  @override
  String get fnParameters => 'Parameters';

  @override
  String get fnParamRange => 'Slider range';

  @override
  String get fnParamMin => 'Smallest';

  @override
  String get fnParamMax => 'Largest';

  @override
  String get fnAxisNames => 'Axis names';

  @override
  String get fnXName => 'Horizontal axis';

  @override
  String get fnYName => 'Vertical axis';

  @override
  String get fnAutomatic => 'automatic';

  @override
  String get fnPoints => 'Mark zeros, extremes and intersections';

  @override
  String get fnHoles => 'Mark gaps (empty points)';

  @override
  String get fnBackground => 'Background';

  @override
  String get fnNoBackground => 'None';

  @override
  String get fnFit => 'Fit curves';

  @override
  String get fnEqualScale => 'Equal scale';

  @override
  String get fnResetView => 'Reset';

  @override
  String get fnThreeD => '3D view (two inputs)';

  @override
  String get fnZMin => 'z from';

  @override
  String get fnZMax => 'z to';

  @override
  String get fnOptions => 'Options for this function';

  @override
  String get geoShowSides => 'Show side lengths';

  @override
  String get geoHideSides => 'Hide side lengths';

  @override
  String get ctxSelectAll => 'Select all';

  @override
  String get ctxOptions => 'Options';

  @override
  String get fnTools => 'Functions';

  @override
  String get fnEdit => 'Select and move';

  @override
  String get fnNewGraph => 'New graph';

  @override
  String get fnCreateHint => 'Drag a box for the graph, or tap to place one';

  @override
  String get fnEditHint =>
      'Tap to select, drag to move, hold for options. Two fingers on a selected object scale and turn it; two fingers inside a graph move its view.';

  @override
  String get fnEditFunctions => 'Edit functions';

  @override
  String get fnWindow => 'Axes and range';

  @override
  String get fnAxisStyle => 'Axes style';

  @override
  String get fnCurveStyle => 'Curve style';

  @override
  String get fnAddFunction => 'Add function';

  @override
  String get fnRemoveFunction => 'Remove function';

  @override
  String get fnExpressionHint => 'e.g. y = 2x, f(x) = a sin(x), y < x^2';

  @override
  String get fnInvalid => 'Can\'t read this function';

  @override
  String get fnSyntaxHelp =>
      'Write f(x) = …, y = …, x = 2, or an inequality such as y ≤ x^2. Other letters become sliders. You can use + - * / ^, |x|, sqrt, root(n, x), sin, cos, tan, ln, log_2(x), exp, Re, Im, f\'(x), d/dx, int(f, a, b), lim(f, x->a), sum(k, 1, n, f), pi, e and i.';

  @override
  String get fnXMin => 'x from';

  @override
  String get fnXMax => 'x to';

  @override
  String get fnYMin => 'y from';

  @override
  String get fnYMax => 'y to';

  @override
  String get fnRangeInvalid =>
      'Each range must go from a smaller to a larger number.';

  @override
  String get fnGrid => 'Grid';

  @override
  String get fnNumbers => 'Numbers on the axes';

  @override
  String get fnLegend => 'Function names';

  @override
  String get fnFromInk => 'To function graph';

  @override
  String get fnReadTitle => 'Is this your function?';

  @override
  String get fnReadBody =>
      'This is what was read from your handwriting. Check it and correct it before it is plotted.';

  @override
  String get fnReadUnsure =>
      'Not sure about this reading. Please check it carefully.';

  @override
  String get fnReadNothing =>
      'Nothing could be read from the selection. Type the function instead.';

  @override
  String get fnReadOthers => 'Other readings';

  @override
  String get fnPlot => 'Plot';

  @override
  String get geoShowLength => 'Show length';

  @override
  String get geoHideLength => 'Hide length';

  @override
  String get geoShowRadius => 'Show radius';

  @override
  String get geoHideRadius => 'Hide radius';

  @override
  String get sketchFillTitle => 'Complete the triangle';

  @override
  String get sketchFillHint =>
      'Tap a side or a corner to give its length or angle.';

  @override
  String get sketchFillClear => 'Leave empty to remove the value.';

  @override
  String get sketchFillMore =>
      'These measurements do not fix the shape yet. Add more, or use the sketch for the rest.';

  @override
  String get sketchFillReady => 'These measurements fix the triangle.';

  @override
  String get sketchFillBuild => 'Build';

  @override
  String get geoColorCustom => 'Custom colour';

  @override
  String get geoColorPin => 'Pin colour';

  @override
  String get geoColorUnpin => 'Unpin colour';

  @override
  String get geoColorChange => 'Change colour';

  @override
  String get paletteToolbarColors => 'Toolbar colours';

  @override
  String get paletteMoveEarlier => 'Move earlier';

  @override
  String get paletteMoveLater => 'Move later';

  @override
  String get geoColorHint =>
      'Hold a toolbar colour to edit it. Hold another colour to pin, edit or move it.';

  @override
  String get geoPinnedTools => 'In the geometry bar';

  @override
  String get geoEllipse => 'Ellipse';

  @override
  String get geoPinHint =>
      'Press and hold any tool to add it to the geometry bar or take it off.';

  @override
  String get geoRotate => 'Rotate around point';

  @override
  String get geoDilate => 'Dilate from point';

  @override
  String get geoTranslate => 'Translate by vector';

  @override
  String get geoCompass => 'Compass';

  @override
  String get geoArc => 'Circular arc';

  @override
  String get geoArc3 => 'Arc through three points';

  @override
  String get geoVector => 'Vector';

  @override
  String get geoPolygonFree => 'Polygon';

  @override
  String get geoPolyline => 'Polyline';

  @override
  String get geoFactor => 'Factor';

  @override
  String get geoChainClose =>
      'Tap the next point; tap the first point to close';

  @override
  String get geoChainEnd =>
      'Tap the next point; tap the last point again to finish';

  @override
  String get geoPickMirror => 'Select the mirror: a point, a line or a circle';

  @override
  String get geoAdvanced => 'More tools';

  @override
  String get geoMidpoint => 'Midpoint';

  @override
  String get geoPerpendicular => 'Perpendicular line';

  @override
  String get geoBisector => 'Perpendicular bisector';

  @override
  String get geoAngleBisector => 'Angle bisector';

  @override
  String get geoTangent => 'Tangents';

  @override
  String get geoRay => 'Ray';

  @override
  String get geoSegmentLength => 'Segment with given length';

  @override
  String get geoCircle3 => 'Circle through three points';

  @override
  String get geoSemicircle => 'Semicircle';

  @override
  String get geoAngle => 'Angle';

  @override
  String get geoAngleSize => 'Angle with given size';

  @override
  String get geoReflect => 'Reflect';

  @override
  String get geoLength => 'Length';

  @override
  String get geoPickPoint => 'Tap or place a point';

  @override
  String get geoPickCircle => 'Select a circle';

  @override
  String get geoNoTangent =>
      'The point is inside the circle, so it has no tangent.';

  @override
  String get selToGeometry => 'To geometry';

  @override
  String get selToInk => 'To ink';

  @override
  String get sketchNoShape => 'No figure found in the selection.';

  @override
  String get sketchGuess => 'Use my sketch';

  @override
  String get sketchImpossible => 'No triangle has these measurements.';

  @override
  String get geoEdit => 'Select and move';

  @override
  String get geoLockShape => 'Lock shape proportions';

  @override
  String get geoUnlockShape => 'Unlock shape proportions';

  @override
  String get geoEditHint =>
      'Drag a point, line or circle to move it. Tap an object for options.';

  @override
  String get geoRadius => 'Radius';

  @override
  String get geoKeepTool => 'Keep tool active';

  @override
  String get geoKeepToolHint => 'When off, the pen returns after each object';

  @override
  String get geoStyle => 'Geometry style';

  @override
  String get geoSolid => 'Solid';

  @override
  String get geoDotted => 'Dotted';

  @override
  String get geoDashed => 'Dashed';

  @override
  String get geoSegment => 'Segment';

  @override
  String get geoKeepNames => 'Keep point names';

  @override
  String get geoNewNames => 'Assign new point names';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonOk => 'OK';

  @override
  String get commonRestore => 'Restore';

  @override
  String get commonShare => 'Share';

  @override
  String commonError(String error) {
    return 'Error: $error';
  }

  @override
  String get settingsTitle => 'Settings';

  @override
  String settingsSubtitle(String version) {
    return 'Inklus $version · your notes are stored on this device';
  }

  @override
  String get settingsSectionAppearance => 'Appearance';

  @override
  String get settingsSectionFiles => 'Backups and files';

  @override
  String get settingsSectionTools => 'Tools';

  @override
  String get settingsSectionAbout => 'About';

  @override
  String get settingsImportTitle => 'Import .inklus or backup';

  @override
  String get settingsImportSubtitle =>
      'A notebook (.inklus) or a full backup (.zip); detected automatically';

  @override
  String get settingsExportTitle => 'Export full backup';

  @override
  String get settingsExportSubtitle =>
      'All notebooks, images and trash in one .zip';

  @override
  String get settingsAutosaveTitle => 'Autosave';

  @override
  String get settingsAutosaveSubtitle =>
      'Every change is saved instantly on this device. A version is kept each time you open and close a note (⋮ menu → Version history).';

  @override
  String get settingsStatsTitle => 'Writing statistics';

  @override
  String get settingsStatsSubtitle => 'Strokes, pages, streaks and activity';

  @override
  String get settingsRemindersTitle => 'Reminders';

  @override
  String get settingsRemindersSubtitle => 'Alerts linked to your notebooks';

  @override
  String get settingsTrashTitle => 'Trash';

  @override
  String get settingsTrashSubtitle => 'Recover deleted notebooks and notes';

  @override
  String get settingsAppTagline => 'Handwriting for stylus tablets';

  @override
  String get settingsFreeTitle => 'Free and open';

  @override
  String get settingsFreeSubtitle =>
      'Open source (GPL-3.0). No paid features, no ads and no analytics.';

  @override
  String get settingsPrivacyTitle => 'Privacy policy';

  @override
  String get settingsPrivacySubtitle =>
      'What data the app handles and where it goes';

  @override
  String get settingsSourceTitle => 'Source code';

  @override
  String get settingsSourceSubtitle =>
      'Report a bug or suggest improvements on GitHub';

  @override
  String get settingsErrorLogTitle => 'Error log';

  @override
  String get settingsErrorLogSubtitle =>
      'Stored only on this device; you can share it to help fix a bug';

  @override
  String get settingsErrorLogEmpty => 'No errors recorded';

  @override
  String settingsErrorLogCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count errors recorded',
      one: '1 error recorded',
    );
    return '$_temp0';
  }

  @override
  String get settingsErrorLogShareSubtitle => 'By email or in a GitHub issue';

  @override
  String get settingsErrorLogClear => 'Clear log';

  @override
  String get settingsErrorLogCleared => 'Log cleared';

  @override
  String settingsErrorLogSubject(String version) {
    return 'Inklus $version error log';
  }

  @override
  String settingsOpenFailed(String url) {
    return 'Could not open $url';
  }

  @override
  String get settingsTheme => 'Theme';

  @override
  String get settingsLowPowerTitle => 'Battery & memory saver';

  @override
  String get settingsLowPowerSubtitle =>
      'Uses less memory on modest tablets and phones: lighter images. Applies when you open the next note.';

  @override
  String get settingsThemeLight => 'Light';

  @override
  String get settingsThemeDark => 'Dark';

  @override
  String get settingsThemeSystem => 'System';

  @override
  String get backupSaveTitle => 'Save Inklus backup';

  @override
  String get backupSaved => 'Backup saved';

  @override
  String get textEditHint => 'Type here…';

  @override
  String get textEditMove => 'Move box';

  @override
  String get textEditWidth => 'Box width';

  @override
  String get textEditSmaller => 'Smaller';

  @override
  String get textEditLarger => 'Larger';

  @override
  String get textEditBold => 'Bold';

  @override
  String get textEditItalic => 'Italic';

  @override
  String get textEditUnderline => 'Underline';

  @override
  String get textEditStrike => 'Strikethrough';

  @override
  String get textEditColor => 'Text color';

  @override
  String get textEditHighlight => 'Highlight';

  @override
  String get textEditAlign => 'Alignment';

  @override
  String get textEditSpacing => 'Line spacing';

  @override
  String get textEditLinkActive => 'Page link (active)';

  @override
  String get textEditLink => 'Link to page';

  @override
  String get textEditDelete => 'Delete box';

  @override
  String get textEditDone => 'Done';

  @override
  String get textEditWholeBox => 'Whole box';

  @override
  String get textEditNoHighlight => 'No highlight';

  @override
  String get textEditUnlink => 'Remove link';

  @override
  String commonPageN(int n) {
    return 'Page $n';
  }

  @override
  String get tplTemplates => 'Templates';

  @override
  String get createTplBlank => 'Blank';

  @override
  String get createTplRuled => 'Ruled';

  @override
  String get createTplGrid => 'Grid';

  @override
  String get createTplDots => 'Dots';

  @override
  String get createTplMusic => 'Staff';

  @override
  String get createTplPlanner => 'Planner';

  @override
  String get createTplHabit => 'Habits';

  @override
  String get createTplCornell => 'Cornell';

  @override
  String get createTplWeekly => 'Week';

  @override
  String get createTplMonthly => 'Month';

  @override
  String get createTplTodo => 'To-do';

  @override
  String get createTplStoryboard => 'Storyboard';

  @override
  String get createTplMillimeter => 'Graph paper';

  @override
  String get createTplSheet => 'A4 sheet';

  @override
  String get createTitle => 'New notebook';

  @override
  String get createName => 'Name';

  @override
  String get createNameHint => 'My notebook';

  @override
  String get createCover => 'Cover';

  @override
  String get createDesign => 'Design';

  @override
  String get createYourImage => 'Your image';

  @override
  String get createChangeImage => 'Change image';

  @override
  String get createColor => 'Color';

  @override
  String get createNext => 'Next';

  @override
  String get createStep2 => 'Step 2: choose a template';

  @override
  String get createBackToStep1 => 'Back to step 1';

  @override
  String get createTemplate => 'Template';

  @override
  String get createMoreTemplates => 'Show more templates';

  @override
  String get createFewer => 'Show fewer';

  @override
  String get createInfinite => 'Infinite canvas';

  @override
  String get createInfiniteOn => 'The canvas grows as you write';

  @override
  String get createInfiniteOff => 'Fixed-size sheet (A4)';

  @override
  String get createAction => 'Create notebook';

  @override
  String createDefaultName(int n) {
    return 'Notebook $n';
  }

  @override
  String createCoverSemantics(String name) {
    return 'Cover $name';
  }

  @override
  String get libRenameTitle => 'Rename notebook';

  @override
  String get libDeleteTitle => 'Delete notebook';

  @override
  String get libDelete => 'Delete';

  @override
  String get libCoverColor => 'Cover color';

  @override
  String get commonSave => 'Save';

  @override
  String get libSortTitle => 'Sort notebooks';

  @override
  String get libSortNewestFirst => 'Newest first';

  @override
  String get libSortOldestFirst => 'Oldest first';

  @override
  String get libSortTitleAZ => 'Title A → Z';

  @override
  String get libSortTitleZA => 'Title Z → A';

  @override
  String get libNavAll => 'All';

  @override
  String get libNavRecent => 'Recent';

  @override
  String get libNavFavorites => 'Favorites';

  @override
  String get libNavFolders => 'Folders';

  @override
  String get libImport => 'Import .inklus';

  @override
  String get libTrash => 'Trash';

  @override
  String get libLightMode => 'Light mode';

  @override
  String get libDarkMode => 'Dark mode';

  @override
  String get libMoreOptions => 'More options';

  @override
  String get libMyNotebooks => 'My notebooks';

  @override
  String get libClearFilter => 'Clear filter';

  @override
  String get libSearchHint => 'Search by name or tag';

  @override
  String get libSearchInNotes => 'Search inside notes (text and handwriting)';

  @override
  String get libSearchContent => 'In content';

  @override
  String get libSortNewest => 'Newest';

  @override
  String get libSortOldest => 'Oldest';

  @override
  String get libSortNameAZ => 'Name A–Z';

  @override
  String get libSortNameZA => 'Name Z–A';

  @override
  String get libGrid => 'Grid';

  @override
  String get libList => 'List';

  @override
  String get libNoResults => 'No notebooks found';

  @override
  String get libEmptyTitle => 'Start writing';

  @override
  String get libNoResultsHint => 'Try another name or tag.';

  @override
  String get libUnfavorite => 'Remove from favorites';

  @override
  String get libFavorite => 'Add to favorites';

  @override
  String get libRename => 'Rename';

  @override
  String get libDuplicate => 'Duplicate';

  @override
  String get libCoverAndColor => 'Cover and color';

  @override
  String get libTags => 'Tags';

  @override
  String get libMoveToTrash => 'Move to trash';

  @override
  String get libNotebookOptions => 'Notebook options';

  @override
  String libDeleteBody(String title) {
    return '\"$title\" will be moved to the trash. You can restore it from there.';
  }

  @override
  String libImportError(String error) {
    return 'Import error: $error';
  }

  @override
  String libCountAll(int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$total notebooks',
      one: '1 notebook',
    );
    return '$_temp0';
  }

  @override
  String libCountOf(int shown, int total) {
    return '$shown of $total notebooks';
  }

  @override
  String libNotebookSemantics(String title, String when) {
    return 'Notebook $title, $when';
  }

  @override
  String get libEmptyHint =>
      'Create a new notebook or import an existing one to get started.';

  @override
  String get noteRenameTitle => 'Rename note';

  @override
  String get noteDeleteTitle => 'Delete note';

  @override
  String get noteNew => 'New note';

  @override
  String get noteNameHint => 'My note';

  @override
  String get noteCreate => 'Create';

  @override
  String get noteEmptyTitle => 'No notes';

  @override
  String get noteEmptyHint => 'Create your first note to start writing.';

  @override
  String get noteCreateAction => 'Create note';

  @override
  String get noteOptions => 'Options';

  @override
  String get timeNow => 'just now';

  @override
  String get noteTplInfinite => 'Infinite';

  @override
  String get noteTplSheet => 'Fixed sheet';

  @override
  String get noteTplPlanner => 'Planner';

  @override
  String get tplInfiniteHint => 'Infinite ones grow as you write';

  @override
  String get tplNormalSheet => 'Regular sheet';

  @override
  String get tplOwn => 'Your own template';

  @override
  String get tplMine => 'My templates';

  @override
  String get tplSaveCurrent => 'Save current';

  @override
  String get tplCustomize => 'Customize';

  @override
  String get tplLineColor => 'Line color';

  @override
  String get tplSpacing => 'Spacing';

  @override
  String get tplFixedSheet => 'Fixed-size sheet';

  @override
  String get tplSheetSize => 'Sheet size';

  @override
  String get tplLetter => 'Letter';

  @override
  String get tplHowTitle => 'How should the template be used?';

  @override
  String get tplHowBody =>
      'The image will be used as a background to write on.';

  @override
  String get tplAsSheet => 'As a fixed sheet';

  @override
  String get tplAsFill => 'Infinite fill';

  @override
  String get tplOnlyImage => 'Only templates with an image can be saved';

  @override
  String get tplSaveTitle => 'Save template';

  @override
  String get tplDefaultName => 'My template';

  @override
  String get tplSaved => 'Template saved';

  @override
  String get tplDeleteTitle => 'Delete template';

  @override
  String get tplDeleteBody => 'Delete this saved template?';

  @override
  String get colorCustomTitle => 'Custom color';

  @override
  String get colorCurrent => 'Current';

  @override
  String get colorNew => 'New';

  @override
  String get colorWheel => 'Wheel';

  @override
  String get colorHue => 'Hue';

  @override
  String get colorSaturation => 'Saturation';

  @override
  String get colorBrightness => 'Brightness';

  @override
  String get colorUse => 'Use';

  @override
  String timeMinAgo(int n) {
    return '$n min ago';
  }

  @override
  String timeHoursAgo(int n) {
    return '$n h ago';
  }

  @override
  String timeDaysAgo(int n) {
    return '$n d ago';
  }

  @override
  String get timeDeletedNow => 'deleted just now';

  @override
  String timeDeletedMin(int n) {
    return 'deleted $n min ago';
  }

  @override
  String timeDeletedHours(int n) {
    return 'deleted $n h ago';
  }

  @override
  String timeDeletedDays(int n) {
    return 'deleted $n days ago';
  }

  @override
  String timeDeletedOn(String date) {
    return 'deleted $date';
  }

  @override
  String noteDeleteBody(String title) {
    return '\"$title\" will be removed from this notebook.';
  }

  @override
  String noteDefaultName(int n) {
    return 'Note $n';
  }

  @override
  String noteCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes',
      one: '1 note',
    );
    return '$_temp0';
  }

  @override
  String notePageCount(int count, String when) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return '$_temp0 · $when';
  }

  @override
  String tplImageLoadFailed(String error) {
    return 'Could not load the image: $error';
  }

  @override
  String tplSaveFailed(String error) {
    return 'Save error: $error';
  }

  @override
  String get colorSliders => 'Sliders';

  @override
  String get selPaste => 'Paste';

  @override
  String get selCopy => 'Copy';

  @override
  String get selCopied => 'Copied';

  @override
  String get selThinner => 'Thinner';

  @override
  String get selThicker => 'Thicker';

  @override
  String get selToText => 'Convert to text';

  @override
  String get selDeselect => 'Deselect';

  @override
  String get selNoText => 'No text recognized in the selection';

  @override
  String get selConvert => 'Convert';

  @override
  String get popPenType => 'Pen type';

  @override
  String get popThickness => 'Thickness';

  @override
  String get popStraighten => 'Straighten shapes';

  @override
  String get popNo => 'No';

  @override
  String get popOnHold => 'On hold';

  @override
  String get popAlways => 'Always';

  @override
  String get popShapeOffHint => 'Strokes stay as drawn.';

  @override
  String get popShapeHoldHint =>
      'Hold the pen still for almost a second after finishing a line, circle, triangle or rectangle.';

  @override
  String get popShapeAlwaysHint =>
      'Every recognizable shape is straightened when you lift the pen.';

  @override
  String get popAdvanced => 'Advanced stroke settings';

  @override
  String get popMode => 'Mode';

  @override
  String get popPartial => 'Partial';

  @override
  String get popStroke => 'Stroke';

  @override
  String get popHighlighter => 'Highlighter';

  @override
  String get popEraseOff => 'Erases only what you touch, like a rubber.';

  @override
  String get popEraseStroke => 'Erases the whole stroke when touched.';

  @override
  String get popEraseHighlighter =>
      'Only erases highlighter; ink is untouched.';

  @override
  String get popSize => 'Size';

  @override
  String get tbBackToLibrary => 'Back to library';

  @override
  String get tbHidePages => 'Hide pages';

  @override
  String get tbPages => 'Pages';

  @override
  String get tbHideLayers => 'Hide layers';

  @override
  String get tbLayers => 'Layers';

  @override
  String get tbInsertImage => 'Insert image';

  @override
  String get tbRuler => 'Ruler';

  @override
  String get tbRulerNext => 'Ruler (tap: protractor)';

  @override
  String get tbProtractorNext => 'Protractor (tap: hide)';

  @override
  String get tbMoveSelect => 'Move / select images and strokes';

  @override
  String get tbFill => 'Fill area';

  @override
  String get tbHideMagnifier => 'Hide magnifier';

  @override
  String get tbMagnifier => 'Magnifier';

  @override
  String get tbLaserOff => 'Turn off laser pointer';

  @override
  String get tbLaser => 'Laser pointer';

  @override
  String get tbInsertSticker => 'Insert sticker';

  @override
  String get tbPageTemplate => 'Page template';

  @override
  String get tbMoreTools => 'More tools';

  @override
  String get tbUndo => 'Undo';

  @override
  String get tbRedo => 'Redo';

  @override
  String get pgUnbookmark => 'Remove bookmark';

  @override
  String get pgBookmark => 'Bookmark page';

  @override
  String get pgShowAll => 'Show all';

  @override
  String get pgOnlyBookmarked => 'Bookmarked only';

  @override
  String get commonClose => 'Close';

  @override
  String get pgOptions => 'Page options';

  @override
  String get pgNew => 'New page';

  @override
  String get tagTitle => 'Notebook tags';

  @override
  String get tagSubtitle => 'To find it and group it in smart folders';

  @override
  String get tagActive => 'Active tags';

  @override
  String get tagOthers => 'Other tags';

  @override
  String get tagNew => 'New tag…';

  @override
  String get tagAdd => 'Add tag';

  @override
  String get tagSave => 'Save tags';

  @override
  String get trashDeleteForever => 'Delete permanently';

  @override
  String get trashEmptyTitle => 'Empty trash';

  @override
  String get trashEmpty => 'Empty';

  @override
  String get trashSubtitleEmpty => 'Anything you delete stays here for 30 days';

  @override
  String get trashEmptyState => 'Trash is empty';

  @override
  String get trashLegacy => 'Notebook (old format)';

  @override
  String get trashNote => 'Note';

  @override
  String get trashReturn => 'Return to its notebook';

  @override
  String get strokeSubtitle => 'Pressure, smoothing and stroke fluidity';

  @override
  String get strokeNone => 'The eraser and selection have no stroke options.';

  @override
  String get strokeQuickSize => 'Quick size';

  @override
  String get strokePressure => 'Pressure variation';

  @override
  String get strokePressureDesc => 'How much thickness changes when you press';

  @override
  String get strokeSmoothing => 'Smoothing';

  @override
  String get strokeSmoothingDesc => 'Rounds the stroke\'s curves';

  @override
  String get strokeStabilizer => 'Stabilizer';

  @override
  String get strokeStabilizerDesc => 'Reduces hand tremor';

  @override
  String get strokeReset => 'Reset settings';

  @override
  String get sizeThin => 'Thin';

  @override
  String get sizeMedium => 'Medium';

  @override
  String get sizeThick => 'Thick';

  @override
  String get sizeExtra => 'Extra';

  @override
  String get sizeSmall => 'Small';

  @override
  String get sizeLarge => 'Large';

  @override
  String get toolPen => 'Ballpoint pen';

  @override
  String get toolPencil => 'Pencil';

  @override
  String get toolCalligraphy => 'Calligraphy pen';

  @override
  String get toolBrush => 'Brush';

  @override
  String get toolMarker => 'Marker';

  @override
  String get toolSpray => 'Spray';

  @override
  String get toolEraser => 'Eraser';

  @override
  String get toolSelect => 'Move / select';

  @override
  String get toolLasso => 'Lasso';

  @override
  String get toolFill => 'Fill';

  @override
  String get toolText => 'Text';

  @override
  String selRecognizeFailed(String error) {
    return 'Could not recognize: $error';
  }

  @override
  String get canvasSemantics => 'Drawing canvas';

  @override
  String tbPageOf(int n, int total) {
    return 'Page $n of $total';
  }

  @override
  String pgPagesCount(int n) {
    return 'Pages ($n)';
  }

  @override
  String strokeOptionsOf(String tool) {
    return '$tool options';
  }

  @override
  String trashRestoredMsg(String title) {
    return '\"$title\" restored';
  }

  @override
  String trashPurgeBody(String title) {
    return '\"$title\" will be permanently deleted. This cannot be undone.';
  }

  @override
  String trashEmptyBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0 will be permanently deleted. This cannot be undone.';
  }

  @override
  String trashSubtitleCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0 · deleted automatically after 30 days';
  }

  @override
  String get trashEmptyStateBody =>
      'Notebooks and notes you delete are kept here for 30 days before being permanently removed.';

  @override
  String trashNotebookKind(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes',
      one: '1 note',
    );
    return 'Notebook · $_temp0';
  }

  @override
  String trashNoteOf(String title) {
    return 'Note from “$title”';
  }

  @override
  String get trashLeftTomorrow => 'deleted tomorrow';

  @override
  String trashLeftDays(int n) {
    return '$n days left';
  }

  @override
  String trashInfoLine(String what, String deleted, String left) {
    return '$what · $deleted · $left';
  }

  @override
  String get edLayerLocked => 'Layer locked — unlock it to edit';

  @override
  String get expTitle => 'Export options';

  @override
  String get expLow => 'Low (1024 px)';

  @override
  String get expMedium => 'Medium (2048 px)';

  @override
  String get expHigh => 'High (4096 px)';

  @override
  String get expMax => 'Maximum (8192 px)';

  @override
  String get expTransparent => 'Transparent background';

  @override
  String get expTransparentHint => 'No template or paper';

  @override
  String get expStrokesOnly => 'Strokes only';

  @override
  String get expStrokesOnlyHint => 'No images or template';

  @override
  String get expExport => 'Export';

  @override
  String get ocrUnsupported => 'OCR is only available on Android and iOS';

  @override
  String get ocrWorking => 'Recognizing text…';

  @override
  String get ocrNoText => 'No text recognized on this page';

  @override
  String get ocrResultTitle => 'Recognized text';

  @override
  String get ocrCopied => 'Text copied to the clipboard';

  @override
  String get edNotebookTitle => 'Notebook title';

  @override
  String get pdfUnsupported =>
      'Importing PDFs is only available on Android/iOS for now';

  @override
  String get pdfReadFailed => 'Could not read the PDF';

  @override
  String get verRestoreTitle => 'Restore version';

  @override
  String get verRestored => 'Version restored';

  @override
  String get inkUnsupported =>
      'Handwriting recognition is only available on Android and iOS';

  @override
  String get edDeleteImage => 'Delete image';

  @override
  String get imgCrop => 'Crop';

  @override
  String get imgLock => 'Lock in place';

  @override
  String get imgUnlock => 'Unlock';

  @override
  String get imgCropDone => 'Done';

  @override
  String get imgCropReset => 'Show whole picture';

  @override
  String get edExitPresent => 'Exit presentation';

  @override
  String get edLaserOff => 'Turn off laser';

  @override
  String get edGoToPage => 'Go to page';

  @override
  String get edGo => 'Go';

  @override
  String get edNoStickers => 'You have no stickers.';

  @override
  String get menuPagePng => 'Page as image (PNG)';

  @override
  String get menuPagePdf => 'Page as PDF';

  @override
  String get menuNotePdf => 'Whole note (PDF)';

  @override
  String get menuStrokesSvg => 'Strokes (SVG)';

  @override
  String get menuPptx => 'Presentation (PowerPoint)';

  @override
  String get menuInklusCopy => 'Copy as .inklus';

  @override
  String get menuShareImage => 'Share image';

  @override
  String get menuSharePdf => 'Share PDF';

  @override
  String get menuShareInklus => 'Share .inklus';

  @override
  String get menuExportShare => 'Export and share';

  @override
  String get menuTemplate => 'Template…';

  @override
  String get menuGoToPage => 'Go to page…';

  @override
  String get menuImportPdf => 'Import PDF to annotate';

  @override
  String get menuClearPage => 'Clear page';

  @override
  String get menuPage => 'Page';

  @override
  String get menuSearchNote => 'Search in note';

  @override
  String get menuIndexInk => 'Index handwriting (to search it)';

  @override
  String get menuIndexInkUnsupported => 'Index handwriting (Android/iOS only)';

  @override
  String get menuOcr => 'Recognize text (OCR)';

  @override
  String get menuOcrUnsupported => 'OCR (Android/iOS only)';

  @override
  String get menuVersions => 'Version history';

  @override
  String get menuReminder => 'Create reminder';

  @override
  String get menuNightOff => 'Light page';

  @override
  String get menuNightOn => 'Dark page';

  @override
  String get menuPresent => 'Presentation mode';

  @override
  String get menuHapticsOn => 'Writing vibration: on';

  @override
  String get menuHapticsOff => 'Writing vibration: off';

  @override
  String get menuContinuousScroll => 'Continuous scroll between sheets';

  @override
  String get menuView => 'View';

  @override
  String get menuBackup => 'Export full backup';

  @override
  String get menuRestoreBackup => 'Import .inklus or backup';

  @override
  String get menuData => 'Data';

  @override
  String get menuStats => 'Writing statistics';

  @override
  String get clearPageBody =>
      'All the page\'s content will be erased. You can undo it afterwards.';

  @override
  String get clearPageAction => 'Clear';

  @override
  String get pgPrev => 'Previous page';

  @override
  String get pgNext => 'Next page';

  @override
  String get zoomOut => 'Zoom out';

  @override
  String get zoomFit => 'Fit to view';

  @override
  String get zoomIn => 'Zoom in';

  @override
  String get shareTextPage => 'Inklus page';

  @override
  String get shareTextNotebook => 'Inklus notebook';

  @override
  String edInsertImageFailed(String error) {
    return 'Could not insert the image: $error';
  }

  @override
  String expSvgFailed(String error) {
    return 'SVG export error: $error';
  }

  @override
  String ocrFailed(String error) {
    return 'Text recognition error: $error';
  }

  @override
  String expFailed(String error) {
    return 'Export error: $error';
  }

  @override
  String expPreview(String name) {
    return 'Preview: $name';
  }

  @override
  String expSaveDialog(String name) {
    return 'Save $name';
  }

  @override
  String expDone(String path) {
    return 'Exported: $path';
  }

  @override
  String expSaveFailed(String error) {
    return 'Could not save the file: $error';
  }

  @override
  String shareFailed(String error) {
    return 'Share error: $error';
  }

  @override
  String pdfImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return 'PDF imported: $_temp0 to annotate';
  }

  @override
  String pdfImportFailed(String error) {
    return 'PDF import error: $error';
  }

  @override
  String verRestoreBody(String date) {
    return 'The note will go back to how it was on $date.\n\nThe current state is saved first as a local version, so you can undo the restore from this same history.';
  }

  @override
  String verRestoreFailed(String error) {
    return 'Could not restore the version: $error';
  }

  @override
  String pptxFailed(String error) {
    return 'PowerPoint export error: $error';
  }

  @override
  String reminderCreated(String date, String time) {
    return 'Reminder created for $date at $time';
  }

  @override
  String inkIndexed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return 'Handwriting indexed on $_temp0: you can now search it';
  }

  @override
  String inkFailed(String error) {
    return 'Could not recognize the handwriting: $error';
  }

  @override
  String backupFailed(String error) {
    return 'Backup export error: $error';
  }

  @override
  String importDoneOpen(String message) {
    return '$message. Open it from the library.';
  }

  @override
  String noteHasPages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return 'The note has $_temp0';
  }

  @override
  String stickerInsertFailed(String error) {
    return 'Could not insert the sticker: $error';
  }

  @override
  String get remNoNotebooks => 'No notebooks to link';

  @override
  String get remPickNotebook => 'Select notebook';

  @override
  String get remPickHint => 'The reminder will open this notebook';

  @override
  String get remCreated => 'Reminder created';

  @override
  String get remMessageTitle => 'Reminder message';

  @override
  String get remMessageHint => 'E.g. Review class notes';

  @override
  String get remNoMessage => 'No message';

  @override
  String get remTitle => 'Reminders';

  @override
  String get remSubtitle => 'Alerts linked to your notebooks';

  @override
  String get remEmptyTitle => 'No reminders';

  @override
  String get remPending => 'Pending';

  @override
  String get remDone => 'Completed';

  @override
  String get statsTitle => 'Statistics';

  @override
  String get statsSubtitle => 'Your writing activity on this device';

  @override
  String get statsEmptyTitle => 'No data yet';

  @override
  String get statsStrokes => 'Strokes';

  @override
  String get statsMinutes => 'Minutes';

  @override
  String get statsActiveDays => 'Active days';

  @override
  String get statsStreaks => 'Streaks';

  @override
  String get statsCurrentStreak => 'Current streak';

  @override
  String get statsRecord => 'Record';

  @override
  String get statsActivity => 'Activity — last 30 days';

  @override
  String get statsDaysWithPages => 'Days with new pages';

  @override
  String get smartTitle => 'Smart folders';

  @override
  String get smartSubtitle => 'Organize your notebooks automatically';

  @override
  String get smartByColor => 'By color';

  @override
  String get smartByTag => 'By tag';

  @override
  String get onbSkip => 'Skip';

  @override
  String get onbStart => 'Get started';

  @override
  String get onb1Title => 'Write with your pen';

  @override
  String get onb2Title => 'Move with your fingers';

  @override
  String get onb3Title => 'Tools on top';

  @override
  String get onb4Title => 'Your notes are yours';

  @override
  String get layerAdd => 'Add layer';

  @override
  String get layerRename => 'Rename layer';

  @override
  String get verSubtitle => 'When restoring, the current state is saved first';

  @override
  String get verOnDevice => 'On this device';

  @override
  String get verNoLocal => 'There are no local copies of this note yet.';

  @override
  String get smartThisWeek => 'This week';

  @override
  String get smartNoTags => 'No tags';

  @override
  String get smartOther => 'Other';

  @override
  String get colorNone => 'No color';

  @override
  String get colorBlue => 'Blue';

  @override
  String get colorGreen => 'Green';

  @override
  String get colorRed => 'Red';

  @override
  String get colorOrange => 'Orange';

  @override
  String get colorPurple => 'Purple';

  @override
  String get colorPink => 'Pink';

  @override
  String get colorTurquoise => 'Turquoise';

  @override
  String get colorGray => 'Gray';

  @override
  String get onb1Body =>
      'Rest your hand without worry: Inklus recognizes the pen and ignores your palm. The pen\'s eraser end or side button erases.';

  @override
  String get onb2Body =>
      'With the pen, one finger scrolls the page and two fingers zoom. You can go back to drawing with your finger from the toolbar.';

  @override
  String get onb3Body =>
      'Tap a tool to use it and tap it again to see its options: thickness, color, partial eraser, shapes…';

  @override
  String get onb4Body =>
      'Everything is saved on this device, with no accounts or ads. You can export a full backup whenever you want.';

  @override
  String get remEmptyBody =>
      'Create reminders linked to your notebooks so you never forget anything.';

  @override
  String get statsEmptyBody =>
      'Start writing in your notebooks and your statistics will appear here.';

  @override
  String get remOverdue => ' · overdue';

  @override
  String statsDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String statsDayTooltip(String date, int strokes, int pages) {
    return '$date: $strokes strokes, $pages pages';
  }

  @override
  String get searchInNote => 'Search in this note';

  @override
  String get searchInAll => 'Search in all notes';

  @override
  String get searchPrompt => 'Type to search';

  @override
  String searchMatches(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count matches',
      one: '1 match',
    );
    return '$_temp0';
  }

  @override
  String get searchInfo =>
      'Includes text boxes and handwriting that has already been recognized (Note menu → Index handwriting).';

  @override
  String get searchTitleMatch => 'Title';

  @override
  String get pgDuplicate => 'Duplicate page';

  @override
  String get pgDelete => 'Delete page';

  @override
  String colorSemantics(String hex) {
    return 'Color #$hex';
  }

  @override
  String get errNotInklus =>
      'The file is not an .inklus notebook or an Inklus backup.';

  @override
  String get errNotInklusFile => 'Not a valid .inklus notebook';

  @override
  String get errNotInklusV2 => 'Not a valid .inklus v2 notebook';

  @override
  String get errOcrUnsupported => 'OCR is only available on Android and iOS.';

  @override
  String get noticeStylus =>
      'Pen detected: your finger now scrolls the page (turn it on in the toolbar if you want to draw with your finger)';

  @override
  String get noticePageDeleted => 'Page deleted';

  @override
  String importBackupRestored(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notebooks',
      one: '1 notebook',
    );
    return 'Backup restored: $_temp0';
  }

  @override
  String importNotebookDone(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes',
      one: '1 note',
    );
    return 'Notebook \"$title\" imported ($_temp0)';
  }

  @override
  String importNotebookSimple(String title) {
    return 'Notebook \"$title\" imported';
  }

  @override
  String get coverSimple => 'Gradient';

  @override
  String get coverClassic => 'Classic';

  @override
  String get coverAurora => 'Aurora';

  @override
  String get coverWaves => 'Waves';

  @override
  String get geoTools => 'Geometry tools';

  @override
  String get geoPoint => 'Point';

  @override
  String get geoLine => 'Line';

  @override
  String get geoCircle => 'Circle';

  @override
  String get geoPolygon => 'Regular polygon';

  @override
  String get geoParallel => 'Parallel';

  @override
  String get geoIntersection => 'Intersection';

  @override
  String get geoRename => 'Rename';

  @override
  String get geoPlacePoint => 'Place a point';

  @override
  String get geoSelectLine => 'Select a line';

  @override
  String get geoThrough => 'Place the through point';

  @override
  String get geoSelectCurve => 'Tap a crossing or select two objects';

  @override
  String get geoCrossing => 'Select the second line, segment or circle';

  @override
  String get geoCenter => 'Place the center';

  @override
  String get geoCircumference => 'Place a point on the circle or set a radius';

  @override
  String get geoVertexOne => 'Place the first vertex';

  @override
  String get geoVertexTwo => 'Place the second vertex';

  @override
  String get geoName => 'Rename object';

  @override
  String get geoUndefined => 'These objects have no unique crossing here.';

  @override
  String get geoSides => 'Polygon sides';

  @override
  String get geoDone => 'Return to handwriting';

  @override
  String get geometryNotation => 'Geometry notation';

  @override
  String get coverGeometric => 'Geometric';

  @override
  String get coverSun => 'Sun';

  @override
  String get coverDots => 'Dots';

  @override
  String get coverLines => 'Lines';

  @override
  String get untitled => 'Untitled';

  @override
  String get defaultNotebookTitle => 'My notebook';

  @override
  String get createFromFile => 'Or start from a file';

  @override
  String get createFromFileHint =>
      'Upload a PDF or photos and write on top of each page.';

  @override
  String get createFromPdf => 'From a PDF';

  @override
  String get createFromImages => 'From images';

  @override
  String get createFromFileRemove => 'Remove file';

  @override
  String createFromFilePages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return '$_temp0';
  }

  @override
  String get menuTwoFingerUndo => 'Undo with a two-finger tap, redo with three';

  @override
  String get menuStrictPalm => 'Ignore fingers while the pen is near';

  @override
  String get popEraserAutoRevert => 'Return to the previous tool after erasing';

  @override
  String get saveFailed =>
      'Couldn\'t save the note. Free up some space: it will retry automatically.';

  @override
  String get tplHalfLetter => 'Half Letter';

  @override
  String get strokeCurve => 'Pen sensitivity';

  @override
  String get strokeCurveDesc =>
      'Left: press harder · Right: more ink with a light touch';

  @override
  String get toolTape => 'Study tape';

  @override
  String get tapeHint =>
      'Cover an answer with tape; tap it to reveal or hide it again';

  @override
  String get pgRename => 'Set title';

  @override
  String get pgIndex => 'Contents';

  @override
  String get pgIndexEmpty =>
      'Bookmark pages or give them a title to see them here';

  @override
  String get selLink => 'Link to page';

  @override
  String selLinkTitle(int count) {
    return 'Which page does it go to? (1–$count)';
  }

  @override
  String get selLinkHint =>
      'Leave empty to remove the link. Tap it with a finger to jump.';

  @override
  String get audioRecord => 'Record audio';

  @override
  String get audioStop => 'Stop recording';

  @override
  String get audioTitle => 'Recordings';

  @override
  String get audioHint =>
      'While playing, your writing appears in step with the audio; tap a stroke with your finger to hear that moment';

  @override
  String get audioRecordNew => 'New recording';

  @override
  String audioItem(int n) {
    return 'Recording $n';
  }

  @override
  String get audioDeleteTitle => 'Delete the recording?';

  @override
  String get audioDeleteBody =>
      'The audio will be deleted. Your writing stays as it is.';

  @override
  String get audioPlay => 'Play';

  @override
  String get audioPause => 'Pause';

  @override
  String get errMicPermission =>
      'Inklus needs permission to use the microphone';

  @override
  String get cardCreate => 'Study card';

  @override
  String get cardSetBack => 'Use as answer';

  @override
  String get cardAskBack =>
      'The selection is the question. Is the answer somewhere else?';

  @override
  String get cardNoBack => 'No, save as is';

  @override
  String get cardPickBack => 'Pick answer';

  @override
  String get cardPickBackHint =>
      'Select the answer with the lasso and tap “Use as answer”';

  @override
  String get cardCreated => 'Card created: review it in ⋮ → Note → Study';

  @override
  String menuStudy(int n) {
    return 'Study cards ($n due)';
  }

  @override
  String get studyTitle => 'Study';

  @override
  String studyProgress(int done, int left) {
    return '$done reviewed · $left left';
  }

  @override
  String get studyShow => 'Show answer';

  @override
  String get studyAgain => 'Again';

  @override
  String get studyGood => 'Good';

  @override
  String get studyEasy => 'Easy';

  @override
  String get studyDelete => 'Delete card';

  @override
  String get studyDeleteTitle => 'Delete the card?';

  @override
  String get studyDeleteBody =>
      'The page doesn\'t change; only the card is removed.';

  @override
  String get studyDoneTitle => 'All caught up!';

  @override
  String get studyDoneBody => 'No cards due right now. Come back later.';

  @override
  String get studyNoCards =>
      'Select something with the lasso and tap “Study card” to create your first one.';

  @override
  String updateAvailable(String version) {
    return 'Inklus $version is available';
  }

  @override
  String get updateDownload => 'Download';

  @override
  String get updateBody =>
      'The installer will download from GitHub. It installs over the current version without losing your notes.';

  @override
  String updateNone(String version) {
    return 'You have the latest version ($version)';
  }

  @override
  String get updateAutoTitle => 'Notify me of new versions';

  @override
  String get updateAutoSubtitle =>
      'Checks GitHub once a day (only the published version; no data is sent)';

  @override
  String get updateCheckNow => 'Check for updates now';

  @override
  String get tabOpen => 'Open in tab';

  @override
  String get tabClose => 'Close tab';

  @override
  String tabLimit(int n) {
    return 'At most $n tabs: close one first';
  }

  @override
  String get createTplHex => 'Hexagons';

  @override
  String get pagePattern => 'Pattern';

  @override
  String get pageExtent => 'Page size';

  @override
  String get pageLayouts => 'Ready-made sheets';

  @override
  String get extentSheet => 'Single sheet';

  @override
  String get extentSheetHint => 'One sheet of A4. Add more pages as you go.';

  @override
  String get extentTall => 'Long page';

  @override
  String get extentTallHint => 'As wide as A4. Grows downwards as you write.';

  @override
  String get extentWide => 'Wide page';

  @override
  String get extentWideHint =>
      'As high as A4. Grows to the right as you write.';

  @override
  String get extentInfinite => 'Infinite';

  @override
  String get extentInfiniteHint => 'No edges in any direction.';

  @override
  String get extentFixedHint =>
      'This sheet has its own layout, so it is always a single sheet.';

  @override
  String get captureFunctionHint => 'Circle a written function with the pen';

  @override
  String get captureGeometryHint => 'Circle a sketch with the pen';

  @override
  String get captureNothing => 'Nothing written inside the loop';

  @override
  String get fnAddFromInk => 'From handwriting';

  @override
  String get fnGraphFull => 'This graph has no room for another function';

  @override
  String get fnLockGraph => 'Lock view';

  @override
  String get fnUnlockGraph => 'Unlock view';

  @override
  String get fnLockParam => 'Lock value';

  @override
  String get fnUnlockParam => 'Unlock value';

  @override
  String get fnAxesDragHint =>
      'Drag a letter onto an axis, or tap an axis. The rest are sliders.';
}
