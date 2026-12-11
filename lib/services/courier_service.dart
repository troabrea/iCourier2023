import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:event/event.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:http/http.dart';
import 'package:event/event.dart' as event;
import 'package:flutter_cache/flutter_cache.dart' as cache;
import 'package:icourier/helpers/appcenter.dart';
import 'package:go_router/go_router.dart';
import 'package:icourier/navigation/app_routes.dart';
import 'package:icourier/services/model/estado_model.dart';
import 'package:icourier/services/model/mensaje.dart';
import '../theme/brand_config.dart';
import 'package:icourier/services/model/solicitardomicilio_model.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:location/location.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/model/calculadora_model.dart';
import 'model/assistant_settings.dart';
import '../../services/model/notificarretiro_model.dart';
import '../../services/model/postalerta_model.dart';
import '../../services/model/prealerta_model.dart';
import 'package:azblob/azblob.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:collection/collection.dart';
import 'dart:convert';
import 'package:uuid/uuid.dart';
import '../apps/appinfo.dart';
import 'app_events.dart';
import 'model/banner.dart';
import 'model/empresa.dart';
import 'model/login_model.dart';
import 'model/noticia.dart';
import 'model/pregunta.dart';
import 'model/producto.dart';
import 'model/puntos_model.dart';
import 'model/recepcion.dart';
import 'model/servicio.dart';
import 'model/sucursal.dart';

List<Noticia> noticiasFromJson(String str) =>
    List<Noticia>.from(json.decode(str).map((x) => Noticia.fromJson(x)));

String noticiasToJson(List<Noticia> data) =>
    json.encode(List<dynamic>.from(data.map((x) => x.toJson())));

List<Servicio> servicioFromJson(String str) =>
    List<Servicio>.from(json.decode(str).map((x) => Servicio.fromJson(x)));

String servicioToJson(List<Servicio> data) =>
    json.encode(List<dynamic>.from(data.map((x) => x.toJson())));

List<BannerImage> bannerFromJson(String str) => List<BannerImage>.from(
    json.decode(str).map((x) => BannerImage.fromJson(x)));

String bannerToJson(List<BannerImage> data) =>
    json.encode(List<dynamic>.from(data.map((x) => x.toJson())));

List<Mensaje> mensajeFromJson(String str) =>
    List<Mensaje>.from(json.decode(str).map((x) => Mensaje.fromJson(x)));

List<Sucursal> sucursalFromJson(String str) =>
    List<Sucursal>.from(json.decode(str).map((x) => Sucursal.fromJson(x)));

String sucursalToJson(List<Sucursal> data) =>
    json.encode(List<dynamic>.from(data.map((x) => x.toJson())));

List<Pregunta> preguntaFromJson(String str) =>
    List<Pregunta>.from(json.decode(str).map((x) => Pregunta.fromJson(x)));

String preguntaToJson(List<Pregunta> data) =>
    json.encode(List<dynamic>.from(data.map((x) => x.toJson())));

Empresa empresaFromJson(String str) => Empresa.fromJson(json.decode(str));

String empresaToJson(Pregunta data) => json.encode(data.toJson());

List<CalculadoraResponse> calculadoraResponseFromJson(String str) =>
    List<CalculadoraResponse>.from(
        json.decode(str).map((x) => CalculadoraResponse.fromJson(x)));

List<EstadoResponse> estadoResponseFromJson(String str) =>
    List<EstadoResponse>.from(
        json.decode(str).map((x) => EstadoResponse.fromJson(x)));

String calculadoraResponseToJson(List<CalculadoraResponse> data) =>
    json.encode(List<dynamic>.from(data.map((x) => x.toJson())));

String calculadoraRequestToJson(List<CalculadoraRequest> data) =>
    json.encode(List<dynamic>.from(data.map((x) => x.toJson())));

LoginResult loginResponseFromJson(String str) =>
    LoginResult.fromJson(json.decode(str));

List<Recepcion> recepcionFromJson(
  String str, {
  bool repairTainoPackages = false,
}) =>
    List<Recepcion>.from(json.decode(str).map(
          (row) =>
              Recepcion.fromJson(row, repairTainoPackages: repairTainoPackages),
        ));

LoginResult userProfileFromJson(String str) =>
    LoginResult.fromJson(json.decode(str));

List<UserAccount> userAccountsFromJson(String str) => List<UserAccount>.from(
    json.decode(str).map((x) => UserAccount.fromJson(x)));
String userAccountsToJson(List<UserAccount> data) =>
    json.encode(List<dynamic>.from(data.map((x) => x.toJson())));

List<Producto> productoFromJson(String str) =>
    List<Producto>.from(json.decode(str).map((x) => Producto.fromJson(x)));
String productoToJson(List<Producto> data) =>
    json.encode(List<dynamic>.from(data.map((x) => x.toJson())));

List<PreAlertaDto> prealertasFromJson(String str) => List<PreAlertaDto>.from(
    json.decode(str).map((x) => PreAlertaDto.fromJson(x)));

enum ShortCutToRun {
  notificarRetiro,
  solicitarDomicilio,
  prealerta,
  postalerta,
  none,
}

class CourierService {
  static const _legacyReceptionsCacheKey = 'recepciones';

  static const receptionsEndpoint =
      'https://icourierfunctions2023.azurewebsites.net/api/recepciones'
      '?code=O8L9ICL7ETpVKjLCYDS34-g6Sz6-2OMvH6D9_RJC6xIXAzFuEDs6Mw==';

  static const loginAttempts = 3;

  @visibleForTesting
  static Duration loginRetryDelay = const Duration(milliseconds: 600);

  late String companyId;
  late AppInfo
      appInfo; // = "08811d51-77bb-4a5b-a908-7d887632307d"; // "ebb66ab7-db15-4267-9ef4-92abcb5273eb";//
  bool firstTime = true;
  ShortCutToRun shortCutToRun = ShortCutToRun.none;
  Map? optionsMap;

  /// Whether the assistant is visible for the courier or active pilot account.
  final ValueNotifier<bool> assistantEnabled = ValueNotifier<bool>(false);

  bool _assistantAvailableToAll = false;
  String _assistantAccount = '';
  int _assistantAccessRevision = 0;

  /// The assistant's configuration, parsed once per company record.
  ///
  /// It is observable because the shell can already be mounted when a fresh
  /// company record supplies a new name or avatar.
  final ValueNotifier<AssistantSettings> assistantSettings =
      ValueNotifier<AssistantSettings>(AssistantSettings.none);

  /// The raw record the parsed [assistantSettings] came from, so a company
  /// record read from cache on every screen is not re-parsed each time.
  String _assistantRecord = '';

  CourierService() {
    appInfo = GetIt.I<AppInfo>();
    companyId = appInfo.companyId;
  }

  Future<void> _destroyCache(String key) async {
    final preferences = await SharedPreferences.getInstance();
    final encodedMetadata = preferences.getString(key);
    Map<String, dynamic>? metadata;
    if (encodedMetadata != null) {
      try {
        final decoded = jsonDecode(encodedMetadata);
        if (decoded is Map<String, dynamic>) {
          metadata = decoded;
        }
      } on FormatException {
        // A malformed legacy entry is removed below with the cache key.
      }
    }

    await preferences.remove(key);
    for (final metadataKey in ['content', 'type']) {
      final storedKey = metadata?[metadataKey];
      if (storedKey is String && storedKey.isNotEmpty) {
        await preferences.remove(storedKey);
      }
    }
    await preferences.remove('${key}ExpiredAt');
  }

  /// The body of a successful response. Anything else throws, so a failed
  /// call is never remembered as data and retried from cache.
  String _successBody(Response response) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException(
          response.reasonPhrase ?? 'Error: ${response.statusCode}',
          uri: response.request?.url);
    }
    return response.body;
  }

  Future<List<Noticia>> getNoticias(bool ignoreCache) async {
    if (ignoreCache) {
      await _destroyCache('noticias');
    }
    AppCenter.trackEventAsync("${appInfo.metricsPrefixKey}_GET_NOTICIAS");
    var jsonData = await cache.remember('noticias', () async {
      final response = await get(Uri.parse(
          "https://icourierfunctions2023.azurewebsites.net/api/noticias/$companyId?code=_n9tPF7n6ipJa1pdVwjE1HkwBM2GFFX9x1xtyonGr-3lAzFuWf1yGw=="
          //"https://icourierfunctions.azurewebsites.net/api/noticias/$companyId?code=X3szWXfFCm2QfbebJIDsWIYGVxmqCJtPvIRgLK4cqzdxVQanXaJoaw=="
          ));

      return response.body;
    }, 60 * 20);
    return noticiasFromJson(jsonData);
  }

  Future<List<Producto>> getProductos(bool ignoreCache) async {
    if (ignoreCache) {
      await _destroyCache('productos');
    }
    AppCenter.trackEventAsync("${appInfo.metricsPrefixKey}_GET_PRODUCTOS");
    var jsonData = await cache.remember('productos', () async {
      final response = await get(Uri.parse(
          "https://icourierfunctions2023.azurewebsites.net/api/productos/$companyId?code=-PG1iVKL1Uz4hl-Hr7ngl4djLHEyEYfd_Eg2Ub9w1c7MAzFu0MFcGA=="));
      //"https://icourierfunctions.azurewebsites.net/api/productos/$companyId?code=YgH3eocpwnKeq23us7yRp95a8xwWC4fTjXwmJNlwCzBZCsmInv0mnQ=="));
      return response.body;
    }, 60 * 20);
    return productoFromJson(jsonData);
  }

  Future<List<Servicio>> getServicios(bool ignoreCache) async {
    ignoreCache = true;
    if (ignoreCache) {
      await _destroyCache('servicios');
    }
    AppCenter.trackEventAsync("${appInfo.metricsPrefixKey}_GET_SERVICIOS");
    var jsonData = await cache.remember('servicios', () async {
      final response = await get(Uri.parse(
          "https://icourierfunctions2023.azurewebsites.net/api/servicios/$companyId?code=LzA3Hq-PvVbdiWbdLkzSJ3XG6zPiCTznrhpOtW-eb9MgAzFuw5g9Cg=="));
      //"https://icourierfunctions.azurewebsites.net/api/servicios/$companyId?code=g7YCaekeaJa8aTrOaovkPDOaMQ44pmmMcgkbs5QZJN8njhpxTQFJUw=="));
      return response.body;
    }, 60 * 20);
    return servicioFromJson(jsonData);
  }

  Future<List<BannerImage>> getBanners(
      {bool hideIfLogged = false, bool ignoreCache = false}) async {
    if (hideIfLogged) {
      var sessionId = (await cache.load('sessionId', ''))
          .toString(); //  prefs.getString('sessionId');
      if (sessionId.isNotEmpty) {
        return <BannerImage>[].toList();
      }
    }
    if (ignoreCache) {
      await _destroyCache('banners');
    }
    var jsonData = await cache.remember('banners', () async {
      final response = await get(Uri.parse(
          "https://icourierfunctions2023.azurewebsites.net/api/banners/$companyId?code=fpFuqeZ91UzYpzeIGnUrsnwmm1nR4bWFW-k0pdYHTgKOAzFu_7ZUkg=="));
      //"https://icourierfunctions.azurewebsites.net/api/banners/$companyId?code=OMjjM8DkJSlKfsKAoLEiC8W0nh1rDIvYVfLcuWQGXB1XVyqXD04/dw=="));
      return _successBody(response);
    }, 60 * 20);
    return bannerFromJson(jsonData);
  }

  Future<List<Mensaje>> getMensajes({bool ignoreCache = false}) async {
    if (ignoreCache) {
      await _destroyCache('mensajes');
    }
    AppCenter.trackEventAsync("${appInfo.metricsPrefixKey}_GET_MENSAJES");
    var jsonData = await cache.remember('mensajes', () async {
      const sucursal = '_';
      final url =
          "https://icourierfunctions2023.azurewebsites.net/api/mensajes/$companyId/$sucursal?code=sgsbr3vJyIYTiYoOA3GlDz3ESL8eq6O3PGEbmaLddpg9AzFuivejSw==";

      final response = await get(Uri.parse(url));

      return _successBody(response);
    }, 60 * 20);

    final cutoff = DateTime.now().subtract(const Duration(days: 30));
    final mensajes = mensajeFromJson(jsonData)
        .where((message) => !message.deleted && message.fecha.isAfter(cutoff))
        .toList();
    final readMessagesRaw =
        (await cache.load("messages_leidos", "")).toString();
    final readMessages = readMessagesRaw.split(",").toList();
    for (final readMessageId in readMessages) {
      final mensaje = mensajes
          .firstWhereOrNull((element) => element.registroId == readMessageId);
      if (mensaje != null) {
        mensaje.read = true;
      }
    }
    final unReadMessages =
        mensajes.where((e) => !e.read).map((e) => e.registroId).toList();
    GetIt.I<event.Event<UnreadMessagesChanged>>()
        .broadcast(UnreadMessagesChanged(unReadMessages.length));
    return mensajes;
  }

  Future<void> setMessagesRead(List<String> mensajesToMark) async {
    if (mensajesToMark.isEmpty) return;
    //
    final readMessagesRaw =
        (await cache.load("messages_leidos", "")).toString();
    final readMessages = readMessagesRaw.split(",").toList();
    readMessages.addAll(mensajesToMark);
    final newReadMessages = readMessages.toSet().toList();
    await cache.write("messages_leidos", newReadMessages.join(","));
    final mensajes = await getMensajes();
    for (var readMessageId in newReadMessages) {
      final mensaje = mensajes
          .firstWhereOrNull((element) => element.registroId == readMessageId);
      if (mensaje != null) {
        mensaje.read = true;
      }
    }
    final unReadMessages =
        mensajes.where((e) => !e.read).map((e) => e.registroId).toList();
    GetIt.I<event.Event<UnreadMessagesChanged>>()
        .broadcast(UnreadMessagesChanged(unReadMessages.length));
  }

  Future<List<Sucursal>> getSucursales(bool ignoreCache,
      {bool trackEvent = true}) async {
    if (ignoreCache) {
      await _destroyCache('sucursales');
    }
    if (trackEvent) {
      AppCenter.trackEventAsync("${appInfo.metricsPrefixKey}_GET_SUCURSALES");
    }
    var jsonData = await cache.remember('sucursales', () async {
      final url =
          "https://icourierfunctions2023.azurewebsites.net/api/sucursales/$companyId?code=fM2zwJ-r5lxSzqmDKNIPuhr_F9Bp20rVSKpnm0_uwIoJAzFue_-i3A==";
      final response = await get(Uri.parse(url));
      //"https://icourierfunctions.azurewebsites.net/api/sucursales/$companyId?code=l9nBF9apVrNVHLBb4seWuVN1Do7HPlSIIaZhjMCq7IW3wNknz3gdJQ=="));
      return response.body;
    }, 60 * 20);
    return sucursalFromJson(jsonData);
  }

  Future<List<Pregunta>> getPreguntas(bool ignoreCache) async {
    if (ignoreCache) {
      await _destroyCache('preguntas');
    }

    AppCenter.trackEventAsync("${appInfo.metricsPrefixKey}_GET_PREGUNTAS");

    var jsonData = await cache.remember('preguntas', () async {
      final response = await get(Uri.parse(
          "https://icourierfunctions2023.azurewebsites.net/api/preguntas/$companyId?code=uij0AAno9gRDvYnZkQlMPTeo9olKXhhcIkG-TFaWZ_O9AzFuX2X5NA=="));
      //"https://icourierfunctions.azurewebsites.net/api/preguntas/$companyId?code=UCr6KrTYCBAf8DKJ/7oGNoRVauZtPByH/ocWH/yFA5gh0j0ZxwR6ow=="));
      return response.body;
    }, 60 * 20);
    return preguntaFromJson(jsonData);
  }

  Future<Empresa> getEmpresa(
      {bool ignoreCache = false,
      bool forceFirstTime = false,
      bool retryEmtpy = false}) async {
    try {
      if (ignoreCache) {
        await _destroyCache('empresa');
      }

      if (forceFirstTime) {
        firstTime = true;
      }

      if (firstTime) {
        firstTime = false;
        await _refreshEmpresa();
      }

      var jsonData = await cache.remember('empresa', () async {
        final response = await get(Uri.parse(
            "https://icourierfunctions2023.azurewebsites.net/api/empresa/$companyId?code=tmBga3gqhedXc6s-nogXXN-pT9c_0MI5ENsa96Hceu5fAzFuwupkVg=="));
        //  "https://icourierfunctions2023.azurewebsites.net/api/empresa/$companyId?code=tmBga3gqhedXc6s-nogXXN-pT9c_0MI5ENsa96Hceu5fAzFuwupkVgpo"));
        //"https://icourierfunctions.azurewebsites.net/api/empresa/$companyId?code=LZ6v34a6bVN5NQKM/I/IWUd9WujwKzrlWKJogP9EKKhQvapa7F5R0A=="));

        optionsMap = null;
        return _successBody(response);
      });

      var result = empresaFromJson(jsonData);
      _rememberAssistant(result);

      if (optionsMap == null) {
        try {
          optionsMap = json.decode(result.options);
        } catch (e) {
          optionsMap = <String, dynamic>{};
        }
      }
      return result;
    } catch (ex) {
      if (retryEmtpy) {
        return Empresa.empty();
      }
      rethrow;
    }
  }

  /// Keeps the assistant module reachable without awaiting [getEmpresa].
  void _rememberAssistant(Empresa empresa) {
    if (empresa.assistantSettings == _assistantRecord &&
        empresa.hasAssistantModule == _assistantAvailableToAll) {
      return;
    }
    _assistantAvailableToAll = empresa.hasAssistantModule;
    if (empresa.assistantSettings != _assistantRecord) {
      _assistantRecord = empresa.assistantSettings;
      assistantSettings.value = AssistantSettings.parse(_assistantRecord);
    }
    assistantEnabled.value = _assistantAvailableToAll;
    unawaited(refreshAssistantAccess());
  }

  /// Updates pilot visibility after session restore, login or account changes.
  Future<void> setAssistantAccount(String account) async {
    final activeAccount = account.trim();
    if (activeAccount == _assistantAccount) {
      return;
    }
    _assistantAccount = activeAccount;
    assistantEnabled.value = _assistantAvailableToAll;
    await refreshAssistantAccess();
  }

  /// Checks pilot visibility for the current account when the app resumes.
  Future<void> refreshAssistantAccess() async {
    final revision = ++_assistantAccessRevision;
    final settings = assistantSettings.value;
    final endpoint = settings.mobileAccessEndpoint;
    if (_assistantAvailableToAll ||
        _assistantAccount.isEmpty ||
        endpoint == null ||
        settings.apiKey.isEmpty) {
      assistantEnabled.value = _assistantAvailableToAll;
      return;
    }

    var enabled = false;
    try {
      final response = await post(
        endpoint,
        headers: {
          'Content-Type': 'application/json',
          'X-Api-Key': settings.apiKey,
        },
        body: jsonEncode({
          'empresaId': companyId,
          'userAccount': _assistantAccount,
        }),
      ).timeout(const Duration(seconds: 5));
      if (response.statusCode == HttpStatus.ok) {
        final Object? result = jsonDecode(response.body);
        enabled = result is Map<String, Object?> && result['enabled'] == true;
      }
    } on Exception {
      // A failed lookup leaves pilot access hidden.
    }

    if (revision == _assistantAccessRevision) {
      assistantEnabled.value = enabled;
    }
  }

  Future<void> _refreshEmpresa() async {
    try {
      final response = await get(Uri.parse(
          "https://icourierfunctions2023.azurewebsites.net/api/empresa/$companyId?code=tmBga3gqhedXc6s-nogXXN-pT9c_0MI5ENsa96Hceu5fAzFuwupkVg=="));
      final json = _successBody(response);
      optionsMap = null;
      await cache.write('empresa', json);
    } on Exception {
      return;
    }
  }

  Future<bool> empresaHasOption(String optionKey) async {
    if (optionsMap == null || optionsMap!.isEmpty) return false;
    return optionsMap!.containsKey(optionKey);
  }

  Future<String> empresaOptionValue(String optionKey) async {
    if (optionsMap == null ||
        optionsMap!.isEmpty ||
        !optionsMap!.containsKey(optionKey)) {
      return "";
    }
    return optionsMap![optionKey].toString();
  }

  Future<void> _validateSession() async {
    final sessionId = (await cache.load('sessionId', '')).toString();
    final userId = (await cache.load('userAccount', '')).toString();
    final password = (await cache.load('userPassword', '')).toString();
    final sucursal = (await cache.load('userSucursal', '')).toString();
    var loginResult =
        await getLoginResult(userId, password, checkForNew: false);
    if (loginResult.sessionId.isEmpty || loginResult.sucursal != sucursal) {
      await saveLoggedOutState();
      GetIt.I<Event<SessionExpired>>().broadcast(SessionExpired());
      throw Exception('Session expired');
    } else {
      await cache.write('sessionId', sessionId);
      FirebaseMessaging.instance.subscribeToTopic(
          "${appInfo.pushChannelTopic}_${userId.replaceAll("@", "").replaceAll(".", "").replaceAll(" ", "")}");
    }
  }

  Future<Puntos> getPuntos() async {
    var sessionId = (await cache.load('sessionId', '')).toString();
    if (sessionId.isEmpty) {
      return Puntos.empty();
    }

    await _validateSession();

    final uri = Uri.parse(
        "https://icourierfunctions2023.azurewebsites.net/api/puntos?code=T9_O5HIY8HBvTq2KvhlL59bMtWVHpy-EJRWHl24nS1x2AzFuEtqixA==");
    final req = RecepcionRequest(empresaId: companyId, sessionId: sessionId);
    final jsonReq = jsonEncode(req);
    final response = await post(uri, body: jsonReq);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      var puntos = Puntos.fromJson(json.decode(response.body));
      if (await empresaHasOption("PointsRedemUrl")) {
        puntos.urlCanjeo = await empresaOptionValue("PointsRedemUrl");
      }
      return puntos;
    } else {
      return Puntos.empty();
    }
  }

  Future<List<EstadoResponse>> getEstadoCuenta() async {
    var sessionId = (await cache.load('sessionId', '')).toString();

    await _validateSession();

    final uri = Uri.parse(
        "https://icourierfunctions2023.azurewebsites.net/api/estado?code=6_li5EkVBjDrA_5ItLqi1YX9KlAt9jYwHCZzCwlgFC6uAzFupT4cfg==");
    final req = RecepcionRequest(empresaId: companyId, sessionId: sessionId);
    final json = jsonEncode(req);
    final response = await post(uri, body: json);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final result = estadoResponseFromJson(response.body);
      return result.sorted((a, b) => b.diasVencidos.compareTo(a.diasVencidos));
    } else {
      return <EstadoResponse>[].toList();
    }
  }

  Future<List<CalculadoraResponse>> getCalculadoraResult(
      double libras, double valor,
      {String producto = ""}) async {
    final sessionId = (await cache.load('sessionId', '')).toString();

    var sucursalDestino = "";

    if (sessionId.isNotEmpty) {
      await _validateSession();
      final profile = await getUserProfile();
      sucursalDestino = profile.sucursal;
    }

    AppCenter.trackEventAsync("${appInfo.metricsPrefixKey}_GET_CALCULADORA");

    final uri = Uri.parse(
        "https://icourierfunctions2023.azurewebsites.net/api/calculadora?code=OXZ2S1poI-Un4oe8Eqe8GW-Jo0K77tHzYpJ1mC2mo-ZeAzFuXmN2IQ==");
    //"https://icourierfunctions.azurewebsites.net/api/calculadora?code=UpOzDP0FHR4nhMaeqns1SzhmQuhFrzpZSlP1VVIui9HzAToeJ8ky5g==");
    final req = CalculadoraRequest(
        empresaId: companyId,
        sessionId: sessionId,
        producto: producto,
        hasta: sucursalDestino,
        libras: libras,
        valorFob: valor);
    final json = jsonEncode(req);
    final response = await post(uri, body: json);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final result = calculadoraResponseFromJson(response.body);
      return result;
    } else {
      return <CalculadoraResponse>[].toList();
    }
  }

  Future<LoginResult> getLoginResult(String usuario, String clave,
      {bool checkForNew = true}) async {
    final req = LoginRequest(
        empresaId: companyId, userAccount: usuario, password: clave);
    final uri = Uri.parse(
        "https://icourierfunctions2023.azurewebsites.net/api/session?code=sLPGA2x_ZUOHZjnBBse61KVSLZSsI81kZAiS_yLK0e32AzFuyWaLyg==");
    //"https://icourierfunctions.azurewebsites.net/api/session?code=ZlU5duHfxMjRUctLShLI0cvvJWdvKnT79YBfGF8UgjPThX4Et6RKJA==");
    final json = jsonEncode(req);
    var response = await post(uri, body: json);
    // The login service fails at random with 5xx. Retry before the user sees it.
    for (var attempt = 1;
        response.statusCode >= 500 && attempt < loginAttempts;
        attempt++) {
      await Future<void>.delayed(loginRetryDelay);
      response = await post(uri, body: json);
    }
    if (response.statusCode >= 500) {
      throw SessionCheckUnavailable(response.statusCode);
    }
    final result = (response.statusCode >= 200 && response.statusCode < 300)
        ? loginResponseFromJson(response.body)
        : LoginResult(
            sessionId: "",
            nombre: "",
            email: "",
            telefono: "",
            sucursal: "",
            fotoPerfilUrl: "");
    if (result.sessionId.isNotEmpty && checkForNew) {
      await saveLoggedInState(result, usuario, clave);
      await addCurrentAccountToStore();
    }
    return result;
  }

  Future<void> clearCourierDataCache() async {
    final account = (await cache.load('userAccount', '')).toString();
    await Future.wait([
      _destroyCache(_legacyReceptionsCacheKey),
      if (account.isNotEmpty) _destroyCache(_receptionsCacheKey(account)),
    ]);
  }

  String _receptionsCacheKey(String account) =>
      '$_legacyReceptionsCacheKey:${Uri.encodeComponent(account)}';

  List<Recepcion> _decodePackageReceptions(String body) => recepcionFromJson(
        body,
        repairTainoPackages: appInfo.brandSlug == 'taino',
      );

  Future<List<PreAlertaDto>> getPrealertas() async {
    var sessionId = (await cache.load('sessionId', '')).toString();
    if (sessionId.isEmpty) {
      return <PreAlertaDto>[].toList();
    }

    await _validateSession();

    final uri = Uri.parse(
        "https://icourierfunctions2023.azurewebsites.net/api/prealertas?code=d-XHphgtD-RFeh78aElmtpqMOCQPYGsPt57hrwwTjRfjAzFuDUWRrQ==");
    final req = RecepcionRequest(empresaId: companyId, sessionId: sessionId);
    final json = jsonEncode(req);
    final response = await post(uri, body: json);
    var result = prealertasFromJson(response.body);
    return result;
  }

  Future<List<Recepcion>> getFacturados() async {
    var sessionId = (await cache.load('sessionId', ''))
        .toString(); //  prefs.getString('sessionId');
    if (sessionId == "") {
      return <Recepcion>[].toList();
    }
    final uri = Uri.parse(
        "https://icourierfunctions2023.azurewebsites.net/api/facturados?code=Igbsi2cjVeSjaLaP8DYrHDyH7HSVmDWyej7PW_uUU8GbAzFu8BroAw==");
    final req = RecepcionRequest(empresaId: companyId, sessionId: sessionId);
    final json = jsonEncode(req);
    final response = await post(uri, body: json);
    var result = recepcionFromJson(response.body);
    result.sort((a, b) {
      return b.fechaRecibido().compareTo(a.fechaRecibido());
    });
    return result;
  }

  Future<List<Recepcion>> getRecepciones(bool forceRefresh) async {
    final account = (await cache.load('userAccount', '')).toString();
    final sessionId = (await cache.load('sessionId', '')).toString();
    if (account.isEmpty || sessionId.isEmpty) {
      return <Recepcion>[];
    }
    final receptionsCacheKey = _receptionsCacheKey(account);
    if (forceRefresh) {
      final connectivity = Connectivity();
      final result = await connectivity.checkConnectivity();
      if (result != ConnectivityResult.none) {
        await Future.wait([
          _destroyCache(receptionsCacheKey),
          _destroyCache(_legacyReceptionsCacheKey),
        ]);
        await _destroyCache('empresa');
        await _destroyCache('sucursales');
        await getEmpresa();
        GetIt.I<event.Event<EmpresaRefreshFinished>>().broadcast();
      }
    }
    var jsonData = await cache.remember(receptionsCacheKey, () async {
      AppCenter.trackEventAsync("${appInfo.metricsPrefixKey}_GET_RECEPCIONES");
      await _validateSession();

      if (!await Permission.notification.isGranted) {
        await Permission.notification.request();
      }
      final uri = Uri.parse(receptionsEndpoint);
      //"https://icourierfunctions.azurewebsites.net/api/recepciones?code=bXIWbqplZhB58kuSsfo92xW7bG8SBoTzWdBzs3TjQeiQwvwo/q1laA==");
      final req = RecepcionRequest(empresaId: companyId, sessionId: sessionId);
      final json = jsonEncode(req);
      final response = await post(uri, body: json);
      return _successBody(response);
    }, 60 * 5);

    final result = _decodePackageReceptions(jsonData);
    result.sort((a, b) {
      return b.fechaRecibido().compareTo(a.fechaRecibido());
    });
    if (forceRefresh) {
      GetIt.I<event.Event<CourierRefreshRequested>>()
          .broadcast(CourierRefreshRequested());
    }

    // Update Batch
    // try {
    //   bool res = await FlutterAppBadger.isAppBadgeSupported();
    //   if (res) {
    //     var available = result.where((x) => x.disponible == true).length;
    //     if( available > 0) {
    //       FlutterAppBadger.updateBadgeCount(available);
    //     } else {
    //       FlutterAppBadger.removeBadge();
    //     }
    //   }
    // } catch (e) {
    //   //
    //   debugPrint('Failed to determine badge support');
    // }

    //
    return result;
  }

  Future<List<Recepcion>> getHistoriaRecepciones(
      DateTime desde, DateTime hasta) async {
    var sessionId = (await cache.load('sessionId', ''))
        .toString(); //  prefs.getString('sessionId');
    if (sessionId == "") {
      return <Recepcion>[].toList();
    }
    await _validateSession();

    var dateFormat = DateFormat("yyyy-MM-dd");

    AppCenter.trackEventAsync("${appInfo.metricsPrefixKey}_GET_HISTORIA");

    final uri = Uri.parse(
        "https://icourierfunctions2023.azurewebsites.net/api/historia?code=UFtMpySwLvK3tmPtw8Tj_Nr2gCJwb7v5FAs6todAO7IYAzFu4me6mQ==");
    //"https://icourierfunctions.azurewebsites.net/api/historia?code=gerWGYCG2sXQyxgxx6QHTRFtWey7Ab/oJtEPHCQQ76qVwg3BMJvI4Q==");
    final req = ConsultaHistoricaRequest(
        empresaId: companyId,
        sessionId: sessionId,
        desde: dateFormat.format(desde),
        hasta: dateFormat.format(hasta));
    final json = jsonEncode(req);
    final response = await post(uri, body: json);
    final result = _decodePackageReceptions(response.body);
    result.sort((a, b) {
      return b.fechaRecibido().compareTo(a.fechaRecibido());
    });
    return result;
  }

  Future<UserProfile> getUserProfile() async {
    var empresa = await getEmpresa();
    var cuenta = await cache.load('userAccount', "");
    var nombre = await cache.load('userName', "");
    var email = await cache.load('userEmail', "");
    var sucursal = await cache.load('userSucursal', "");
    var foto = await cache.load('userFotoPerfil', "");
    var nombreSucrusal = "";
    var telefonoSucrusal = "";
    var emailSucursal = "";
    var direccionBuzon = "";
    var whatsappSucrusal = empresa.telefonoVentas;
    var chatUrl = empresa.correoServicio;
    var buzones = <InfoBuzon>[].toList();

    final sucursales = await getSucursales(false, trackEvent: false);
    if (cuenta != "" && sucursal != "") {
      final userSucursal = (sucursales)
          .firstWhereOrNull((element) => element.codigo == sucursal);
      if (userSucursal != null) {
        nombreSucrusal = userSucursal.nombre;
        telefonoSucrusal = userSucursal.telefonoVentas;
        emailSucursal = userSucursal.email;
        if (userSucursal.telefonoOficina.isNotEmpty) {
          whatsappSucrusal = userSucursal.telefonoOficina;
        }
      }
    }
    final sucursalesBuzon = sucursales
        .where((element) => element.imagenId != "" && element.imagenId != "0")
        .toList();
    if (sucursalesBuzon.isNotEmpty) {
      sucursalesBuzon
          .sort((a, b) => a.buzonSortOrder.compareTo(b.buzonSortOrder));
      buzones = sucursalesBuzon
          .map((element) =>
              InfoBuzon(direccion: element.direccion, nombre: element.nombre))
          .toList();
    } else {
      final buzonSucursal = sucursales.firstWhereOrNull(
          (element) => element.codigo == empresa.calculadoraDesde);
      if (buzonSucursal != null) {
        direccionBuzon = "$nombre ($cuenta)\n${buzonSucursal.direccion}";
      }
    }

    if (chatUrl.isNotEmpty && chatUrl.contains("@")) {
      chatUrl = "";
    }

    if (whatsappSucrusal.isNotEmpty) {
      chatUrl = "";
    }

    return UserProfile(
        cuenta: cuenta,
        nombre: nombre,
        email: email,
        sucursal: sucursal,
        fotoPerfilUrl: foto,
        direccionBuzon: direccionBuzon,
        buzones: buzones,
        emailSucursal: emailSucursal,
        nombreSucursal: nombreSucrusal,
        telefonoSucursal: telefonoSucrusal,
        whatsappSucursal: whatsappSucrusal,
        chatUrl: chatUrl);
  }

  Future<List<UserAccount>> getStoredAccounts() async {
    var data = await cache.load('storedAccounts');
    var list =
        data == null ? <UserAccount>[].toList() : userAccountsFromJson(data);
    final containedSessionTokens =
        list.any((account) => account.sessionId.isNotEmpty);
    if (containedSessionTokens) {
      for (final account in list) {
        account.sessionId = '';
      }
      await cache.write('storedAccounts', userAccountsToJson(list));
    }
    return list;
  }

  Future<List<UserAccount>> removeAccountFromStore(UserAccount account) async {
    var list = await getStoredAccounts();
    list.removeWhere((element) => element.userAccount == account.userAccount);
    final data = userAccountsToJson(list);
    await cache.write('storedAccounts', data);
    return list;
  }

  Future<List<UserAccount>> addCurrentAccountToStore() async {
    var list = await getStoredAccounts();
    final userAccount = await cache.load('userAccount', "");
    final password = await cache.load('userPassword', "");
    final userName = await cache.load('userName', "");
    var storedAccount =
        list.firstWhereOrNull((x) => x.userAccount == userAccount);
    if (storedAccount == null) {
      list.add(UserAccount(
          sessionId: '',
          nombre: userName,
          userAccount: userAccount,
          password: password));
    } else {
      storedAccount.password = password;
      storedAccount.nombre = userName;
      storedAccount.sessionId = '';
    }
    final data = userAccountsToJson(list);
    await cache.write('storedAccounts', data);
    return list;
  }

  Future<bool> switchUserAccount(String newAccount) async {
    var list = await getStoredAccounts();
    var storedAccount =
        list.firstWhereOrNull((x) => x.userAccount == newAccount);
    if (storedAccount == null) return false;
    final LoginResult loginResult;
    try {
      loginResult = await getLoginResult(
          storedAccount.userAccount, storedAccount.password,
          checkForNew: false);
    } on SessionCheckUnavailable {
      return false;
    }
    if (loginResult.sessionId.isEmpty) return false;
    await saveLoggedOutState();
    await saveLoggedInState(
        loginResult, storedAccount.userAccount, storedAccount.password);
    // A remembered response for this account may predate the newly issued
    // session. The first frame after the switch must come from that session.
    await clearCourierDataCache();
    return true;
  }

  Future<void> saveLoggedInState(
      LoginResult loginResult, String userAccount, String userPassword) async {
    if (GetIt.I<BrandConfig>().capabilities.pushTopicUsesSessionId) {
      FirebaseMessaging.instance.subscribeToTopic(
          "${appInfo.pushChannelTopic}_${loginResult.sessionId}");
    } else {
      FirebaseMessaging.instance
          .subscribeToTopic("${appInfo.pushChannelTopic}_$userAccount");
    }
    // Posthog().identify(
    //     userId: '${appInfo.metricsPrefixKey}_{userAccount}',
    //     userProperties: {"courier": appInfo.metricsPrefixKey});
    await cache.write('sessionId', loginResult.sessionId);
    await cache.write('userAccount', userAccount);
    await cache.write('userPassword', userPassword);
    await cache.write('userName', loginResult.nombre);
    await cache.write('userEmail', loginResult.email);
    await cache.write('userSucursal', loginResult.sucursal);
    await cache.write('userFotoPerfil', loginResult.fotoPerfilUrl);
    //
  }

  Future<void> saveLoggedOutState() async {
    // Posthog().identify(userId: 'not_authenticated');
    var userAccount = await cache.load('userAccount', "") as String;
    var sessionId = await cache.load('sessionId', "") as String;
    final pushTopicUsesSessionId =
        GetIt.I<BrandConfig>().capabilities.pushTopicUsesSessionId;
    if (pushTopicUsesSessionId && sessionId.isNotEmpty) {
      FirebaseMessaging.instance
          .unsubscribeFromTopic("${appInfo.pushChannelTopic}_$sessionId");
    }
    if (!pushTopicUsesSessionId && userAccount.isNotEmpty) {
      FirebaseMessaging.instance
          .unsubscribeFromTopic("${appInfo.pushChannelTopic}_$userAccount");
    }

    await clearCourierDataCache();

    await cache.write('sessionId', "");
    await cache.write('userAccount', "");
    await cache.write('userPassword', "");
    await cache.write('userName', "");
    await cache.write('userEmail', "");
    await cache.write('userSucursal', "");
    await cache.write('userFotoPerfil', "");

    // Clear application badge
    // try {
    //   bool res = await FlutterAppBadger.isAppBadgeSupported();
    //   if (res) {
    //     FlutterAppBadger.removeBadge();
    //   }
    // } catch (e) {
    //   //
    //   debugPrint('Failed to determine badge support');
    // }
  }

  Future<void> resetPassword(String cuenta, String email) async {
    final empresa = await getEmpresa();
    final resetConfig = GetIt.I<BrandConfig>().passwordReset;
    if (resetConfig.enabled) {
      final endpoint = resetConfig.urlTemplate.replaceFirst(
        '{email}',
        Uri.encodeComponent(email),
      );
      final response = await get(
        Uri.parse(endpoint),
        headers: resetConfig.headers,
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception(response.reasonPhrase);
      }
      return;
    }
    final req = PasswordResetModel(
        empresaId: empresa.registroId, account: cuenta, email: email);
    final uri = Uri.parse(
        "https://icourierfunctions2023.azurewebsites.net/api/rememberpassword?code=jwj3RkB8ebqFF3DUQa3V1pyVvOvGv_Ue_nOPNZwkkI7BAzFuK3uAHg==");
    //"https://icourierfunctions.azurewebsites.net/api/rememberpassword?code=XjJELASMoVOdOPW2BMG8og7C0g/o1jaSfnc4SRWZYSCejiKXhX1BEQ==");
    final json = jsonEncode(req);
    final response = await post(uri, body: json);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(response.reasonPhrase);
    }
  }

  Future<void> launchReferirAmigoUrl() async {
    await _validateSession();

    final empresa = await getEmpresa();
    final cuenta = await cache.load('userAccount', "");
    final password = await cache.load('userPassword', "");
    var url = empresa.urlServidor;
    url = "$url?UsuarioID=$cuenta&UsuarioPW=$password&UrlID=Refiere&mn=0";
    url = Uri.encodeFull(url);

    var paymentUrl = await empresaOptionValue("PaymentsUrl");
    if (paymentUrl.isNotEmpty) {
      url = paymentUrl;
    }

    final uri = Uri.parse(url);

    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> launchOnlinePayment(BuildContext context) async {
    await _validateSession();

    final empresa = await getEmpresa();
    final cuenta = await cache.load('userAccount', "");
    final password = await cache.load('userPassword', "");
    var url = empresa.urlServidor;
    url = "$url?UsuarioID=$cuenta&UsuarioPW=$password&UrlID=pagos&mn=0";
    url = Uri.encodeFull(url);

    var paymentUrl = await empresaOptionValue("PaymentsUrl");
    if (paymentUrl.isNotEmpty) {
      url = paymentUrl;
    }

    final paymentBrowserMode = await empresaOptionValue("UseExternalBrowser");
    final useExternalBrowser = (paymentBrowserMode == "1" ||
        paymentBrowserMode.toLowerCase() == "true");

    // url = url.replaceAll("http://", "https://");

    if (!context.mounted) return;

    AppCenter.trackEventAsync("${appInfo.metricsPrefixKey}_PAGAR_ENLINEA");

    if (useExternalBrowser) {
      final uri = Uri.parse(url);
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      await context.push<void>(AppRoutes.onlinePayment, extra: url);
    }
  }

  double calculateDistance(lat1, lon1, lat2, lon2) {
    var p = 0.017453292519943295;
    var c = cos;
    var a = 0.5 -
        c((lat2 - lat1) * p) / 2 +
        c(lat1 * p) * c(lat2 * p) * (1 - c((lon2 - lon1) * p)) / 2;
    return 12742 * asin(sqrt(a));
  }

  Future<String> notificaRetiro({String puntoRetiro = ""}) async {
    final empresa = await getEmpresa();
    if (!empresa.hasNotifyModule) {
      return 'Funcionalidad no disponible.';
    }

    final codSucrusal = (await cache.load('userSucursal', '')).toString();
    if (codSucrusal.isEmpty) {
      return 'Funcionalidad no disponible.';
    }

    var sucursal = (await getSucursales(false, trackEvent: false))
        .firstWhereOrNull((x) => x.codigo == codSucrusal);
    if (sucursal == null) return 'Funcionalidad no disponible';

    var sessionId = (await cache.load('sessionId', ''))
        .toString(); //  prefs.getString('sessionId');
    if (sessionId == "") {
      return 'Funcionalidad no disponible';
    }

    var cuenta = await cache.load('userAccount', "");
    if (cuenta == "") {
      return 'Funcionalidad no disponible';
    }

    var paquetes = (await getRecepciones(false))
        .where((e) => e.disponible)
        .map((e) => e.recepcionID)
        .toList();
    if (paquetes.isEmpty) {
      return 'Funcionalidad no disponible';
    }

    if (puntoRetiro.isNotEmpty) {
      cuenta = puntoRetiro;
    }

    if (empresa.minDistanceToNotify > 0) {
      var status = await Permission.locationWhenInUse.status;

      if (!status.isGranted) {
        if (status.isPermanentlyDenied) {
          return 'Esta funcionalidad requiere permiso de GPS, favor intentar nuevamente, luego de activarlo en la configuración de su dispositivo.';
        }
        await Permission.locationWhenInUse.request();
        return 'Favor intentar nuevamente, luego de activar el permiso de GPS.';
      }

      if (await Permission.locationWhenInUse.isGranted) {
        Location location = Location();
        var locationData = await location.getLocation();
        var userLatitude = locationData.latitude ?? 0.00;
        var userLongitude = locationData.longitude ?? 0.00;
        var distance = calculateDistance(userLatitude, userLongitude,
                sucursal.latitud, sucursal.longitud) *
            1000;

        if (distance > empresa.minDistanceToNotify) {
          return 'Debe estar a menos de ${empresa.minDistanceToNotify / 1000} km. de su sucursal de retiro para poder ejecutar esta operación.';
        }
      }
    }

    await _validateSession();
    AppCenter.trackEventAsync("${appInfo.metricsPrefixKey}_NOTIFICAR_RETIRO");
    //final uri = Uri.parse("https://icourierfunctions.azurewebsites.net/api/notificarretiro?code=8WQvaSc2WvgWwsdZms/GYsWgI2V3FxAt4SrtQv4N6xa1NbPXTpybsg==");
    final uri = Uri.parse(
        "https://icourierfunctions2023.azurewebsites.net/api/notificarretiro?code=wDhDdAsMvYhvy9WvDhZfn9dMK0s-hOMGgEbiuhDYl3tcAzFuEGrkmA==");
    var req =
        NotificarRetiroModel(empresa.registroId, sessionId, cuenta, paquetes);
    final json = jsonEncode(req);
    final response = await post(uri, body: json);
    return (response.statusCode >= 200 && response.statusCode <= 299)
        ? ""
        : response.reasonPhrase!;
  }

  Future<String> solicitaDomicilio(List<String> paquetes) async {
    final empresa = await getEmpresa();
    if (!empresa.hasDelivery) {
      return 'Funcionalidad no disponible.';
    }

    var sessionId = (await cache.load('sessionId', ''))
        .toString(); //  prefs.getString('sessionId');
    if (sessionId == "") {
      return 'Funcinalidad no disponible';
    }

    var cuenta = await cache.load('userAccount', "");
    if (cuenta == "") {
      return 'Funcinalidad no disponible';
    }

    await _validateSession();

    AppCenter.trackEventAsync(
        "${appInfo.metricsPrefixKey}_SOLICITAR_DOMICILIO");

    //final uri = Uri.parse("https://icourierfunctions.azurewebsites.net/api/notificarretiro?code=8WQvaSc2WvgWwsdZms/GYsWgI2V3FxAt4SrtQv4N6xa1NbPXTpybsg==");
    final uri = Uri.parse(
        "https://icourierfunctions2023.azurewebsites.net/api/solicitardomicilio?code=wIMWih5RrwiTtkIdDmmOwlLKiABtc2ETEqtar04wnIsaAzFuGmU9Mg==");
    var req = SolicitarDomicilioModel(empresa.registroId, sessionId, paquetes);
    final json = jsonEncode(req);
    final response = await post(uri, body: json);
    return (response.statusCode >= 200 && response.statusCode <= 299)
        ? ""
        : response.reasonPhrase!;
  }

  Future<String> sendPreAlerta(PreAlertaModel preAlerta, XFile file) async {
    try {
      var sessionId = (await cache.load('sessionId', ''))
          .toString(); //  prefs.getString('sessionId');
      if (sessionId == "") {
        return "Sesión inválida";
      }
      await _validateSession();

      AppCenter.trackEventAsync("${appInfo.metricsPrefixKey}_SEND_PREALERTA");

      var storage = AzureStorage.parse(
          'DefaultEndpointsProtocol=https;AccountName=barolitblobstorage;AccountKey=SQgzWYWHLYFscpvX2cuf9NI4ZPMPtfjEWVW3WEQ8qnKZh7ColquKRM5r0sj7EZXBAbv7D6HK9c7+kzziLEoI0w==;EndpointSuffix=core.windows.net');

      String fileName =
          const Uuid().v1().toString() + File(file.path).uri.pathSegments.last;

      // var fileName = Uuid().v1().toString() + ".jpg";
      var azPath = "/icourier/$fileName";

      Uint8List bytes = await file.readAsBytes();
      await storage.putBlob(azPath, bodyBytes: bytes);

      //

      final uri = Uri.parse(
          "https://icourierfunctions2023.azurewebsites.net/api/prealerta?code=FFkkK6qTy-H5z3YAQ6c7lyEPl8IDIXVIz9YLaZjOGD57AzFuGJRY-A==");
      //"https://icourierfunctions.azurewebsites.net/api/prealerta?code=cxsYglMU8mj4ECTBek9NpgudSAuMh8aaZsG/oSYdmknJ/IhyNWGlwA==");

      var imageUrl =
          "https://barolitblobstorage.blob.core.windows.net/icourier/$fileName";

      var req = PreAlertaModel(
          companyId,
          sessionId,
          preAlerta.transportista,
          preAlerta.tracking,
          preAlerta.fob,
          preAlerta.contenido,
          preAlerta.proveedor,
          preAlerta.fecha,
          imageUrl);
      final json = jsonEncode(req);
      final response = await post(uri, body: json);
      final strResponse =
          (response.statusCode >= 200 && response.statusCode < 299)
              ? response.body
              : "Error enviando pre-alerta.";
      //
      return strResponse;
    } catch (ex) {
      return "Error inesperado enviando pre-alerta.";
    }
  }

  Future<bool> updateProfilePhoto(XFile file) async {
    try {
      var sessionId = (await cache.load('sessionId', '')).toString();
      if (sessionId == "") {
        return false;
      }

      var cuenta = (await cache.load('userAccount', '')).toString();
      if (cuenta == "") {
        return false;
      }

      AppCenter.trackEventAsync("${appInfo.metricsPrefixKey}_UPDATE_PHOTO");

      var storage = AzureStorage.parse(
          'DefaultEndpointsProtocol=https;AccountName=barolitblobstorage;AccountKey=SQgzWYWHLYFscpvX2cuf9NI4ZPMPtfjEWVW3WEQ8qnKZh7ColquKRM5r0sj7EZXBAbv7D6HK9c7+kzziLEoI0w==;EndpointSuffix=core.windows.net');

      String fileName =
          const Uuid().v1().toString() + File(file.path).uri.pathSegments.last;

      //var fileName = Uuid().v1().toString() + ".jpg";

      var azPath = "/icourier/$fileName";
      Uint8List bytes = await file.readAsBytes();
      await storage.putBlob(azPath, bodyBytes: bytes);
      final uri = Uri.parse(
          "https://icourierfunctions2023.azurewebsites.net/api/updateprofilephoto?code=56vau-MkXBEyef6NKfRwRBq1ins7ANsdab9bdQGPeRKXAzFu_RE8Cg==");
      //Uri.parse("https://icourierfunctions.azurewebsites.net/api/updateprofilephoto?code=hQ8Sz4aQv6grvBj0P4z/MppLEDnRYNohAWqxdORRuDYTGzpGAwknxQ==");

      var imageUrl =
          "https://barolitblobstorage.blob.core.windows.net/icourier/$fileName";

      var req = UserProfileModel(
          cuenta: cuenta, empresaId: companyId, photoUrl: imageUrl);

      final json = jsonEncode(req);
      final response = await post(uri, body: json);
      //
      var okResult = (response.statusCode >= 200 && response.statusCode < 299);
      if (okResult) {
        await cache.write('userFotoPerfil', imageUrl);
      }
      return okResult;
    } catch (ex) {
      return false;
    }
  }

  Future<Map<String, String>> getProfileUrl() async {
    final userId = (await cache.load('userAccount', '')).toString();
    final password = (await cache.load('userPassword', '')).toString();

    return <String, String>{
      'UsuarioID': userId,
      'UsuarioPW': password,
    };
  }

  Future<bool> canEditProfile() async {
    if (optionsMap == null) {
      await getEmpresa(retryEmtpy: true);
    }

    final profileUrl = await empresaOptionValue('ProfileUrl');
    if (profileUrl.isNotEmpty) {
      return true;
    }
    final editProfileUrl = await empresaOptionValue('EditProfileUrl');
    return editProfileUrl.isNotEmpty;
  }

  Future<Uri?> getProfileEditUri() async {
    final fields = await getProfileUrl();
    final userId = fields['UsuarioID'] ?? '';
    final password = fields['UsuarioPW'] ?? '';
    if (companyId.isEmpty || userId.isEmpty || password.isEmpty) {
      return null;
    }

    final encodedCompany = base64Encode(utf8.encode(companyId));
    final encodedUser = base64Encode(utf8.encode(userId));
    final encodedPassword = base64Encode(utf8.encode(password));
    return Uri.parse(
      'https://icourier.barolit.net/EditProfile/'
      '$encodedCompany/$encodedUser/$encodedPassword',
    );
  }

  Future<Map<String, String>> getPaymentUrl() async {
    final userId = (await cache.load('userAccount', '')).toString();
    final password = (await cache.load('userPassword', '')).toString();

    var map = <String, String>{};
    map['ActionURL'] = 'https://micuenta.cps.iplus.app/lg-es/ut/Sesion.aspx';
    map['UsuarioID'] = userId;
    map['UsuarioPW'] = password;
    map['UrlID'] = 'pagos';

    return map;
  }

  Future<String> sendPostAlerta(PostAlertaModel postAlerta, XFile file) async {
    try {
      var sessionId = (await cache.load('sessionId', ''))
          .toString(); //  prefs.getString('sessionId');
      if (sessionId == "") {
        return "Sesión inválida";
      }
      await _validateSession();
      AppCenter.trackEventAsync("${appInfo.metricsPrefixKey}_SEND_POSTALERTA");

      var storage = AzureStorage.parse(
          'DefaultEndpointsProtocol=https;AccountName=barolitblobstorage;AccountKey=SQgzWYWHLYFscpvX2cuf9NI4ZPMPtfjEWVW3WEQ8qnKZh7ColquKRM5r0sj7EZXBAbv7D6HK9c7+kzziLEoI0w==;EndpointSuffix=core.windows.net');

      String fileName =
          const Uuid().v1().toString() + File(file.path).uri.pathSegments.last;

      //var fileName = Uuid().v1().toString() + ".jpg";

      var azPath = "/icourier/$fileName";
      Uint8List bytes = await file.readAsBytes();
      await storage.putBlob(azPath, bodyBytes: bytes);
      // https://barolitblobstorage.blob.core.windows.net/icourier/00001161-33a3-4cc7-8960-670b7ae47b30.jpg
      final uri = Uri.parse(
          "https://icourierfunctions2023.azurewebsites.net/api/postalerta?code=oqzfxlOlLyjRiMbv_J2WmFT1sEkxG62ZmvWPJUipGCqLAzFuO-NHzg==");

      var imageUrl =
          "https://barolitblobstorage.blob.core.windows.net/icourier/$fileName";

      var req = PostAlertaModel(companyId, sessionId, postAlerta.recepcionId,
          postAlerta.fob, imageUrl);

      final json = jsonEncode(req);
      final response = await post(uri, body: json);
      final result = (response.statusCode >= 200 && response.statusCode < 299)
          ? response.body
          : "Error enviado post-alerta.";
      //
      return result;
    } catch (ex) {
      return "Error inesperado enviando post-alerta.";
    }
  }

  Future<void> clearDataCache() async {
    await Future.wait([
      _destroyCache('banners'),
      _destroyCache('noticias'),
      _destroyCache('preguntas'),
      _destroyCache('servicios'),
      _destroyCache('sucursales'),
    ]);
  }
}

/// The login service failed, so it could not say whether the password is
/// still valid. Callers keep the session instead of logging the user out.
final class SessionCheckUnavailable implements Exception {
  const SessionCheckUnavailable(this.statusCode);

  final int statusCode;

  @override
  String toString() => 'SessionCheckUnavailable($statusCode)';
}
