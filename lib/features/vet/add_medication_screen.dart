import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/constants/analytics_events.dart';
import '../../core/constants/app_copy.dart';
import '../../core/routing/routes.dart';
import '../../core/services/analytics_service.dart';
import '../../core/services/firestore_service.dart';
import '../../core/state/auth_controller.dart';
import '../../core/constants/clinical_presets.dart';
import '../../shared/widgets/common.dart';

/// Add a medication; the system computes nextDoseAt + active (spec 6.7).
/// [isOwner] writes a self-reported, unverified entry (v1.1).
class AddMedicationScreen extends StatefulWidget {
  final String petId;
  final bool isOwner;
  const AddMedicationScreen({super.key, required this.petId, this.isOwner = false});
  @override
  State<AddMedicationScreen> createState() => _AddMedicationScreenState();
}

class _AddMedicationScreenState extends State<AddMedicationScreen> {
  final _drug = TextEditingController();
  final _dose = TextEditingController();
  final _duration = TextEditingController();
  final _notes = TextEditingController();
  String _frequency = FormOptions.medicationFrequencies.first;
  DateTime _start = DateTime.now();
  bool _saving = false;

  @override
  void dispose() {
    _drug.dispose();
    _dose.dispose();
    _duration.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_drug.text.trim().isEmpty) {
      showSnack(context, 'Drug name is required');
      return;
    }
    final db = context.read<FirestoreService>();
    final analytics = context.read<AnalyticsService>();
    final vetId =
        widget.isOwner ? null : context.read<AuthController>().user?.uid;
    setState(() => _saving = true);
    try {
      await db.addMedication(
        petId: widget.petId,
        drugName: _drug.text.trim(),
        dose: _dose.text.trim(),
        frequency: _frequency,
        startDate: _start,
        durationDays: int.tryParse(_duration.text.trim()),
        vetId: vetId,
        notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
        source: widget.isOwner ? 'owner' : 'vet',
      );
      if (widget.isOwner) {
        await analytics.log(AnalyticsEvents.ownerMedicationLogged);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showSnack(context, 'Could not save: $e');
      return;
    }
    if (mounted) {
      popOrGo(context,
          widget.isOwner ? Routes.health(widget.petId) : Routes.vetPet(widget.petId));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add Medication')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (widget.isOwner) const SelfReportNotice(),
          // Autocomplete over a common-drug list, but free text still wins:
          // anything typed is kept verbatim, so an unlisted drug is no harder
          // to enter than before.
          Autocomplete<String>(
            optionsBuilder: (v) => DrugNames.matching(v.text),
            onSelected: (v) => _drug.text = v,
            fieldViewBuilder: (context, controller, focusNode, onSubmitted) {
              // Keep the shared controller in step with the field the
              // Autocomplete owns, so _save() always sees what is on screen.
              controller.addListener(() => _drug.text = controller.text);
              return TextField(
                controller: controller,
                focusNode: focusNode,
                onSubmitted: (_) => onSubmitted(),
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Drug name',
                  hintText: 'Start typing — e.g. Amox…',
                  prefixIcon: Icon(Icons.medication_outlined),
                ),
              );
            },
            optionsViewBuilder: (context, onSelected, options) => Align(
              alignment: Alignment.topLeft,
              child: Material(
                elevation: 3,
                borderRadius: BorderRadius.circular(12),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 260, maxWidth: 420),
                  child: ListView(
                    padding: EdgeInsets.zero,
                    shrinkWrap: true,
                    children: [
                      for (final o in options)
                        ListTile(
                          dense: true,
                          title: Text(o),
                          onTap: () => onSelected(o),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _dose,
            decoration:
                const InputDecoration(labelText: 'Dose, e.g. "5mg"'),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _frequency,
            decoration: const InputDecoration(labelText: 'Frequency'),
            items: FormOptions.medicationFrequencies
                .map((f) => DropdownMenuItem(value: f, child: Text(f)))
                .toList(),
            onChanged: (v) => setState(() => _frequency = v ?? _frequency),
          ),
          const SizedBox(height: 16),
          DateField(
            label: 'Start date',
            value: _start,
            onChanged: (d) => setState(() => _start = d),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _duration,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(labelText: 'Duration (days)'),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _notes,
            decoration: const InputDecoration(labelText: 'Notes (optional)'),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Save Medication'),
          ),
        ],
      ),
    );
  }
}
