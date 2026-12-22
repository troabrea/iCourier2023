import 'package:event/event.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:icourier/apps/appinfo.dart';
import 'package:icourier/apps/bmcargo/appinfo_bmcargo.dart';
import 'package:icourier/courier/courier_historia_paquete.dart';
import 'package:icourier/courier/crear_postalerta.dart';
import 'package:icourier/design_system/core_components.dart';
import 'package:icourier/navigation/app_router.dart';
import 'package:icourier/navigation/app_routes.dart';
import 'package:icourier/navigation/router_session.dart';
import 'package:icourier/services/app_events.dart';
import 'package:icourier/services/courier_service.dart';
import 'package:icourier/services/model/recepcion.dart';
import 'package:icourier/theme/brand_theme.dart';
import 'package:get_it/get_it.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/brand_test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    initializeTestTranslations();
    await initializeDateFormatting('es');
  });

  setUp(() async {
    await GetIt.I.reset();
    SharedPreferences.setMockInitialValues({});
    GetIt.I.registerSingleton<AppInfo>(BmcargoAppInfo());
    GetIt.I.registerSingleton<CourierService>(CourierService());
  });

  tearDown(() => GetIt.I.reset());

  testWidgets('oculta la post-alerta para un paquete no retenido sin factura', (
    tester,
  ) async {
    await tester.pumpWidget(
      brandTestApp(
        config: loadTestBrand('bmcargo'),
        child: HistoricoPaquetePage(recepcion: _package()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Creación Post-Alerta'), findsNothing);
    expect(find.text('Adjuntar factura'), findsNothing);
  });

  testWidgets('el historial muestra el id de recepción y el rastreo', (
    tester,
  ) async {
    await tester.pumpWidget(
      brandTestApp(
        config: loadTestBrand('bmcargo'),
        child: HistoricoPaquetePage(recepcion: _package()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('reception-1'), findsOneWidget);
    expect(find.text('TRACK-1'), findsOneWidget);
    expect(find.text(r'$100.00'), findsOneWidget);
  });

  testWidgets('sin monto no deja un signo de dinero suelto', (tester) async {
    await tester.pumpWidget(
      brandTestApp(
        config: loadTestBrand('bmcargo'),
        child: HistoricoPaquetePage(recepcion: _package()..totalNeto = ''),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining(r'$'), findsNothing);
  });

  testWidgets('las fechas se leen como las diría una persona', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      brandTestApp(
        config: loadTestBrand('bmcargo'),
        child: Builder(
          builder: (outer) => Localizations.override(
            context: outer,
            locale: const Locale('es'),
            child: Builder(builder: (inner) {
              context = inner;
              return const SizedBox();
            }),
          ),
        ),
      ),
    );

    String clean(String value) => readableDate(context, value)
        .replaceAll(RegExp(r'[\u00a0\u202f]'), ' ')
        .toLowerCase();
    expect(clean('2026.12.21 | 05:18:26 PM'), '21 dic 2026 · 5:18 p. m.');
    expect(clean('2026.12.21 | 12:05 AM'), '21 dic 2026 · 12:05 a. m.');
    expect(clean('2026.12.21'), '21 dic 2026');
    expect(clean('2026.13.40'), '2026.13.40');
    expect(clean('ayer'), 'ayer');
    expect(clean(''), '');
  });

  testWidgets('con movimiento reducido el camino sale completo de una vez',
      (tester) async {
    await tester.pumpWidget(
      brandTestApp(
        config: loadTestBrand('bmcargo'),
        child: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: HistoricoPaquetePage(recepcion: _package()),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.hasRunningAnimations, isFalse);
  });

  for (final (slug, repairTainoPackages) in [
    ('taino', true),
    ('taino', false),
    ('bmcargo', false),
  ]) {
    testWidgets(
      '$slug muestra ${repairTainoPackages ? 'el primer paquete' : 'todos los paquetes'} en la línea de tiempo',
      (tester) async {
        final reception = Recepcion.fromJson(
          {
            ..._package().toJson(),
            'cantidadPaquetes': 2,
            'paquetes': [
              _packageHistory('0002', ['Despachado', 'Facturado']),
              _packageHistory('0001', ['Despachado', 'Notificado']),
            ],
          },
          repairTainoPackages: repairTainoPackages,
        );
        await tester.pumpWidget(brandTestApp(
          config: loadTestBrand(slug),
          child: HistoricoPaquetePage(recepcion: reception),
        ));
        await tester.pumpAndSettle();

        expect(find.text('reception-1'), findsOneWidget);
        expect(find.text('Facturado'), findsOneWidget);
        expect(find.text('Despachado'),
            findsNWidgets(repairTainoPackages ? 1 : 2));
        expect(find.text('Notificado'),
            repairTainoPackages ? findsNothing : findsOneWidget);
        expect(reception.cantidadPaquetes, 2);
        expect(reception.paquetes.map((package) => package.paqueteID),
            ['0002', '0001']);
      },
    );
  }

  testWidgets('ofrece adjuntar la factura cuando el paquete está retenido', (
    tester,
  ) async {
    await tester.pumpWidget(
      brandTestApp(
        config: loadTestBrand('bmcargo'),
        child: HistoricoPaquetePage(recepcion: _package(retained: true)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sin Factura'), findsWidgets);
    expect(find.textContaining('Retenido'), findsNothing);
    expect(find.text('Adjuntar factura'), findsOneWidget);
  });

  testWidgets('un disponible no muestra retención aunque el API la indique',
      (tester) async {
    final package = _package(retained: true)..disponible = true;
    await tester.pumpWidget(brandTestApp(
      config: loadTestBrand('bmcargo'),
      child: HistoricoPaquetePage(recepcion: package),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Retenido — Falta factura'), findsNothing);
    expect(find.text('Adjuntar factura'), findsNothing);
    expect(find.text('Retenido'), findsNothing);
    expect(find.text('Disponible'), findsWidgets);
    expect(package.toJson()['retenido'], isTrue);
  });

  testWidgets(
      'la ruta de factura evita post-alertas para disponibles retenidos por el API',
      (tester) async {
    final fixture = _package(retained: true)..disponible = true;
    final route = await _routerAtInvoice(fixture);
    addTearDown(() {
      route.router.dispose();
      route.session.dispose();
    });
    await tester.pumpWidget(MaterialApp.router(
      locale: const Locale('es'),
      theme: BrandTheme.light(loadTestBrand('bmcargo')),
      routerConfig: route.router,
    ));
    await tester.pumpAndSettle();
    expect(find.byType(HistoricoPaquetePage), findsOneWidget);
    expect(find.byType(CrearPostAlertaPage), findsNothing);
  });

  testWidgets('la ruta de factura rechaza post-alertas para no retenidos', (
    tester,
  ) async {
    final fixture = _package();
    final route = await _routerAtInvoice(fixture);
    addTearDown(() {
      route.router.dispose();
      route.session.dispose();
    });

    await tester.pumpWidget(
      MaterialApp.router(
        locale: const Locale('es'),
        theme: BrandTheme.light(loadTestBrand('bmcargo')),
        routerConfig: route.router,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(HistoricoPaquetePage), findsOneWidget);
    expect(find.byType(CrearPostAlertaPage), findsNothing);
  });

  testWidgets('la ruta de factura permite post-alertas para retenidos', (
    tester,
  ) async {
    final fixture = _package(retained: true);
    final route = await _routerAtInvoice(fixture);
    addTearDown(() {
      route.router.dispose();
      route.session.dispose();
    });

    await tester.pumpWidget(
      MaterialApp.router(
        locale: const Locale('es'),
        theme: BrandTheme.light(loadTestBrand('bmcargo')),
        routerConfig: route.router,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(CrearPostAlertaPage), findsOneWidget);
  });
}

Future<({GoRouter router, RouterSession session})> _routerAtInvoice(
  Recepcion fixture,
) async {
  final preferences = await SharedPreferences.getInstance();
  final session = RouterSession(
    initiallyLoggedIn: true,
    loginChanges: Event<LoginChanged>(),
  );
  final router = AppRouter.create(
    config: loadTestBrand('bmcargo'),
    session: session,
    preferences: preferences,
    defaultTabIndex: 0,
  );
  router.go(AppRoutes.invoice(fixture.recepcionID), extra: fixture);
  return (router: router, session: session);
}

Recepcion _package({bool retained = false}) => Recepcion(
      recepcionID: 'reception-1',
      fecha: '2026.08.11',
      producto: 'Libra',
      suplidor: 'Tienda',
      cantidadPaquetes: 1,
      contenido: 'Compra',
      enviadoPor: '',
      totalPeso: '1',
      totalVolumen: '',
      totalNeto: '100.00',
      estatus: retained ? 'Retenido' : 'Disponible',
      retenido: retained,
      disponible: !retained,
      paquetes: const [],
      fotoPaqueteSmallUrl: '',
      fotoPaqueteUrl: '',
      fotoFacturaUrl: '',
      fechaHora: '2026-08-11T12:00:00',
      progreso: 3,
      numeroRastreo: 'TRACK-1',
    );

Map<String, Object> _packageHistory(String id, List<String> statuses) => {
      'paqueteID': id,
      'historia': [
        for (var index = 0; index < statuses.length; index++)
          {
            'paqueteID': id,
            'nombreEstatus': statuses[index],
            'fecha': '2026.11.11',
            'fechaHora': '2026-11-11T09:40:0$index.123',
          },
      ],
    };
