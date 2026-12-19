import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';

/// Controlled quantity picker with a decimal input and round steppers.
///
/// Emits `null` through [onChanged] while the text is empty or invalid so the
/// parent can disable its "Add to cart" action.
class QuantityInput extends StatefulWidget {
  const QuantityInput({
    super.key,
    required this.unit,
    required this.onChanged,
    this.initialQuantity = 1,
    this.maxQuantity = 100,
    this.existingQuantity = 0,
  });

  final String unit;
  final ValueChanged<double?> onChanged;
  final double initialQuantity;
  final double maxQuantity;
  final double existingQuantity;

  @override
  State<QuantityInput> createState() => _QuantityInputState();
}

class _QuantityInputState extends State<QuantityInput> {
  late final TextEditingController _controller;
  double? _quantity;
  String? _error;

  @override
  void initState() {
    super.initState();
    final start = _clamp(widget.initialQuantity);
    _quantity = start;
    _controller = TextEditingController(text: formatQuantity(start));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.onChanged(_quantity);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _clamp(double value) {
    final upper = widget.maxQuantity;
    if (upper <= 0) {
      return 0;
    }
    final rounded = (value * 100).round() / 100;
    if (rounded > upper) {
      return (upper * 100).round() / 100;
    }
    return rounded;
  }

  String? _validate(String raw) {
    final basic = Validators.quantity(raw);
    if (basic != null) {
      return basic;
    }
    final parsed = double.parse(raw.trim());
    if (parsed > widget.maxQuantity + 1e-9) {
      final remaining = widget.maxQuantity;
      return 'Total quantity for this item cannot exceed 100. '
          'You can add up to '
          '${formatQuantityWithUnit(remaining, widget.unit)} more.';
    }
    return null;
  }

  void _handleText(String raw) {
    final error = _validate(raw);
    setState(() {
      _error = error;
      _quantity = error == null ? double.parse(raw.trim()) : null;
    });
    widget.onChanged(_quantity);
  }

  void _apply(double value) {
    final clamped = _clamp(value);
    if (clamped <= 0) {
      return;
    }
    final text = formatQuantity(clamped);
    _controller.text = text;
    _controller.selection = TextSelection.collapsed(offset: text.length);
    setState(() {
      _quantity = clamped;
      _error = null;
    });
    widget.onChanged(clamped);
  }

  double? _lowerValue() {
    final q = _quantity;
    if (q == null) {
      return null;
    }
    if (q > 1.000001) {
      return ((q - 1) * 100).round() / 100;
    }
    if (q > 0.500001) {
      return 0.5;
    }
    if (q > 0.250001) {
      return 0.25;
    }
    return null;
  }

  double? _higherValue() {
    final q = _quantity;
    if (q == null) {
      return null;
    }
    final next = q < 1 ? 1.0 : ((q + 1) * 100).round() / 100;
    if (next > widget.maxQuantity + 1e-9) {
      return null;
    }
    return next;
  }

  @override
  Widget build(BuildContext context) {
    final lower = _lowerValue();
    final higher = _higherValue();
    final maxed = widget.maxQuantity <= 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _StepButton(
              icon: Icons.remove_rounded,
              tooltip: 'Decrease quantity',
              onTap: lower == null || maxed ? null : () => _apply(lower),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _controller,
                enabled: !maxed,
                textAlign: TextAlign.center,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction: TextInputAction.done,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                ],
                style: GoogleFonts.poppins(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: AppColors.charcoal,
                ),
                decoration: InputDecoration(
                  hintText: '0',
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 13,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: BorderSide(
                      color: _error == null
                          ? AppColors.border
                          : AppColors.error,
                    ),
                  ),
                  disabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                ),
                onChanged: _handleText,
              ),
            ),
            const SizedBox(width: 10),
            _StepButton(
              icon: Icons.add_rounded,
              tooltip: 'Increase quantity',
              onTap: higher == null || maxed ? null : () => _apply(higher),
            ),
          ],
        ),
        if (widget.unit.trim().isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'Unit: ${widget.unit.trim()}',
            key: const ValueKey('quantity-unit-label'),
            style: GoogleFonts.inter(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary,
            ),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.info_outline_rounded,
                  size: 15,
                  color: AppColors.error,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _error!,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.error,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: enabled ? AppColors.mint : AppColors.fieldFill,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 48,
            height: 48,
            child: Icon(
              icon,
              size: 22,
              color: enabled ? AppColors.forest : AppColors.textHint,
            ),
          ),
        ),
      ),
    );
  }
}
