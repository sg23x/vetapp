import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/routing/routes.dart';
import '../../core/services/firestore_service.dart';
import '../../core/state/auth_controller.dart';
import '../../core/constants/clinical_presets.dart';
import '../../shared/widgets/common.dart';

/// Add a visit (spec 6.4).
class AddVisitScreen extends StatefulWidget {
  final String petId;
  const AddVisitScreen({super.key, required this.petId});
  @override
  State<AddVisitScreen> createState() => _AddVisitScreenState();
}

class _AddVisitScreenState extends State<AddVisitScreen> {
  DateTime _date = DateTime.now();
  DateTime? _nextVisit;
  final _complaint = TextEditingController();
  final _diagnosis = TextEditingController();
  final _treatment = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _complaint.dispose();
    _diagnosis.dispose();
    _treatment.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final db = context.read<FirestoreService>();
    final vetId = context.read<AuthController>().user?.uid;
    setState(() => _saving = true);
    try {
      await db.addVisit(
        petId: widget.petId,
        date: _date,
        complaint: _complaint.text.trim(),
        diagnosis: _diagnosis.text.trim(),
        treatment: _treatment.text.trim(),
        vetId: vetId,
        nextVisitRecommended: _nextVisit,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showSnack(context, 'Could not save: $e');
      return;
    }
    if (mounted) popOrGo(context, Routes.vetPet(widget.petId));
  }

  /// Fills the three text fields from a template. Everything stays editable —
  /// the template is a head start, not a prescription.
  void _applyTemplate(VisitTemplate t) {
    setState(() {
      _complaint.text = t.complaint;
      _diagnosis.text = t.diagnosis;
      _treatment.text = t.treatment;
    });
    showSnack(context, 'Filled from “${t.label}” — edit anything that differs');
  }

  Widget _templatePicker(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Start from a common case',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final t in VisitTemplates.all)
              ActionChip(
                label: Text(t.label),
                onPressed: () => _applyTemplate(t),
              ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add Visit')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          DateField(
            label: 'Date',
            value: _date,
            lastDate: DateTime.now(),
            onChanged: (d) => setState(() => _date = d),
          ),
          const SizedBox(height: 18),
          _templatePicker(context),
          const SizedBox(height: 18),
          TextField(
            controller: _complaint,
            decoration: const InputDecoration(labelText: 'Complaint'),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _diagnosis,
            decoration: const InputDecoration(labelText: 'Diagnosis'),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _treatment,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'Treatment'),
          ),
          const SizedBox(height: 16),
          DateField(
            label: 'Recommend next visit by (optional)',
            value: _nextVisit,
            firstDate: DateTime.now(),
            lastDate: DateTime(DateTime.now().year + 5),
            onChanged: (d) => setState(() => _nextVisit = d),
          ),
          const SizedBox(height: 8),
          Text(
            'Sets a checkup reminder for the owner.',
            style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 28),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Save Visit'),
          ),
        ],
      ),
    );
  }
}
