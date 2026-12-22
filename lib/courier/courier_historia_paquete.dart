import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../design_system/brand_foundations.dart';
import '../design_system/brand_states.dart';
import '../design_system/core_components.dart';
import '../domain/package_stage.dart';
import '../navigation/app_routes.dart';
import '../services/model/recepcion.dart';
import '../theme/brand_tokens.dart';

/// Canonical destination of every deep link: widget, push and Live Activity
/// all resolve to this screen.
class HistoricoPaquetePage extends StatelessWidget {
  const HistoricoPaquetePage({super.key, required this.recepcion});

  final Recepcion recepcion;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    final status = PackageStatusMapper.map(
      status: recepcion.estatus,
      isAvailable: recepcion.disponible,
      progress: recepcion.progreso,
    );
    final events = recepcion.timelineEvents.toList(growable: false);
    final needsInvoice =
        recepcion.estaRetenido && recepcion.fotoFacturaUrl.isEmpty;

    return Scaffold(
      backgroundColor: tokens.bg,
      appBar: ScreenHeader(
        title: 'historia_del_paquete'.tr(),
        titleSize: 18,
        onBack: context.popOrHome,
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            BrandSpace.lg,
            BrandSpace.md,
            BrandSpace.lg,
            BrandTabBar.height,
          ),
          children: [
            _SummaryCard(package: recepcion, stage: status.stage),
            const SizedBox(height: BrandSpace.lg),
            if (needsInvoice) ...[
              BrandNotice(
                title: 'sin_factura'.tr(),
                message: 'adjunta_valor_factura'.tr(),
                glyph: BrandIcons.missingInvoice,
                actionLabel: 'adjuntar_factura'.tr(),
                onAction: () => context.push(
                  AppRoutes.invoice(recepcion.recepcionID),
                ),
              ),
              const SizedBox(height: BrandSpace.md),
            ] else if (recepcion.fotoFacturaUrl.isNotEmpty) ...[
              BrandOutlineButton(
                label: 'facturas_pendientes'.tr(),
                onPressed: () => context.push(
                  AppRoutes.invoice(recepcion.recepcionID),
                ),
              ),
              const SizedBox(height: BrandSpace.lg),
            ],
            Text('linea_de_tiempo'.tr(),
                style: tokens.body(16, weight: FontWeight.w700)),
            const SizedBox(height: 14),
            if (events.isEmpty)
              const BrandEmptyState(messageKey: 'no_resultados')
            else
              EventTimeline(
                events: events,
                stage: status.stage,
                retained: recepcion.estaRetenido,
                revealAfter: const Duration(milliseconds: 450),
              ),
          ],
        ),
      ),
    );
  }
}

/// Where the package is, first in words and then on the road.
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.package, required this.stage});

  final Recepcion package;
  final PackageStage stage;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    final muted = tokens.readableMuted(tokens.surface);
    final meta = [
      if (package.suplidor.isNotEmpty) package.suplidor,
      if (package.totalPeso.isNotEmpty) '${package.totalPeso} ${'lbs'.tr()}',
      if (package.fecha.isNotEmpty) readableDate(context, package.fecha),
    ].join(' · ');

    final id = package.recepcionID.trim();
    final tracking = package.numeroRastreo.trim();
    final leadId = id.isEmpty ? tracking : id;
    final showTracking = tracking.isNotEmpty && tracking != leadId;
    final amount = package.totalNeto.trim();

    return BrandCard(
      padding: const EdgeInsets.all(BrandSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Same rule as the list card: the reception id is always drawn and
          // never shortened, so the amount wraps under it when both are long.
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: BrandSpace.xs,
              runSpacing: 6,
              children: [
                if (leadId.isNotEmpty)
                  ReceptionIdChip(id: leadId, fontSize: 13),
                if (amount.isNotEmpty)
                  Text(
                    '\$$amount',
                    style: tokens.body(17, weight: FontWeight.w700),
                  ),
              ],
            ),
          ),
          const SizedBox(height: BrandSpace.sm),
          Text(
            StatusBadge(
              stage: stage,
              retained: package.retenido,
              available: package.disponible,
              label: package.estatus,
            ).text,
            style: tokens.head(24, height: 1.15),
          ),
          const SizedBox(height: 6),
          Text(
            package.contenido.isEmpty ? package.suplidor : package.contenido,
            style: tokens.body(16, weight: FontWeight.w500),
          ),
          if (meta.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(meta, style: tokens.body(13, color: muted)),
          ],
          if (showTracking) ...[
            const SizedBox(height: 5),
            TrackingLine(number: tracking),
          ],
          const SizedBox(height: BrandSpace.lg),
          MacroStepper(stage: stage),
        ],
      ),
    );
  }
}
