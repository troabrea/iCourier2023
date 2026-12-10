import 'package:event/event.dart' as event;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache/flutter_cache.dart' as cache;
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:icourier/apps/appinfo.dart';
import 'package:icourier/apps/bmcargo/appinfo_bmcargo.dart';
import 'package:icourier/courier/courier.dart';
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

/// A dashboard that cannot load must never trap the user: production users
/// had to reinstall the app to get back to the login.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();

  setUpAll(() async {
    initializeTestTranslations();
    await loadBrandFonts();
    await Firebase.initializeApp();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/firebase_messaging'),
      (_) async => <String, dynamic>{},
    );
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await GetIt.I.reset();
    GetIt.I.registerSingleton<AppInfo>(BmcargoAppInfo());
    GetIt.I.registerSingleton<BrandConfig>(loadTestBrand('bmcargo'));
    GetIt.I.registerSingleton<CourierService>(_FailingDashboardService());
    GetIt.I.registerSingleton<event.Event<LoginChanged>>(
        event.Event<LoginChanged>());
    GetIt.I.registerSingleton<event.Event<CourierRefreshRequested>>(
        event.Event<CourierRefreshRequested>());
    GetIt.I.registerSingleton<event.Event<LogoutRequested>>(
        event.Event<LogoutRequested>());
    GetIt.I.registerSingleton<event.Event<SessionExpired>>(
        event.Event<SessionExpired>());
    GetIt.I.registerSingleton<event.Event<UnreadMessagesChanged>>(
        event.Event<UnreadMessagesChanged>());
    await cache.write('sessionId', 'session-1');
    await cache.write('userAccount', 'BM-001');
    await cache.write('userPassword', 'secret');
  });

  tearDown(() => GetIt.I.reset());

  Future<void> showFailingDashboard(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(brandTestApp(
      config: GetIt.I<BrandConfig>(),
      child: const CourierPage(),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Reintentar'), findsOneWidget);
  }

  testWidgets('the failed dashboard offers a way back to the login',
      (tester) async {
    await showFailingDashboard(tester);

    await tester.tap(find.text('Volver al login'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('login-submit-button')), findsOneWidget);
    expect(await cache.load('sessionId', ''), isEmpty);
  });

  testWidgets('an expired session leaves the dashboard for the login',
      (tester) async {
    await showFailingDashboard(tester);

    await GetIt.I<CourierService>().saveLoggedOutState();
    GetIt.I<event.Event<SessionExpired>>().broadcast(SessionExpired());
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('login-submit-button')), findsOneWidget);
  });

  testWidgets('logging out still works while the company record fails',
      (tester) async {
    await showFailingDashboard(tester);
    (GetIt.I<CourierService>() as _FailingDashboardService).companyDown = true;

    await tester.tap(find.text('Volver al login'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('login-submit-button')), findsOneWidget);
  });
}

final class _FailingDashboardService extends CourierService {
  bool companyDown = false;

  @override
  Future<Empresa> getEmpresa({
    bool ignoreCache = false,
    bool forceFirstTime = false,
    bool retryEmtpy = false,
  }) async {
    if (companyDown) {
      if (retryEmtpy) return Empresa.empty();
      throw Exception('company service down');
    }
    return Empresa.empty();
  }

  @override
  Future<List<BannerImage>> getBanners({
    bool hideIfLogged = false,
    bool ignoreCache = false,
  }) async =>
      [];

  @override
  Future<List<Mensaje>> getMensajes({bool ignoreCache = false}) async => [];

  @override
  Future<List<Recepcion>> getRecepciones(bool forceRefresh) =>
      Future.error(Exception('receptions service down'));

  @override
  Future<UserProfile> getUserProfile() async => UserProfile(
        cuenta: 'BM-001',
        nombre: 'Ada',
        email: '',
        sucursal: '',
        fotoPerfilUrl: '',
        direccionBuzon: '',
        buzones: const [],
      );
}
