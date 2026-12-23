import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:event/event.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../design_system/brand_foundations.dart';
import '../design_system/brand_states.dart';
import '../design_system/content_components.dart';
import '../design_system/core_components.dart';
import '../design_system/home_actions.dart';
import '../design_system/home_components.dart';
import '../design_system/motion_components.dart';
import '../design_system/overlay_components.dart';
import '../domain/package_stage.dart';
import '../helpers/contact_action.dart';
import '../navigation/app_routes.dart';
import '../services/app_events.dart';
import '../services/courier_service.dart';
import '../services/model/login_model.dart';
import '../services/model/recepcion.dart';
import '../theme/brand_config.dart';
import '../theme/brand_tokens.dart';
import 'bloc/dashboard_bloc.dart';
import 'courier_frame.dart';
import 'cuentas_usuario.dart';

class CourierDashboard extends StatefulWidget {
  const CourierDashboard({super.key});

  @override
  State<CourierDashboard> createState() => _CourierDashboardState();
}

class _CourierDashboardState extends State<CourierDashboard>
    with WidgetsBindingObserver {
  final _service = GetIt.I<CourierService>();
  late final DashboardBloc _bloc;
  late final Event<LoginChanged> _loginChanges;
  late final Event<UnreadMessagesChanged> _unreadMessagesChanged;
  UserProfile? _profile;
  int _profileRequest = 0;
  int? _unreadCount;

  /// Last screen we had. A refresh runs through the loading state, and holding
  /// on to this keeps that from blanking the dashboard.
  DashboardLoadedState? _loaded;

  @override
  void initState() {
    super.initState();
    _unreadMessagesChanged = GetIt.I<Event<UnreadMessagesChanged>>()
      ..subscribe(_onUnreadMessagesChanged);
    _loginChanges = GetIt.I<Event<LoginChanged>>()..subscribe(_onLoginChanged);
    _service.receptionsChanged.addListener(_onReceptionsChanged);
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadProfile());
    _bloc = DashboardBloc(DashboardLoadingState())
      ..add(const LoadApiEvent(false));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _service.receptionsChanged.removeListener(_onReceptionsChanged);
    _unreadMessagesChanged.unsubscribe(_onUnreadMessagesChanged);
    _loginChanges.unsubscribe(_onLoginChanged);
    _bloc.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshIfOutdated());
    }
  }

  /// Coming back to the app shows current packages without a tap.
  Future<void> _refreshIfOutdated() async {
    if (await _service.recepcionesAreOutdated() && mounted) {
      _onReceptionsChanged();
    }
  }

  /// Another screen or a notification brought news. While a load is running,
  /// that load is the one bringing them.
  void _onReceptionsChanged() {
    if (!_isRefreshing(_bloc.state)) {
      _bloc.add(const LoadApiEvent(false));
    }
  }

  static bool _isRefreshing(DashboardState state) =>
      state is DashboardLoadingState ||
      (state is DashboardLoadedState && state.refreshing);

  /// Shows the stored profile at once and the current one when it arrives.
  Future<void> _loadProfile() async {
    final request = ++_profileRequest;
    for (final read in [
      _service.getLastKnownUserProfile,
      _service.getUserProfile,
    ]) {
      try {
        final profile = await read();
        if (!mounted || request != _profileRequest) {
          return;
        }
        if (profile != null) {
          setState(() => _profile = profile);
        }
      } catch (error) {
        debugPrint('Profile load failed: $error');
      }
    }
  }

  void _onUnreadMessagesChanged(UnreadMessagesChanged? change) {
    if (change == null || !mounted) {
      return;
    }
    setState(() => _unreadCount = change.unreadCount);
  }

  void _onLoginChanged(LoginChanged? change) {
    if (change == null || !change.loggedIn || !mounted) {
      return;
    }
    setState(() {
      _loaded = null;
      _unreadCount = null;
      _profile = null;
    });
    unawaited(_loadProfile());
    _bloc.add(const LoadApiEvent(false));
  }

  /// Runs a reload and completes when it lands.
  ///
  /// Adding the event only queues it, so returning straight away would report
  /// success before anything had happened.
  Future<void> _refresh() async {
    _bloc.add(const LoadApiEvent(true));
    unawaited(_loadProfile());
    try {
      await _bloc.stream
          .firstWhere((state) => !_isRefreshing(state))
          .timeout(const Duration(seconds: 30));
    } on TimeoutException {
      // Let go of the indicator even if the reload never reports back.
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    return BlocProvider.value(
      value: _bloc,
      child: BlocConsumer<DashboardBloc, DashboardState>(
        listener: (context, state) {
          // Here and not in the builder, which skips a state when another one
          // follows it within the same frame.
          if (state is DashboardLoadedState) {
            _loaded = state;
          }
          if (state is DashboardFinishedState && state.withErrors) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(state.errorMessage)),
            );
          }
        },
        builder: (context, state) {
          // A refresh reloads through the same loading state as a cold start.
          // Replacing the screen with placeholders would throw away the header
          // and everything under it for a second; the card's own spinner says
          // work is happening, so the last screen stays put.
          final loaded = state is DashboardLoadedState ? state : _loaded;
          if (loaded == null) {
            if (state is DashboardLoadingState) {
              return CourierLoadingScreen(config: GetIt.I<BrandConfig>());
            }
            return Scaffold(
              backgroundColor: tokens.bg,
              body: BrandErrorState(
                onRetry: () => _bloc.add(const LoadApiEvent(true)),
                // Retrying cannot fix a broken session, so the user needs a
                // way back to the login that does not mean reinstalling.
                onExit: () => GetIt.I<Event<LogoutRequested>>()
                    .broadcast(LogoutRequested()),
              ),
            );
          }
          return _DashboardContent(
            state: loaded,
            unread: _unreadCount ??
                loaded.mensajes.where((message) => !message.read).length,
            profile: _profile,
            refreshing: _isRefreshing(state),
            onRefresh: _refresh,
            onPay: () => _bloc.add(OnlinePaymentRequestEvent(context)),
            onPickup: () => _bloc.add(NotificarRetiroEvent(context)),
            onDelivery: () {
              final available = loaded.recepciones
                  .where((package) => package.disponible)
                  .toList(growable: false);
              _bloc.add(SolicitarDomicilioEvent(context, available));
            },
          );
        },
      ),
    );
  }
}

class _DashboardContent extends StatefulWidget {
  const _DashboardContent({
    required this.state,
    required this.unread,
    required this.profile,
    required this.refreshing,
    required this.onRefresh,
    required this.onPay,
    required this.onPickup,
    required this.onDelivery,
  });

  final DashboardLoadedState state;
  final int unread;
  final UserProfile? profile;

  /// A reload is in flight over the screen we are already showing.
  final bool refreshing;
  final Future<void> Function() onRefresh;
  final VoidCallback onPay;
  final VoidCallback onPickup;
  final VoidCallback onDelivery;

  @override
  State<_DashboardContent> createState() => _DashboardContentState();
}

class _DashboardContentState extends State<_DashboardContent> {
  /// Measures the expanded panel so the hand-off point follows whatever height
  /// the brand's capabilities give it, instead of a guessed constant.
  final _panelKey = GlobalKey();
  final _cardKey = GlobalKey();

  /// Height left for the actions between the packages card and the dock.
  ///
  /// Measured from what is already above them, so whatever they choose to draw
  /// can never move the number they chose it by.
  final _room = ValueNotifier<double>(0);
  double _viewport = 0;

  /// Whether the compact bar has taken over. A notifier rather than state: only
  /// the bar listens, so scrolling never rebuilds the list.
  final _collapsed = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _collapsed.dispose();
    _room.dispose();
    super.dispose();
  }

  void _measureRoom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final panel = _heightOf(_panelKey);
      final card = _heightOf(_cardKey);
      if (panel == null || card == null) {
        return;
      }
      _room.value =
          _viewport - panel - card + _cardLift - _actionsTopGap - BrandSpace.xs;
    });
  }

  static double? _heightOf(GlobalKey key) {
    final box = key.currentContext?.findRenderObject() as RenderBox?;
    return box != null && box.hasSize ? box.size.height : null;
  }

  /// How far the packages card is pulled up onto the header.
  static const double _cardLift = 30;
  static const double _actionsTopGap = 14;

  /// How much of the panel may still show when the compact bar comes in.
  static const double _takeover = 24;

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth > 0) {
      return false;
    }
    final box = _panelKey.currentContext?.findRenderObject() as RenderBox?;
    final panelHeight = box?.size.height ?? 0;
    if (panelHeight <= 0) {
      return false;
    }
    // The bar appears as the panel finishes leaving. It is either there or
    // not: tied to the finger, a scroll that stopped halfway left both names
    // on top of each other.
    final barHeight =
        MediaQuery.paddingOf(context).top + ScreenHeader.tabBandHeight;
    final handoff = panelHeight - barHeight;
    _collapsed.value = notification.metrics.pixels > handoff - _takeover;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final tokens = context.brand;
    final config = GetIt.I<BrandConfig>();
    final capabilities = config.capabilities.resolve(state.empresa);
    final unread = widget.unread;

    return Scaffold(
      backgroundColor: tokens.bg,
      // No pull gesture: the card carries a refresh button, and two ways to do
      // the same thing means one of them is always the one nobody finds.
      body: Builder(
        builder: (context) {
          final userProfile = widget.profile;
          // The assistant is a paid module. It floats above the tab bar when
          // enabled; otherwise this header position remains the branch contact
          // channel it held before.
          final assistant = state.empresa.hasAssistantModule;
          final channel = assistant ? null : resolveContactChannel(userProfile);
          final onContact = channel == null ? null : () => channel.open();
          final pending = _pending();
          final banner = state.banners.isEmpty
              ? null
              : BannerCarousel(banners: state.banners, config: config);
          final actions = BrandHeaderActions(
            unread: unread,
            onContact: onContact,
            onCarnet: () => context.push(AppRoutes.idCard),
            onMessages: () => context.push(AppRoutes.messages),
          );
          // A single scroll list, not slivers: the hero card is pulled up
          // onto the header and a sliver boundary would clip it. The bar the
          // panel collapses into therefore rides above the list rather than
          // being pinned by the viewport.
          _measureRoom();
          final list = ListView(
            padding: EdgeInsets.zero,
            children: [
              BrandManifestReveal(
                duration: const Duration(milliseconds: 420),
                child: BrandHeader(
                  key: _panelKey,
                  greeting: _firstName(userProfile),
                  accountName: userProfile?.nombre ?? '',
                  account: userProfile?.cuenta ?? '',
                  photoUrl: userProfile?.fotoPerfilUrl ?? '',
                  capabilities: capabilities,
                  unread: unread,
                  onAccounts: userProfile == null
                      ? null
                      : () => showBrandSheet<void>(
                            context,
                            scrollable: true,
                            child: CuentasUsuario(userProfile: userProfile),
                          ),
                  onContact: onContact,
                  onCarnet: () => context.push(AppRoutes.idCard),
                  onMessages: () => context.push(AppRoutes.messages),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  BrandSpace.lg,
                  0,
                  BrandSpace.lg,
                  BrandTabBar.height,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    BrandManifestReveal(
                      delay: brandManifestDelay(1),
                      child:
                          NotificationListener<SizeChangedLayoutNotification>(
                        onNotification: (_) {
                          _measureRoom();
                          return true;
                        },
                        child: SizeChangedLayoutNotifier(
                          child: KeyedSubtree(
                            key: _cardKey,
                            child: _statusCard(
                              context,
                              capabilities,
                              userProfile,
                              pending,
                              banner,
                            ),
                          ),
                        ),
                      ),
                    ),
                    // The hero card is pulled 30 up onto the header, so the
                    // flow below reclaims that space.
                    Transform.translate(
                      offset: const Offset(0, -_cardLift),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // La tarjeta héroe termina justo encima; sin este
                          // aire las dos superficies se leen como una sola.
                          const SizedBox(height: _actionsTopGap),
                          BrandManifestReveal(
                            delay: brandManifestDelay(2),
                            child: ValueListenableBuilder<double>(
                              valueListenable: _room,
                              builder: (context, room, _) => HomeActions(
                                room: room,
                                lead: QuickAction(
                                  label: _oneLine('crear_prealerta'),
                                  icon: BrandIcons.prealert,
                                  enabled: capabilities.prealerts,
                                  onTap: () =>
                                      context.push(AppRoutes.newPrealert),
                                ),
                                leadHint: 'crear_prealerta_pista'.tr(),
                                actions: _secondaryActions(
                                  context,
                                  capabilities,
                                ),
                              ),
                            ),
                          ),
                          if (capabilities.points) ...[
                            const SizedBox(height: BrandSpace.md),
                            PointsCard(
                              label: config.loyaltyLabel,
                              balance: '${state.puntos.balance}',
                              onRedeem:
                                  capabilities.payments ? widget.onPay : null,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );

          return LayoutBuilder(
            builder: (context, constraints) {
              if (_viewport != constraints.maxHeight) {
                _viewport = constraints.maxHeight;
                _measureRoom();
              }
              return NotificationListener<ScrollNotification>(
                onNotification: _onScroll,
                child: Stack(
                  children: [
                    list,
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: ValueListenableBuilder<bool>(
                        valueListenable: _collapsed,
                        builder: (context, collapsed, child) => IgnorePointer(
                          ignoring: !collapsed,
                          child: AnimatedOpacity(
                            opacity: collapsed ? 1 : 0,
                            duration: brandMotion(
                              context,
                              const Duration(milliseconds: 140),
                            ),
                            child: child,
                          ),
                        ),
                        child: ScreenHeader.tab(
                          title: _firstName(userProfile),
                          trailing: actions,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  /// Receptions the customer still has something to wait for, each with its
  /// macro stage.
  ///
  /// Delivered ones are dropped: nothing about them is pending, and counting
  /// them made the hero card say "no packages" while the group card underneath
  /// still reported one. Home now reads a single list; delivered receptions
  /// stay reachable from the history screen.
  List<({Recepcion package, PackageStage stage})> _pending() {
    final pending = <({Recepcion package, PackageStage stage})>[];
    for (final package in widget.state.recepciones) {
      if (package.retiroNotificado) {
        continue;
      }
      final stage = PackageStatusMapper.map(
        status: package.estatus,
        isAvailable: package.disponible,
        progress: package.progreso,
      ).stage;
      if (stage == PackageStage.entregado) {
        continue;
      }
      pending.add((package: package, stage: stage));
    }
    return pending;
  }

  List<Recepcion> get _pickupNotified => widget.state.recepciones
      .where((package) => package.retiroNotificado)
      .toList(growable: false);

  /// Everything the customer can start from home besides a pre-alert. What a
  /// courier does not offer is left out rather than shown disabled.
  List<QuickAction> _secondaryActions(
    BuildContext context,
    BrandCapabilities capabilities,
  ) {
    return [
      QuickAction(
        label: _oneLine('ver_prealertas'),
        shortLabel: 'prealertas'.tr(),
        icon: BrandIcons.receptions,
        enabled: capabilities.prealerts,
        onTap: () => context.push(AppRoutes.prealert),
      ),
      QuickAction(
        label: _oneLine('rastrear_paquete'),
        shortLabel: 'rastrear'.tr(),
        icon: BrandIcons.track,
        onTap: () => context.push(AppRoutes.tracking),
      ),
      QuickAction(
        label: _oneLine('consulta_historica'),
        shortLabel: 'historial'.tr(),
        icon: BrandIcons.history,
        onTap: () => context.push(AppRoutes.history),
      ),
      QuickAction(
        label: _oneLine('ver_estado_cuenta'),
        icon: BrandIcons.missingInvoice,
        enabled: capabilities.accountStatement,
        onTap: () => context.push(AppRoutes.accountStatement),
      ),
    ];
  }

  /// These labels carry a line break from when they sat inside square buttons.
  static String _oneLine(String key) => key.tr().replaceAll('\n', ' ');

  /// The home card: the count, then every state that holds a package.
  ///
  /// With nothing pending it invites a first order rather than reporting a
  /// zero.
  Widget _statusCard(
    BuildContext context,
    BrandCapabilities capabilities,
    UserProfile? profile,
    List<({Recepcion package, PackageStage stage})> pending,
    Widget? banner,
  ) {
    final pickupNotified = _pickupNotified;
    if (pending.isEmpty && pickupNotified.isEmpty) {
      return HomeStatusCard(
        banner: banner,
        onShowAddress: () => context.push(AppRoutes.idCard),
        onRefresh: widget.onRefresh,
        refreshing: widget.refreshing,
      );
    }

    final byStage = <PackageStage, List<Recepcion>>{};
    for (final entry in pending) {
      (byStage[entry.stage] ??= <Recepcion>[]).add(entry.package);
    }

    return HomeStatusCard(
      banner: banner,
      total: pending.length + pickupNotified.length,
      onOpenAll: () => context.push(AppRoutes.receptions),
      onRefresh: widget.onRefresh,
      refreshing: widget.refreshing,
      groups: [
        if (pickupNotified.isNotEmpty)
          HomeStageGroup.pickupNotified(
            count: pickupNotified.length,
            contents: _contents(pickupNotified),
            onOpen: () => context.push(AppRoutes.pickupNotified),
          ),
        for (final stage in _stageOrder)
          if ((byStage[stage] ?? const <Recepcion>[]).isNotEmpty)
            _group(context, capabilities, stage, byStage[stage]!),
      ],
    );
  }

  /// What the customer can collect leads; the rest follow the journey.
  static const _stageOrder = <PackageStage>[
    PackageStage.disponible,
    PackageStage.origen,
    PackageStage.ruta,
    PackageStage.destino,
    PackageStage.entregado,
  ];

  HomeStageGroup _group(
    BuildContext context,
    BrandCapabilities capabilities,
    PackageStage stage,
    List<Recepcion> packages,
  ) {
    // Only what the customer can collect carries actions; everything else is
    // still travelling and there is nothing to do about it yet.
    final ready = stage == PackageStage.disponible;
    final held = packages.where((package) => package.estaRetenido).toList();
    return HomeStageGroup(
      stage: stage,
      count: packages.length,
      contents: _contents(packages),
      onOpen: () => context.push(
        ready
            ? AppRoutes.available
            : '${AppRoutes.receptions}?estado=${stage.name}',
      ),
      retained: held.isEmpty
          ? null
          : HomeRetainedGroup(
              count: held.length,
              contents: _contents(held),
              onOpen: () => context.push(
                '${AppRoutes.receptions}'
                '?retenido=true&estado=${stage.name}',
              ),
            ),
      onPickup: ready ? widget.onPickup : null,
      onDelivery: ready && capabilities.delivery ? widget.onDelivery : null,
      onPay: ready && capabilities.payments ? widget.onPay : null,
    );
  }

  /// What the packages in a state actually are, without repeating a description
  /// the customer would read twice.
  String _contents(List<Recepcion> packages) {
    final seen = <String>{};
    for (final package in packages) {
      final label = package.contenido.trim().isEmpty
          ? package.suplidor.trim()
          : package.contenido.trim();
      if (label.isNotEmpty) {
        seen.add(label);
      }
    }
    return seen.join(' · ');
  }

  String _firstName(UserProfile? profile) {
    final name = profile?.nombre.trim() ?? '';
    if (name.isEmpty) {
      return 'bienvenido'.tr();
    }
    return name.split(RegExp(r'[\s,]+')).first;
  }
}
