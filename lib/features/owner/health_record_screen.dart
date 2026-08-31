import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/i18n/strings.dart';
import '../../core/constants/analytics_events.dart';
import '../../core/models/models.dart';
import '../../core/services/analytics_service.dart';
import '../../core/routing/routes.dart';
import '../../core/services/firestore_service.dart';
import '../../shared/widgets/common.dart';
import '../health/clinical_tabs.dart';
import 'pet_pdf.dart';

/// Read-only health record with tabbed sections (spec 5.6) + PDF export (5.9).
class HealthRecordScreen extends StatefulWidget {
  final String petId;
  const HealthRecordScreen({super.key, required this.petId});

  @override
  State<HealthRecordScreen> createState() => _HealthRecordScreenState();
}

class _HealthRecordScreenState extends State<HealthRecordScreen> {
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AnalyticsService>().log(AnalyticsEvents.healthRecordViewed);
      _maybePromptShare();
    });
  }

  /// Nudges the owner toward the Digital Pet ID the first time they open a
  /// health record — the card is the most shareable thing in the app and
  /// nothing otherwise points at it. Shown once per install, then never again.
  Future<void> _maybePromptShare() async {
    const key = 'pet_id_share_prompt_v1';
    SharedPreferences prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (_) {
      return; // storage unavailable — skip rather than nag every visit
    }
    if (prefs.getBool(key) ?? false) return;
    await prefs.setBool(key, true);
    if (!mounted) return;
    final go = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        icon: const Icon(Icons.qr_code_2_rounded, size: 34),
        title: const Text('Share this pet’s ID card'),
        content: const Text(
          'Your pet has a Digital Pet ID with a QR code. Kennels, groomers and '
          'other vets can scan it to see vaccination status — no app and no '
          'login needed. It works offline too.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Later'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Show me'),
          ),
        ],
      ),
    );
    if (go == true && mounted) context.push(Routes.petIdCard(widget.petId));
  }

  Future<void> _downloadPdf() async {
    final db = context.read<FirestoreService>();
    final analytics = context.read<AnalyticsService>();
    setState(() => _exporting = true);
    try {
      final pet = await db.getPet(widget.petId);
      if (pet == null) return;
      final results = await Future.wait([
        db.getVaccinations(widget.petId),
        db.getDewormings(widget.petId),
        db.getMedications(widget.petId),
        db.getVisits(widget.petId),
      ]);
      await sharePetHealthPdf(
        pet: pet,
        vaccinations: results[0] as List<Vaccination>,
        dewormings: results[1] as List<Deworming>,
        medications: results[2] as List<Medication>,
        visits: results[3] as List<Visit>,
      );
      await analytics.log(AnalyticsEvents.pdfDownloaded);
    } catch (e) {
      if (mounted) showSnack(context, 'PDF export failed: $e');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(L.of(context).t('health.title'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _exporting ? null : _downloadPdf,
        icon: _exporting
            ? const SizedBox(
                height: 18,
                width: 18,
                child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.picture_as_pdf),
        label: const Text('Download PDF'),
      ),
      body: ClinicalTabs(petId: widget.petId),
    );
  }
}
