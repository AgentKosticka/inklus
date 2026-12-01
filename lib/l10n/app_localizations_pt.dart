// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Portuguese (`pt`).
class AppLocalizationsPt extends AppLocalizations {
  AppLocalizationsPt([String locale = 'pt']) : super(locale);

  @override
  String get mdlTitle => 'Reconhecimento de escrita';

  @override
  String get mdlIntro =>
      'O Inklus lê a escrita no seu dispositivo. Começaram duas transferências; pode cancelar qualquer uma.';

  @override
  String get mdlHandwriting => 'Escrita como texto';

  @override
  String get mdlHandwritingSource => 'Cerca de 20 MB, da Google';

  @override
  String get mdlHandwritingLose =>
      'Sem ele, a escrita não pode ser convertida em texto nem pesquisada, e os nomes e medidas escritos num esboço não são lidos.';

  @override
  String get mdlMath => 'Fórmulas escritas';

  @override
  String get mdlMathSource => '32 MB, da página do Inklus no GitHub';

  @override
  String get mdlMathLose =>
      'Sem ele, frações, raízes, limites e outras fórmulas escritas são lidos por um método mais simples que comete mais erros.';

  @override
  String get mdlCancel => 'Cancelar transferência';

  @override
  String get mdlRemove => 'Remover';

  @override
  String get mdlDownload => 'Transferir';

  @override
  String get mdlDownloading => 'A transferir…';

  @override
  String get mdlReady => 'Pronto';

  @override
  String get mdlFailed =>
      'A transferência não terminou. Verifique a ligação e tente novamente.';

  @override
  String get mdlDeclined => 'Não transferido';

  @override
  String get selCheckSteps => 'Verificar passos';

  @override
  String get chkTitle => 'Verificação de passos';

  @override
  String get chkHint =>
      'Cada linha é comparada com a anterior. Se uma linha foi mal lida, corrija-a aqui.';

  @override
  String get chkStart => 'Ponto de partida';

  @override
  String get chkFollows => 'Segue da linha anterior';

  @override
  String get chkDiffers => 'Não é igual à linha anterior';

  @override
  String get chkLoses => 'Perde uma solução da linha anterior';

  @override
  String get chkGains => 'Tem uma solução que a linha anterior não tem';

  @override
  String get chkUnread => 'Não foi possível ler como fórmula';

  @override
  String get chkUnknown => 'Não foi possível verificar';

  @override
  String get chkNothing => 'Não foi possível ler nada da seleção.';

  @override
  String get zoomLock => 'Bloquear zoom';

  @override
  String get zoomUnlock => 'Desbloquear zoom';

  @override
  String get tplLongPage => 'Página longa (largura A4)';

  @override
  String get tplLongPageHint => 'Cresce para baixo quando chega ao fim';

  @override
  String get fnAxisVariables => 'Nos eixos (o resto são controlos)';

  @override
  String get fnCursorLeft => 'Cursor para a esquerda';

  @override
  String get fnCursorRight => 'Cursor para a direita';

  @override
  String get fnEditGraph => 'Editar gráfico';

  @override
  String get fnTabFunctions => 'Funções';

  @override
  String get fnTabAxes => 'Eixos e estilo';

  @override
  String get fnDerivative => 'Mostrar derivada';

  @override
  String get fnArea => 'Sombrear área (integral)';

  @override
  String get fnAreaFrom => 'de';

  @override
  String get fnAreaTo => 'até';

  @override
  String get fnParameters => 'Parâmetros';

  @override
  String get fnParamRange => 'Intervalo do controlo';

  @override
  String get fnParamMin => 'Mínimo';

  @override
  String get fnParamMax => 'Máximo';

  @override
  String get fnAxisNames => 'Nomes dos eixos';

  @override
  String get fnXName => 'Eixo horizontal';

  @override
  String get fnYName => 'Eixo vertical';

  @override
  String get fnAutomatic => 'automático';

  @override
  String get fnPoints => 'Marcar zeros, extremos e interseções';

  @override
  String get fnHoles => 'Marcar lacunas (pontos vazios)';

  @override
  String get fnBackground => 'Fundo';

  @override
  String get fnNoBackground => 'Nenhum';

  @override
  String get fnFit => 'Ajustar curvas';

  @override
  String get fnEqualScale => 'Mesma escala';

  @override
  String get fnResetView => 'Repor';

  @override
  String get fnThreeD => 'Vista 3D (duas entradas)';

  @override
  String get fnZMin => 'z de';

  @override
  String get fnZMax => 'z até';

  @override
  String get fnOptions => 'Opções desta função';

  @override
  String get geoShowSides => 'Mostrar comprimentos dos lados';

  @override
  String get geoHideSides => 'Ocultar comprimentos dos lados';

  @override
  String get ctxSelectAll => 'Selecionar tudo';

  @override
  String get ctxOptions => 'Opções';

  @override
  String get fnTools => 'Funções';

  @override
  String get fnEdit => 'Selecionar e mover';

  @override
  String get fnNewGraph => 'Novo gráfico';

  @override
  String get fnCreateHint =>
      'Arraste uma caixa para o gráfico ou toque para colocar um';

  @override
  String get fnEditHint =>
      'Toque para selecionar, arraste para mover, mantenha para opções. Dois dedos num objeto selecionado redimensionam e rodam; dois dedos dentro de um gráfico movem a sua vista.';

  @override
  String get fnEditFunctions => 'Editar funções';

  @override
  String get fnWindow => 'Eixos e intervalo';

  @override
  String get fnAxisStyle => 'Estilo dos eixos';

  @override
  String get fnCurveStyle => 'Estilo da curva';

  @override
  String get fnAddFunction => 'Adicionar função';

  @override
  String get fnRemoveFunction => 'Remover função';

  @override
  String get fnExpressionHint => 'p. ex. y = 2x, f(x) = a sen(x), y < x^2';

  @override
  String get fnInvalid => 'Não é possível ler esta função';

  @override
  String get fnSyntaxHelp =>
      'Escreva f(x) = …, y = …, x = 2 ou uma desigualdade como y ≤ x^2. As outras letras tornam-se controlos deslizantes. Pode usar + - * / ^, |x|, sqrt, root(n, x), sen, cos, tan, ln, log_2(x), exp, Re, Im, f\'(x), d/dx, int(f, a, b), lim(f, x->a), sum(k, 1, n, f), pi, e e i.';

  @override
  String get fnXMin => 'x de';

  @override
  String get fnXMax => 'x até';

  @override
  String get fnYMin => 'y de';

  @override
  String get fnYMax => 'y até';

  @override
  String get fnRangeInvalid =>
      'Cada intervalo deve ir de um número menor para um maior.';

  @override
  String get fnGrid => 'Grelha';

  @override
  String get fnNumbers => 'Números nos eixos';

  @override
  String get fnLegend => 'Nomes das funções';

  @override
  String get fnFromInk => 'Para gráfico de função';

  @override
  String get fnReadTitle => 'É esta a sua função?';

  @override
  String get fnReadBody =>
      'Isto foi o que se leu da sua escrita. Verifique e corrija antes de desenhar.';

  @override
  String get fnReadUnsure => 'Esta leitura é incerta. Verifique com atenção.';

  @override
  String get fnReadNothing =>
      'Não foi possível ler nada da seleção. Escreva a função.';

  @override
  String get fnReadOthers => 'Outras leituras';

  @override
  String get fnPlot => 'Desenhar';

  @override
  String get geoShowLength => 'Mostrar comprimento';

  @override
  String get geoHideLength => 'Ocultar comprimento';

  @override
  String get geoShowRadius => 'Mostrar raio';

  @override
  String get geoHideRadius => 'Ocultar raio';

  @override
  String get sketchFillTitle => 'Complete o triângulo';

  @override
  String get sketchFillHint =>
      'Toque em um lado ou em um vértice para informar o comprimento ou o ângulo.';

  @override
  String get sketchFillClear => 'Deixe vazio para remover o valor.';

  @override
  String get sketchFillMore =>
      'Estas medidas ainda não determinam a forma. Adicione mais ou use o esboço para o restante.';

  @override
  String get sketchFillReady => 'Estas medidas determinam o triângulo.';

  @override
  String get sketchFillBuild => 'Construir';

  @override
  String get geoColorCustom => 'Cor personalizada';

  @override
  String get geoColorPin => 'Fixar cor';

  @override
  String get geoColorUnpin => 'Desafixar cor';

  @override
  String get geoColorChange => 'Alterar cor';

  @override
  String get paletteToolbarColors => 'Cores da barra';

  @override
  String get paletteMoveEarlier => 'Mover para antes';

  @override
  String get paletteMoveLater => 'Mover para depois';

  @override
  String get geoColorHint =>
      'Mantenha pressionada uma cor da barra para editá-la. Faça o mesmo com outra cor para fixá-la, editá-la ou movê-la.';

  @override
  String get geoPinnedTools => 'Na barra de geometria';

  @override
  String get geoEllipse => 'Elipse';

  @override
  String get geoPinHint =>
      'Mantenha pressionada qualquer ferramenta para adicioná-la à barra de geometria ou removê-la.';

  @override
  String get geoRotate => 'Rotação em torno de um ponto';

  @override
  String get geoDilate => 'Homotetia';

  @override
  String get geoTranslate => 'Translação por um vetor';

  @override
  String get geoCompass => 'Compasso';

  @override
  String get geoArc => 'Arco de circunferência';

  @override
  String get geoArc3 => 'Arco por três pontos';

  @override
  String get geoVector => 'Vetor';

  @override
  String get geoPolygonFree => 'Polígono';

  @override
  String get geoPolyline => 'Linha poligonal';

  @override
  String get geoFactor => 'Fator';

  @override
  String get geoChainClose =>
      'Toque no próximo ponto; toque no primeiro para fechar';

  @override
  String get geoChainEnd =>
      'Toque no próximo ponto; toque de novo no último para terminar';

  @override
  String get geoPickMirror =>
      'Selecione o espelho: um ponto, uma reta ou uma circunferência';

  @override
  String get geoAdvanced => 'Mais ferramentas';

  @override
  String get geoMidpoint => 'Ponto médio';

  @override
  String get geoPerpendicular => 'Reta perpendicular';

  @override
  String get geoBisector => 'Mediatriz';

  @override
  String get geoAngleBisector => 'Bissetriz';

  @override
  String get geoTangent => 'Tangentes';

  @override
  String get geoRay => 'Semirreta';

  @override
  String get geoSegmentLength => 'Segmento com comprimento dado';

  @override
  String get geoCircle3 => 'Circunferência por três pontos';

  @override
  String get geoSemicircle => 'Semicircunferência';

  @override
  String get geoAngle => 'Ângulo';

  @override
  String get geoAngleSize => 'Ângulo com amplitude dada';

  @override
  String get geoReflect => 'Reflexão';

  @override
  String get geoLength => 'Comprimento';

  @override
  String get geoPickPoint => 'Toque ou coloque um ponto';

  @override
  String get geoPickCircle => 'Selecione uma circunferência';

  @override
  String get geoNoTangent =>
      'O ponto está dentro da circunferência: não há tangente.';

  @override
  String get selToGeometry => 'Para geometria';

  @override
  String get selToInk => 'Para tinta';

  @override
  String get sketchNoShape => 'Nenhuma figura encontrada na seleção.';

  @override
  String get sketchGuess => 'Usar meu esboço';

  @override
  String get sketchImpossible => 'Não existe triângulo com essas medidas.';

  @override
  String get geoEdit => 'Selecionar e mover';

  @override
  String get geoLockShape => 'Bloquear proporções';

  @override
  String get geoUnlockShape => 'Desbloquear proporções';

  @override
  String get geoEditHint =>
      'Arraste um ponto, uma linha ou um círculo para movê-lo. Toque em um objeto para ver as opções.';

  @override
  String get geoRadius => 'Raio';

  @override
  String get geoKeepTool => 'Manter a ferramenta';

  @override
  String get geoKeepToolHint =>
      'Se desativado, a caneta volta após cada objeto';

  @override
  String get geoStyle => 'Estilo geométrico';

  @override
  String get geoSolid => 'Contínua';

  @override
  String get geoDotted => 'Pontilhada';

  @override
  String get geoDashed => 'Tracejada';

  @override
  String get geoSegment => 'Segmento';

  @override
  String get geoKeepNames => 'Manter os nomes dos pontos';

  @override
  String get geoNewNames => 'Atribuir novos nomes aos pontos';

  @override
  String get commonCancel => 'Cancelar';

  @override
  String get commonOk => 'OK';

  @override
  String get commonRestore => 'Restaurar';

  @override
  String get commonShare => 'Compartilhar';

  @override
  String commonError(String error) {
    return 'Erro: $error';
  }

  @override
  String get settingsTitle => 'Configurações';

  @override
  String settingsSubtitle(String version) {
    return 'Inklus $version · suas notas ficam neste dispositivo';
  }

  @override
  String get settingsSectionAppearance => 'Aparência';

  @override
  String get settingsSectionFiles => 'Backups e arquivos';

  @override
  String get settingsSectionTools => 'Ferramentas';

  @override
  String get settingsSectionAbout => 'Sobre';

  @override
  String get settingsImportTitle => 'Importar .inklus ou backup';

  @override
  String get settingsImportSubtitle =>
      'Um caderno (.inklus) ou um backup completo (.zip); detectado automaticamente';

  @override
  String get settingsExportTitle => 'Exportar backup completo';

  @override
  String get settingsExportSubtitle =>
      'Todos os cadernos, imagens e lixeira em um único .zip';

  @override
  String get settingsAutosaveTitle => 'Salvamento automático';

  @override
  String get settingsAutosaveSubtitle =>
      'Cada alteração é salva na hora neste dispositivo. Uma versão é guardada cada vez que você abre e fecha uma nota (menu ⋮ → Histórico de versões).';

  @override
  String get settingsStatsTitle => 'Estatísticas de escrita';

  @override
  String get settingsStatsSubtitle => 'Traços, páginas, sequências e atividade';

  @override
  String get settingsRemindersTitle => 'Lembretes';

  @override
  String get settingsRemindersSubtitle => 'Avisos ligados aos seus cadernos';

  @override
  String get settingsTrashTitle => 'Lixeira';

  @override
  String get settingsTrashSubtitle => 'Recupere cadernos e notas excluídos';

  @override
  String get settingsAppTagline => 'Escrita à mão para tablets com caneta';

  @override
  String get settingsFreeTitle => 'Livre e aberto';

  @override
  String get settingsFreeSubtitle =>
      'Código aberto (GPL-3.0). Sem recursos pagos, sem anúncios e sem análises.';

  @override
  String get settingsPrivacyTitle => 'Política de privacidade';

  @override
  String get settingsPrivacySubtitle =>
      'Quais dados o app trata e para onde vão';

  @override
  String get settingsSourceTitle => 'Código-fonte';

  @override
  String get settingsSourceSubtitle =>
      'Relate um bug ou sugira melhorias no GitHub';

  @override
  String get settingsErrorLogTitle => 'Registro de erros';

  @override
  String get settingsErrorLogSubtitle =>
      'Fica só neste dispositivo; você pode compartilhá-lo para ajudar a corrigir um bug';

  @override
  String get settingsErrorLogEmpty => 'Nenhum erro registrado';

  @override
  String settingsErrorLogCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count erros registrados',
      one: '1 erro registrado',
    );
    return '$_temp0';
  }

  @override
  String get settingsErrorLogShareSubtitle =>
      'Por e-mail ou em uma issue do GitHub';

  @override
  String get settingsErrorLogClear => 'Limpar registro';

  @override
  String get settingsErrorLogCleared => 'Registro limpo';

  @override
  String settingsErrorLogSubject(String version) {
    return 'Registro de erros do Inklus $version';
  }

  @override
  String settingsOpenFailed(String url) {
    return 'Não foi possível abrir $url';
  }

  @override
  String get settingsTheme => 'Tema';

  @override
  String get settingsLowPowerTitle => 'Modo economia';

  @override
  String get settingsLowPowerSubtitle =>
      'Usa menos memória em tablets e celulares modestos: imagens mais leves. Vale ao abrir a próxima nota.';

  @override
  String get settingsThemeLight => 'Claro';

  @override
  String get settingsThemeDark => 'Escuro';

  @override
  String get settingsThemeSystem => 'Sistema';

  @override
  String get backupSaveTitle => 'Salvar backup do Inklus';

  @override
  String get backupSaved => 'Backup salvo';

  @override
  String get textEditHint => 'Escreva aqui…';

  @override
  String get textEditMove => 'Mover caixa';

  @override
  String get textEditWidth => 'Largura da caixa';

  @override
  String get textEditSmaller => 'Menor';

  @override
  String get textEditLarger => 'Maior';

  @override
  String get textEditBold => 'Negrito';

  @override
  String get textEditItalic => 'Itálico';

  @override
  String get textEditUnderline => 'Sublinhado';

  @override
  String get textEditStrike => 'Tachado';

  @override
  String get textEditColor => 'Cor do texto';

  @override
  String get textEditHighlight => 'Realce';

  @override
  String get textEditAlign => 'Alinhamento';

  @override
  String get textEditSpacing => 'Espaçamento entre linhas';

  @override
  String get textEditLinkActive => 'Link para página (ativo)';

  @override
  String get textEditLink => 'Link para página';

  @override
  String get textEditDelete => 'Excluir caixa';

  @override
  String get textEditDone => 'Concluído';

  @override
  String get textEditWholeBox => 'Caixa inteira';

  @override
  String get textEditNoHighlight => 'Sem realce';

  @override
  String get textEditUnlink => 'Remover link';

  @override
  String commonPageN(int n) {
    return 'Página $n';
  }

  @override
  String get tplTemplates => 'Modelos';

  @override
  String get createTplBlank => 'Em branco';

  @override
  String get createTplRuled => 'Pautado';

  @override
  String get createTplGrid => 'Quadriculado';

  @override
  String get createTplDots => 'Pontilhado';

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
  String get createTplMonthly => 'Mês';

  @override
  String get createTplTodo => 'Tarefas';

  @override
  String get createTplStoryboard => 'Storyboard';

  @override
  String get createTplMillimeter => 'Milimetrado';

  @override
  String get createTplSheet => 'Folha A4';

  @override
  String get createTitle => 'Novo caderno';

  @override
  String get createName => 'Nome';

  @override
  String get createNameHint => 'Meu caderno';

  @override
  String get createCover => 'Capa';

  @override
  String get createDesign => 'Design';

  @override
  String get createYourImage => 'Sua imagem';

  @override
  String get createChangeImage => 'Trocar imagem';

  @override
  String get createColor => 'Cor';

  @override
  String get createNext => 'Próximo';

  @override
  String get createStep2 => 'Passo 2: escolha um modelo';

  @override
  String get createBackToStep1 => 'Voltar ao passo 1';

  @override
  String get createTemplate => 'Modelo';

  @override
  String get createMoreTemplates => 'Mostrar mais modelos';

  @override
  String get createFewer => 'Mostrar menos';

  @override
  String get createInfinite => 'Tela infinita';

  @override
  String get createInfiniteOn => 'A tela cresce conforme você escreve';

  @override
  String get createInfiniteOff => 'Folha de tamanho fixo (A4)';

  @override
  String get createAction => 'Criar caderno';

  @override
  String createDefaultName(int n) {
    return 'Caderno $n';
  }

  @override
  String createCoverSemantics(String name) {
    return 'Capa $name';
  }

  @override
  String get libRenameTitle => 'Renomear caderno';

  @override
  String get libDeleteTitle => 'Excluir caderno';

  @override
  String get libDelete => 'Excluir';

  @override
  String get libCoverColor => 'Cor da capa';

  @override
  String get commonSave => 'Salvar';

  @override
  String get libSortTitle => 'Ordenar cadernos';

  @override
  String get libSortNewestFirst => 'Mais recentes primeiro';

  @override
  String get libSortOldestFirst => 'Mais antigos primeiro';

  @override
  String get libSortTitleAZ => 'Título A → Z';

  @override
  String get libSortTitleZA => 'Título Z → A';

  @override
  String get libNavAll => 'Todos';

  @override
  String get libNavRecent => 'Recentes';

  @override
  String get libNavFavorites => 'Favoritos';

  @override
  String get libNavFolders => 'Pastas';

  @override
  String get libImport => 'Importar .inklus';

  @override
  String get libTrash => 'Lixeira';

  @override
  String get libLightMode => 'Modo claro';

  @override
  String get libDarkMode => 'Modo escuro';

  @override
  String get libMoreOptions => 'Mais opções';

  @override
  String get libMyNotebooks => 'Meus cadernos';

  @override
  String get libClearFilter => 'Limpar filtro';

  @override
  String get libSearchHint => 'Buscar por nome ou etiqueta';

  @override
  String get libSearchInNotes =>
      'Buscar dentro das notas (texto e escrita à mão)';

  @override
  String get libSearchContent => 'No conteúdo';

  @override
  String get libSortNewest => 'Mais recentes';

  @override
  String get libSortOldest => 'Mais antigos';

  @override
  String get libSortNameAZ => 'Nome A–Z';

  @override
  String get libSortNameZA => 'Nome Z–A';

  @override
  String get libGrid => 'Grade';

  @override
  String get libList => 'Lista';

  @override
  String get libNoResults => 'Nenhum caderno encontrado';

  @override
  String get libEmptyTitle => 'Comece a escrever';

  @override
  String get libNoResultsHint => 'Tente outro nome ou etiqueta.';

  @override
  String get libUnfavorite => 'Remover dos favoritos';

  @override
  String get libFavorite => 'Adicionar aos favoritos';

  @override
  String get libRename => 'Renomear';

  @override
  String get libDuplicate => 'Duplicar';

  @override
  String get libCoverAndColor => 'Capa e cor';

  @override
  String get libTags => 'Etiquetas';

  @override
  String get libMoveToTrash => 'Mover para a lixeira';

  @override
  String get libNotebookOptions => 'Opções do caderno';

  @override
  String libDeleteBody(String title) {
    return '\"$title\" será movido para a lixeira. Você pode restaurá-lo de lá.';
  }

  @override
  String libImportError(String error) {
    return 'Erro ao importar: $error';
  }

  @override
  String libCountAll(int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$total cadernos',
      one: '1 caderno',
    );
    return '$_temp0';
  }

  @override
  String libCountOf(int shown, int total) {
    return '$shown de $total cadernos';
  }

  @override
  String libNotebookSemantics(String title, String when) {
    return 'Caderno $title, $when';
  }

  @override
  String get libEmptyHint =>
      'Crie um novo caderno ou importe um existente para começar.';

  @override
  String get noteRenameTitle => 'Renomear nota';

  @override
  String get noteDeleteTitle => 'Excluir nota';

  @override
  String get noteNew => 'Nova nota';

  @override
  String get noteNameHint => 'Minha nota';

  @override
  String get noteCreate => 'Criar';

  @override
  String get noteEmptyTitle => 'Nenhuma nota';

  @override
  String get noteEmptyHint => 'Crie sua primeira nota para começar a escrever.';

  @override
  String get noteCreateAction => 'Criar nota';

  @override
  String get noteOptions => 'Opções';

  @override
  String get timeNow => 'agora mesmo';

  @override
  String get noteTplInfinite => 'Infinita';

  @override
  String get noteTplSheet => 'Folha fixa';

  @override
  String get noteTplPlanner => 'Agenda';

  @override
  String get tplInfiniteHint => 'As infinitas crescem conforme você escreve';

  @override
  String get tplNormalSheet => 'Folha comum';

  @override
  String get tplOwn => 'Seu próprio modelo';

  @override
  String get tplMine => 'Meus modelos';

  @override
  String get tplSaveCurrent => 'Salvar o atual';

  @override
  String get tplCustomize => 'Personalizar';

  @override
  String get tplLineColor => 'Cor das linhas';

  @override
  String get tplSpacing => 'Espaçamento';

  @override
  String get tplFixedSheet => 'Folha de tamanho fixo';

  @override
  String get tplSheetSize => 'Tamanho da folha';

  @override
  String get tplLetter => 'Carta';

  @override
  String get tplHowTitle => 'Como o modelo deve ser usado?';

  @override
  String get tplHowBody => 'A imagem será usada como fundo para escrever.';

  @override
  String get tplAsSheet => 'Como folha fixa';

  @override
  String get tplAsFill => 'Preenchimento infinito';

  @override
  String get tplOnlyImage => 'Só é possível salvar modelos com imagem';

  @override
  String get tplSaveTitle => 'Salvar modelo';

  @override
  String get tplDefaultName => 'Meu modelo';

  @override
  String get tplSaved => 'Modelo salvo';

  @override
  String get tplDeleteTitle => 'Excluir modelo';

  @override
  String get tplDeleteBody => 'Excluir este modelo salvo?';

  @override
  String get colorCustomTitle => 'Cor personalizada';

  @override
  String get colorCurrent => 'Atual';

  @override
  String get colorNew => 'Nova';

  @override
  String get colorWheel => 'Roda';

  @override
  String get colorHue => 'Matiz';

  @override
  String get colorSaturation => 'Saturação';

  @override
  String get colorBrightness => 'Brilho';

  @override
  String get colorUse => 'Usar';

  @override
  String timeMinAgo(int n) {
    return 'há $n min';
  }

  @override
  String timeHoursAgo(int n) {
    return 'há $n h';
  }

  @override
  String timeDaysAgo(int n) {
    return 'há $n d';
  }

  @override
  String get timeDeletedNow => 'excluído agora mesmo';

  @override
  String timeDeletedMin(int n) {
    return 'excluído há $n min';
  }

  @override
  String timeDeletedHours(int n) {
    return 'excluído há $n h';
  }

  @override
  String timeDeletedDays(int n) {
    return 'excluído há $n dias';
  }

  @override
  String timeDeletedOn(String date) {
    return 'excluído em $date';
  }

  @override
  String noteDeleteBody(String title) {
    return '\"$title\" será removida deste caderno.';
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
    return 'Não foi possível carregar a imagem: $error';
  }

  @override
  String tplSaveFailed(String error) {
    return 'Erro ao salvar: $error';
  }

  @override
  String get colorSliders => 'Controles';

  @override
  String get selPaste => 'Colar';

  @override
  String get selCopy => 'Copiar';

  @override
  String get selCopied => 'Copiado';

  @override
  String get selThinner => 'Mais fino';

  @override
  String get selThicker => 'Mais grosso';

  @override
  String get selToText => 'Converter em texto';

  @override
  String get selDeselect => 'Desmarcar';

  @override
  String get selNoText => 'Nenhum texto reconhecido na seleção';

  @override
  String get selConvert => 'Converter';

  @override
  String get popPenType => 'Tipo de caneta';

  @override
  String get popThickness => 'Espessura';

  @override
  String get popStraighten => 'Endireitar formas';

  @override
  String get popNo => 'Não';

  @override
  String get popOnHold => 'Ao segurar';

  @override
  String get popAlways => 'Sempre';

  @override
  String get popShapeOffHint => 'Os traços ficam como foram feitos.';

  @override
  String get popShapeHoldHint =>
      'Segure a caneta parada por quase um segundo ao terminar uma linha, círculo, triângulo ou retângulo.';

  @override
  String get popShapeAlwaysHint =>
      'Toda forma reconhecível é endireitada ao levantar a caneta.';

  @override
  String get popAdvanced => 'Ajustes avançados do traço';

  @override
  String get popMode => 'Modo';

  @override
  String get popPartial => 'Parcial';

  @override
  String get popStroke => 'Traço';

  @override
  String get popHighlighter => 'Marca-texto';

  @override
  String get popEraseOff => 'Apaga só o que você toca, como uma borracha.';

  @override
  String get popEraseStroke => 'Apaga o traço inteiro ao tocá-lo.';

  @override
  String get popEraseHighlighter =>
      'Só apaga o marca-texto; a tinta não é afetada.';

  @override
  String get popSize => 'Tamanho';

  @override
  String get tbBackToLibrary => 'Voltar à biblioteca';

  @override
  String get tbHidePages => 'Ocultar páginas';

  @override
  String get tbPages => 'Páginas';

  @override
  String get tbHideLayers => 'Ocultar camadas';

  @override
  String get tbLayers => 'Camadas';

  @override
  String get tbInsertImage => 'Inserir imagem';

  @override
  String get tbRuler => 'Régua';

  @override
  String get tbRulerNext => 'Régua (toque: transferidor)';

  @override
  String get tbProtractorNext => 'Transferidor (toque: ocultar)';

  @override
  String get tbMoveSelect => 'Mover / selecionar imagens e traços';

  @override
  String get tbFill => 'Preencher área';

  @override
  String get tbHideMagnifier => 'Ocultar lupa';

  @override
  String get tbMagnifier => 'Lupa';

  @override
  String get tbLaserOff => 'Desligar apontador laser';

  @override
  String get tbLaser => 'Apontador laser';

  @override
  String get tbInsertSticker => 'Inserir adesivo';

  @override
  String get tbPageTemplate => 'Modelo da página';

  @override
  String get tbMoreTools => 'Mais ferramentas';

  @override
  String get tbUndo => 'Desfazer';

  @override
  String get tbRedo => 'Refazer';

  @override
  String get pgUnbookmark => 'Remover marcador';

  @override
  String get pgBookmark => 'Marcar página';

  @override
  String get pgShowAll => 'Mostrar todas';

  @override
  String get pgOnlyBookmarked => 'Só as marcadas';

  @override
  String get commonClose => 'Fechar';

  @override
  String get pgOptions => 'Opções da página';

  @override
  String get pgNew => 'Nova página';

  @override
  String get tagTitle => 'Etiquetas do caderno';

  @override
  String get tagSubtitle =>
      'Para encontrá-lo e agrupá-lo em pastas inteligentes';

  @override
  String get tagActive => 'Etiquetas ativas';

  @override
  String get tagOthers => 'Outras etiquetas';

  @override
  String get tagNew => 'Nova etiqueta…';

  @override
  String get tagAdd => 'Adicionar etiqueta';

  @override
  String get tagSave => 'Salvar etiquetas';

  @override
  String get trashDeleteForever => 'Excluir permanentemente';

  @override
  String get trashEmptyTitle => 'Esvaziar lixeira';

  @override
  String get trashEmpty => 'Esvaziar';

  @override
  String get trashSubtitleEmpty => 'O que você exclui fica aqui por 30 dias';

  @override
  String get trashEmptyState => 'A lixeira está vazia';

  @override
  String get trashLegacy => 'Caderno (formato antigo)';

  @override
  String get trashNote => 'Nota';

  @override
  String get trashReturn => 'Devolver ao caderno';

  @override
  String get strokeSubtitle => 'Pressão, suavização e fluidez do traço';

  @override
  String get strokeNone => 'A borracha e a seleção não têm opções de traço.';

  @override
  String get strokeQuickSize => 'Tamanho rápido';

  @override
  String get strokePressure => 'Variação de pressão';

  @override
  String get strokePressureDesc => 'Quanto a espessura muda ao pressionar';

  @override
  String get strokeSmoothing => 'Suavização';

  @override
  String get strokeSmoothingDesc => 'Arredonda as curvas do traço';

  @override
  String get strokeStabilizer => 'Estabilizador';

  @override
  String get strokeStabilizerDesc => 'Reduz o tremor da mão';

  @override
  String get strokeReset => 'Redefinir ajustes';

  @override
  String get sizeThin => 'Fino';

  @override
  String get sizeMedium => 'Médio';

  @override
  String get sizeThick => 'Grosso';

  @override
  String get sizeExtra => 'Extra';

  @override
  String get sizeSmall => 'Pequeno';

  @override
  String get sizeLarge => 'Grande';

  @override
  String get toolPen => 'Caneta esferográfica';

  @override
  String get toolPencil => 'Lápis';

  @override
  String get toolCalligraphy => 'Caneta caligráfica';

  @override
  String get toolBrush => 'Pincel';

  @override
  String get toolMarker => 'Marcador';

  @override
  String get toolSpray => 'Spray';

  @override
  String get toolEraser => 'Borracha';

  @override
  String get toolSelect => 'Mover / selecionar';

  @override
  String get toolLasso => 'Laço';

  @override
  String get toolFill => 'Preenchimento';

  @override
  String get toolText => 'Texto';

  @override
  String selRecognizeFailed(String error) {
    return 'Não foi possível reconhecer: $error';
  }

  @override
  String get canvasSemantics => 'Tela de desenho';

  @override
  String tbPageOf(int n, int total) {
    return 'Página $n de $total';
  }

  @override
  String pgPagesCount(int n) {
    return 'Páginas ($n)';
  }

  @override
  String strokeOptionsOf(String tool) {
    return 'Opções de $tool';
  }

  @override
  String trashRestoredMsg(String title) {
    return '\"$title\" restaurado';
  }

  @override
  String trashPurgeBody(String title) {
    return '\"$title\" será excluído permanentemente. Isso não pode ser desfeito.';
  }

  @override
  String trashEmptyBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count itens serão excluídos permanentemente',
      one: '1 item será excluído permanentemente',
    );
    return '$_temp0. Isso não pode ser desfeito.';
  }

  @override
  String trashSubtitleCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count itens',
      one: '1 item',
    );
    return '$_temp0 · excluídos automaticamente após 30 dias';
  }

  @override
  String get trashEmptyStateBody =>
      'Os cadernos e notas que você exclui ficam aqui por 30 dias antes de serem removidos de vez.';

  @override
  String trashNotebookKind(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notas',
      one: '1 nota',
    );
    return 'Caderno · $_temp0';
  }

  @override
  String trashNoteOf(String title) {
    return 'Nota de “$title”';
  }

  @override
  String get trashLeftTomorrow => 'excluído amanhã';

  @override
  String trashLeftDays(int n) {
    return 'faltam $n dias';
  }

  @override
  String trashInfoLine(String what, String deleted, String left) {
    return '$what · $deleted · $left';
  }

  @override
  String get edLayerLocked => 'Camada bloqueada — desbloqueie para editar';

  @override
  String get expTitle => 'Opções de exportação';

  @override
  String get expLow => 'Baixa (1024 px)';

  @override
  String get expMedium => 'Média (2048 px)';

  @override
  String get expHigh => 'Alta (4096 px)';

  @override
  String get expMax => 'Máxima (8192 px)';

  @override
  String get expTransparent => 'Fundo transparente';

  @override
  String get expTransparentHint => 'Sem modelo nem papel';

  @override
  String get expStrokesOnly => 'Só os traços';

  @override
  String get expStrokesOnlyHint => 'Sem imagens nem modelo';

  @override
  String get expExport => 'Exportar';

  @override
  String get ocrUnsupported => 'O OCR só está disponível no Android e no iOS';

  @override
  String get ocrWorking => 'Reconhecendo texto…';

  @override
  String get ocrNoText => 'Nenhum texto reconhecido nesta página';

  @override
  String get ocrResultTitle => 'Texto reconhecido';

  @override
  String get ocrCopied => 'Texto copiado para a área de transferência';

  @override
  String get edNotebookTitle => 'Título do caderno';

  @override
  String get pdfUnsupported =>
      'Importar PDFs só está disponível no Android/iOS por enquanto';

  @override
  String get pdfReadFailed => 'Não foi possível ler o PDF';

  @override
  String get verRestoreTitle => 'Restaurar versão';

  @override
  String get verRestored => 'Versão restaurada';

  @override
  String get inkUnsupported =>
      'O reconhecimento de escrita à mão só está disponível no Android e no iOS';

  @override
  String get edDeleteImage => 'Excluir imagem';

  @override
  String get imgCrop => 'Recortar';

  @override
  String get imgLock => 'Fixar no lugar';

  @override
  String get imgUnlock => 'Desbloquear';

  @override
  String get imgCropDone => 'Concluir';

  @override
  String get imgCropReset => 'Mostrar a imagem inteira';

  @override
  String get edExitPresent => 'Sair da apresentação';

  @override
  String get edLaserOff => 'Desligar laser';

  @override
  String get edGoToPage => 'Ir para a página';

  @override
  String get edGo => 'Ir';

  @override
  String get edNoStickers => 'Você não tem adesivos.';

  @override
  String get menuPagePng => 'Página como imagem (PNG)';

  @override
  String get menuPagePdf => 'Página como PDF';

  @override
  String get menuNotePdf => 'Nota inteira (PDF)';

  @override
  String get menuStrokesSvg => 'Traços (SVG)';

  @override
  String get menuPptx => 'Apresentação (PowerPoint)';

  @override
  String get menuInklusCopy => 'Copiar como .inklus';

  @override
  String get menuShareImage => 'Compartilhar imagem';

  @override
  String get menuSharePdf => 'Compartilhar PDF';

  @override
  String get menuShareInklus => 'Compartilhar .inklus';

  @override
  String get menuExportShare => 'Exportar e compartilhar';

  @override
  String get menuTemplate => 'Modelo…';

  @override
  String get menuGoToPage => 'Ir para a página…';

  @override
  String get menuImportPdf => 'Importar PDF para anotar';

  @override
  String get menuClearPage => 'Limpar página';

  @override
  String get menuPage => 'Página';

  @override
  String get menuSearchNote => 'Buscar na nota';

  @override
  String get menuIndexInk => 'Indexar escrita à mão (para buscá-la)';

  @override
  String get menuIndexInkUnsupported =>
      'Indexar escrita à mão (só Android/iOS)';

  @override
  String get menuOcr => 'Reconhecer texto (OCR)';

  @override
  String get menuOcrUnsupported => 'OCR (só Android/iOS)';

  @override
  String get menuVersions => 'Histórico de versões';

  @override
  String get menuReminder => 'Criar lembrete';

  @override
  String get menuNightOff => 'Página clara';

  @override
  String get menuNightOn => 'Página escura';

  @override
  String get menuPresent => 'Modo apresentação';

  @override
  String get menuHapticsOn => 'Vibração ao escrever: ativada';

  @override
  String get menuHapticsOff => 'Vibração ao escrever: desativada';

  @override
  String get menuContinuousScroll => 'Rolagem contínua entre folhas';

  @override
  String get menuView => 'Exibir';

  @override
  String get menuBackup => 'Exportar backup completo';

  @override
  String get menuRestoreBackup => 'Importar .inklus ou backup';

  @override
  String get menuData => 'Dados';

  @override
  String get menuStats => 'Estatísticas de escrita';

  @override
  String get clearPageBody =>
      'Todo o conteúdo da página será apagado. Depois você pode desfazer.';

  @override
  String get clearPageAction => 'Limpar';

  @override
  String get pgPrev => 'Página anterior';

  @override
  String get pgNext => 'Próxima página';

  @override
  String get zoomOut => 'Diminuir zoom';

  @override
  String get zoomFit => 'Ajustar à tela';

  @override
  String get zoomIn => 'Aumentar zoom';

  @override
  String get shareTextPage => 'Página do Inklus';

  @override
  String get shareTextNotebook => 'Caderno do Inklus';

  @override
  String edInsertImageFailed(String error) {
    return 'Não foi possível inserir a imagem: $error';
  }

  @override
  String expSvgFailed(String error) {
    return 'Erro ao exportar SVG: $error';
  }

  @override
  String ocrFailed(String error) {
    return 'Erro no reconhecimento de texto: $error';
  }

  @override
  String expFailed(String error) {
    return 'Erro ao exportar: $error';
  }

  @override
  String expPreview(String name) {
    return 'Pré-visualização: $name';
  }

  @override
  String expSaveDialog(String name) {
    return 'Salvar $name';
  }

  @override
  String expDone(String path) {
    return 'Exportado: $path';
  }

  @override
  String expSaveFailed(String error) {
    return 'Não foi possível salvar o arquivo: $error';
  }

  @override
  String shareFailed(String error) {
    return 'Erro ao compartilhar: $error';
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
    return 'Erro ao importar PDF: $error';
  }

  @override
  String verRestoreBody(String date) {
    return 'A nota voltará a ser como era em $date.\n\nO estado atual é salvo antes como uma versão local, então você pode desfazer a restauração neste mesmo histórico.';
  }

  @override
  String verRestoreFailed(String error) {
    return 'Não foi possível restaurar a versão: $error';
  }

  @override
  String pptxFailed(String error) {
    return 'Erro ao exportar para PowerPoint: $error';
  }

  @override
  String reminderCreated(String date, String time) {
    return 'Lembrete criado para $date às $time';
  }

  @override
  String inkIndexed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas',
      one: '1 página',
    );
    return 'Escrita à mão indexada em $_temp0: agora você pode buscá-la';
  }

  @override
  String inkFailed(String error) {
    return 'Não foi possível reconhecer a escrita à mão: $error';
  }

  @override
  String backupFailed(String error) {
    return 'Erro ao exportar o backup: $error';
  }

  @override
  String importDoneOpen(String message) {
    return '$message. Abra-o pela biblioteca.';
  }

  @override
  String noteHasPages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas',
      one: '1 página',
    );
    return 'A nota tem $_temp0';
  }

  @override
  String stickerInsertFailed(String error) {
    return 'Não foi possível inserir o adesivo: $error';
  }

  @override
  String get remNoNotebooks => 'Nenhum caderno para vincular';

  @override
  String get remPickNotebook => 'Selecione o caderno';

  @override
  String get remPickHint => 'O lembrete abrirá este caderno';

  @override
  String get remCreated => 'Lembrete criado';

  @override
  String get remMessageTitle => 'Mensagem do lembrete';

  @override
  String get remMessageHint => 'Ex.: Revisar as notas de aula';

  @override
  String get remNoMessage => 'Sem mensagem';

  @override
  String get remTitle => 'Lembretes';

  @override
  String get remSubtitle => 'Avisos ligados aos seus cadernos';

  @override
  String get remEmptyTitle => 'Nenhum lembrete';

  @override
  String get remPending => 'Pendentes';

  @override
  String get remDone => 'Concluídos';

  @override
  String get statsTitle => 'Estatísticas';

  @override
  String get statsSubtitle => 'Sua atividade de escrita neste dispositivo';

  @override
  String get statsEmptyTitle => 'Ainda sem dados';

  @override
  String get statsStrokes => 'Traços';

  @override
  String get statsMinutes => 'Minutos';

  @override
  String get statsActiveDays => 'Dias ativos';

  @override
  String get statsStreaks => 'Sequências';

  @override
  String get statsCurrentStreak => 'Sequência atual';

  @override
  String get statsRecord => 'Recorde';

  @override
  String get statsActivity => 'Atividade — últimos 30 dias';

  @override
  String get statsDaysWithPages => 'Dias com páginas novas';

  @override
  String get smartTitle => 'Pastas inteligentes';

  @override
  String get smartSubtitle => 'Organize seus cadernos automaticamente';

  @override
  String get smartByColor => 'Por cor';

  @override
  String get smartByTag => 'Por etiqueta';

  @override
  String get onbSkip => 'Pular';

  @override
  String get onbStart => 'Começar';

  @override
  String get onb1Title => 'Escreva com a caneta';

  @override
  String get onb2Title => 'Mova com os dedos';

  @override
  String get onb3Title => 'Ferramentas no topo';

  @override
  String get onb4Title => 'Suas notas são suas';

  @override
  String get layerAdd => 'Adicionar camada';

  @override
  String get layerRename => 'Renomear camada';

  @override
  String get verSubtitle => 'Ao restaurar, o estado atual é salvo antes';

  @override
  String get verOnDevice => 'Neste dispositivo';

  @override
  String get verNoLocal => 'Ainda não há cópias locais desta nota.';

  @override
  String get smartThisWeek => 'Esta semana';

  @override
  String get smartNoTags => 'Sem etiquetas';

  @override
  String get smartOther => 'Outras';

  @override
  String get colorNone => 'Sem cor';

  @override
  String get colorBlue => 'Azul';

  @override
  String get colorGreen => 'Verde';

  @override
  String get colorRed => 'Vermelho';

  @override
  String get colorOrange => 'Laranja';

  @override
  String get colorPurple => 'Roxo';

  @override
  String get colorPink => 'Rosa';

  @override
  String get colorTurquoise => 'Turquesa';

  @override
  String get colorGray => 'Cinza';

  @override
  String get onb1Body =>
      'Apoie a mão sem preocupação: o Inklus reconhece a caneta e ignora a palma. A ponta-borracha da caneta ou o botão lateral apaga.';

  @override
  String get onb2Body =>
      'Com a caneta, um dedo rola a página e dois dedos dão zoom. Você pode voltar a desenhar com o dedo pela barra de ferramentas.';

  @override
  String get onb3Body =>
      'Toque em uma ferramenta para usá-la e toque de novo para ver suas opções: espessura, cor, borracha parcial, formas…';

  @override
  String get onb4Body =>
      'Tudo fica salvo neste dispositivo, sem contas nem anúncios. Você pode exportar um backup completo quando quiser.';

  @override
  String get remEmptyBody =>
      'Crie lembretes vinculados aos seus cadernos para nunca esquecer nada.';

  @override
  String get statsEmptyBody =>
      'Comece a escrever nos seus cadernos e suas estatísticas aparecerão aqui.';

  @override
  String get remOverdue => ' · atrasado';

  @override
  String statsDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dias',
      one: '1 dia',
    );
    return '$_temp0';
  }

  @override
  String statsDayTooltip(String date, int strokes, int pages) {
    return '$date: $strokes traços, $pages páginas';
  }

  @override
  String get searchInNote => 'Buscar nesta nota';

  @override
  String get searchInAll => 'Buscar em todas as notas';

  @override
  String get searchPrompt => 'Digite para buscar';

  @override
  String searchMatches(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count resultados',
      one: '1 resultado',
    );
    return '$_temp0';
  }

  @override
  String get searchInfo =>
      'Inclui caixas de texto e escrita à mão que já foi reconhecida (menu Nota → Indexar escrita à mão).';

  @override
  String get searchTitleMatch => 'Título';

  @override
  String get pgDuplicate => 'Duplicar página';

  @override
  String get pgDelete => 'Excluir página';

  @override
  String colorSemantics(String hex) {
    return 'Cor #$hex';
  }

  @override
  String get errNotInklus =>
      'O arquivo não é um caderno .inklus nem um backup do Inklus.';

  @override
  String get errNotInklusFile => 'Não é um caderno .inklus válido';

  @override
  String get errNotInklusV2 => 'Não é um caderno .inklus v2 válido';

  @override
  String get errOcrUnsupported =>
      'O OCR só está disponível no Android e no iOS.';

  @override
  String get noticeStylus =>
      'Caneta detectada: agora o dedo rola a página (ative na barra de ferramentas se quiser desenhar com o dedo)';

  @override
  String get noticePageDeleted => 'Página excluída';

  @override
  String importBackupRestored(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cadernos',
      one: '1 caderno',
    );
    return 'Backup restaurado: $_temp0';
  }

  @override
  String importNotebookDone(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notas',
      one: '1 nota',
    );
    return 'Caderno \"$title\" importado ($_temp0)';
  }

  @override
  String importNotebookSimple(String title) {
    return 'Caderno \"$title\" importado';
  }

  @override
  String get coverSimple => 'Degradê';

  @override
  String get coverClassic => 'Clássica';

  @override
  String get coverAurora => 'Aurora';

  @override
  String get coverWaves => 'Ondas';

  @override
  String get geoTools => 'Ferramentas de geometria';

  @override
  String get geoPoint => 'Ponto';

  @override
  String get geoLine => 'Reta';

  @override
  String get geoCircle => 'Círculo';

  @override
  String get geoPolygon => 'Polígono regular';

  @override
  String get geoParallel => 'Paralela';

  @override
  String get geoIntersection => 'Interseção';

  @override
  String get geoRename => 'Renomear';

  @override
  String get geoPlacePoint => 'Coloque um ponto';

  @override
  String get geoSelectLine => 'Selecione uma reta';

  @override
  String get geoThrough => 'Coloque o ponto de passagem';

  @override
  String get geoSelectCurve => 'Toque num cruzamento ou selecione dois objetos';

  @override
  String get geoCrossing => 'Selecione a segunda reta, segmento ou círculo';

  @override
  String get geoCenter => 'Coloque o centro';

  @override
  String get geoCircumference =>
      'Coloque um ponto na circunferência ou defina um raio';

  @override
  String get geoVertexOne => 'Coloque o primeiro vértice';

  @override
  String get geoVertexTwo => 'Coloque o segundo vértice';

  @override
  String get geoName => 'Renomear objeto';

  @override
  String get geoUndefined => 'Não há uma interseção definida aqui.';

  @override
  String get geoSides => 'Lados do polígono';

  @override
  String get geoDone => 'Voltar à escrita';

  @override
  String get geometryNotation => 'Notação geométrica';

  @override
  String get coverGeometric => 'Geométrica';

  @override
  String get coverSun => 'Sol';

  @override
  String get coverDots => 'Pontos';

  @override
  String get coverLines => 'Linhas';

  @override
  String get untitled => 'Sem título';

  @override
  String get defaultNotebookTitle => 'Meu caderno';

  @override
  String get createFromFile => 'Ou comece a partir de um arquivo';

  @override
  String get createFromFileHint =>
      'Envie um PDF ou fotos e escreva sobre cada página.';

  @override
  String get createFromPdf => 'De um PDF';

  @override
  String get createFromImages => 'De imagens';

  @override
  String get createFromFileRemove => 'Remover arquivo';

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
      'Desfazer com toque de dois dedos, refazer com três';

  @override
  String get menuStrictPalm => 'Ignorar o dedo com a caneta por perto';

  @override
  String get popEraserAutoRevert =>
      'Voltar à ferramenta anterior depois de apagar';

  @override
  String get saveFailed =>
      'Não foi possível salvar a nota. Libere espaço: ela tentará de novo automaticamente.';

  @override
  String get tplHalfLetter => 'Meia carta';

  @override
  String get strokeCurve => 'Sensibilidade da caneta';

  @override
  String get strokeCurveDesc =>
      'Esquerda: pressione mais · Direita: mais tinta com toque leve';

  @override
  String get toolTape => 'Fita de estudo';

  @override
  String get tapeHint =>
      'Cubra uma resposta com a fita; toque para revelar ou esconder';

  @override
  String get pgRename => 'Definir título';

  @override
  String get pgIndex => 'Índice';

  @override
  String get pgIndexEmpty => 'Marque páginas ou dê um título para vê-las aqui';

  @override
  String get selLink => 'Vincular a página';

  @override
  String selLinkTitle(int count) {
    return 'Para qual página leva? (1–$count)';
  }

  @override
  String get selLinkHint =>
      'Deixe vazio para remover o vínculo. Toque com o dedo para ir.';

  @override
  String get audioRecord => 'Gravar áudio';

  @override
  String get audioStop => 'Parar gravação';

  @override
  String get audioTitle => 'Gravações';

  @override
  String get audioHint =>
      'Ao reproduzir, a escrita aparece no ritmo do áudio; toque num traço com o dedo para ouvir esse momento';

  @override
  String get audioRecordNew => 'Nova gravação';

  @override
  String audioItem(int n) {
    return 'Gravação $n';
  }

  @override
  String get audioDeleteTitle => 'Excluir a gravação?';

  @override
  String get audioDeleteBody =>
      'O áudio será excluído. A escrita fica como está.';

  @override
  String get audioPlay => 'Reproduzir';

  @override
  String get audioPause => 'Pausar';

  @override
  String get errMicPermission =>
      'O Inklus precisa de permissão para usar o microfone';

  @override
  String get cardCreate => 'Cartão de estudo';

  @override
  String get cardSetBack => 'Usar como resposta';

  @override
  String get cardAskBack =>
      'A seleção é a pergunta. A resposta está em outra área?';

  @override
  String get cardNoBack => 'Não, salvar assim';

  @override
  String get cardPickBack => 'Escolher resposta';

  @override
  String get cardPickBackHint =>
      'Selecione a resposta com o laço e toque em “Usar como resposta”';

  @override
  String get cardCreated => 'Cartão criado: revise em ⋮ → Nota → Estudar';

  @override
  String menuStudy(int n) {
    return 'Estudar cartões ($n pendentes)';
  }

  @override
  String get studyTitle => 'Estudar';

  @override
  String studyProgress(int done, int left) {
    return '$done revisados · $left restantes';
  }

  @override
  String get studyShow => 'Mostrar resposta';

  @override
  String get studyAgain => 'De novo';

  @override
  String get studyGood => 'Bom';

  @override
  String get studyEasy => 'Fácil';

  @override
  String get studyDelete => 'Excluir cartão';

  @override
  String get studyDeleteTitle => 'Excluir o cartão?';

  @override
  String get studyDeleteBody => 'A página não muda; só o cartão é removido.';

  @override
  String get studyDoneTitle => 'Tudo em dia!';

  @override
  String get studyDoneBody => 'Nenhum cartão pendente agora. Volte mais tarde.';

  @override
  String get studyNoCards =>
      'Selecione algo com o laço e toque em “Cartão de estudo” para criar o primeiro.';

  @override
  String updateAvailable(String version) {
    return 'Inklus $version disponível';
  }

  @override
  String get updateDownload => 'Baixar';

  @override
  String get updateBody =>
      'O instalador será baixado do GitHub. Ele instala por cima da versão atual sem perder suas notas.';

  @override
  String updateNone(String version) {
    return 'Você tem a versão mais recente ($version)';
  }

  @override
  String get updateAutoTitle => 'Avisar sobre novas versões';

  @override
  String get updateAutoSubtitle =>
      'Consulta o GitHub uma vez por dia (só a versão publicada; nenhum dado é enviado)';

  @override
  String get updateCheckNow => 'Procurar atualizações agora';

  @override
  String get tabOpen => 'Abrir em aba';

  @override
  String get tabClose => 'Fechar aba';

  @override
  String tabLimit(int n) {
    return 'No máximo $n abas: feche uma primeiro';
  }

  @override
  String get createTplHex => 'Hexágonos';

  @override
  String get pagePattern => 'Padrão';

  @override
  String get pageExtent => 'Tamanho da página';

  @override
  String get pageLayouts => 'Folhas prontas';

  @override
  String get extentSheet => 'Folha única';

  @override
  String get extentSheetHint =>
      'Uma folha A4. Adicione mais páginas quando precisar.';

  @override
  String get extentTall => 'Página comprida';

  @override
  String get extentTallHint =>
      'Tão larga como um A4. Cresce para baixo ao escrever.';

  @override
  String get extentWide => 'Página larga';

  @override
  String get extentWideHint =>
      'Tão alta como um A4. Cresce para a direita ao escrever.';

  @override
  String get extentInfinite => 'Infinita';

  @override
  String get extentInfiniteHint => 'Sem margens em nenhuma direção.';

  @override
  String get extentFixedHint =>
      'Esta folha tem o seu próprio layout, por isso é sempre uma folha única.';

  @override
  String get captureFunctionHint => 'Circule uma função escrita com a caneta';

  @override
  String get captureGeometryHint => 'Circule um esboço com a caneta';

  @override
  String get captureNothing => 'Nada escrito dentro do laço';

  @override
  String get fnAddFromInk => 'A partir da escrita';

  @override
  String get fnGraphFull => 'Este gráfico não tem espaço para outra função';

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
      'Arraste uma letra para um eixo ou toque num eixo. As restantes são controlos deslizantes.';
}
