import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../domain/package_stage.dart';
import '../services/model/recepcion.dart';
import '../theme/brand_config.dart';
import '../navigation/status_column.dart';
import '../theme/brand_tokens.dart';
import 'brand_foundations.dart';
import 'motion_components.dart';

final _missingInvoiceLabel = RegExp(
  r'\b(?:retenid[oa]s?|on hold|sin factura|invoice missing)\b',
  caseSensitive: false,
);

String _packageStatusLabel(String label) {
  if (_missingInvoiceLabel.hasMatch(label)) return 'sin_factura'.tr();
  return switch (label.trim().toUpperCase()) {
    'EN RUTA' => PackageStage.ruta.labelKey.tr(),
    'EN DESTINO' => PackageStage.destino.labelKey.tr(),
    _ => label,
  };
}

/// Resolves the accent that represents a package across every surface.
Color packageAccent(BrandTokens tokens, PackageStage stage, bool retained) {
  if (stage == PackageStage.entregado) {
    return tokens.success;
  }
  return retained ? tokens.warning : tokens.primary;
}

/// Brand header shown on the home tab.
///
/// The gradient runs from `primary` to the derived `headerGradientEnd`, with
/// two translucent discs bleeding past the edges and a rounded skirt that the
/// first content card overlaps.
class BrandHeader extends StatelessWidget {
  const BrandHeader({
    super.key,
    required this.greeting,
    required this.account,
    required this.capabilities,
    this.accountName,
    this.photoUrl = '',
    this.points,
    this.unread = 0,
    this.onMessages,
    this.onAccounts,
    this.onCarnet,
    this.onRefresh,
    this.onContact,
    this.contactIcon = Icons.chat_bubble_outline,
    this.contactMark,
  });

  /// First name of the signed-in customer.
  final String greeting;

  /// Account code shown inside the switcher chip.
  final String account;
  final BrandCapabilities capabilities;
  final String? accountName;

  /// Portrait the customer uploaded from their membership card.
  final String photoUrl;
  final num? points;
  final int unread;
  final VoidCallback? onMessages;
  final VoidCallback? onAccounts;
  final VoidCallback? onCarnet;
  final VoidCallback? onRefresh;

  /// Opens the branch WhatsApp or the brand chat, when either is configured.
  final VoidCallback? onContact;

  /// Mark of the resolved channel, so the button shows what it will open.
  final IconData contactIcon;

  /// Authored mark used in place of [contactIcon] when the destination has one
  /// of its own, as the assistant does.
  final Widget? contactMark;

  String get _initial {
    final source = (accountName?.trim().isNotEmpty ?? false)
        ? accountName!.trim()
        : greeting.trim();
    return source.isEmpty ? '' : source.characters.first.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    return BrandStatusBar(
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(BrandShape.headerSkirt),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: const Alignment(-0.75, -1),
              end: const Alignment(0.75, 1),
              colors: [tokens.primary, tokens.headerGradientEnd],
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                top: -70,
                right: -50,
                child: _Disc(size: 200, color: tokens.headerOverlay(0.12)),
              ),
              Positioned(
                bottom: -90,
                left: -40,
                child: _Disc(size: 190, color: tokens.headerOverlay(0.08)),
              ),
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    BrandSpace.lg,
                    BrandSpace.md,
                    BrandSpace.lg,
                    44,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(child: _identity(tokens)),
                      const SizedBox(width: BrandSpace.xs),
                      _actions(tokens),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _identity(BrandTokens tokens) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Avatar(
            initial: _initial,
            photoUrl: photoUrl,
            onTap: onAccounts,
            tokens: tokens,
          ),
          const SizedBox(width: 11),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'saludo_hola'.tr(),
                  style: tokens.body(
                    12,
                    color: tokens.onPrimary.withValues(alpha: 0.85),
                  ),
                ),
                Text(
                  greeting,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tokens.head(18, color: tokens.onPrimary, height: 1.15),
                ),
                if (account.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  _AccountChip(
                    code: account,
                    onTap: onAccounts,
                    tokens: tokens,
                  ),
                ],
                if (capabilities.points && points != null) ...[
                  const SizedBox(height: BrandSpace.xs),
                  Text(
                    '$points',
                    style: tokens.head(22, color: tokens.onPrimary),
                  ),
                ],
              ],
            ),
          ),
        ],
      );

  Widget _actions(BrandTokens tokens) => BrandHeaderActions(
        unread: unread,
        onMessages: onMessages,
        onCarnet: onCarnet,
        onRefresh: onRefresh,
        onContact: onContact,
        contactIcon: contactIcon,
        contactMark: contactMark,
      );
}

/// The header's action cluster, shared by the expanded home panel and the
/// compact bar it collapses into, so the same taps survive the transition.
class BrandHeaderActions extends StatelessWidget {
  const BrandHeaderActions({
    super.key,
    this.unread = 0,
    this.onMessages,
    this.onCarnet,
    this.onRefresh,
    this.onContact,
    this.contactIcon = Icons.chat_bubble_outline,
    this.contactMark,
  });

  final int unread;
  final VoidCallback? onMessages;
  final VoidCallback? onCarnet;
  final VoidCallback? onRefresh;
  final VoidCallback? onContact;
  final IconData contactIcon;

  /// Authored mark used in place of [contactIcon] when the destination has one.
  final Widget? contactMark;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (onRefresh != null)
          _HeaderButton(
            icon: Icons.refresh,
            onTap: onRefresh,
            tokens: tokens,
            semanticLabel: 'refrescar'.tr(),
          ),
        if (onContact != null) ...[
          const SizedBox(width: 6),
          _HeaderButton(
            icon: contactIcon,
            mark: contactMark,
            onTap: onContact,
            tokens: tokens,
            semanticLabel:
                contactMark == null ? 'escribenos'.tr() : 'asistente'.tr(),
          ),
        ],
        if (onCarnet != null) ...[
          const SizedBox(width: 6),
          _HeaderButton(
            icon: Icons.badge_outlined,
            onTap: onCarnet,
            tokens: tokens,
            semanticLabel: 'carnet_membresia'.tr(),
          ),
        ],
        if (onMessages != null) ...[
          const SizedBox(width: 6),
          _HeaderButton(
            icon: Icons.notifications_none,
            onTap: onMessages,
            tokens: tokens,
            badge: unread,
            semanticLabel: 'sus_mensajes'.tr(),
          ),
        ],
      ],
    );
  }
}

class _Disc extends StatelessWidget {
  const _Disc({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
}

class _Avatar extends StatelessWidget {
  const _Avatar({
    required this.initial,
    required this.tokens,
    this.photoUrl = '',
    this.onTap,
  });

  final String initial;
  final BrandTokens tokens;

  /// The same portrait the membership card shows, when the customer set one.
  final String photoUrl;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final hasPhoto = photoUrl.trim().isNotEmpty;
    return Semantics(
      button: onTap != null,
      label: 'sus_cuentas'.tr(),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 42,
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: tokens.headerOverlay(0.22),
            shape: BoxShape.circle,
            border: Border.all(color: tokens.headerOverlay(0.45), width: 1.5),
            image: hasPhoto
                ? DecorationImage(
                    image: NetworkImage(photoUrl),
                    fit: BoxFit.cover,
                  )
                : null,
          ),
          child: hasPhoto
              ? null
              : Text(
                  initial,
                  style: tokens.head(15, color: tokens.onPrimary),
                ),
        ),
      ),
    );
  }
}

class _AccountChip extends StatelessWidget {
  const _AccountChip({required this.code, required this.tokens, this.onTap});

  final String code;
  final BrandTokens tokens;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: tokens.headerOverlay(0.2),
            borderRadius: BorderRadius.circular(BrandShape.pill),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  code,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tokens.body(
                    14,
                    weight: FontWeight.w700,
                    color: tokens.onPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.keyboard_arrow_down,
                size: 16,
                color: tokens.onPrimary,
              ),
            ],
          ),
        ),
      );
}

class _HeaderButton extends StatelessWidget {
  const _HeaderButton({
    required this.icon,
    required this.tokens,
    required this.semanticLabel,
    this.mark,
    this.onTap,
    this.badge = 0,
  });

  final IconData icon;

  /// Drawn instead of [icon] when the destination ships its own mark.
  final Widget? mark;
  final BrandTokens tokens;
  final String semanticLabel;
  final VoidCallback? onTap;
  final int badge;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: semanticLabel,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: tokens.headerOverlay(0.18),
                      shape: BoxShape.circle,
                    ),
                    child:
                        mark ?? Icon(icon, size: 18, color: tokens.onPrimary),
                  ),
                  if (badge > 0)
                    Positioned(
                      top: -2,
                      right: -2,
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 15),
                        height: 15,
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: tokens.danger,
                          borderRadius: BorderRadius.circular(BrandShape.pill),
                        ),
                        child: Text(
                          '$badge',
                          style: tokens.body(
                            9,
                            weight: FontWeight.w700,
                            color: tokens.onAccent(tokens.danger),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
}

/// Header for tab roots and stacked screens.
///
/// Renders as a brand band rather than a Material app bar so the title
/// typography and the status-bar inset match the design reference. It wears the
/// same skin as [BrandHeader] — the `primary` to `headerGradientEnd` gradient,
/// the two translucent discs and the rounded skirt — so every screen reads as
/// the same surface as home rather than as a flat bar bolted on top of it.
class ScreenHeader extends StatefulWidget implements PreferredSizeWidget {
  const ScreenHeader({
    super.key,
    required this.title,
    this.onBack,
    this.trailing,
    this.titleSize = 20,
    this.onSearchChanged,
    this.searchHint,
  });

  /// Root headers of a tab use the larger 24pt title.
  const ScreenHeader.tab({
    super.key,
    required this.title,
    this.trailing,
    this.onSearchChanged,
    this.searchHint,
  })  : onBack = null,
        titleSize = 24;

  final String title;
  final VoidCallback? onBack;
  final Widget? trailing;
  final double titleSize;

  /// Supplying this adds a search action that replaces the title with an
  /// inline field, so filtering never costs the customer a row of screen.
  final ValueChanged<String>? onSearchChanged;
  final String? searchHint;

  /// Height of the band below the status bar.
  ///
  /// The action row is pinned to the 44pt minimum target rather than letting a
  /// Material icon button stretch it to its default 48 — the extra 4 read as
  /// slack under the title, which is centred in the same row.
  static const double _actionRowHeight = 44;

  /// Room reserved under the action row for the skirt to curve away in.
  ///
  /// Without it the title sits on the curve: the corners cut in level with the
  /// text, and the band reads as clipped rather than as a shape.
  static const double _skirtSlack = 12;

  /// Band height of a tab header carrying actions, below the status bar. Lets
  /// a screen line something else up with the bar without building one.
  static const double tabBandHeight =
      BrandSpace.xs + _actionRowHeight + BrandSpace.xxs + _skirtSlack;

  /// How far a full-bleed element has to rise for the skirt's corners to show
  /// it instead of the page behind them.
  ///
  /// A map or a banner that begins exactly where the header ends leaves a pale
  /// wedge in each corner, because the curve has already turned away by then.
  static const double skirtOverlap = BrandShape.headerSkirt;

  /// Room a tab header takes from the top of the screen, status-bar inset
  /// included, for a screen that paints its own content behind it.
  static double tabHeight(BuildContext context) =>
      MediaQuery.paddingOf(context).top + tabBandHeight;

  @override
  Size get preferredSize => Size.fromHeight(
        BrandSpace.xs +
            (onBack != null || trailing != null || onSearchChanged != null
                ? _actionRowHeight
                : titleSize * 1.5) +
            BrandSpace.xxs +
            _skirtSlack,
      );

  @override
  State<ScreenHeader> createState() => _ScreenHeaderState();
}

class _ScreenHeaderState extends State<ScreenHeader> {
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  bool _searching = false;

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _openSearch() {
    setState(() => _searching = true);
    _searchFocus.requestFocus();
  }

  void _closeSearch() {
    _searchController.clear();
    widget.onSearchChanged?.call('');
    _searchFocus.unfocus();
    setState(() => _searching = false);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    final onBack = widget.onBack;
    final trailing = widget.trailing;
    final rowHeight = widget.preferredSize.height -
        BrandSpace.xs -
        BrandSpace.xxs -
        ScreenHeader._skirtSlack;
    // The slack under the row balances the clock above it. With the clock at
    // the side, as on iPhone Duo, nothing is above and the row is centred.
    final slackAbove = StatusColumn.clockIsAside(context)
        ? (ScreenHeader._skirtSlack + BrandSpace.xxs - BrandSpace.xs) / 2
        : 0.0;
    return BrandStatusBar(
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(BrandShape.headerSkirt),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: const Alignment(-0.75, -1),
              end: const Alignment(0.75, 1),
              colors: [tokens.primary, tokens.headerGradientEnd],
            ),
          ),
          child: Stack(
            children: [
              // Same two discs as the home header, sunk further past the edges so
              // a band this short shows the curve of each rather than the whole
              // circle.
              Positioned(
                top: -110,
                right: -50,
                child: _Disc(size: 200, color: tokens.headerOverlay(0.12)),
              ),
              Positioned(
                bottom: -130,
                left: -40,
                child: _Disc(size: 190, color: tokens.headerOverlay(0.08)),
              ),
              // Transparent so the gradient shows through, and present so the
              // search button still has a Material to ink over.
              Material(
                type: MaterialType.transparency,
                child: SafeArea(
                  bottom: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          BrandSpace.lg,
                          BrandSpace.xs + slackAbove,
                          BrandSpace.lg,
                          BrandSpace.xxs +
                              ScreenHeader._skirtSlack -
                              slackAbove,
                        ),
                        // Pinned so a Material icon button cannot stretch the row past
                        // what preferredSize reserved.
                        child: SizedBox(
                          height: rowHeight,
                          child: Row(
                            children: [
                              if (onBack != null) ...[
                                Semantics(
                                  button: true,
                                  label: 'atras'.tr(),
                                  child: GestureDetector(
                                    onTap: onBack,
                                    behavior: HitTestBehavior.opaque,
                                    child: SizedBox(
                                      width: 44,
                                      height: 44,
                                      child: Icon(
                                        Icons.arrow_back_ios_new,
                                        size: 20,
                                        color: tokens.onPrimary,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: BrandSpace.xxs),
                              ],
                              Expanded(
                                child: _searching
                                    ? _SearchField(
                                        controller: _searchController,
                                        focusNode: _searchFocus,
                                        hint:
                                            widget.searchHint ?? 'buscar'.tr(),
                                        onChanged: widget.onSearchChanged!,
                                      )
                                    : Text(
                                        widget.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: tokens.head(
                                          widget.titleSize,
                                          color: tokens.onPrimary,
                                        ),
                                      ),
                              ),
                              if (widget.onSearchChanged != null)
                                IconButton(
                                  onPressed:
                                      _searching ? _closeSearch : _openSearch,
                                  icon: Icon(
                                    _searching ? Icons.close : Icons.search,
                                    color: tokens.onPrimary,
                                  ),
                                  tooltip: 'buscar'.tr(),
                                ),
                              if (trailing != null && !_searching) trailing,
                            ],
                          ),
                        ),
                      ),
                    ],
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

/// Inline search field that takes over the header title.
class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.focusNode,
    required this.hint,
    required this.onChanged,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    return TextField(
      controller: controller,
      focusNode: focusNode,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      cursorColor: tokens.onPrimary,
      style: tokens.body(
        16,
        weight: FontWeight.w600,
        color: tokens.onPrimary,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: tokens.body(
          16,
          color: tokens.onPrimary.withValues(alpha: 0.6),
        ),
        filled: false,
        isDense: true,
        contentPadding: EdgeInsets.zero,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
      ),
    );
  }
}

/// Floating navigation dock.
///
/// The design reference raises the home button above the bar; here it sits
/// inside the container instead, so the dock reads as one solid piece and
/// nothing overlaps the content scrolling underneath.
class BrandTabBar extends StatelessWidget {
  const BrandTabBar({
    super.key,
    required this.modules,
    required this.index,
    required this.onTap,
    required this.logoMark,
    this.logoMarkTint,
    this.trailing,
    this.trailingGap,
    this.axis = Axis.horizontal,
  });

  final List<TabModule> modules;
  final int index;
  final ValueChanged<int> onTap;

  /// Brand mark shown at the centre, as the original tab bar did. Falls back
  /// to the package glyph when a brand ships no icon.
  final String logoMark;

  /// Optional brand-configured tint for the central mark.
  final Color? logoMarkTint;

  /// Utility action displayed beside, but outside, the navigation dock.
  final Widget? trailing;

  /// Space between the dock and the trailing action. A trailing action that
  /// paints wider than its slot — artwork with no button under it — asks for
  /// less, so the dock keeps the width instead of spending it on a gap that
  /// the artwork covers anyway.
  final double? trailingGap;

  /// Vertical when the dock stands in a side column instead of floating at the
  /// bottom. The column owns the insets then, so the dock adds none.
  final Axis axis;

  /// Height of the row that holds every destination.
  static const double _rowHeight = 52;

  /// Visual size of every non-home destination glyph.
  static const double _destinationGlyphSize = 34;

  /// Gap between the dock and the home indicator. Small on purpose: the safe
  /// area already keeps the dock clear of the indicator, so anything more just
  /// reads as dead space under the bar.
  static const double _bottomGap = 10;

  /// Bottom inset a scrolling screen must reserve so its last row clears the
  /// floating dock, including the home indicator area.
  static const double height = 108;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    final homeIndex = modules.indexOf(TabModule.home);
    if (axis == Axis.vertical) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _dock(
            tokens,
            padding: const EdgeInsets.symmetric(
              horizontal: 6,
              vertical: BrandSpace.xs,
            ),
            child: SizedBox(
              width: _rowHeight,
              height: _rowHeight * modules.length,
              child: _slots(context, _rowHeight * modules.length, homeIndex),
            ),
          ),
          if (trailing != null) ...[
            SizedBox(height: trailingGap ?? BrandSpace.sm),
            SizedBox.square(dimension: 56, child: trailing),
          ],
        ],
      );
    }
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          BrandSpace.sm,
          0,
          BrandSpace.sm,
          _bottomGap,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final hasTrailing = trailing != null;
            final compact = hasTrailing && constraints.maxWidth < 324;
            final dock = _dock(
              tokens,
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 0 : BrandSpace.xs,
                vertical: 6,
              ),
              child: SizedBox(
                height: _rowHeight,
                child: LayoutBuilder(
                  builder: (context, inner) =>
                      _slots(context, inner.maxWidth, homeIndex),
                ),
              ),
            );
            if (!hasTrailing) {
              return dock;
            }
            return Row(
              children: [
                Expanded(child: dock),
                SizedBox(
                  width:
                      trailingGap ?? (compact ? BrandSpace.xs : BrandSpace.sm),
                ),
                SizedBox.square(dimension: 56, child: trailing),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _dock(
    BrandTokens tokens, {
    required EdgeInsets padding,
    required Widget child,
  }) =>
      Container(
        key: const ValueKey('brand-tab-dock'),
        decoration: BoxDecoration(
          color: tokens.surface,
          border: Border.all(color: tokens.border),
          borderRadius: BorderRadius.circular(BrandShape.tabDock),
          boxShadow: BrandElevation.dock,
        ),
        padding: padding,
        child: child,
      );

  /// Equal slots, with a soft block that slides behind the open glyph.
  Widget _slots(BuildContext context, double extent, int homeIndex) {
    final tokens = context.brand;
    final vertical = axis == Axis.vertical;
    final slotExtent = extent / modules.length;
    final pillExtent = math.min(slotExtent, _rowHeight);
    final pillStart = slotExtent * index + (slotExtent - pillExtent) / 2;
    final duration = brandMotion(context, const Duration(milliseconds: 280));
    return Stack(
      children: [
        AnimatedPositioned(
          duration: duration,
          curve: Curves.easeOutCubic,
          left: vertical ? 0 : pillStart,
          right: vertical ? 0 : null,
          width: vertical ? null : pillExtent,
          top: vertical ? pillStart : 0,
          bottom: vertical ? null : 0,
          height: vertical ? pillExtent : null,
          // Home has its own ring, so the block fades away behind it.
          child: AnimatedOpacity(
            duration: duration,
            opacity: index == homeIndex ? 0 : 1,
            child: DecoratedBox(
              key: const ValueKey('brand-tab-pill'),
              decoration: BoxDecoration(
                color: tokens.softAccentPair(tokens.primary).background,
                borderRadius: BorderRadius.circular(BrandShape.tabPill),
              ),
            ),
          ),
        ),
        Flex(
          direction: axis,
          children: [
            for (var slot = 0; slot < modules.length; slot++)
              Expanded(
                key: ValueKey('brand-tab-slot-$slot'),
                child: slot == homeIndex
                    ? Center(
                        child: _HomeButton(
                          selected: slot == index,
                          logoMark: logoMark,
                          logoMarkTint: logoMarkTint,
                          onTap: () => onTap(slot),
                        ),
                      )
                    : _TabButton(
                        module: modules[slot],
                        selected: slot == index,
                        onTap: () => onTap(slot),
                      ),
              ),
          ],
        ),
      ],
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.module,
    required this.selected,
    required this.onTap,
  });

  final TabModule module;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    final color = selected
        ? tokens.softAccentPair(tokens.primary).foreground
        : tokens.readableMuted(tokens.surface);
    const size = BrandTabBar._destinationGlyphSize;
    return Semantics(
      button: true,
      selected: selected,
      label: _tabLabel(module),
      excludeSemantics: true,
      onTap: onTap,
      child: InkResponse(
        onTap: onTap,
        radius: 32,
        child: SizedBox(
          height: BrandTabBar._rowHeight,
          child: Center(
            child: module == TabModule.more
                ? BrandMoreGlyph(color: color, size: size)
                : BrandGlyph(_tabGlyph(module), color: color, size: size),
          ),
        ),
      ),
    );
  }
}

class _HomeButton extends StatelessWidget {
  const _HomeButton({
    required this.selected,
    required this.logoMark,
    required this.logoMarkTint,
    required this.onTap,
  });

  final bool selected;
  final String logoMark;
  final Color? logoMarkTint;
  final VoidCallback onTap;

  static const _size = 52.0;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    return Semantics(
      button: true,
      selected: selected,
      label: 'mi_courier'.tr(),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: _size,
          height: _size,
          alignment: Alignment.center,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: logoMark.isEmpty ? null : tokens.logoBackdrop,
            gradient: logoMark.isEmpty
                ? LinearGradient(
                    begin: const Alignment(-0.6, -1),
                    end: const Alignment(0.6, 1),
                    colors: [tokens.primary, tokens.headerGradientEnd],
                  )
                : null,
            border: Border.all(
              color: selected ? tokens.primary : tokens.border,
              width: selected ? 2 : 1,
            ),
            boxShadow: BrandElevation.homeButton(tokens.primary),
          ),
          child: logoMark.isEmpty
              ? BrandGlyph(
                  BrandIcons.receptions,
                  color: tokens.onPrimary,
                  size: 25,
                )
              : ClipOval(
                  child: Image.asset(
                    logoMark,
                    fit: BoxFit.contain,
                    color: logoMarkTint,
                    colorBlendMode: BlendMode.srcIn,
                  ),
                ),
        ),
      ),
    );
  }
}

/// One entry of the home quick action grid.
class QuickAction {
  const QuickAction({
    required this.label,
    required this.icon,
    required this.onTap,
    this.enabled = true,
    String? shortLabel,
  }) : tileLabel = shortLabel ?? label;

  final String label;

  /// What the action is called where a tile leaves no room for [label].
  final String tileLabel;

  /// Path of the brand glyph rendered as a tinted mask.
  final String icon;
  final VoidCallback onTap;
  final bool enabled;
}

/// Quick actions as a plain list: mark, label and a disclosure.
///
/// A list beats the old two-column grid here because these are destinations,
/// not tiles worth equal visual weight, and it scans in one column with the
/// rest of the screen.
class QuickActionList extends StatelessWidget {
  const QuickActionList({super.key, required this.actions});

  final List<QuickAction> actions;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    final visible = actions.where((action) => action.enabled).toList();
    if (visible.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final action in visible)
          BrandCard(
            onTap: action.onTap,
            margin: const EdgeInsets.only(bottom: BrandSpace.xs),
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 7,
            ),
            child: Semantics(
              button: true,
              child: Row(
                children: [
                  BrandActionGlyph(asset: action.icon),
                  const SizedBox(width: BrandSpace.sm),
                  Expanded(
                    child: Text(
                      action.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tokens.body(14, weight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: BrandSpace.xs),
                  const BrandChevron(),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Two-column grid of quick actions, filtered by capability.
class QuickActionGrid extends StatelessWidget {
  const QuickActionGrid({super.key, required this.actions});

  final List<QuickAction> actions;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    final visible = actions.where((action) => action.enabled).toList();
    if (visible.isEmpty) {
      return const SizedBox.shrink();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 10.0;
        final width = (constraints.maxWidth - gap) / 2;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final action in visible)
              SizedBox(
                width: width,
                child: Semantics(
                  button: true,
                  label: action.label,
                  child: BrandCard(
                    onTap: action.onTap,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        BrandActionGlyph(asset: action.icon),
                        const SizedBox(height: 10),
                        Text(
                          action.label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: tokens.body(13, weight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Single source of the label and colour of a package state.
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.stage,
    this.retained = false,
    this.available = false,
    this.label,
  }) : _soft = false;

  /// Tinted variant used inside list cards.
  const StatusBadge.soft({
    super.key,
    required this.stage,
    this.retained = false,
    this.available = false,
    this.label,
  }) : _soft = true;

  final PackageStage stage;
  final bool retained;
  final bool available;

  /// The operation's own wording for the state, shown verbatim when there is
  /// one. The macro stage still picks the colour, but it never gets to
  /// contradict the backend: it knows four steps, the operation has dozens.
  /// Availability takes priority when the API also leaves retention flagged.
  final String? label;
  final bool _soft;

  bool get _isAvailable => available || stage == PackageStage.disponible;
  bool get _isRetained => retained && !available;

  String get labelKey {
    if (stage == PackageStage.entregado) return 'entregado';
    if (_isAvailable && _isRetained) return 'sin_factura';
    if (_isAvailable) return PackageStage.disponible.labelKey;
    return stage.labelKey;
  }

  Color _fill(BrandTokens tokens) {
    if (stage == PackageStage.entregado) return tokens.success;
    if (_isAvailable && _isRetained) return tokens.warning;
    if (_isAvailable) return tokens.primary;
    return tokens.surfaceAlt;
  }

  /// The state in words, as every screen must say it.
  String get text {
    final sourceLabel = label?.trim() ?? '';
    final prematureAvailability = !available &&
        stage != PackageStage.disponible &&
        stage != PackageStage.entregado &&
        PackageStatusMapper.isAvailabilityStatus(sourceLabel);
    final useLabel = !prematureAvailability &&
        !(available &&
            (retained || _missingInvoiceLabel.hasMatch(sourceLabel))) &&
        sourceLabel.isNotEmpty;
    return useLabel ? _packageStatusLabel(sourceLabel) : labelKey.tr();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    final fill = _fill(tokens);
    final neutral = fill == tokens.surfaceAlt;

    if (_soft) {
      final accent = neutral ? tokens.textMuted : fill;
      final colors = tokens.softAccentPair(
        accent,
        opacity: 0.14,
        minimumContrast: 4.5,
      );
      return BrandPill(
        label: text,
        background: colors.background,
        foreground: colors.foreground,
        uppercase: true,
        fontSize: 10,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      );
    }
    return BrandPill(
      label: text,
      background: fill,
      foreground: neutral ? tokens.text : tokens.onAccent(fill),
      fontSize: 11,
    );
  }
}

/// Four-segment progress rail drawn inside a package card.
class StageRail extends StatelessWidget {
  const StageRail({super.key, required this.stage, this.retained = false});

  final PackageStage stage;
  final bool retained;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    final accent = packageAccent(tokens, stage, retained);
    final visibleAccent = tokens.accessibleForeground(
      tokens.surface,
      preferred: accent,
      minimumContrast: 3,
    );
    final active = stage == PackageStage.entregado ? 3 : stage.index;
    return Row(
      children: [
        for (var index = 0; index < 4; index++) ...[
          if (index > 0) const SizedBox(width: 5),
          Container(
            width: index == active ? 22 : 14,
            height: 4,
            decoration: BoxDecoration(
              color: index <= active ? visibleAccent : tokens.border,
              borderRadius: BorderRadius.circular(BrandShape.rail),
            ),
          ),
        ],
      ],
    );
  }
}

/// Four labelled macro steps shown on the package detail screen.
class MacroStepper extends StatelessWidget {
  const MacroStepper({super.key, required this.stage});

  final PackageStage stage;

  static const _glyphs = [
    BrandIcons.received,
    BrandIcons.shipped,
    BrandIcons.atDestination,
    BrandIcons.available,
  ];

  static const _stages = [
    PackageStage.origen,
    PackageStage.ruta,
    PackageStage.destino,
    PackageStage.disponible,
  ];

  static const _circle = 44.0;
  static const _labelSize = 12.0;

  @override
  Widget build(BuildContext context) {
    final delivered = stage == PackageStage.entregado;
    final active = delivered ? 3 : stage.index;
    return LayoutBuilder(builder: (context, constraints) {
      final largeText = MediaQuery.textScalerOf(context).scale(_labelSize) > 16;
      final inline = !largeText && constraints.maxWidth >= 280;
      return TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: active.toDouble()),
        duration: brandMotion(
          context,
          Duration(milliseconds: 300 + 250 * active),
        ),
        curve: Curves.easeInOutCubic,
        builder: (context, reached, _) {
          Widget step(int index) => Expanded(
                child: _MacroStep(
                  glyph: _glyphs[index],
                  label: (index == 3 && delivered
                          ? PackageStage.entregado.labelKey
                          : _stages[index].labelKey)
                      .tr(),
                  // The circle fills as the line arrives, not after it.
                  filled: index == 0
                      ? 1
                      : ((reached - index) * 4 + 1).clamp(0.0, 1.0),
                  current: index == active,
                  success: index == 3 && delivered,
                ),
              );
          if (inline) {
            return Stack(
              children: [
                Positioned(
                  top: _circle / 2 - 2,
                  left: constraints.maxWidth / 8,
                  right: constraints.maxWidth / 8,
                  child: _JourneyLine(progress: reached / 3),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [for (var i = 0; i < 4; i++) step(i)],
                ),
              ],
            );
          }
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final row in const [0, 2]) ...[
                if (row > 0) const SizedBox(height: BrandSpace.md),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [step(row), step(row + 1)],
                ),
              ],
            ],
          );
        },
      );
    });
  }
}

/// The road between the four steps, filled up to where the package is.
class _JourneyLine extends StatelessWidget {
  const _JourneyLine({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    return ClipRRect(
      borderRadius: BorderRadius.circular(BrandShape.rail),
      child: SizedBox(
        height: 4,
        child: ColoredBox(
          color: tokens.border,
          child: FractionallySizedBox(
            alignment: AlignmentDirectional.centerStart,
            widthFactor: progress.clamp(0.0, 1.0),
            child: ColoredBox(color: tokens.primary),
          ),
        ),
      ),
    );
  }
}

class _MacroStep extends StatelessWidget {
  const _MacroStep({
    required this.glyph,
    required this.label,
    required this.filled,
    required this.current,
    required this.success,
  });

  final String glyph;
  final String label;

  /// From 0, still ahead, to 1, reached.
  final double filled;
  final bool current;
  final bool success;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    final accent = success ? tokens.success : tokens.primary;
    return Column(
      children: [
        Container(
          width: MacroStepper._circle,
          height: MacroStepper._circle,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Color.lerp(tokens.surfaceAlt, accent, filled),
            boxShadow: current
                ? [
                    BoxShadow(
                      color: tokens.timelineGlow(accent),
                      spreadRadius: 6 * filled,
                    ),
                  ]
                : null,
          ),
          child: BrandGlyph(
            glyph,
            size: 25,
            color: filled > 0.5
                ? tokens.onAccent(accent)
                : tokens.readableMuted(tokens.surfaceAlt),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          label,
          textAlign: TextAlign.center,
          style: tokens.body(
            MacroStepper._labelSize,
            weight: current ? FontWeight.w700 : FontWeight.w500,
            color: current ? tokens.text : tokens.readableMuted(tokens.surface),
            height: 1.2,
          ),
        ),
      ],
    );
  }
}

/// Package summary row used by every list of receptions.
///
/// The reception id is the number the counter, the invoice and the support
/// chat all speak, so it leads the card and is always drawn. The carrier
/// tracking number is useful but secondary: it is shown under the meta line
/// when the operation has one, and never replaces the id.
class PackageCard extends StatelessWidget {
  const PackageCard({
    super.key,
    required this.package,
    this.onTap,
    this.currency = r'$',
    this.showChevron = false,
    this.showAmount = true,
  });

  final Recepcion package;
  final VoidCallback? onTap;
  final String currency;
  final bool showChevron;
  final bool showAmount;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    final status = PackageStatusMapper.map(
      status: package.estatus,
      isAvailable: package.disponible,
      progress: package.progreso,
    );
    final title =
        package.contenido.isEmpty ? package.suplidor : package.contenido;
    final meta = [
      if (package.suplidor.isNotEmpty) package.suplidor,
      if (package.totalPeso.isNotEmpty) '${package.totalPeso} ${'lbs'.tr()}',
      if (package.fecha.isNotEmpty) package.fecha,
    ].join(' · ');

    final id = package.recepcionID.trim();
    final tracking = package.numeroRastreo.trim();
    // The id owns the lead slot. Only a reception that arrived without one
    // falls back to the tracking number, and then the tracking row would just
    // repeat it, so it is dropped.
    final leadId = id.isEmpty ? tracking : id;
    final showTracking = tracking.isNotEmpty && tracking != leadId;

    return BrandCard(
      onTap: onTap,
      shadow: true,
      padding: const EdgeInsets.all(15),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // A Wrap, not a Row: the id is what the counter asks for, so
                // it is never allowed to shrink or ellipsize. When the state
                // label is long enough that both do not fit, the badge drops
                // to its own line instead of squeezing the id.
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: BrandSpace.xs,
                  runSpacing: 6,
                  children: [
                    if (leadId.isNotEmpty) ReceptionIdChip(id: leadId),
                    StatusBadge.soft(
                      stage: status.stage,
                      retained: package.retenido,
                      available: package.disponible,
                      label: package.estatus,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: tokens.body(16, weight: FontWeight.w700),
                      ),
                    ),
                    if (showAmount) ...[
                      const SizedBox(width: 10),
                      Text(
                        '$currency${package.totalNeto}',
                        style: tokens.body(15, weight: FontWeight.w700),
                      ),
                    ],
                  ],
                ),
                if (meta.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tokens.body(12, color: tokens.textMuted),
                  ),
                ],
                if (showTracking) ...[
                  const SizedBox(height: 5),
                  TrackingLine(number: tracking),
                ],
                const SizedBox(height: BrandSpace.sm),
                StageRail(stage: status.stage, retained: package.estaRetenido),
              ],
            ),
          ),
          if (showChevron) ...[
            const SizedBox(width: BrandSpace.xs),
            const BrandChevron(),
          ],
        ],
      ),
    );
  }
}

/// The reception id, drawn as a tinted tag so it reads as the handle of the
/// package rather than as one more line of grey meta text.
///
/// The id is what the courier's counter, invoice and support chat all use to
/// find a package, so it is always shown in full. A value too long for one
/// line wraps inside the tag; it is never shortened with an ellipsis.
class ReceptionIdChip extends StatelessWidget {
  const ReceptionIdChip({super.key, required this.id, this.fontSize = 12});

  final String id;

  /// Raised on detail screens, where the id is the heading of the card.
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    final colors = tokens.softAccentPair(
      tokens.primary,
      opacity: 0.12,
      minimumContrast: 4.5,
    );
    return Semantics(
      label: '${'recepcion_id'.tr()} $id',
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.background,
          borderRadius: BorderRadius.circular(BrandShape.pill),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Text(
            id,
            style: tokens.body(
              fontSize,
              weight: FontWeight.w700,
              color: colors.foreground,
              letterSpacing: 0.2,
            ),
          ),
        ),
      ),
    );
  }
}

/// Carrier tracking number, kept under the meta line and clearly labelled so
/// it is never mistaken for the reception id above it.
class TrackingLine extends StatelessWidget {
  const TrackingLine({super.key, required this.number});

  final String number;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    final style = tokens.body(11, color: tokens.textMuted);
    return Semantics(
      label: '${'numero_rastreo'.tr()} $number',
      excludeSemantics: true,
      child: Row(
        children: [
          Icon(
            Icons.local_shipping_outlined,
            size: 13,
            color: tokens.textMuted,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              number,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style.copyWith(letterSpacing: 0.2),
            ),
          ),
        ],
      ),
    );
  }
}

/// Says a backend date the way a person would.
///
/// Every brand answers with `2026.12.21 | 05:18:26 PM` or only its first half.
/// Anything else is shown as it came, because a wrong date is worse than an
/// ugly one.
String readableDate(BuildContext context, String source) {
  final parts = source.split('|').map((part) => part.trim()).toList();
  final day = DateFormat('yyyy.MM.dd', 'en_US').tryParseStrict(parts.first);
  if (day == null || parts.length > 2) {
    return source;
  }
  final locale = Localizations.localeOf(context).toLanguageTag();
  final date = DateFormat.yMMMd(locale).format(day);
  if (parts.length == 1) {
    return date;
  }
  final time = DateFormat('hh:mm:ss a', 'en_US').tryParseStrict(parts.last) ??
      DateFormat('hh:mm a', 'en_US').tryParseStrict(parts.last);
  return time == null
      ? source
      : '$date · ${DateFormat('h:mm a', locale).format(time)}';
}

/// Vertical event rail; the newest event carries the accent glow.
class EventTimeline extends StatelessWidget {
  const EventTimeline({
    super.key,
    required this.events,
    required this.stage,
    this.retained = false,
    this.dotSize = 14,
    this.spacing = 20,
    this.revealAfter,
  });

  final List<Historia> events;
  final PackageStage stage;
  final bool retained;
  final double dotSize;
  final double spacing;

  /// When set, the events come in one after the other once this has passed.
  final Duration? revealAfter;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    final accent = packageAccent(tokens, stage, retained);
    final sorted = [...events]
      ..sort((a, b) => _safeDate(b).compareTo(_safeDate(a)));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var index = 0; index < sorted.length; index++)
          if (revealAfter case final start?)
            BrandManifestReveal(
              delay: start + Duration(milliseconds: 70 * math.min(index, 6)),
              child: _event(context, sorted, index, accent),
            )
          else
            _event(context, sorted, index, accent),
      ],
    );
  }

  Widget _event(
    BuildContext context,
    List<Historia> sorted,
    int index,
    Color accent,
  ) {
    final tokens = context.brand;
    final event = sorted[index];
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TimelineRail(
            accent: accent,
            first: index == 0,
            last: index == sorted.length - 1,
            dotSize: dotSize,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: spacing),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (event.nombreEstatus.isEmpty
                            ? event.ciudad
                            : event.nombreEstatus)
                        .trim(),
                    style: index == 0
                        ? tokens.body(16, weight: FontWeight.w700)
                        : tokens.body(15, weight: FontWeight.w500),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    readableDate(context, event.fecha),
                    style: tokens.body(
                      13,
                      color: tokens.readableMuted(tokens.bg),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimelineRail extends StatelessWidget {
  const _TimelineRail({
    required this.accent,
    required this.first,
    required this.last,
    required this.dotSize,
  });

  final Color accent;
  final bool first;
  final bool last;
  final double dotSize;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    return SizedBox(
      width: dotSize + 10,
      child: Column(
        children: [
          const SizedBox(height: 2),
          Container(
            width: dotSize,
            height: dotSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: first ? accent : tokens.surface,
              border: Border.all(
                color: first ? accent : tokens.border,
                width: 2,
              ),
              boxShadow: first
                  ? [
                      BoxShadow(
                        color: tokens.timelineGlow(accent),
                        spreadRadius: 5,
                      ),
                    ]
                  : null,
            ),
          ),
          if (!last)
            Expanded(
              child: Container(
                width: 2,
                constraints: const BoxConstraints(minHeight: 24),
                color: tokens.border,
              ),
            ),
        ],
      ),
    );
  }
}

/// Selectable availability row; retained packages are dimmed and locked.
class SelectableRow extends StatelessWidget {
  const SelectableRow({
    super.key,
    required this.package,
    required this.checked,
    required this.onToggle,
    this.onOpen,
    this.currency = r'$',
  });

  final Recepcion package;
  final bool checked;
  final ValueChanged<bool> onToggle;
  final VoidCallback? onOpen;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    final locked = package.estaRetenido;
    return BrandCard(
      opacity: locked ? 0.75 : 1,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                checked: checked,
                enabled: !locked,
                label: package.contenido,
                child: GestureDetector(
                  onTap: locked ? null : () => onToggle(!checked),
                  behavior: HitTestBehavior.opaque,
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Center(
                      child: Container(
                        width: 22,
                        height: 22,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: checked && !locked
                              ? tokens.primary
                              : tokens.surface,
                          border: Border.all(
                            color: checked && !locked
                                ? tokens.primary
                                : tokens.border,
                            width: 2,
                          ),
                          borderRadius:
                              BorderRadius.circular(BrandShape.checkbox),
                        ),
                        child: checked && !locked
                            ? Icon(
                                Icons.check,
                                size: 14,
                                color: tokens.onAccent(tokens.primary),
                              )
                            : null,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: onOpen,
                  behavior: HitTestBehavior.opaque,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        package.numeroRastreo.isEmpty
                            ? package.recepcionID
                            : package.numeroRastreo,
                        style: tokens.body(11, color: tokens.textMuted),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        package.contenido.isEmpty
                            ? package.suplidor
                            : package.contenido,
                        style: tokens.body(15, weight: FontWeight.w700),
                      ),
                      if (package.suplidor.isNotEmpty ||
                          package.fecha.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          [
                            if (package.suplidor.isNotEmpty) package.suplidor,
                            if (package.fecha.isNotEmpty) package.fecha,
                          ].join(' · '),
                          style: tokens.body(12, color: tokens.textMuted),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(width: BrandSpace.xs),
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  '$currency${package.totalNeto}',
                  style: tokens.body(14, weight: FontWeight.w700),
                ),
              ),
            ],
          ),
          if (locked) ...[
            const SizedBox(height: BrandSpace.xs),
            Row(
              children: [
                BrandGlyph(
                  BrandIcons.missingInvoice,
                  color: tokens.warning,
                  size: 13,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'sin_factura_no_elegible'.tr(),
                    style: tokens.body(
                      11,
                      weight: FontWeight.w700,
                      color: tokens.warning,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Totals and actions for the complete availability batch.
class SelectionSummaryBar extends StatelessWidget {
  const SelectionSummaryBar({
    super.key,
    required this.count,
    required this.total,
    required this.currency,
    required this.capabilities,
    this.onPickup,
    this.onPay,
    this.onDelivery,
    this.note,
  });

  final int count;
  final double total;
  final String currency;
  final BrandCapabilities capabilities;
  final VoidCallback? onPickup;
  final VoidCallback? onPay;
  final VoidCallback? onDelivery;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    final hasPickup = onPickup != null;
    final hasPay = capabilities.payments && onPay != null;
    final hasDelivery = capabilities.delivery && onDelivery != null;
    final packageCount = '$count ${'paquetes_contados'.plural(count)}';
    final formattedTotal = '$currency${total.toStringAsFixed(2)}';

    return ColoredBox(
      color: tokens.surfaceAlt,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: BrandSpace.lg,
          vertical: BrandSpace.md,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: hasPickup
                      ? _SummaryAction(
                          label: 'retirar'.tr(),
                          value: packageCount,
                          icon: Icons.inventory_2_outlined,
                          onPressed: count == 0 ? null : onPickup,
                        )
                      : _Total(label: 'cantidad'.tr(), value: '$count'),
                ),
                const SizedBox(width: BrandSpace.sm),
                Expanded(
                  child: hasPay
                      ? _SummaryAction(
                          label: 'pagar_ahora'.tr(),
                          value: formattedTotal,
                          icon: Icons.credit_card_outlined,
                          onPressed: count == 0 ? null : onPay,
                        )
                      : _Total(
                          label: 'total'.tr(),
                          value: formattedTotal,
                          alignEnd: true,
                        ),
                ),
              ],
            ),
            if (hasDelivery) ...[
              const SizedBox(height: BrandSpace.sm),
              BrandPrimaryButton(
                label: 'domicilio'.tr(),
                onPressed: count == 0 ? null : onDelivery,
                fontSize: 13,
                verticalPadding: 11,
              ),
            ],
            if (note != null) ...[
              const SizedBox(height: BrandSpace.xs),
              Text(
                note!,
                style: tokens.body(10, color: tokens.textMuted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({
    required this.label,
    required this.value,
    this.alignEnd = false,
  });

  final String label;
  final String value;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    return SizedBox(
      height: 64,
      child: Align(
        alignment: alignEnd ? Alignment.centerRight : Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(value, style: tokens.head(20)),
              ),
            ),
            const SizedBox(width: 6),
            Text(label, style: tokens.body(11, color: tokens.textMuted)),
          ],
        ),
      ),
    );
  }
}

class _SummaryAction extends StatelessWidget {
  const _SummaryAction({
    required this.label,
    required this.value,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    final enabled = onPressed != null;
    final foreground = enabled ? tokens.text : tokens.textMuted;
    final labelColor =
        enabled ? tokens.textMuted : tokens.textMuted.withValues(alpha: 0.65);
    final iconColors = tokens.softAccentPair(
      tokens.primary,
      opacity: 0.14,
      minimumContrast: 3,
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: '$label, $value',
      child: ExcludeSemantics(
        child: OutlinedButton(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            foregroundColor: foreground,
            disabledForegroundColor: foreground,
            backgroundColor: tokens.surface,
            disabledBackgroundColor: tokens.surface,
            minimumSize: const Size.fromHeight(64),
            padding: const EdgeInsets.symmetric(
              horizontal: BrandSpace.sm,
              vertical: BrandSpace.xs,
            ),
            side: BorderSide(color: tokens.border, width: 1.5),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(tokens.radiusSm),
            ),
          ),
          child: Row(
            children: [
              Opacity(
                opacity: enabled ? 1 : 0.5,
                child: Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: iconColors.background,
                    borderRadius: BorderRadius.circular(BrandShape.glyphTile),
                  ),
                  child: Icon(
                    icon,
                    size: 19,
                    color: iconColors.foreground,
                  ),
                ),
              ),
              const SizedBox(width: BrandSpace.xs),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tokens.body(
                        11,
                        weight: FontWeight.w600,
                        color: labelColor,
                      ),
                    ),
                    const SizedBox(height: BrandSpace.xxs),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        value,
                        maxLines: 1,
                        style: tokens.head(
                          16,
                          weight: FontWeight.w700,
                          color: foreground,
                          height: 1,
                        ),
                      ),
                    ),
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

/// Collapsible summary of receptions grouped by macro state.
class GroupRow extends StatelessWidget {
  const GroupRow({
    super.key,
    required this.label,
    required this.count,
    required this.onTap,
  });

  final String label;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    if (count == 0) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Material(
        color: tokens.surfaceAlt,
        borderRadius: BorderRadius.circular(tokens.radiusSm),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(tokens.radiusSm),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
            child: Row(
              children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      text: label,
                      style: tokens.body(13, weight: FontWeight.w600),
                      children: [
                        TextSpan(
                          text: ' ($count)',
                          style: tokens.body(
                            13,
                            weight: FontWeight.w700,
                            color: tokens.textMuted,
                          ),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const BrandChevron(size: 14),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _tabLabel(TabModule module) => switch (module) {
      TabModule.news => 'noticias'.tr(),
      TabModule.branches => 'sucursales'.tr(),
      TabModule.home => 'mi_courier'.tr(),
      TabModule.calculator => 'calculadora'.tr(),
      TabModule.more => 'informacion_adicional'.tr(),
      TabModule.services => 'servicios'.tr(),
    };

String _tabGlyph(TabModule module) => switch (module) {
      TabModule.news => BrandIcons.news,
      TabModule.branches => BrandIcons.branches,
      TabModule.home => BrandIcons.receptions,
      TabModule.calculator => BrandIcons.calculator,
      TabModule.more => BrandIcons.information,
      TabModule.services => BrandIcons.services,
    };

DateTime _safeDate(Historia event) {
  try {
    return event.dateTime();
  } on FormatException {
    return DateTime.fromMillisecondsSinceEpoch(0);
  }
}
