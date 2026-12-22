import 'package:flutter/material.dart';

import '../design_system/brand_foundations.dart';
import '../theme/brand_tokens.dart';

/// Keeps a screen clear of the column on the right where iPhone Duo puts the
/// camera and the clock. On any other phone it shows [child] as it is.
///
/// Every full screen goes through it: the tabs hand it their [dock], and the
/// screens stacked over them leave the column empty.
class StatusColumn extends StatelessWidget {
  const StatusColumn({super.key, required this.child, this.dock});

  final Widget child;

  /// Stands in the column, under the clock.
  final Widget? dock;

  /// Room the camera, clock and signal ring take at the top of the column. The
  /// system reports the column's width but not this height.
  static const double _statusHeight = 160;

  /// Narrowest column the vertical dock fits in.
  static const double _minWidth = 72;

  /// Whether the system keeps its status in a column on the right, as iPhone
  /// Duo does closed, and open on its side. Other phones report no side inset
  /// upright and one on each side when turned, so the geometry identifies it
  /// without a list of device models.
  static bool isIn(MediaQueryData media) =>
      media.viewPadding.left == 0 && media.viewPadding.right >= _minWidth;

  /// Whether the screen at [context] has the clock beside it instead of above.
  static bool clockIsAside(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_StatusColumnScope>()
          ?.hasColumn ??
      false;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final tokens = context.brand;
    final width = isIn(media) ? media.viewPadding.right : 0.0;
    final hasColumn = width > 0;
    // [child] keeps its place in the tree with and without the column, so
    // folding the phone does not empty a half-filled form.
    return Stack(
      fit: StackFit.expand,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: MediaQuery(
                data: hasColumn
                    ? media.removePadding(removeRight: true).copyWith(
                          size: Size(
                            media.size.width - width,
                            media.size.height,
                          ),
                        )
                    : media,
                child: _StatusColumnScope(hasColumn: hasColumn, child: child),
              ),
            ),
            // Beside the screen's Scaffold, not inside it, so the keyboard
            // covers the dock instead of squeezing it.
            if (hasColumn)
              Material(
                color: tokens.bg,
                child: SizedBox(
                  width: width,
                  child: Padding(
                    padding: EdgeInsets.only(
                      top: _statusHeight,
                      bottom: media.viewPadding.bottom,
                    ),
                    child: Center(child: dock),
                  ),
                ),
              ),
          ],
        ),
        // Flutter reads the clock's color from the top centre of the screen,
        // where the page header asks for light icons. The clock sits over the
        // column instead, so a strip above the header answers for it.
        if (hasColumn)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 1,
            child: IgnorePointer(
              child: BrandStatusBar(
                foreground: tokens.text,
                child: const SizedBox.expand(),
              ),
            ),
          ),
      ],
    );
  }
}

class _StatusColumnScope extends InheritedWidget {
  const _StatusColumnScope({required this.hasColumn, required super.child});

  final bool hasColumn;

  @override
  bool updateShouldNotify(_StatusColumnScope oldWidget) =>
      hasColumn != oldWidget.hasColumn;
}
