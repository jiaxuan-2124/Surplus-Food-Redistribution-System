import 'package:flutter/material.dart';

import '../models/customer_impact_data.dart';
import '../services/customer_impact_service.dart';

class CustomerImpactScreen extends StatefulWidget {
  final bool isActive;

  const CustomerImpactScreen({super.key, this.isActive = true});

  @override
  State<CustomerImpactScreen> createState() => _CustomerImpactScreenState();
}

class _CustomerImpactScreenState extends State<CustomerImpactScreen> {
  final CustomerImpactService _service = CustomerImpactService();

  late Future<CustomerImpactData> _impactFuture;

  @override
  void initState() {
    super.initState();
    _impactFuture = _service.getCustomerImpact();
  }

  @override
  void didUpdateWidget(covariant CustomerImpactScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.isActive && !oldWidget.isActive) {
      _impactFuture = _service.getCustomerImpact();
    }
  }

  Future<void> _refreshImpact() async {
    final future = _service.getCustomerImpact();

    setState(() {
      _impactFuture = future;
    });

    try {
      await future;
    } catch (_) {
      // The FutureBuilder displays the error.
    }
  }

  // Main colors used throughout this screen.
  static const Color backgroundColor = Color(0xFFF7F9FC);
  static const Color darkText = Color(0xFF10233F);
  static const Color secondaryText = Color(0xFF64748B);
  static const Color green = Color(0xFF059669);

  String _formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    return '${date.day} ${months[date.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<CustomerImpactData>(
      future: _impactFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: backgroundColor,
            body: Center(child: CircularProgressIndicator(color: green)),
          );
        }

        if (snapshot.hasError) {
          debugPrint('Customer Impact Error: ${snapshot.error}');

          return Scaffold(
            backgroundColor: backgroundColor,
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, size: 48, color: Colors.red),
                  const SizedBox(height: 12),
                  const Text(
                    'Unable to load your impact',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      'Please check your internet connection '
                      'and try again.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: Colors.grey),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: _refreshImpact,
                    child: const Text('Try Again'),
                  ),
                ],
              ),
            ),
          );
        }

        final summary = snapshot.data ?? CustomerImpactData.empty();

        return _buildImpactContent(summary);
      },
    );
  }

  Widget _buildImpactContent(CustomerImpactData summary) {
    final transactions = summary.transactions;

    return Scaffold(
      backgroundColor: backgroundColor,
      body: SafeArea(
        child: RefreshIndicator(
          color: green,
          onRefresh: _refreshImpact,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // HEADER
                const Text(
                  'My Food Rescue Impact',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: darkText,
                  ),
                ),

                const SizedBox(height: 4),

                const Text(
                  'Rescue food, reduce waste, save money, and contribute to UN SDG 12.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: secondaryText,
                  ),
                ),

                const SizedBox(height: 20),

                // IMPACT KPI CARDS
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _ImpactCard(
                        icon: Icons.eco_outlined,
                        iconColor: const Color(0xFF059669),
                        iconBackground: const Color(0xFFECFDF5),
                        value: '${summary.mealsRescued}',
                        label: 'Meals Rescued',
                      ),
                    ),

                    const SizedBox(width: 9),

                    Expanded(
                      child: _ImpactCard(
                        icon: Icons.attach_money,
                        iconColor: const Color(0xFFF59E0B),
                        iconBackground: const Color(0xFFFFFBEB),
                        value: 'RM ${summary.moneySaved.toStringAsFixed(2)}',
                        label: 'Money Saved',
                      ),
                    ),

                    const SizedBox(width: 9),

                    Expanded(
                      child: _ImpactCard(
                        icon: Icons.account_balance_wallet_outlined,
                        iconColor: const Color(0xFF0D9488),
                        iconBackground: const Color(0xFFF0FDFA),
                        value: 'RM ${summary.totalSpent.toStringAsFixed(2)}',
                        label: 'Total Spent',
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 8),
                const Text(
                  'Impact and spending are based on successfully '
                  'collected food reservations.',
                  style: TextStyle(
                    fontSize: 10,
                    color: Color(0xFF64748B),
                    fontStyle: FontStyle.italic,
                  ),
                ),

                const SizedBox(height: 16),

                // FOOD WASTE INFORMATION BOX
                _buildFoodWasteInformation(),

                const SizedBox(height: 24),

                // DIGITAL RECEIPTS HEADER
                Row(
                  children: [
                    const Icon(
                      Icons.receipt_long_outlined,
                      size: 19,
                      color: Color(0xFF475569),
                    ),

                    const SizedBox(width: 7),

                    const Expanded(
                      child: Text(
                        'Digital Receipts & Orders',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: darkText,
                        ),
                      ),
                    ),

                    Text(
                      '${summary.transactionCount} Transactions',
                      style: const TextStyle(
                        fontSize: 10,
                        color: secondaryText,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                // TRANSACTION LIST
                if (transactions.isEmpty)
                  _buildEmptyTransactions()
                else
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      children: List.generate(transactions.length, (index) {
                        final transaction = transactions[index];

                        return Column(
                          children: [
                            _TransactionCard(
                              transaction: transaction,
                              dateText: _formatDate(transaction.reservedAt),
                            ),

                            // Divider between transaction cards.
                            if (index != transactions.length - 1)
                              const Divider(
                                height: 1,
                                color: Color(0xFFF1F5F9),
                              ),
                          ],
                        );
                      }),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // FOOD WASTE INFORMATION BOX
  Widget _buildFoodWasteInformation() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        border: Border.all(color: const Color(0xFF86EFAC)),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.auto_awesome_outlined,
                size: 17,
                color: Color(0xFF047857),
              ),

              const SizedBox(width: 7),

              const Expanded(
                child: Text(
                  'Why Surplus Food Redistribution Matters',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF065F46),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          const Text(
            'Every food portion you collect gives surplus food a second '
            'chance instead of letting it go to waste. By rescuing affordable '
            'or free food through SecondPlate, you can reduce your daily '
            'food expenses, support local merchants, and contribute to '
            'UN SDG 12: Responsible Consumption and Production.',
            style: TextStyle(
              fontSize: 11,
              height: 1.6,
              color: Color(0xFF065F46),
            ),
          ),
        ],
      ),
    );
  }

  // EMPTY TRANSACTION MESSAGE
  Widget _buildEmptyTransactions() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: const Column(
        children: [
          Icon(Icons.receipt_long_outlined, size: 42, color: Color(0xFF94A3B8)),
          SizedBox(height: 12),
          Text(
            'No transactions yet',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: Color(0xFF10233F),
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Your food reservations and digital receipts '
            'will appear here once you place an order.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: Color(0xFF64748B),
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

// IMPACT CARD
class _ImpactCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color iconBackground;
  final String value;
  final String label;

  const _ImpactCard({
    required this.icon,
    required this.iconColor,
    required this.iconBackground,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: iconBackground,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 16, color: iconColor),
          ),

          const SizedBox(height: 10),

          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: Color(0xFF10233F),
              ),
            ),
          ),

          const SizedBox(height: 3),

          Text(
            label,
            maxLines: 2,
            style: const TextStyle(
              fontSize: 9,
              height: 1.3,
              color: Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }
}

// DIGITAL TRANSACTION CARD
class _TransactionCard extends StatelessWidget {
  final CustomerImpactTransaction transaction;
  final String dateText;

  const _TransactionCard({required this.transaction, required this.dateText});

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'collected':
        return const Color(0xFF047857);

      case 'reserved':
      case 'pending':
        return const Color(0xFFB45309);

      case 'cancelled':
      case 'expired':
        return const Color(0xFF94A3B8);

      default:
        return const Color(0xFF64748B);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = transaction.displayStatus;
    final statusColor = _statusColor(status);

    return Padding(
      padding: const EdgeInsets.all(13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // LEFT SIDE: Transaction details.
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Reservation ID and date.
                Row(
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          'ORD-${transaction.reservationId.split('-').first.toUpperCase()}',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 9,
                            fontFamily: 'monospace',
                            color: Color(0xFF475569),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(width: 8),

                    Text(
                      dateText,
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 6),

                // Food name.
                Text(
                  transaction.quantity > 1
                      ? '${transaction.foodName} × ${transaction.quantity}'
                      : transaction.foodName,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF10233F),
                  ),
                ),

                const SizedBox(height: 3),

                // Merchant and payment method.
                Text(
                  '${transaction.merchantName} · Method: '
                  '${transaction.paymentMethod}',
                  style: const TextStyle(
                    fontSize: 10,
                    height: 1.4,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 10),

          // RIGHT SIDE: Price and status.
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                transaction.displayPrice,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF10233F),
                ),
              ),

              const SizedBox(height: 3),

              Text(
                status,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: statusColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
