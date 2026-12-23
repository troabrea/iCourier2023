import 'package:easy_localization/easy_localization.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:icourier/services/model/mensaje.dart';
import 'package:icourier/services/model/puntos_model.dart';
import '../../apps/appinfo.dart';
import '../../helpers/appcenter.dart';
import '../../helpers/dialogs.dart';
import '../../services/courier_service.dart';
import '../../services/model/empresa.dart';
import '../../services/model/recepcion.dart';
import '../../services/model/banner.dart';
import '../../theme/brand_config.dart';
import 'package:collection/collection.dart';

part 'dashboard_event.dart';
part 'dashboard_state.dart';

class DashboardBloc extends Bloc<DashboardEvent, DashboardState> {
  final _courierService = GetIt.I<CourierService>();
  var _loadGeneration = 0;

  DashboardBloc(super.initialState) {
    on<StoreCurrentAccountEvent>((event, emit) async {
      await _courierService.addCurrentAccountToStore();
    });

    on<OnlinePaymentRequestEvent>((event, emit) async {
      if (!event.context.mounted) return;
      if (!await confirmDialog(
          event.context, "seguro_pagar_en_linea".tr(), "si".tr(), "no".tr())) {
        return;
      }
      final context = event.context;
      if (!context.mounted) return;

      await _courierService.launchOnlinePayment(event.context);
    });

    on<ReferirAmigoRequestEvent>((event, emit) async {
      await _courierService.launchReferirAmigoUrl();
    });

    bool isNotifying = false;
    on<NotificarRetiroEvent>((event, emit) async {
      try {
        if (isNotifying) {
          return;
        }
        isNotifying = true;
        final context = event.context;
        if (!context.mounted) return;
        var puntoRetiro = '';
        final pickupModes = GetIt.I<BrandConfig>().capabilities.pickupModes;
        if (pickupModes.isNotEmpty) {
          puntoRetiro = await optionsDialog(
              context,
              "donde_notificar_retiro".tr(),
              [...pickupModes.map((mode) => mode.label), "cancelar".tr()]);
          if (puntoRetiro.toUpperCase() == "cancelar".tr().toUpperCase()) {
            return;
          }
          puntoRetiro =
              pickupModes.firstWhere((mode) => mode.label == puntoRetiro).value;
        } else {
          if (!await confirmDialog(
              context, "seguro_notificar_retiro".tr(), "si".tr(), "no".tr())) {
            return;
          }
        }

        emit(DashboardLoadingState());
        final result =
            await _courierService.notificaRetiro(puntoRetiro: puntoRetiro);
        emit(DashboardFinishedState(
            withErrors: result.isNotEmpty, errorMessage: result));
        add(const LoadApiEvent(true));
      } catch (error, stackTrace) {
        _reportLoadFailure(error, stackTrace);
        emit(DashboardFinishedState(
            withErrors: true, errorMessage: "error_favor_reintentar".tr()));
      } finally {
        isNotifying = false;
      }
    });

    on<SolicitarDomicilioEvent>((event, emit) async {
      final title =
          "recibira_n_paquetes".tr(args: [event.disponibles.length.toString()]);
      var paquetes = await domicilioDialog(event.context, title,
          "solicitar_domicilio".tr(), "cancelar".tr(), event.disponibles);
      if (paquetes.isEmpty) {
        return;
      }

      emit(DashboardLoadingState());
      try {
        final result = await _courierService.solicitaDomicilio(paquetes);
        emit(DashboardFinishedState(
            withErrors: result.isNotEmpty, errorMessage: result));
      } catch (error, stackTrace) {
        _reportLoadFailure(error, stackTrace);
        emit(DashboardFinishedState(
            withErrors: true, errorMessage: "error_favor_reintentar".tr()));
      }
    });

    on<LoadApiEvent>((event, emit) async {
      final generation = ++_loadGeneration;
      emit(DashboardLoadingState());
      final force = event.forceRefresh;
      Future<void> show(HomeSnapshot data, {bool refreshing = false}) async {
        final state = await _loadedState(data, refreshing: refreshing);
        // A newer load, perhaps of another account, owns the screen now.
        if (generation == _loadGeneration) {
          emit(state);
        }
      }

      final stored = await _courierService.getHomeSnapshot();
      if (stored != null && !force) {
        await show(stored, refreshing: true);
      }
      if (generation != _loadGeneration) {
        return;
      }
      try {
        // Nothing here depends on anything else, so the screen waits for the
        // slowest answer instead of for the sum of them.
        final extras = (
          _optional(
            _courierService.getBanners(ignoreCache: force),
            stored?.banners ?? <BannerImage>[],
          ),
          _optional(
            _courierService.getMensajes(ignoreCache: force),
            stored?.mensajes ?? <Mensaje>[],
          ),
        ).wait;
        final essentials = await Future.wait<Object>([
          _courierService.getEmpresa(ignoreCache: force),
          _courierService.getRecepciones(force),
        ]);
        final (banners, mensajes) = await extras;
        final empresa = essentials[0] as Empresa;
        final current = (
          empresa: empresa,
          banners: banners,
          mensajes: mensajes,
          recepciones: essentials[1] as List<Recepcion>,
          puntos: stored?.puntos ?? Puntos.empty(),
        );
        // Points come from a slow query of their own and hold nothing back.
        await show(current, refreshing: empresa.hasPointsModule);
        if (!empresa.hasPointsModule || generation != _loadGeneration) {
          return;
        }
        final puntos =
            await _optional(_courierService.getPuntos(), current.puntos);
        await show((
          empresa: current.empresa,
          banners: current.banners,
          mensajes: current.mensajes,
          recepciones: current.recepciones,
          puntos: puntos,
        ));
      } catch (error, stackTrace) {
        _reportLoadFailure(error, stackTrace);
        if (generation != _loadGeneration) {
          return;
        }
        emit(DashboardFinishedState(
            withErrors: true, errorMessage: "error_favor_reintentar".tr()));
      }
    });
  }

  /// Waits for something the packages can be shown without.
  Future<T> _optional<T>(Future<T> request, T fallback) async {
    try {
      return await request.timeout(const Duration(seconds: 10));
    } catch (error) {
      debugPrint('Optional dashboard content failed: $error');
      return fallback;
    }
  }

  Future<DashboardLoadedState> _loadedState(
    HomeSnapshot data, {
    bool refreshing = false,
  }) async {
    final disponibles =
        data.recepciones.where((element) => element.disponible).toList();
    return DashboardLoadedState(
      refreshing: refreshing,
      empresa: data.empresa,
      banners: data.banners,
      recepciones: data.recepciones,
      recepcionesCount: data.recepciones.length,
      disponiblesCount: disponibles.length,
      montoTotal: disponibles.map((e) => e.montoTotal()).sum,
      retenidosCount:
          data.recepciones.where((element) => element.estaRetenido).length,
      puntos: data.puntos,
      mensajes: data.mensajes,
      moreInfoText: await _courierService.empresaOptionValue("MoreInfoText"),
      moreInfoUrl: await _courierService.empresaOptionValue("MoreInfoUrl"),
      reclamoUrl: await _courierService.empresaOptionValue("ReclamoUrl"),
      referirUrl: await _courierService.empresaOptionValue("ReferirUrl"),
    );
  }

  /// The screen only says "try again", so the cause has to be sent somewhere
  /// we can read it. The error type is enough to tell the failures apart.
  void _reportLoadFailure(Object error, StackTrace stackTrace) {
    debugPrint('Dashboard load failed: $error\n$stackTrace');
    try {
      final prefix = GetIt.I<AppInfo>().metricsPrefixKey;
      AppCenter.trackEventAsync('${prefix}_DASHBOARD_LOAD_FAILED',
          details: {'error': error.runtimeType.toString()});
    } catch (_) {
      // Analytics is not set up (tests), or failed; the screen still recovers.
    }
  }
}
