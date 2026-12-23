import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../adicional/adicional.dart';
import '../asistente/asistente.dart';
import '../adicional/appbrowser.dart';
import '../calculadora/calculadora.dart';
import '../courier/carnet_usuario.dart';
import '../courier/courier.dart';
import '../courier/courier_consulta_historica.dart';
import '../courier/courier_disponibles.dart';
import '../courier/courier_estado_cuenta.dart';
import '../courier/courier_facturados.dart';
import '../courier/courier_historia_paquete.dart';
import '../courier/factura_viewer.dart';
import '../courier/courier_prealertas_realizadas.dart';
import '../courier/courier_recepciones.dart';
import '../courier/crear_prealerta.dart';
import '../courier/crear_postalerta.dart';
import '../courier/cuentas_usuario.dart';
import '../courier/mensajes_usuario.dart';
import '../design_system/brand_states.dart';
import '../design_system/component_gallery.dart';
import '../design_system/core_components.dart';
import '../domain/package_stage.dart';
import '../noticas/noticias.dart';
import '../noticas/noticiadetalle.dart';
import '../preguntas/preguntas.dart';
import '../services/courier_service.dart';
import '../services/model/empresa.dart';
import '../services/model/login_model.dart';
import '../services/model/noticia.dart';
import '../services/model/recepcion.dart';
import '../servicios/servicios.dart';
import '../sucursales/sucursales.dart';
import '../theme/brand_config.dart';
import '../theme/brand_tokens.dart';
import '../tracking/package_tracking_page.dart';
import 'app_routes.dart';
import 'brand_navigation_shell.dart';
import 'pending_destination_store.dart';
import 'router_session.dart';
import 'selected_tab_store.dart';
import 'status_column.dart';

abstract final class AppRouter {
  static GoRouter create({
    required BrandConfig config,
    required RouterSession session,
    required SharedPreferences preferences,
    required int defaultTabIndex,
  }) {
    final pending = SharedPreferencesPendingDestinationStore(preferences);
    final selectedTabStore = SelectedTabStore(preferences);
    final initialTabIndex = selectedTabStore.restoreIndex(
      config.navigation.tabs,
      fallbackIndex: defaultTabIndex,
    );
    final initialTabLocation = _path(
      config.navigation.tabs[initialTabIndex],
    );
    final tabModules = config.navigation.tabs.toSet();
    final routes = <RouteBase>[
      _screenRoute(
        path: AppRoutes.newsDetailPattern,
        name: 'news-detail',
        builder: (context, state) {
          final news = state.extra;
          if (news is Noticia) {
            return NoticiaDetallePage(noticia: news);
          }
          return const Scaffold(
            body: BrandEmptyState(messageKey: 'no_resultados'),
          );
        },
      ),
      _screenRoute(
        path: AppRoutes.login,
        name: 'login',
        builder: (context, state) => const CourierPage(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => BrandNavigationShell(
          navigationShell: navigationShell,
          config: config,
          onTabSelected: (index) => selectedTabStore.save(
            config.navigation.tabs[index],
          ),
        ),
        branches: config.navigation.tabs
            .map(
              (module) => StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: _path(module),
                    name: 'tab-${module.name}',
                    pageBuilder: (context, state) => NoTransitionPage(
                      key: ValueKey(
                        '${state.pageKey}-${session.accountRevision}',
                      ),
                      child: _screen(module, isTabRoot: true),
                    ),
                  ),
                ],
              ),
            )
            .toList(growable: false),
      ),
      // A module the brand did not put in a tab is still reachable, but as a
      // stacked screen: it gets a back button and drops the tab-root chrome.
      ...TabModule.values.where((module) => !tabModules.contains(module)).map(
            (module) => _screenRoute(
              path: _path(module),
              name: module.name,
              builder: (context, state) => _screen(module),
            ),
          ),
      if (kDebugMode)
        _screenRoute(
          path: AppRoutes.componentGallery,
          name: 'component-gallery',
          builder: (context, state) => ComponentGallery(config: config),
        ),
      _screenRoute(
        path: AppRoutes.receptions,
        name: 'receptions',
        builder: (context, state) => _AsyncRoute<_StoredReceptions>(
          title: 'recepciones'.tr(),
          load: () async {
            final stored = await _storedReceptions();
            if (state.uri.queryParameters['retenido'] == 'true') {
              return (
                receptions: stored.receptions
                    .where((reception) => reception.estaRetenido)
                    .toList(growable: false),
                outdated: stored.outdated,
              );
            }
            return stored;
          },
          builder: (context, stored) => RecepcionesPage(
            recepciones: stored.receptions,
            refreshOnOpen: stored.outdated,
            pickupNotified:
                state.uri.queryParameters['retiroNotificado'] == 'true',
            retained: state.uri.queryParameters['retenido'] == 'true',
            titulo: state.uri.queryParameters['retenido'] == 'true'
                ? 'sin_factura'.tr()
                : state.uri.queryParameters['retiroNotificado'] == 'true'
                    ? 'retiro_notificado_titulo'.tr()
                    : 'recepciones'.tr(),
            initialStage: _stageFromName(
              state.uri.queryParameters['estado'],
            ),
          ),
        ),
      ),
      _screenRoute(
        path: AppRoutes.packagePattern,
        name: 'package',
        builder: (context, state) => _PackageRoute(
          id: state.pathParameters['id']!,
          package: state.extra as Recepcion?,
          showInvoice: false,
        ),
        routes: [
          _screenRoute(
            path: 'factura',
            name: 'package-invoice',
            builder: (context, state) => _PackageRoute(
              id: state.pathParameters['id']!,
              package: state.extra as Recepcion?,
              showInvoice: true,
            ),
          ),
        ],
      ),
      _screenRoute(
        path: AppRoutes.available,
        name: 'available',
        builder: (context, state) =>
            _AsyncRoute<({Empresa empresa, _StoredReceptions stored})>(
          title: 'paquetes_disponibles'.tr(),
          load: () async {
            final service = GetIt.I<CourierService>();
            // A pickup request acts on the packages, so it needs current ones.
            final acts = state.uri.queryParameters['pickupIntent'] != null;
            final (empresa, stored) = await (
              service.getEmpresa(),
              _storedReceptions(currentOnly: acts),
            ).wait;
            return (empresa: empresa, stored: stored);
          },
          builder: (context, data) => DisponiblesPage(
            disponibles: data.stored.receptions
                .where((reception) => reception.disponible)
                .toList(growable: false),
            refreshOnOpen: data.stored.outdated,
            empresa: data.empresa,
            pickupIntentId: state.uri.queryParameters['pickupIntent'],
          ),
        ),
      ),
      _screenRoute(
        path: AppRoutes.tracking,
        name: 'tracking',
        // `<scheme>://rastreo?q=` preloads and runs the search.
        builder: (context, state) => PackageTrackingPage(
          initialQuery: state.uri.queryParameters['q'] ?? '',
        ),
      ),
      _screenRoute(
        path: AppRoutes.accounts,
        name: 'accounts',
        builder: (context, state) => _AsyncRoute<UserProfile>(
          load: GetIt.I<CourierService>().getUserProfile,
          title: 'sus_cuentas'.tr(),
          builder: (context, profile) => Scaffold(
            backgroundColor: context.brand.bg,
            appBar: ScreenHeader(
              title: 'sus_cuentas'.tr(),
              onBack: context.popOrHome,
            ),
            body: CuentasUsuario(userProfile: profile),
          ),
        ),
      ),
      _screenRoute(
        path: AppRoutes.history,
        name: 'history',
        builder: (context, state) => const ConsultaHistoricaPage(),
      ),
      _screenRoute(
        path: AppRoutes.invoices,
        name: 'invoices',
        builder: (context, state) => _AsyncRoute<Empresa>(
          title: 'facturas_pendientes'.tr(),
          load: GetIt.I<CourierService>().getEmpresa,
          builder: (context, company) => FacturadosPage(empresa: company),
        ),
      ),
      _screenRoute(
        path: AppRoutes.accountStatement,
        name: 'account-statement',
        builder: (context, state) => const EstadoDeCuenta(),
      ),
      _screenRoute(
        path: AppRoutes.onlinePayment,
        name: 'online-payment',
        builder: (context, state) {
          final url = state.extra;
          if (url is! String || Uri.tryParse(url) == null) {
            return Scaffold(
              body: BrandErrorState(onRetry: context.pop),
            );
          }
          return AppBrowser(initialUrl: url, title: 'pago_en_linea'.tr());
        },
      ),
      _screenRoute(
        path: AppRoutes.assistant,
        name: 'assistant',
        builder: (context, state) => const AsistentePage(),
      ),
      _screenRoute(
        path: AppRoutes.faq,
        name: 'faq',
        builder: (context, state) => const PreguntasPage(),
      ),
      _screenRoute(
        path: AppRoutes.idCard,
        name: 'id-card',
        builder: (context, state) => _AsyncRoute<UserProfile>(
          load: GetIt.I<CourierService>().getUserProfile,
          title: 'carnet_membresia'.tr(),
          builder: (context, profile) => Scaffold(
            backgroundColor: context.brand.bg,
            appBar: ScreenHeader(
              title: 'carnet_membresia'.tr(),
              titleSize: 18,
              onBack: context.popOrHome,
            ),
            body: CarnetUsuario(userProfile: profile),
          ),
        ),
      ),
      _screenRoute(
        path: AppRoutes.messages,
        name: 'messages',
        builder: (context, state) => const MensajesUsuario(),
      ),
      _screenRoute(
        path: AppRoutes.prealert,
        name: 'prealert',
        builder: (context, state) => const PrealertasRealizadas(),
        routes: [
          _screenRoute(
            path: 'nueva',
            name: 'new-prealert',
            builder: (context, state) => const CrearPreAlertaPage(),
          ),
        ],
      ),
    ];

    final linkParser = AppDeepLinkParser(urlScheme: config.urlScheme);

    return GoRouter(
      initialLocation: session.isLoggedIn ? initialTabLocation : AppRoutes.home,
      routes: routes,
      refreshListenable: session,
      redirect: (context, state) {
        // The platform hands external links over verbatim, scheme and all, so
        // `<scheme>://paquete/:id` has to be translated into an internal
        // location before it can match a route. Anything the allowlist rejects
        // goes home rather than to a router error page.
        if (state.uri.hasScheme) {
          return linkParser.parse(state.uri.toString()) ?? AppRoutes.home;
        }
        final location = state.uri.toString();
        if (!session.isLoggedIn && state.uri.path == AppRoutes.login) {
          return AppRoutes.home;
        }
        if (!session.isLoggedIn && AppDeepLinkParser.isProtected(location)) {
          pending.save(location);
          return AppRoutes.home;
        }
        if (session.isLoggedIn &&
            (state.uri.path == AppRoutes.login ||
                state.uri.path == AppRoutes.home)) {
          final destination = preferences.getString(
            SharedPreferencesPendingDestinationStore.storageKey,
          );
          if (destination != null) {
            pending.clear();
            return destination;
          }
          if (state.uri.path == AppRoutes.login) {
            return initialTabLocation;
          }
        }
        return null;
      },
    );
  }

  /// The receptions this device already has, so a list opens at once, or the
  /// current ones when it has none or [currentOnly] asks for them.
  static Future<_StoredReceptions> _storedReceptions({
    bool currentOnly = false,
  }) async {
    final service = GetIt.I<CourierService>();
    final known = currentOnly ? null : await service.getLastKnownRecepciones();
    if (known != null) {
      return (
        receptions: known,
        outdated: await service.recepcionesAreOutdated(),
      );
    }
    return (receptions: await service.getRecepciones(false), outdated: false);
  }

  /// A screen outside the tab shell. Every one is built here so none can
  /// forget the column iPhone Duo keeps for the clock.
  static GoRoute _screenRoute({
    required String path,
    required String name,
    required GoRouterWidgetBuilder builder,
    List<RouteBase> routes = const [],
  }) =>
      GoRoute(
        path: path,
        name: name,
        builder: (context, state) =>
            StatusColumn(child: Builder(builder: (c) => builder(c, state))),
        routes: routes,
      );

  static String _path(TabModule module) => module.location;

  /// Builds a module's screen.
  ///
  /// [isTabRoot] tells the screen which of its two lives it is living: a
  /// permanent tab, which owns the brand banners and needs no back button, or
  /// a stacked destination reached from "más", which is the other way round.
  /// Which modules land where is whitelabel configuration, never a brand check.
  static Widget _screen(TabModule module, {bool isTabRoot = false}) =>
      switch (module) {
        TabModule.news => NoticiasPage(isTabRoot: isTabRoot),
        TabModule.branches => const SucursalesPage(),
        TabModule.home => const CourierPage(),
        TabModule.calculator => const CalculadoraPage(),
        TabModule.more => const AdicionalInfoPage(),
        TabModule.services => ServiciosPage(isTabRoot: isTabRoot),
      };

  static PackageStage? _stageFromName(String? name) {
    for (final stage in PackageStage.values) {
      if (stage.name == name) return stage;
    }
    return null;
  }
}

/// Receptions to show now and whether newer ones have to be asked for.
typedef _StoredReceptions = ({List<Recepcion> receptions, bool outdated});

class _PackageRoute extends StatelessWidget {
  const _PackageRoute({
    required this.id,
    required this.showInvoice,
    this.package,
  });

  final String id;
  final bool showInvoice;

  /// The reception the caller already had in hand. A history result lives
  /// outside the current reception list, so looking it up by id would find
  /// nothing; screens that hold the object hand it over instead.
  final Recepcion? package;

  @override
  Widget build(BuildContext context) {
    final handed = package;
    if (handed != null) {
      return _page(context, handed);
    }
    return _AsyncRoute<Recepcion?>(
      title: 'historia_del_paquete'.tr(),
      load: () async {
        final receptions =
            await GetIt.I<CourierService>().getRecepciones(false);
        return receptions.cast<Recepcion?>().firstWhere(
              (reception) =>
                  reception?.recepcionID == id ||
                  reception?.numeroRastreo == id,
              orElse: () => null,
            );
      },
      builder: (context, reception) => _page(context, reception),
    );
  }

  Widget _page(BuildContext context, Recepcion? reception) {
    if (reception == null) {
      return Scaffold(
        backgroundColor: context.brand.bg,
        appBar: ScreenHeader(
          title: 'historia_del_paquete'.tr(),
          titleSize: 18,
          onBack: context.popOrHome,
        ),
        body: const BrandEmptyState(messageKey: 'no_paquetes'),
      );
    }
    if (!showInvoice) {
      return HistoricoPaquetePage(recepcion: reception);
    }
    if (reception.fotoFacturaUrl.isEmpty) {
      return reception.estaRetenido
          ? CrearPostAlertaPage(recepcion: reception)
          : HistoricoPaquetePage(recepcion: reception);
    }
    return FacturaViewerPage(
      url: reception.fotoFacturaUrl,
      title: 'facturas_pendientes'.tr(),
    );
  }
}

class _AsyncRoute<T> extends StatefulWidget {
  const _AsyncRoute({required this.load, required this.builder, this.title});

  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data) builder;

  /// Header shown while loading or on failure, so those states are leavable.
  final String? title;

  @override
  State<_AsyncRoute<T>> createState() => _AsyncRouteState<T>();
}

class _AsyncRouteState<T> extends State<_AsyncRoute<T>> {
  late Future<T> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.load();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _shell(
            context,
            BrandErrorState(
              onRetry: () => setState(() => _future = widget.load()),
            ),
          );
        }
        // Not `hasData`: a load that legitimately resolves to null would leave
        // the screen loading forever instead of reaching its empty state.
        if (snapshot.connectionState != ConnectionState.done) {
          return _shell(context, const BrandSkeleton());
        }
        return widget.builder(context, snapshot.data as T);
      },
    );
  }

  Widget _shell(BuildContext context, Widget body) => Scaffold(
        backgroundColor: context.brand.bg,
        appBar: widget.title == null
            ? null
            : ScreenHeader(
                title: widget.title!,
                titleSize: 18,
                onBack: context.popOrHome,
              ),
        body: body,
      );
}
