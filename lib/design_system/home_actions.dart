import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../theme/brand_tokens.dart';
import 'brand_foundations.dart';
import 'core_components.dart';
import 'overlay_components.dart';

/// The actions under the packages card: one that leads and the rest as tiles.
///
/// The packages are what the customer comes to see, so nothing here is filled
/// with the brand color: the lead stands out by its width alone.
///
/// The card above grows with every state that holds a package, so the space
/// left for these is only known per customer. When the tiles would end up
/// under the dock they fold, together with the lead, into a single short row:
/// a visible "Más acciones" beats tiles nobody scrolls down to.
class HomeActions extends StatelessWidget {
  const HomeActions({
    super.key,
    required this.actions,
    required this.room,
    this.lead,
    this.leadHint = '',
  });

  /// The action every customer is invited to take. Never folded away.
  final QuickAction? lead;
  final String leadHint;

  final List<QuickAction> actions;

  /// Height left between the packages card and the dock.
  final double room;

  static const _gap = BrandSpace.xs;
  static const _tilePadding = EdgeInsets.symmetric(horizontal: 4, vertical: 10);
  static const _tileLabelSize = 13.0;
  static const _minTileWidth = 74.0;

  @override
  Widget build(BuildContext context) {
    final visible = actions.where((action) => action.enabled).toList();
    final lead = (this.lead?.enabled ?? false) ? this.lead : null;
    if (visible.isEmpty && lead == null) {
      return const SizedBox.shrink();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = _columnsFor(context, visible.length, constraints);
        final expanded = visible.isEmpty ||
            _expandedHeight(context, visible, lead, columns, constraints) <=
                room;
        final reduceMotion = MediaQuery.disableAnimationsOf(context);
        // The banner settles its height after it loads, which can turn one
        // arrangement into the other while the customer is looking.
        return AnimatedSwitcher(
          duration:
              reduceMotion ? Duration.zero : const Duration(milliseconds: 180),
          layoutBuilder: (current, previous) => Stack(
            alignment: Alignment.topCenter,
            children: [...previous, if (current != null) current],
          ),
          child: expanded
              ? _expanded(visible, lead, columns)
              : _folded(context, visible, lead),
        );
      },
    );
  }

  /// Up to four share a row; a fourth that would not fit makes it two by two.
  static int _columnsFor(
    BuildContext context,
    int count,
    BoxConstraints constraints,
  ) {
    if (count <= 3) {
      return math.max(count, 1);
    }
    if (count > 4) {
      return 3;
    }
    final width = _tileWidth(constraints, 4);
    return width >= MediaQuery.textScalerOf(context).scale(_minTileWidth)
        ? 4
        : 2;
  }

  static double _tileWidth(BoxConstraints constraints, int columns) =>
      (constraints.maxWidth - _gap * (columns - 1)) / columns;

  static double _expandedHeight(
    BuildContext context,
    List<QuickAction> actions,
    QuickAction? lead,
    int columns,
    BoxConstraints constraints,
  ) {
    final labelWidth =
        _tileWidth(constraints, columns) - _tilePadding.horizontal;
    double labelHeight(QuickAction action) {
      final painter = TextPainter(
        text: TextSpan(
          text: action.tileLabel,
          style: _tileStyle(context.brand),
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 2,
      )..layout(maxWidth: labelWidth);
      final height = painter.height;
      painter.dispose();
      return height;
    }

    var total = lead == null ? 0.0 : _LeadCard.heightOf(context) + _gap;
    for (var start = 0; start < actions.length; start += columns) {
      final row = actions.skip(start).take(columns);
      total += (start == 0 ? 0 : _gap) +
          _tilePadding.vertical +
          BrandActionGlyph.glyphSize +
          BrandSpace.xxs +
          row.map(labelHeight).reduce(math.max);
    }
    return total;
  }

  static TextStyle _tileStyle(BrandTokens tokens) =>
      tokens.body(_tileLabelSize, weight: FontWeight.w600, height: 1.2);

  Widget _expanded(List<QuickAction> actions, QuickAction? lead, int columns) =>
      Column(
        key: const ValueKey('home-actions-expanded'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (lead != null) _LeadCard(action: lead, hint: leadHint),
          for (var start = 0; start < actions.length; start += columns)
            Padding(
              padding: EdgeInsets.only(
                top: start == 0 && lead == null ? 0 : _gap,
              ),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var slot = 0; slot < columns; slot++) ...[
                      if (slot > 0) const SizedBox(width: _gap),
                      Expanded(
                        child: start + slot < actions.length
                            ? _Tile(action: actions[start + slot])
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      );

  Widget _folded(
    BuildContext context,
    List<QuickAction> actions,
    QuickAction? lead,
  ) {
    final more = _CompactButton(
      label: 'mas_acciones'.tr(),
      mark: (color) => Icon(Icons.grid_view_rounded, size: 20, color: color),
      onTap: () => showBrandSheet<void>(
        context,
        scrollable: true,
        child: _HomeActionsSheet(actions: actions),
      ),
    );
    return KeyedSubtree(
      key: const ValueKey('home-actions-folded'),
      child: lead == null
          ? more
          : IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    flex: 11,
                    child: _CompactButton(
                      label: lead.label,
                      mark: (color) =>
                          BrandGlyph(lead.icon, size: 28, color: color),
                      onTap: lead.onTap,
                    ),
                  ),
                  const SizedBox(width: _gap),
                  Expanded(flex: 9, child: more),
                ],
              ),
            ),
    );
  }
}

class _LeadCard extends StatelessWidget {
  const _LeadCard({required this.action, required this.hint});

  final QuickAction action;
  final String hint;

  static const _titleSize = 15.0;
  static const _padding = EdgeInsets.fromLTRB(10, 8, 14, 8);

  static double heightOf(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    return _padding.vertical +
        math.max(
          BrandActionGlyph.boxSize,
          scaler.scale(_titleSize) * 1.2 + scaler.scale(13) * 1.35 + 2,
        );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    return Semantics(
      button: true,
      child: BrandCard(
        onTap: action.onTap,
        padding: _padding,
        child: Row(
          children: [
            BrandActionGlyph(asset: action.icon),
            const SizedBox(width: BrandSpace.xs),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    action.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tokens.body(
                      _titleSize,
                      weight: FontWeight.w600,
                      height: 1.2,
                    ),
                  ),
                  if (hint.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      hint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tokens.body(
                        13,
                        color: tokens.readableMuted(tokens.surface),
                        height: 1.35,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: BrandSpace.xs),
            const BrandChevron(),
          ],
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.action});

  final QuickAction action;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    return Semantics(
      button: true,
      label: action.label,
      excludeSemantics: true,
      onTap: action.onTap,
      child: BrandCard(
        onTap: action.onTap,
        padding: HomeActions._tilePadding,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            BrandGlyph(
              action.icon,
              size: BrandActionGlyph.glyphSize,
              color: tokens.accessibleForeground(
                tokens.surface,
                preferred: tokens.primary,
                minimumContrast: 3,
              ),
            ),
            const SizedBox(height: BrandSpace.xxs),
            Text(
              action.tileLabel,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: HomeActions._tileStyle(tokens),
            ),
          ],
        ),
      ),
    );
  }
}

/// Half of the folded row.
class _CompactButton extends StatelessWidget {
  const _CompactButton({
    required this.label,
    required this.mark,
    required this.onTap,
  });

  final String label;
  final Widget Function(Color color) mark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    return Semantics(
      button: true,
      child: BrandCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              mark(
                tokens.accessibleForeground(
                  tokens.surface,
                  preferred: tokens.primary,
                  minimumContrast: 3,
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: tokens.body(
                    14,
                    weight: FontWeight.w600,
                    height: 1.2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeActionsSheet extends StatelessWidget {
  const _HomeActionsSheet({required this.actions});

  final List<QuickAction> actions;

  @override
  Widget build(BuildContext context) => BrandSheet(
        title: 'mas_acciones'.tr(),
        maxHeightFactor: 0.7,
        children: [
          QuickActionList(
            actions: [
              for (final action in actions)
                QuickAction(
                  label: action.label,
                  icon: action.icon,
                  onTap: () {
                    Navigator.of(context).pop();
                    action.onTap();
                  },
                ),
            ],
          ),
        ],
      );
}
