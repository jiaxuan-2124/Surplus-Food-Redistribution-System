import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'login_screen.dart';
import '../../role/services/role_service.dart';
import '../services/auth_service.dart';
import '../utils/phone_utils.dart';
import '../utils/ssm_utils.dart';

class CompleteProfileScreen extends StatefulWidget {
  const CompleteProfileScreen({Key? key}) : super(key: key);

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  final _formKey = GlobalKey<FormState>();

  int _selectedRoleIndex = 0;
  bool _isLoading = false;
  bool _agreedToTerms = false;
  String? _jakimFileName;
  Uint8List? _jakimBytes;
  String? _hygieneFileName;
  Uint8List? _hygieneBytes;
  bool _hygieneError = false;

  final _studentPhoneController = TextEditingController();
  String _selectedStudentHub = 'UTeM Kampus Induk (Durian Tunggal)';

  final _businessNameController = TextEditingController();
  final _ssmController = TextEditingController();
  final _merchantPhoneController = TextEditingController();
  String _selectedMerchantHub = 'UTeM Kampus Induk (Durian Tunggal)';

  final List<String> _campusHubs = [
    'UTeM Kampus Induk (Durian Tunggal)',
    'UTeM Kampus Teknologi (Ayer Keroh)',
  ];

  static const String _safetyRules =
      '1. Purpose\nSecondPlate connects food merchants with customers to help reduce food waste by making surplus food available at discounted prices or for free. These rules help ensure that food listed on SecondPlate is handled responsibly and that users understand their responsibilities.\n\n2. Merchant Responsibilities\nAll merchants using SecondPlate must follow these rules:\n1. Food quality: Only list food that is suitable for human consumption and has been handled and stored appropriately.\n2. Accurate information: Provide the correct food name, description, category, price, available quantity, expiry information where applicable, and pickup time.\n3. Food condition: Do not list spoiled, contaminated, unsafe, or otherwise unsuitable food.\n4. Food images: Use images that reasonably represent the food being offered.\n5. Food availability: Keep listing quantities accurate and update availability when food is reserved or no longer available.\n6. Food handling: Handle and store food in accordance with applicable food safety and hygiene requirements.\n7. Allergen information: Provide known ingredient and allergen information where applicable. Customers should contact the merchant if they need clarification.\n\n3. Customer Responsibilities\nCustomers using SecondPlate should:\n1. Read the food description, quantity, and pickup times carefully before reserving.';

  static const String _selfPickup =
      '1. Purpose\nSecondPlate operates on a self-pickup basis. Customers must collect reserved food directly from the merchant\'s stated pickup location within the specified pickup time window. SecondPlate does not provide a delivery service.\n\n2. Customer Responsibilities\nCustomers must:\n1. Check pickup details: Review the merchant\'s pickup location, pickup start time, and pickup end time before confirming a reservation.\n2. Arrive on time: Collect the reserved food within the displayed pickup window.\n3. Show the QR pass: Present the valid reservation QR pass to the merchant during collection.\n4. Follow verification: Allow the merchant to scan and verify the QR pass before the food is handed over.\n5. Check reservation details: Confirm the food name and quantity associated with the reservation.\n6. Follow cancellation rules: Cancel reservations through SecondPlate within the permitted cancellation period, where cancellation is available.\n7. Contact the merchant: Contact the merchant or use the available support channel if there is a problem with collection.\n\nA QR pass is intended for the reservation shown in SecondPlate. Customers must not attempt to reuse a pass that has already been redeemed.\n\n3. Merchant Responsibilities\nMerchants must fulfill reservations on time.';

  static const String _foodHygiene =
      '1. Purpose\nThis policy establishes basic hygiene expectations for surplus food offered through SecondPlate. It supports responsible food handling and helps users understand the importance of cleanliness, appropriate storage, and accurate food information.\n\n2. Merchant Hygiene Requirements\nMerchants are expected to:\n1. Maintain cleanliness: Keep food preparation, storage, packaging, and handling areas clean.\n2. Handle food safely: Follow appropriate hygiene practices when preparing, packaging, storing, and handing over food.\n3. Store food appropriately: Maintain suitable storage conditions for the type of food and follow applicable temperature-control requirements.\n4. Use suitable packaging: Package food in clean, appropriate containers that help protect it from contamination during collection.\n5. Provide accurate information: State the food description and relevant expiry or consumption information where applicable.\n6. Communicate allergens: Provide known allergen information when relevant and avoid making unsupported claims about allergen-free food.\n7. Avoid unsafe listings: Do not offer food that has been contaminated, stored improperly, or deemed unsuitable for consumption.\n8. Maintain required compliance: Follow applicable food safety laws and hygiene guidelines.';

  @override
  void dispose() {
    _studentPhoneController.dispose();
    _businessNameController.dispose();
    _ssmController.dispose();
    _merchantPhoneController.dispose();
    super.dispose();
  }

  void _showPolicyDialog(String title, String content) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: const Color(0xFF1B5E20),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 18)),
            const SizedBox(height: 4),
            const Text('Last updated: 25 October 2026',
                style: TextStyle(color: Colors.white70, fontSize: 12)),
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
            child: Text(content,
                style: const TextStyle(
                    fontSize: 13, height: 1.4, color: Colors.black87)),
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

  Future<void> _submitForm() async {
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
      final user = Supabase.instance.client.auth.currentUser;
      final providerName = (user?.userMetadata?['full_name'] ??
          user?.userMetadata?['name'] ??
          '')
          .toString();

      final Map<String, dynamic> data;
      if (_selectedRoleIndex == 0) {
        data = {
          'role': 'customer',
          'full_name': providerName,
          'phone': normalizeMyPhone(_studentPhoneController.text),
          'campus_hub': _selectedStudentHub,
        };
      } else {
        data = {
          'role': 'merchant',
          'owner_name': providerName,
          'business_name': _businessNameController.text.trim(),
          'ssm_number': normalizeSsm(_ssmController.text),
          'halal_status': _jakimFileName ?? '',
          'hygiene_cert': _hygieneFileName ?? '',
          'phone': normalizeMyPhone(_merchantPhoneController.text),
          'campus_hub': _selectedMerchantHub,
        };
      }

      await Supabase.instance.client.auth.updateUser(
        UserAttributes(data: data),
      );

      if (_selectedRoleIndex == 1) {
        try {
          await Supabase.instance.client.rpc(
            'complete_oauth_merchant',
            params: {
              'p_business_name': _businessNameController.text.trim(),
              'p_campus_hub': _selectedMerchantHub,
            },
          );
          await AuthService().uploadMerchantDocs(
            hygieneBytes: _hygieneBytes!,
            halalBytes: _jakimBytes,
          );
        } catch (e) {
          debugPrint('Merchant document upload failed: $e');
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Could not finish your merchant registration. Please try again.',
              ),
              backgroundColor: Colors.red,
            ),
          );
          return;
        }
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile completed!'),
          backgroundColor: Color(0xFF1B5E37),
        ),
      );

      await RoleService.navigateToRoleHome(context, openProfile: true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _useDifferentAccount() async {
    await Supabase.instance.client.auth.signOut();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
          (route) => false,
    );
  }

  Widget _label(String text) =>
      Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold));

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
            boxShadow:
            selected ? [const BoxShadow(color: Colors.black12, blurRadius: 4)] : [],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: selected ? primaryColor : Colors.grey),
              const SizedBox(width: 6),
              Text(text,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: selected ? primaryColor : Colors.grey)),
            ],
          ),
        ),
      ),
    );
  }

  TextSpan _policyLink(String text, String title, String content, Color color) {
    return TextSpan(
      text: text,
      style: TextStyle(
        color: color,
        fontWeight: FontWeight.bold,
        decoration: TextDecoration.underline,
      ),
      recognizer: TapGestureRecognizer()
        ..onTap = () => _showPolicyDialog(title, content),
    );
  }

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF1B5E37);
    final email = Supabase.instance.client.auth.currentUser?.email ?? '';

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFFF9F9F9),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 24.0),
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
                            color: Color(0xFF111111)),
                        children: [
                          TextSpan(
                            text: 'Plate',
                            style: TextStyle(
                                color: primaryColor, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text('Complete Your Profile',
                      style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF111111))),
                  const SizedBox(height: 4),
                  Text('Signed in as $email',
                      style: const TextStyle(fontSize: 13, color: Colors.grey)),
                  const SizedBox(height: 20),

                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        _roleTab(0, Icons.person_outline, 'Customer', primaryColor),
                        _roleTab(1, Icons.storefront_outlined, 'F&B Merchant', primaryColor),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  if (_selectedRoleIndex == 0)
                    ..._buildStudentFields()
                  else
                    ..._buildMerchantFields(),

                  const SizedBox(height: 16),

                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Checkbox(
                        value: _agreedToTerms,
                        activeColor: primaryColor,
                        onChanged: (val) =>
                            setState(() => _agreedToTerms = val ?? false),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 8.0),
                          child: RichText(
                            text: TextSpan(
                              style: TextStyle(
                                  fontSize: 11, color: Colors.grey.shade700),
                              children: [
                                const TextSpan(text: 'I agree to the '),
                                _policyLink('SecondPlate Safety rules',
                                    'SecondPlate Food Safety Rules', _safetyRules, primaryColor),
                                const TextSpan(text: ', '),
                                _policyLink('Self-Pickup Guidelines',
                                    'SecondPlate Self-Pickup Guidelines', _selfPickup, primaryColor),
                                const TextSpan(text: ', and '),
                                _policyLink('Food Hygiene Policy',
                                    'SecondPlate Food Hygiene Policy', _foodHygiene, primaryColor),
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
                            borderRadius: BorderRadius.circular(25)),
                      ),
                      onPressed: _isLoading ? null : _submitForm,
                      child: _isLoading
                          ? const CircularProgressIndicator(color: Colors.white)
                          : Text(
                        _selectedRoleIndex == 0
                            ? 'Complete Sign Up'
                            : 'Submit Merchant Registration',
                        style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Colors.white),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  Center(
                    child: GestureDetector(
                      onTap: _useDifferentAccount,
                      child: const Text(
                        'Use a different account',
                        style: TextStyle(
                            fontSize: 12,
                            color: primaryColor,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(height: 30),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildStudentFields() {
    return [
      _label('Contact Phone *'),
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
            border: OutlineInputBorder()),
        validator: validateMyPhone,
      ),
      const SizedBox(height: 14),
      _label('Primary Campus Hub'),
      const SizedBox(height: 6),
      DropdownButtonFormField<String>(
        value: _selectedStudentHub,
        decoration: const InputDecoration(border: OutlineInputBorder()),
        items: _campusHubs
            .map((hub) => DropdownMenuItem(
            value: hub, child: Text(hub, style: const TextStyle(fontSize: 12))))
            .toList(),
        onChanged: (val) => setState(() => _selectedStudentHub = val!),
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

  List<Widget> _buildMerchantFields() {
    return [
      _label('Premise / Business Name *'),
      const SizedBox(height: 6),
      TextFormField(
        controller: _businessNameController,
        decoration: const InputDecoration(
            hintText: 'e.g. Warung Kandar Gate B UTeM',
            border: OutlineInputBorder()),
        validator: (v) => (v == null || v.isEmpty) ? 'Enter business name' : null,
      ),
      const SizedBox(height: 14),
      _label('SSM Business No. *'),
      const SizedBox(height: 6),
      TextFormField(
        controller: _ssmController,
        textCapitalization: TextCapitalization.characters,
        inputFormatters: ssmInputFormatters,
        decoration: const InputDecoration(
            hintText: '002984120-T', border: OutlineInputBorder()),
        validator: validateSsm,
      ),
      const SizedBox(height: 14),
      _label('JAKIM Halal Cert (optional)'),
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
      _label('Premises Hygiene Certificate *'),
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
      _label('Phone *'),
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
                child: Text('+60',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
              ),
            ),
            prefixIconConstraints: BoxConstraints(minWidth: 0, minHeight: 0),
            hintText: '123456789',
            border: OutlineInputBorder()),
        validator: validateMyPhone,
      ),
      const SizedBox(height: 14),
      _label('Primary Campus Hub'),
      const SizedBox(height: 6),
      DropdownButtonFormField<String>(
        value: _selectedMerchantHub,
        decoration: const InputDecoration(border: OutlineInputBorder()),
        items: _campusHubs
            .map((hub) => DropdownMenuItem(
            value: hub, child: Text(hub, style: const TextStyle(fontSize: 12))))
            .toList(),
        onChanged: (val) => setState(() => _selectedMerchantHub = val!),
      ),
    ];
  }
}