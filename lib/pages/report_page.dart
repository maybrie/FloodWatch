import 'dart:convert';
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../auth_service.dart';
import 'app_palette.dart';
import 'report_models.dart';

String formatReadableDateTime(DateTime dateTime) {
  // Force UTC normalization first, then convert to PHT (UTC+8).
  // For non-UTC values, re-interpret wall time as UTC to avoid device-timezone drift.
  final DateTime utc = dateTime.isUtc
      ? dateTime
      : DateTime.utc(
          dateTime.year,
          dateTime.month,
          dateTime.day,
          dateTime.hour,
          dateTime.minute,
          dateTime.second,
          dateTime.millisecond,
          dateTime.microsecond,
        );
  final DateTime pht = utc.add(const Duration(hours: 8));

  const List<String> months = <String>[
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

  final int hour12 = pht.hour % 12 == 0 ? 12 : pht.hour % 12;
  final String minute = pht.minute.toString().padLeft(2, '0');
  final String period = pht.hour >= 12 ? 'PM' : 'AM';
  final String date = '${months[pht.month - 1]} ${pht.day}, ${pht.year}';

  return 'Date: $date  Time: $hour12:$minute $period';
}

class ReportPage extends StatefulWidget {
  const ReportPage({super.key});

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();

  String? _username;
  String _selectedLevel = FloodLevels.green.value;
  String? _selectedImageBase64;
  String? _editingId;
  bool _isLoading = true;
  List<ReportEntry> _myReports = <ReportEntry>[];
  List<ReportEntry> _liveFeedReports = <ReportEntry>[];
  Timer? _feedRefreshTimer;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  @override
  void dispose() {
    _feedRefreshTimer?.cancel();
    _nameController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _initialize() async {
    final String? session = await AuthService().getCurrentSession();
    if (!mounted) {
      return;
    }
    _username = session;
    await _loadReports();
    _startLiveFeedRefresh();
  }

  Future<void> _loadReports() async {
    final String username = _username ?? '';
    final List<ReportEntry> reports = _uniqueById(await ReportRepository.loadForUser(username));
    final List<ReportEntry> allReports = _uniqueById(await ReportRepository.loadAll());
    final List<ReportEntry> feedReports = allReports
        .where((ReportEntry entry) => entry.username != username)
        .toList();
    reports.sort((ReportEntry a, ReportEntry b) => b.createdAt.compareTo(a.createdAt));
    feedReports.sort((ReportEntry a, ReportEntry b) => b.createdAt.compareTo(a.createdAt));

    if (!mounted) {
      return;
    }

    setState(() {
      _myReports = reports;
      _liveFeedReports = feedReports.take(20).toList();
      _isLoading = false;
    });
  }

  List<ReportEntry> _uniqueById(List<ReportEntry> entries) {
    final Map<String, ReportEntry> deduped = <String, ReportEntry>{};
    for (final ReportEntry entry in entries) {
      deduped[entry.id] = entry;
    }
    return deduped.values.toList();
  }

  void _startLiveFeedRefresh() {
    _feedRefreshTimer?.cancel();
    _feedRefreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _loadReports();
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final String username = _username ?? '';
    if (username.isEmpty) {
      return;
    }

    final ReportEntry report = ReportEntry(
      id: _editingId ?? DateTime.now().microsecondsSinceEpoch.toString(),
      username: username,
      name: _nameController.text.trim(),
      address: _addressController.text.trim(),
      level: FloodLevels.byValue(_selectedLevel).value,
      imageBase64: _selectedImageBase64,
      createdAt: DateTime.now().toUtc(),
    );

    await ReportRepository.upsert(report);
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_editingId == null ? 'Report submitted.' : 'Report updated.'),
      ),
    );

    setState(() {
      _editingId = null;
      _selectedLevel = FloodLevels.green.value;
      _selectedImageBase64 = null;
      _nameController.clear();
      _addressController.clear();
    });

    await _loadReports();
  }

  Future<void> _pickImage() async {
    try {
      final XFile? selected = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (!mounted) {
        return;
      }
      if (selected == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No image selected.')),
        );
        return;
      }

      final Uint8List imageBytes = await selected.readAsBytes();
      if (imageBytes.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Selected image is empty. Try another file.')),
        );
        return;
      }

      setState(() => _selectedImageBase64 = base64Encode(imageBytes));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Image selected successfully.')),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to pick image: $error')),
      );
    }
  }

  Uint8List? _decodeImage(String? encodedImage) {
    if (encodedImage == null || encodedImage.trim().isEmpty) {
      return null;
    }
    try {
      return base64Decode(encodedImage);
    } catch (_) {
      return null;
    }
  }

  Future<void> _previewImage(BuildContext context, String encodedImage) async {
    final Uint8List? imageBytes = _decodeImage(encodedImage);
    if (imageBytes == null || imageBytes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Image unavailable.')),
      );
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: InteractiveViewer(
              minScale: 0.8,
              maxScale: 3,
              child: Image.memory(
                imageBytes,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) {
                  return Container(
                    color: AppPalette.navySoft,
                    padding: const EdgeInsets.all(16),
                    child: const Text(
                      'Image unavailable',
                      style: TextStyle(color: Colors.white),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.navy,
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator(color: AppPalette.teal))
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Submit Flood Report',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildFormCard(),
                    const SizedBox(height: 16),
                    const Text(
                      'My Recent Reports',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (_myReports.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppPalette.navySoft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          'No reports yet. Submit your first report above.',
                          style: TextStyle(color: AppPalette.slate.withValues(alpha: 0.9)),
                        ),
                      ),
                    ..._myReports.map(_ReportListCard.new),
                    const SizedBox(height: 16),
                    const Text(
                      'Live Community Feed',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'Auto-refresh every 8 seconds',
                      style: TextStyle(
                        color: AppPalette.slate.withValues(alpha: 0.8),
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (_liveFeedReports.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppPalette.navySoft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          'No live reports yet.',
                          style: TextStyle(color: AppPalette.slate.withValues(alpha: 0.9)),
                        ),
                      ),
                    ..._liveFeedReports
                        .map((ReportEntry entry) => _ReportListCard(entry, showReporter: true)),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildFormCard() {
    final FloodLevelOption selectedOption = FloodLevels.byValue(_selectedLevel);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppPalette.navySoft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppPalette.teal.withValues(alpha: 0.22)),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _fieldLabel('Name'),
            TextFormField(
              controller: _nameController,
              style: const TextStyle(color: Colors.white),
              decoration: _inputDecoration('Affected area label'),
              validator: (String? value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Name is required';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            _fieldLabel('Address'),
            TextFormField(
              controller: _addressController,
              style: const TextStyle(color: Colors.white),
              decoration: _inputDecoration('Street, Barangay, City'),
              validator: (String? value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Address is required';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            _fieldLabel('Flood Level'),
            DropdownButtonFormField<String>(
              value: _selectedLevel,
              isExpanded: true,
              itemHeight: null,
              dropdownColor: const Color(0xFF1A2D44),
              decoration: _inputDecoration('Select flood level'),
              style: const TextStyle(color: Colors.white),
              selectedItemBuilder: (BuildContext context) {
                return FloodLevels.options
                    .map(
                      (FloodLevelOption option) => Text(
                        option.label,
                        style: const TextStyle(color: Colors.white),
                      ),
                    )
                    .toList();
              },
              items: FloodLevels.options
                  .map(
                    (FloodLevelOption option) => DropdownMenuItem<String>(
                      value: option.value,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              option.label,
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              option.description,
                              style: TextStyle(
                                color: AppPalette.slate.withValues(alpha: 0.92),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (String? value) {
                if (value == null) {
                  return;
                }
                setState(() => _selectedLevel = value);
              },
              validator: (String? value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please select a level';
                }
                return null;
              },
            ),
            const SizedBox(height: 8),
            Text(
              selectedOption.description,
              style: TextStyle(color: AppPalette.slate.withValues(alpha: 0.9), fontSize: 12),
            ),
            const SizedBox(height: 12),
            _fieldLabel('Upload Image'),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: AppPalette.teal.withValues(alpha: 0.6)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: _pickImage,
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Upload Image'),
              ),
            ),
            if (_selectedImageBase64 != null) ...<Widget>[
              const SizedBox(height: 10),
              GestureDetector(
                onTap: () => _previewImage(context, _selectedImageBase64!),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: _Base64Image(
                    encodedImage: _selectedImageBase64,
                    height: 140,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              Text(
                'Tap image to preview',
                style: TextStyle(color: AppPalette.slate.withValues(alpha: 0.8), fontSize: 11),
              ),
              TextButton.icon(
                onPressed: () => setState(() => _selectedImageBase64 = null),
                icon: const Icon(Icons.close, size: 16),
                label: const Text('Remove image'),
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppPalette.teal,
                  foregroundColor: AppPalette.navy,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: _submit,
                child: Text(_editingId == null ? 'Submit Report' : 'Update Report'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Text _fieldLabel(String text) {
    return Text(
      text,
      style: TextStyle(
        color: AppPalette.slate.withValues(alpha: 0.9),
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: AppPalette.slate.withValues(alpha: 0.75)),
      filled: true,
      fillColor: AppPalette.navyCard,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppPalette.teal.withValues(alpha: 0.25)),
      ),
      focusedBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
        borderSide: BorderSide(color: AppPalette.teal),
      ),
      errorBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
        borderSide: BorderSide(color: Color(0xFFE57373)),
      ),
      focusedErrorBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
        borderSide: BorderSide(color: Color(0xFFE57373)),
      ),
    );
  }
}

class _ReportListCard extends StatelessWidget {
  const _ReportListCard(this.report, {this.showReporter = false});

  final ReportEntry report;
  final bool showReporter;

  @override
  Widget build(BuildContext context) {
    final FloodLevelOption level = FloodLevels.byValue(report.level);
    final String reporterName = _safeText(report.username, fallback: 'Anonymous');
    final String imageBase64 = _safeText(report.imageBase64);
    final String imagePath = _safeText(report.imagePath);
    final bool isRed = level.value == FloodLevels.red.value;
    final bool isYellow = level.value == FloodLevels.yellow.value;
    final Color borderColor = isRed
        ? const Color(0xFFEF4444)
        : isYellow
            ? const Color(0xFFF59E0B)
            : const Color(0xFF10B981);
    final bool hasImageBase64 = imageBase64.isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppPalette.navySoft,
        borderRadius: BorderRadius.circular(14),
        border: Border(left: BorderSide(color: borderColor, width: 4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  report.name,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: borderColor.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  level.label,
                  style: TextStyle(color: borderColor, fontSize: 11, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            level.description,
            style: TextStyle(color: AppPalette.slate.withValues(alpha: 0.86), fontSize: 12),
          ),
          const SizedBox(height: 6),
          Text(
            report.address,
            style: TextStyle(color: AppPalette.slate.withValues(alpha: 0.95)),
          ),
          if (showReporter) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              'Reporter: $reporterName',
              style: TextStyle(
                color: AppPalette.slate.withValues(alpha: 0.85),
                fontSize: 12,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
          if (hasImageBase64) ...<Widget>[
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () => _showImageDialog(context, imageBase64),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: _Base64Image(
                  encodedImage: report.imageBase64,
                  height: 120,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            Text(
              'Tap to view image',
              style: TextStyle(color: AppPalette.slate.withValues(alpha: 0.8), fontSize: 11),
            ),
          ] else if (imagePath.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              'Legacy image attached. Re-upload to preview on web.',
              style: TextStyle(color: AppPalette.slate.withValues(alpha: 0.8), fontSize: 11),
            ),
          ],
          const SizedBox(height: 4),
          Text(
            'Submitted: ${formatReadableDateTime(report.createdAt)}',
            style: TextStyle(color: AppPalette.slate.withValues(alpha: 0.75), fontSize: 12),
          ),
        ],
      ),
    );
  }

  String _safeText(dynamic value, {String fallback = ''}) {
    if (value is String) {
      final String trimmed = value.trim();
      return trimmed.isEmpty ? fallback : trimmed;
    }
    return fallback;
  }

  Uint8List? _decodeImage(String? encodedImage) {
    if (encodedImage == null || encodedImage.trim().isEmpty) {
      return null;
    }
    try {
      return base64Decode(encodedImage);
    } catch (_) {
      return null;
    }
  }

  Future<void> _showImageDialog(BuildContext context, String encodedImage) async {
    final Uint8List? imageBytes = _decodeImage(encodedImage);
    if (imageBytes == null || imageBytes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Image unavailable.')),
      );
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: InteractiveViewer(
              minScale: 0.8,
              maxScale: 3,
              child: Image.memory(
                imageBytes,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) {
                  return Container(
                    color: AppPalette.navySoft,
                    padding: const EdgeInsets.all(16),
                    child: const Text(
                      'Image unavailable',
                      style: TextStyle(color: Colors.white),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Base64Image extends StatelessWidget {
  const _Base64Image({
    required this.encodedImage,
    this.height,
    this.width,
    this.fit = BoxFit.cover,
  });

  final String? encodedImage;
  final double? height;
  final double? width;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    if (encodedImage == null || encodedImage!.trim().isEmpty) {
      return _fallback();
    }

    try {
      final Uint8List bytes = base64Decode(encodedImage!);
      if (bytes.isEmpty) {
        return _fallback();
      }
      return Image.memory(
        bytes,
        height: height,
        width: width,
        fit: fit,
        errorBuilder: (_, __, ___) => _fallback(),
      );
    } catch (_) {
      return _fallback();
    }
  }

  Widget _fallback() {
    return Container(
      height: height ?? 56,
      width: width,
      alignment: Alignment.center,
      color: AppPalette.navyCard,
      child: Text(
        'Image unavailable',
        style: TextStyle(color: AppPalette.slate.withValues(alpha: 0.8)),
      ),
    );
  }
}
