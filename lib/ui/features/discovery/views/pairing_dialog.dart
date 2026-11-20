import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../domain/models/tv_device.dart';
import '../../../core/theme/chiq_theme.dart';

/// Modal dialog asking the user to enter the 6-character hexadecimal pairing
/// code displayed on their CHiQ L32G5NW Android TV screen.
class PairingPinDialog extends StatefulWidget {
  const PairingPinDialog({
    super.key,
    required this.device,
    required this.onSubmitPin,
    required this.onCancel,
    this.demoHintPin,
  });

  final TvDevice device;
  final Future<String?> Function(String pin) onSubmitPin;
  final VoidCallback onCancel;
  final String? demoHintPin;

  @override
  State<PairingPinDialog> createState() => _PairingPinDialogState();
}

class _PairingPinDialogState extends State<PairingPinDialog> {
  final TextEditingController _pinController = TextEditingController();
  bool _submitting = false;
  String? _errorText;

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final pin = _pinController.text.trim().toUpperCase();
    if (pin.length != 6) {
      setState(() {
        _errorText = 'Enter all 6 characters shown on your TV.';
      });
      return;
    }

    setState(() {
      _submitting = true;
      _errorText = null;
    });

    final err = await widget.onSubmitPin(pin);
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _submitting = false;
        _errorText = err;
      });
    } else {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.phonelink_lock_rounded, color: ChiqTheme.accentCyan),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Pair ${widget.device.name}',
              style: const TextStyle(
                color: ChiqTheme.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Enter the 6-character code shown on your CHiQ TV screen:',
            style: TextStyle(color: ChiqTheme.textSecondary, fontSize: 13),
          ),
          if (widget.demoHintPin != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: ChiqTheme.accentCyan.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: ChiqTheme.accentCyan.withValues(alpha: 0.4),
                ),
              ),
              child: Text(
                'Demo TV on-screen code: ${widget.demoHintPin}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: ChiqTheme.accentCyan,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2.0,
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          TextField(
            key: const Key('pairing_pin_field'),
            controller: _pinController,
            autofocus: true,
            maxLength: 6,
            textCapitalization: TextCapitalization.characters,
            textAlign: TextAlign.center,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9a-fA-F]')),
            ],
            style: const TextStyle(
              color: ChiqTheme.textPrimary,
              fontSize: 24,
              fontWeight: FontWeight.w800,
              letterSpacing: 8,
            ),
            decoration: InputDecoration(
              counterText: '',
              hintText: 'A1B2C3',
              hintStyle: const TextStyle(
                color: ChiqTheme.textMuted,
                letterSpacing: 8,
              ),
              errorText: _errorText,
              errorMaxLines: 3,
              filled: true,
              fillColor: ChiqTheme.scaffoldBg,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: ChiqTheme.keyBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(
                  color: ChiqTheme.accentCyan,
                  width: 1.5,
                ),
              ),
            ),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _submitting
              ? null
              : () {
                  widget.onCancel();
                  Navigator.of(context).pop(false);
                },
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('pairing_pin_submit'),
          onPressed: _submitting ? null : _submit,
          style: FilledButton.styleFrom(
            backgroundColor: ChiqTheme.accentCyan,
            foregroundColor: ChiqTheme.scaffoldBg,
          ),
          child: _submitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: ChiqTheme.scaffoldBg,
                  ),
                )
              : const Text(
                  'Pair TV',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
        ),
      ],
    );
  }
}
