import 'package:flutter/material.dart';
import '../services/admin_service.dart';
import '../services/role_service.dart';

class AdminAccountsScreen extends StatefulWidget {
  const AdminAccountsScreen({super.key});

  @override
  State<AdminAccountsScreen> createState() => _AdminAccountsScreenState();
}

class _AdminAccountsScreenState extends State<AdminAccountsScreen> {
  String _selectedFilter = 'All'; // 'All', 'Active', 'Suspended'
  List<Map<String, dynamic>> _users = [];
  bool _isLoading = true;
  final Set<String> _processingIds = {};

  @override
  void initState() {
    super.initState();
    _loadUsers();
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
    if (_selectedFilter == 'Active') {
      return _users.where((u) => u['is_suspended'] != true).toList();
    } else if (_selectedFilter == 'Suspended') {
      return _users.where((u) => u['is_suspended'] == true).toList();
    }
    return _users;
  }

  Future<void> _toggleSuspendUser(Map<String, dynamic> u, bool suspend) async {
    final userId = u['user_id']?.toString() ?? '';
    final fullName = (u['full_name'] ?? 'this user').toString();
    if (userId.isEmpty) return;

    if (suspend) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          title: const Text(
            'Suspend Account?',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          content: Text(
            'Are you sure you want to suspend $fullName? They will not be able to sign in until you unsuspend their account.',
            style: const TextStyle(fontSize: 13, height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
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
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text(
                'Suspend',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    setState(() => _processingIds.add(userId));
    final ok = await AdminService.setUserSuspended(
      userId: userId,
      suspend: suspend,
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
      _loadUsers();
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
            const SizedBox(height: 8),

            // Filter Segmented Bar (All / Active / Suspended)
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
                                      MediaQuery.of(context).size.height * 0.4,
                                  child: Center(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.group_outlined,
                                          size: 54,
                                          color: Colors.grey.shade400,
                                        ),
                                        const SizedBox(height: 12),
                                        Text(
                                          'No ${_selectedFilter.toLowerCase()} user profiles found',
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

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isSuspended ? Colors.red.shade50.withValues(alpha: 0.35) : Colors.white,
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
    );
  }
}
