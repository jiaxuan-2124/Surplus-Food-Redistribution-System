import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../widgets/payment_countdown_bar.dart';

/// Safe masked card metadata stored locally via SharedPreferences.
/// Full 16-digit card numbers and CVVs are NEVER stored.
class _SavedCardMeta {
  final String brand;
  final String last4;
  final String holder;
  final String expiry;

  const _SavedCardMeta({
    required this.brand,
    required this.last4,
    required this.holder,
    required this.expiry,
  });

  Map<String, String> toJson() => {
        'brand': brand,
        'last4': last4,
        'holder': holder,
        'expiry': expiry,
      };

  static _SavedCardMeta? fromJson(Map<String, dynamic> m) {
    final last4 = (m['last4'] ?? '').toString();
    final holder = (m['holder'] ?? '').toString();
    final expiry = (m['expiry'] ?? '').toString();
    if (last4.length != 4 || holder.isEmpty || expiry.isEmpty) return null;
    return _SavedCardMeta(
      brand: (m['brand'] ?? 'Card').toString(),
      last4: last4,
      holder: holder,
      expiry: expiry,
    );
  }
}

/// Simulated Debit / Credit Card flow:
/// Step 0: Enter Cardholder Name, 16-digit Card Number, Expiry (MM/YY), CVV
/// Step 1: 3-D Secure OTP verification
///
/// Card numbers ending in 0000 simulate a bank decline for demo purposes.
/// Credentials are NEVER sent or stored.
class CardPaymentScreen extends StatefulWidget {
  final double amount;
  final String itemSummary;
  final DateTime deadline;

  const CardPaymentScreen({
    super.key,
    required this.amount,
    required this.itemSummary,
    required this.deadline,
  });

  @override
  State<CardPaymentScreen> createState() => _CardPaymentScreenState();
}

class _CardPaymentScreenState extends State<CardPaymentScreen> {
  static const _green = Color(0xFF1B5E37);
  static const _dark = Color(0xFF111827);

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _numberController = TextEditingController();
  final _expiryController = TextEditingController();
  final _cvvController = TextEditingController();
  final _otpController = TextEditingController();

  int _step = 0; // 0 = card form, 1 = 3DS OTP
  bool _loading = false;
  late String _simulatedOtp;

  _SavedCardMeta? _savedCard;
  bool _useSavedCard = false;
  bool _saveCardForNextTime = true;

  String get _prefsKey {
    final uid = Supabase.instance.client.auth.currentUser?.id ?? 'guest';
    return 'secondplate_saved_card_$uid';
  }

  @override
  void initState() {
    super.initState();
    _simulatedOtp = _generateOtp();
    _loadSavedCard();
  }

  Future<void> _loadSavedCard() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final meta = _SavedCardMeta.fromJson(decoded);
        if (meta != null && mounted) {
          setState(() {
            _savedCard = meta;
            _useSavedCard = true;
          });
        }
      }
    } catch (_) {}
  }

  Future<void> _persistSavedCard(_SavedCardMeta meta) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, jsonEncode(meta.toJson()));
    } catch (_) {}
  }

  Future<void> _removeSavedCard() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefsKey);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _savedCard = null;
      _useSavedCard = false;
      _cvvController.clear();
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _numberController.dispose();
    _expiryController.dispose();
    _cvvController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  String _generateOtp() => (100000 + Random().nextInt(900000)).toString();

  bool get _isExpired => DateTime.now().isAfter(widget.deadline);

  String get _digitsOnly =>
      _numberController.text.replaceAll(RegExp(r'\D'), '');

  String get _cardBrand {
    if (_useSavedCard && _savedCard != null) return _savedCard!.brand;
    final d = _digitsOnly;
    if (d.startsWith('4')) return 'Visa';
    if (d.startsWith('5') || d.startsWith('2')) return 'Mastercard';
    return 'Card';
  }

  String get _last4 {
    if (_useSavedCard && _savedCard != null) return _savedCard!.last4;
    final d = _digitsOnly;
    return d.length >= 4 ? d.substring(d.length - 4) : '••••';
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: Colors.red.shade700),
      );
  }

  Future<void> _submitCard() async {
    if (!_formKey.currentState!.validate()) return;
    if (_isExpired) {
      _showError('Payment window expired. Please reserve again.');
      return;
    }

    setState(() => _loading = true);
    await Future.delayed(const Duration(milliseconds: 550));
    if (!mounted) return;
    setState(() => _loading = false);

    // Demo decline trigger: card ending in 0000
    if (_last4 == '0000') {
      _showError('Card declined by issuing bank (simulated decline).');
      return;
    }

    setState(() {
      _simulatedOtp = _generateOtp();
      _otpController.clear();
      _step = 1;
    });
  }

  Future<void> _verifyOtp() async {
    if (_isExpired) {
      _showError('Payment window expired. Please reserve again.');
      return;
    }
    final entered = _otpController.text.trim();
    if (entered.length != 6) {
      _showError('Please enter the 6-digit 3-D Secure OTP.');
      return;
    }
    if (entered != _simulatedOtp) {
      _showError('Incorrect OTP. Enter $_simulatedOtp to confirm.');
      return;
    }

    setState(() => _loading = true);
    await Future.delayed(const Duration(milliseconds: 650));
    if (!mounted) return;

    if (!_useSavedCard && _saveCardForNextTime) {
      await _persistSavedCard(_SavedCardMeta(
        brand: _cardBrand,
        last4: _last4,
        holder: _nameController.text.trim(),
        expiry: _expiryController.text.trim(),
      ));
    }

    if (!mounted) return;
    Navigator.pop(context, 'Debit / Credit Card ($_cardBrand •••• $_last4)');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F8F7),
      appBar: AppBar(
        bottom: PaymentCountdownBar.forAppBar(widget.deadline),
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: _dark),
          onPressed: () {
            if (_step == 1 && !_loading) {
              setState(() => _step = 0);
            } else {
              Navigator.pop(context);
            }
          },
        ),
        title: Text(
          _step == 0 ? 'Debit / Credit Card' : '3-D Secure Verification',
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
            if (_step == 0) _buildCardForm() else _build3dsOtp(),
          ],
        ),
      ),
    );
  }

  Widget _buildCardForm() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Mini visual card preview
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1B5E37), Color(0xFF0F3D23)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.credit_card, color: Color(0xFFBFEBD0)),
                    const Spacer(),
                    Text(
                      _cardBrand.toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  _useSavedCard && _savedCard != null
                      ? '•••• •••• •••• ${_savedCard!.last4}'
                      : (_numberController.text.isEmpty
                          ? '•••• •••• •••• ••••'
                          : _numberController.text),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.8,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _useSavedCard && _savedCard != null
                            ? _savedCard!.holder.toUpperCase()
                            : (_nameController.text.isEmpty
                                ? 'CARDHOLDER NAME'
                                : _nameController.text.toUpperCase()),
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFFBFEBD0),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      _useSavedCard && _savedCard != null
                          ? _savedCard!.expiry
                          : (_expiryController.text.isEmpty
                              ? 'MM/YY'
                              : _expiryController.text),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          if (_savedCard != null) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _useSavedCard ? const Color(0xFFEDF7F1) : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _useSavedCard ? _green : Colors.grey.shade300,
                  width: _useSavedCard ? 1.5 : 1,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _useSavedCard
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    color: _green,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() {
                        _useSavedCard = true;
                        _cvvController.clear();
                      }),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Saved ${_savedCard!.brand} •••• ${_savedCard!.last4}',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: _dark,
                            ),
                          ),
                          Text(
                            '${_savedCard!.holder} · Exp ${_savedCard!.expiry}',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      _useSavedCard = !_useSavedCard;
                      _cvvController.clear();
                    }),
                    child: Text(
                      _useSavedCard ? 'New card' : 'Use saved',
                      style: const TextStyle(
                        color: _green,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Remove saved card',
                    icon: Icon(Icons.delete_outline,
                        size: 19, color: Colors.red.shade600),
                    onPressed: _removeSavedCard,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],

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
                if (_useSavedCard && _savedCard != null) ...[
                  const Text('Enter CVV to confirm saved card',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _cvvController,
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    autofocus: true,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(3),
                    ],
                    decoration: InputDecoration(
                      hintText: '3-digit CVV',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    validator: (v) =>
                        (v == null || v.length != 3) ? 'Enter 3-digit CVV' : null,
                  ),
                ] else ...[
                  const Text('Cardholder Name',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.words,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'e.g. Ahmad Ali',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    validator: (v) => (v == null || v.trim().length < 2)
                        ? 'Enter cardholder name'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  const Text('Card Number',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _numberController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(16),
                      _CardNumberFormatter(),
                    ],
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: '4111 1111 1111 4242',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    validator: (_) => _digitsOnly.length != 16
                        ? 'Enter 16-digit card number'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Expiry (MM/YY)',
                                style: TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _expiryController,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(4),
                                _ExpiryFormatter(),
                              ],
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                hintText: '12/28',
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10)),
                              ),
                              validator: (v) {
                                if (v == null ||
                                    !RegExp(r'^\d{2}/\d{2}$').hasMatch(v)) {
                                  return 'Use MM/YY';
                                }
                                final mm = int.tryParse(v.substring(0, 2)) ?? 0;
                                if (mm < 1 || mm > 12) return 'Invalid month';
                                return null;
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('CVV',
                                style: TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _cvvController,
                              keyboardType: TextInputType.number,
                              obscureText: true,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(3),
                              ],
                              decoration: InputDecoration(
                                hintText: '123',
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10)),
                              ),
                              validator: (v) => (v == null || v.length != 3)
                                  ? '3 digits'
                                  : null,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  CheckboxListTile(
                    value: _saveCardForNextTime,
                    onChanged: (v) =>
                        setState(() => _saveCardForNextTime = v ?? true),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    activeColor: _green,
                    dense: true,
                    title: const Text(
                      'Save card for faster checkout',
                      style: TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      'Saves masked info only (brand, last 4 digits, name, expiry). Full number & CVV are never stored.',
                      style:
                          TextStyle(fontSize: 11, color: Colors.grey.shade600),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  'Simulation mode: enter any 16 digits (ending in 0000 tests a declined card).',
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
              onPressed: _loading ? null : _submitCard,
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
                      'Continue · RM ${widget.amount.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _build3dsOtp() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFD5EFDF),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              const Icon(Icons.verified_user_outlined, color: _green, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Simulated 3-D Secure OTP: $_simulatedOtp',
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
              Text(
                'Authorize RM ${widget.amount.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: _dark,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$_cardBrand ending in •••• $_last4 · SecondPlate',
                style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 16),
              const Text(
                'Enter 6-Digit OTP',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _otpController,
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
            onPressed: _loading ? null : _verifyOtp,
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
                    'Confirm & Pay RM ${widget.amount.toStringAsFixed(2)}',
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
}

class _CardNumberFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && i % 4 == 0) buf.write(' ');
      buf.write(digits[i]);
    }
    final formatted = buf.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

class _ExpiryFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final formatted = digits.length >= 3
        ? '${digits.substring(0, 2)}/${digits.substring(2)}'
        : digits;
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}