import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/analytics_events.dart';
import '../../core/models/pet.dart';
import '../../core/routing/routes.dart';
import '../../core/services/analytics_service.dart';
import '../../core/services/firestore_service.dart';
import '../../core/state/auth_controller.dart';
import '../../core/utils/schedule_utils.dart';
import '../../shared/widgets/common.dart';

/// Add a deworming with age-based next-due auto-fill (spec 6.6):
/// monthly for pets under 6 months, every 3 months otherwise. [isOwner] writes
/// a self-reported, unverified entry (v1.1).
class AddDewormingScreen extends StatefulWidget {
  final String petId;
  final bool isOwner;
  const AddDewormingScreen({super.key, required this.petId, this.isOwner = false});
  @override
  State<AddDewormingScreen> createState() => _AddDewormingScreenState();
}

class _AddDewormingScreenState extends State<AddDewormingScreen> {
  Pet? _pet;
  bool _loading = true;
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
    Pet? pet;
    try {
      pet = await db.getPet(widget.petId);
    } catch (_) {
      // Unknown DOB just defaults the interval to 90 days; still recordable.
    }
    if (!mounted) return;
    setState(() {
      _pet = pet;
      _loading = false;
      _recomputeNextDue();
    });
  }

  void _recomputeNextDue() {
    final days = dewormingIntervalDays(_pet?.dob, asOf: _dateGiven);
    _nextDue = _dateGiven.add(Duration(days: days));
  }

  Future<void> _save() async {
    if (_nextDue == null) return;
    final db = context.read<FirestoreService>();
    final analytics = context.read<AnalyticsService>();
    final vetId =
        widget.isOwner ? null : context.read<AuthController>().user?.uid;
    setState(() => _saving = true);
    try {
      await db.addDeworming(
        petId: widget.petId,
        dateGiven: _dateGiven,
        nextDueDate: _nextDue!,
        vetId: vetId,
        source: widget.isOwner ? 'owner' : 'vet',
      );
      if (widget.isOwner) {
        await analytics.log(AnalyticsEvents.ownerDewormingLogged);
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
    final days = dewormingIntervalDays(_pet?.dob, asOf: _dateGiven);
    final basis = days == 30
        ? 'Under 6 months → monthly (30 days)'
        : 'Adult → every 3 months (90 days)';
    return Scaffold(
      appBar: AppBar(title: const Text('Add Deworming')),
      body: _loading
          ? const LoadingView()
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (widget.isOwner) const SelfReportNotice(),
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
                Text(basis,
                    style: TextStyle(
                        fontSize: 12,
                        color:
                            Theme.of(context).colorScheme.onSurfaceVariant)),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Save Deworming'),
                ),
              ],
            ),
    );
  }
}
