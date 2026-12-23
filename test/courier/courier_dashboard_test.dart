import 'package:event/event.dart' as event;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:icourier/apps/appinfo.dart';
import 'package:icourier/apps/bmcargo/appinfo_bmcargo.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:icourier/courier/courier_dashboard.dart';
import 'package:icourier/design_system/brand_foundations.dart';
import 'package:icourier/design_system/core_components.dart';
import 'package:icourier/design_system/home_actions.dart';
import 'package:icourier/design_system/home_components.dart';
import 'package:icourier/services/app_events.dart';
import 'package:icourier/services/courier_service.dart';
import 'package:icourier/services/model/banner.dart';
import 'package:icourier/services/model/empresa.dart';
import 'package:icourier/services/model/login_model.dart';
import 'package:icourier/services/model/mensaje.dart';
import 'package:icourier/services/model/recepcion.dart';
import 'package:icourier/theme/brand_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/brand_test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    initializeTestTranslations();
    await loadBrandFonts();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await GetIt.I.reset();
    final config = loadTestBrand('bmcargo');
    GetIt.I.registerSingleton<AppInfo>(BmcargoAppInfo());
    GetIt.I.registerSingleton<BrandConfig>(config);
    GetIt.I.registerSingleton<CourierService>(_DashboardService());
    GetIt.I.registerSingleton<event.Event<LoginChanged>>(
      event.Event<LoginChanged>(),
    );
    GetIt.I.registerSingleton<event.Event<UnreadMessagesChanged>>(
      event.Event<UnreadMessagesChanged>(),
    );
  });

  tearDown(() => GetIt.I.reset());

  testWidgets('the active assistant no longer occupies the header', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      brandTestApp(
        config: GetIt.I<BrandConfig>(),
        child: const CourierDashboard(),
      ),
    );
    await tester.pumpAndSettle();

    // The shell owns the floating assistant. The dashboard's expanded and
    // collapsed header clusters therefore carry no duplicate access.
    final marks = find.byWidgetPredicate(
      (widget) => widget is BrandGlyph && widget.asset == BrandIcons.assistant,
    );
    expect(marks, findsNothing);
    expect(find.byType(FaIcon), findsNothing);
    expect(find.textContaining('Retiro Notificado'), findsNothing);
  });

  testWidgets('clears the notification badge when messages become read', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      brandTestApp(
        config: GetIt.I<BrandConfig>(),
        child: const CourierDashboard(),
      ),
    );
    await tester.pumpAndSettle();

    final messageButtons = find.ancestor(
      of: find.byIcon(Icons.notifications_none),
      matching: find.byType(GestureDetector),
    );
    expect(messageButtons, findsNWidgets(2));
    expect(
      find.descendant(of: messageButtons, matching: find.text('1')),
      findsNWidgets(2),
    );

    GetIt.I<event.Event<UnreadMessagesChanged>>()
        .broadcast(UnreadMessagesChanged(0));
    await tester.pump();

    expect(
      find.descendant(of: messageButtons, matching: find.text('1')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);

    final unreadChanges = GetIt.I<event.Event<UnreadMessagesChanged>>();
    expect(unreadChanges.subscriberCount, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(unreadChanges.subscriberCount, 0);
  });

  testWidgets('al parar a mitad del desplazamiento hay un solo encabezado', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 520);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      brandTestApp(
        config: GetIt.I<BrandConfig>(),
        child: const CourierDashboard(),
      ),
    );
    await tester.pumpAndSettle();
    double bar() => tester
        .widget<AnimatedOpacity>(
          find
              .ancestor(
                of: find.byType(ScreenHeader),
                matching: find.byType(AnimatedOpacity),
              )
              .first,
        )
        .opacity;

    expect(bar(), 0);
    final seen = <double>{};
    final finger = await tester.startGesture(const Offset(195, 480));
    for (var step = 0; step < 45; step++) {
      await finger.moveBy(const Offset(0, -10));
      await tester.pumpAndSettle();
      seen.add(bar());
    }
    await finger.up();
    await tester.pumpAndSettle();
    expect(seen, {0.0, 1.0});
  });

  testWidgets('mantiene crear pre-alerta fuera de más acciones', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 520);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      brandTestApp(
        config: GetIt.I<BrandConfig>(),
        child: const CourierDashboard(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Crear Pre-Alerta'), findsOneWidget);
    expect(find.text('Más acciones'), findsOneWidget);

    await tester.ensureVisible(find.text('Más acciones'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Más acciones'));
    await tester.pumpAndSettle();

    // La hoja sólo contiene las acciones secundarias.
    expect(find.text('Crear Pre-Alerta'), findsOneWidget);
    expect(find.text('Rastrear Paquete'), findsOneWidget);
  });

  // What a Galaxy A16 leaves between the status bar and the dock.
  for (final (states, folded) in [
    (
      [(status: 'Recibido para procesar', available: false)],
      false,
    ),
    (
      [
        (status: 'Recibido para procesar', available: false),
        (status: 'Embarcado', available: false),
        (status: 'Retiro Notificado', available: false),
        (status: 'Disponible', available: true),
      ],
      true,
    ),
  ]) {
    testWidgets(
        'con ${states.length} estados las acciones '
        '${folded ? 'se pliegan' : 'se ven todas'} y no quedan bajo la barra',
        (tester) async {
      tester.view.physicalSize = const Size(384, 709);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final service = GetIt.I<CourierService>() as _DashboardService;
      service.useAccountScenario = true;
      service.states = states;

      await tester.pumpWidget(
        brandTestApp(
          config: GetIt.I<BrandConfig>(),
          child: const CourierDashboard(),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        tester.widget<HomeStatusCard>(find.byType(HomeStatusCard)).groups,
        hasLength(states.length),
      );
      expect(
        find.text('Más acciones'),
        folded ? findsOneWidget : findsNothing,
      );
      expect(find.text('Rastrear'), folded ? findsNothing : findsOneWidget);
      expect(
        tester.getBottomLeft(find.byType(HomeActions)).dy,
        lessThanOrEqualTo(709),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('incluye retiro notificado dentro de la tarjeta y del total', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = GetIt.I<CourierService>() as _DashboardService;
    service.useAccountScenario = true;
    service.pickupNotified = true;
    service.includeRegularPackage = true;

    await tester.pumpWidget(
      brandTestApp(
        config: GetIt.I<BrandConfig>(),
        child: const CourierDashboard(),
      ),
    );
    await tester.pumpAndSettle();

    final card = tester.widget<HomeStatusCard>(find.byType(HomeStatusCard));
    expect(card.total, 2);
    expect(card.groups, hasLength(2));
    expect(card.groups.first.count, 1);
    expect(
        find.descendant(
          of: find.byType(HomeStatusCard),
          matching: find.text('Retiro Notificado'),
        ),
        findsOneWidget);
    expect(find.text('Retiro Notificado (1)'), findsNothing);
    expect(find.text('Paquete de cuenta uno'), findsOneWidget);
    expect(find.text('Origen'), findsOneWidget);
  });

  testWidgets(
      'un disponible con retenido en el API no crea el grupo Sin Factura',
      (tester) async {
    final service = GetIt.I<CourierService>() as _DashboardService;
    service.useAccountScenario = true;
    service.availableRetained = true;
    await tester.pumpWidget(brandTestApp(
      config: GetIt.I<BrandConfig>(),
      child: const CourierDashboard(),
    ));
    await tester.pumpAndSettle();
    final card = tester.widget<HomeStatusCard>(find.byType(HomeStatusCard));
    expect(card.groups, hasLength(1));
    expect(card.groups.single.retained, isNull);
    expect(find.text('Retenido'), findsNothing);
  });

  testWidgets('cambiar de cuenta reemplaza identidad y paquetes visibles', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = GetIt.I<CourierService>() as _DashboardService;
    service.useAccountScenario = true;

    await tester.pumpWidget(
      brandTestApp(
        config: GetIt.I<BrandConfig>(),
        child: const CourierDashboard(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Alicia'), findsWidgets);
    expect(find.text('BM-001'), findsOneWidget);
    expect(find.textContaining('Retiro Notificado'), findsNothing);
    expect(find.text('Paquete de cuenta uno'), findsOneWidget);

    service.activeAccount = 2;
    GetIt.I<event.Event<LoginChanged>>().broadcast(
      LoginChanged(true, 'BM-002', 'Bruno'),
    );
    await tester.pumpAndSettle();

    expect(find.text('Bruno'), findsWidgets);
    expect(find.text('BM-002'), findsOneWidget);
    expect(find.text('Paquete de cuenta dos'), findsOneWidget);
    expect(find.text('Alicia'), findsNothing);
    expect(find.text('BM-001'), findsNothing);
    expect(find.text('Paquete de cuenta uno'), findsNothing);
  });
}

class _DashboardService extends CourierService {
  bool useAccountScenario = false;
  bool availableRetained = false;
  bool pickupNotified = false;
  bool includeRegularPackage = false;

  /// Replaces the scenario packages with one per entry.
  List<({String status, bool available})> states = const [];
  int activeAccount = 1;

  @override
  Future<Empresa> getEmpresa({
    bool ignoreCache = false,
    bool forceFirstTime = false,
    bool retryEmtpy = false,
  }) async =>
      Empresa.empty()..hasAssistantModule = true;

  @override
  Future<List<BannerImage>> getBanners({
    bool hideIfLogged = false,
    bool ignoreCache = false,
  }) async =>
      [];

  @override
  Future<List<Mensaje>> getMensajes({bool ignoreCache = false}) async => [
        Mensaje(
          registroId: 'message-1',
          empresa: 'demo',
          fecha: DateTime(2026, 8, 13),
          titulo: 'Mensaje pendiente',
          contenido: 'Contenido',
          deleted: false,
          read: false,
        ),
      ];

  @override
  Future<List<Recepcion>> getRecepciones(bool forceRefresh) async {
    if (!useAccountScenario) {
      return [];
    }
    final accountLabel = activeAccount == 1 ? 'uno' : 'dos';
    final packages = [
      Recepcion(
        recepcionID: 'package-$activeAccount',
        fecha: '2026.08.28',
        producto: 'Libra',
        suplidor: 'Proveedor',
        cantidadPaquetes: 1,
        contenido: 'Paquete de cuenta $accountLabel',
        enviadoPor: '',
        totalPeso: '1',
        totalVolumen: '',
        totalNeto: '10.00',
        estatus: pickupNotified ? 'Retiro Notificado' : 'Embarcado',
        retenido: availableRetained,
        disponible: availableRetained,
        paquetes: const [],
        fotoPaqueteSmallUrl: '',
        fotoPaqueteUrl: '',
        fotoFacturaUrl: '',
        fechaHora: '2026-08-28T12:00:00',
        progreso: 2,
        numeroRastreo: 'tracking-$activeAccount',
      ),
    ];
    if (states.isNotEmpty) {
      return [
        for (final (index, entry) in states.indexed)
          Recepcion.fromJson({
            ...packages.single.toJson(),
            'recepcionID': 'state-$index',
            'estatus': entry.status,
            'disponible': entry.available,
          }),
      ];
    }
    return [
      ...packages,
      if (includeRegularPackage)
        Recepcion.fromJson({
          ...packages.single.toJson(),
          'recepcionID': 'regular',
          'estatus': 'Recibido para procesar',
          'contenido': 'Artículo Personal',
        }),
    ];
  }

  @override
  Future<UserProfile> getUserProfile() async => UserProfile(
        cuenta: useAccountScenario ? 'BM-00$activeAccount' : 'BM-123',
        nombre: useAccountScenario
            ? (activeAccount == 1 ? 'Alicia' : 'Bruno')
            : 'Ada Lovelace',
        email: 'ada@example.com',
        sucursal: 'Principal',
        fotoPerfilUrl: '',
        direccionBuzon: 'Suite 123',
        buzones: const [],
      );
}
