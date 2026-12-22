import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' as intl;

import '../theme/brand_tokens.dart';
import 'brand_foundations.dart';
import 'motion_components.dart';

/// Box shared by everything the customer fills in here.
class _FieldBox extends StatelessWidget {
  const _FieldBox({required this.child, this.focused = false, this.padding});

  final Widget child;
  final bool focused;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    return AnimatedContainer(
      duration: brandMotion(context, const Duration(milliseconds: 150)),
      padding: padding,
      decoration: BoxDecoration(
        color: focused ? tokens.surface : tokens.surfaceAlt,
        borderRadius: BorderRadius.circular(tokens.radiusSm),
        border: Border.all(
          width: 2,
          color: focused
              ? tokens.accessibleForeground(
                  tokens.surface,
                  preferred: tokens.primary,
                  minimumContrast: 3,
                )
              : tokens.surfaceAlt,
        ),
      ),
      child: child,
    );
  }
}

TextStyle _fieldLabel(BrandTokens tokens) => tokens.body(
      13,
      weight: FontWeight.w500,
      color: tokens.readableMuted(tokens.surfaceAlt),
    );

/// Product selector drawn as one more field of the form.
class ProductSelector<T> extends StatelessWidget {
  const ProductSelector({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.labelFor,
    required this.onChange,
  });

  final String label;
  final List<T> options;
  final T value;
  final String Function(T option) labelFor;
  final ValueChanged<T> onChange;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    return _FieldBox(
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          itemHeight: null,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          dropdownColor: tokens.surface,
          borderRadius: BorderRadius.circular(tokens.radiusSm),
          icon: Icon(
            Icons.expand_more,
            color: tokens.readableMuted(tokens.surfaceAlt),
          ),
          // The label belongs to the button, so touching it opens the list.
          selectedItemBuilder: (context) => [
            for (final option in options)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: _fieldLabel(tokens)),
                    const SizedBox(height: 2),
                    Text(
                      labelFor(option),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tokens.body(17, weight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
          ],
          items: [
            for (final option in options)
              DropdownMenuItem<T>(
                value: option,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    labelFor(option),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: tokens.body(
                      15,
                      weight:
                          option == value ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ),
          ],
          onChanged: (selected) => onChange(selected ?? value),
        ),
      ),
    );
  }
}

/// Large numeric entry with a fixed unit and no native steppers.
///
/// The unit sits on the label's line so the number owns the whole width.
class BigNumberField extends StatefulWidget {
  const BigNumberField({
    super.key,
    required this.label,
    required this.unit,
    required this.controller,
    this.focusNode,
    this.onChanged,
    this.onSubmitted,
    this.textInputAction,
    this.hint = '0.00',
  });

  final String label;
  final String unit;
  final TextEditingController controller;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onSubmitted;
  final TextInputAction? textInputAction;
  final String hint;

  @override
  State<BigNumberField> createState() => _BigNumberFieldState();
}

class _BigNumberFieldState extends State<BigNumberField> {
  FocusNode? _ownNode;
  bool _focused = false;

  FocusNode get _node => widget.focusNode ?? (_ownNode ??= FocusNode());

  @override
  void dispose() {
    _ownNode?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    final number = tokens.head(26, height: 1.25);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _node.requestFocus,
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onFocusChange: (focused) => setState(() => _focused = focused),
        child: _FieldBox(
          focused: _focused,
          padding: const EdgeInsets.fromLTRB(10, 7, 10, 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(widget.label, style: _fieldLabel(tokens)),
                  ),
                  const SizedBox(width: BrandSpace.xxs),
                  Text(
                    widget.unit,
                    style: _fieldLabel(tokens)
                        .copyWith(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              TextField(
                controller: widget.controller,
                focusNode: _node,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                textInputAction: widget.textInputAction,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(
                    RegExp(r'^\d*[\.,]?\d{0,2}'),
                  ),
                ],
                style: number,
                onChanged: widget.onChanged,
                onSubmitted: widget.onSubmitted == null
                    ? null
                    : (_) => widget.onSubmitted!(),
                decoration: InputDecoration(
                  hintText: widget.hint,
                  hintStyle: number.copyWith(
                    color: tokens.readableMuted(tokens.surfaceAlt),
                  ),
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One line of the quote breakdown.
class CalcConceptView {
  const CalcConceptView({
    required this.label,
    required this.amount,
    this.quantity = '',
    this.unitPrice = '',
  });

  final String label;
  final double amount;
  final String quantity;
  final String unitPrice;
}

/// The number the customer came for, and what it is made of.
///
/// The total counts up once and the bar opens with it, so the eye lands on
/// the figure and leaves knowing how much of it is tax.
class TotalsPanel extends StatelessWidget {
  const TotalsPanel({
    super.key,
    required this.label,
    required this.subtotal,
    required this.tax,
    required this.total,
    required this.currency,
  });

  final String label;
  final double subtotal;
  final double tax;
  final double total;
  final String currency;

  static const _tabular = [FontFeature.tabularFigures()];

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    final taxed = subtotal > 0 && tax > 0;
    final main = tokens.accessibleForeground(
      tokens.surface,
      preferred: tokens.primary,
      minimumContrast: 3,
    );
    final rest = tokens.readableMuted(tokens.surface);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: brandMotion(context, const Duration(milliseconds: 850)),
      curve: Curves.easeOutCubic,
      builder: (context, shown, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            liveRegion: true,
            excludeSemantics: true,
            label: '$label: $currency${_money(total)}',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: tokens.body(14, weight: FontWeight.w500, color: rest),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    '$currency${_money(total * shown)}',
                    maxLines: 1,
                    style: tokens
                        .head(40, height: 1.2)
                        .copyWith(letterSpacing: -1, fontFeatures: _tabular),
                  ),
                ),
              ],
            ),
          ),
          if (taxed) ...[
            const SizedBox(height: BrandSpace.sm),
            ExcludeSemantics(
              child: _ShareBar(
                share: subtotal / (subtotal + tax),
                shown: shown,
                first: main,
                second: rest,
              ),
            ),
          ],
          const SizedBox(height: BrandSpace.xs),
          _TotalRow(
            label: 'subtotal'.tr(),
            value: '$currency${_money(subtotal)}',
            mark: taxed ? main : null,
          ),
          Divider(height: 1, color: tokens.border),
          _TotalRow(
            label: 'impuestos'.tr(),
            value: '$currency${_money(tax)}',
            mark: taxed ? rest : null,
          ),
        ],
      ),
    );
  }
}

class _ShareBar extends StatelessWidget {
  const _ShareBar({
    required this.share,
    required this.shown,
    required this.first,
    required this.second,
  });

  final double share;
  final double shown;
  final Color first;
  final Color second;

  static const _gap = 2.0;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(BrandShape.pill),
        child: Container(
          height: 10,
          color: context.brand.surfaceAlt,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = (constraints.maxWidth - _gap) * shown;
              return Row(
                children: [
                  Container(width: width * share, color: first),
                  const SizedBox(width: _gap),
                  Container(width: width * (1 - share), color: second),
                ],
              );
            },
          ),
        ),
      );
}

class _TotalRow extends StatelessWidget {
  const _TotalRow({required this.label, required this.value, this.mark});

  final String label;
  final String value;

  /// Color of this part in the bar.
  final Color? mark;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          if (mark != null) ...[
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(shape: BoxShape.circle, color: mark),
            ),
            const SizedBox(width: BrandSpace.xs),
          ],
          Expanded(child: Text(label, style: tokens.body(15))),
          const SizedBox(width: BrandSpace.xs),
          Text(
            value,
            style: tokens
                .body(15, weight: FontWeight.w600)
                .copyWith(fontFeatures: TotalsPanel._tabular),
          ),
        ],
      ),
    );
  }
}

/// Itemised quote breakdown, drawn flat inside the card that opens it.
class ConceptTable extends StatelessWidget {
  const ConceptTable({
    super.key,
    required this.concepts,
    this.weightUnit = 'lbs',
  });

  final List<CalcConceptView> concepts;
  final String weightUnit;

  static const _columns = <int, TableColumnWidth>{
    0: FlexColumnWidth(1.5),
    1: FlexColumnWidth(0.65),
    2: FlexColumnWidth(0.85),
    3: FlexColumnWidth(0.95),
  };

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    if (concepts.isEmpty) {
      return const SizedBox.shrink();
    }
    final muted = tokens.readableMuted(tokens.surface);
    final head = tokens.body(12, weight: FontWeight.w600, color: muted);
    final cell = tokens
        .body(13, weight: FontWeight.w500)
        .copyWith(fontFeatures: TotalsPanel._tabular);
    return Table(
      columnWidths: _columns,
      defaultVerticalAlignment: TableCellVerticalAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        TableRow(
          children: [
            _TableCell('concepto'.tr(), style: head, alignEnd: false),
            _TableCell(weightUnit, style: head),
            _TableCell('unitario'.tr(), style: head),
            _TableCell('total'.tr(), style: head, last: true),
          ],
        ),
        for (final concept in concepts)
          TableRow(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: tokens.border)),
            ),
            children: [
              _TableCell(concept.label, style: cell, alignEnd: false),
              _TableCell(
                concept.quantity,
                style: cell.copyWith(color: muted),
              ),
              _TableCell(
                concept.unitPrice,
                style: cell.copyWith(color: muted),
              ),
              _TableCell(
                _money(concept.amount),
                style: cell.copyWith(fontWeight: FontWeight.w700),
                last: true,
              ),
            ],
          ),
      ],
    );
  }
}

class _TableCell extends StatelessWidget {
  const _TableCell(
    this.value, {
    required this.style,
    this.alignEnd = true,
    this.last = false,
  });

  final String value;
  final TextStyle style;
  final bool alignEnd;
  final bool last;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: 9, bottom: 9, right: last ? 0 : 6),
        child: Text(
          value,
          textAlign: alignEnd ? TextAlign.right : TextAlign.left,
          style: style,
        ),
      );
}

String _money(double value) =>
    intl.NumberFormat('#,##0.00', 'en_US').format(value);
