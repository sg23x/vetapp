import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/i18n/strings.dart';
import '../../core/constants/app_copy.dart';
import '../../core/models/pet.dart';
import '../../core/routing/routes.dart';
import '../../core/services/firestore_service.dart';
import '../../core/state/auth_controller.dart';
import '../../shared/widgets/common.dart';

/// Owner home — list of the owner's pets (spec 5.3).
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<AuthController>().user?.uid;
    final db = context.read<FirestoreService>();
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppCopy.appName),
        actions: [
          IconButton(
            tooltip: 'Appointments',
            icon: const Icon(Icons.calendar_month_outlined),
            onPressed: () => context.push(Routes.appointments),
          ),
          IconButton(
            tooltip: 'Reminders',
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => context.push(Routes.reminders),
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push(Routes.settings),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(Routes.addPet),
        icon: const Icon(Icons.add),
        label: const Text('Add Pet'),
      ),
      body: uid == null
          ? const LoadingView()
          : StreamBuilder<List<Pet>>(
              stream: db.streamPetsForOwner(uid),
              builder: (context, snap) {
                if (snap.hasError) return ErrorView(error: snap.error);
                if (!snap.hasData) return const LoadingView();
                final pets = snap.data!;
                if (pets.isEmpty) {
                  return EmptyView(
                    icon: Icons.pets,
                    message: L.of(context).t('pets.empty'),
                    action: FilledButton.icon(
                      onPressed: () => context.push(Routes.addPet),
                      icon: const Icon(Icons.add),
                      label: const Text('Add Pet'),
                    ),
                  );
                }
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  children: [
                    Entrance(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(4, 8, 4, 16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Welcome back',
                                    style: TextStyle(
                                      color: scheme.onSurfaceVariant,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                      letterSpacing: 0.3,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Your pets',
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineMedium,
                                  ),
                                ],
                              ),
                            ),
                            StatusPill(
                              label: pets.length == 1
                                  ? '1 pet'
                                  : '${pets.length} pets',
                              color: scheme.primary,
                              icon: Icons.pets_rounded,
                            ),
                          ],
                        ),
                      ),
                    ),
                    for (var i = 0; i < pets.length; i++) ...[
                      Entrance(index: i + 1, child: _PetCard(pet: pets[i])),
                      const SizedBox(height: 10),
                    ],
                  ],
                );
              },
            ),
    );
  }
}

class _PetCard extends StatelessWidget {
  final Pet pet;
  const _PetCard({required this.pet});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final details = [
      pet.species,
      if (pet.breed.isNotEmpty) pet.breed,
      pet.ageLabel,
    ].join(' · ');
    return Card(
      child: InkWell(
        onTap: () => context.push(Routes.petDashboard(pet.petId)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              PetAvatar(
                  photoUrl: pet.photoUrl, radius: 30, species: pet.species),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(pet.name,
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 3),
                    Text(
                      details,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: scheme.outline),
            ],
          ),
        ),
      ),
    );
  }
}
