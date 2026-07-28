import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/analytics_events.dart';
import '../../core/constants/app_copy.dart';
import '../../core/constants/features.dart';
import '../../core/routing/routes.dart';
import '../../core/services/analytics_service.dart';
import '../../core/services/firestore_service.dart';
import '../../core/services/storage_service.dart';
import '../../shared/widgets/common.dart';

/// Upload a report. Shared by owner (spec 5.7, uploadedBy "owner") and vet
/// (spec 6.8, uploadedBy "vet").
class UploadReportScreen extends StatefulWidget {
  final String petId;
  final String uploadedBy; // 'owner' or 'vet'
  const UploadReportScreen({
    super.key,
    required this.petId,
    required this.uploadedBy,
  });

  @override
  State<UploadReportScreen> createState() => _UploadReportScreenState();
}

class _UploadReportScreenState extends State<UploadReportScreen> {
  final _note = TextEditingController();
  String _type = FormOptions.reportTypes.first;
  Uint8List? _bytes;
  String? _filename;
  String _contentType = 'application/octet-stream';
  bool _busy = false;

  bool get _isOwner => widget.uploadedBy == 'owner';

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    if (!kUploadsEnabled) {
      showSnack(context, kUploadsDisabledMessage);
      return;
    }
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
      withData: true,
    );
    if (!mounted) return;
    if (res == null || res.files.isEmpty) return;
    final f = res.files.first;
    if (f.bytes == null) {
      showSnack(context, 'Could not read that file');
      return;
    }
    setState(() {
      _bytes = f.bytes;
      _filename = f.name;
      _contentType = _ctFor(f.extension);
    });
  }

  String _ctFor(String? ext) {
    switch ((ext ?? '').toLowerCase()) {
      case 'pdf':
        return 'application/pdf';
      case 'png':
        return 'image/png';
      default:
        return 'image/jpeg';
    }
  }

  Future<void> _upload() async {
    if (!kUploadsEnabled) {
      showSnack(context, kUploadsDisabledMessage);
      return;
    }
    if (_bytes == null) {
      showSnack(context, 'Pick a file first');
      return;
    }
    final storage = context.read<StorageService>();
    final db = context.read<FirestoreService>();
    final analytics = context.read<AnalyticsService>();
    setState(() => _busy = true);
    try {
      final url = await storage.uploadReport(
        petId: widget.petId,
        filename: _filename!,
        bytes: _bytes!,
        contentType: _contentType,
      );
      await db.addReport(
        petId: widget.petId,
        fileUrl: url,
        type: _type,
        uploadedBy: widget.uploadedBy,
        note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      );
      if (_isOwner) {
        await analytics.log(AnalyticsEvents.oldReportUploaded);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showSnack(context, 'Upload failed: $e');
      return;
    }
    if (mounted) {
      popOrGo(
        context,
        _isOwner ? Routes.petDashboard(widget.petId) : Routes.vetPet(widget.petId),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
          title: Text(_isOwner ? 'Upload Old Report' : 'Upload Report')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (!kUploadsEnabled) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: scheme.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '$kUploadsDisabledMessage File attachments are coming soon.',
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            InkWell(
              onTap: _pick,
              borderRadius: BorderRadius.circular(18),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                height: 150,
                decoration: BoxDecoration(
                  color: _bytes == null
                      ? scheme.primaryContainer.withValues(alpha: 0.25)
                      : scheme.primaryContainer.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: scheme.primary
                        .withValues(alpha: _bytes == null ? 0.3 : 0.55),
                    width: 1.4,
                  ),
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconBubble(
                        icon: _bytes == null
                            ? Icons.cloud_upload_outlined
                            : Icons.check_circle_outline,
                        color: scheme.primary,
                        size: 48,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _filename ?? 'Tap to choose a PDF or image',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if (_bytes == null) ...[
                        const SizedBox(height: 2),
                        Text(
                          'PDF · JPG · PNG',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Type'),
              items: FormOptions.reportTypes
                  .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                  .toList(),
              onChanged: (v) => setState(() => _type = v ?? _type),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _note,
              decoration: InputDecoration(
                labelText: _isOwner
                    ? 'Note (optional), e.g. "From Dr. X, 2024"'
                    : 'Note (optional)',
              ),
            ),
            const SizedBox(height: 28),
            FilledButton(
              onPressed: _busy ? null : _upload,
              child: _busy
                  ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Upload'),
            ),
          ],
        ),
      ),
    );
  }
}
