import 'dart:async';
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
  late _Server server;

  setUpAll(() async {
    await Firebase.initializeApp();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/firebase_messaging'),
      (_) async => <String, dynamic>{},
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (_) async => 'wifi',
    );
    messenger.setMockDecodedMessageHandler<Object?>(
      const BasicMessageChannel<Object?>(
        'dev.flutter.pigeon.firebase_analytics_platform_interface.FirebaseAnalyticsHostApi.logEvent',
        StandardMessageCodec(),
      ),
      (_) async => <Object?>[null],
    );
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await GetIt.I.reset();
    GetIt.I.registerSingleton<AppInfo>(BmcargoAppInfo());
    GetIt.I.registerSingleton<BrandConfig>(loadTestBrand('bmcargo'));
    GetIt.I.registerSingleton<Event<SessionExpired>>(Event<SessionExpired>());
    GetIt.I.registerSingleton<Event<CourierRefreshRequested>>(
        Event<CourierRefreshRequested>());
    GetIt.I.registerSingleton<Event<EmpresaRefreshFinished>>(
        Event<EmpresaRefreshFinished>());
    await _signIn('BM-001');
    CourierService.loginRetryDelay = Duration.zero;
    server = _Server();
  });

  tearDown(() => GetIt.I.reset());

  Future<T> online<T>(Future<T> Function() body) =>
      http.runWithClient(body, () => MockClient(server.answer));

  test('readers that ask together share one login and one ERP query', () async {
    await online(() async {
      final service = CourierService();
      await Future.wait([
        service.getRecepciones(false),
        service.getRecepciones(false),
        service.getRecepciones(false),
      ]);
      await service.getRecepciones(false);
      await service.getPuntos();
    });

    expect(server.count('recepciones'), 1);
    expect(server.count('session'), 1);
  });

  test('a failed refresh keeps the packages and the company record', () async {
    await online(() async {
      final service = CourierService();
      await service.getEmpresa();
      await service.getRecepciones(false);

      server.down = true;
      await expectLater(service.getRecepciones(true), throwsA(anything));

      final home = await service.getHomeSnapshot();
      expect(home!.recepciones.single.recepcionID, 'package-1');
      expect(home.empresa.registroId, 'company-1');
    });
  });

  test('an answer that is not JSON does not replace the packages', () async {
    await online(() async {
      final service = CourierService();
      await service.getRecepciones(false);
      server.garbled = true;
      await expectLater(service.getRecepciones(true), throwsA(anything));
      expect(await service.getLastKnownRecepciones(), hasLength(1));
    });
  });

  test('an old list is still known while the next read asks the server',
      () async {
    await online(() async {
      final service = CourierService();
      await service.getRecepciones(false);
      expect(await service.recepcionesAreOutdated(), isFalse);

      await service.markRecepcionesOutdated();

      expect(await service.recepcionesAreOutdated(), isTrue);
      expect(await service.getLastKnownRecepciones(), hasLength(1));
      server.package = 'package-2';
      final current = await service.getRecepciones(false);
      expect(current.single.recepcionID, 'package-2');
    });
  });

  test('entries stored by the previous version are shown, then replaced',
      () async {
    await cache.write(
      'recepciones:BM-001',
      jsonEncode([
        {'recepcionID': 'from-old-version'}
      ]),
      60,
    );
    final preferences = await SharedPreferences.getInstance();
    await preferences.setInt('recepciones:BM-001ExpiredAt', 1);
    await online(() async {
      final service = CourierService();
      final known = await service.getLastKnownRecepciones();
      expect(known!.single.recepcionID, 'from-old-version');
      final current = await service.getRecepciones(false);
      expect(current.single.recepcionID, 'package-1');
      expect(await cache.load('recepciones:BM-001'), contains('package-1'));
    });
    expect(
      preferences.getKeys().where((key) => key.contains('recepciones:BM-001')),
      hasLength(4),
    );
  });

  test('a refresh is not overwritten by the slower request before it',
      () async {
    await online(() async {
      final service = CourierService();
      final gate = server.holdNext('recepciones');
      final early = service.getRecepciones(false);
      await gate.reached;
      server.package = 'package-2';
      await service.getRecepciones(true);
      gate.release();
      await early;

      final known = await service.getLastKnownRecepciones();
      expect(known!.single.recepcionID, 'package-2');
    });
  });

  test('signing out drops the packages, also those still on their way',
      () async {
    await online(() async {
      final service = CourierService();
      final gate = server.holdNext('recepciones');
      final pending = service.getRecepciones(false);
      await gate.reached;
      await service.saveLoggedOutState();
      gate.release();
      await pending;

      expect(await service.getHomeSnapshot(), isNull);
      await _signIn('BM-001');
      expect(await service.getLastKnownRecepciones(), isNull);
      expect(await cache.load('sessionId', ''), 'session-BM-001');
    });
  });

  test('a late rejection of the previous account does not end the new session',
      () async {
    var expirations = 0;
    GetIt.I<Event<SessionExpired>>().subscribe((_) => expirations++);
    await online(() async {
      final service = CourierService();
      final gate = server.holdNext('session');
      server.rejectLogin = true;
      final pending = service.getRecepciones(false);
      final failure = expectLater(pending, throwsA(anything));
      await gate.reached;
      await _signIn('BM-002');
      gate.release();
      await failure;

      expect(await cache.load('sessionId', ''), 'session-BM-002');
      expect(expirations, 0);
    });
  });

  test('a manual refresh checks the password again', () async {
    await online(() async {
      final service = CourierService();
      await service.getRecepciones(false);
      server.rejectLogin = true;
      await expectLater(service.getRecepciones(true), throwsA(anything));
      expect(await cache.load('sessionId', ''), isEmpty);
    });
  });

  test('only the topic of this customer counts as package news', () async {
    final service = CourierService();
    final topic = service.appInfo.pushChannelTopic;
    expect(await service.isPersonalTopic('/topics/${topic}_BM-001'), isTrue);
    expect(await service.isPersonalTopic('/topics/$topic'), isFalse);
    expect(await service.isPersonalTopic('/topics/${topic}_SDQ'), isFalse);
    expect(await service.isPersonalTopic(null), isFalse);
  });
}

Future<void> _signIn(String account) async {
  await cache.write('sessionId', 'session-$account');
  await cache.write('userAccount', account);
  await cache.write('userPassword', 'secret');
  await cache.write('userSucursal', 'SDQ');
}

final class _Gate {
  final _reached = Completer<void>();
  final _release = Completer<void>();

  Future<void> get reached => _reached.future;
  void release() => _release.complete();
}

final class _Server {
  final _requests = <String>[];
  final _gates = <String, _Gate>{};
  String package = 'package-1';
  bool down = false;
  bool rejectLogin = false;
  bool garbled = false;

  int count(String endpoint) =>
      _requests.where((request) => request == endpoint).length;

  _Gate holdNext(String endpoint) => _gates[endpoint] = _Gate();

  Future<http.Response> answer(http.Request request) async {
    final endpoint = request.url.pathSegments[1];
    _requests.add(endpoint);
    if (down) {
      return http.Response('down', 503);
    }
    final body = switch (endpoint) {
      'session' => {
          'sessionId': rejectLogin ? '' : 'session-new',
          'nombre': 'Cliente',
          'sucursal': 'SDQ',
        },
      'recepciones' => [
          {'recepcionID': package}
        ],
      'empresa' => {...Empresa.empty().toJson(), 'registroID': 'company-1'},
      'puntos' => {'balance': 5.0},
      _ => <Object>[],
    };
    if (garbled && endpoint == 'recepciones') {
      return http.Response('<html>', 200);
    }
    final gate = _gates.remove(endpoint);
    if (gate != null) {
      gate._reached.complete();
      await gate._release.future;
    }
    return http.Response(jsonEncode(body), 200);
  }
}
