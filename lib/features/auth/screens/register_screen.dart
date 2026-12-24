import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthResponse;
import '../services/auth_service.dart';
import '../utils/phone_utils.dart';
import '../utils/ssm_utils.dart';
import 'login_screen.dart';
import 'verify_email_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({Key? key}) : super(key: key);

  @override
  RegisterScreenState createState() => RegisterScreenState();
}

class RegisterScreenState extends State<RegisterScreen> {
  final AuthService _authService = AuthService();
  final _formKey = GlobalKey<FormState>();

  int _selectedRoleIndex = 0;
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _agreedToTerms = false;

  String? _jakimFileName;
  String? _hygieneFileName;
  bool _hygieneError = false;
  Uint8List? _jakimBytes;
  Uint8List? _hygieneBytes;

  final _fullNameController = TextEditingController();
  final _studentPhoneController = TextEditingController();
  final _studentEmailController = TextEditingController();
  String _selectedStudentHub = 'UTeM Kampus Induk (Durian Tunggal)';

  final _businessNameController = TextEditingController();
  final _ownerNameController = TextEditingController();
  final _ssmController = TextEditingController();
  final _halalCertController = TextEditingController();
  final _merchantEmailController = TextEditingController();
  final _merchantPhoneController = TextEditingController();
  String _selectedMerchantHub = 'UTeM Kampus Induk (Durian Tunggal)';

  final _passwordController = TextEditingController();

  final List<String> _campusHubs = [
    'UTeM Kampus Induk (Durian Tunggal)',
    'UTeM Kampus Teknologi (Ayer Keroh)',
  ];

  @override
  void dispose() {
    _fullNameController.dispose();
    _studentPhoneController.dispose();
    _studentEmailController.dispose();
    _businessNameController.dispose();
    _ownerNameController.dispose();
    _ssmController.dispose();
    _halalCertController.dispose();
    _merchantEmailController.dispose();
    _merchantPhoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Widget _buildPolicyContent(String content) {
    final headingRegex = RegExp(r'^\d+\.\s+[^:]{1,45}$');
    final labelRegex = RegExp(r'^(\d+\.\s+)([^:]{1,40}:)(\s.*)$');

    const baseStyle = TextStyle(
      fontSize: 13,
      height: 1.4,
      color: Colors.black87,
    );

    final spans = <TextSpan>[];
    final lines = content.split('\n');

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final trimmed = line.trim();
      final isLast = i == lines.length - 1;
      final newline = isLast ? '' : '\n';

      if (headingRegex.hasMatch(trimmed) && !trimmed.endsWith('.')) {
        spans.add(TextSpan(
          text: '$line$newline',
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 15,
            color: Colors.black,
          ),
        ));
      } else if (labelRegex.hasMatch(trimmed)) {
        final m = labelRegex.firstMatch(trimmed)!;
        spans.add(TextSpan(text: m.group(1)));
        spans.add(TextSpan(
          text: m.group(2),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ));
        spans.add(TextSpan(text: '${m.group(3)}$newline'));
      } else {
        spans.add(TextSpan(text: '$line$newline'));
      }
    }

    return RichText(
      text: TextSpan(style: baseStyle, children: spans),
    );
  }

  void _showPolicyDialog(BuildContext context, String title, String content) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        backgroundColor: const Color(0xFF1B5E20),
        title: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Last updated: 25 October 2026',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              width: 48,
              height: 48,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFFFDF9EE),
              ),
              child: ClipOval(
                child: Image.asset(
                  'assets/logo.png',
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ],
        ),
        content: Container(
          width: double.maxFinite,
          height: 380,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          child: SingleChildScrollView(
            child: _buildPolicyContent(content),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Close',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  void _submitForm() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedRoleIndex == 1 &&
        (_hygieneFileName == null || _hygieneBytes == null)) {
      setState(() => _hygieneError = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please upload your Premises Hygiene Certificate.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (!_agreedToTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please agree to the Safety rules & policies.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final isStudent = _selectedRoleIndex == 0;
      final email = (isStudent
              ? _studentEmailController.text
              : _merchantEmailController.text)
          .trim();

      final AuthResponse response;
      if (isStudent) {
        response = await _authService.signUpStudent(
          fullName: _fullNameController.text.trim(),
          matricNo: '',
          phone: normalizeMyPhone(_studentPhoneController.text),
          email: email,
          campusHub: _selectedStudentHub,
          password: _passwordController.text.trim(),
        );
      } else {
        response = await _authService.signUpMerchant(
          businessName: _businessNameController.text.trim(),
          ownerName: _ownerNameController.text.trim(),
          ssmNumber: normalizeSsm(_ssmController.text),
          halalStatus: _jakimFileName ?? _halalCertController.text.trim(),
          hygieneCert: _hygieneFileName!,
          halalBytes: _jakimBytes,
          hygieneBytes: _hygieneBytes!,
          email: email,
          phone: normalizeMyPhone(_merchantPhoneController.text),
          campusHub: _selectedMerchantHub,
          password: _passwordController.text.trim(),
        );
      }

      if (AuthService.isDuplicateSignup(response)) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'This email is already registered. Please sign in instead.',
            ),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      if (!mounted) return;

      if (response.session == null) {
        final hygiene = _hygieneBytes;
        final halal = _jakimBytes;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => VerifyEmailScreen(
              email: email,
              onVerified: isStudent || hygiene == null
                  ? null
                  : () => _authService.uploadMerchantDocs(
                        hygieneBytes: hygiene,
                        halalBytes: halal,
                      ),
            ),
          ),
        );
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Account created! Please log in.',
          ),
          backgroundColor: Color(0xFF1B5E37),
        ),
      );

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => const LoginScreen(),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      debugPrint('Sign up error: $e');
      final raw = e.toString().toLowerCase();

      String message = 'Sign up failed. Please try again.';
      if (raw.contains('user_already_exists') ||
          raw.contains('already registered')) {
        message = 'This email is already registered. Please sign in instead.';
      } else if (raw.contains('rate limit') ||
          raw.contains('over_email_send_rate_limit')) {
        message = 'Too many attempts. Please wait a moment and try again.';
      } else if (raw.contains('socketexception') ||
          raw.contains('failed host lookup') ||
          raw.contains('network')) {
        message = 'No internet connection. Please check it and try again.';
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Widget _buildPasswordRequirementRow(String text, bool isMet) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Row(
        children: [
          Icon(
            isMet ? Icons.check_circle : Icons.radio_button_unchecked,
            size: 14,
            color: isMet ? Colors.green : Colors.grey,
          ),
          const SizedBox(width: 8),
          Text(
            text,
            style: TextStyle(
              color: isMet ? Colors.green : Colors.grey,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _roleTab(int index, IconData icon, String text, Color primaryColor) {
    final selected = _selectedRoleIndex == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedRoleIndex = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            boxShadow: selected
                ? [const BoxShadow(color: Colors.black12, blurRadius: 4)]
                : [],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon,
                  size: 16, color: selected ? primaryColor : Colors.grey),
              const SizedBox(width: 6),
              Text(
                text,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: selected ? primaryColor : Colors.grey,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  TextSpan _policyLink(
      String text, String title, String content, Color color) {
    return TextSpan(
      text: text,
      style: TextStyle(
        color: color,
        fontWeight: FontWeight.bold,
        decoration: TextDecoration.underline,
      ),
      recognizer: TapGestureRecognizer()
        ..onTap = () => _showPolicyDialog(context, title, content),
    );
  }


  static const String _safetyRules = '''1. Purpose
SecondPlate connects food merchants with customers to help reduce food waste by making surplus food available at discounted prices or for free. These rules help ensure that food listed on SecondPlate is handled responsibly and that users understand their responsibilities.

2. Merchant Responsibilities
All merchants using SecondPlate must follow these rules:

1. Food quality: Only list food that is suitable for human consumption and has been handled and stored appropriately.
2. Accurate information: Provide the correct food name, description, category, price, available quantity, expiry information where applicable, and pickup time.
3. Food condition: Do not list spoiled, contaminated, unsafe, or otherwise unsuitable food.
4. Food images: Use images that reasonably represent the food being offered.
5. Food availability: Keep listing quantities accurate and update availability when food is reserved or no longer available.
6. Food handling: Handle and store food in accordance with applicable food safety and hygiene requirements.
7. Allergen information: Provide known ingredient and allergen information where applicable. Customers should contact the merchant if they need clarification.

3. Customer Responsibilities
Customers using SecondPlate should:

1. Read the food description, quantity, price, expiry information where provided, and pickup instructions before reserving.
2. Inform the merchant of relevant food allergies or dietary concerns before collection when necessary.
3. Follow any storage, handling, and consumption instructions provided by the merchant.
4. Avoid consuming food that appears spoiled, contaminated, or otherwise unsafe.
5. Report suspected unsafe food or misleading listings to SecondPlate's administrator.

4. Food Listings and Safety Reports
SecondPlate administrators may review reported listings and take appropriate action, including removing listings that appear unsafe or violate platform rules.

Merchants are responsible for the food they prepare, handle, store, and offer. SecondPlate provides the platform for listing and reserving surplus food; a listing on the platform does not guarantee that food is suitable for every customer's dietary needs.

5. Violations
Users who repeatedly violate these rules may have their listings removed, their accounts suspended, or their access restricted, subject to review and applicable requirements.

6. Agreement
By registering for and using SecondPlate, users acknowledge these Food Safety Rules and agree to follow the requirements applicable to their role.''';

  static const String _selfPickup = '''1. Purpose
SecondPlate operates on a self-pickup basis. Customers must collect reserved food directly from the merchant's stated pickup location within the specified pickup time window. SecondPlate does not provide a delivery service.

2. Customer Responsibilities
Customers must:

1. Check pickup details: Review the merchant's pickup location, pickup start time, and pickup end time before confirming a reservation.
2. Arrive on time: Collect the reserved food within the displayed pickup window.
3. Show the QR pass: Present the valid reservation QR pass to the merchant during collection.
4. Follow verification: Allow the merchant to scan and verify the QR pass before the food is handed over.
5. Check reservation details: Confirm the food name and quantity associated with the reservation.
6. Follow cancellation rules: Cancel reservations through SecondPlate within the permitted cancellation period, where cancellation is available.
7. Contact the merchant: Contact the merchant or use the available support channel if there is a problem with collection.

A QR pass is intended for the reservation shown in SecondPlate. Customers must not attempt to reuse a pass that has already been redeemed.

3. Merchant Responsibilities
Merchants must:

1. Provide a clear and accurate pickup location and pickup time window.
2. Prepare the reserved quantity for collection where possible.
3. Check the reservation details and scan the customer's QR pass using SecondPlate's pickup verification feature.
4. Confirm collection only after the correct reservation has been verified and the food has been handed over.
5. Not accept an invalid, expired, or already-redeemed QR pass as proof of a valid collection.
6. Keep reservation and collection statuses accurate in the system.

4. QR Pass and Collection Status
SecondPlate uses QR verification to help prevent duplicate or unauthorized collections.

A reservation may have different statuses, such as pending, confirmed, collected, cancelled, or expired, depending on the implemented workflow.

A successful QR scan should only allow collection when the reservation is eligible for pickup. Each valid pickup pass must not be redeemed more than once.

5. Cancellations, Missed Pickups, and Refunds
Customers may cancel reservations only according to the cancellation rules displayed in SecondPlate.

Where applicable, cancelled reservations may return their portions to the available food stock. Refunds are subject to payment status, eligibility, and the system's implemented refund process.

Customers who miss the pickup window should contact the merchant or administrator for assistance. A missed pickup does not automatically guarantee a refund or replacement.

6. Collection Problems
If a merchant cannot provide a confirmed reservation, or a customer encounters a pickup problem, the parties should contact each other or seek administrator assistance through the available support process.

7. Agreement
By registering for and using SecondPlate, customers and merchants acknowledge these Self-Pickup Guidelines and agree to follow the collection and verification procedures.''';

  static const String _foodHygiene = '''1. Purpose
This policy establishes basic hygiene expectations for surplus food offered through SecondPlate. It supports responsible food handling and helps users understand the importance of cleanliness, appropriate storage, and accurate food information.

2. Merchant Hygiene Requirements
Merchants are expected to:

1. Maintain cleanliness: Keep food preparation, storage, packaging, and handling areas clean.
2. Handle food safely: Follow appropriate hygiene practices when preparing, packaging, storing, and handing over food.
3. Store food appropriately: Maintain suitable storage conditions for the type of food and follow applicable temperature-control requirements.
4. Use suitable packaging: Package food in clean, appropriate containers that help protect it from contamination during collection.
5. Provide accurate information: State the food description and relevant expiry or consumption information where applicable.
6. Communicate allergens: Provide known allergen information when relevant and avoid making unsupported claims about allergen-free food.
7. Avoid unsafe listings: Do not offer food that has been contaminated, stored improperly, or deemed unsuitable for consumption.
8. Maintain required compliance: Follow applicable food safety laws, hygiene requirements, and any relevant licensing or certification conditions.

3. Customer Hygiene Responsibilities
Customers should:

1. Collect food promptly within the stated pickup window.
2. Keep collected food in suitable conditions and follow any storage or consumption instructions provided.
3. Check the packaging and visible condition of food before accepting it.
4. Ask the merchant about ingredients or allergens when necessary.
5. Avoid consuming food that appears unsafe and report serious concerns to the merchant or SecondPlate administrator.

4. Merchant Verification and Approval
SecondPlate may require merchants to submit business information and relevant Halal or hygiene credentials where applicable as part of the merchant onboarding and approval process.

Administrators may review submitted information and approve or reject merchant applications according to the platform's requirements.

Platform approval is not a substitute for official food safety inspections, legal compliance, or certification by the relevant authorities.

5. Reporting Hygiene Concerns
Customers and merchants should report suspected contamination, unsafe handling, misleading food information, or other serious hygiene concerns to the SecondPlate administrator.

The administrator may review the report, request further information, moderate the relevant listing, or restrict an account when appropriate.

6. Policy Violations
Failure to follow this policy may result in listing removal, account suspension, or other appropriate platform action. Serious concerns may also need to be referred to the relevant authorities.

7. Agreement
By registering for and using SecondPlate, users acknowledge this Food Hygiene Policy and agree to follow the requirements applicable to their role.''';

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF1B5E37);

    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: primaryColor),
          onPressed: () => Navigator.pop(context),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: 24.0,
            vertical: 8.0,
          ),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: RichText(
                    text: const TextSpan(
                      text: 'Second',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF111111),
                      ),
                      children: [
                        TextSpan(
                          text: 'Plate',
                          style: TextStyle(
                            color: primaryColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                const Text(
                  'Create Your Account',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF111111),
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Join the UTeM campus surplus food rescue community.',
                  style: TextStyle(fontSize: 13, color: Colors.grey),
                ),
                const SizedBox(height: 20),

                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      _roleTab(0, Icons.person_outline, 'Customer',
                          primaryColor),
                      _roleTab(1, Icons.storefront_outlined, 'F&B Merchant',
                          primaryColor),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                if (_selectedRoleIndex == 0)
                  ..._buildStudentFields(primaryColor)
                else
                  ..._buildMerchantFields(primaryColor),

                const SizedBox(height: 14),
                const Text(
                  'Create Password *',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  enableSuggestions: false,
                  autocorrect: false,
                  autofillHints: const [AutofillHints.newPassword],
                  onChanged: (val) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'At least 8 chars, 1 uppercase, 1 symbol',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_off
                            : Icons.visibility,
                      ),
                      onPressed: () => setState(
                        () => _obscurePassword = !_obscurePassword,
                      ),
                    ),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) {
                      return 'Please enter a password';
                    }

                    final passwordRegex = RegExp(
                      r'^(?=.*[A-Z])(?=.*[!@#$%^&*(),.?":{}|<>]).{8,}$',
                    );

                    if (!passwordRegex.hasMatch(v)) {
                      return 'Password must be ≥ 8 chars, include 1 uppercase & 1 symbol';
                    }

                    return null;
                  },
                ),
                const SizedBox(height: 8),

                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildPasswordRequirementRow(
                      'At least 8 characters',
                      _passwordController.text.length >= 8,
                    ),
                    _buildPasswordRequirementRow(
                      'At least 1 uppercase letter (A-Z)',
                      _passwordController.text.contains(
                        RegExp(r'[A-Z]'),
                      ),
                    ),
                    _buildPasswordRequirementRow(
                      'At least 1 symbol (!@#\$%^&*)',
                      _passwordController.text.contains(
                        RegExp(r'[!@#$%^&*(),.?":{}|<>]'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Checkbox(
                      value: _agreedToTerms,
                      activeColor: primaryColor,
                      onChanged: (val) => setState(
                        () => _agreedToTerms = val ?? false,
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 8.0),
                        child: RichText(
                          text: TextSpan(
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade700,
                            ),
                            children: [
                              const TextSpan(text: 'I agree to the '),
                              _policyLink(
                                'SecondPlate Safety rules',
                                'SecondPlate Food Safety Rules',
                                _safetyRules,
                                primaryColor,
                              ),
                              const TextSpan(text: ', '),
                              _policyLink(
                                'Self-Pickup Guidelines',
                                'SecondPlate Self-Pickup Guidelines',
                                _selfPickup,
                                primaryColor,
                              ),
                              const TextSpan(text: ', and '),
                              _policyLink(
                                'Food Hygiene Policy',
                                'SecondPlate Food Hygiene Policy',
                                _foodHygiene,
                                primaryColor,
                              ),
                              const TextSpan(text: '.'),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(25),
                      ),
                    ),
                    onPressed: _isLoading ? null : _submitForm,
                    child: _isLoading
                        ? const CircularProgressIndicator(
                            color: Colors.white,
                          )
                        : Text(
                            _selectedRoleIndex == 0
                                ? 'Complete Sign Up'
                                : 'Submit Merchant Registration',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 16),

                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      'Already registered on SecondPlate? ',
                      style: TextStyle(fontSize: 12),
                    ),
                    GestureDetector(
                      onTap: () {
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const LoginScreen(),
                          ),
                        );
                      },
                      child: const Text(
                        'Sign In',
                        style: TextStyle(
                          fontSize: 12,
                          color: primaryColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 30),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildStudentFields(Color primaryColor) {
    return [
      const Text(
        'Full Name *',
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 6),
      TextFormField(
        controller: _fullNameController,
        decoration: const InputDecoration(
          hintText: 'e.g. Muhammad Syafiq',
          border: OutlineInputBorder(),
        ),
        validator: (v) {
          if (v == null || v.isEmpty) return 'Enter full name';
          if (!RegExp(r'^[a-zA-Z\s]+$').hasMatch(v)) {
            return 'Name must contain letters only';
          }
          return null;
        },
      ),
      const SizedBox(height: 14),
      const Text(
        'Contact Phone *',
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 6),
      TextFormField(
        controller: _studentPhoneController,
        keyboardType: TextInputType.phone,
        inputFormatters: myPhoneInputFormatters,
        decoration: const InputDecoration(
          prefixIcon: Padding(
            padding: EdgeInsets.fromLTRB(12, 0, 4, 0),
            child: Center(
              widthFactor: 1,
              child: Text('+60', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
            ),
          ),
          prefixIconConstraints: BoxConstraints(minWidth: 0, minHeight: 0),
          hintText: '123456789',
          border: OutlineInputBorder(),
        ),
        validator: validateMyPhone,
      ),
      const SizedBox(height: 14),
      const Text(
        'Email *',
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 6),
      TextFormField(
        controller: _studentEmailController,
        keyboardType: TextInputType.emailAddress,
        decoration: const InputDecoration(
          hintText: 'name@example.com',
          border: OutlineInputBorder(),
        ),
        validator: (v) {
          if (v == null || v.isEmpty) return 'Enter email';
          if (!v.contains('@')) return 'Enter a valid email';
          return null;
        },
      ),
      const SizedBox(height: 14),
      const Text(
        'Primary Campus Hub',
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 6),
      DropdownButtonFormField<String>(
        value: _selectedStudentHub,
        decoration: const InputDecoration(
          border: OutlineInputBorder(),
        ),
        items: _campusHubs
            .map(
              (hub) => DropdownMenuItem(
                value: hub,
                child: Text(
                  hub,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            )
            .toList(),
        onChanged: (val) {
          setState(() => _selectedStudentHub = val!);
        },
      ),
    ];
  }

  Widget _buildPdfUploadBox({
    required String? fileName,
    required VoidCallback onTap,
    VoidCallback? onClear,
    bool hasError = false,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          border: Border.all(color: hasError ? Colors.red : Colors.grey),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                fileName ?? 'Upload PDF file',
                style: TextStyle(
                  color: fileName != null ? Colors.black : Colors.grey[600],
                  fontSize: 12,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (fileName != null && onClear != null)
              InkWell(
                onTap: onClear,
                customBorder: const CircleBorder(),
                child: const Padding(
                  padding: EdgeInsets.all(6),
                  child: Icon(Icons.close, color: Colors.red, size: 20),
                ),
              )
            else
              const Icon(
                Icons.cloud_upload_outlined,
                color: Colors.grey,
                size: 20,
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildMerchantFields(Color primaryColor) {
    return [
      const Text(
        'Premise / Business Name *',
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 6),
      TextFormField(
        controller: _businessNameController,
        decoration: const InputDecoration(
          hintText: 'e.g. Warung Kandar Gate B UTeM',
          border: OutlineInputBorder(),
        ),
        validator: (v) => (v == null || v.isEmpty) ? 'Enter business name' : null,
      ),
      const SizedBox(height: 14),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Owner / PIC Name *',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _ownerNameController,
                  decoration: const InputDecoration(
                    hintText: 'Encik Ahmad',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Enter name';
                    if (!RegExp(r'^[a-zA-Z\s]+$').hasMatch(v)) {
                      return 'Letters only';
                    }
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
                const Text(
                  'SSM Business No. *',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _ssmController,
                  textCapitalization: TextCapitalization.characters,
                  inputFormatters: ssmInputFormatters,
                  decoration: const InputDecoration(
                    hintText: '002984120-T',
                    border: OutlineInputBorder(),
                  ),
                  validator: validateSsm,
                ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 14),

      const Text(
        'JAKIM Halal Cert (optional)',
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 6),
      _buildPdfUploadBox(
        fileName: _jakimFileName,
        onClear: () => setState(() {
          _jakimFileName = null;
          _jakimBytes = null;
        }),
        onTap: () async {
          final result = await FilePicker.platform.pickFiles(
            type: FileType.custom,
            allowedExtensions: ['pdf'],
            withData: true,
          );
          if (result != null) {
            setState(() {
              _jakimFileName = result.files.single.name;
              _jakimBytes = result.files.single.bytes;
            });
          }
        },
      ),
      const SizedBox(height: 14),

      const Text(
        'Premises Hygiene Certificate *',
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 6),
      _buildPdfUploadBox(
        fileName: _hygieneFileName,
        hasError: _hygieneError,
        onClear: () => setState(() {
          _hygieneFileName = null;
          _hygieneBytes = null;
        }),
        onTap: () async {
          final result = await FilePicker.platform.pickFiles(
            type: FileType.custom,
            allowedExtensions: ['pdf'],
            withData: true,
          );
          if (result != null) {
            setState(() {
              _hygieneFileName = result.files.single.name;
              _hygieneBytes = result.files.single.bytes;
              _hygieneError = false;
            });
          }
        },
      ),
      if (_hygieneError)
        const Padding(
          padding: EdgeInsets.only(top: 6, left: 12),
          child: Text(
            'Hygiene certificate is required',
            style: TextStyle(color: Colors.red, fontSize: 12),
          ),
        ),

      const SizedBox(height: 14),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Contact Email *',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _merchantEmailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    hintText: 'merchant@gmail.com',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      (v != null && v.contains('@')) ? null : 'Enter valid email',
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Phone *',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _merchantPhoneController,
                  keyboardType: TextInputType.phone,
                  inputFormatters: myPhoneInputFormatters,
                  decoration: const InputDecoration(
                    prefixIcon: Padding(
                      padding: EdgeInsets.fromLTRB(12, 0, 4, 0),
                      child: Center(
                        widthFactor: 1,
                        child: Text('+60', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
                      ),
                    ),
                    prefixIconConstraints: BoxConstraints(minWidth: 0, minHeight: 0),
                    hintText: '123456789',
                    border: OutlineInputBorder(),
                  ),
                  validator: validateMyPhone,
                ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 14),
      const Text(
        'Primary Campus Hub',
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 6),
      DropdownButtonFormField<String>(
        value: _selectedMerchantHub,
        decoration: const InputDecoration(
          border: OutlineInputBorder(),
        ),
        items: _campusHubs
            .map(
              (hub) => DropdownMenuItem(
                value: hub,
                child: Text(
                  hub,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            )
            .toList(),
        onChanged: (val) {
          setState(() => _selectedMerchantHub = val!);
        },
      ),
    ];
  }
}