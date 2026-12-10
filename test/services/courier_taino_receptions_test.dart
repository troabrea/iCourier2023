import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache/flutter_cache.dart' as cache;
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:icourier/apps/appinfo.dart';
import 'package:icourier/apps/bmcargo/appinfo_bmcargo.dart';
import 'package:icourier/apps/taino/appinfo_taino.dart';
import 'package:icourier/services/courier_service.dart';
import 'package:icourier/services/model/recepcion.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();

  setUpAll(() async {
    expect(kDebugMode, isTrue);
    await Firebase.initializeApp();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockDecodedMessageHandler<Object?>(
      const BasicMessageChannel<Object?>(
        'dev.flutter.pigeon.firebase_analytics_platform_interface.FirebaseAnalyticsHostApi.logEvent',
        StandardMessageCodec(),
      ),
      (_) async => <Object?>[null],
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/firebase_messaging'),
      (_) async => <String, dynamic>{},
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('flutter.baseflow.com/permissions/methods'),
      (_) async => 1,
    );
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await cache.write('userAccount', 'TEST-ACCOUNT');
    await cache.write('sessionId', 'test-session');
  });

  tearDown(() => GetIt.I.reset());

  for (final endpoint in ['historia', 'recepciones']) {
    group(endpoint, () {
      test('Taíno merges histories and restores the calendar month', () async {
        final results = await _fetch(endpoint, TainoAppInfo(), _duplicateRows);
        final reception = results.first;
        expect(reception.cantidadPaquetes, 1);
        final package = reception.paquetes.single;
        expect(package.paqueteID, '0001');
        expect(package.rastreo, 'TEST-TRACKING');
        expect(package.historia.map((event) => event.nombreEstatus), [
          'Latest',
          'Received',
          'Received',
          'Older',
          'Missing time',
          'Invalid time',
        ]);
        expect(package.historia.map((event) => event.fecha), [
          '2026.11.23',
          '2026.11.23',
          '2026.11.23',
          '2026.11.15',
          '2026.11.12',
          '2026.11.10',
        ]);
        expect(package.historia.first.fechaHora, _latest['fechaHora']);
        expect(package.historia.last.fechaHora, _invalid['fechaHora']);
        expect(package.historia[1].ciudad, 'City A');
        expect(package.historia[2].ciudad, 'City B');
        expect(results.last.paquetes.single.historia.single.nombreEstatus,
            'Another reception');
      });

      test('Taíno preserves an already corrected response', () async {
        final input = [
          _reception('TEST-RECEPTION', [
            _package([
              {..._latest, 'fecha': '2026.11.23'},
              {..._older, 'fecha': '2026.11.15'},
            ]),
          ]),
        ];
        final result = await _fetch(endpoint, TainoAppInfo(), input);
        expect(
            result.single.toJson(), Recepcion.fromJson(input.single).toJson());
      });

      test('BMCargo reads the same response without applying the workaround',
          () async {
        final result = await _fetch(endpoint, BmcargoAppInfo(), _duplicateRows);
        expect(result.map((row) => row.toJson()),
            _duplicateRows.map((row) => Recepcion.fromJson(row).toJson()));
      });
    });
  }

  test('Taíno repairs responses already stored in the reception cache',
      () async {
    GetIt.I.registerSingleton<AppInfo>(TainoAppInfo());
    await cache.write('recepciones:TEST-ACCOUNT', jsonEncode(_duplicateRows));
    final results = await CourierService().getRecepciones(false);
    expect(results.first.cantidadPaquetes, 1);
    expect(results.first.paquetes.single.historia.first.fecha, '2026.11.23');
  });
}

Future<List<Recepcion>> _fetch(
  String endpoint,
  AppInfo app,
  List<Map<String, Object?>> response,
) async {
  GetIt.I.registerSingleton<AppInfo>(app);
  final service = CourierService();
  final client = MockClient((request) async {
    expect(request.method, 'POST');
    if (request.url.path == '/api/session') {
      return http.Response('{"sessionId":"test-session"}', 200);
    }
    expect(request.url.path, '/api/$endpoint');
    expect(jsonDecode(request.body)['empresaId'], app.companyId);
    return http.Response(jsonEncode(response), 200);
  });
  return http.runWithClient(
    () => endpoint == 'historia'
        ? service.getHistoriaRecepciones(
            DateTime(2026, 11, 1), DateTime(2026, 11, 30))
        : service.getRecepciones(false),
    () => client,
  );
}

Map<String, Object?> _reception(
  String id,
  List<Map<String, Object?>> packages,
) =>
    {
      'recepcionID': id,
      'fecha': id == 'TEST-RECEPTION' ? '2026.11.13' : '2026.11.02',
      'cantidadPaquetes': packages.length,
      'paquetes': packages,
    };

Map<String, Object?> _package(List<Map<String, Object?>> events) => {
      'paqueteID': '0001',
      'rastreo': 'TEST-TRACKING',
      'historia': events,
    };

final _duplicateRows = [
  _reception('TEST-RECEPTION', [
    _package([_older, _received, _missing]),
    _package([
      _received,
      {..._received, 'ciudad': 'City B'},
      _latest,
      _invalid
    ]),
  ]),
  _reception('OTHER-RECEPTION', [
    _package([
      {..._older, 'nombreEstatus': 'Another reception'}
    ]),
  ]),
];

const _latest = {
  'paqueteID': '0001',
  'nombreEstatus': 'Latest',
  'fecha': '2026.22.23',
  'fechaHora': '2026-11-23T14:22:29.033',
};
const _received = {
  'paqueteID': '0001',
  'nombreEstatus': 'Received',
  'fecha': '2026.22.23',
  'fechaHora': '2026-11-23T14:22:29.003',
  'ciudad': 'City A',
};
const _older = {
  'paqueteID': '0001',
  'nombreEstatus': 'Older',
  'fecha': '2026.40.15',
  'fechaHora': '2026-11-15T10:40:00-04:00',
};
const _missing = {
  'paqueteID': '0001',
  'nombreEstatus': 'Missing time',
  'fecha': '2026.11.12',
};
const _invalid = {
  'paqueteID': '0001',
  'nombreEstatus': 'Invalid time',
  'fecha': '2026.11.10',
  'fechaHora': '2026-11-31T00:00:00',
};
