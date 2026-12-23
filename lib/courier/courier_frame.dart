import 'package:flutter/material.dart';

import '../design_system/brand_foundations.dart';
import '../design_system/brand_states.dart';
import '../theme/brand_config.dart';
import '../theme/brand_tokens.dart';

/// The one placeholder the central tab shows while it has nothing to display.
///
/// Checking the session and loading the first packages both use it, so opening
/// the tab never swaps one loading screen for another.
class CourierLoadingScreen extends StatelessWidget {
  const CourierLoadingScreen({super.key, required this.config});

  final BrandConfig config;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    return Scaffold(
      body: CourierFrame(
        config: config,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: tokens.surface,
            borderRadius: BorderRadius.circular(tokens.radiusLg),
            boxShadow: BrandElevation.card,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(tokens.radiusLg),
            child: const BrandRefreshable(
              refreshing: true,
              child: Padding(
                padding: EdgeInsets.all(BrandSpace.xl),
                child: BrandSkeleton(rows: 4),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Brand backdrop and logo behind the login and the first load.
class CourierFrame extends StatelessWidget {
  const CourierFrame({
    super.key,
    required this.config,
    required this.child,
  });

  final BrandConfig config;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    return BrandStatusBar(
      child: ColoredBox(
        color: tokens.bg,
        child: Stack(
          children: [
            Positioned.fill(child: _CourierBackground(tokens: tokens)),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(
                    BrandSpace.lg,
                    BrandSpace.lg,
                    BrandSpace.lg,
                    BrandSpace.xxl,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight - BrandSpace.xxl * 2,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _BrandMark(config: config),
                            const SizedBox(height: BrandSpace.lg),
                            child,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CourierBackground extends StatelessWidget {
  const _CourierBackground({required this.tokens});

  final BrandTokens tokens;

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    tokens.primary,
                    tokens.headerGradientEnd,
                    tokens.bg,
                  ],
                  stops: const [0, 0.34, 0.62],
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 330,
            child: IgnorePointer(
              child: CustomPaint(
                painter: _ParcelRoutePainter(color: tokens.onPrimary),
              ),
            ),
          ),
        ],
      );
}

class _BrandMark extends StatelessWidget {
  const _BrandMark({required this.config});

  final BrandConfig config;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    final brandAsset = config.assets.logoMark.isNotEmpty
        ? config.assets.logoMark
        : config.assets.logoWide;
    return Semantics(
      label: config.name,
      header: true,
      child: Column(
        children: [
          if (brandAsset.isEmpty)
            Container(
              key: const Key('login-brand-logo'),
              width: 116,
              height: 96,
              decoration: BoxDecoration(
                color: tokens.logoBackdrop,
                borderRadius: BorderRadius.circular(tokens.radiusLg),
                boxShadow: BrandElevation.dock,
              ),
              child: Center(
                child: Text(
                  config.name.characters.first.toUpperCase(),
                  style: tokens.head(34, color: tokens.primary),
                ),
              ),
            )
          else
            SizedBox(
              key: const Key('login-brand-logo'),
              width: 116,
              height: 96,
              child: Image.asset(brandAsset, fit: BoxFit.contain),
            ),
          const SizedBox(height: BrandSpace.sm),
          ExcludeSemantics(
            child: Text(
              config.name,
              textAlign: TextAlign.center,
              style: tokens.head(22, color: tokens.onPrimary, height: 1.1),
            ),
          ),
          if (config.tagline.isNotEmpty) ...[
            const SizedBox(height: BrandSpace.xxs),
            Text(
              config.tagline,
              textAlign: TextAlign.center,
              style: tokens.body(
                12,
                color: tokens.onPrimary.withValues(alpha: 0.86),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ParcelRoutePainter extends CustomPainter {
  const _ParcelRoutePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final route = Path()
      ..moveTo(-18, size.height * 0.28)
      ..cubicTo(
        size.width * 0.22,
        size.height * 0.05,
        size.width * 0.48,
        size.height * 0.56,
        size.width * 0.78,
        size.height * 0.24,
      )
      ..quadraticBezierTo(
        size.width * 0.94,
        size.height * 0.08,
        size.width + 24,
        size.height * 0.2,
      );
    final routePaint = Paint()
      ..color = color.withValues(alpha: 0.2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;

    for (final metric in route.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(
          metric.extractPath(distance, (distance + 8).clamp(0, metric.length)),
          routePaint,
        );
        distance += 15;
      }
    }

    final nodePaint = Paint()..color = color.withValues(alpha: 0.16);
    canvas
      ..drawCircle(Offset(size.width * 0.16, 36), 72, nodePaint)
      ..drawCircle(Offset(size.width * 0.92, 196), 94, nodePaint)
      ..drawCircle(
        Offset(size.width * 0.2, size.height * 0.22),
        4,
        Paint()..color = color.withValues(alpha: 0.72),
      )
      ..drawCircle(
        Offset(size.width * 0.78, size.height * 0.24),
        4,
        Paint()..color = color.withValues(alpha: 0.72),
      );
  }

  @override
  bool shouldRepaint(_ParcelRoutePainter oldDelegate) =>
      oldDelegate.color != color;
}
