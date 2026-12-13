import 'package:flutter/material.dart';
import '../widgets/payment_countdown_bar.dart';

/// Simulated Malaysian e-Wallet flow:
/// Step 0: Pick e-Wallet (Touch 'n Go, GrabPay, MAE, Boost) + enter mobile number
/// Step 1: Enter 6-digit e-Wallet PIN via custom keypad (enter 000000 to test decline)
///
/// Returns e.g. "e-Wallet (Touch 'n Go eWallet)" on success, or null if cancelled.
class EwalletPinScreen extends StatefulWidget {
  final double amount;
  final String itemSummary;
  final DateTime deadline;

  const EwalletPinScreen({
    super.key,
    required this.amount,
    required this.itemSummary,
    required this.deadline,
  });

  @override
  State<EwalletPinScreen> createState() => _EwalletPinScreenState();
}

class _EwalletPinScreenState extends State<EwalletPinScreen> {
  static const _green = Color(0xFF1B5E37);
  static const _dark = Color(0xFF111827);

  static const _wallets = [
    ("Touch 'n Go eWallet", Color(0xFF005ABF), Colors.white, 'TnG'),
    ('GrabPay', Color(0xFF00B14F), Colors.white, 'Grab'),
    ('MAE by Maybank', Color(0xFFFFC107), Colors.black87, 'MAE'),
    ('Boost', Color(0xFFE11D48), Colors.white, 'Boost'),
  ];

  int _step = 0; // 0 = pick wallet & phone, 1 = 6-digit PIN
  int _selectedWallet = 0;
  String _pin = '';
  String? _pinError;
  bool _verifying = false;

  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController(text: '+6012');

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  bool get _isExpired => DateTime.now().isAfter(widget.deadline);

  void _continueToPin() {
    if (!_formKey.currentState!.validate()) return;
    if (_isExpired) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Payment window expired. Please reserve again.'),
          backgroundColor: Colors.red.shade700,
        ),
      );
      return;
    }
    setState(() {
      _pin = '';
      _pinError = null;
      _step = 1;
    });
  }

  Future<void> _onDigitTap(String digit) async {
    if (_verifying || _pin.length >= 6) return;
    setState(() {
      _pin += digit;
      _pinError = null;
    });

    if (_pin.length == 6) {
      await _verifyPin();
    }
  }

  void _onBackspace() {
    if (_verifying || _pin.isEmpty) return;
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
      _pinError = null;
    });
  }

  Future<void> _verifyPin() async {
    if (_isExpired) {
      setState(() {
        _pin = '';
        _pinError = 'Payment window expired. Please go back and reserve again.';
      });
      return;
    }

    setState(() => _verifying = true);
    await Future.delayed(const Duration(milliseconds: 650));
    if (!mounted) return;

    // Demo failure trigger: PIN 000000
    if (_pin == '000000') {
      setState(() {
        _verifying = false;
        _pin = '';
        _pinError = 'Incorrect e-Wallet PIN (simulated decline). Try another PIN.';
      });
      return;
    }

    final walletName = _wallets[_selectedWallet].$1;
    Navigator.pop(context, 'e-Wallet ($walletName)');
  }

  @override
  Widget build(BuildContext context) {
    final wallet = _wallets[_selectedWallet];

    return Scaffold(
      backgroundColor: const Color(0xFFF6F8F7),
      appBar: AppBar(
        bottom: PaymentCountdownBar.forAppBar(widget.deadline),
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: _dark),
          onPressed: () {
            if (_step == 1 && !_verifying) {
              setState(() => _step = 0);
            } else {
              Navigator.pop(context);
            }
          },
        ),
        title: Text(
          _step == 0 ? 'e-Wallet Payment' : wallet.$1,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 17,
            color: _dark,
          ),
        ),
      ),
      body: SafeArea(
        child: _step == 0 ? _buildWalletSelect() : _buildPinPad(wallet),
      ),
    );
  }

  Widget _buildWalletSelect() {
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'CHOOSE E-WALLET',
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
              children: List.generate(_wallets.length, (i) {
                final w = _wallets[i];
                final selected = _selectedWallet == i;
                return Column(
                  children: [
                    InkWell(
                      onTap: () => setState(() => _selectedWallet = i),
                      borderRadius: BorderRadius.circular(14),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 46,
                              height: 32,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: w.$2,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                w.$4,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                  color: w.$3,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                w.$1,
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
                    if (i < _wallets.length - 1)
                      Divider(height: 1, color: Colors.grey.shade200),
                  ],
                );
              }),
            ),
          ),
          const SizedBox(height: 18),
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
                  'Registered Mobile Number',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    hintText: '+60123456789',
                    prefixIcon: const Icon(Icons.phone_android, size: 20),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().length < 9) {
                      return 'Enter a valid mobile number';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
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
              onPressed: _continueToPin,
              child: const Text(
                'Continue to PIN Verification',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPinPad((String, Color, Color, String) wallet) {
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: wallet.$2,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    wallet.$1,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                      color: wallet.$3,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'RM ${widget.amount.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                    color: _dark,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'SecondPlate · ${widget.itemSummary}',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Enter 6-digit Payment PIN',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _dark,
                  ),
                ),
                const SizedBox(height: 18),

                // 6 PIN dots
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(6, (i) {
                    final filled = i < _pin.length;
                    return Container(
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: filled ? _green : Colors.transparent,
                        border: Border.all(
                          color: _pinError != null
                              ? Colors.red.shade600
                              : (filled ? _green : Colors.grey.shade400),
                          width: 2,
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 14),

                if (_verifying)
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: _green,
                      ),
                    ),
                  )
                else if (_pinError != null)
                  Text(
                    _pinError!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.red.shade700,
                    ),
                  )
                else
                  Text(
                    'Simulation: enter any 6 digits (or 000000 to test decline)',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                  ),
              ],
            ),
          ),
        ),

        // Custom numeric PIN keypad
        Container(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: Colors.grey.shade200)),
          ),
          child: Column(
            children: [
              _keypadRow(['1', '2', '3']),
              _keypadRow(['4', '5', '6']),
              _keypadRow(['7', '8', '9']),
              Row(
                children: [
                  const Expanded(child: SizedBox(height: 56)),
                  Expanded(child: _digitButton('0')),
                  Expanded(
                    child: InkWell(
                      onTap: _onBackspace,
                      borderRadius: BorderRadius.circular(12),
                      child: const SizedBox(
                        height: 56,
                        child: Icon(Icons.backspace_outlined, color: _dark),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _keypadRow(List<String> digits) => Row(
        children: digits.map((d) => Expanded(child: _digitButton(d))).toList(),
      );

  Widget _digitButton(String digit) => InkWell(
        onTap: () => _onDigitTap(digit),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 56,
          alignment: Alignment.center,
          child: Text(
            digit,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: _dark,
            ),
          ),
        ),
      );
}