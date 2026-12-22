import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:intl/intl.dart' as intl;
import 'package:url_launcher/url_launcher.dart';

import '../asistente/assistant_action.dart';
import '../design_system/brand_foundations.dart';
import '../design_system/brand_states.dart';
import '../design_system/calculator_components.dart';
import '../design_system/core_components.dart';
import '../design_system/motion_components.dart';
import '../services/courier_service.dart';
import '../services/model/producto.dart';
import '../theme/brand_config.dart';
import '../theme/brand_tokens.dart';
import 'bloc/calculadora_bloc.dart';

class CalculadoraPage extends StatefulWidget {
  const CalculadoraPage({super.key});

  @override
  State<CalculadoraPage> createState() => _CalculadoraPageState();
}

class _CalculadoraPageState extends State<CalculadoraPage> {
  final _weightController = TextEditingController();
  final _valueController = TextEditingController(text: '0.00');
  final _valueFocusNode = FocusNode();
  late final CalculadoraBloc _bloc;
  late final BrandConfig _config;
  List<Producto> _products = const [];
  Producto? _selectedProduct;
  String? _validationMessage;
  bool _quoteIsStale = true;

  @override
  void initState() {
    super.initState();
    _config = GetIt.I<BrandConfig>();
    _weightController.text = _config.calculator.initialWeight.toString();
    _valueFocusNode.addListener(_handleValueFocusChanged);
    _bloc = CalculadoraBloc(GetIt.I<CourierService>())
      ..add(CalculatorPrepareEvent());
  }

  @override
  void dispose() {
    _weightController.dispose();
    _valueController.dispose();
    _valueFocusNode.dispose();
    _bloc.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    return Scaffold(
      backgroundColor: tokens.bg,
      appBar: ScreenHeader.tab(
        title: 'calculadora'.tr(),
        trailing: const BrandAssistantAction(),
      ),
      body: BlocProvider.value(
        value: _bloc,
        child: BlocConsumer<CalculadoraBloc, CalculadoraState>(
          listener: (context, state) {
            if (state is CalculadoraLoadedState &&
                state.resultados.isNotEmpty &&
                !_quoteIsStale) {
              HapticFeedback.lightImpact();
            }
          },
          builder: (context, state) {
            if (state is CalculadoraPreparedState) {
              _products = state.productos;
              // A choice made against an earlier list cannot address this one:
              // after an account switch the selector would hold a product it
              // no longer lists, and the dropdown asserts on that.
              final chosen = _selectedProduct;
              _selectedProduct = chosen == null
                  ? state.productoDefault
                  : _products.firstWhere(
                      (product) => product.codigo == chosen.codigo,
                      orElse: () => state.productoDefault,
                    );
            }
            if (state is CalculadoraLoadingState && _products.isEmpty) {
              return const BrandSkeleton();
            }
            return SafeArea(
              top: false,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  BrandSpace.lg,
                  18,
                  BrandSpace.lg,
                  BrandTabBar.height,
                ),
                children: [
                  _Stage(
                    child: state is CalculadoraLoadedState && !_quoteIsStale
                        ? _Quote(
                            key: const ValueKey('quote'),
                            state: state,
                            config: _config,
                            product: _products.length > 1
                                ? _selectedProduct?.titulo
                                : null,
                            onEdit: () => setState(() => _quoteIsStale = true),
                          )
                        : _form(loading: state is CalculadoraLoadingState),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _form({required bool loading}) {
    final message = _validationMessage;
    return BrandManifestReveal(
      key: const ValueKey('form'),
      child: BrandCard(
        padding: const EdgeInsets.all(BrandSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: BigNumberField(
                      label: 'peso'.tr(),
                      unit: _config.weightUnit,
                      controller: _weightController,
                      hint: '0.0',
                      textInputAction: TextInputAction.next,
                      onChanged: (_) => _markQuoteStale(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: BigNumberField(
                      label: 'valor_fob'.tr(),
                      // FOB is declared in US dollars regardless of the
                      // currency the brand quotes in.
                      unit: r'US$',
                      controller: _valueController,
                      focusNode: _valueFocusNode,
                      textInputAction: TextInputAction.done,
                      onSubmitted: _calculate,
                      onChanged: (_) => _markQuoteStale(),
                    ),
                  ),
                ],
              ),
            ),
            if (_products.length > 1) ...[
              const SizedBox(height: 10),
              ProductSelector<Producto>(
                label: 'servicio'.tr(),
                options: _products,
                value: _selectedProduct ?? _products.first,
                labelFor: (product) => product.titulo,
                onChange: (product) => setState(() {
                  _selectedProduct = product;
                  _validationMessage = null;
                  _quoteIsStale = true;
                }),
              ),
            ],
            if (message != null) ...[
              const SizedBox(height: 10),
              _ValidationNotice(message: message),
            ],
            const SizedBox(height: 14),
            BrandPrimaryButton(
              label: 'calcular_envio'.tr(),
              onPressed: loading ? null : _calculate,
            ),
          ],
        ),
      ),
    );
  }

  void _calculate() {
    FocusScope.of(context).unfocus();
    final weight = _parseDecimal(_weightController.text);
    final value = _parseDecimal(_valueController.text);
    if (weight == null ||
        value == null ||
        weight < _config.calculator.minimumWeight ||
        value < 0) {
      HapticFeedback.mediumImpact();
      setState(() {
        _validationMessage = 'valores_calculadora_invalidos'.tr(
          args: [
            _compactNumber(_config.calculator.minimumWeight),
            _config.weightUnit,
          ],
        );
        _quoteIsStale = true;
      });
      return;
    }
    setState(() {
      _validationMessage = null;
      _quoteIsStale = false;
    });
    _bloc.add(CalculateEvent(weight, value, _selectedProduct?.codigo ?? ''));
  }

  void _markQuoteStale() {
    if (_validationMessage != null || !_quoteIsStale) {
      setState(() {
        _validationMessage = null;
        _quoteIsStale = true;
      });
    }
  }

  void _handleValueFocusChanged() {
    if (_valueFocusNode.hasFocus) {
      final editableValue = _valueController.text.replaceAll(',', '');
      _valueController.value = TextEditingValue(
        text: editableValue,
        selection: TextSelection(
          baseOffset: 0,
          extentOffset: editableValue.length,
        ),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_valueFocusNode.hasFocus) {
          return;
        }
        _valueController.selection = TextSelection(
          baseOffset: 0,
          extentOffset: _valueController.text.length,
        );
      });
      return;
    }

    final value = _parseDecimal(_valueController.text);
    if (value != null) {
      _valueController.text = _formatFob(value);
    }
  }
}

class _ValidationNotice extends StatelessWidget {
  const _ValidationNotice({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: tokens.accentWash(tokens.danger, 0.1),
          borderRadius: BorderRadius.circular(tokens.radiusSm),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: BrandSpace.sm,
            vertical: 10,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.error_outline, size: 18, color: tokens.danger),
              const SizedBox(width: BrandSpace.xs),
              Expanded(
                child: Text(
                  message,
                  style: tokens.body(
                    14,
                    weight: FontWeight.w600,
                    color: tokens.danger,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One place on the screen, two moments: what the customer writes and what it
/// costs. The answer takes the form's place, so the keyboard never covers it.
class _Stage extends StatelessWidget {
  const _Stage({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: brandMotion(context, const Duration(milliseconds: 420)),
        reverseDuration:
            brandMotion(context, const Duration(milliseconds: 120)),
        switchInCurve: Curves.easeOutExpo,
        switchOutCurve: Curves.easeInCubic,
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.topCenter,
          children: [...previous, if (current != null) current],
        ),
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.04),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        ),
        child: child,
      );
}

class _Quote extends StatefulWidget {
  const _Quote({
    super.key,
    required this.state,
    required this.config,
    required this.product,
    required this.onEdit,
  });

  final CalculadoraLoadedState state;
  final BrandConfig config;

  /// Service quoted, when there was one to choose.
  final String? product;
  final VoidCallback onEdit;

  @override
  State<_Quote> createState() => _QuoteState();
}

class _QuoteState extends State<_Quote> {
  bool _detailed = false;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    final state = widget.state;
    final config = widget.config;
    final note = tokens.body(
      13,
      color: tokens.readableMuted(tokens.bg),
      height: 1.4,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ShipmentSummary(
          text: [
            '${_compactNumber(state.libras)} ${config.weightUnit}',
            'US\$${_formatFob(state.valorFob)}',
            if (widget.product != null) widget.product!,
          ].join(' · '),
          onEdit: widget.onEdit,
        ),
        const SizedBox(height: 10),
        if (state.resultados.isEmpty)
          const BrandEmptyState(
            messageKey: 'no_resultados',
            glyph: BrandIcons.calculator,
          )
        else ...[
          BrandCard(
            shadow: true,
            padding: const EdgeInsets.fromLTRB(
              BrandSpace.md,
              BrandSpace.md,
              BrandSpace.md,
              BrandSpace.xxs,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TotalsPanel(
                  label: 'total_flete'.tr(),
                  subtotal: state.subtotal,
                  tax: state.impuestos,
                  total: state.total,
                  currency: config.currency,
                ),
                Divider(height: 1, color: tokens.border),
                _DetailToggle(
                  open: _detailed,
                  onTap: () => setState(() => _detailed = !_detailed),
                ),
                AnimatedSize(
                  duration:
                      brandMotion(context, const Duration(milliseconds: 220)),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: _detailed
                      ? Padding(
                          padding: const EdgeInsets.only(bottom: BrandSpace.xs),
                          child: ConceptTable(
                            weightUnit: config.weightUnit,
                            concepts: [
                              for (final result in state.resultados)
                                CalcConceptView(
                                  label: result.productoNombre,
                                  amount: result.neto,
                                  quantity: result.cantidad.toStringAsFixed(2),
                                  unitPrice: result.precio.toStringAsFixed(2),
                                ),
                            ],
                          ),
                        )
                      : const SizedBox(width: double.infinity),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'valores_en_moneda_sujeto_a_cambios'.tr(args: [config.currency]),
            style: note,
          ),
          if (state.valorFob >= 200) ...[
            const SizedBox(height: BrandSpace.xs),
            Text('aviso_pago_aduanal'.tr(), style: note),
          ],
          if (state.email.isNotEmpty)
            InkWell(
              onTap: () => launchUrl(Uri(scheme: 'mailto', path: state.email)),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    '${'aclaracion_estimado'.tr()}${state.email}',
                    style: note.copyWith(
                      color: tokens.accessibleForeground(
                        tokens.bg,
                        preferred: tokens.primary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

/// The form folded into one line, with the way back to it.
class _ShipmentSummary extends StatelessWidget {
  const _ShipmentSummary({required this.text, required this.onEdit});

  final String text;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    return Semantics(
      button: true,
      child: BrandCard(
        onTap: onEdit,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'tu_envio'.tr(),
                    style: tokens.body(
                      13,
                      color: tokens.readableMuted(tokens.surface),
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: tokens.body(15, weight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            const SizedBox(width: BrandSpace.sm),
            Text('editar'.tr(), style: _linkStyle(tokens)),
          ],
        ),
      ),
    );
  }
}

class _DetailToggle extends StatelessWidget {
  const _DetailToggle({required this.open, required this.onTap});

  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = _linkStyle(context.brand);
    return Semantics(
      button: true,
      expanded: open,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              Expanded(child: Text('ver_detalle'.tr(), style: style)),
              AnimatedRotation(
                turns: open ? 0.5 : 0,
                duration:
                    brandMotion(context, const Duration(milliseconds: 220)),
                child: Icon(Icons.expand_more, color: style.color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

TextStyle _linkStyle(BrandTokens tokens) => tokens.body(
      15,
      weight: FontWeight.w700,
      color: tokens.accessibleForeground(
        tokens.surface,
        preferred: tokens.primary,
        minimumContrast: 4.5,
      ),
    );

double? _parseDecimal(String value) {
  final trimmed = value.trim();
  final normalized = trimmed.contains(',') && trimmed.contains('.')
      ? trimmed.replaceAll(',', '')
      : trimmed.replaceAll(',', '.');
  return double.tryParse(normalized);
}

String _formatFob(double value) =>
    intl.NumberFormat('#,##0.00', 'en_US').format(value);

String _compactNumber(double value) => value == value.truncateToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
