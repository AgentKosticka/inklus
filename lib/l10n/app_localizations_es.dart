// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get mdlTitle => 'Reconocimiento de escritura';

  @override
  String get mdlIntro =>
      'Inklus lee la escritura en tu dispositivo. Se han iniciado dos descargas; puedes cancelar cualquiera.';

  @override
  String get mdlHandwriting => 'Escritura como texto';

  @override
  String get mdlHandwritingSource => 'Unos 20 MB, de Google';

  @override
  String get mdlHandwritingLose =>
      'Sin él, la escritura no se puede convertir en texto ni buscar, y no se leen los nombres y medidas escritos en un boceto.';

  @override
  String get mdlMath => 'Fórmulas escritas';

  @override
  String get mdlMathSource => '32 MB, de la página de Inklus en GitHub';

  @override
  String get mdlMathLose =>
      'Sin él, las fracciones, raíces, límites y otras fórmulas escritas se leen con un método más simple que comete más errores.';

  @override
  String get mdlCancel => 'Cancelar descarga';

  @override
  String get mdlRemove => 'Quitar';

  @override
  String get mdlDownload => 'Descargar';

  @override
  String get mdlDownloading => 'Descargando…';

  @override
  String get mdlReady => 'Listo';

  @override
  String get mdlFailed =>
      'La descarga no terminó. Comprueba la conexión e inténtalo de nuevo.';

  @override
  String get mdlDeclined => 'No descargado';

  @override
  String get selCheckSteps => 'Comprobar pasos';

  @override
  String get chkTitle => 'Comprobación de pasos';

  @override
  String get chkHint =>
      'Cada línea se compara con la anterior. Si una línea se leyó mal, corrígela aquí.';

  @override
  String get chkStart => 'Punto de partida';

  @override
  String get chkFollows => 'Se sigue de la línea anterior';

  @override
  String get chkDiffers => 'No es igual a la línea anterior';

  @override
  String get chkLoses => 'Pierde una solución de la línea anterior';

  @override
  String get chkGains => 'Tiene una solución que la línea anterior no tiene';

  @override
  String get chkUnread => 'No se pudo leer como fórmula';

  @override
  String get chkUnknown => 'No se pudo comprobar';

  @override
  String get chkNothing => 'No se pudo leer nada de la selección.';

  @override
  String get zoomLock => 'Bloquear zoom';

  @override
  String get zoomUnlock => 'Desbloquear zoom';

  @override
  String get tplLongPage => 'Página larga (ancho A4)';

  @override
  String get tplLongPageHint => 'Crece hacia abajo al llegar a su final';

  @override
  String get fnAxisVariables => 'En los ejes (el resto son deslizadores)';

  @override
  String get fnCursorLeft => 'Cursor a la izquierda';

  @override
  String get fnCursorRight => 'Cursor a la derecha';

  @override
  String get fnEditGraph => 'Editar gráfica';

  @override
  String get fnTabFunctions => 'Funciones';

  @override
  String get fnTabAxes => 'Ejes y estilo';

  @override
  String get fnDerivative => 'Mostrar derivada';

  @override
  String get fnArea => 'Sombrear área (integral)';

  @override
  String get fnAreaFrom => 'desde';

  @override
  String get fnAreaTo => 'hasta';

  @override
  String get fnParameters => 'Parámetros';

  @override
  String get fnParamRange => 'Rango del deslizador';

  @override
  String get fnParamMin => 'Mínimo';

  @override
  String get fnParamMax => 'Máximo';

  @override
  String get fnAxisNames => 'Nombres de los ejes';

  @override
  String get fnXName => 'Eje horizontal';

  @override
  String get fnYName => 'Eje vertical';

  @override
  String get fnAutomatic => 'automático';

  @override
  String get fnPoints => 'Marcar ceros, extremos e intersecciones';

  @override
  String get fnHoles => 'Marcar huecos (puntos vacíos)';

  @override
  String get fnBackground => 'Fondo';

  @override
  String get fnNoBackground => 'Ninguno';

  @override
  String get fnFit => 'Ajustar curvas';

  @override
  String get fnEqualScale => 'Misma escala';

  @override
  String get fnResetView => 'Restablecer';

  @override
  String get fnThreeD => 'Vista 3D (dos entradas)';

  @override
  String get fnZMin => 'z desde';

  @override
  String get fnZMax => 'z hasta';

  @override
  String get fnOptions => 'Opciones de esta función';

  @override
  String get geoShowSides => 'Mostrar longitudes de los lados';

  @override
  String get geoHideSides => 'Ocultar longitudes de los lados';

  @override
  String get ctxSelectAll => 'Seleccionar todo';

  @override
  String get ctxOptions => 'Opciones';

  @override
  String get fnTools => 'Funciones';

  @override
  String get fnEdit => 'Seleccionar y mover';

  @override
  String get fnNewGraph => 'Nueva gráfica';

  @override
  String get fnCreateHint =>
      'Arrastra un recuadro para la gráfica o toca para colocar una';

  @override
  String get fnEditHint =>
      'Toca para seleccionar, arrastra para mover, mantén para ver opciones. Dos dedos sobre un objeto seleccionado lo escalan y giran; dos dedos dentro de una gráfica mueven su vista.';

  @override
  String get fnEditFunctions => 'Editar funciones';

  @override
  String get fnWindow => 'Ejes y rango';

  @override
  String get fnAxisStyle => 'Estilo de los ejes';

  @override
  String get fnCurveStyle => 'Estilo de la curva';

  @override
  String get fnAddFunction => 'Añadir función';

  @override
  String get fnRemoveFunction => 'Quitar función';

  @override
  String get fnExpressionHint => 'p. ej. y = 2x, f(x) = a sen(x), y < x^2';

  @override
  String get fnInvalid => 'No se puede leer esta función';

  @override
  String get fnSyntaxHelp =>
      'Escribe f(x) = …, y = …, x = 2 o una desigualdad como y ≤ x^2. Las demás letras se convierten en deslizadores. Puedes usar + - * / ^, |x|, sqrt, root(n, x), sen, cos, tan, ln, log_2(x), exp, Re, Im, f\'(x), d/dx, int(f, a, b), lim(f, x->a), sum(k, 1, n, f), pi, e e i.';

  @override
  String get fnXMin => 'x desde';

  @override
  String get fnXMax => 'x hasta';

  @override
  String get fnYMin => 'y desde';

  @override
  String get fnYMax => 'y hasta';

  @override
  String get fnRangeInvalid =>
      'Cada rango debe ir de un número menor a uno mayor.';

  @override
  String get fnGrid => 'Cuadrícula';

  @override
  String get fnNumbers => 'Números en los ejes';

  @override
  String get fnLegend => 'Nombres de las funciones';

  @override
  String get fnFromInk => 'A gráfica de función';

  @override
  String get fnReadTitle => '¿Es esta tu función?';

  @override
  String get fnReadBody =>
      'Esto es lo que se ha leído de tu escritura. Revísalo y corrígelo antes de dibujarlo.';

  @override
  String get fnReadUnsure => 'La lectura no es segura. Revísala con atención.';

  @override
  String get fnReadNothing =>
      'No se ha podido leer nada de la selección. Escribe la función.';

  @override
  String get fnReadOthers => 'Otras lecturas';

  @override
  String get fnPlot => 'Dibujar';

  @override
  String get geoShowLength => 'Mostrar longitud';

  @override
  String get geoHideLength => 'Ocultar longitud';

  @override
  String get geoShowRadius => 'Mostrar radio';

  @override
  String get geoHideRadius => 'Ocultar radio';

  @override
  String get sketchFillTitle => 'Completa el triángulo';

  @override
  String get sketchFillHint =>
      'Toca un lado o una esquina para indicar su longitud o su ángulo.';

  @override
  String get sketchFillClear => 'Déjalo vacío para quitar el valor.';

  @override
  String get sketchFillMore =>
      'Estas medidas aún no determinan la forma. Añade más o usa el dibujo para el resto.';

  @override
  String get sketchFillReady => 'Estas medidas determinan el triángulo.';

  @override
  String get sketchFillBuild => 'Construir';

  @override
  String get geoColorCustom => 'Color personalizado';

  @override
  String get geoColorPin => 'Fijar color';

  @override
  String get geoColorUnpin => 'Soltar color';

  @override
  String get geoColorChange => 'Cambiar color';

  @override
  String get paletteToolbarColors => 'Colores de la barra';

  @override
  String get paletteMoveEarlier => 'Mover antes';

  @override
  String get paletteMoveLater => 'Mover después';

  @override
  String get geoColorHint =>
      'Mantén pulsado un color de la barra para editarlo. Mantén pulsado otro color para fijarlo, editarlo o moverlo.';

  @override
  String get geoPinnedTools => 'En la barra de geometría';

  @override
  String get geoEllipse => 'Elipse';

  @override
  String get geoPinHint =>
      'Mantén pulsada cualquier herramienta para añadirla a la barra de geometría o quitarla.';

  @override
  String get geoRotate => 'Rotar alrededor de un punto';

  @override
  String get geoDilate => 'Homotecia';

  @override
  String get geoTranslate => 'Trasladar por un vector';

  @override
  String get geoCompass => 'Compás';

  @override
  String get geoArc => 'Arco de circunferencia';

  @override
  String get geoArc3 => 'Arco por tres puntos';

  @override
  String get geoVector => 'Vector';

  @override
  String get geoPolygonFree => 'Polígono';

  @override
  String get geoPolyline => 'Poligonal';

  @override
  String get geoFactor => 'Factor';

  @override
  String get geoChainClose =>
      'Toca el siguiente punto; toca el primero para cerrar';

  @override
  String get geoChainEnd =>
      'Toca el siguiente punto; toca de nuevo el último para terminar';

  @override
  String get geoPickMirror =>
      'Selecciona el espejo: un punto, una recta o una circunferencia';

  @override
  String get geoAdvanced => 'Más herramientas';

  @override
  String get geoMidpoint => 'Punto medio';

  @override
  String get geoPerpendicular => 'Recta perpendicular';

  @override
  String get geoBisector => 'Mediatriz';

  @override
  String get geoAngleBisector => 'Bisectriz';

  @override
  String get geoTangent => 'Tangentes';

  @override
  String get geoRay => 'Semirrecta';

  @override
  String get geoSegmentLength => 'Segmento de longitud dada';

  @override
  String get geoCircle3 => 'Circunferencia por tres puntos';

  @override
  String get geoSemicircle => 'Semicircunferencia';

  @override
  String get geoAngle => 'Ángulo';

  @override
  String get geoAngleSize => 'Ángulo de amplitud dada';

  @override
  String get geoReflect => 'Simetría';

  @override
  String get geoLength => 'Longitud';

  @override
  String get geoPickPoint => 'Toca o coloca un punto';

  @override
  String get geoPickCircle => 'Selecciona una circunferencia';

  @override
  String get geoNoTangent =>
      'El punto está dentro de la circunferencia: no hay tangente.';

  @override
  String get selToGeometry => 'A geometría';

  @override
  String get selToInk => 'A tinta';

  @override
  String get sketchNoShape => 'No se encontró ninguna figura en la selección.';

  @override
  String get sketchGuess => 'Usar mi dibujo';

  @override
  String get sketchImpossible => 'No existe un triángulo con estas medidas.';

  @override
  String get geoEdit => 'Seleccionar y mover';

  @override
  String get geoLockShape => 'Bloquear proporciones';

  @override
  String get geoUnlockShape => 'Desbloquear proporciones';

  @override
  String get geoEditHint =>
      'Arrastra un punto, una recta o una circunferencia para moverlos. Toca un objeto para ver sus opciones.';

  @override
  String get geoRadius => 'Radio';

  @override
  String get geoKeepTool => 'Mantener la herramienta';

  @override
  String get geoKeepToolHint =>
      'Si está desactivado, el bolígrafo vuelve tras cada objeto';

  @override
  String get geoStyle => 'Estilo geométrico';

  @override
  String get geoSolid => 'Continua';

  @override
  String get geoDotted => 'Punteada';

  @override
  String get geoDashed => 'Discontinua';

  @override
  String get geoSegment => 'Segmento';

  @override
  String get geoKeepNames => 'Conservar los nombres de los puntos';

  @override
  String get geoNewNames => 'Asignar nuevos nombres a los puntos';

  @override
  String get commonCancel => 'Cancelar';

  @override
  String get commonOk => 'Aceptar';

  @override
  String get commonRestore => 'Restaurar';

  @override
  String get commonShare => 'Compartir';

  @override
  String commonError(String error) {
    return 'Error: $error';
  }

  @override
  String get settingsTitle => 'Configuración';

  @override
  String settingsSubtitle(String version) {
    return 'Inklus $version · tus notas se guardan en este dispositivo';
  }

  @override
  String get settingsSectionAppearance => 'Apariencia';

  @override
  String get settingsSectionFiles => 'Copias y archivos';

  @override
  String get settingsSectionTools => 'Herramientas';

  @override
  String get settingsSectionAbout => 'Acerca de';

  @override
  String get settingsImportTitle => 'Importar .inklus o respaldo';

  @override
  String get settingsImportSubtitle =>
      'Un cuaderno (.inklus) o un respaldo completo (.zip); se reconoce solo';

  @override
  String get settingsExportTitle => 'Exportar respaldo completo';

  @override
  String get settingsExportSubtitle =>
      'Todos los cuadernos, imágenes y papelera en un .zip';

  @override
  String get settingsAutosaveTitle => 'Guardado automático';

  @override
  String get settingsAutosaveSubtitle =>
      'Cada cambio se guarda al instante en este dispositivo. Al abrir y cerrar una nota se guarda una versión (menú ⋮ → Historial de versiones).';

  @override
  String get settingsStatsTitle => 'Estadísticas de escritura';

  @override
  String get settingsStatsSubtitle => 'Trazos, páginas, rachas y actividad';

  @override
  String get settingsRemindersTitle => 'Recordatorios';

  @override
  String get settingsRemindersSubtitle => 'Avisos vinculados a tus cuadernos';

  @override
  String get settingsTrashTitle => 'Papelera';

  @override
  String get settingsTrashSubtitle => 'Recupera cuadernos y notas eliminados';

  @override
  String get settingsAppTagline => 'Escritura a mano para tablets con lápiz';

  @override
  String get settingsFreeTitle => 'Libre y gratuito';

  @override
  String get settingsFreeSubtitle =>
      'Código abierto (GPL-3.0). Sin funciones de pago, sin anuncios y sin analítica.';

  @override
  String get settingsPrivacyTitle => 'Política de privacidad';

  @override
  String get settingsPrivacySubtitle => 'Qué datos maneja la app y adónde van';

  @override
  String get settingsSourceTitle => 'Código fuente';

  @override
  String get settingsSourceSubtitle =>
      'Informa de un fallo o sugiere mejoras en GitHub';

  @override
  String get settingsErrorLogTitle => 'Registro de errores';

  @override
  String get settingsErrorLogSubtitle =>
      'Se guarda solo en este dispositivo; puedes compartirlo para ayudar a corregir un fallo';

  @override
  String get settingsErrorLogEmpty => 'No hay errores registrados';

  @override
  String settingsErrorLogCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count errores registrados',
      one: '1 error registrado',
    );
    return '$_temp0';
  }

  @override
  String get settingsErrorLogShareSubtitle =>
      'Por correo o en un issue de GitHub';

  @override
  String get settingsErrorLogClear => 'Borrar registro';

  @override
  String get settingsErrorLogCleared => 'Registro borrado';

  @override
  String settingsErrorLogSubject(String version) {
    return 'Registro de errores de Inklus $version';
  }

  @override
  String settingsOpenFailed(String url) {
    return 'No se pudo abrir $url';
  }

  @override
  String get settingsTheme => 'Tema';

  @override
  String get settingsLowPowerTitle => 'Modo ahorro';

  @override
  String get settingsLowPowerSubtitle =>
      'Menos memoria para tablets y móviles modestos: imágenes más ligeras. Se aplica al abrir la siguiente nota.';

  @override
  String get settingsThemeLight => 'Claro';

  @override
  String get settingsThemeDark => 'Oscuro';

  @override
  String get settingsThemeSystem => 'Sistema';

  @override
  String get backupSaveTitle => 'Guardar respaldo de Inklus';

  @override
  String get backupSaved => 'Respaldo guardado';

  @override
  String get textEditHint => 'Escribe aquí…';

  @override
  String get textEditMove => 'Mover caja';

  @override
  String get textEditWidth => 'Ancho de la caja';

  @override
  String get textEditSmaller => 'Más pequeño';

  @override
  String get textEditLarger => 'Más grande';

  @override
  String get textEditBold => 'Negrita';

  @override
  String get textEditItalic => 'Cursiva';

  @override
  String get textEditUnderline => 'Subrayado';

  @override
  String get textEditStrike => 'Tachado';

  @override
  String get textEditColor => 'Color del texto';

  @override
  String get textEditHighlight => 'Resaltar';

  @override
  String get textEditAlign => 'Alineación';

  @override
  String get textEditSpacing => 'Interlineado';

  @override
  String get textEditLinkActive => 'Enlace a página (activo)';

  @override
  String get textEditLink => 'Vincular a página';

  @override
  String get textEditDelete => 'Eliminar caja';

  @override
  String get textEditDone => 'Listo';

  @override
  String get textEditWholeBox => 'Toda la caja';

  @override
  String get textEditNoHighlight => 'Sin resaltado';

  @override
  String get textEditUnlink => 'Quitar enlace';

  @override
  String commonPageN(int n) {
    return 'Página $n';
  }

  @override
  String get tplTemplates => 'Plantillas';

  @override
  String get createTplBlank => 'Blanco';

  @override
  String get createTplRuled => 'Rayas';

  @override
  String get createTplGrid => 'Cuadrícula';

  @override
  String get createTplDots => 'Puntos';

  @override
  String get createTplMusic => 'Pentagrama';

  @override
  String get createTplPlanner => 'Agenda';

  @override
  String get createTplHabit => 'Hábitos';

  @override
  String get createTplCornell => 'Cornell';

  @override
  String get createTplWeekly => 'Semana';

  @override
  String get createTplMonthly => 'Mes';

  @override
  String get createTplTodo => 'Tareas';

  @override
  String get createTplStoryboard => 'Storyboard';

  @override
  String get createTplMillimeter => 'Milimetrado';

  @override
  String get createTplSheet => 'Hoja A4';

  @override
  String get createTitle => 'Nuevo cuaderno';

  @override
  String get createName => 'Nombre';

  @override
  String get createNameHint => 'Mi cuaderno';

  @override
  String get createCover => 'Portada';

  @override
  String get createDesign => 'Diseño';

  @override
  String get createYourImage => 'Tu imagen';

  @override
  String get createChangeImage => 'Cambiar imagen';

  @override
  String get createColor => 'Color';

  @override
  String get createNext => 'Siguiente';

  @override
  String get createStep2 => 'Paso 2: Elige una plantilla';

  @override
  String get createBackToStep1 => 'Volver al paso 1';

  @override
  String get createTemplate => 'Plantilla';

  @override
  String get createMoreTemplates => 'Ver más plantillas';

  @override
  String get createFewer => 'Ver menos';

  @override
  String get createInfinite => 'Lienzo infinito';

  @override
  String get createInfiniteOn => 'El lienzo se alarga al escribir';

  @override
  String get createInfiniteOff => 'Hoja de tamaño fijo (A4)';

  @override
  String get createAction => 'Crear cuaderno';

  @override
  String createDefaultName(int n) {
    return 'Cuaderno $n';
  }

  @override
  String createCoverSemantics(String name) {
    return 'Portada $name';
  }

  @override
  String get libRenameTitle => 'Renombrar cuaderno';

  @override
  String get libDeleteTitle => 'Eliminar cuaderno';

  @override
  String get libDelete => 'Eliminar';

  @override
  String get libCoverColor => 'Color de portada';

  @override
  String get commonSave => 'Guardar';

  @override
  String get libSortTitle => 'Ordenar cuadernos';

  @override
  String get libSortNewestFirst => 'Más recientes primero';

  @override
  String get libSortOldestFirst => 'Más antiguos primero';

  @override
  String get libSortTitleAZ => 'Título A → Z';

  @override
  String get libSortTitleZA => 'Título Z → A';

  @override
  String get libNavAll => 'Todos';

  @override
  String get libNavRecent => 'Recientes';

  @override
  String get libNavFavorites => 'Favoritos';

  @override
  String get libNavFolders => 'Carpetas';

  @override
  String get libImport => 'Importar .inklus';

  @override
  String get libTrash => 'Papelera';

  @override
  String get libLightMode => 'Modo claro';

  @override
  String get libDarkMode => 'Modo oscuro';

  @override
  String get libMoreOptions => 'Más opciones';

  @override
  String get libMyNotebooks => 'Mis cuadernos';

  @override
  String get libClearFilter => 'Quitar filtro';

  @override
  String get libSearchHint => 'Buscar por nombre o etiqueta';

  @override
  String get libSearchInNotes =>
      'Buscar dentro de las notas (texto y escritura)';

  @override
  String get libSearchContent => 'En el contenido';

  @override
  String get libSortNewest => 'Más recientes';

  @override
  String get libSortOldest => 'Más antiguos';

  @override
  String get libSortNameAZ => 'Nombre A–Z';

  @override
  String get libSortNameZA => 'Nombre Z–A';

  @override
  String get libGrid => 'Cuadrícula';

  @override
  String get libList => 'Lista';

  @override
  String get libNoResults => 'No se encontraron cuadernos';

  @override
  String get libEmptyTitle => 'Empieza a escribir';

  @override
  String get libNoResultsHint => 'Prueba con otro nombre o etiqueta.';

  @override
  String get libUnfavorite => 'Quitar de favoritos';

  @override
  String get libFavorite => 'Añadir a favoritos';

  @override
  String get libRename => 'Renombrar';

  @override
  String get libDuplicate => 'Duplicar';

  @override
  String get libCoverAndColor => 'Portada y color';

  @override
  String get libTags => 'Etiquetas';

  @override
  String get libMoveToTrash => 'Mover a la papelera';

  @override
  String get libNotebookOptions => 'Opciones del cuaderno';

  @override
  String libDeleteBody(String title) {
    return 'Se enviará \"$title\" a la papelera. Podrás recuperarlo desde ahí.';
  }

  @override
  String libImportError(String error) {
    return 'Error al importar: $error';
  }

  @override
  String libCountAll(int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$total cuadernos',
      one: '1 cuaderno',
    );
    return '$_temp0';
  }

  @override
  String libCountOf(int shown, int total) {
    return '$shown de $total cuadernos';
  }

  @override
  String libNotebookSemantics(String title, String when) {
    return 'Cuaderno $title, $when';
  }

  @override
  String get libEmptyHint =>
      'Crea un cuaderno nuevo o importa uno existente para comenzar.';

  @override
  String get noteRenameTitle => 'Renombrar nota';

  @override
  String get noteDeleteTitle => 'Eliminar nota';

  @override
  String get noteNew => 'Nueva nota';

  @override
  String get noteNameHint => 'Mi nota';

  @override
  String get noteCreate => 'Crear';

  @override
  String get noteEmptyTitle => 'Sin notas';

  @override
  String get noteEmptyHint => 'Crea tu primera nota para empezar a escribir.';

  @override
  String get noteCreateAction => 'Crear nota';

  @override
  String get noteOptions => 'Opciones';

  @override
  String get timeNow => 'ahora';

  @override
  String get noteTplInfinite => 'Infinito';

  @override
  String get noteTplSheet => 'Hoja fija';

  @override
  String get noteTplPlanner => 'Planificador';

  @override
  String get tplInfiniteHint => 'Infinitas se alargan al escribir';

  @override
  String get tplNormalSheet => 'Hoja normal';

  @override
  String get tplOwn => 'Plantilla propia';

  @override
  String get tplMine => 'Mis plantillas';

  @override
  String get tplSaveCurrent => 'Guardar actual';

  @override
  String get tplCustomize => 'Personalizar';

  @override
  String get tplLineColor => 'Color de línea';

  @override
  String get tplSpacing => 'Separación';

  @override
  String get tplFixedSheet => 'Hoja de tamaño fijo';

  @override
  String get tplSheetSize => 'Tamaño de hoja';

  @override
  String get tplLetter => 'Carta';

  @override
  String get tplHowTitle => '¿Cómo usar la plantilla?';

  @override
  String get tplHowBody =>
      'La imagen se usará como fondo para escribir encima.';

  @override
  String get tplAsSheet => 'Como hoja fija';

  @override
  String get tplAsFill => 'Relleno infinito';

  @override
  String get tplOnlyImage => 'Solo se pueden guardar plantillas con imagen';

  @override
  String get tplSaveTitle => 'Guardar plantilla';

  @override
  String get tplDefaultName => 'Mi plantilla';

  @override
  String get tplSaved => 'Plantilla guardada';

  @override
  String get tplDeleteTitle => 'Eliminar plantilla';

  @override
  String get tplDeleteBody => '¿Eliminar esta plantilla guardada?';

  @override
  String get colorCustomTitle => 'Color personalizado';

  @override
  String get colorCurrent => 'Actual';

  @override
  String get colorNew => 'Nuevo';

  @override
  String get colorWheel => 'Rueda';

  @override
  String get colorHue => 'Matiz';

  @override
  String get colorSaturation => 'Saturación';

  @override
  String get colorBrightness => 'Brillo';

  @override
  String get colorUse => 'Usar';

  @override
  String timeMinAgo(int n) {
    return 'hace $n min';
  }

  @override
  String timeHoursAgo(int n) {
    return 'hace $n h';
  }

  @override
  String timeDaysAgo(int n) {
    return 'hace $n d';
  }

  @override
  String get timeDeletedNow => 'eliminado ahora';

  @override
  String timeDeletedMin(int n) {
    return 'eliminado hace $n min';
  }

  @override
  String timeDeletedHours(int n) {
    return 'eliminado hace $n h';
  }

  @override
  String timeDeletedDays(int n) {
    return 'eliminado hace $n días';
  }

  @override
  String timeDeletedOn(String date) {
    return 'eliminado $date';
  }

  @override
  String noteDeleteBody(String title) {
    return 'Se eliminará \"$title\" de este cuaderno.';
  }

  @override
  String noteDefaultName(int n) {
    return 'Nota $n';
  }

  @override
  String noteCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notas',
      one: '1 nota',
    );
    return '$_temp0';
  }

  @override
  String notePageCount(int count, String when) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas',
      one: '1 página',
    );
    return '$_temp0 · $when';
  }

  @override
  String tplImageLoadFailed(String error) {
    return 'No se pudo cargar la imagen: $error';
  }

  @override
  String tplSaveFailed(String error) {
    return 'Error al guardar: $error';
  }

  @override
  String get colorSliders => 'Sliders';

  @override
  String get selPaste => 'Pegar';

  @override
  String get selCopy => 'Copiar';

  @override
  String get selCopied => 'Copiado';

  @override
  String get selThinner => 'Más fino';

  @override
  String get selThicker => 'Más grueso';

  @override
  String get selToText => 'Convertir a texto';

  @override
  String get selDeselect => 'Deseleccionar';

  @override
  String get selNoText => 'No se reconoció texto en la selección';

  @override
  String get selConvert => 'Convertir';

  @override
  String get popPenType => 'Tipo de pluma';

  @override
  String get popThickness => 'Grosor';

  @override
  String get popStraighten => 'Enderezar figuras';

  @override
  String get popNo => 'No';

  @override
  String get popOnHold => 'Al mantener';

  @override
  String get popAlways => 'Siempre';

  @override
  String get popShapeOffHint => 'Los trazos quedan tal cual.';

  @override
  String get popShapeHoldHint =>
      'Deja el lápiz quieto casi un segundo al terminar una línea, círculo, triángulo o rectángulo.';

  @override
  String get popShapeAlwaysHint =>
      'Toda figura reconocible se endereza al soltar.';

  @override
  String get popAdvanced => 'Ajustes avanzados del trazo';

  @override
  String get popMode => 'Modo';

  @override
  String get popPartial => 'Parcial';

  @override
  String get popStroke => 'Trazo';

  @override
  String get popHighlighter => 'Resaltador';

  @override
  String get popEraseOff => 'Borra solo lo que tocas, como una goma.';

  @override
  String get popEraseStroke => 'Borra el trazo entero al tocarlo.';

  @override
  String get popEraseHighlighter =>
      'Solo borra resaltador; la tinta no se toca.';

  @override
  String get popSize => 'Tamaño';

  @override
  String get tbBackToLibrary => 'Volver a la biblioteca';

  @override
  String get tbHidePages => 'Ocultar páginas';

  @override
  String get tbPages => 'Páginas';

  @override
  String get tbHideLayers => 'Ocultar capas';

  @override
  String get tbLayers => 'Capas';

  @override
  String get tbInsertImage => 'Insertar imagen';

  @override
  String get tbRuler => 'Regla';

  @override
  String get tbRulerNext => 'Regla (toca: transportador)';

  @override
  String get tbProtractorNext => 'Transportador (toca: ocultar)';

  @override
  String get tbMoveSelect => 'Mover / seleccionar imágenes y trazos';

  @override
  String get tbFill => 'Rellenar área';

  @override
  String get tbHideMagnifier => 'Ocultar lupa';

  @override
  String get tbMagnifier => 'Lupa';

  @override
  String get tbLaserOff => 'Desactivar puntero láser';

  @override
  String get tbLaser => 'Puntero láser';

  @override
  String get tbInsertSticker => 'Insertar sticker';

  @override
  String get tbPageTemplate => 'Plantilla de la página';

  @override
  String get tbMoreTools => 'Más herramientas';

  @override
  String get tbUndo => 'Deshacer';

  @override
  String get tbRedo => 'Rehacer';

  @override
  String get pgUnbookmark => 'Quitar marcador';

  @override
  String get pgBookmark => 'Marcar página';

  @override
  String get pgShowAll => 'Mostrar todas';

  @override
  String get pgOnlyBookmarked => 'Solo marcadas';

  @override
  String get commonClose => 'Cerrar';

  @override
  String get pgOptions => 'Opciones de la página';

  @override
  String get pgNew => 'Nueva página';

  @override
  String get tagTitle => 'Etiquetas del cuaderno';

  @override
  String get tagSubtitle =>
      'Para encontrarlo y agruparlo en carpetas inteligentes';

  @override
  String get tagActive => 'Etiquetas activas';

  @override
  String get tagOthers => 'Otras etiquetas';

  @override
  String get tagNew => 'Nueva etiqueta…';

  @override
  String get tagAdd => 'Añadir etiqueta';

  @override
  String get tagSave => 'Guardar etiquetas';

  @override
  String get trashDeleteForever => 'Eliminar definitivamente';

  @override
  String get trashEmptyTitle => 'Vaciar papelera';

  @override
  String get trashEmpty => 'Vaciar';

  @override
  String get trashSubtitleEmpty => 'Lo que elimines se guarda aquí 30 días';

  @override
  String get trashEmptyState => 'Papelera vacía';

  @override
  String get trashLegacy => 'Cuaderno (formato antiguo)';

  @override
  String get trashNote => 'Nota';

  @override
  String get trashReturn => 'Devolver a su cuaderno';

  @override
  String get strokeSubtitle => 'Presión, suavizado y fluidez del trazo';

  @override
  String get strokeNone =>
      'El borrador y la selección no tienen opciones de trazo.';

  @override
  String get strokeQuickSize => 'Tamaño rápido';

  @override
  String get strokePressure => 'Variación con la presión';

  @override
  String get strokePressureDesc => 'Cuánto cambia el grosor al apretar';

  @override
  String get strokeSmoothing => 'Suavizado';

  @override
  String get strokeSmoothingDesc => 'Redondea las curvas del trazo';

  @override
  String get strokeStabilizer => 'Estabilizador';

  @override
  String get strokeStabilizerDesc => 'Reduce el temblor del pulso';

  @override
  String get strokeReset => 'Restablecer ajustes';

  @override
  String get sizeThin => 'Fino';

  @override
  String get sizeMedium => 'Medio';

  @override
  String get sizeThick => 'Grueso';

  @override
  String get sizeExtra => 'Extra';

  @override
  String get sizeSmall => 'Pequeño';

  @override
  String get sizeLarge => 'Grande';

  @override
  String get toolPen => 'Bolígrafo';

  @override
  String get toolPencil => 'Lápiz';

  @override
  String get toolCalligraphy => 'Pluma caligráfica';

  @override
  String get toolBrush => 'Pincel';

  @override
  String get toolMarker => 'Marcador';

  @override
  String get toolSpray => 'Aerosol';

  @override
  String get toolEraser => 'Borrador';

  @override
  String get toolSelect => 'Mover / seleccionar';

  @override
  String get toolLasso => 'Lazo';

  @override
  String get toolFill => 'Rellenar';

  @override
  String get toolText => 'Texto';

  @override
  String selRecognizeFailed(String error) {
    return 'No se pudo reconocer: $error';
  }

  @override
  String get canvasSemantics => 'Lienzo de dibujo';

  @override
  String tbPageOf(int n, int total) {
    return 'Pág. $n de $total';
  }

  @override
  String pgPagesCount(int n) {
    return 'Páginas ($n)';
  }

  @override
  String strokeOptionsOf(String tool) {
    return 'Opciones de $tool';
  }

  @override
  String trashRestoredMsg(String title) {
    return '\"$title\" restaurado';
  }

  @override
  String trashPurgeBody(String title) {
    return 'Se eliminará \"$title\" permanentemente. Esta acción no se puede deshacer.';
  }

  @override
  String trashEmptyBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementos',
      one: '1 elemento',
    );
    return 'Se eliminarán permanentemente $_temp0. Esta acción no se puede deshacer.';
  }

  @override
  String trashSubtitleCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementos',
      one: '1 elemento',
    );
    return '$_temp0 · se borran solos a los 30 días';
  }

  @override
  String get trashEmptyStateBody =>
      'Los cuadernos y notas que elimines se guardarán aquí durante 30 días antes de borrarse definitivamente.';

  @override
  String trashNotebookKind(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notas',
      one: '1 nota',
    );
    return 'Cuaderno · $_temp0';
  }

  @override
  String trashNoteOf(String title) {
    return 'Nota de «$title»';
  }

  @override
  String get trashLeftTomorrow => 'se borra mañana';

  @override
  String trashLeftDays(int n) {
    return 'quedan $n días';
  }

  @override
  String trashInfoLine(String what, String deleted, String left) {
    return '$what · $deleted · $left';
  }

  @override
  String get edLayerLocked => 'Capa bloqueada — desbloquea para editar';

  @override
  String get expTitle => 'Opciones de exportación';

  @override
  String get expLow => 'Baja (1024 px)';

  @override
  String get expMedium => 'Media (2048 px)';

  @override
  String get expHigh => 'Alta (4096 px)';

  @override
  String get expMax => 'Máxima (8192 px)';

  @override
  String get expTransparent => 'Fondo transparente';

  @override
  String get expTransparentHint => 'Sin plantilla ni papel';

  @override
  String get expStrokesOnly => 'Solo trazos';

  @override
  String get expStrokesOnlyHint => 'Sin imágenes ni plantilla';

  @override
  String get expExport => 'Exportar';

  @override
  String get ocrUnsupported => 'OCR solo está disponible en Android e iOS';

  @override
  String get ocrWorking => 'Reconociendo texto…';

  @override
  String get ocrNoText => 'No se reconoció texto en esta página';

  @override
  String get ocrResultTitle => 'Texto reconocido';

  @override
  String get ocrCopied => 'Texto copiado al portapapeles';

  @override
  String get edNotebookTitle => 'Título del cuaderno';

  @override
  String get pdfUnsupported =>
      'Importar PDF por ahora solo está disponible en Android/iOS';

  @override
  String get pdfReadFailed => 'No se pudo leer el PDF';

  @override
  String get verRestoreTitle => 'Restaurar versión';

  @override
  String get verRestored => 'Versión restaurada';

  @override
  String get inkUnsupported =>
      'Reconocer escritura solo está disponible en Android e iOS';

  @override
  String get edDeleteImage => 'Eliminar imagen';

  @override
  String get imgCrop => 'Recortar';

  @override
  String get imgLock => 'Fijar en su sitio';

  @override
  String get imgUnlock => 'Desbloquear';

  @override
  String get imgCropDone => 'Listo';

  @override
  String get imgCropReset => 'Mostrar la imagen entera';

  @override
  String get edExitPresent => 'Salir de presentación';

  @override
  String get edLaserOff => 'Desactivar láser';

  @override
  String get edGoToPage => 'Ir a página';

  @override
  String get edGo => 'Ir';

  @override
  String get edNoStickers => 'No tienes stickers.';

  @override
  String get menuPagePng => 'Página como imagen (PNG)';

  @override
  String get menuPagePdf => 'Página como PDF';

  @override
  String get menuNotePdf => 'Nota completa (PDF)';

  @override
  String get menuStrokesSvg => 'Trazos (SVG)';

  @override
  String get menuPptx => 'Presentación (PowerPoint)';

  @override
  String get menuInklusCopy => 'Copia .inklus';

  @override
  String get menuShareImage => 'Compartir imagen';

  @override
  String get menuSharePdf => 'Compartir PDF';

  @override
  String get menuShareInklus => 'Compartir .inklus';

  @override
  String get menuExportShare => 'Exportar y compartir';

  @override
  String get menuTemplate => 'Plantilla…';

  @override
  String get menuGoToPage => 'Ir a página…';

  @override
  String get menuImportPdf => 'Importar PDF para anotar';

  @override
  String get menuClearPage => 'Limpiar página';

  @override
  String get menuPage => 'Página';

  @override
  String get menuSearchNote => 'Buscar en la nota';

  @override
  String get menuIndexInk => 'Indexar escritura (para buscarla)';

  @override
  String get menuIndexInkUnsupported => 'Indexar escritura (solo Android/iOS)';

  @override
  String get menuOcr => 'Reconocer texto (OCR)';

  @override
  String get menuOcrUnsupported => 'OCR (solo Android/iOS)';

  @override
  String get menuVersions => 'Historial de versiones';

  @override
  String get menuReminder => 'Crear recordatorio';

  @override
  String get menuNightOff => 'Página clara';

  @override
  String get menuNightOn => 'Página oscura';

  @override
  String get menuPresent => 'Modo presentación';

  @override
  String get menuHapticsOn => 'Vibración al escribir: sí';

  @override
  String get menuHapticsOff => 'Vibración al escribir: no';

  @override
  String get menuContinuousScroll => 'Desplazamiento continuo entre hojas';

  @override
  String get menuView => 'Ver';

  @override
  String get menuBackup => 'Exportar respaldo completo';

  @override
  String get menuRestoreBackup => 'Importar .inklus o respaldo';

  @override
  String get menuData => 'Datos';

  @override
  String get menuStats => 'Estadísticas de escritura';

  @override
  String get clearPageBody =>
      'Se borrará todo el contenido de la página. Puedes deshacerlo después.';

  @override
  String get clearPageAction => 'Limpiar';

  @override
  String get pgPrev => 'Página anterior';

  @override
  String get pgNext => 'Página siguiente';

  @override
  String get zoomOut => 'Alejar';

  @override
  String get zoomFit => 'Ajustar a la vista';

  @override
  String get zoomIn => 'Acercar';

  @override
  String get shareTextPage => 'Página de Inklus';

  @override
  String get shareTextNotebook => 'Cuaderno de Inklus';

  @override
  String edInsertImageFailed(String error) {
    return 'No se pudo insertar la imagen: $error';
  }

  @override
  String expSvgFailed(String error) {
    return 'Error al exportar SVG: $error';
  }

  @override
  String ocrFailed(String error) {
    return 'Error al reconocer texto: $error';
  }

  @override
  String expFailed(String error) {
    return 'Error al exportar: $error';
  }

  @override
  String expPreview(String name) {
    return 'Previsualización: $name';
  }

  @override
  String expSaveDialog(String name) {
    return 'Guardar $name';
  }

  @override
  String expDone(String path) {
    return 'Exportado: $path';
  }

  @override
  String expSaveFailed(String error) {
    return 'No se pudo guardar el archivo: $error';
  }

  @override
  String shareFailed(String error) {
    return 'Error al compartir: $error';
  }

  @override
  String pdfImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas',
      one: '1 página',
    );
    return 'PDF importado: $_temp0 para anotar';
  }

  @override
  String pdfImportFailed(String error) {
    return 'Error al importar PDF: $error';
  }

  @override
  String verRestoreBody(String date) {
    return 'La nota volverá a como estaba el $date.\n\nEl estado actual se guarda antes como una versión local, así que puedes deshacer la restauración desde este mismo historial.';
  }

  @override
  String verRestoreFailed(String error) {
    return 'No se pudo restaurar la versión: $error';
  }

  @override
  String pptxFailed(String error) {
    return 'Error al exportar PowerPoint: $error';
  }

  @override
  String reminderCreated(String date, String time) {
    return 'Recordatorio creado para $date a las $time';
  }

  @override
  String inkIndexed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas',
      one: '1 página',
    );
    return 'Escritura indexada en $_temp0: ya puedes buscarla';
  }

  @override
  String inkFailed(String error) {
    return 'No se pudo reconocer la escritura: $error';
  }

  @override
  String backupFailed(String error) {
    return 'Error al exportar respaldo: $error';
  }

  @override
  String importDoneOpen(String message) {
    return '$message. Ábrelo desde la biblioteca.';
  }

  @override
  String noteHasPages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas',
      one: '1 página',
    );
    return 'La nota tiene $_temp0';
  }

  @override
  String stickerInsertFailed(String error) {
    return 'No se pudo insertar el sticker: $error';
  }

  @override
  String get remNoNotebooks => 'No hay cuadernos para vincular';

  @override
  String get remPickNotebook => 'Seleccionar cuaderno';

  @override
  String get remPickHint => 'El recordatorio abrirá este cuaderno';

  @override
  String get remCreated => 'Recordatorio creado';

  @override
  String get remMessageTitle => 'Mensaje del recordatorio';

  @override
  String get remMessageHint => 'Ej: Revisar apuntes de clase';

  @override
  String get remNoMessage => 'Sin mensaje';

  @override
  String get remTitle => 'Recordatorios';

  @override
  String get remSubtitle => 'Avisos vinculados a tus cuadernos';

  @override
  String get remEmptyTitle => 'Sin recordatorios';

  @override
  String get remPending => 'Pendientes';

  @override
  String get remDone => 'Completados';

  @override
  String get statsTitle => 'Estadísticas';

  @override
  String get statsSubtitle => 'Tu actividad de escritura en este dispositivo';

  @override
  String get statsEmptyTitle => 'Sin datos todavía';

  @override
  String get statsStrokes => 'Trazos';

  @override
  String get statsMinutes => 'Minutos';

  @override
  String get statsActiveDays => 'Días activos';

  @override
  String get statsStreaks => 'Rachas';

  @override
  String get statsCurrentStreak => 'Racha actual';

  @override
  String get statsRecord => 'Récord';

  @override
  String get statsActivity => 'Actividad — últimos 30 días';

  @override
  String get statsDaysWithPages => 'Días con páginas nuevas';

  @override
  String get smartTitle => 'Carpetas inteligentes';

  @override
  String get smartSubtitle => 'Organiza tus cuadernos automáticamente';

  @override
  String get smartByColor => 'Por color';

  @override
  String get smartByTag => 'Por etiqueta';

  @override
  String get onbSkip => 'Saltar';

  @override
  String get onbStart => 'Empezar';

  @override
  String get onb1Title => 'Escribe con tu lápiz';

  @override
  String get onb2Title => 'Muévete con los dedos';

  @override
  String get onb3Title => 'Herramientas arriba';

  @override
  String get onb4Title => 'Tus notas son tuyas';

  @override
  String get layerAdd => 'Añadir capa';

  @override
  String get layerRename => 'Renombrar capa';

  @override
  String get verSubtitle => 'Al restaurar, el estado actual se guarda antes';

  @override
  String get verOnDevice => 'En este dispositivo';

  @override
  String get verNoLocal => 'Aún no hay copias locales de esta nota.';

  @override
  String get smartThisWeek => 'Esta semana';

  @override
  String get smartNoTags => 'Sin etiquetas';

  @override
  String get smartOther => 'Otro';

  @override
  String get colorNone => 'Sin color';

  @override
  String get colorBlue => 'Azul';

  @override
  String get colorGreen => 'Verde';

  @override
  String get colorRed => 'Rojo';

  @override
  String get colorOrange => 'Naranja';

  @override
  String get colorPurple => 'Morado';

  @override
  String get colorPink => 'Rosa';

  @override
  String get colorTurquoise => 'Turquesa';

  @override
  String get colorGray => 'Gris';

  @override
  String get onb1Body =>
      'Apoya la mano sin miedo: Inklus reconoce el lápiz y descarta la palma. La goma del lápiz o el botón lateral borran.';

  @override
  String get onb2Body =>
      'Con el lápiz, un dedo desplaza la página y dos dedos acercan o alejan. Puedes volver a dibujar con el dedo desde la barra.';

  @override
  String get onb3Body =>
      'Toca una herramienta para usarla y tócala otra vez para ver sus opciones: grosor, color, borrador parcial, figuras…';

  @override
  String get onb4Body =>
      'Todo se guarda en este dispositivo, sin cuentas ni anuncios. Puedes exportar un respaldo completo cuando quieras.';

  @override
  String get remEmptyBody =>
      'Crea recordatorios vinculados a tus cuadernos para no olvidar nada.';

  @override
  String get statsEmptyBody =>
      'Empieza a escribir en tus cuadernos y tus estadísticas aparecerán aquí.';

  @override
  String get remOverdue => ' · vencido';

  @override
  String statsDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count días',
      one: '1 día',
    );
    return '$_temp0';
  }

  @override
  String statsDayTooltip(String date, int strokes, int pages) {
    return '$date: $strokes trazos, $pages páginas';
  }

  @override
  String get searchInNote => 'Buscar en esta nota';

  @override
  String get searchInAll => 'Buscar en todas las notas';

  @override
  String get searchPrompt => 'Escribe para buscar';

  @override
  String searchMatches(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count coincidencias',
      one: '1 coincidencia',
    );
    return '$_temp0';
  }

  @override
  String get searchInfo =>
      'Incluye cajas de texto y la escritura a mano ya reconocida (menú Nota → Indexar escritura).';

  @override
  String get searchTitleMatch => 'Título';

  @override
  String get pgDuplicate => 'Duplicar página';

  @override
  String get pgDelete => 'Eliminar página';

  @override
  String colorSemantics(String hex) {
    return 'Color #$hex';
  }

  @override
  String get errNotInklus =>
      'El archivo no es un cuaderno .inklus ni un respaldo de Inklus.';

  @override
  String get errNotInklusFile => 'No es un cuaderno .inklus válido';

  @override
  String get errNotInklusV2 => 'No es un cuaderno .inklus v2 válido';

  @override
  String get errOcrUnsupported => 'OCR solo está disponible en Android e iOS.';

  @override
  String get noticeStylus =>
      'Lápiz detectado: ahora el dedo desplaza la página (actívalo en la barra si quieres dibujar con el dedo)';

  @override
  String get noticePageDeleted => 'Página eliminada';

  @override
  String importBackupRestored(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cuadernos',
      one: '1 cuaderno',
    );
    return 'Respaldo restaurado: $_temp0';
  }

  @override
  String importNotebookDone(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notas',
      one: '1 nota',
    );
    return 'Cuaderno \"$title\" importado ($_temp0)';
  }

  @override
  String importNotebookSimple(String title) {
    return 'Cuaderno \"$title\" importado';
  }

  @override
  String get coverSimple => 'Degradado';

  @override
  String get coverClassic => 'Clásico';

  @override
  String get coverAurora => 'Aurora';

  @override
  String get coverWaves => 'Olas';

  @override
  String get geoTools => 'Herramientas geométricas';

  @override
  String get geoPoint => 'Punto';

  @override
  String get geoLine => 'Recta';

  @override
  String get geoCircle => 'Círculo';

  @override
  String get geoPolygon => 'Polígono regular';

  @override
  String get geoParallel => 'Paralela';

  @override
  String get geoIntersection => 'Intersección';

  @override
  String get geoRename => 'Renombrar';

  @override
  String get geoPlacePoint => 'Coloca un punto';

  @override
  String get geoSelectLine => 'Selecciona una recta';

  @override
  String get geoThrough => 'Coloca el punto de paso';

  @override
  String get geoSelectCurve => 'Toca un cruce o selecciona dos objetos';

  @override
  String get geoCrossing => 'Selecciona la segunda recta, segmento o círculo';

  @override
  String get geoCenter => 'Coloca el centro';

  @override
  String get geoCircumference =>
      'Coloca un punto en la circunferencia o fija un radio';

  @override
  String get geoVertexOne => 'Coloca el primer vértice';

  @override
  String get geoVertexTwo => 'Coloca el segundo vértice';

  @override
  String get geoName => 'Renombrar objeto';

  @override
  String get geoUndefined => 'No hay una intersección definida aquí.';

  @override
  String get geoSides => 'Lados del polígono';

  @override
  String get geoDone => 'Volver a escribir';

  @override
  String get geometryNotation => 'Notación geométrica';

  @override
  String get coverGeometric => 'Geométrico';

  @override
  String get coverSun => 'Sol';

  @override
  String get coverDots => 'Puntos';

  @override
  String get coverLines => 'Rayas';

  @override
  String get untitled => 'Sin título';

  @override
  String get defaultNotebookTitle => 'Mi cuaderno';

  @override
  String get createFromFile => 'O empieza desde un archivo';

  @override
  String get createFromFileHint =>
      'Sube un PDF o fotos y escribe encima de cada página.';

  @override
  String get createFromPdf => 'Desde un PDF';

  @override
  String get createFromImages => 'Desde imágenes';

  @override
  String get createFromFileRemove => 'Quitar archivo';

  @override
  String createFromFilePages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas',
      one: '1 página',
    );
    return '$_temp0';
  }

  @override
  String get menuTwoFingerUndo =>
      'Deshacer con toque de dos dedos, rehacer con tres';

  @override
  String get menuStrictPalm => 'Ignorar el dedo con el lápiz cerca';

  @override
  String get popEraserAutoRevert =>
      'Volver a la herramienta anterior al borrar';

  @override
  String get saveFailed =>
      'No se pudo guardar la nota. Libera espacio: se reintentará solo.';

  @override
  String get tplHalfLetter => 'Media carta';

  @override
  String get strokeCurve => 'Sensibilidad del lápiz';

  @override
  String get strokeCurveDesc =>
      'Izquierda: hay que apretar más · Derecha: más tinta con poca presión';

  @override
  String get toolTape => 'Cinta para estudiar';

  @override
  String get tapeHint =>
      'Cubre una respuesta con la cinta; tócala para destaparla o taparla';

  @override
  String get pgRename => 'Poner título';

  @override
  String get pgIndex => 'Índice';

  @override
  String get pgIndexEmpty => 'Marca páginas o ponles título para verlas aquí';

  @override
  String get selLink => 'Enlazar a página';

  @override
  String selLinkTitle(int count) {
    return '¿A qué página lleva? (1–$count)';
  }

  @override
  String get selLinkHint =>
      'Déjalo vacío para quitar el enlace. Tócalo con el dedo para saltar.';

  @override
  String get audioRecord => 'Grabar audio';

  @override
  String get audioStop => 'Detener grabación';

  @override
  String get audioTitle => 'Grabaciones';

  @override
  String get audioHint =>
      'Al reproducir, la escritura aparece al ritmo del audio; toca un trazo con el dedo para oír ese momento';

  @override
  String get audioRecordNew => 'Nueva grabación';

  @override
  String audioItem(int n) {
    return 'Grabación $n';
  }

  @override
  String get audioDeleteTitle => '¿Eliminar la grabación?';

  @override
  String get audioDeleteBody =>
      'Se borrará el audio. La escritura se queda tal cual.';

  @override
  String get audioPlay => 'Reproducir';

  @override
  String get audioPause => 'Pausa';

  @override
  String get errMicPermission =>
      'Inklus necesita permiso para usar el micrófono';

  @override
  String get cardCreate => 'Tarjeta de estudio';

  @override
  String get cardSetBack => 'Usar como respuesta';

  @override
  String get cardAskBack =>
      'Lo seleccionado es la pregunta. ¿La respuesta está en otra zona?';

  @override
  String get cardNoBack => 'No, guardar así';

  @override
  String get cardPickBack => 'Elegir respuesta';

  @override
  String get cardPickBackHint =>
      'Selecciona la respuesta con el lazo y pulsa «Usar como respuesta»';

  @override
  String get cardCreated => 'Tarjeta creada: repásala en ⋮ → Nota → Estudiar';

  @override
  String menuStudy(int n) {
    return 'Estudiar tarjetas ($n pendientes)';
  }

  @override
  String get studyTitle => 'Estudiar';

  @override
  String studyProgress(int done, int left) {
    return '$done repasadas · $left por repasar';
  }

  @override
  String get studyShow => 'Mostrar respuesta';

  @override
  String get studyAgain => 'Otra vez';

  @override
  String get studyGood => 'Bien';

  @override
  String get studyEasy => 'Fácil';

  @override
  String get studyDelete => 'Eliminar tarjeta';

  @override
  String get studyDeleteTitle => '¿Eliminar la tarjeta?';

  @override
  String get studyDeleteBody =>
      'La página no cambia; solo se quita la tarjeta.';

  @override
  String get studyDoneTitle => '¡Al día!';

  @override
  String get studyDoneBody =>
      'No hay tarjetas pendientes por ahora. Vuelve más tarde.';

  @override
  String get studyNoCards =>
      'Selecciona algo con el lazo y pulsa «Tarjeta de estudio» para crear la primera.';

  @override
  String updateAvailable(String version) {
    return 'Inklus $version disponible';
  }

  @override
  String get updateDownload => 'Descargar';

  @override
  String get updateBody =>
      'Se descargará el instalador desde GitHub. Se instala encima de la versión actual sin perder tus notas.';

  @override
  String updateNone(String version) {
    return 'Tienes la última versión ($version)';
  }

  @override
  String get updateAutoTitle => 'Avisar de nuevas versiones';

  @override
  String get updateAutoSubtitle =>
      'Una vez al día consulta GitHub (solo la versión publicada; no se envían datos)';

  @override
  String get updateCheckNow => 'Buscar actualizaciones ahora';

  @override
  String get tabOpen => 'Abrir en pestaña';

  @override
  String get tabClose => 'Cerrar pestaña';

  @override
  String tabLimit(int n) {
    return 'Como máximo $n pestañas: cierra alguna primero';
  }

  @override
  String get createTplHex => 'Hexágonos';

  @override
  String get pagePattern => 'Patrón';

  @override
  String get pageExtent => 'Tamaño de página';

  @override
  String get pageLayouts => 'Hojas prediseñadas';

  @override
  String get extentSheet => 'Hoja única';

  @override
  String get extentSheetHint =>
      'Una hoja A4. Añade más páginas cuando las necesites.';

  @override
  String get extentTall => 'Página larga';

  @override
  String get extentTallHint =>
      'Tan ancha como un A4. Crece hacia abajo al escribir.';

  @override
  String get extentWide => 'Página ancha';

  @override
  String get extentWideHint =>
      'Tan alta como un A4. Crece hacia la derecha al escribir.';

  @override
  String get extentInfinite => 'Infinita';

  @override
  String get extentInfiniteHint => 'Sin bordes en ninguna dirección.';

  @override
  String get extentFixedHint =>
      'Esta hoja tiene su propio diseño, así que siempre es una hoja única.';

  @override
  String get captureFunctionHint => 'Rodea con el lápiz una función escrita';

  @override
  String get captureGeometryHint => 'Rodea con el lápiz un boceto';

  @override
  String get captureNothing => 'No hay nada escrito dentro del lazo';

  @override
  String get fnAddFromInk => 'Desde escritura';

  @override
  String get fnGraphFull => 'En esta gráfica no cabe otra función';

  @override
  String get fnLockGraph => 'Bloquear vista';

  @override
  String get fnUnlockGraph => 'Desbloquear vista';

  @override
  String get fnLockParam => 'Bloquear valor';

  @override
  String get fnUnlockParam => 'Desbloquear valor';

  @override
  String get fnAxesDragHint =>
      'Arrastra una letra a un eje o toca un eje. Las demás son deslizadores.';
}
