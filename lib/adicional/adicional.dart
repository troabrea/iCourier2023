import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../asistente/assistant_action.dart';
import '../design_system/brand_foundations.dart';
import '../design_system/brand_states.dart';
import '../design_system/content_components.dart';
import '../design_system/core_components.dart';
import '../design_system/overlay_components.dart';
import '../helpers/contact_action.dart';
import '../helpers/social_media_links.dart';
import '../navigation/app_routes.dart';
import '../services/courier_service.dart';
import '../services/model/empresa.dart';
import '../services/model/login_model.dart';
import '../theme/brand_config.dart';
import '../theme/brand_tokens.dart';

typedef _MoreData = ({UserProfile profile, Empresa company, String version});

class AdicionalInfoPage extends StatefulWidget {
  const AdicionalInfoPage({super.key});

  @override
  State<AdicionalInfoPage> createState() => _AdicionalInfoPageState();
}

class _AdicionalInfoPageState extends State<AdicionalInfoPage> {
  late Future<_MoreData> _data;

  @override
  void initState() {
    super.initState();
    _data = _load();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    return Scaffold(
      backgroundColor: tokens.bg,
      appBar: ScreenHeader.tab(
        title: 'informacion_adicional'.tr(),
        trailing: const BrandAssistantAction(),
      ),
      body: FutureBuilder<_MoreData>(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return BrandErrorState(
              onRetry: () => setState(() => _data = _load()),
            );
          }
          if (!snapshot.hasData) {
            return const BrandSkeleton(rows: 7);
          }
          final data = snapshot.requireData;
          final config = GetIt.I<BrandConfig>();
          // A module that already owns a permanent tab must not be listed
          // again here: the row would duplicate the destination and, since a
          // tab lives in the shell, pushing it would fight the navigator.
          final tabs = config.navigation.tabs.toSet();
          final hasAbout =
              data.company.mision.isNotEmpty || data.company.vision.isNotEmpty;
          final reading = [
            if (!tabs.contains(TabModule.services))
              _MoreRow(
                glyph: BrandIcons.services,
                label: 'nuestros_servicios'.tr(),
                onTap: () => context.push(AppRoutes.services),
              ),
            if (!tabs.contains(TabModule.news))
              _MoreRow(
                glyph: BrandIcons.headlines,
                label: 'noticias'.tr(),
                onTap: () => context.push(AppRoutes.news),
              ),
            if (data.company.hasPreguntas)
              _MoreRow(
                glyph: BrandIcons.questions,
                label: 'preguntas_frecuentes'.tr(),
                onTap: () => context.push(AppRoutes.faq),
              ),
            if (hasAbout)
              _MoreRow(
                glyph: BrandIcons.aboutUs,
                label: 'sobre_nosotros'.tr(),
                onTap: () => _showAbout(data.company),
              ),
          ];
          final help = [
            if (data.company.correoServicio.trim().isNotEmpty)
              _MoreRow(
                glyph: BrandIcons.customerService,
                label: 'servicio_al_cliente'.tr(),
                onTap: () => _openExternal(data.company.correoServicio),
                external: true,
              ),
            if (data.company.twitter.trim().isNotEmpty)
              _MoreRow(
                glyph: BrandIcons.support,
                label: config.slug == 'blumbox'
                    ? 'ticket_de_ayuda'.tr()
                    : 'solicitar_soporte'.tr(),
                onTap: () => _openExternal(data.company.twitter),
                external: true,
              ),
          ];

          return ListView(
            padding: const EdgeInsets.fromLTRB(
              BrandSpace.lg,
              BrandSpace.md,
              BrandSpace.lg,
              BrandTabBar.height,
            ),
            children: [
              _ProfileRow(profile: data.profile, config: config),
              if (reading.isNotEmpty) ...[
                const SizedBox(height: BrandSpace.md),
                BrandList(children: reading),
              ],
              if (help.isNotEmpty) ...[
                const SizedBox(height: BrandSpace.lg),
                Semantics(
                  header: true,
                  child: Text(
                    'necesitas_ayuda'.tr(),
                    style: tokens.body(
                      15,
                      weight: FontWeight.w600,
                      color: tokens.readableMuted(tokens.bg),
                    ),
                  ),
                ),
                const SizedBox(height: BrandSpace.xs),
                BrandList(children: help),
              ],
              const SizedBox(height: BrandSpace.md),
              SocialMediaLinks(
                empresa: data.company,
                userProfile: data.profile,
              ),
              const SizedBox(height: BrandSpace.sm),
              Text(
                'version_info'.tr(args: [data.version]),
                textAlign: TextAlign.center,
                style: tokens.body(13, color: tokens.readableMuted(tokens.bg)),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<_MoreData> _load() async {
    final service = GetIt.I<CourierService>();
    final results = await Future.wait([
      service.getUserProfile(),
      service.getEmpresa(),
      PackageInfo.fromPlatform(),
    ]);
    return (
      profile: results[0] as UserProfile,
      company: results[1] as Empresa,
      version: (results[2] as PackageInfo).version,
    );
  }

  Future<void> _showAbout(Empresa company) async {
    await showBrandSheet<void>(
      context,
      scrollable: true,
      child: _AboutSheet(company: company),
    );
  }

  Future<void> _openExternal(String target) async {
    final uri = resolveExternalContactUri(target);
    if (uri == null) {
      return;
    }
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on PlatformException {
      opened = false;
    }
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('no_se_pudo_abrir_enlace'.tr())),
      );
    }
  }
}

/// Account identity, opening the membership card.
class _ProfileRow extends StatelessWidget {
  const _ProfileRow({required this.profile, required this.config});

  final UserProfile profile;
  final BrandConfig config;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    final name = profile.nombre.isEmpty ? config.name : profile.nombre;
    final avatar = tokens.softAccentPair(tokens.primary, minimumContrast: 4.5);
    return BrandCard(
      onTap: () => context.push(AppRoutes.idCard),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: avatar.background,
              shape: BoxShape.circle,
            ),
            child: Text(
              name.characters.first.toUpperCase(),
              style: tokens.head(19, color: avatar.foreground),
            ),
          ),
          const SizedBox(width: BrandSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tokens.body(17, weight: FontWeight.w600, height: 1.25),
                ),
                Text(
                  [profile.cuenta, profile.nombreSucursal]
                      .where((value) => value.isNotEmpty)
                      .join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tokens.body(
                    14,
                    color: tokens.readableMuted(tokens.surface),
                  ),
                ),
              ],
            ),
          ),
          const BrandChevron(),
        ],
      ),
    );
  }
}

/// One destination inside [BrandList]; the trailing mark says whether it stays
/// in the app or leaves it.
class _MoreRow extends StatelessWidget {
  const _MoreRow({
    required this.glyph,
    required this.label,
    required this.onTap,
    this.external = false,
  });

  final String glyph;
  final String label;
  final VoidCallback onTap;
  final bool external;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    return Material(
      color: tokens.surface,
      child: Semantics(
        button: true,
        hint: external ? 'abre_enlace_externo'.tr() : null,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Row(
              children: [
                BrandActionGlyph(asset: glyph),
                const SizedBox(width: BrandSpace.xs),
                Expanded(
                  child: Text(
                    label,
                    style: tokens.body(
                      16,
                      weight: FontWeight.w600,
                      height: 1.3,
                    ),
                  ),
                ),
                const SizedBox(width: BrandSpace.xs),
                if (external)
                  Icon(
                    Icons.open_in_new_rounded,
                    size: 20,
                    color: tokens.readableMuted(tokens.surface),
                  )
                else
                  const BrandChevron(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Mission and vision, as published by the backend.
class _AboutSheet extends StatelessWidget {
  const _AboutSheet({required this.company});

  final Empresa company;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    return BrandSheet(
      title: 'sobre_nosotros'.tr(),
      maxHeightFactor: 0.8,
      children: [
        if (company.mision.isNotEmpty) ...[
          Text('mision'.tr(), style: tokens.head(17)),
          const SizedBox(height: 6),
          Text(
            company.mision,
            style: tokens.body(15, height: 1.5),
          ),
          const SizedBox(height: BrandSpace.md),
        ],
        if (company.vision.isNotEmpty) ...[
          Text('vision'.tr(), style: tokens.head(17)),
          const SizedBox(height: 6),
          Text(
            company.vision,
            style: tokens.body(15, height: 1.5),
          ),
        ],
      ],
    );
  }
}
