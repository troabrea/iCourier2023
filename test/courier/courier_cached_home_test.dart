import 'dart:async';

import 'package:event/event.dart' as event;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache/flutter_cache.dart' as cache;
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:icourier/apps/appinfo.dart';
import 'package:icourier/apps/bmcargo/appinfo_bmcargo.dart';
import 'package:icourier/courier/courier.dart';
import 'package:icourier/courier/courier_frame.dart';
import 'package:icourier/courier/courier_recepciones.dart';
import 'package:icourier/design_system/brand_states.dart';
import 'package:icourier/design_system/home_components.dart';
import 'package:icourier/navigation/router_session.dart';
import 'package:icourier/services/app_events.dart';
import 'package:icourier/services/courier_service.dart';
import 'package:icourier/services/model/banner.dart';
import 'package:icourier/services/model/empresa.dart';
import 'package:icourier/services/model/login_model.dart';
import 'package:icourier/services/model/mensaje.dart';
import 'package:icourier/services/model/puntos_model.dart';
import 'package:icourier/services/model/recepcion.dart';
import 'package:icourier/theme/brand_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/brand_test_app.dart';

/// Opening the central tab: what the customer already had comes first, and
/// there is a single loading screen when there is nothing yet.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  late _HomeService service;

  setUpAll(() async {
    initializeTestTranslations();
    await loadBrandFonts();
    await Firebase.initializeApp();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await GetIt.I.reset();
    GetIt.I.registerSingleton<AppInfo>(BmcargoAppInfo());
    GetIt.I.registerSingleton<BrandConfig>(loadTestBrand('bmcargo'));
    GetIt.I.registerSingleton<CourierService>(service = _HomeService());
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
    await cache.write('userName', 'Ada');
  });

  tearDown(() => GetIt.I.reset());

  Future<void> open(WidgetTester tester, [Widget? page]) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(brandTestApp(
      config: GetIt.I<BrandConfig>(),
      child: page ?? const CourierPage(),
    ));
    // Not pumpAndSettle: the refresh indicator spins until the test answers.
    for (var frame = 0; frame < 12; frame++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  HomeStatusCard card(WidgetTester tester) =>
      tester.widget<HomeStatusCard>(find.byType(HomeStatusCard));

  testWidgets('shows the stored packages while the current ones arrive', (
    tester,
  ) async {
    service.stored = [_reception('stored')];
    await open(tester);

    expect(find.text('stored'), findsOneWidget);
    expect(card(tester).refreshing, isTrue);
    expect(find.byType(CourierLoadingScreen), findsNothing);
    expect(find.byType(BrandSkeleton), findsNothing);

    service.answer([_reception('current')]);
    await tester.pumpAndSettle();
    expect(find.text('current'), findsOneWidget);
    expect(find.text('stored'), findsNothing);
    expect(card(tester).refreshing, isFalse);
  });

  testWidgets('a company service that never answers does not hold the home', (
    tester,
  ) async {
    service.stored = [_reception('stored')];
    service.companyHangs = true;
    await open(tester);

    expect(find.text('stored'), findsOneWidget);
    expect(find.byType(CourierLoadingScreen), findsNothing);
  });

  testWidgets('a first visit keeps one loading screen until the packages', (
    tester,
  ) async {
    await open(tester);
    expect(find.byType(CourierLoadingScreen), findsOneWidget);
    expect(find.byKey(const Key('login-brand-logo')), findsOneWidget);

    service.answer([_reception('current')]);
    await tester.pumpAndSettle();
    expect(find.byType(CourierLoadingScreen), findsNothing);
    expect(find.text('current'), findsOneWidget);
  });

  testWidgets('a failed refresh leaves the stored packages on screen', (
    tester,
  ) async {
    service.stored = [_reception('stored')];
    await open(tester);
    service.fail();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('stored'), findsOneWidget);
    expect(card(tester).refreshing, isFalse);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.byType(BrandErrorState), findsNothing);
  });

  testWidgets('coming back asks again only when the list is outdated', (
    tester,
  ) async {
    await open(tester);
    service.answer([_reception('current')]);
    await tester.pumpAndSettle();
    expect(service.requests, 1);

    Future<void> comeBack() async {
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump();
      await tester.pump();
    }

    await comeBack();
    expect(service.requests, 1);

    service.outdated = true;
    await comeBack();
    expect(service.requests, 2);
    service.answer([_reception('newer')]);
    await tester.pumpAndSettle();
    expect(find.text('newer'), findsOneWidget);
  });

  testWidgets('the receptions list refreshes over what it already shows', (
    tester,
  ) async {
    await open(
      tester,
      RecepcionesPage(recepciones: [_reception('stored')], refreshOnOpen: true),
    );
    expect(find.text('stored'), findsWidgets);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);

    service.fail();
    await tester.pumpAndSettle();
    expect(find.text('stored'), findsWidgets);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  test('confirming the stored session does not rebuild the tabs', () {
    final changes = event.Event<LoginChanged>();
    final session = RouterSession(
      initiallyLoggedIn: true,
      initialAccount: 'BM-001',
      initialName: 'Ada',
      loginChanges: changes,
    );
    addTearDown(session.dispose);
    changes.broadcast(LoginChanged(true, 'BM-001', 'Ada'));
    expect(session.accountRevision, 0);
    changes.broadcast(LoginChanged(true, 'BM-002', 'Bruno'));
    expect(session.accountRevision, 1);
  });
}

final class _HomeService extends CourierService {
  List<Recepcion>? stored;
  bool outdated = false;
  int requests = 0;
  bool companyHangs = false;
  late Completer<List<Recepcion>> _pending;

  void answer(List<Recepcion> packages) => _pending.complete(packages);

  void fail() => _pending.completeError(Exception('ERP down'));

  @override
  Future<List<Recepcion>> getRecepciones(bool forceRefresh) {
    requests++;
    _pending = Completer<List<Recepcion>>();
    return _pending.future;
  }

  @override
  Future<bool> recepcionesAreOutdated() async => outdated;

  @override
  Future<HomeSnapshot?> getHomeSnapshot() async => stored == null
      ? null
      : (
          empresa: Empresa.empty(),
          banners: <BannerImage>[],
          mensajes: <Mensaje>[],
          recepciones: stored!,
          puntos: Puntos.empty(),
        );

  @override
  Future<Empresa> getEmpresa({
    bool ignoreCache = false,
    bool forceFirstTime = false,
    bool retryEmtpy = false,
  }) =>
      companyHangs
          ? Completer<Empresa>().future
          : Future.value(Empresa.empty());

  @override
  Future<List<BannerImage>> getBanners({
    bool hideIfLogged = false,
    bool ignoreCache = false,
  }) async =>
      [];

  @override
  Future<List<Mensaje>> getMensajes({bool ignoreCache = false}) async => [];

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

Recepcion _reception(String name) => Recepcion.fromJson({
      'recepcionID': name,
      'contenido': name,
      'estatus': 'Embarcado',
      'fecha': '2026.12.20',
    });
