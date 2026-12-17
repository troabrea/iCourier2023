import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../domain/package_stage.dart';
import '../theme/brand_tokens.dart';
import 'brand_foundations.dart';

/// One macro state on the home card: how many packages sit in it, a glance at
/// what they are, and the actions that state allows.
class HomeStageGroup {
  const HomeStageGroup({
    required this.stage,
    required this.count,
    required this.contents,
    required this.onOpen,
    this.retained,
    this.onPickup,
    this.onDelivery,
    this.onPay,
  });

  /// An operational status that uses the same cell as journey stages.
  const HomeStageGroup.pickupNotified({
    required this.count,
    required this.contents,
    required this.onOpen,
  })  : stage = null,
        retained = null,
        onPickup = null,
        onDelivery = null,
        onPay = null;

  final PackageStage? stage;
  final int count;

  /// What is inside, gathered from the packages themselves.
  final String contents;

  /// Opens the reception list already filtered by this state.
  final VoidCallback onOpen;

  /// The packages inside this state that the operation is holding, when there
  /// are any. Shown as a child of the state rather than a state of its own:
  /// being held is a condition on top of where the package is, not a place.
  final HomeRetainedGroup? retained;

  /// Only a state the customer can act on carries these.
  final VoidCallback? onPickup;
  final VoidCallback? onDelivery;
  final VoidCallback? onPay;
}

/// Packages held inside a state, waiting on the customer for an invoice.
class HomeRetainedGroup {
  const HomeRetainedGroup({
    required this.count,
    required this.contents,
    required this.onOpen,
  });

  final int count;
  final String contents;

  /// Opens the held packages, where each one leads to its post-alert.
  final VoidCallback onOpen;
}

/// The card that overlaps the brand header.
///
/// It leads with the count, then breaks it down by state so the customer sees
/// where every package stands without leaving home. With nothing to report it
/// invites a first order instead of showing a zero.
class HomeStatusCard extends StatelessWidget {
  const HomeStatusCard({
    super.key,
    this.total = 0,
    this.groups = const [],
    this.onOpenAll,
    this.onShowAddress,
    this.onRefresh,
    this.refreshing = false,
    this.banner,
  });

  /// Packages the customer still has something to wait for.
  final int total;
  final List<HomeStageGroup> groups;

  /// Opens the complete receptions list without a stage filter.
  final VoidCallback? onOpenAll;
  final VoidCallback? onShowAddress;

  /// Reloads the dashboard. Offered here as a button because the pull gesture
  /// is invisible and, once the redesign fits the home on one screen, easy to
  /// miss entirely.
  final VoidCallback? onRefresh;

  /// Swaps the control for a spinner, so a reload that lands on identical data
  /// still tells the customer the tap registered.
  final bool refreshing;

  /// Rides at the top of the card, full width and flush to the edge.
  ///
  /// The brand needs this seen, and inside the card it cannot be pushed off the
  /// fold by anything below: it travels with the one surface that is always
  /// first on the screen, packages or not.
  final Widget? banner;

  /// Height this card will take, so the page can budget what surrounds it.
  ///
  /// Assumes the two-line digest on every state: erring tall only folds the
  /// quick actions away, while erring short would push the banner off screen.
  static double heightFor({
    required int stageCount,
    required bool withActions,
    double bannerHeight = 0,
  }) {
    const padding = 10 + 12;
    const headline = 48 + 4;
    const tile = 66;
    // The tinted block adds its taller row and the buttons. Three buttons wrap
    // to two lines on a phone; budgeting for one line would under-reserve and
    // push the banner off the fold.
    const actionsRow = 3 + 44 * 2 + 7 + 11 + 2;
    return bannerHeight +
        padding +
        headline +
        stageCount * tile +
        (withActions ? actionsRow : 0.0) -
        // The card is pulled up onto the header skirt.
        30;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    return Transform.translate(
      offset: const Offset(0, -30),
      child: Container(
        decoration: BoxDecoration(
          color: tokens.surface,
          borderRadius: BorderRadius.circular(tokens.radiusLg),
          boxShadow: BrandElevation.hero,
        ),
        // Clipped by the card so the banner can sit flush against the top edge
        // and still take its rounded corners.
        child: ClipRRect(
          borderRadius: BorderRadius.circular(tokens.radiusLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (banner != null) banner!,
              Padding(
                padding: total == 0
                    ? const EdgeInsets.all(18)
                    : const EdgeInsets.fromLTRB(13, 10, 12, 12),
                child: total == 0
                    ? _Empty(
                        onShowAddress: onShowAddress,
                        onRefresh: onRefresh,
                        refreshing: refreshing,
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _Headline(
                            count: total,
                            onOpenAll: onOpenAll,
                            onRefresh: onRefresh,
                            refreshing: refreshing,
                          ),
                          const SizedBox(height: 4),
                          _StateTree(groups: groups),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Total de paquetes" with its count, read as the parent of every state.
class _Headline extends StatelessWidget {
  const _Headline({
    required this.count,
    this.onOpenAll,
    this.onRefresh,
    this.refreshing = false,
  });

  final int count;
  final VoidCallback? onOpenAll;
  final VoidCallback? onRefresh;
  final bool refreshing;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    final packageLabel = 'paquetes_contados'.plural(count);
    final summary = Row(
      children: [
        BrandGlyph(BrandIcons.receptions, size: 24, color: tokens.text),
        const SizedBox(width: 9),
        Flexible(
          child: Text(
            'total_de_paquetes'.tr(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: tokens.body(16, weight: FontWeight.w700),
          ),
        ),
        const SizedBox(width: 9),
        Container(
          constraints: const BoxConstraints(minWidth: 28),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: tokens.surfaceAlt,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            '$count',
            textAlign: TextAlign.center,
            style: tokens.body(17, weight: FontWeight.w800),
          ),
        ),
        if (onOpenAll != null) ...[
          const SizedBox(width: 2),
          BrandChevron(color: tokens.readableMuted(tokens.surface)),
        ],
      ],
    );
    return Row(
      children: [
        Expanded(
          child: onOpenAll == null
              ? summary
              : Semantics(
                  button: true,
                  label: '$count $packageLabel, ${'recepciones'.tr()}',
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      onTap: onOpenAll,
                      borderRadius: BorderRadius.circular(tokens.radiusSm),
                      child: SizedBox(height: 48, child: summary),
                    ),
                  ),
                ),
        ),
        if (onRefresh != null)
          _RefreshAction(onTap: onRefresh!, busy: refreshing),
      ],
    );
  }
}

/// Every state hangs from the total on one branch line, so the eye reads the
/// headline as their sum rather than as a count of its own.
class _StateTree extends StatelessWidget {
  const _StateTree({required this.groups});

  final List<HomeStageGroup> groups;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    return Padding(
      padding: const EdgeInsets.only(left: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = 0; index < groups.length; index++)
            _Branch(
              color: tokens.border,
              joint: groups[index].stage == PackageStage.disponible ? 36 : 33,
              last: index == groups.length - 1,
              child: _StageTile(
                group: groups[index],
                divided: index > 0 &&
                    groups[index - 1].stage != PackageStage.disponible,
              ),
            ),
        ],
      ),
    );
  }
}

/// One limb of the tree: the trunk on the left and an elbow into [child].
class _Branch extends StatelessWidget {
  const _Branch({
    required this.child,
    required this.color,
    required this.joint,
    this.last = false,
  });

  final Widget child;
  final Color color;

  /// Height at which the elbow meets the row, the centre of its count.
  final double joint;
  final bool last;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _BranchPainter(color: color, joint: joint, last: last),
        child: Padding(padding: const EdgeInsets.only(left: 18), child: child),
      );
}

class _BranchPainter extends CustomPainter {
  const _BranchPainter({
    required this.color,
    required this.joint,
    required this.last,
  });

  final Color color;
  final double joint;
  final bool last;

  static const _x = 0.75;
  static const _radius = 10.0;
  static const _reach = 16.0;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..moveTo(_x, 0)
      ..lineTo(_x, joint - _radius)
      ..quadraticBezierTo(_x, joint, _x + _radius, joint)
      ..lineTo(_reach, joint);
    if (!last) {
      path
        ..moveTo(_x, joint - _radius)
        ..lineTo(_x, size.height);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_BranchPainter old) =>
      old.color != color || old.joint != joint || old.last != last;
}

/// Count on the left of every row, so all quantities line up in one column.
class _Count extends StatelessWidget {
  const _Count({
    required this.count,
    required this.background,
    required this.foreground,
    this.size = 37,
    this.fontSize = 21,
  });

  final int count;
  final Color background;
  final Color foreground;
  final double size;
  final double fontSize;

  @override
  Widget build(BuildContext context) => Container(
        constraints: BoxConstraints(minWidth: size, minHeight: size),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          '$count',
          style: context.brand.body(
            fontSize,
            weight: FontWeight.w800,
            color: foreground,
            height: 1,
          ),
        ),
      );
}

/// Held packages, hung under the state they belong to.
///
/// A twig off its parent row rather than a limb of the tree: being held is a
/// condition on top of where the package is, and its count is part of the
/// parent's. In the warning colour because it is the row waiting on the
/// customer.
class _RetainedSubTile extends StatelessWidget {
  const _RetainedSubTile({required this.group});

  final HomeRetainedGroup group;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    final wash = tokens.softAccentPair(
      tokens.warning,
      opacity: 0.16,
      minimumContrast: 4.5,
    );
    final label = tokens.accessibleForeground(
      tokens.surface,
      preferred: tokens.warning,
    );
    return Padding(
      // Lines the twig up under the centre of the parent's count.
      padding: const EdgeInsets.only(left: 29),
      child: _Branch(
        color: tokens.border,
        joint: 26,
        last: true,
        child: Semantics(
          button: true,
          child: InkWell(
            onTap: group.onOpen,
            borderRadius: BorderRadius.circular(13),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
              child: Row(
                children: [
                  _Count(
                    count: group.count,
                    background: wash.background,
                    foreground: wash.foreground,
                    size: 34,
                    fontSize: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'sin_factura'.tr(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tokens.body(
                            14,
                            weight: FontWeight.w700,
                            color: label,
                          ),
                        ),
                        if (group.contents.trim().isNotEmpty)
                          Text(
                            group.contents,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: tokens.body(
                              11.5,
                              color: tokens.readableMuted(tokens.surface),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  BrandChevron(color: label),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Reload control that lives inside the card.
class _RefreshAction extends StatelessWidget {
  const _RefreshAction({required this.onTap, this.busy = false});

  final VoidCallback onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    final foreground = tokens.accessibleForeground(
      tokens.surface,
      preferred: tokens.primary,
      minimumContrast: 3,
    );
    return Semantics(
      button: true,
      label: 'refrescar'.tr(),
      child: GestureDetector(
        onTap: busy ? null : onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: busy
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: tokens.primary,
                    ),
                  )
                // In the brand colour: muted grey on a white card reads as a
                // control that is switched off.
                : Icon(Icons.refresh, size: 24, color: foreground),
          ),
        ),
      ),
    );
  }
}

/// One state of the journey, with what it holds and what can be done about it.
class _StageTile extends StatelessWidget {
  const _StageTile({required this.group, this.divided = false});

  final HomeStageGroup group;

  /// Draws a hairline above the row, between two plain rows.
  final bool divided;

  static const _glyphs = <PackageStage, String>{
    PackageStage.origen: BrandIcons.received,
    PackageStage.ruta: BrandIcons.shipped,
    PackageStage.destino: BrandIcons.atDestination,
    PackageStage.disponible: BrandIcons.available,
    PackageStage.entregado: BrandIcons.receptions,
  };

  /// The colour that fills the block the customer can act on.
  ///
  /// A near-black primary turns into grey when washed, so a brand that pairs
  /// it with a bright secondary lends that one instead.
  static Color readyAccent(BrandTokens tokens) =>
      tokens.primary.computeLuminance() < 0.03 &&
              tokens.secondary.computeLuminance() > 0.2
          ? tokens.secondary
          : tokens.primary;

  @override
  Widget build(BuildContext context) {
    final ready = group.stage == PackageStage.disponible;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (ready) _readyBlock(context) else _row(context),
        if (group.retained != null) _RetainedSubTile(group: group.retained!),
      ],
    );
  }

  Widget _row(BuildContext context) {
    final tokens = context.brand;
    final muted = tokens.readableMuted(tokens.surface);
    return Semantics(
      button: true,
      child: InkWell(
        onTap: group.onOpen,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          constraints: const BoxConstraints(minHeight: 66),
          padding: const EdgeInsets.fromLTRB(11, 10, 9, 10),
          decoration: divided
              ? BoxDecoration(
                  border: Border(top: BorderSide(color: tokens.border)),
                )
              : null,
          child: Row(
            children: [
              _Count(
                count: group.count,
                background: tokens.surfaceAlt,
                foreground: tokens.text,
              ),
              const SizedBox(width: 10),
              Expanded(child: _copy(context, color: tokens.text, muted: muted)),
              const SizedBox(width: 8),
              BrandGlyph(_glyph, size: 22, color: muted),
              const SizedBox(width: 4),
              BrandChevron(color: muted),
            ],
          ),
        ),
      ),
    );
  }

  /// The one state the customer can act on: tinted with the brand, its count
  /// filled, and its actions inside the same block.
  Widget _readyBlock(BuildContext context) {
    final tokens = context.brand;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = readyAccent(tokens);
    final wash = tokens.softAccentPair(
      accent,
      opacity: dark ? 0.16 : (accent == tokens.secondary ? 0.21 : 0.10),
      minimumContrast: 4.5,
    );
    final edge = Color.alphaBlend(
      accent.withValues(alpha: dark ? 0.38 : 0.31),
      tokens.surface,
    );
    final label = wash.foreground;
    final actions = _actions();
    return Container(
      decoration: BoxDecoration(
        color: wash.background,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: edge),
      ),
      padding: const EdgeInsets.only(bottom: 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            child: InkWell(
              onTap: group.onOpen,
              borderRadius: BorderRadius.circular(17),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(11, 13, 9, 10),
                child: Row(
                  children: [
                    _Count(
                      count: group.count,
                      background: accent,
                      foreground: tokens.onAccent(accent),
                      size: 41,
                      fontSize: 25,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _copy(
                        context,
                        color: label,
                        muted: tokens.readableMuted(wash.background),
                        titleSize: 19,
                      ),
                    ),
                    const SizedBox(width: 8),
                    BrandGlyph(_glyph, size: 25, color: label),
                    const SizedBox(width: 4),
                    BrandChevron(color: label),
                  ],
                ),
              ),
            ),
          ),
          if (actions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 11),
              child: _ActionRow(actions: actions),
            ),
        ],
      ),
    );
  }

  List<Widget> _actions() => [
        if (group.onPickup != null)
          BrandPrimaryButton(
            label: 'notificar_retiro'.tr(),
            pill: true,
            fontSize: 12.5,
            verticalPadding: 12,
            onPressed: group.onPickup,
          ),
        if (group.onPay != null)
          BrandOutlineButton(
            label: 'pago_en_linea'.tr(),
            pill: true,
            fontSize: 12.5,
            verticalPadding: 12,
            onPressed: group.onPay,
          ),
        if (group.onDelivery != null)
          BrandOutlineButton(
            label: 'domicilio'.tr(),
            pill: true,
            fontSize: 12.5,
            verticalPadding: 12,
            onPressed: group.onDelivery,
          ),
      ];

  String get _glyph => group.stage == null
      ? BrandIcons.available
      : _glyphs[group.stage] ?? BrandIcons.receptions;

  Widget _copy(
    BuildContext context, {
    required Color color,
    required Color muted,
    double titleSize = 15.5,
  }) {
    final tokens = context.brand;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          (group.stage == null
                  ? 'retiro_notificado_titulo'
                  : group.stage!.labelKey)
              .tr(),
          style: tokens.body(
            titleSize,
            weight: titleSize > 16 ? FontWeight.w800 : FontWeight.w700,
            color: color,
          ),
        ),
        if (group.contents.trim().isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            group.contents,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: tokens.body(11.5, color: muted, height: 1.35),
          ),
        ],
      ],
    );
  }
}

/// Equal-width actions; a third one drops to its own line when a phone is too
/// narrow to fit all three labels side by side.
class _ActionRow extends StatelessWidget {
  const _ActionRow({required this.actions});

  final List<Widget> actions;

  static const _gap = 7.0;
  static const _minWidth = 104.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final perRow = actions.length > 2 &&
                  (constraints.maxWidth - _gap * 2) / 3 < _minWidth
              ? 2
              : actions.length;
          return Column(
            children: [
              for (var start = 0; start < actions.length; start += perRow) ...[
                if (start > 0) const SizedBox(height: _gap),
                Row(
                  children: [
                    for (var index = start;
                        index < start + perRow && index < actions.length;
                        index++) ...[
                      if (index > start) const SizedBox(width: _gap),
                      Expanded(child: actions[index]),
                    ],
                  ],
                ),
              ],
            ],
          );
        },
      );
}

/// Nothing pending: the moment to invite a first order instead of a zero.
class _Empty extends StatelessWidget {
  const _Empty({this.onShowAddress, this.onRefresh, this.refreshing = false});

  final VoidCallback? onShowAddress;
  final VoidCallback? onRefresh;
  final bool refreshing;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const BrandGlyphTile(
              asset: BrandIcons.receptions,
              size: 52,
              glyphSize: 26,
              shape: BoxShape.circle,
            ),
            const SizedBox(width: BrandSpace.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('sin_paquetes_titulo'.tr(), style: tokens.head(18)),
                  const SizedBox(height: 4),
                  Text(
                    'sin_paquetes_cuerpo'.tr(),
                    style:
                        tokens.body(13, color: tokens.textMuted, height: 1.4),
                  ),
                ],
              ),
            ),
            if (onRefresh != null)
              _RefreshAction(onTap: onRefresh!, busy: refreshing),
          ],
        ),
        if (onShowAddress != null) ...[
          const SizedBox(height: BrandSpace.md),
          BrandPrimaryButton(
            label: 'ver_mi_direccion'.tr(),
            pill: true,
            fontSize: 13,
            verticalPadding: 11,
            onPressed: onShowAddress,
          ),
        ],
      ],
    );
  }
}

/// Collapsible receptions summary grouped by macro state.
class ReceptionsGroupCard extends StatefulWidget {
  const ReceptionsGroupCard({
    super.key,
    required this.total,
    required this.children,
    this.initiallyExpanded = false,
  });

  final int total;
  final List<Widget> children;
  final bool initiallyExpanded;

  @override
  State<ReceptionsGroupCard> createState() => _ReceptionsGroupCardState();
}

class _ReceptionsGroupCardState extends State<ReceptionsGroupCard> {
  late bool _open = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    if (widget.total == 0) {
      return const SizedBox.shrink();
    }
    return BrandCard(
      padding: EdgeInsets.zero,
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: _open,
            child: InkWell(
              onTap: () => setState(() => _open = !_open),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: BrandSpace.md,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    const BrandGlyphTile(
                      asset: BrandIcons.receptions,
                      size: 34,
                      glyphSize: 19,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'recepciones'.tr(),
                        style: tokens.body(15, weight: FontWeight.w600),
                      ),
                    ),
                    BrandPill(
                      label: '${widget.total}',
                      background: tokens.surfaceAlt,
                      foreground: tokens.text,
                    ),
                    const SizedBox(width: BrandSpace.xs),
                    Icon(
                      _open ? Icons.expand_less : Icons.expand_more,
                      size: 18,
                      color: tokens.textMuted,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_open)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                BrandSpace.md,
                0,
                BrandSpace.md,
                14,
              ),
              child: Column(children: widget.children),
            ),
        ],
      ),
    );
  }
}

/// Loyalty balance block, rendered only when the brand enables points.
class PointsCard extends StatelessWidget {
  const PointsCard({
    super.key,
    required this.label,
    required this.balance,
    this.onRedeem,
  });

  final String label;
  final String balance;
  final VoidCallback? onRedeem;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    final redeemBackground = Color.lerp(
      tokens.surface,
      tokens.secondary,
      0.22,
    )!;
    final redeemForeground = tokens.accessibleForeground(
      redeemBackground,
      preferred: tokens.primary,
    );
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: const Alignment(-1, -0.4),
          end: const Alignment(1, 0.4),
          colors: [
            Color.lerp(tokens.surface, tokens.secondary, 0.22)!,
            tokens.surface,
          ],
        ),
        border: Border.all(color: tokens.border),
        borderRadius: BorderRadius.circular(tokens.radiusMd),
      ),
      padding: const EdgeInsets.all(BrandSpace.md),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: tokens.body(11, color: tokens.textMuted)),
                const SizedBox(height: 3),
                Text.rich(
                  TextSpan(
                    text: balance,
                    style: tokens.head(22),
                    children: [
                      TextSpan(
                        text: ' ${'pts'.tr()}',
                        style: tokens.body(
                          12,
                          weight: FontWeight.w600,
                          color: tokens.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onRedeem != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: TextButton(
                      onPressed: onRedeem,
                      style: TextButton.styleFrom(
                        foregroundColor: redeemForeground,
                        minimumSize: const Size(44, 44),
                        padding: EdgeInsets.zero,
                        alignment: Alignment.centerLeft,
                        tapTargetSize: MaterialTapTargetSize.padded,
                        textStyle: tokens.body(
                          12,
                          weight: FontWeight.w700,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('canjear'.tr()),
                          const SizedBox(width: 4),
                          const Icon(Icons.arrow_forward_rounded, size: 14),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: tokens.secondary,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.star_outline,
              size: 19,
              color: tokens.onSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Removable chip showing the filter applied to a list.
class BrandFilterChip extends StatelessWidget {
  const BrandFilterChip({
    super.key,
    required this.label,
    required this.onClear,
  });

  final String label;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    return Align(
      alignment: Alignment.centerLeft,
      child: Material(
        color: tokens.surfaceAlt,
        borderRadius: BorderRadius.circular(BrandShape.pill),
        child: InkWell(
          onTap: onClear,
          borderRadius: BorderRadius.circular(BrandShape.pill),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label, style: tokens.body(12, weight: FontWeight.w700)),
                const SizedBox(width: 6),
                Icon(Icons.close, size: 14, color: tokens.text),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
