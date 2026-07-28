import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/analytics_events.dart';
import '../../core/models/models.dart';
import '../../core/services/analytics_service.dart';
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
    });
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
      appBar: AppBar(title: const Text('Health Record')),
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
