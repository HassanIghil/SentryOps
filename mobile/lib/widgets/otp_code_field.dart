import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';

/// Chambered digit OTP input with auto-advancing focus, backspace
/// navigation, paste support and auto-submit when complete.
class OtpCodeField extends StatefulWidget {
  const OtpCodeField({
    super.key,
    required this.onCompleted,
    this.onChanged,
    this.length = 6,
    this.autofocus = false,
    this.enabled = true,
    this.error = false,
  });

  final ValueChanged<String> onCompleted;
  final ValueChanged<String>? onChanged;
  final int length;
  final bool autofocus;
  final bool enabled;
  final bool error;

  @override
  State<OtpCodeField> createState() => _OtpCodeFieldState();
}

class _OtpCodeFieldState extends State<OtpCodeField> {
  late final List<TextEditingController> _controllers;
  late final List<FocusNode> _focusNodes;

  @override
  void initState() {
    super.initState();
    _controllers =
        List.generate(widget.length, (_) => TextEditingController());
    _focusNodes = List.generate(
      widget.length,
      (index) => FocusNode(
        onKeyEvent: (node, event) => _handleKeyEvent(index, event),
      ),
    );
  }

  KeyEventResult _handleKeyEvent(int index, KeyEvent event) {
    if (event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }

    if (event.logicalKey == LogicalKeyboardKey.backspace ||
        event.logicalKey == LogicalKeyboardKey.delete) {
      if (_controllers[index].text.isEmpty) {
        if (index > 0) {
          _controllers[index - 1].clear();
          _focusNodes[index - 1].requestFocus();
          widget.onChanged?.call(_value);
          setState(() {});
          return KeyEventResult.handled;
        }
      } else {
        _controllers[index].clear();
        widget.onChanged?.call(_value);
        setState(() {});
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    for (final f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  String get _value => _controllers.map((c) => c.text).join();

  /// Distribute incoming [input] (single digit or multi-digit paste) across
  /// the chambers starting at [startIndex], then advance focus.
  void _insert(int startIndex, String input) {
    final digits = input.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return;

    var i = startIndex;
    for (final ch in digits.split('')) {
      if (i >= widget.length) break;
      _controllers[i].text = ch;
      i++;
    }

    final filled = _value.length == widget.length;
    if (filled) {
      _focusNodes[widget.length - 1].unfocus();
      widget.onCompleted(_value);
    } else if (i < widget.length && i > 0) {
      _focusNodes[i].requestFocus();
    } else if (i >= widget.length) {
      _focusNodes[widget.length - 1].requestFocus();
    }
    widget.onChanged?.call(_value);
    setState(() {});
  }

  void _handleChanged(int index, String value) {
    if (value.length > 1) {
      // Paste or multi-char batch.
      _insert(index, value);
      return;
    }
    if (value.isEmpty) {
      // Backspace on an empty chamber moves focus to the previous one.
      if (index > 0) _focusNodes[index - 1].requestFocus();
      widget.onChanged?.call(_value);
      setState(() {});
      return;
    }
    _controllers[index].text = value;
    if (index < widget.length - 1) {
      _focusNodes[index + 1].requestFocus();
    } else {
      final complete = _value.length == widget.length;
      if (complete) {
        _focusNodes[index].unfocus();
        widget.onCompleted(_value);
      }
    }
    widget.onChanged?.call(_value);
    setState(() {});
  }

  void clear() {
    for (final c in _controllers) {
      c.clear();
    }
    if (widget.autofocus) _focusNodes[0].requestFocus();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final gap = 8.0;
        // Each chamber is a Padding(8px horizontal) + SizedBox(chamberWidth),
        // so it occupies chamberWidth + gap. Solve for the max fitting width.
        final chamberWidth = (constraints.maxWidth / widget.length - gap)
            .clamp(24.0, 52.0);
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(widget.length, (index) {
            final hasValue = _controllers[index].text.isNotEmpty;
            final borderColor = widget.error
                ? AppColors.error
                : hasValue
                    ? AppColors.primaryFixedDim
                    : AppColors.outline.withValues(alpha: 0.45);
            final fill = hasValue
                ? AppColors.primaryContainer.withValues(alpha: 0.35)
                : AppColors.surfaceContainer;
            return Padding(
              padding: EdgeInsets.symmetric(horizontal: gap / 2),
              child: SizedBox(
                width: chamberWidth,
                height: 56,
                child: TextField(
                  controller: _controllers[index],
                  focusNode: _focusNodes[index],
                  enabled: widget.enabled,
                  autofocus: widget.autofocus && index == 0,
                  showCursor: false,
                  textAlignVertical: TextAlignVertical.center,
                  style: GoogleFonts.inter(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppColors.onSurface,
                  ),
                  textAlign: TextAlign.center,
                  decoration: InputDecoration(
                    counterText: '',
                    filled: true,
                    fillColor: fill,
                    contentPadding: EdgeInsets.zero,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: borderColor),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: borderColor),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide:
                          BorderSide(color: AppColors.primary, width: 1.8),
                    ),
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9]'))
                  ],
                  onChanged: (value) => _handleChanged(index, value),
                  keyboardType: TextInputType.number,
                ),
              ),
            );
          }),
        );
      },
    );
  }
}