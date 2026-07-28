import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/models/pet.dart';
import '../../core/routing/routes.dart';
import '../../core/services/firestore_service.dart';
import '../../core/state/auth_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/common.dart';

/// Vet panel home — search pets by name or owner phone (spec 6.2).
class VetHomeScreen extends StatefulWidget {
  const VetHomeScreen({super.key});
  @override
  State<VetHomeScreen> createState() => _VetHomeScreenState();
}

class _VetHomeScreenState extends State<VetHomeScreen> {
  final _query = TextEditingController();
  bool _byPhone = false;
  Future<List<Pet>>? _results;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _search() {
    final db = context.read<FirestoreService>();
    final q = _query.text.trim();
    setState(() {
      _results = _byPhone ? db.searchPetsByOwnerPhone(q) : db.searchPetsByName(q);
    });
  }

  @override
  Widget build(BuildContext context) {
    final accents = context.accents;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vet Panel'),
        actions: [
          IconButton(
            tooltip: 'Appointments',
            icon: const Icon(Icons.calendar_month_outlined),
            onPressed: () => context.push(Routes.vetAppointments),
          ),
          IconButton(
            tooltip: 'Second opinions',
            icon: const Icon(Icons.fact_check_outlined),
            onPressed: () => context.push(Routes.vetSecondOpinions),
          ),
          IconButton(
            tooltip: 'Log out',
            icon: const Icon(Icons.logout),
            onPressed: () => context.read<AuthController>().signOut(),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Entrance(
                  child: HeroPanel(
                    padding: const EdgeInsets.all(20),
                    borderRadius:
                        const BorderRadius.all(Radius.circular(24)),
                    child: Row(
                      children: [
                        Container(
                          height: 46,
                          width: 46,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(Icons.medical_services_outlined,
                              color: accents.onHero, size: 24),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Find a patient',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(color: accents.onHero),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Search by pet name or owner phone to open a record.',
                                style: TextStyle(
                                  color: accents.onHeroMuted,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Entrance(
                  index: 1,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          SegmentedButton<bool>(
                            segments: const [
                              ButtonSegment(
                                  value: false,
                                  icon: Icon(Icons.pets, size: 16),
                                  label: Text('Pet name')),
                              ButtonSegment(
                                  value: true,
                                  icon: Icon(Icons.phone_outlined, size: 16),
                                  label: Text('Owner phone')),
                            ],
                            selected: {_byPhone},
                            onSelectionChanged: (s) =>
                                setState(() => _byPhone = s.first),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _query,
                                  onSubmitted: (_) => _search(),
                                  decoration: InputDecoration(
                                    hintText: _byPhone
                                        ? 'Owner phone, e.g. +9198…'
                                        : 'Pet name',
                                    prefixIcon: const Icon(Icons.search),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              FilledButton(
                                  onPressed: _search,
                                  child: const Text('Search')),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: _results == null
                    ? const EmptyView(
                        icon: Icons.search,
                        message: 'Search for a pet to open its record.')
                    : FutureBuilder<List<Pet>>(
                        future: _results,
                        builder: (context, snap) {
                          if (snap.hasError) return ErrorView(error: snap.error);
                          if (!snap.hasData) return const LoadingView();
                          final pets = snap.data!;
                          if (pets.isEmpty) {
                            return const EmptyView(
                                icon: Icons.pets, message: 'No matches.');
                          }
                          return ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            itemCount: pets.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, i) {
                              final p = pets[i];
                              return Entrance(
                                index: i,
                                child: Card(
                                  child: ListTile(
                                    contentPadding:
                                        const EdgeInsets.symmetric(
                                            horizontal: 14, vertical: 6),
                                    leading: PetAvatar(
                                        photoUrl: p.photoUrl,
                                        radius: 24,
                                        species: p.species),
                                    title: Text(p.name,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700)),
                                    subtitle: Text([
                                      p.species,
                                      if (p.breed.isNotEmpty) p.breed
                                    ].join(' · ')),
                                    trailing:
                                        const Icon(Icons.chevron_right),
                                    onTap: () =>
                                        context.push(Routes.vetPet(p.petId)),
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
