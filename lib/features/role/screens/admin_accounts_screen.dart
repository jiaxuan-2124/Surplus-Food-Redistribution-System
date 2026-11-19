import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/admin_service.dart';
import '../services/role_service.dart';

class AdminAccountsScreen extends StatefulWidget {
  const AdminAccountsScreen({super.key});

  @override
  State<AdminAccountsScreen> createState() => _AdminAccountsScreenState();
}

class _AdminAccountsScreenState extends State<AdminAccountsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedFilter = 'All'; // 'All', 'Active', 'Suspended'
  String _selectedRole = 'All'; // 'All', 'Customer', 'Merchant', 'Admin'
  List<Map<String, dynamic>> _users = [];
  bool _isLoading = true;
  final Set<String> _processingIds = {};

  static const List<String> _presetReasons = [
    'Selling expired or unsafe food',
    'Fake or misleading food listing',
    'Repeated no-show pickups',
    'Abusive behaviour / policy violation',
  ];

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadUsers() async {
    setState(() => _isLoading = true);
    final data = await AdminService.fetchAllUsers();
    if (mounted) {
      setState(() {
        _users = data;
        _isLoading = false;
      });
    }
  }

  int get _suspendedCount =>
      _users.where((u) => u['is_suspended'] == true).length;

  List<Map<String, dynamic>> get _filteredUsers {
    final query = _searchQuery.trim().toLowerCase();

    return _users.where((u) {
      // 1. Status filter ('All', 'Active', 'Suspended')
      final isSuspended = u['is_suspended'] == true;
      if (_selectedFilter == 'Active' && isSuspended) return false;
      if (_selectedFilter == 'Suspended' && !isSuspended) return false;

      // 2. Role filter ('All', 'Customer', 'Merchant', 'Admin')
      final role = (u['role'] ?? 'customer').toString().toLowerCase();
      if (_selectedRole == 'Customer' && role != 'customer') return false;
      if (_selectedRole == 'Merchant' && role != 'merchant') return false;
      if (_selectedRole == 'Admin' &&
          role != 'administrator' &&
          role != 'admin') {
        return false;
      }

      // 3. Search by Name, Email, or Store/Location
      if (query.isNotEmpty) {
        final fullName = (u['full_name'] ?? '').toString().toLowerCase();
        final email = (u['email'] ?? '').toString().toLowerCase();
        final location = (u['location'] ?? '').toString().toLowerCase();
        if (!fullName.contains(query) &&
            !email.contains(query) &&
            !location.contains(query)) {
          return false;
        }
      }

      return true;
    }).toList();
  }

  String _formatDateTime(dynamic rawIso) {
    if (rawIso == null) return 'Unknown date';
    final parsed = DateTime.tryParse(rawIso.toString());
    if (parsed == null) return rawIso.toString();
    final local = parsed.toLocal();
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
    final day = local.day.toString().padLeft(2, '0');
    final month = months[local.month - 1];
    final year = local.year;
    final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final min = local.minute.toString().padLeft(2, '0');
    final amPm = local.hour >= 12 ? 'PM' : 'AM';
    return '$day $month $year, $hour12:$min $amPm';
  }

  Future<String?> _promptSuspensionReason(String fullName) async {
    final reasonCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    return showDialog<String>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: const Text(
                'Suspend Account',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Select or enter a reason for suspending $fullName. This reason will be saved in their suspension history and shown if they attempt to sign in.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade700,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Quick Reasons:',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: _presetReasons.map((preset) {
                          final isSelected = reasonCtrl.text.trim() == preset;
                          return InkWell(
                            onTap: () {
                              setDialogState(() {
                                reasonCtrl.text = preset;
                              });
                            },
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? Colors.red.shade50
                                    : Colors.grey.shade100,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: isSelected
                                      ? Colors.red.shade400
                                      : Colors.grey.shade300,
                                ),
                              ),
                              child: Text(
                                preset,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: isSelected
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                  color: isSelected
                                      ? Colors.red.shade700
                                      : Colors.black87,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: reasonCtrl,
                        maxLines: 2,
                        style: const TextStyle(fontSize: 13),
                        onChanged: (_) => setDialogState(() {}),
                        decoration: InputDecoration(
                          labelText: 'Suspension Reason *',
                          hintText: 'Enter reason for suspension...',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        validator: (val) =>
                            (val == null || val.trim().isEmpty)
                                ? 'Please provide a reason for suspension'
                                : null,
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red.shade700,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: () {
                    if (formKey.currentState!.validate()) {
                      Navigator.pop(ctx, reasonCtrl.text.trim());
                    }
                  },
                  child: const Text(
                    'Confirm Suspend',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _toggleSuspendUser(Map<String, dynamic> u, bool suspend) async {
    final userId = u['user_id']?.toString() ?? '';
    final fullName = (u['full_name'] ?? 'this user').toString();
    if (userId.isEmpty) return;

    String? suspensionReason;
    if (suspend) {
      suspensionReason = await _promptSuspensionReason(fullName);
      if (suspensionReason == null || !mounted) return;
    }

    setState(() => _processingIds.add(userId));
    final ok = await AdminService.setUserSuspended(
      userId: userId,
      suspend: suspend,
      reason: suspensionReason,
    );

    if (!mounted) return;
    setState(() => _processingIds.remove(userId));

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            suspend
                ? '$fullName has been suspended.'
                : '$fullName has been unsuspended.',
          ),
          backgroundColor:
              suspend ? Colors.red.shade700 : const Color(0xFF1B5E37),
        ),
      );
      await _loadUsers();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Failed to update account status. Make sure "Admins can update all profiles" policy is enabled in Supabase.',
          ),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  void _showUserDetailsSheet(Map<String, dynamic> u, Color primaryGreen) {
    final role = (u['role'] ?? 'customer').toString().toLowerCase();
    final isAdmin = role == 'administrator' || role == 'admin';
    final isMerchant = role == 'merchant';
    final isSuspended = u['is_suspended'] == true;
    final fullName = (u['full_name'] ?? 'User Name').toString();
    final email = (u['email'] ?? '').toString();
    final phone = (u['phone_number'] ?? '').toString().trim();
    final joinedStr = _formatDateTime(u['created_at']);
    final suspensionCount = (u['suspension_count'] as int?) ?? 0;
    final List<Map<String, dynamic>> history = List<Map<String, dynamic>>.from(
      (u['suspension_history'] as List?) ?? const [],
    );

    String roleLabel = 'Customer';
    Color roleBg = Colors.green.shade50;
    Color roleText = primaryGreen;
    if (isMerchant) {
      roleLabel = 'F&B Merchant';
      roleBg = Colors.orange.shade50;
      roleText = Colors.orange.shade800;
    } else if (isAdmin) {
      roleLabel = 'Administrator';
      roleBg = Colors.purple.shade50;
      roleText = Colors.purple.shade700;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.72,
          minChildSize: 0.5,
          maxChildSize: 0.92,
          builder: (ctx, scrollCtrl) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
              child: ListView(
                controller: scrollCtrl,
                children: [
                  // Top Drag Handle
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Header: Avatar + Name + Badges
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: isSuspended
                              ? Colors.red.shade50
                              : Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSuspended
                                ? Colors.red.shade200
                                : Colors.grey.shade300,
                          ),
                        ),
                        child: Icon(
                          isSuspended
                              ? Icons.block_rounded
                              : isAdmin
                                  ? Icons.shield_outlined
                                  : isMerchant
                                      ? Icons.storefront_outlined
                                      : Icons.person_outline,
                          size: 28,
                          color: isSuspended
                              ? Colors.red.shade700
                              : primaryGreen,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              fullName,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF111111),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: roleBg,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    roleLabel,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: roleText,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSuspended
                                        ? Colors.red.shade50
                                        : Colors.green.shade50,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    isSuspended ? 'Suspended' : 'Active Account',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: isSuspended
                                          ? Colors.red.shade700
                                          : primaryGreen,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.grey),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Divider(height: 1),
                  const SizedBox(height: 16),

                  // Section 1: Account & Profile Details
                  const Text(
                    'Account Information',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF111111),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF9F9F9),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      children: [
                        _buildDetailRow(
                          icon: Icons.calendar_today_outlined,
                          label: 'First Joined',
                          value: joinedStr,
                        ),
                        const Divider(height: 18),
                        _buildDetailRow(
                          icon: Icons.email_outlined,
                          label: 'Email',
                          value: email,
                          onCopy: () {
                            Clipboard.setData(ClipboardData(text: email));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Email copied to clipboard'),
                                duration: Duration(seconds: 1),
                              ),
                            );
                          },
                        ),
                        const Divider(height: 18),
                        _buildDetailRow(
                          icon: Icons.phone_outlined,
                          label: 'Phone',
                          value: phone.isNotEmpty ? phone : 'Not provided',
                        ),
                        const Divider(height: 18),
                        _buildDetailRow(
                          icon: Icons.location_on_outlined,
                          label: isMerchant ? 'Store / Location' : 'Campus Hub',
                          value: (u['location'] ?? 'UTeM Kampus Induk').toString(),
                        ),
                        if (isMerchant) ...[
                          const Divider(height: 18),
                          _buildDetailRow(
                            icon: Icons.verified_outlined,
                            label: 'Merchant Approval',
                            value: (u['approval_status'] ?? 'pending')
                                .toString()
                                .toUpperCase(),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Section 2: Suspension Record & Reasons
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Suspension History',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF111111),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: suspensionCount > 0
                              ? Colors.red.shade50
                              : Colors.green.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: suspensionCount > 0
                                ? Colors.red.shade200
                                : Colors.green.shade200,
                          ),
                        ),
                        child: Text(
                          'Suspended $suspensionCount ${suspensionCount == 1 ? 'time' : 'times'}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: suspensionCount > 0
                                ? Colors.red.shade700
                                : primaryGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  if (history.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.green.shade200),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.check_circle_outline,
                            color: primaryGreen,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Clean record — this user has never been suspended.',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade800,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...history.map((item) {
                      final reason =
                          (item['reason'] ?? 'Policy violation').toString();
                      final suspendedAt = _formatDateTime(item['suspended_at']);
                      final liftedAtRaw = item['lifted_at'];
                      final isCurrentlyActive = liftedAtRaw == null;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isCurrentlyActive
                              ? Colors.red.shade50.withValues(alpha: 0.4)
                              : const Color(0xFFF9F9F9),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isCurrentlyActive
                                ? Colors.red.shade200
                                : Colors.grey.shade300,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    'Reason: $reason',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF111111),
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isCurrentlyActive
                                        ? Colors.red.shade100
                                        : Colors.green.shade50,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    isCurrentlyActive ? 'Active' : 'Lifted',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: isCurrentlyActive
                                          ? Colors.red.shade800
                                          : primaryGreen,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Suspended on: $suspendedAt',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            if (!isCurrentlyActive) ...[
                              const SizedBox(height: 2),
                              Text(
                                'Unsuspended on: ${_formatDateTime(liftedAtRaw)}',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: primaryGreen,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    }),

                  // Action Button inside Details Sheet for non-admin accounts
                  if (!isAdmin) ...[
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: isSuspended
                          ? ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: primaryGreen,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              onPressed: () {
                                Navigator.pop(ctx);
                                _toggleSuspendUser(u, false);
                              },
                              icon: const Icon(
                                Icons.lock_open_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                              label: const Text(
                                'Unsuspend Account',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            )
                          : OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(color: Colors.red.shade400),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              onPressed: () {
                                Navigator.pop(ctx);
                                _toggleSuspendUser(u, true);
                              },
                              icon: Icon(
                                Icons.block_rounded,
                                color: Colors.red.shade700,
                                size: 18,
                              ),
                              label: Text(
                                'Suspend Account',
                                style: TextStyle(
                                  color: Colors.red.shade700,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildDetailRow({
    required IconData icon,
    required String label,
    required String value,
    VoidCallback? onCopy,
  }) {
    return Row(
      children: [
        Icon(icon, size: 18, color: Colors.grey.shade600),
        const SizedBox(width: 10),
        Text(
          '$label:',
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey.shade600,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Color(0xFF111111),
            ),
          ),
        ),
        if (onCopy != null) ...[
          const SizedBox(width: 6),
          InkWell(
            onTap: onCopy,
            child: Icon(
              Icons.copy_rounded,
              size: 15,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    const primaryGreen = Color(0xFF1B5E37);

    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Page Header with Sign Out Button
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text(
                          'User Accounts Management',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF111111),
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'RBAC user profiles across UTeM students or staffs, food providers, and administrators.',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.logout, color: Colors.grey),
                    tooltip: 'Sign Out',
                    onPressed: () => RoleService.signOut(context),
                  ),
                ],
              ),
            ),

            // Search Bar (Search by name or email)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                controller: _searchController,
                onChanged: (val) => setState(() => _searchQuery = val),
                style: const TextStyle(fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Search user by name or email...',
                  hintStyle: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade500,
                  ),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: Colors.grey.shade600,
                    size: 20,
                  ),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: Icon(
                            Icons.close_rounded,
                            color: Colors.grey.shade600,
                            size: 18,
                          ),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(
                      color: primaryGreen,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Role Filter Chips (All / Customer / Merchant / Admin)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildRoleChip('All', 'All Roles', primaryGreen),
                    const SizedBox(width: 8),
                    _buildRoleChip('Customer', 'Customer', primaryGreen),
                    const SizedBox(width: 8),
                    _buildRoleChip('Merchant', 'Merchant', primaryGreen),
                    const SizedBox(width: 8),
                    _buildRoleChip('Admin', 'Admin', primaryGreen),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Status Filter Segmented Bar (All / Active / Suspended)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    _buildFilterTab('All'),
                    _buildFilterTab('Active'),
                    _buildFilterTab(
                      'Suspended',
                      badgeCount: _suspendedCount,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // User Accounts List
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: primaryGreen),
                    )
                  : RefreshIndicator(
                      color: primaryGreen,
                      onRefresh: _loadUsers,
                      child: _filteredUsers.isEmpty
                          ? ListView(
                              children: [
                                SizedBox(
                                  height:
                                      MediaQuery.of(context).size.height * 0.35,
                                  child: Center(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.person_search_outlined,
                                          size: 54,
                                          color: Colors.grey.shade400,
                                        ),
                                        const SizedBox(height: 12),
                                        Text(
                                          'No matching user accounts found',
                                          style: TextStyle(
                                            color: Colors.grey.shade600,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                              itemCount: _filteredUsers.length,
                              itemBuilder: (context, index) {
                                return _buildUserCard(
                                  _filteredUsers[index],
                                  primaryGreen,
                                );
                              },
                            ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRoleChip(String value, String label, Color primaryGreen) {
    final isSelected = _selectedRole == value;

    return GestureDetector(
      onTap: () => setState(() => _selectedRole = value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? primaryGreen : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? primaryGreen : Colors.grey.shade300,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            color: isSelected ? Colors.white : Colors.grey.shade700,
          ),
        ),
      ),
    );
  }

  Widget _buildFilterTab(String label, {int badgeCount = 0}) {
    final isSelected = _selectedFilter == label;

    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedFilter = label),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : [],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected ? Colors.black87 : Colors.grey.shade600,
                ),
              ),
              if (badgeCount > 0) ...[
                const SizedBox(width: 4),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: Colors.red.shade700,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$badgeCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUserCard(Map<String, dynamic> u, Color primaryGreen) {
    final role = (u['role'] ?? 'customer').toString().toLowerCase();
    final isAdmin = role == 'administrator' || role == 'admin';
    final isMerchant = role == 'merchant';
    final isSuspended = u['is_suspended'] == true;
    final suspensionCount = (u['suspension_count'] as int?) ?? 0;
    final userId = u['user_id']?.toString() ?? '';
    final isProcessing = _processingIds.contains(userId);

    Color badgeBg = Colors.green.shade50;
    Color badgeText = primaryGreen;
    Color badgeBorder = Colors.green.shade200;
    String badgeLabel = 'Customer';
    IconData icon = Icons.person_outline;

    if (isMerchant) {
      badgeBg = Colors.orange.shade50;
      badgeText = Colors.orange.shade800;
      badgeBorder = Colors.orange.shade200;
      badgeLabel = 'Merchant';
      icon = Icons.person_outline;
    } else if (isAdmin) {
      badgeBg = Colors.purple.shade50;
      badgeText = Colors.purple.shade700;
      badgeBorder = Colors.purple.shade200;
      badgeLabel = 'Admin';
      icon = Icons.shield_outlined;
    }

    return GestureDetector(
      onTap: () => _showUserDetailsSheet(u, primaryGreen),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSuspended
              ? Colors.red.shade50.withValues(alpha: 0.35)
              : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSuspended ? Colors.red.shade200 : Colors.grey.shade300,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Left Avatar Box
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: isSuspended
                        ? Colors.red.shade50
                        : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isSuspended
                          ? Colors.red.shade200
                          : Colors.grey.shade300,
                    ),
                  ),
                  child: Icon(
                    isSuspended ? Icons.block_rounded : icon,
                    color: isSuspended
                        ? Colors.red.shade700
                        : Colors.grey.shade700,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),

                // User Info Column
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Name + Role Badge + Suspended Badge
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              u['full_name'] ?? 'User Name',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: isSuspended
                                    ? Colors.grey.shade700
                                    : const Color(0xFF111111),
                                decoration: isSuspended
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (isSuspended) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.red.shade50,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: Colors.red.shade300),
                              ),
                              child: Text(
                                'Suspended',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.red.shade700,
                                ),
                              ),
                            ),
                          ] else if (suspensionCount > 0) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.orange.shade50,
                                borderRadius: BorderRadius.circular(6),
                                border:
                                    Border.all(color: Colors.orange.shade300),
                              ),
                              child: Text(
                                '${suspensionCount}x Suspended',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.orange.shade800,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: badgeBg,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: badgeBorder),
                            ),
                            child: Text(
                              badgeLabel,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: badgeText,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),

                      // Email & Location Row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            flex: 5,
                            child: Text(
                              u['email'] ?? '',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            flex: 5,
                            child: Text(
                              u['location'] ?? '',
                              textAlign: TextAlign.end,
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // Suspend / Unsuspend Action Button for non-admin accounts
            if (!isAdmin) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 36,
                child: isProcessing
                    ? const Center(
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFF1B5E37),
                          ),
                        ),
                      )
                    : isSuspended
                        ? ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primaryGreen,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: () => _toggleSuspendUser(u, false),
                            icon: const Icon(
                              Icons.lock_open_rounded,
                              size: 15,
                              color: Colors.white,
                            ),
                            label: const Text(
                              'Unsuspend Account',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          )
                        : OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: Colors.red.shade300),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: () => _toggleSuspendUser(u, true),
                            icon: Icon(
                              Icons.block_rounded,
                              size: 15,
                              color: Colors.red.shade700,
                            ),
                            label: Text(
                              'Suspend Account',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Colors.red.shade700,
                              ),
                            ),
                          ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
