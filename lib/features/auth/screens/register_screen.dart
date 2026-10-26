import 'package:file_picker/file_picker.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import 'login_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({Key? key}) : super(key: key);

  @override
  RegisterScreenState createState() => RegisterScreenState();
}

class RegisterScreenState extends State<RegisterScreen> {
  final AuthService _authService = AuthService();
  final _formKey = GlobalKey<FormState>();

  // 0 = Student/Consumer, 1 = F&B Merchant
  int _selectedRoleIndex = 0;
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _agreedToTerms = false;

  // File upload state for JAKIM certificate
  String? _jakimFileName;

  // Student Controllers
  final _fullNameController = TextEditingController();
  final _matricNoController = TextEditingController();
  final _studentPhoneController = TextEditingController();
  final _studentEmailController = TextEditingController();
  String _selectedStudentHub = 'UTeM Kampus Induk (Durian Tunggal)';

  // Merchant Controllers
  final _businessNameController = TextEditingController();
  final _ownerNameController = TextEditingController();
  final _ssmController = TextEditingController();
  final _halalCertController = TextEditingController();
  final _merchantEmailController = TextEditingController();
  final _merchantPhoneController = TextEditingController();
  String _selectedMerchantHub = 'UTeM Kampus Induk (Durian Tunggal)';

  // Password Controller
  final _passwordController = TextEditingController();

  final List<String> _campusHubs = [
    'UTeM Kampus Induk (Durian Tunggal)',
    'UTeM Kampus Teknologi (Ayer Keroh)',
  ];

  @override
  void dispose() {
    _fullNameController.dispose();
    _matricNoController.dispose();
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

  void _showPolicyDialog(BuildContext context, String title, String content) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: const Color(0xFF1B5E20), // SecondPlate Dark Green
        title: Column(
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
        content: Container(
          width: double.maxFinite,
          height: 380,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          child: SingleChildScrollView(
            child: Text(
              content,
              style: const TextStyle(fontSize: 13, height: 1.4, color: Colors.black87),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _submitForm() async {
    if (!_formKey.currentState!.validate()) return;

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
      if (_selectedRoleIndex == 0) {
        // Student Registration
        await _authService.signUpStudent(
          fullName: _fullNameController.text.trim(),
          matricNo: _matricNoController.text.trim(),
          phone: _studentPhoneController.text.trim(),
          email: _studentEmailController.text.trim(),
          campusHub: _selectedStudentHub,
          password: _passwordController.text.trim(),
        );
      } else {
        // Merchant Registration
        await _authService.signUpMerchant(
          businessName: _businessNameController.text.trim(),
          ownerName: _ownerNameController.text.trim(),
          ssmNumber: _ssmController.text.trim(),
          halalStatus: _jakimFileName ?? _halalCertController.text.trim(),
          email: _merchantEmailController.text.trim(),
          phone: _merchantPhoneController.text.trim(),
          campusHub: _selectedMerchantHub,
          password: _passwordController.text.trim(),
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Account created! Please verify your email if required.'),
          backgroundColor: Color(0xFF1B5E37),
        ),
      );

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const LoginScreen()),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: ${e.toString()}'), backgroundColor: Colors.red),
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
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Branding Header
                Center(
                  child: RichText(
                    text: const TextSpan(
                      text: 'Second',
                      style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Color(0xFF111111)),
                      children: [
                        TextSpan(
                          text: 'Plate',
                          style: TextStyle(color: primaryColor, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                const Text(
                  'Create Your Account',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF111111)),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Join the UTeM campus surplus food rescue community.',
                  style: TextStyle(fontSize: 13, color: Colors.grey),
                ),
                const SizedBox(height: 20),

                // Role Toggle Selector Button (Student vs Merchant)
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _selectedRoleIndex = 0),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: _selectedRoleIndex == 0 ? Colors.white : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                              boxShadow: _selectedRoleIndex == 0
                                  ? [const BoxShadow(color: Colors.black12, blurRadius: 4)]
                                  : [],
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.person_outline, size: 16, color: _selectedRoleIndex == 0 ? primaryColor : Colors.grey),
                                const SizedBox(width: 6),
                                Text(
                                  'Student/Consumer',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: _selectedRoleIndex == 0 ? primaryColor : Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _selectedRoleIndex = 1),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: _selectedRoleIndex == 1 ? Colors.white : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                              boxShadow: _selectedRoleIndex == 1
                                  ? [const BoxShadow(color: Colors.black12, blurRadius: 4)]
                                  : [],
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.storefront_outlined, size: 16, color: _selectedRoleIndex == 1 ? primaryColor : Colors.grey),
                                const SizedBox(width: 6),
                                Text(
                                  'F&B Merchant',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: _selectedRoleIndex == 1 ? primaryColor : Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Form Fields Based on Selected Role
                if (_selectedRoleIndex == 0) ..._buildStudentFields(primaryColor) else ..._buildMerchantFields(primaryColor),

                // Password Field & Live Requirements Checklist
                const SizedBox(height: 14),
                const Text('Create Password *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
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
                      icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Please enter a password';
                    final passwordRegex = RegExp(r'^(?=.*[A-Z])(?=.*[!@#$%^&*(),.?":{}|<>]).{8,}$');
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
                      _passwordController.text.contains(RegExp(r'[A-Z]')),
                    ),
                    _buildPasswordRequirementRow(
                      'At least 1 symbol (!@#\$%^&*)',
                      _passwordController.text.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>]')),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Checkbox Terms & Conditions with Interactive Policy Popups
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Checkbox(
                      value: _agreedToTerms,
                      activeColor: primaryColor,
                      onChanged: (val) => setState(() => _agreedToTerms = val ?? false),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 8.0),
                        child: RichText(
                          text: TextSpan(
                            style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                            children: [
                              const TextSpan(text: 'I agree to the '),
                              TextSpan(
                                text: 'SecondPlate Safety rules',
                                style: TextStyle(
                                  color: primaryColor,
                                  fontWeight: FontWeight.bold,
                                  decoration: TextDecoration.underline,
                                ),
                                recognizer: TapGestureRecognizer()
                                  ..onTap = () => _showPolicyDialog(
                                        context,
                                        'SecondPlate Food Safety Rules',
                                        '1. Purpose\nSecondPlate connects food merchants with customers to help reduce food waste by making surplus food available at discounted prices or for free. These rules help ensure that food listed on SecondPlate is handled responsibly and that users understand their responsibilities.\n\n2. Merchant Responsibilities\nAll merchants using SecondPlate must follow these rules:\n1. Food quality: Only list food that is suitable for human consumption and has been handled and stored appropriately.\n2. Accurate information: Provide the correct food name, description, category, price, available quantity, expiry information where applicable, and pickup time.\n3. Food condition: Do not list spoiled, contaminated, unsafe, or otherwise unsuitable food.\n4. Food images: Use images that reasonably represent the food being offered.\n5. Food availability: Keep listing quantities accurate and update availability when food is reserved or no longer available.\n6. Food handling: Handle and store food in accordance with applicable food safety and hygiene requirements.\n7. Allergen information: Provide known ingredient and allergen information where applicable. Customers should contact the merchant if they need clarification.\n\n3. Customer Responsibilities\nCustomers using SecondPlate should:\n1. Read the food description, quantity, and pickup times carefully before reserving.',
                                      ),
                              ),
                              const TextSpan(text: ', '),
                              TextSpan(
                                text: 'Self-Pickup Guidelines',
                                style: TextStyle(
                                  color: primaryColor,
                                  fontWeight: FontWeight.bold,
                                  decoration: TextDecoration.underline,
                                ),
                                recognizer: TapGestureRecognizer()
                                  ..onTap = () => _showPolicyDialog(
                                        context,
                                        'SecondPlate Self-Pickup Guidelines',
                                        '1. Purpose\nSecondPlate operates on a self-pickup basis. Customers must collect reserved food directly from the merchant\'s stated pickup location within the specified pickup time window. SecondPlate does not provide a delivery service.\n\n2. Customer Responsibilities\nCustomers must:\n1. Check pickup details: Review the merchant\'s pickup location, pickup start time, and pickup end time before confirming a reservation.\n2. Arrive on time: Collect the reserved food within the displayed pickup window.\n3. Show the QR pass: Present the valid reservation QR pass to the merchant during collection.\n4. Follow verification: Allow the merchant to scan and verify the QR pass before the food is handed over.\n5. Check reservation details: Confirm the food name and quantity associated with the reservation.\n6. Follow cancellation rules: Cancel reservations through SecondPlate within the permitted cancellation period, where cancellation is available.\n7. Contact the merchant: Contact the merchant or use the available support channel if there is a problem with collection.\n\nA QR pass is intended for the reservation shown in SecondPlate. Customers must not attempt to reuse a pass that has already been redeemed.\n\n3. Merchant Responsibilities\nMerchants must fulfill reservations on time.',
                                      ),
                              ),
                              const TextSpan(text: ', and '),
                              TextSpan(
                                text: 'Food Hygiene Policy',
                                style: TextStyle(
                                  color: primaryColor,
                                  fontWeight: FontWeight.bold,
                                  decoration: TextDecoration.underline,
                                ),
                                recognizer: TapGestureRecognizer()
                                  ..onTap = () => _showPolicyDialog(
                                        context,
                                        'SecondPlate Food Hygiene Policy',
                                        '1. Purpose\nThis policy establishes basic hygiene expectations for surplus food offered through SecondPlate. It supports responsible food handling and helps users understand the importance of cleanliness, appropriate storage, and accurate food information.\n\n2. Merchant Hygiene Requirements\nMerchants are expected to:\n1. Maintain cleanliness: Keep food preparation, storage, packaging, and handling areas clean.\n2. Handle food safely: Follow appropriate hygiene practices when preparing, packaging, storing, and handing over food.\n3. Store food appropriately: Maintain suitable storage conditions for the type of food and follow applicable temperature-control requirements.\n4. Use suitable packaging: Package food in clean, appropriate containers that help protect it from contamination during collection.\n5. Provide accurate information: State the food description and relevant expiry or consumption information where applicable.\n6. Communicate allergens: Provide known allergen information when relevant and avoid making unsupported claims about allergen-free food.\n7. Avoid unsafe listings: Do not offer food that has been contaminated, stored improperly, or deemed unsuitable for consumption.\n8. Maintain required compliance: Follow applicable food safety laws and hygiene guidelines.',
                                      ),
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

                // Submit Button
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
                    ),
                    onPressed: _isLoading ? null : _submitForm,
                    child: _isLoading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : Text(
                            _selectedRoleIndex == 0 ? 'Complete Student Sign Up' : 'Submit Merchant Registration',
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                  ),
                ),
                const SizedBox(height: 16),

                // Switch to Login
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('Already registered on SecondPlate? ', style: TextStyle(fontSize: 12)),
                    GestureDetector(
                      onTap: () {
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(builder: (context) => const LoginScreen()),
                        );
                      },
                      child: const Text(
                        'Sign In',
                        style: TextStyle(fontSize: 12, color: primaryColor, fontWeight: FontWeight.bold),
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

  // Student Fields with Validations
  List<Widget> _buildStudentFields(Color primaryColor) {
    return [
      const Text('Full Name *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
      const SizedBox(height: 6),
      TextFormField(
        controller: _fullNameController,
        decoration: const InputDecoration(hintText: 'e.g. Muhammad Syafiq', border: OutlineInputBorder()),
        validator: (v) {
          if (v == null || v.isEmpty) return 'Enter full name';
          if (!RegExp(r'^[a-zA-Z\s]+$').hasMatch(v)) return 'Name must contain letters only';
          return null;
        },
      ),
      const SizedBox(height: 14),
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Matric No. *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _matricNoController,
                  decoration: const InputDecoration(hintText: 'B032510571', border: OutlineInputBorder()),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Enter matric no';
                    if (!RegExp(r'^[bB]\d{9}$').hasMatch(v)) return 'Must start with B followed by 9 numbers';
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
                const Text('Contact Phone *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _studentPhoneController,
                  decoration: const InputDecoration(hintText: '+60123456789', border: OutlineInputBorder()),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Enter phone';
                    if (!RegExp(r'^\+60\d{9,10}$').hasMatch(v)) return 'Must start with +60 and 9-10 digits';
                    return null;
                  },
                ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 14),
      const Text('UTeM Student Email *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
      const SizedBox(height: 6),
      TextFormField(
        controller: _studentEmailController,
        decoration: const InputDecoration(hintText: 'B032510571@student.utem.edu.my', border: OutlineInputBorder()),
        validator: (v) {
          if (v == null || v.isEmpty) return 'Enter email';
          if (!v.contains('@')) return 'Enter valid UTeM email';
          return null;
        },
      ),
      const SizedBox(height: 14),
      const Text('Primary Campus Hub', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
      const SizedBox(height: 6),
      DropdownButtonFormField<String>(
        value: _selectedStudentHub,
        decoration: const InputDecoration(border: OutlineInputBorder()),
        items: _campusHubs.map((hub) => DropdownMenuItem(value: hub, child: Text(hub, style: const TextStyle(fontSize: 12)))).toList(),
        onChanged: (val) => setState(() => _selectedStudentHub = val!),
      ),
    ];
  }

  // Merchant Fields with Validations & File Upload
  List<Widget> _buildMerchantFields(Color primaryColor) {
    return [
      const Text('Premise / Business Name *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
      const SizedBox(height: 6),
      TextFormField(
        controller: _businessNameController,
        decoration: const InputDecoration(hintText: 'e.g. Warung Kandar Gate B UTeM', border: OutlineInputBorder()),
        validator: (v) => v!.isEmpty ? 'Enter business name' : null,
      ),
      const SizedBox(height: 14),
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Owner / PIC Name *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _ownerNameController,
                  decoration: const InputDecoration(hintText: 'Encik Ahmad', border: OutlineInputBorder()),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Enter name';
                    if (!RegExp(r'^[a-zA-Z\s]+$').hasMatch(v)) return 'Letters only';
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
                const Text('SSM Business No. *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _ssmController,
                  decoration: const InputDecoration(hintText: '002984120-T', border: OutlineInputBorder()),
                  validator: (v) => v!.isEmpty ? 'Enter SSM no' : null,
                ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 14),

    // JAKIM Halal Cert File Upload UI
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('JAKIM Halal Cert', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                InkWell(
                  onTap: () async {
                    // Open file picker to select a PDF file
                    FilePickerResult? result = await FilePicker.platform.pickFiles(
                      type: FileType.custom,
                      allowedExtensions: ['pdf'],
                    );
                    
                    if (result != null && result.files.single.name != null) {
                      setState(() {
                        _jakimFileName = result.files.single.name;
                      });
                    }
                  },
                  child: Container(
                    height: 56,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            _jakimFileName ?? 'Upload PDF file',
                            style: TextStyle(
                              color: _jakimFileName != null ? Colors.black : Colors.grey[600],
                              fontSize: 12,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const Icon(Icons.cloud_upload_outlined, color: Colors.grey, size: 20),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),

      const SizedBox(height: 14),
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Contact Email *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _merchantEmailController,
                  decoration: const InputDecoration(hintText: 'merchant@gmail.com', border: OutlineInputBorder()),
                  validator: (v) => v!.contains('@') ? null : 'Enter valid email',
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Phone *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _merchantPhoneController,
                  decoration: const InputDecoration(hintText: '+60123456789', border: OutlineInputBorder()),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Enter phone';
                    if (!RegExp(r'^\+60\d{9,10}$').hasMatch(v)) return 'Must start with +60 and 9-10 digits';
                    return null;
                  },
                ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 14),
      const Text('Primary Campus Hub', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
      const SizedBox(height: 6),
      DropdownButtonFormField<String>(
        value: _selectedMerchantHub,
        decoration: const InputDecoration(border: OutlineInputBorder()),
        items: _campusHubs.map((hub) => DropdownMenuItem(value: hub, child: Text(hub, style: const TextStyle(fontSize: 12)))).toList(),
        onChanged: (val) => setState(() => _selectedMerchantHub = val!),
      ),
    ];
  }
}