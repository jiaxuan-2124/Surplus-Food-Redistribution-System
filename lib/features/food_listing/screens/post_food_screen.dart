import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/food_listing.dart';
import '../services/listing_service.dart';

class PostFoodScreen extends StatefulWidget {
  final FoodListing? existing; // null = new post, not null = edit
  const PostFoodScreen({super.key, this.existing});

  @override
  State<PostFoodScreen> createState() => _PostFoodScreenState();
}

class _PostFoodScreenState extends State<PostFoodScreen> {
  static const _green = Color(0xFF1B5E3B);
  static const _accent = Color(0xFF059669);
  static const _fieldBg = Color(0xFFF3F4F6);
  static const _categories = [
    'Cooked Meals & Rice',
    'Bakery & Pastry',
    'Snacks & Bites',
  ];
  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];

  final _formKey = GlobalKey<FormState>();
  final _service = ListingService();
  final _picker = ImagePicker();

  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _origCtrl = TextEditingController(text: '0.00');
  final _priceCtrl = TextEditingController(text: '0.00');
  final _qtyCtrl = TextEditingController(text: '5');
  final _counterCtrl = TextEditingController();

  String _category = _categories.first;
  bool _donation = false;
  DateTime _date = DateTime.now();
  TimeOfDay? _start;
  TimeOfDay? _end;
  bool _saving = false;
  bool _showStartHint = false;

  // ---- photo (one per listing) ----
  Uint8List? _newBytes; // freshly picked, not uploaded yet
  String _newName = 'photo.jpg';
  String? _existingImageUrl; // already saved on this listing
  bool _removeImage = false; // merchant tapped "Remove"

  bool get _isEdit => widget.existing != null;
  bool get _startLocked => _isEdit && !widget.existing!.isExpired;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _nameCtrl.text = e.foodName;
      _descCtrl.text = e.description ?? '';
      _origCtrl.text = (e.originalPrice ?? e.price).toStringAsFixed(2);
      _priceCtrl.text = e.price.toStringAsFixed(2);
      _qtyCtrl.text = e.quantityAvailable.toString();
      _category = e.category;
      _donation = e.donation;
      _counterCtrl.text = e.pickupLocation ?? '';
      _existingImageUrl = e.imageUrl;
      if (e.isExpired) {
        // Expired listing: merchant must choose new future times
        _date = DateTime.now();
        _start = null;
        _end = null;
      } else {
        _date = DateTime(e.pickupStart.year, e.pickupStart.month, e.pickupStart.day);
        _start = TimeOfDay.fromDateTime(e.pickupStart);
        _end = TimeOfDay.fromDateTime(e.pickupEnd);
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _origCtrl.dispose();
    _priceCtrl.dispose();
    _qtyCtrl.dispose();
    _counterCtrl.dispose();
    super.dispose();
  }

  // ---------- helpers ----------
  DateTime _at(TimeOfDay t) =>
      DateTime(_date.year, _date.month, _date.day, t.hour, t.minute);

  String _dateLabel() {
    final n = DateTime.now();
    final isToday = _date.year == n.year && _date.month == n.month && _date.day == n.day;
    final base = '${_date.day} ${_months[_date.month - 1]} ${_date.year}';
    return isToday ? 'Today, $base' : base;
  }

  Future<void> _pickDate() async {
    if (_startLocked) return;
    final today = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isBefore(DateTime(today.year, today.month, today.day))
          ? today
          : _date,
      firstDate: DateTime(today.year, today.month, today.day),
      lastDate: today.add(const Duration(days: 30)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  /// Next half hour (17:13 -> 17:30, 17:35 -> 18:00) so the picker opens on a tidy time.
  TimeOfDay _tidyNow() {
    final n = DateTime.now();
    final add = n.minute == 0 ? 0 : (n.minute <= 30 ? 30 - n.minute : 60 - n.minute);
    final r = DateTime(n.year, n.month, n.day, n.hour, n.minute).add(Duration(minutes: add));
    return TimeOfDay(hour: r.hour, minute: r.minute);
  }

  TimeOfDay _defaultFor(bool isStart) {
    if (isStart) return _tidyNow();
    // Deadline: one hour after the chosen start (or a tidy time if no start yet)
    if (_start != null) {
      return TimeOfDay(hour: (_start!.hour + 1) % 24, minute: _start!.minute);
    }
    return _tidyNow();
  }

  Future<void> _pickTime(bool isStart) async {
    if (isStart && _startLocked) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Pickup start time cannot be changed after the listing is published.')));
      return;
    }
    if (isStart) setState(() => _showStartHint = true);
    final picked = await showTimePicker(
      context: context,
      initialTime: (isStart ? _start : _end) ?? _defaultFor(isStart),
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          _start = picked;
          _showStartHint = false;
        } else {
          _end = picked;
        }
      });
    }
  }

  String? _validateTimes() {
    if (_start == null || _end == null) {
      return 'Please set pickup start time and pickup end time';
    }
    final s = _at(_start!), e = _at(_end!);
    if (!e.isAfter(s)) return 'Pickup end time must be after pickup start time';
    if (!e.isAfter(DateTime.now())) return 'Pickup end time must be in the future';
    return null;
  }

  String? _discountHint() {
    final o = double.tryParse(_origCtrl.text);
    final p = double.tryParse(_priceCtrl.text);
    if (o == null || p == null || o <= 0 || p >= o) return null;
    return '${(((o - p) / o) * 100).round()}% off';
  }

  InputDecoration _dec({String? hint, String? helper, int? errorMaxLines}) =>
      InputDecoration(
        hintText: hint,
        errorMaxLines: errorMaxLines,
        helperText: helper,
        helperStyle: const TextStyle(color: _accent, fontWeight: FontWeight.w600),
        filled: true,
        fillColor: _fieldBg,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      );

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
  );

  Widget _pickerField(String text, IconData icon, VoidCallback onTap, {bool empty = false}) =>
      InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration:
          BoxDecoration(color: _fieldBg, borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            Expanded(
              child: Text(text,
                  style: TextStyle(color: empty ? Colors.black38 : Colors.black87)),
            ),
            Icon(icon, size: 18, color: Colors.black54),
          ]),
        ),
      );

  // ---------- photo ----------
  Future<void> _chooseImageSource() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Take a photo'),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Choose from gallery'),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
        ]),
      ),
    );
    if (source != null) await _pickImage(source);
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      // Resize + compress so each photo is ~100-300 KB instead of several MB.
      // This keeps the free storage quota lasting for hundreds of listings.
      final x = await _picker.pickImage(
        source: source,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 75,
      );
      if (x == null) return;
      final bytes = await x.readAsBytes();
      if (bytes.length > ListingService.maxImageBytes) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Photo is too large (max 5 MB).')));
        return;
      }
      setState(() {
        _newBytes = bytes;
        _newName = x.name;
        _removeImage = false;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not pick photo: $e')));
    }
  }

  Widget _imagePlaceholder() => Container(
    color: _fieldBg,
    alignment: Alignment.center,
    child: const Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.add_a_photo_outlined, size: 32, color: Colors.black45),
        SizedBox(height: 6),
        Text('Tap to add a photo', style: TextStyle(color: Colors.black45)),
      ],
    ),
  );

  Widget _imageSection() {
    final hasNew = _newBytes != null;
    final hasOld =
        !_removeImage && _existingImageUrl != null && _existingImageUrl!.isNotEmpty;

    final Widget preview;
    if (hasNew) {
      preview = Image.memory(_newBytes!, fit: BoxFit.cover);
    } else if (hasOld) {
      preview = Image.network(_existingImageUrl!,
          fit: BoxFit.cover, errorBuilder: (_, __, ___) => _imagePlaceholder());
    } else {
      preview = _imagePlaceholder();
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _label('Food Photo (max 5 MB)'),
      GestureDetector(
        onTap: _saving ? null : _chooseImageSource,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(height: 180, width: double.infinity, child: preview),
        ),
      ),
      if (hasNew || hasOld)
        TextButton.icon(
          onPressed: _saving ? null : _chooseImageSource,
          icon: const Icon(Icons.swap_horiz, size: 18),
          label: const Text('Change photo'),
        ),
    ]);
  }

  // ---------- submit ----------
  Future<void> _showPortionLimitDialog() => showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Error'),
      content: Text(
        '${FoodListing.portionLimitMessage}\n\n'
            'If you wish to publish more than ${FoodListing.maxPortions} portions, '
            'please publish another listing.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('OK'),
        ),
      ],
    ),
  );

  Future<void> _submit() async {
    // Too many portions: show the popup instead of publishing
    final qty = int.tryParse(_qtyCtrl.text);
    if (qty != null && qty > FoodListing.maxPortions) {
      _formKey.currentState!.validate(); // also shows the red hint
      await _showPortionLimitDialog();
      return;
    }

    if (!_formKey.currentState!.validate()) return;

    // Photo is required: either a newly picked one or the saved one.
    final hasPhoto = _newBytes != null ||
        (!_removeImage &&
            _existingImageUrl != null &&
            _existingImageUrl!.isNotEmpty);
    if (!hasPhoto) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please add a photo of the food')));
      return;
    }

    final timeError = _validateTimes();
    if (timeError != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(timeError)));
      return;
    }

    setState(() => _saving = true);
    String? uploadedUrl; // so we can clean up if saving the row fails
    try {
      // 1. Upload the new photo (if any)
      String? imageUrl = _removeImage ? null : _existingImageUrl;
      if (_newBytes != null) {
        uploadedUrl = await _service.uploadImage(_newBytes!, _newName);
        imageUrl = uploadedUrl;
      }

      final uid = Supabase.instance.client.auth.currentUser!.id;
      final listing = FoodListing(
        merchantId: uid,
        foodName: _nameCtrl.text.trim(),
        category: _category,
        description: _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
        imageUrl: imageUrl,
        originalPrice: double.parse(_origCtrl.text),
        price: _donation ? 0 : double.parse(_priceCtrl.text),
        quantityAvailable: int.parse(_qtyCtrl.text),
        donation: _donation,
        pickupStart: _startLocked ? widget.existing!.pickupStart : _at(_start!),
        pickupEnd: _at(_end!),
        pickupLocation: _counterCtrl.text.trim(),
      );

      // 2. Save the listing row
      if (_isEdit) {
        await _service.updateListing(widget.existing!.listingId, listing);
      } else {
        await _service.createListing(listing);
      }

      // 3. Remove the old photo so each listing only ever keeps one file
      if (_isEdit && (_newBytes != null || _removeImage)) {
        await _service.deleteImage(widget.existing!.imageUrl);
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_isEdit ? 'Listing updated' : 'Listing published!'),
      ));
      Navigator.pop(context, true);
    } catch (e) {
      await _service.deleteImage(uploadedUrl); // don't leave an orphan file
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Could not save. Is your merchant account approved?\n$e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ---------- UI ----------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Text(_isEdit ? 'Edit Listing' : 'Post Surplus Food Listing',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            children: [
              _imageSection(),
              const SizedBox(height: 16),

              _label('Food Item Name *'),
              TextFormField(
                controller: _nameCtrl,
                decoration: _dec(hint: 'e.g. Nasi Goreng Kampung & Telur Mata'),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 16),

              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  flex: 3,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _label('Category'),
                    DropdownButtonFormField<String>(
                      value: _category,
                      isExpanded: true,
                      decoration: _dec(),
                      items: _categories
                          .map((c) => DropdownMenuItem(
                          value: c, child: Text(c, overflow: TextOverflow.ellipsis)))
                          .toList(),
                      onChanged: (v) => setState(() => _category = v ?? _category),
                    ),
                  ]),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _label('Portions Available'),
                    TextFormField(
                      controller: _qtyCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ],
                      // show the red hint while the merchant is typing
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      decoration: _dec(errorMaxLines: 4),
                      validator: (v) {
                        final q = int.tryParse(v ?? '');
                        if (q == null || q < FoodListing.minPortions ||
                            q > FoodListing.maxPortions) {
                          return FoodListing.portionLimitMessage;
                        }
                        return null;
                      },
                    ),
                  ]),
                ),
              ]),
              const SizedBox(height: 16),

              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F7EF),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFA7E3C5)),
                ),
                child: CheckboxListTile(
                  value: _donation,
                  activeColor: _green,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text('Mark as RM 0.00 Free Donation (Student / B40 Aid)',
                      style: TextStyle(fontWeight: FontWeight.w700, color: _green)),
                  onChanged: (v) => setState(() {
                    _donation = v ?? false;
                    if (_donation) _priceCtrl.text = '0.00';
                  }),
                ),
              ),
              const SizedBox(height: 16),

              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _label('Original Price (RM)'),
                    TextFormField(
                      controller: _origCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [_MoneyInputFormatter()],
                      decoration: _dec(hint: '8.00'),
                      onChanged: (_) => setState(() {}),
                      validator: (v) {
                        final p = double.tryParse(v ?? '');
                        if (p == null || p <= 0) return 'Enter price';
                        return null;
                      },
                    ),
                  ]),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _label('Clearance Price (50-70% off)'),
                    TextFormField(
                      controller: _priceCtrl,
                      enabled: !_donation,
                      keyboardType: TextInputType.number,
                      inputFormatters: [_MoneyInputFormatter()],
                      decoration: _dec(hint: '3.00', helper: _discountHint()),
                      onChanged: (_) => setState(() {}),
                      validator: (v) {
                        if (_donation) return null;
                        final p = double.tryParse(v ?? '');
                        final o = double.tryParse(_origCtrl.text);
                        if (p == null || p < 0) return 'Enter price';
                        if (p == 0) return 'Enter price or tick Free Donation';
                        if (o != null && p >= o) return 'Must be below original';
                        return null;
                      },
                    ),
                  ]),
                ),
              ]),
              const SizedBox(height: 16),

              _label('Pickup Date'),
              _pickerField(_dateLabel(), Icons.calendar_today_outlined, _pickDate),
              const SizedBox(height: 16),

              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _label('Pickup Start Time'),
                    _pickerField(_start?.format(context) ?? 'Select time',
                        _startLocked ? Icons.lock_outline : Icons.access_time,
                            () => _pickTime(true),
                        empty: _start == null),
                  ]),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _label('Pickup End Time'),
                    _pickerField(_end?.format(context) ?? 'Select time',
                        Icons.access_time, () => _pickTime(false),
                        empty: _end == null),
                  ]),
                ),
              ]),
              if (_showStartHint) ...[
                const SizedBox(height: 8),
                const Text(
                  'Once published, the pickup start time cannot be changed.',
                  style: TextStyle(
                      color: Colors.red,
                      fontSize: 12,
                      fontWeight: FontWeight.w600),
                ),
              ],
              const SizedBox(height: 16),

              _label('Pickup Counter *'),
              TextFormField(
                controller: _counterCtrl,
                inputFormatters: [LengthLimitingTextInputFormatter(80)],
                decoration: _dec(hint: 'e.g. FTMK, Ground Floor, Counter 2'),
                validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 16),

              _label('Description & Dietary Notes'),
              TextFormField(
                controller: _descCtrl,
                maxLines: 3,
                decoration: _dec(
                    hint: 'e.g. Hot wok-fried yellow noodles, fresh tofu and greens. '
                        'Packaged in paper container.'),
              ),
              const SizedBox(height: 24),

              SizedBox(
                height: 50,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: _accent,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: _saving ? null : _submit,
                  child: _saving
                      ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                      : Text(_isEdit ? 'Save Changes' : 'Publish Surplus Listing',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MoneyInputFormatter extends TextInputFormatter {
  static const _maxDigits = 7;

  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.replaceFirst(RegExp(r'^0+'), '').length > _maxDigits) {
      return oldValue; // too large, ignore this keystroke
    }
    final cents = digits.isEmpty ? 0 : int.parse(digits);
    final text =
        '${cents ~/ 100}.${(cents % 100).toString().padLeft(2, '0')}';
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}