import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../services/pickup_qr_service.dart';

/// Merchant "QR Scan" tab: scans customer pickup QR passes with the camera
/// or accepts manual pass code entry (e.g. SFRS-18B6C3) for emulator/fallback.
class MerchantQrScanScreen extends StatefulWidget {
  final bool isActive;
  const MerchantQrScanScreen({super.key, this.isActive = true});

  @override
  State<MerchantQrScanScreen> createState() => _MerchantQrScanScreenState();
}

class _MerchantQrScanScreenState extends State<MerchantQrScanScreen> {
  static const _green = Color(0xFF1B5E37);
  static const _mint = Color(0xFFBFEBD0);

  final _svc = PickupQrService();
  final _scannerController = MobileScannerController(
    autoStart: false,
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  final _manualController = TextEditingController();

  bool _processing = false;
  bool _torchOn = false;

  @override
  void initState() {
    super.initState();
    if (widget.isActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.isActive) {
          _scannerController.start().catchError((_) {});
        }
      });
    }
  }

  @override
  void didUpdateWidget(covariant MerchantQrScanScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive != oldWidget.isActive) {
      if (widget.isActive) {
        if (!_processing) {
          _scannerController.start().catchError((_) {});
        }
      } else {
        if (_torchOn) {
          setState(() => _torchOn = false);
        }
        _scannerController.stop().catchError((_) {});
      }
    }
  }

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  String _formatDateHeader(DateTime d) =>
      '${d.day} ${_months[d.month - 1]} ${d.year}';

  String _formatTimeOnly(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  @override
  void dispose() {
    _scannerController.dispose();
    _manualController.dispose();
    super.dispose();
  }

  Future<void> _handleCode(String code) async {
    final trimmed = code.trim();
    if (_processing || trimmed.isEmpty) return;

    setState(() => _processing = true);
    try {
      await _scannerController.stop();
    } catch (_) {}

    try {
      final result = await _svc.verifyPickup(trimmed);
      if (!mounted) return;
      _manualController.clear();
      await _showSuccessSheet(result);
    } catch (e) {
      if (!mounted) return;
      await _showErrorSheet(PickupQrService.friendlyError(e));
    } finally {
      if (mounted) {
        setState(() => _processing = false);
        if (widget.isActive) {
          try {
            await _scannerController.start();
          } catch (_) {}
        }
      }
    }
  }

  Future<void> _showSuccessSheet(PickupVerificationResult r) {
    final hm =
        '${r.verifiedAt.hour.toString().padLeft(2, '0')}:${r.verifiedAt.minute.toString().padLeft(2, '0')}';

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(
                color: Color(0xFFD5EFDF),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_circle_rounded,
                color: _green,
                size: 40,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Pickup Verified!',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: _green,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Order marked as collected at $hm',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF9FAFB),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Column(
                children: [
                  _infoRow('Pass Code', r.passCode),
                  _infoRow('Food Item', r.foodName),
                  _infoRow('Quantity', r.portionsLabel),
                  _infoRow('Customer', r.customerName),
                  _infoRow('Payment', '${r.priceLabel} (${r.paymentMethod})'),
                ],
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _green,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => Navigator.pop(ctx),
                child: const Text(
                  'Scan Next Pass',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showErrorSheet(String message) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.cancel_rounded,
                color: Colors.red.shade700,
                size: 40,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Verification Failed',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: Colors.red.shade700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade700,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF111827),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => Navigator.pop(ctx),
                child: const Text(
                  'Try Again',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Text(
              label,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF111827),
                ),
              ),
            ),
          ],
        ),
      );

  Future<void> _openManualDialog() async {
    _manualController.clear();
    final submitted = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Enter Pass Code',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Type the short pass code shown under the customer\'s QR (e.g. SFRS-18B6C3).',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _manualController,
              textCapitalization: TextCapitalization.characters,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'SFRS-XXXXXX',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: _green, width: 1.5),
                ),
              ),
              onSubmitted: (v) => Navigator.pop(ctx, v),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _green),
            onPressed: () => Navigator.pop(ctx, _manualController.text),
            child: const Text('Verify'),
          ),
        ],
      ),
    );
    if (submitted != null && submitted.trim().isNotEmpty) {
      await _handleCode(submitted);
    }
  }

  Future<void> _openScanHistory() async {
    try {
      await _scannerController.stop();
    } catch (_) {}

    if (!mounted) return;

    DateTimeRange? selectedRange;
    TimeOfDay? fromTime;
    TimeOfDay? toTime;
    Future<List<PickupVerificationResult>> historyFuture =
        _svc.fetchScanHistory();

    bool isSameDay(DateTime a, DateTime b) =>
        a.year == b.year && a.month == b.month && a.day == b.day;

    String formatRangeLabel(DateTimeRange r) => isSameDay(r.start, r.end)
        ? _formatDateHeader(r.start)
        : '${_formatDateHeader(r.start)} – ${_formatDateHeader(r.end)}';

    Future<List<PickupVerificationResult>> loadFiltered() {
      if (selectedRange == null) return _svc.fetchScanHistory();
      final s = selectedRange!.start;
      final e = selectedRange!.end;
      final start = DateTime(
        s.year,
        s.month,
        s.day,
        fromTime?.hour ?? 0,
        fromTime?.minute ?? 0,
        0,
      );
      final end = DateTime(
        e.year,
        e.month,
        e.day,
        toTime?.hour ?? 23,
        toTime?.minute ?? 59,
        59,
        999,
      );
      return _svc.fetchScanHistory(from: start, to: end);
    }

    String formatTod(TimeOfDay t) =>
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF9FAFB),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          Future<void> openDateTimeFilter() async {
            final now = DateTime.now();
            DateTimeRange tempRange = selectedRange ??
                DateTimeRange(
                  start: DateTime(now.year, now.month, now.day),
                  end: DateTime(now.year, now.month, now.day),
                );
            TimeOfDay? tempFrom = fromTime;
            TimeOfDay? tempTo = toTime;

            final applied = await showDialog<bool>(
              context: sheetCtx,
              builder: (dCtx) => StatefulBuilder(
                builder: (dCtx, setDialogState) => AlertDialog(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  title: const Text(
                    'Filter by Date & Time',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
                  ),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Date or Date Range',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Colors.black54,
                        ),
                      ),
                      const SizedBox(height: 6),
                      InkWell(
                        onTap: () async {
                          final picked = await showDateRangePicker(
                            context: dCtx,
                            initialDateRange: tempRange,
                            firstDate: DateTime(2024),
                            lastDate:
                                DateTime.now().add(const Duration(days: 1)),
                            helpText: 'Select date or date range',
                          );
                          if (picked != null) {
                            setDialogState(() => tempRange = picked);
                          }
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 11),
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey.shade300),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.date_range,
                                  size: 16, color: _green),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  formatRangeLabel(tempRange),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13.5),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Time Range (Optional)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Colors.black54,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.schedule, size: 15),
                              label: Text(
                                tempFrom == null
                                    ? 'From'
                                    : formatTod(tempFrom!),
                                style: const TextStyle(fontSize: 13),
                              ),
                              onPressed: () async {
                                final t = await showTimePicker(
                                  context: dCtx,
                                  initialTime: tempFrom ??
                                      const TimeOfDay(hour: 8, minute: 0),
                                );
                                if (t != null) {
                                  setDialogState(() => tempFrom = t);
                                }
                              },
                            ),
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 6),
                            child: Text('–'),
                          ),
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.schedule, size: 15),
                              label: Text(
                                tempTo == null ? 'To' : formatTod(tempTo!),
                                style: const TextStyle(fontSize: 13),
                              ),
                              onPressed: () async {
                                final t = await showTimePicker(
                                  context: dCtx,
                                  initialTime: tempTo ??
                                      const TimeOfDay(hour: 22, minute: 0),
                                );
                                if (t != null) {
                                  setDialogState(() => tempTo = t);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      if (tempFrom != null || tempTo != null)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () => setDialogState(() {
                              tempFrom = null;
                              tempTo = null;
                            }),
                            child: const Text(
                              'Use whole day',
                              style: TextStyle(fontSize: 12, color: _green),
                            ),
                          ),
                        ),
                    ],
                  ),
                  actions: [
                    if (selectedRange != null)
                      TextButton(
                        onPressed: () {
                          selectedRange = null;
                          fromTime = null;
                          toTime = null;
                          Navigator.pop(dCtx, true);
                        },
                        child: Text('Clear',
                            style: TextStyle(color: Colors.red.shade700)),
                      ),
                    TextButton(
                      onPressed: () => Navigator.pop(dCtx, false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: _green),
                      onPressed: () {
                        selectedRange = tempRange;
                        fromTime = tempFrom;
                        toTime = tempTo;
                        Navigator.pop(dCtx, true);
                      },
                      child: const Text('Apply'),
                    ),
                  ],
                ),
              ),
            );

            if (applied == true) {
              setSheetState(() {
                historyFuture = loadFiltered();
              });
            }
          }

          final hasFilter = selectedRange != null;
          final filterSummary = !hasFilter
              ? ''
              : (fromTime == null && toTime == null)
                  ? formatRangeLabel(selectedRange!)
                  : '${formatRangeLabel(selectedRange!)} · ${fromTime != null ? formatTod(fromTime!) : '00:00'}–${toTime != null ? formatTod(toTime!) : '23:59'}';

          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.72,
            minChildSize: 0.45,
            maxChildSize: 0.92,
            builder: (_, scrollController) =>
                FutureBuilder<List<PickupVerificationResult>>(
              future: historyFuture,
              builder: (context, snap) {
                final items = snap.data ?? const <PickupVerificationResult>[];
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
                      child: Row(
                        children: [
                          const Icon(Icons.history, color: _green, size: 22),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Scanner History${snap.hasData ? ' (${items.length})' : ''}',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF111827),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Filter by date & time',
                            icon: Icon(
                              Icons.calendar_month_outlined,
                              color: hasFilter ? _green : Colors.black54,
                            ),
                            style: hasFilter
                                ? IconButton.styleFrom(
                                    backgroundColor: const Color(0xFFD5EFDF),
                                  )
                                : null,
                            onPressed: openDateTimeFilter,
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, color: Colors.black54),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                    ),
                    if (hasFilter)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: const Color(0xFFD5EFDF),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.event,
                                      size: 14, color: _green),
                                  const SizedBox(width: 6),
                                  Text(
                                    filterSummary,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: _green,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  GestureDetector(
                                    onTap: () => setSheetState(() {
                                      selectedRange = null;
                                      fromTime = null;
                                      toTime = null;
                                      historyFuture = _svc.fetchScanHistory();
                                    }),
                                    child: const Icon(Icons.close,
                                        size: 15, color: _green),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    Divider(height: 1, color: Colors.grey.shade200),
                    Expanded(
                      child: snap.connectionState == ConnectionState.waiting
                          ? const Center(
                              child: CircularProgressIndicator(color: _green),
                            )
                          : snap.hasError
                              ? Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(24),
                                    child: Text(
                                      'Could not load scan history.',
                                      style:
                                          TextStyle(color: Colors.grey.shade700),
                                    ),
                                  ),
                                )
                              : items.isEmpty
                                  ? Center(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.qr_code_2,
                                            size: 52,
                                            color: Colors.grey.shade400,
                                          ),
                                          const SizedBox(height: 10),
                                          Text(
                                            hasFilter
                                                ? 'No scans found for $filterSummary.'
                                                : 'No verified pickups yet.',
                                            style: TextStyle(
                                              color: Colors.grey.shade600,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                  : Builder(
                                      builder: (_) {
                                    // Group scans by exact date (e.g. "9 Dec 2026"), newest first
                                    final grouped = <String, List<PickupVerificationResult>>{};
                                    for (final r in items) {
                                      final dateKey = _formatDateHeader(r.verifiedAt);
                                      grouped.putIfAbsent(dateKey, () => []).add(r);
                                    }

                                    final children = <Widget>[];
                                    for (final entry in grouped.entries) {
                                      // Full-width light-grey date banner (like bank transaction history)
                                      children.add(
                                        Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 20,
                                            vertical: 10,
                                          ),
                                          color: const Color(0xFFF1F3F4),
                                          child: Text(
                                            entry.key,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.grey.shade700,
                                            ),
                                          ),
                                        ),
                                      );

                                      final dayItems = entry.value;
                                      for (var i = 0; i < dayItems.length; i++) {
                                        final r = dayItems[i];
                                        children.add(
                                          Container(
                                            color: Colors.white,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 20,
                                              vertical: 14,
                                            ),
                                            child: Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                const Padding(
                                                  padding: EdgeInsets.only(top: 2),
                                                  child: Icon(
                                                    Icons.check_circle,
                                                    color: _green,
                                                    size: 20,
                                                  ),
                                                ),
                                                const SizedBox(width: 12),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment.start,
                                                    children: [
                                                      Text(
                                                        '${r.foodName} (${r.portionsLabel})',
                                                        style: const TextStyle(
                                                          fontWeight: FontWeight.w800,
                                                          fontSize: 14,
                                                          color: Color(0xFF111827),
                                                        ),
                                                      ),
                                                      const SizedBox(height: 3),
                                                      Text(
                                                        '${r.passCode} · ${r.paymentMethod}',
                                                        style: TextStyle(
                                                          fontSize: 12,
                                                          color: Colors.grey.shade700,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 2),
                                                      Text(
                                                        'Verified at ${_formatTimeOnly(r.verifiedAt)}',
                                                        style: TextStyle(
                                                          fontSize: 11,
                                                          color: Colors.grey.shade500,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                const SizedBox(width: 10),
                                                Text(
                                                  r.priceLabel,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w800,
                                                    fontSize: 14,
                                                    color: _green,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                        if (i < dayItems.length - 1) {
                                          children.add(
                                            Divider(
                                              height: 1,
                                              indent: 52,
                                              endIndent: 20,
                                              color: Colors.grey.shade200,
                                            ),
                                          );
                                        }
                                      }
                                    }

                                    return ListView(
                                      controller: scrollController,
                                      padding: const EdgeInsets.only(bottom: 24),
                                      children: children,
                                    );
                                  },
                                ),
                ),
              ],
            );
          },
        ),
      );
        },
      ),
    );

    if (mounted && widget.isActive) {
      try {
        await _scannerController.start();
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        title: const Text(
          'Pickup QR Scanner',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 18,
            color: Color(0xFF111827),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Scanner History',
            icon: const Icon(Icons.history, color: Color(0xFF111827)),
            onPressed: _processing ? null : _openScanHistory,
          ),
          IconButton(
            tooltip: 'Toggle Flash',
            icon: Icon(
              _torchOn ? Icons.flash_on : Icons.flash_off,
              color: _torchOn ? const Color(0xFFD97706) : Colors.black54,
            ),
            onPressed: () async {
              try {
                await _scannerController.toggleTorch();
                if (mounted) setState(() => _torchOn = !_torchOn);
              } catch (_) {}
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Large edge-to-edge camera scanner (~80% of screen height)
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                MobileScanner(
                  controller: _scannerController,
                  onDetect: (capture) {
                    for (final barcode in capture.barcodes) {
                      final raw = barcode.rawValue;
                      if (raw != null && raw.trim().isNotEmpty) {
                        _handleCode(raw);
                        break;
                      }
                    }
                  },
                  errorBuilder: (context, error, child) => Container(
                    color: const Color(0xFF111827),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.videocam_off_outlined,
                          color: Colors.white54,
                          size: 46,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Camera unavailable on this device',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Use "Enter Pass Code Manually" below to verify pickup.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.grey.shade400,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Impeller-safe translucent dark overlay with transparent rounded cutout
                IgnorePointer(
                  child: CustomPaint(
                    painter: _ScannerOverlayPainter(
                      cutoutSize: 250,
                      borderRadius: 20,
                      overlayColor: Colors.black.withValues(alpha: 0.48),
                      borderColor: _mint,
                    ),
                  ),
                ),

                // Floating instruction pill near the top of the viewfinder
                Positioned(
                  top: 20,
                  left: 24,
                  right: 24,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.62),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.qr_code_scanner, color: _mint, size: 17),
                          SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Align customer\'s QR pass inside the frame',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                if (_processing)
                  Container(
                    color: Colors.black54,
                    alignment: Alignment.center,
                    child: const CircularProgressIndicator(color: _mint),
                  ),
              ],
            ),
          ),

          // Compact bottom manual-entry panel (~15–20% of screen)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Colors.grey.shade200)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _green,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _processing ? null : _openManualDialog,
                    icon: const Icon(Icons.keyboard_alt_outlined, size: 20),
                    label: const Text(
                      'Enter Pass Code Manually',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Or type the SFRS-XXXXXX code if the camera cannot scan',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Draws a translucent dark scrim with a guaranteed-transparent rounded
/// center cutout (using `PathFillType.evenOdd`, safe on both Skia and Impeller).
class _ScannerOverlayPainter extends CustomPainter {
  final double cutoutSize;
  final double borderRadius;
  final Color overlayColor;
  final Color borderColor;

  const _ScannerOverlayPainter({
    required this.cutoutSize,
    required this.borderRadius,
    required this.overlayColor,
    required this.borderColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cutoutRect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2),
      width: cutoutSize,
      height: cutoutSize,
    );
    final cutoutRRect = RRect.fromRectAndRadius(
      cutoutRect,
      Radius.circular(borderRadius),
    );

    final scrimPath = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(cutoutRRect);

    canvas.drawPath(
      scrimPath,
      Paint()..color = overlayColor,
    );

    canvas.drawRRect(
      cutoutRRect,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(covariant _ScannerOverlayPainter oldDelegate) =>
      oldDelegate.cutoutSize != cutoutSize ||
      oldDelegate.borderRadius != borderRadius ||
      oldDelegate.overlayColor != overlayColor ||
      oldDelegate.borderColor != borderColor;
}
