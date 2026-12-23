import 'dart:async';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:icourier/helpers/appcenter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'apps/appinfo.dart';
import 'design_system/brand_foundations.dart';
import 'theme/brand_tokens.dart';
import '../../services/app_events.dart';
import 'asistente/assistant_conversation.dart';
import '../../services/assistant_service.dart';
import '../../services/courier_service.dart';

import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:form_builder_validators/form_builder_validators.dart';

import 'package:event/event.dart' as event;
import 'package:flutter_cache/flutter_cache.dart' as cache;
import 'services/notification_service.dart';
import 'navigation/app_router.dart';
import 'navigation/app_routes.dart';
import 'navigation/app_runtime_host.dart';
import 'navigation/router_session.dart';
import 'services/app_intent_bridge.dart';
import 'theme/brand_config.dart';
import 'theme/brand_config_loader.dart';
import 'theme/brand_theme.dart';
import 'theme/font_licenses.dart';
import 'widget/widget_state_store.dart';
import 'widget/widget_sync_coordinator.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  setupFlutterNotifications('');
  showFlutterNotification(message);
}

Future<void> setupFlutterNotifications(String pushDefaultTopic) async {
  if (notificationsInitialized) {
    return;
  }
  notificationChannel = const AndroidNotificationChannel(
    'high_importance_channel', // id
    'Notificaciones y Alertas',
    description:
        'Notificaciones y alertas sobre sus paquetes e información importante.', // description
    importance: Importance.high,
  );

  localNotifications = FlutterLocalNotificationsPlugin();

  /// Create an Android Notification Channel.
  ///
  /// We use this channel in the `AndroidManifest.xml` file to override the
  /// default FCM channel to enable heads up notifications.
  await localNotifications
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(notificationChannel);

  initializeLocalNotifications('whatsapp_action_category');

  /// Update the iOS foreground notification presentation options to allow
  /// heads up notifications.
  await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
    alert: true,
    badge: true,
    sound: true,
  );
  notificationsInitialized = true;

  //

  FirebaseMessaging messaging = FirebaseMessaging.instance;
  //
  if (pushDefaultTopic.isNotEmpty) {
    messaging.subscribeToTopic(pushDefaultTopic);
  }
}

/// Prepares notifications while the first screen is already being drawn.
Future<void> _startMessaging(String defaultTopic) async {
  try {
    await setupFlutterNotifications(defaultTopic);
    await FirebaseMessaging.instance.getAPNSToken();
    await FirebaseMessaging.instance.requestPermission();
  } on Exception catch (error) {
    debugPrint('Notification setup failed: $error');
  }
}

Future<void> mainShared(AppInfo appInfo) async {
  WidgetsFlutterBinding.ensureInitialized();
  registerFontLicenses();
  final brandConfig = await BrandConfigLoader.load(appInfo.brandSlug);

  // final config =
  // PostHogConfig('phc_OFUDsVNTdf1yk608hX82AT4QvPvVAiVMZcVFE4ypBVq');
  // config.debug = true;
  // config.captureApplicationLifecycleEvents = false;
  // config.host = 'https://us.i.posthog.com';
  // config.flushAt = 1;
  // await Posthog().setup(config);

  await EasyLocalization.ensureInitialized();
  // FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);

  final initiallyLoggedIn =
      (await cache.load('sessionId', '')).toString().isNotEmpty;
  final initialAccount = (await cache.load('userAccount', '')).toString();
  final initialName = (await cache.load('userName', '')).toString();
  final preferences = await SharedPreferences.getInstance();

  await Firebase.initializeApp(options: appInfo.appFirebaseOptions);

  unawaited(_startMessaging(appInfo.pushChannelTopic));
  // Set the background messaging handler early on, as a named top-level function
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  //final fcmToken = await FirebaseMessaging.instance.getToken();
  GetIt.I.registerSingleton<AppInfo>(appInfo);
  GetIt.I.registerSingleton<BrandConfig>(brandConfig);
  final courierService = CourierService();
  GetIt.I.registerSingleton<CourierService>(courierService);
  GetIt.I.registerSingleton<AssistantService>(AssistantService());
  await GetIt.I<CourierService>().clearDataCache();
  GetIt.I.registerSingleton<event.Event<UnreadMessagesChanged>>(
      event.Event<UnreadMessagesChanged>());
  GetIt.I.registerSingleton<event.Event<UserPrealertaRequested>>(
      event.Event<UserPrealertaRequested>());
  final loginChanges = event.Event<LoginChanged>();
  GetIt.I.registerSingleton<event.Event<LoginChanged>>(loginChanges);
  loginChanges.subscribe((change) {
    unawaited(courierService.setAssistantAccount(
      change != null && change.loggedIn ? change.account : '',
    ));
  });
  if (initiallyLoggedIn) {
    unawaited(courierService.setAssistantAccount(initialAccount));
  }
  GetIt.I.registerSingleton<event.Event<LogoutRequested>>(
      event.Event<LogoutRequested>());
  GetIt.I.registerSingleton<event.Event<CourierRefreshRequested>>(
      event.Event<CourierRefreshRequested>());
  GetIt.I.registerSingleton<event.Event<EmpresaRefreshFinished>>(
      event.Event<EmpresaRefreshFinished>());
  GetIt.I.registerSingleton<event.Event<ToogleBarEvent>>(
      event.Event<ToogleBarEvent>());
  GetIt.I.registerSingleton<event.Event<NoticiasDataRefreshRequested>>(
      event.Event<NoticiasDataRefreshRequested>());
  GetIt.I.registerSingleton<event.Event<SucursalesDataRefreshRequested>>(
      event.Event<SucursalesDataRefreshRequested>());
  GetIt.I.registerSingleton<event.Event<SessionExpired>>(
      event.Event<SessionExpired>());
  GetIt.I.registerSingleton<event.Event<NotificarRetiroRequested>>(
      event.Event<NotificarRetiroRequested>());
  GetIt.I.registerSingleton<event.Event<AutoNotificarRetiroRequested>>(
      event.Event<AutoNotificarRetiroRequested>());

  // Registered after the events it listens to: the conversation is dropped the
  // moment the session it belongs to ends.
  GetIt.I.registerSingleton<AssistantConversation>(
    AssistantConversation(
      logouts: GetIt.I<event.Event<LogoutRequested>>(),
      expiries: GetIt.I<event.Event<SessionExpired>>(),
    ),
  );

  WidgetsFlutterBinding.ensureInitialized();
  // On iOS, AppDelegate decides, because only it can make iOS turn the app when
  // an iPhone Duo opens.
  if (!Platform.isIOS) {
    SystemChrome.setPreferredOrientations(
        [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
  }

  //final secret = Platform.isAndroid ? appInfo.androidAnalyticsAppId : appInfo.iphoneAnalyticsAppId;

  AppCenter.startAsync(
    appSecretIOS: appInfo.iphoneAnalyticsAppId,
    appSecretAndroid: appInfo.androidAnalyticsAppId,
    enableCrashes: true,
    enableAnalytics: true,
  );
  AppCenter.trackEventAsync("${appInfo.metricsPrefixKey}_INICIO_SESION");

  runApp(EasyLocalization(
      startLocale: Locale(appInfo.defaultLocale),
      supportedLocales: appInfo.additionalLocale.isEmpty
          ? [Locale(appInfo.defaultLocale)]
          : [
              Locale(appInfo.defaultLocale),
              Locale(appInfo.additionalLocale),
            ],
      fallbackLocale: const Locale('es'),
      useOnlyLangCode: true,
      path: 'translations',
      child: MyApp(
        initiallyLoggedIn: initiallyLoggedIn,
        initialAccount: initialAccount,
        initialName: initialName,
        preferences: preferences,
      )));
}

class MyApp extends StatefulWidget {
  const MyApp({
    super.key,
    required this.initiallyLoggedIn,
    required this.initialAccount,
    required this.initialName,
    required this.preferences,
  });

  final bool initiallyLoggedIn;
  final String initialAccount;
  final String initialName;
  final SharedPreferences preferences;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  final AppInfo appInfo = GetIt.I<AppInfo>();
  final BrandConfig brandConfig = GetIt.I<BrandConfig>();
  late final RouterSession routerSession;
  late final GoRouter router;
  AppIntentBridge? appIntentBridge;
  late final WidgetSyncCoordinator widgetSyncCoordinator;

  @override
  void initState() {
    super.initState();
    routerSession = RouterSession(
      initiallyLoggedIn: widget.initiallyLoggedIn,
      initialAccount: widget.initialAccount,
      initialName: widget.initialName,
      loginChanges: GetIt.I<event.Event<LoginChanged>>(),
    );
    // The header assistant action needs the session too, and it is placed by
    // screens that never see the router.
    if (!GetIt.I.isRegistered<RouterSession>()) {
      GetIt.I.registerSingleton<RouterSession>(routerSession);
    }
    router = AppRouter.create(
      config: brandConfig,
      session: routerSession,
      preferences: widget.preferences,
      defaultTabIndex: appInfo.defaultTab,
    );
    if (Platform.isIOS) {
      final bridge = AppIntentBridge(
        openPickup: (id) => router.go(
          Uri(path: AppRoutes.available, queryParameters: {
            'pickupIntent': id,
          }).toString(),
        ),
      );
      appIntentBridge = bridge;
      GetIt.I.registerSingleton<AppIntentBridge>(bridge);
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (mounted) {
          await bridge.start();
        }
      });
    }
    widgetSyncCoordinator = WidgetSyncCoordinator(
      config: brandConfig,
      courierService: GetIt.I<CourierService>(),
      store: const MethodChannelWidgetStateStore(),
      initialBrightness:
          WidgetsBinding.instance.platformDispatcher.platformBrightness,
    )..start(
        loginChanges: GetIt.I<event.Event<LoginChanged>>(),
        refreshRequests: GetIt.I<event.Event<CourierRefreshRequested>>(),
        sessionExpirations: GetIt.I<event.Event<SessionExpired>>(),
      );
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangePlatformBrightness() {
    widgetSyncCoordinator.updateBrightness(
      WidgetsBinding.instance.platformDispatcher.platformBrightness,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widgetSyncCoordinator.refreshAfterForeground();
      unawaited(GetIt.I<CourierService>().refreshAssistantAccess());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    appIntentBridge?.dispose();
    if (appIntentBridge != null) {
      GetIt.I.unregister<AppIntentBridge>();
    }
    router.dispose();
    routerSession.dispose();
    super.dispose();
  }

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    // FlutterNativeSplash.remove();
    var delegates = context.localizationDelegates;
    delegates.addAll([
      FormBuilderLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate
    ]);
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      localizationsDelegates: delegates,
      supportedLocales: context
          .supportedLocales, //FormBuilderLocalizations.delegate.supportedLocales,
      locale: context.locale,
      title: brandConfig.name,
      theme: BrandTheme.light(brandConfig),
      darkTheme: BrandTheme.dark(brandConfig),
      themeMode: ThemeMode.system,
      routerConfig: router,
      builder: (context, child) => AppRuntimeHost(
        preferences: widget.preferences,
        navigatorKey: router.routerDelegate.navigatorKey,
        router: router,
        // For the screens with no brand header under the clock.
        child: BrandStatusBar(foreground: context.brand.text, child: child!),
      ),
    );
  }
}
