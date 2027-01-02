import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/admin_service.dart';
import '../services/halal_cert_service.dart';

class AdminHalalRequestsScreen extends StatefulWidget {
  const AdminHalalRequestsScreen({super.key});

  @override
  State<AdminHalalRequestsScreen> createState() =>
      _AdminHalalRequestsScreenState();
}

class _AdminHalalRequestsScreenState extends State<AdminHalalRequestsScreen> {
  List<Map<String, dynamic>> _rows = [];
  bool _isLoading = true;
  String? _error;
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final data = await HalalCertService.listRequests();
      if (!mounted) return;
      setState(() {
        _rows = data;
        _error = null;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load the requests. Pull down to try again.';
        _isLoading = false;
      });
    }
  }

  void _toast(String message, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: error ? Colors.red : const Color(0xFF1B5E37),
        ),
      );
  }

  Future<void> _view(String path) async {
    final url = await AdminService.getCertificateUrl(path);
    var opened = false;
    if (url != null) {
      try {
        opened = await launchUrl(
          Uri.parse(url),
          mode: LaunchMode.externalApplication,
        );
      } catch (_) {}
    }
    if (!opened && mounted) {
      _toast('Could not open the file. Please try again.', error: true);
    }
  }

  Future<void> _approve(Map<String, dynamic> row) async {
    final id = row['merchant_user_id'] as String;
    setState(() => _busy.add(id));
    try {
      await HalalCertService.review(id, approve: true);
      _toast('Halal certificate approved');
      await _load();
    } catch (e) {
      _toast('Could not approve. Please try again.', error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  Future<void> _reject(Map<String, dynamic> row) async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reject halal certificate'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Reason (optional)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Reject', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    controller.dispose();
    if (reason == null) return;

    final id = row['merchant_user_id'] as String;
    setState(() => _busy.add(id));
    try {
      await HalalCertService.review(id, approve: false, note: reason);
      _toast('Halal certificate rejected');
      await _load();
    } catch (e) {
      _toast('Could not reject. Please try again.', error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  String _date(dynamic value) {
    final d = DateTime.tryParse((value ?? '').toString())?.toLocal();
    if (d == null) return '';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF1B5E37);

    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        iconTheme: const IconThemeData(color: primaryColor),
        title: const Text(
          'Halal certificate requests',
          style: TextStyle(
            color: Color(0xFF111111),
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator(color: primaryColor))
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Text(
                    'Merchants who uploaded a JAKIM halal certificate after sign up. Open the file, then approve or reject.',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  const SizedBox(height: 12),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.red),
                      ),
                    )
                  else if (_rows.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Column(
                        children: [
                          Icon(Icons.verified_outlined,
                              size: 40, color: Colors.grey),
                          SizedBox(height: 8),
                          Text(
                            'No pending requests',
                            style: TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                    )
                  else
                    ..._rows.map((r) {
                      final id = r['merchant_user_id'] as String;
                      final name = (r['business_name'] ?? 'Merchant').toString();
                      final owner = (r['owner_name'] ?? '').toString();
                      final path = (r['halal_cert_path'] ?? '').toString();
                      final busy = _busy.contains(id);
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                            if (owner.isNotEmpty)
                              Text(
                                'PIC: $owner',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey,
                                ),
                              ),
                            const SizedBox(height: 4),
                            Text(
                              'Sent ${_date(r['submitted_at'])}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.black54,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                OutlinedButton.icon(
                                  onPressed: path.isEmpty ? null : () => _view(path),
                                  icon: const Icon(Icons.picture_as_pdf_outlined,
                                      size: 16),
                                  label: const Text('View PDF'),
                                ),
                                const Spacer(),
                                if (busy)
                                  const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: primaryColor,
                                    ),
                                  )
                                else ...[
                                  TextButton(
                                    onPressed: () => _reject(r),
                                    child: const Text(
                                      'Reject',
                                      style: TextStyle(color: Colors.red),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: primaryColor,
                                    ),
                                    onPressed: () => _approve(r),
                                    child: const Text(
                                      'Approve',
                                      style: TextStyle(color: Colors.white),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
      ),
    );
  }
}