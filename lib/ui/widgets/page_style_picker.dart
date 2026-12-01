// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../constants.dart';
import '../../l10n/l10n.dart';
import '../../models/template.dart';
import '../canvas/world_painter.dart';
import '../theme/dark_page.dart';
import '../theme/inklus_colors.dart';
import '../theme/tokens.dart';

/// The name of the pattern [type], as shown under its tile.
String templateTypeLabel(BuildContext context, TemplateType type) =>
    switch (type) {
      TemplateType.blank || TemplateType.sheet => context.l10n.createTplBlank,
      TemplateType.ruled => context.l10n.createTplRuled,
      TemplateType.grid => context.l10n.createTplGrid,
      TemplateType.dots => context.l10n.createTplDots,
      TemplateType.hex => context.l10n.createTplHex,
      TemplateType.millimeter => context.l10n.createTplMillimeter,
      TemplateType.music => context.l10n.createTplMusic,
      TemplateType.planner => context.l10n.createTplPlanner,
      TemplateType.habit => context.l10n.createTplHabit,
      TemplateType.cornell => context.l10n.createTplCornell,
      TemplateType.weekly => context.l10n.createTplWeekly,
      TemplateType.monthly => context.l10n.createTplMonthly,
      TemplateType.todo => context.l10n.createTplTodo,
      TemplateType.storyboard => context.l10n.createTplStoryboard,
      TemplateType.custom => context.l10n.tplOwn,
    };

/// Chooses how a page looks, in two steps that do not depend on each other: the pattern on
/// it, and how far it goes. Every tile is a small picture of what it gives, drawn by the same
/// code that draws the page.
///
/// Sheets with a layout of their own (Cornell, a week…) come last: they are always one sheet.
class PageStylePicker extends StatefulWidget {
  final PageTemplate value;
  final ValueChanged<PageTemplate> onChanged;

  /// Asks for an image to use as the page; without it the tile for one is left out.
  final VoidCallback? onPickImage;

  const PageStylePicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.onPickImage,
  });

  /// The patterns that fill any area.
  static const patterns = [
    TemplateType.blank,
    TemplateType.ruled,
    TemplateType.grid,
    TemplateType.dots,
    TemplateType.hex,
    TemplateType.millimeter,
    TemplateType.music,
    TemplateType.planner,
    TemplateType.habit,
  ];

  /// The sheets with their own layout.
  static const layouts = [
    TemplateType.cornell,
    TemplateType.weekly,
    TemplateType.monthly,
    TemplateType.todo,
    TemplateType.storyboard,
  ];

  @override
  State<PageStylePicker> createState() => _PageStylePickerState();
}

class _PageStylePickerState extends State<PageStylePicker> {
  /// The extent last asked for. A sheet with its own layout cannot have it, but a pattern
  /// chosen after one gets it back.
  late PageExtent _wanted = widget.value.extent;

  /// The old blank sheet is the blank pattern on a single sheet.
  TemplateType get _type => widget.value.type == TemplateType.sheet
      ? TemplateType.blank
      : widget.value.type;

  void _pattern(TemplateType type) {
    final next = widget.value.withType(type);
    widget.onChanged(next.withExtent(_wanted));
  }

  void _extent(PageExtent extent) {
    setState(() => _wanted = extent);
    final base = widget.value.type == TemplateType.sheet
        ? widget.value.withType(TemplateType.blank)
        : widget.value;
    widget.onChanged(base.withExtent(extent));
  }

  @override
  Widget build(BuildContext context) {
    final value = widget.value;
    final allowed = PageTemplate.extentsFor(_type);
    final extent = value.extent;
    final l10n = context.l10n;
    // The previews show the paper as the page will: dark where pages are shown dark.
    final dark = DarkPage.of(context);
    final desk = context.isDark ? kDeskColorDark : kDeskColorLight;
    final hint = allowed.length == 1
        ? l10n.extentFixedHint
        : switch (extent) {
            PageExtent.sheet => l10n.extentSheetHint,
            PageExtent.tall => l10n.extentTallHint,
            PageExtent.wide => l10n.extentWideHint,
            PageExtent.infinite => l10n.extentInfiniteHint,
          };
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Heading(l10n.pagePattern),
        Wrap(
          spacing: Spacing.sm,
          runSpacing: Spacing.sm,
          children: [
            for (final type in PageStylePicker.patterns)
              _Tile(
                key: ValueKey('pattern-${type.name}'),
                label: templateTypeLabel(context, type),
                selected: _type == type,
                onTap: () => _pattern(type),
                child: CustomPaint(
                  painter: _PatternPreview(value.withType(type), dark: dark),
                ),
              ),
          ],
        ),
        const SizedBox(height: Spacing.lg),
        _Heading(l10n.pageExtent),
        Wrap(
          spacing: Spacing.sm,
          runSpacing: Spacing.sm,
          children: [
            for (final (e, label, icon) in [
              (PageExtent.sheet, l10n.extentSheet, null),
              (PageExtent.tall, l10n.extentTall, Icons.arrow_downward),
              (PageExtent.wide, l10n.extentWide, Icons.arrow_forward),
              (PageExtent.infinite, l10n.extentInfinite, Icons.open_with),
            ])
              _Tile(
                key: ValueKey('extent-${e.name}'),
                label: label,
                selected: extent == e,
                onTap: allowed.contains(e) ? () => _extent(e) : null,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CustomPaint(
                      painter: _ExtentPreview(e, value, desk: desk, dark: dark),
                    ),
                    if (icon != null)
                      Align(
                        alignment: switch (e) {
                          PageExtent.tall => const Alignment(0, 0.82),
                          PageExtent.wide => const Alignment(0.86, 0),
                          _ => Alignment.center,
                        },
                        child: _Badge(icon),
                      ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: Spacing.xs),
        Text(
          hint,
          style: context.text.labelSmall?.copyWith(
            color: context.colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: Spacing.lg),
        _Heading(l10n.pageLayouts),
        Wrap(
          spacing: Spacing.sm,
          runSpacing: Spacing.sm,
          children: [
            for (final type in PageStylePicker.layouts)
              _Tile(
                key: ValueKey('pattern-${type.name}'),
                label: templateTypeLabel(context, type),
                selected: _type == type,
                onTap: () => widget.onChanged(value.withType(type)),
                child: CustomPaint(
                  painter: _ExtentPreview(
                    PageExtent.sheet,
                    value.withType(type),
                    desk: desk,
                    dark: dark,
                  ),
                ),
              ),
            if (widget.onPickImage != null)
              _Tile(
                key: const ValueKey('pattern-custom'),
                label: l10n.tplOwn,
                selected: _type == TemplateType.custom,
                onTap: widget.onPickImage,
                child: switch (value) {
                  PageTemplate(type: TemplateType.custom, :final imagePath?) =>
                    Image.file(
                      File(imagePath),
                      fit: BoxFit.cover,
                      cacheWidth: 240,
                      errorBuilder: (_, _, _) => const _OwnImagePlaceholder(),
                    ),
                  _ => const _OwnImagePlaceholder(),
                },
              ),
          ],
        ),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  final String text;
  const _Heading(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Spacing.sm),
    child: Text(
      text,
      style: context.text.labelMedium?.copyWith(
        fontWeight: FontWeight.w600,
        color: context.colors.onSurfaceVariant,
      ),
    ),
  );
}

class _OwnImagePlaceholder extends StatelessWidget {
  const _OwnImagePlaceholder();

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: context.colors.surfaceContainerHighest,
    child: Icon(
      Icons.add_photo_alternate_outlined,
      color: context.colors.onSurfaceVariant,
    ),
  );
}

/// The arrow on a page-size tile that says which way the page grows.
class _Badge extends StatelessWidget {
  final IconData icon;
  const _Badge(this.icon);

  @override
  Widget build(BuildContext context) => Container(
    width: 20,
    height: 20,
    decoration: BoxDecoration(
      color: context.colors.primary,
      shape: BoxShape.circle,
    ),
    child: Icon(icon, size: 14, color: context.colors.onPrimary),
  );
}

/// One choice: a picture of it, with its name underneath. Without [onTap] it cannot be chosen
/// and is shown faded.
class _Tile extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final Widget child;

  const _Tile({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    required this.child,
  });

  static const width = 84.0;
  static const height = 62.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      child: Opacity(
        opacity: onTap == null ? 0.35 : 1,
        child: InkWell(
          onTap: onTap,
          borderRadius: Radii.smAll,
          child: SizedBox(
            width: width,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  height: height,
                  foregroundDecoration: BoxDecoration(
                    borderRadius: Radii.smAll,
                    border: Border.all(
                      color: selected ? colors.primary : colors.outlineVariant,
                      width: selected ? 2.5 : 1,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: Radii.smAll,
                    child: SizedBox.expand(child: child),
                  ),
                ),
                const SizedBox(height: Spacing.xs),
                Text(
                  label,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.labelSmall?.copyWith(
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? colors.primary : colors.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A piece of paper with the pattern on it, close enough to read the pattern.
class _PatternPreview extends CustomPainter {
  final PageTemplate template;
  final bool dark;
  _PatternPreview(this.template, {required this.dark});

  static const _scale = 0.3;

  @override
  void paint(Canvas canvas, Size size) {
    if (dark) {
      canvas.saveLayer(Offset.zero & size, Paint()..colorFilter = kDarkPageFilter);
    }
    canvas.drawRect(Offset.zero & size, Paint()..color = kPaperColorLight);
    canvas.save();
    canvas.scale(_scale);
    // A little off the origin, so no line of the pattern lies on the edge of the tile.
    final area = const Offset(13, 17) & size / _scale;
    canvas.translate(-area.left, -area.top);
    paintPagePattern(canvas, area, template, viewScale: _scale);
    canvas.restore();
    if (dark) canvas.restore();
  }

  @override
  bool shouldRepaint(_PatternPreview old) =>
      old.dark != dark ||
      old.template.type != template.type ||
      old.template.spacing != template.spacing ||
      old.template.lineColorValue != template.lineColorValue;
}

/// The shape of the page on the desk: one sheet, a page running off the bottom or the side of
/// the tile, or paper everywhere. The chosen pattern is on it.
class _ExtentPreview extends CustomPainter {
  final PageExtent extent;
  final PageTemplate template;
  final Color desk;
  final bool dark;
  _ExtentPreview(
    this.extent,
    this.template, {
    required this.desk,
    required this.dark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.clipRect(bounds);
    canvas.drawRect(bounds, Paint()..color = desk);
    final structured = kStructuredTemplates.contains(template.type);
    // A sheet of A4 that leaves a margin above and below.
    final sheetH = size.height - 12,
        sheetW = sheetH * PageTemplate.sheetWidth / PageTemplate.sheetHeight;
    final left = (size.width - sheetW) / 2;
    final paper = switch (extent) {
      PageExtent.sheet => Rect.fromLTWH(left, 6, sheetW, sheetH),
      PageExtent.tall => Rect.fromLTWH(left, 6, sheetW, size.height + 20),
      PageExtent.wide => Rect.fromLTWH(
        10,
        10,
        size.width + 20,
        size.height - 20,
      ),
      PageExtent.infinite => bounds.inflate(4),
    };
    canvas.drawRect(
      paper.shift(const Offset(0, 1.5)),
      Paint()..color = const Color(0x33000000),
    );
    canvas.save();
    canvas.clipRect(paper);
    if (dark) canvas.saveLayer(paper, Paint()..colorFilter = kDarkPageFilter);
    canvas.drawRect(paper, Paint()..color = kPaperColorLight);
    // A layout fills its sheet; a pattern is shown as far away as the page is.
    final scale = structured ? paper.width / PageTemplate.sheetWidth : 0.16;
    canvas.translate(paper.left, paper.top);
    canvas.scale(scale);
    paintPagePattern(
      canvas,
      Offset.zero & paper.size / scale,
      template,
      viewScale: scale,
    );
    if (dark) canvas.restore();
    // An edge, so dark paper still stands out from a dark desk.
    canvas.restore();
    canvas.drawRect(
      paper.deflate(0.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..color = dark ? const Color(0x55FFFFFF) : const Color(0x33000000),
    );
  }

  @override
  bool shouldRepaint(_ExtentPreview old) =>
      old.extent != extent ||
      old.desk != desk ||
      old.dark != dark ||
      old.template.type != template.type ||
      old.template.spacing != template.spacing ||
      old.template.lineColorValue != template.lineColorValue;
}
