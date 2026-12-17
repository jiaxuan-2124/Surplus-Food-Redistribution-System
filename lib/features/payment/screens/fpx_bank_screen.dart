import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../widgets/payment_countdown_bar.dart';

/// Simulated FPX Online Banking flow:
/// Step 0: Select Malaysian bank
/// Step 1: Enter online banking username & password
/// Step 2: Review transaction & approve with 6-digit TAC
///
/// Returns the formatted payment method string (e.g. "FPX Online Banking (Maybank2u)")
/// when approved, or null if cancelled. Credentials are never sent or stored.
class FpxBankScreen extends StatefulWidget {
  final double amount;
  final String itemSummary;
  final DateTime deadline;

  const FpxBankScreen({
    super.key,
    required this.amount,
    required this.itemSummary,
    required this.deadline,
  });

  @override
  State<FpxBankScreen> createState() => _FpxBankScreenState();
}

class _FpxBankScreenState extends State<FpxBankScreen> {
  static const _green = Color(0xFF1B5E37);
  static const _dark = Color(0xFF111827);

  static const _banks = [
    ('Maybank2u', Color(0xFFFFC107), Colors.black87, 'MBB'),
    ('CIMB Clicks', Color(0xFFDC2626), Colors.white, 'CIMB'),
    ('Public Bank (PBe)', Color(0xFFB91C1C), Colors.white, 'PBB'),
    ('RHB Now', Color(0xFF0284C7), Colors.white, 'RHB'),
    ('Bank Islam (GO)', Color(0xFF7F1D1D), Colors.white, 'BIMB'),
    ('Hong Leong Connect', Color(0xFF1D4ED8), Colors.white, 'HLB'),
  ];

  int _step = 0; // 0 = pick bank, 1 = bank login, 2 = TAC confirm
  int _selectedBankIndex = 0;
  bool _obscurePassword = true;
  bool _loading = false;
  late String _simulatedTac;

  final _loginFormKey = GlobalKey<FormState>();
  final _userController = TextEditingController();
  final _passController = TextEditingController();
  final _tacController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _simulatedTac = _generateTac();
  }

  @override
  void dispose() {
    _userController.dispose();
    _passController.dispose();
    _tacController.dispose();
    super.dispose();
  }

  String _generateTac() => (100000 + Random().nextInt(900000)).toString();

  bool get _isExpired => DateTime.now().isAfter(widget.deadline);

  Future<void> _submitLogin() async {
    if (!_loginFormKey.currentState!.validate()) return;
    if (_isExpired) {
      _showError('Payment window expired. Please return and reserve again.');
      return;
    }

    setState(() => _loading = true);
    await Future.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    setState(() => _loading = false);

    // Demo failure trigger: username "fail"
    if (_userController.text.trim().toLowerCase() == 'fail') {
      _showError('Invalid banking username or password (simulated decline).');
      return;
    }

    setState(() {
      _simulatedTac = _generateTac();
      _tacController.clear();
      _step = 2;
    });
  }

  Future<void> _approveTac() async {
    if (_isExpired) {
      _showError('Payment window expired. Please return and reserve again.');
      return;
    }
    final entered = _tacController.text.trim();
    if (entered.length != 6) {
      _showError('Please enter the 6-digit TAC code.');
      return;
    }
    if (entered != _simulatedTac) {
      _showError('Incorrect TAC code. Enter $_simulatedTac to approve.');
      return;
    }

    setState(() => _loading = true);
    await Future.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;

    final bankName = _banks[_selectedBankIndex].$1;
    Navigator.pop(context, 'FPX Online Banking ($bankName)');
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: Colors.red.shade700),
      );
  }

  @override
  Widget build(BuildContext context) {
    final bank = _banks[_selectedBankIndex];

    return Scaffold(
      backgroundColor: const Color(0xFFF6F8F7),
      appBar: AppBar(
        bottom: PaymentCountdownBar.forAppBar(widget.deadline),
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: _dark),
          onPressed: () {
            if (_step > 0 && !_loading) {
              setState(() => _step--);
            } else {
              Navigator.pop(context);
            }
          },
        ),
        title: Text(
          _step == 0 ? 'FPX Online Banking' : bank.$1,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 17,
            color: _dark,
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // Step indicator
            Row(
              children: [
                _stepDot(0, 'Bank'),
                _stepLine(_step >= 1),
                _stepDot(1, 'Login'),
                _stepLine(_step >= 2),
                _stepDot(2, 'Approve'),
              ],
            ),
            const SizedBox(height: 20),

            if (_step == 0) _buildBankList(),
            if (_step == 1) _buildBankLogin(bank),
            if (_step == 2) _buildTacApproval(bank),
          ],
        ),
      ),
    );
  }

  Widget _stepDot(int index, String label) {
    final active = _step >= index;
    return Column(
      children: [
        CircleAvatar(
          radius: 13,
          backgroundColor: active ? _green : Colors.grey.shade300,
          child: Text(
            '${index + 1}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: active ? Colors.white : Colors.black54,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? _green : Colors.grey.shade600,
          ),
        ),
      ],
    );
  }

  Widget _stepLine(bool active) => Expanded(
        child: Container(
          height: 2,
          margin: const EdgeInsets.only(bottom: 18, left: 6, right: 6),
          color: active ? _green : Colors.grey.shade300,
        ),
      );

  Widget _buildBankList() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'SELECT YOUR BANK',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
            color: Colors.black54,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: Column(
            children: List.generate(_banks.length, (i) {
              final b = _banks[i];
              final selected = _selectedBankIndex == i;
              return Column(
                children: [
                  InkWell(
                    onTap: () => setState(() => _selectedBankIndex = i),
                    borderRadius: BorderRadius.circular(14),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 32,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: b.$2,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              b.$4,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                color: b.$3,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              b.$1,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: _dark,
                              ),
                            ),
                          ),
                          Icon(
                            selected
                                ? Icons.radio_button_checked
                                : Icons.radio_button_off,
                            color: selected ? _green : Colors.grey,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (i < _banks.length - 1)
                    Divider(height: 1, color: Colors.grey.shade200),
                ],
              );
            }),
          ),
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _green,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: () => setState(() => _step = 1),
            child: Text(
              'Continue to ${_banks[_selectedBankIndex].$1}',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBankLogin((String, Color, Color, String) bank) {
    return Form(
      key: _loginFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Simulated bank header card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: bank.$2,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(Icons.account_balance, color: bank.$3, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${bank.$1} FPX Portal',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: bank.$3,
                        ),
                      ),
                      Text(
                        'Amount: RM ${widget.amount.toStringAsFixed(2)}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: bank.$3.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Username',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _userController,
                  decoration: InputDecoration(
                    hintText: 'Enter banking username',
                    prefixIcon: const Icon(Icons.person_outline, size: 20),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  validator: (v) => (v == null || v.trim().length < 3)
                      ? 'Enter at least 3 characters'
                      : null,
                ),
                const SizedBox(height: 14),
                const Text(
                  'Password',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _passController,
                  obscureText: _obscurePassword,
                  decoration: InputDecoration(
                    hintText: 'Enter banking password',
                    prefixIcon: const Icon(Icons.lock_outline, size: 20),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_off
                            : Icons.visibility,
                      ),
                      onPressed: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  validator: (v) => (v == null || v.length < 4)
                      ? 'Enter at least 4 characters'
                      : null,
                ),
                const SizedBox(height: 12),
                Text(
                  'Simulation mode: enter any username & password (or "fail" to test a declined login). Nothing is stored.',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _green,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _loading ? null : _submitLogin,
              child: _loading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      'Login & Request TAC',
                      style:
                          TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTacApproval((String, Color, Color, String) bank) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Simulated SMS TAC notification banner
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFD5EFDF),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _green.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              const Icon(Icons.sms_outlined, color: _green, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Simulated SMS TAC from ${bank.$1}: $_simulatedTac',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: _green,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Transaction details card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: Column(
            children: [
              _row('Payee', 'SecondPlate Surplus Rescue'),
              _row('Order', widget.itemSummary),
              _row('From Account', '${bank.$1} Savings (•••• 4821)'),
              _row('Account User', _userController.text.trim()),
              const Divider(height: 20),
              Row(
                children: [
                  const Text(
                    'Total Amount',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                  const Spacer(),
                  Text(
                    'RM ${widget.amount.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                      color: _green,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // TAC input
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Enter 6-Digit TAC Code',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _tacController,
                keyboardType: TextInputType.number,
                maxLength: 6,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 8,
                ),
                decoration: InputDecoration(
                  counterText: '',
                  hintText: '••••••',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        SizedBox(
          width: double.infinity,
          height: 50,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _green,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: _loading ? null : _approveTac,
            child: _loading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    'Approve & Pay RM ${widget.amount.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Text(label,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.end,
                style:
                    const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      );
}