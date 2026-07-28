import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/analytics_events.dart';
import '../../core/constants/vaccine_presets.dart';
import '../../core/routing/routes.dart';
import '../../core/services/analytics_service.dart';
import '../../core/services/firestore_service.dart';
import '../../core/state/auth_controller.dart';
import '../../shared/widgets/common.dart';

/// Add a vaccination with preset next-due auto-fill (spec 6.5). Shared by the
/// vet panel and the owner app; [isOwner] writes a self-reported, unverified
/// entry instead of a clinic-verified one (v1.1).
class AddVaccinationScreen extends StatefulWidget {
  final String petId;
  final bool isOwner;
  const AddVaccinationScreen({
    super.key,
    required this.petId,
    this.isOwner = false,
  });
  @override
  State<AddVaccinationScreen> createState() => _AddVaccinationScreenState();
}

class _AddVaccinationScreenState extends State<AddVaccinationScreen> {
  bool _loading = true;
  List<VaccinePreset> _presets = const [];
  String? _vaccineType;
  DateTime _dateGiven = DateTime.now();
  DateTime? _nextDue;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadPet();
  }

  Future<void> _loadPet() async {
    final db = context.read<FirestoreService>();
    String species = 'Other';
    try {
      final pet = await db.getPet(widget.petId);
      species = pet?.species ?? 'Other';
    } catch (_) {
      // Fall back to the full preset list; the vet can still record the shot.
    }
    if (!mounted) return;
    setState(() {
      _presets = VaccinePresets.forSpecies(species);
      _vaccineType = _presets.isNotEmpty ? _presets.first.name : null;
      _loading = false;
      _recomputeNextDue();
    });
  }

  void _recomputeNextDue() {
    final preset =
        _vaccineType == null ? null : VaccinePresets.byName(_vaccineType!);
    if (preset != null) {
      _nextDue = _dateGiven.add(Duration(days: preset.intervalDays));
    }
  }

  Future<void> _save() async {
    if (_vaccineType == null || _nextDue == null) {
      showSnack(context, 'Pick a vaccine and next-due date');
      return;
    }
    final db = context.read<FirestoreService>();
    final analytics = context.read<AnalyticsService>();
    final vetId =
        widget.isOwner ? null : context.read<AuthController>().user?.uid;
    setState(() => _saving = true);
    try {
      await db.addVaccination(
        petId: widget.petId,
        vaccineType: _vaccineType!,
        dateGiven: _dateGiven,
        nextDueDate: _nextDue!,
        vetId: vetId,
        source: widget.isOwner ? 'owner' : 'vet',
      );
      if (widget.isOwner) {
        await analytics.log(AnalyticsEvents.ownerVaccinationLogged);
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
      appBar: AppBar(
          title: Text(widget.isOwner
              ? 'Add Vaccination'
              : 'Add Vaccination')),
      body: _loading
          ? const LoadingView()
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (widget.isOwner) const SelfReportNotice(),
                DropdownButtonFormField<String>(
                  initialValue: _vaccineType,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Vaccine'),
                  items: _presets
                      .map((p) =>
                          DropdownMenuItem(value: p.name, child: Text(p.name)))
                      .toList(),
                  onChanged: (v) => setState(() {
                    _vaccineType = v;
                    _recomputeNextDue();
                  }),
                ),
                const SizedBox(height: 16),
                DateField(
                  label: 'Date given',
                  value: _dateGiven,
                  lastDate: DateTime.now(),
                  onChanged: (d) => setState(() {
                    _dateGiven = d;
                    _recomputeNextDue();
                  }),
                ),
                const SizedBox(height: 16),
                DateField(
                  label: 'Next due (auto-filled — editable)',
                  value: _nextDue,
                  onChanged: (d) => setState(() => _nextDue = d),
                ),
                const SizedBox(height: 8),
                Text(
                  'Auto-filled from the preset schedule. Confirm brand-specific '
                  'intervals (e.g. 3-year rabies) before saving.',
                  style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Save Vaccination'),
                ),
              ],
            ),
    );
  }
}
