import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../theme/brand_config.dart';
import '../theme/brand_tokens.dart';
import 'brand_foundations.dart';
import 'motion_components.dart';
import 'overlay_components.dart';

/// The membership card, drawn as the thing the customer would hand over.
///
/// It stands up once when the screen opens and a light crosses it. The code
/// always sits dark on white, whatever the theme, because a counter scanner
/// has to read it.
class MembershipCard extends StatelessWidget {
  const MembershipCard({
    super.key,
    required this.brandName,
    required this.assets,
    required this.name,
    required this.accountCode,
    this.branch = '',
    this.photoUrl = '',
    this.updatingPhoto = false,
    this.onPhoto,
  });

  final String brandName;
  final BrandAssets assets;
  final String name;
  final String accountCode;
  final String branch;
  final String photoUrl;
  final bool updatingPhoto;
  final VoidCallback? onPhoto;

  static const _standing = Interval(0, 0.5, curve: Curves.easeOutCubic);
  static const _light = Interval(0.35, 1, curve: Curves.easeInOut);

  @override
  Widget build(BuildContext context) {
    final card = _card(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: brandMotion(context, const Duration(milliseconds: 1400)),
      child: card,
      builder: (context, value, card) {
        final standing = _standing.transform(value);
        final fallen = 1 - standing;
        return Opacity(
          opacity: (standing * 2).clamp(0.0, 1.0),
          child: Transform(
            alignment: Alignment.bottomCenter,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0012)
              ..rotateX(-0.7 * fallen)
              ..scaleByDouble(1 - 0.08 * fallen, 1 - 0.08 * fallen, 1, 1),
            child: Stack(
              children: [
                card!,
                if (value < 1)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: _Light(progress: _light.transform(value)),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _card(BuildContext context) {
    final tokens = context.brand;
    final radius = BorderRadius.circular(tokens.radiusLg);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: BrandElevation.hero,
        gradient: LinearGradient(
          begin: const Alignment(-0.75, -1),
          end: const Alignment(0.75, 1),
          colors: [tokens.primary, tokens.headerGradientEnd],
        ),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: [
            Positioned(
              top: -100,
              right: -70,
              child: Container(
                width: 230,
                height: 230,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: tokens.headerOverlay(0.1),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _heading(tokens),
                  const SizedBox(height: 18),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final code = CarnetQR(accountCode: accountCode);
                      final roomy = constraints.maxWidth >= 270 &&
                          MediaQuery.textScalerOf(context).scale(18) <= 24;
                      if (roomy) {
                        return Row(
                          children: [
                            code,
                            const SizedBox(width: BrandSpace.md),
                            Expanded(child: _holder(context)),
                          ],
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _holder(context),
                          const SizedBox(height: BrandSpace.md),
                          Center(child: code),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heading(BrandTokens tokens) => Row(
        children: [
          if (assets.logoWide.isNotEmpty)
            Container(
              height: 44,
              constraints: const BoxConstraints(maxWidth: 140),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: tokens.logoBackdrop,
                borderRadius: BorderRadius.circular(BrandShape.qr),
              ),
              child: Image.asset(
                assets.logoWide,
                fit: BoxFit.contain,
                semanticLabel: brandName,
              ),
            )
          else
            Flexible(
              child: Text(
                brandName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tokens.head(20, color: tokens.onPrimary),
              ),
            ),
          const SizedBox(width: BrandSpace.sm),
          Expanded(
            child: Text(
              branch,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: tokens.body(
                14,
                weight: FontWeight.w500,
                color: tokens.onPrimary,
                height: 1.25,
              ),
            ),
          ),
        ],
      );

  Widget _holder(BuildContext context) {
    final tokens = context.brand;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _Photo(
          url: photoUrl,
          initial:
              (name.isEmpty ? brandName : name).characters.first.toUpperCase(),
          updating: updatingPhoto,
          onTap: onPhoto,
        ),
        const SizedBox(height: BrandSpace.sm),
        Text(
          name,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: tokens.head(18, color: tokens.onPrimary, height: 1.2),
        ),
        const SizedBox(height: BrandSpace.xxs),
        Text(
          accountCode,
          style: tokens.body(
            16,
            weight: FontWeight.w600,
            color: tokens.onPrimary,
          ),
        ),
      ],
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo({
    required this.url,
    required this.initial,
    required this.updating,
    required this.onTap,
  });

  final String url;
  final String initial;
  final bool updating;
  final VoidCallback? onTap;

  static const _size = 60.0;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    return Semantics(
      button: onTap != null,
      label: 'editar_perfil'.tr(),
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: updating ? null : onTap,
        child: SizedBox(
          width: _size + 6,
          height: _size,
          child: Stack(
            children: [
              Container(
                width: _size,
                height: _size,
                alignment: Alignment.center,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: tokens.headerOverlay(0.18),
                ),
                foregroundDecoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: tokens.onPrimary, width: 2),
                ),
                child: updating
                    ? SizedBox.square(
                        dimension: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: tokens.onPrimary,
                        ),
                      )
                    : url.isEmpty
                        ? Text(
                            initial,
                            style: tokens.head(24, color: tokens.onPrimary),
                          )
                        : Image.network(
                            url,
                            width: _size,
                            height: _size,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Center(
                              child: Text(
                                initial,
                                style: tokens.head(24, color: tokens.onPrimary),
                              ),
                            ),
                          ),
              ),
              if (onTap != null)
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: tokens.surface,
                    ),
                    child: Icon(
                      Icons.photo_camera_outlined,
                      size: 14,
                      color: tokens.text,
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

/// A band of light that crosses the card from start to end.
class _Light extends StatelessWidget {
  const _Light({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    final centre = -0.4 + 1.8 * progress;
    final clear = tokens.accentWash(tokens.logoBackdrop, 0);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(tokens.radiusLg),
        gradient: LinearGradient(
          begin: const Alignment(-1, -0.35),
          end: const Alignment(1, 0.35),
          colors: [
            clear,
            tokens.accentWash(tokens.logoBackdrop, 0.38),
            clear,
          ],
          stops: [
            (centre - 0.2).clamp(0.0, 1.0),
            centre.clamp(0.0, 1.0),
            (centre + 0.2).clamp(0.0, 1.0),
          ],
        ),
      ),
    );
  }
}
