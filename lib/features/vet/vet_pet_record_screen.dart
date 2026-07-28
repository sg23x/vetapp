import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/models/pet.dart';
import '../../core/routing/routes.dart';
import '../../core/services/firestore_service.dart';
import '../../shared/widgets/common.dart';
import '../health/clinical_tabs.dart';

/// Staff view of a pet — all owner-visible data plus write actions (spec 6.3).
class VetPetRecordScreen extends StatelessWidget {
  final String petId;
  const VetPetRecordScreen({super.key, required this.petId});

  @override
  Widget build(BuildContext context) {
    final db = context.read<FirestoreService>();
    return Scaffold(
      appBar: AppBar(title: const Text('Pet Record')),
      body: StreamBuilder<Pet?>(
        stream: db.streamPet(petId),
        builder: (context, snap) {
          if (snap.hasError) return ErrorView(error: snap.error);
          if (!snap.hasData) return const LoadingView();
          final pet = snap.data;
          if (pet == null) {
            return const EmptyView(
                icon: Icons.pets, message: 'This pet no longer exists.');
          }
          return Column(
            children: [
              _Header(pet: pet),
              _Actions(petId: petId),
              const SizedBox(height: 4),
              Expanded(child: ClinicalTabs(petId: petId)),
            ],
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final Pet pet;
  const _Header({required this.pet});
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Row(
        children: [
          PetAvatar(photoUrl: pet.photoUrl, radius: 28, species: pet.species),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(pet.name,
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 2),
                Text(
                  '${[pet.species, if (pet.breed.isNotEmpty) pet.breed].join(' · ')} • ${pet.ageLabel}',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  final String petId;
  const _Actions({required this.petId});
  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          _act(context, Icons.event_note_outlined, 'Visit',
              Routes.vetAddVisit(petId)),
          _act(context, Icons.vaccines_outlined, 'Vaccination',
              Routes.vetAddVaccination(petId)),
          _act(context, Icons.bug_report_outlined, 'Deworming',
              Routes.vetAddDeworming(petId)),
          _act(context, Icons.medication_outlined, 'Medication',
              Routes.vetAddMedication(petId)),
          _act(context, Icons.upload_file_outlined, 'Report',
              Routes.vetUploadReport(petId)),
        ],
      ),
    );
  }

  Widget _act(BuildContext context, IconData icon, String label, String route) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: FilledButton.tonalIcon(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 44),
          padding: const EdgeInsets.symmetric(horizontal: 16),
        ),
        onPressed: () => context.push(route),
        icon: Icon(icon, size: 18),
        label: Text(label),
      ),
    );
  }
}
