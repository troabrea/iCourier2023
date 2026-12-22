import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:event/event.dart' as event;
import 'package:icourier/adicional/adicional.dart';
import 'package:icourier/navigation/router_session.dart';
import 'package:icourier/navigation/app_router.dart';
import 'package:icourier/navigation/app_routes.dart';
import 'package:icourier/design_system/brand_foundations.dart';
import 'package:icourier/asistente/assistant_action.dart';
import 'package:icourier/theme/brand_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:icourier/services/app_events.dart';
import 'package:icourier/apps/appinfo.dart';
import 'package:icourier/apps/bmcargo/appinfo_bmcargo.dart';
import 'package:icourier/services/courier_service.dart';
import 'package:icourier/services/model/empresa.dart';
import 'package:icourier/services/model/login_model.dart';
import 'package:icourier/theme/brand_config.dart';

import '../helpers/brand_test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _AdditionalService service;

  setUpAll(() async {
    initializeTestTranslations();
    await loadBrandFonts(includeGoogleFamilies: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/package_info'),
      (call) async => <String, Object>{
        'appName': 'iCourier',
        'packageName': 'com.test.icourier',
        'version': '2026.8.13',
        'buildNumber': '1',
        'buildSignature': '',
        'installerStore': '',
      },
    );
  });

  setUp(() {
    final config = loadTestBrand('bmcargo');
    GetIt.I.registerSingleton<AppInfo>(BmcargoAppInfo());
    GetIt.I.registerSingleton<BrandConfig>(config);
    service = _AdditionalService();
    GetIt.I.registerSingleton<CourierService>(service);
    // Signed-in fixture: the header carries the assistant.
    GetIt.I.registerSingleton<event.Event<LoginChanged>>(
      event.Event<LoginChanged>(),
    );
    GetIt.I.registerSingleton<RouterSession>(
      RouterSession(
        initiallyLoggedIn: true,
        loginChanges: GetIt.I<event.Event<LoginChanged>>(),
      ),
    );
  });

  tearDown(() async {
    await GetIt.I.reset();
  });

  testWidgets('Más opens from the tab bar without a session or assistant',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final config = GetIt.I<BrandConfig>();
    final session = GetIt.I<RouterSession>();
    GetIt.I<event.Event<LoginChanged>>().broadcast(LoginChanged(false, '', ''));
    GetIt.I.registerSingleton<event.Event<CourierRefreshRequested>>(
      event.Event<CourierRefreshRequested>(),
    );
    GetIt.I.registerSingleton<event.Event<LogoutRequested>>(
      event.Event<LogoutRequested>(),
    );
    GetIt.I.registerSingleton<event.Event<SessionExpired>>(
      event.Event<SessionExpired>(),
    );
    final router = AppRouter.create(
      config: config,
      session: session,
      preferences: preferences,
      defaultTabIndex: 2,
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(
      theme: BrandTheme.light(config),
      routerConfig: router,
    ));
    await tester.pumpAndSettle();
    expect(find.byType(BrandAssistantFloatingAction), findsNothing);

    await tester.tap(find.byType(BrandMoreGlyph));
    await tester.pumpAndSettle();

    expect(router.routeInformationProvider.value.uri.path, AppRoutes.more);
    expect(find.byType(AdicionalInfoPage), findsOneWidget);
    expect(find.text('Servicio al Cliente'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('restores the customer service and support actions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      brandTestApp(
        config: GetIt.I<BrandConfig>(),
        child: const AdicionalInfoPage(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Asistente'), findsNothing);
    expect(find.text('Servicio al Cliente'), findsOneWidget);
    expect(find.text('Solicitar Soporte'), findsOneWidget);
    expect(find.byIcon(Icons.open_in_new_rounded), findsNWidgets(2));
    await expectLater(
      find.byType(AdicionalInfoPage),
      matchesGoldenFile('goldens/adicional_contacto.png'),
    );
  });

  testWidgets('what you read comes first, then who can help', (tester) async {
    await tester.pumpWidget(
      brandTestApp(
        config: GetIt.I<BrandConfig>(),
        child: const AdicionalInfoPage(),
      ),
    );
    await tester.pumpAndSettle();

    final order = [
      for (final label in [
        'Noticias',
        'Preguntas Frecuentes',
        'Sobre Nosotros',
        '¿Necesitas ayuda?',
        'Servicio al Cliente',
        'Solicitar Soporte',
      ])
        tester.getTopLeft(find.text(label)).dy,
    ];
    expect(order, [...order]..sort());
    // Services owns a tab in this brand, so it is not repeated here.
    expect(find.text('Nuestros Servicios'), findsNothing);
  });

  testWidgets('a brand without help channels shows no help group',
      (tester) async {
    service.company
      ..correoServicio = ''
      ..twitter = '';
    await tester.pumpWidget(
      brandTestApp(
        config: GetIt.I<BrandConfig>(),
        child: const AdicionalInfoPage(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('¿Necesitas ayuda?'), findsNothing);
    expect(find.text('Preguntas Frecuentes'), findsOneWidget);
  });

  testWidgets('the menu tolerates 200% accessibility text in dark mode',
      (tester) async {
    await tester.pumpWidget(
      brandTestApp(
        config: GetIt.I<BrandConfig>(),
        brightness: Brightness.dark,
        textScaler: const TextScaler.linear(2),
        child: const AdicionalInfoPage(),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

class _AdditionalService extends CourierService {
  _AdditionalService() {
    assistantEnabled.value = true;
  }

  final company = Empresa.empty()
    ..correoServicio = 'servicio@example.com'
    ..twitter = 'support.example.com'
    ..hasPreguntas = true
    ..mision = 'Nuestra misión.';

  @override
  Future<Empresa> getEmpresa({
    bool ignoreCache = false,
    bool forceFirstTime = false,
    bool retryEmtpy = false,
  }) async =>
      company;

  @override
  Future<UserProfile> getUserProfile() async => UserProfile(
        cuenta: 'BM-096791',
        nombre: 'Temistocles Roa',
        email: 'cliente@example.com',
        sucursal: 'bella-vista',
        fotoPerfilUrl: '',
        direccionBuzon: 'Bella Vista',
        buzones: const [],
        nombreSucursal: 'Bella Vista',
      );
}
