import 'package:equatable/equatable.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import '../../apps/appinfo.dart';
import 'package:flutter_cache/flutter_cache.dart' as cache;
import 'package:event/event.dart' as event;
import '../../services/app_events.dart';
import '../../services/courier_service.dart';
import '../../services/model/login_model.dart';
import '../../theme/brand_config.dart';

part 'courier_event.dart';
part 'courier_state.dart';

class CourierBloc extends Bloc<CourierEvent, CourierState> {
  late CourierService courierService;
  late event.Event<LoginChanged> loginChanged;
  late event.Event<CourierRefreshRequested> refreshCourier;
  String _registerUrl = '';
  late final event.Event<LogoutRequested> _logoutRequests;
  late final event.Event<SessionExpired> _sessionExpirations;

  CourierBloc(super.initialState) {
    courierService = GetIt.I<CourierService>();
    loginChanged = GetIt.I<event.Event<LoginChanged>>();
    refreshCourier = GetIt.I<event.Event<CourierRefreshRequested>>();

    _logoutRequests = GetIt.I<event.Event<LogoutRequested>>()
      ..subscribe(_onLogoutRequested);
    // The service has already cleared the stored session. Without this the
    // dashboard stays up with no session and every reload fails.
    _sessionExpirations = GetIt.I<event.Event<SessionExpired>>()
      ..subscribe(_onSessionExpired);

    on<SessionEndedEvent>((event, emit) {
      emit(CourierIsNotLoggedState(null, _registerUrl));
    });

    on<CheckLoggedEvent>((event, emit) async {
      emit(CourierIsBusyState());
      final sessionId = (await cache.load('sessionId', '')).toString();
      final cuenta = (await cache.load('userAccount', '')).toString();
      final nombre = (await cache.load('userName', '')).toString();
      final isLogged = sessionId.isNotEmpty && cuenta.isNotEmpty;
      // Only the login needs the company record, for its registration link. A
      // customer with a session goes straight in and it loads behind.
      if (isLogged) {
        emit(const CourierIsLoggedState());
        loginChanged.broadcast(LoginChanged(true, cuenta, nombre));
      }
      final empresa = await courierService.getEmpresa(retryEmtpy: true);
      _registerUrl = empresa.registerUrl;
      if (!isLogged) {
        emit(CourierIsNotLoggedState(null, _registerUrl));
        loginChanged.broadcast(LoginChanged(false, cuenta, nombre));
      }
    });

    on<TryLoginEvent>((event, emit) async {
      emit(CourierIsSubmittingState(_registerUrl));
      var empresa = (await courierService.getEmpresa(ignoreCache: true));
      _registerUrl = empresa.registerUrl;
      final LoginResult loginResult;
      try {
        loginResult =
            await courierService.getLoginResult(event.usuario, event.clave);
      } on SessionCheckUnavailable {
        emit(CourierIsNotLoggedState(
            LoginFailure.serviceUnavailable, _registerUrl));
        return;
      }
      if (loginResult.sessionId.isNotEmpty) {
        loginChanged
            .broadcast(LoginChanged(true, event.usuario, loginResult.nombre));
        emit(const CourierIsLoggedState());
      } else {
        emit(CourierIsNotLoggedState(
            LoginFailure.invalidCredentials, _registerUrl));
      }
    });

    on<UserDidLoginEvent>((event, emit) async {
      final appInfo = GetIt.I<AppInfo>();
      final config = GetIt.I<BrandConfig>();
      final topicSuffix = config.capabilities.pushTopicUsesSessionId
          ? event.sessionId
          : event.usuario;
      final pushUserTopic = "${appInfo.pushChannelTopic}_$topicSuffix";
      final pushSucursalTopic = "${appInfo.pushChannelTopic}_${event.sucursal}";
      FirebaseMessaging messaging = FirebaseMessaging.instance;
      messaging.subscribeToTopic(pushUserTopic);
      if (event.sucursal.isNotEmpty) {
        messaging.subscribeToTopic(pushSucursalTopic);
      }
      //
      loginChanged.broadcast(LoginChanged(true, event.usuario, event.nombre));
      emit(const CourierIsLoggedState());
    });

    on<LogoutEvent>((event, emit) async {
      //
      final cuenta = (await cache.load('userAccount', '')).toString();
      final sucursal = (await cache.load('userSucursal', '')).toString();
      final sessionId = (await cache.load('sessionId', '')).toString();
      final appInfo = GetIt.I<AppInfo>();
      final config = GetIt.I<BrandConfig>();
      final topicSuffix =
          config.capabilities.pushTopicUsesSessionId ? sessionId : cuenta;
      final pushUserTopic = "${appInfo.pushChannelTopic}_$topicSuffix";
      final pushSucursalTopic = "${appInfo.pushChannelTopic}_$sucursal";
      FirebaseMessaging messaging = FirebaseMessaging.instance;
      messaging.unsubscribeFromTopic(pushUserTopic);
      if (sucursal.isNotEmpty) {
        messaging.subscribeToTopic(pushSucursalTopic);
      }
      //
      emit(CourierIsBusyState());
      // Logging out must work while the server is failing: it is the way out
      // of a dashboard that cannot load.
      var empresa = (await courierService.getEmpresa(retryEmtpy: true));
      if (empresa.registerUrl.isNotEmpty) {
        _registerUrl = empresa.registerUrl;
      }
      await courierService.saveLoggedOutState();
      loginChanged.broadcast(LoginChanged(false, "", ""));
      emit(CourierIsNotLoggedState(null, _registerUrl));
    });
  }

  void _onLogoutRequested(LogoutRequested? _) => add(LogoutEvent());

  void _onSessionExpired(SessionExpired? _) => add(SessionEndedEvent());

  @override
  Future<void> close() {
    _logoutRequests.unsubscribe(_onLogoutRequested);
    _sessionExpirations.unsubscribe(_onSessionExpired);
    return super.close();
  }
}
