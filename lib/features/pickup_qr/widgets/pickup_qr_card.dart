import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../services/pickup_qr_service.dart';

/// Displays the scannable QR code for a confirmed pickup pass.
///
/// Pass [qrToken] directly when already known (e.g., on the Receipt screen),
/// or omit it so the widget loads the token from `pick_up_verification` using
/// [reservationId] (e.g., inside the My Passes details popup).
class PickupQrCard extends StatefulWidget {
  final String reservationId;
  final String? qrToken;
  final String passCode;
  final double qrSize;

  const PickupQrCard({
    super.key,
    required this.reservationId,
    required this.passCode,
    this.qrToken,
    this.qrSize = 190,
  });

  @override
  State<PickupQrCard> createState() => _PickupQrCardState();
}

class _PickupQrCardState extends State<PickupQrCard> {
  static const _green = Color(0xFF1B5E37);
  final _svc = PickupQrService();

  String? _token;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _token = widget.qrToken;
    if (_token == null || _token!.isEmpty) {
      _loadToken();
    }
  }

  Future<void> _loadToken() async {
    setState(() => _loading = true);
    try {
      final t = await _svc.fetchQrToken(widget.reservationId);
      if (mounted) setState(() => _token = t);
    } catch (_) {
      // Fallback to passCode below so QR still renders if migration wasn't run yet
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final qrData = (_token != null && _token!.isNotEmpty)
        ? _token!
        : widget.passCode;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFD5EFDF), width: 1.5),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0F000000),
                blurRadius: 10,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: _loading
              ? SizedBox(
                  width: widget.qrSize,
                  height: widget.qrSize,
                  child: const Center(
                    child: CircularProgressIndicator(color: _green),
                  ),
                )
              : QrImageView(
                  data: qrData,
                  version: QrVersions.auto,
                  size: widget.qrSize,
                  backgroundColor: Colors.white,
                  eyeStyle: const QrEyeStyle(
                    eyeShape: QrEyeShape.square,
                    color: Color(0xFF111827),
                  ),
                  dataModuleStyle: const QrDataModuleStyle(
                    dataModuleShape: QrDataModuleShape.square,
                    color: Color(0xFF111827),
                  ),
                ),
        ),
        const SizedBox(height: 10),
        Text(
          widget.passCode,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            letterSpacing: 2.0,
            color: Color(0xFF111827),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Show this QR code to the merchant at pickup',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
      ],
    );
  }
}
