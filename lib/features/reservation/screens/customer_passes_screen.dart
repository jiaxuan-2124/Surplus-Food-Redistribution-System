import 'dart:async';
import 'package:flutter/material.dart';
import '../models/reservation.dart';
import '../services/reservation_service.dart';
import '../../payment/services/payment_service.dart';
import '../../pickup_qr/services/pickup_reminder_service.dart';
import '../widgets/pass_card.dart';
import '../widgets/payment_handoff.dart';

/// "My Passes" tab of the customer app.
///  - Active Passes : PAID passes waiting for pickup (Today / Upcoming).
///                    Unpaid reservations are not passes: they show as a
///                    "Complete your payment" bar at the top while the
///                    10-minute payment time is running.
///  - History       : collected, missed, or cancelled / expired with a notice
///                    (Today / Past 7 days only). Tap for the receipt.
/// The QR code itself is added later by the QR module.
class CustomerPassesScreen extends StatefulWidget {
  const CustomerPassesScreen({super.key});

  @override
  State<CustomerPassesScreen> createState() => _CustomerPassesScreenState();
}

class _CustomerPassesScreenState extends State<CustomerPassesScreen> {
  static const _green = Color(0xFF1B5E37);

  final _svc = ReservationService();
  List<Reservation> _items = [];
  bool _loading = true;
  bool _error = false;
  int _tab = 0; // 0 = Active, 1 = History
  String _historyFilter = 'All';
  DateTimeRange? _historyRange;
  bool _showOlder = false;
  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  static const _historyFilters = [
    'All',
    'Collected',
    'Refunded',
    'Expired',
    'Missed',
    'Cancelled',
  ];
  final Set<String> _busyIds = {};

  StreamSubscription<List<Map<String, dynamic>>>? _sub;
  Timer? _tick;
  int _ticks = 0;

  @override
  void initState() {
    super.initState();
    _load();
    // Reload whenever a reservation is added or changed (Realtime).
    _sub = _svc.watchMyReservationRows().listen(
      (_) => _load(),
      onError: (_) {},
    );
    // Every second: refresh the payment countdown (only while a reservation
    // is waiting for payment). Every 30 s: re-check pickup times (a pass
    // becomes Expired when its window ends). When a payment time is over,
    // ask the database to give the stock back.
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      _ticks++;
      final waiting = _items.any((r) => r.isAwaitingPayment);
      if (waiting || _ticks % 30 == 0) setState(() {});
      final overdue = _items.any(
          (r) => r.status == 'pending' && DateTime.now().isAfter(r.paymentDeadline));
      if (overdue && _ticks % 3 == 0) _svc.releaseExpired();
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = await _svc.myReservations();
      if (!mounted) return;
      setState(() {
        _items = data;
        _error = false;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = true;
        _loading = false;
      });
    }
  }

  // Active = soonest pickup first. History = newest reservation first.
  List<Reservation> get _active {
    final list = _items.where((r) => r.isActive).toList();
    list.sort((a, b) {
      final x = a.pickupStart;
      final y = b.pickupStart;
      if (x == null && y == null) return 0;
      if (x == null) return 1;
      if (y == null) return -1;
      return x.compareTo(y);
    });
    return list;
  }

  // Unpaid reservations still inside their payment time.
  List<Reservation> get _awaiting =>
      _items.where((r) => r.isAwaitingPayment).toList();

  // All history items (including older than 7 days), newest first.
  List<Reservation> get _allHistoryItems {
    final list = _items.where((r) => r.inHistory).toList();
    list.sort((a, b) => b.reservedAt.compareTo(a.reservedAt));
    return list;
  }

  int get _olderHistoryCount =>
      _allHistoryItems.where((r) => r.historyGroup == 'Older').length;

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _formatDateLabel(DateTime d) =>
      '${d.day} ${_months[d.month - 1]} ${d.year}';

  String _formatRangeLabel(DateTimeRange r) => _sameDay(r.start, r.end)
      ? _formatDateLabel(r.start)
      : '${_formatDateLabel(r.start)} – ${_formatDateLabel(r.end)}';

  // History filtered by date range (if chosen) or recent 7 days (+ Older when expanded).
  List<Reservation> get _history {
    if (_historyRange != null) {
      final start = DateTime(
        _historyRange!.start.year,
        _historyRange!.start.month,
        _historyRange!.start.day,
      );
      final end = DateTime(
        _historyRange!.end.year,
        _historyRange!.end.month,
        _historyRange!.end.day,
        23,
        59,
        59,
        999,
      );
      return _allHistoryItems.where((r) {
        final local = r.reservedAt.toLocal();
        return !local.isBefore(start) && !local.isAfter(end);
      }).toList();
    }
    if (_showOlder) return _allHistoryItems;
    return _allHistoryItems
        .where((r) => r.historyGroup != 'Older')
        .toList();
  }

  Future<void> _pickHistoryDate() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: _historyRange ??
          DateTimeRange(
            start: DateTime(now.year, now.month, now.day)
                .subtract(const Duration(days: 7)),
            end: DateTime(now.year, now.month, now.day),
          ),
      firstDate: DateTime(2024),
      lastDate: now.add(const Duration(days: 1)),
      helpText: 'Select date or date range',
    );
    if (picked != null && mounted) {
      setState(() => _historyRange = picked);
    }
  }

  void _snack(String msg, {Color? color}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(msg), backgroundColor: color));
  }

  Future<void> _cancel(Reservation r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel reservation?'),
        content: Text(
          '${r.portionsLabel} of "${r.foodName ?? 'this food'}" will be '
          'returned to the listing so other customers can reserve it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep it'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancel reservation',
                style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _busyIds.add(r.reservationId));
    try {
      await _svc.cancel(r.reservationId);
      _snack('Reservation cancelled. The portions were returned.',
          color: _green);
    } catch (e) {
      _snack(ReservationService.friendlyError(e), color: Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyIds.remove(r.reservationId));
    }
    await _load();
  }

  /// Refund request for a PAID pass. Simulation: the order is marked as
  /// refunded and the customer is told it has been processed for refund.
  Future<void> _refund(Reservation r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Request a refund?'),
        content: Text(
          'Your order for ${r.portionsLabel} of "${r.foodName ?? 'this food'}" '
          '(${r.priceLabel}) will be processed for refund and the pass will '
          'no longer be valid.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep my order'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Request refund',
                style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _busyIds.add(r.reservationId));
    try {
      await PaymentService().requestRefund(r.reservationId);
      await PickupReminderService.cancelReminders(r.reservationId);
      _snack('Your order has been processed for refund.', color: _green);
    } catch (e) {
      _snack(PaymentService.friendlyError(e), color: Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyIds.remove(r.reservationId));
    }
    await _load();
  }

  // ---------- UI pieces ----------
  Widget _segment(String label, int index) {
    final selected = _tab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _tab = index),
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            boxShadow: selected
                ? [const BoxShadow(color: Colors.black12, blurRadius: 4)]
                : [],
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: selected ? _green : Colors.black87,
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 2, 2, 8),
        child: Text(
          text,
          style: const TextStyle(
              fontSize: 13, fontWeight: FontWeight.w800, color: Colors.black54),
        ),
      );

  Widget _activeCard(Reservation r) => PassCard(
        reservation: r,
        busy: _busyIds.contains(r.reservationId),
        onView: () => showPassDetails(context, r,
            onCancel: () => _cancel(r), onRefund: () => _refund(r)),
      );

  /// "Complete your payment" bar for an unpaid reservation.
  Widget _awaitingBar(Reservation r) {
    final busy = _busyIds.contains(r.reservationId);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFCD34D)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.timer_outlined,
                size: 16, color: Color(0xFF92400E)),
            const SizedBox(width: 6),
            const Expanded(
              child: Text('Complete your payment',
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF92400E))),
            ),
            Text(r.timeLeftLabel,
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF92400E))),
          ]),
          const SizedBox(height: 4),
          Text(
            '${r.foodName ?? 'Food'} · ${r.portionsLabel} · ${r.priceLabel}',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade800),
          ),
          const SizedBox(height: 10),
          if (busy)
            const Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: _green),
              ),
            )
          else
            Row(children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: Colors.red.shade300),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () => _cancel(r),
                  child: Text('Cancel',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.red.shade700)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF111827),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () async {
                    await openPayment(context, r);
                    if (mounted) _load();
                  },
                  child: const Text('Pay',
                      style: TextStyle(
                          color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ),
            ]),
        ],
      ),
    );
  }

  Widget _historyCard(Reservation r) => PassCard(
        reservation: r,
        onView: () => showPassDetails(context, r),
      );

  /// Pull-to-refresh list, or an empty message.
  Widget _scrollList(List<Widget> children, String emptyText) {
    return RefreshIndicator(
      color: _green,
      onRefresh: _load,
      child: children.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(
                  height: MediaQuery.of(context).size.height * 0.35,
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.confirmation_number_outlined,
                            size: 54, color: Colors.grey.shade400),
                        const SizedBox(height: 12),
                        Text(
                          emptyText,
                          style: TextStyle(
                              color: Colors.grey.shade600,
                              fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            )
          : ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 24),
              children: children,
            ),
    );
  }

  Widget _activeList() {
    final active = _active;
    final awaiting = _awaiting;
    final today = active.where((r) => r.isPickupToday).toList();
    final later = active.where((r) => !r.isPickupToday).toList();

    return _scrollList(
      [
        if (awaiting.isNotEmpty) ...[
          _header('Waiting for payment'),
          ...awaiting.map(_awaitingBar),
        ],
        if (today.isNotEmpty) ...[
          _header('Today'),
          ...today.map(_activeCard),
        ],
        if (later.isNotEmpty) ...[
          _header('Upcoming'),
          ...later.map(_activeCard),
        ],
      ],
      'No active passes',
    );
  }

  Widget _historyFilterBar() {
    final allHistory = _history;
    final hasDate = _historyRange != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: _historyFilters.map((label) {
                    final selected = _historyFilter == label;
                    final count = label == 'All'
                        ? allHistory.length
                        : allHistory.where((r) => r.statusLabel == label).length;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: GestureDetector(
                        onTap: () => setState(() => _historyFilter = label),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 7),
                          decoration: BoxDecoration(
                            color: selected ? _green : Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: selected ? _green : Colors.grey.shade400,
                            ),
                          ),
                          child: Text(
                            '$label ($count)',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w500,
                              color: selected ? Colors.white : Colors.black87,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 6, bottom: 10),
              child: InkWell(
                onTap: _pickHistoryDate,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: hasDate ? const Color(0xFFD5EFDF) : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: hasDate ? _green : Colors.grey.shade400,
                    ),
                  ),
                  child: Icon(
                    Icons.calendar_month_outlined,
                    size: 18,
                    color: hasDate ? _green : Colors.black87,
                  ),
                ),
              ),
            ),
          ],
        ),
        if (hasDate)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFD5EFDF),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.event, size: 14, color: _green),
                  const SizedBox(width: 6),
                  Text(
                    _formatRangeLabel(_historyRange!),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _green,
                    ),
                  ),
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: () => setState(() => _historyRange = null),
                    child: const Icon(Icons.close, size: 15, color: _green),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _historyList() {
    final allHistory = _history;
    final history = _historyFilter == 'All'
        ? allHistory
        : allHistory.where((r) => r.statusLabel == _historyFilter).toList();
    final olderCount = _olderHistoryCount;

    final groups = _historyRange != null
        ? const ['Today', 'Past 7 days', 'Older']
        : _showOlder
            ? const ['Today', 'Past 7 days', 'Older']
            : const ['Today', 'Past 7 days'];

    final children = <Widget>[
      if (_historyRange != null && history.isNotEmpty) ...[
        _header(_formatRangeLabel(_historyRange!)),
        ...history.map(_historyCard),
      ] else
        for (final group in groups)
          if (history.any((r) => r.historyGroup == group)) ...[
            _header(group),
            ...history.where((r) => r.historyGroup == group).map(_historyCard),
          ],
      if (_historyRange == null && olderCount > 0)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Center(
            child: TextButton.icon(
              onPressed: () => setState(() => _showOlder = !_showOlder),
              icon: Icon(
                _showOlder ? Icons.expand_less : Icons.history,
                size: 18,
                color: _green,
              ),
              label: Text(
                _showOlder
                    ? 'Hide older passes'
                    : 'View older passes ($olderCount)',
                style: const TextStyle(
                  color: _green,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _historyFilterBar(),
        Expanded(
          child: _scrollList(
            children,
            _historyRange != null
                ? 'No passes for ${_formatRangeLabel(_historyRange!)}'
                : _historyFilter == 'All'
                    ? 'No past passes yet'
                    : 'No $_historyFilter passes',
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 16),
              const Text(
                'My Collection Passes',
                style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF111111)),
              ),
              const SizedBox(height: 4),
              const Text(
                'Digital QR passes for claiming reserved surplus meals in-store.',
                style:
                    TextStyle(fontSize: 13, color: Colors.grey, height: 1.3),
              ),
              const SizedBox(height: 16),

              // Segmented control: Active Passes / History
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    _segment('Active Passes (${_active.length})', 0),
                    _segment('History (${_history.length})', 1),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              Expanded(
                child: _loading
                    ? const Center(
                        child: CircularProgressIndicator(color: _green))
                    : _error
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text('Could not load your passes.'),
                                const SizedBox(height: 8),
                                TextButton(
                                  onPressed: () {
                                    setState(() => _loading = true);
                                    _load();
                                  },
                                  child: const Text('Try again'),
                                ),
                              ],
                            ),
                          )
                        : (_tab == 0 ? _activeList() : _historyList()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}