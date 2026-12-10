import 'dart:convert';

import 'package:event/event.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache/flutter_cache.dart' as cache;
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:icourier/apps/appinfo.dart';
import 'package:icourier/apps/bmcargo/appinfo_bmcargo.dart';
import 'package:icourier/services/app_events.dart';
import 'package:icourier/services/courier_service.dart';
import 'package:icourier/services/model/empresa.dart';
import 'package:icourier/theme/brand_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/brand_test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();

  setUpAll(() async {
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
    GetIt.I.registerSingleton<Event<SessionExpired>>(Event<SessionExpired>());
  });

  tearDown(() => GetIt.I.reset());

  test('a failed banners response is not remembered as data', () async {
    var status = 500;
    await http.runWithClient(() async {
      final service = CourierService();
      await expectLater(service.getBanners(), throwsA(anything));

      status = 200;
      expect(await service.getBanners(), isEmpty);
    }, () => MockClient((_) async => http.Response('[]', status)));
  });

  test('a failed company refresh keeps the last good company record', () async {
    var status = 200;
    await http.runWithClient(() async {
      final service = CourierService();
      await service.getEmpresa(forceFirstTime: true);

      status = 500;
      final again = await service.getEmpresa(forceFirstTime: true);
      expect(again.registroId, 'company-1');
    },
        () => MockClient((_) async => status == 200
            ? http.Response(jsonEncode(_empresaJson), 200)
            : http.Response('<html>Service Unavailable</html>', status)));
  });

  test('a login server failure keeps the session and does not log out',
      () async {
    await cache.write('sessionId', 'session-1');
    await cache.write('userAccount', 'BM-001');
    await cache.write('userPassword', 'secret');
    await cache.write('userSucursal', 'SDQ');
    var expirations = 0;
    GetIt.I<Event<SessionExpired>>().subscribe((_) => expirations++);

    await http.runWithClient(() async {
      await expectLater(
        CourierService().getPrealertas(),
        throwsA(isA<SessionCheckUnavailable>()),
      );
    }, () => MockClient((_) async => http.Response('down', 503)));

    expect(expirations, 0);
    expect(await cache.load('sessionId', ''), 'session-1');
  });

  test('points are empty without a session, with no login attempt', () async {
    var requests = 0;
    await http.runWithClient(() async {
      final puntos = await CourierService().getPuntos();
      expect(puntos.balance, 0);
    },
        () => MockClient((_) async {
              requests++;
              return http.Response('', 401);
            }));
    expect(requests, 0);
  });
}

final _empresaJson = {
  ...Empresa.empty().toJson(),
  'registroID': 'company-1',
};
