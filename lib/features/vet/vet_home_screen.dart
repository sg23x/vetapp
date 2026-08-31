import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/models/pet.dart';
import '../../core/routing/routes.dart';
import '../../core/services/firestore_service.dart';
import '../../core/state/auth_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/common.dart';
import '../../shared/widgets/feedback_button.dart';

/// Vet panel home — search pets by name or owner phone (spec 6.2).
class VetHomeScreen extends StatefulWidget {
  const VetHomeScreen({super.key});
  @override
  State<VetHomeScreen> createState() => _VetHomeScreenState();
}

class _VetHomeScreenState extends State<VetHomeScreen> {
  static const _pageSize = 15;

  final _query = TextEditingController();
  bool _byPhone = false;
  Future<List<Pet>>? _results;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    // Open on the full patient list rather than a blank screen; searching
    // narrows it down from there.
    _results = context.read<FirestoreService>().searchPetsByName('');
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _search() {
    final db = context.read<FirestoreService>();
    final q = _query.text.trim();
    setState(() {
      _page = 0; // a new query always starts at the first page
      _results = (_byPhone && q.isNotEmpty)
          ? db.searchPetsByOwnerPhone(q)
          : db.searchPetsByName(q);
    });
  }

  @override
  Widget build(BuildContext context) {
    final accents = context.accents;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vet Panel'),
        actions: [
          if (context.watch<AuthController>().isClinicAdmin)
            IconButton(
              tooltip: 'Clinic team',
              icon: const Icon(Icons.groups_outlined),
              onPressed: () => context.push(Routes.vetTeam),
            ),
          IconButton(
            tooltip: 'Getting started',
            icon: const Icon(Icons.checklist_rounded),
            onPressed: () => context.push(Routes.vetSetup),
          ),
          const FeedbackButton(screen: 'Vet panel'),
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
                    borderRadius: const BorderRadius.all(Radius.circular(24)),
                    child: Row(
                      children: [
                        Container(
                          height: 46,
                          width: 46,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            Icons.medical_services_outlined,
                            color: accents.onHero,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Find a patient',
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(color: accents.onHero),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'All patients are listed below. Search to narrow them down.',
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
                                label: Text('Pet name'),
                              ),
                              ButtonSegment(
                                value: true,
                                icon: Icon(Icons.phone_outlined, size: 16),
                                label: Text('Owner phone'),
                              ),
                            ],
                            selected: {_byPhone},
                            onSelectionChanged: (s) {
                              setState(() => _byPhone = s.first);
                              _search();
                            },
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
                                child: const Text('Search'),
                              ),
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
                        message: 'Search for a pet to open its record.',
                      )
                    : FutureBuilder<List<Pet>>(
                        future: _results,
                        builder: (context, snap) {
                          if (snap.hasError) {
                            return ErrorView(error: snap.error);
                          }
                          if (!snap.hasData) return const LoadingView();
                          final pets = snap.data!;
                          if (pets.isEmpty) {
                            return const EmptyView(
                              icon: Icons.pets,
                              message: 'No matches.',
                            );
                          }
                          // Page in memory: the query already returns the
                          // filtered set, so paging here avoids a round trip
                          // per page and keeps the count accurate.
                          final pageCount =
                              (pets.length + _pageSize - 1) ~/ _pageSize;
                          final page = _page.clamp(0, pageCount - 1);
                          final start = page * _pageSize;
                          final end = (start + _pageSize) < pets.length
                              ? start + _pageSize
                              : pets.length;
                          final visible = pets.sublist(start, end);

                          return Column(
                            children: [
                              Expanded(
                                child: ListView.separated(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    0,
                                    16,
                                    16,
                                  ),
                                  itemCount: visible.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: 10),
                                  itemBuilder: (context, i) {
                                    final p = visible[i];
                                    return Entrance(
                                      index: i,
                                      child: Card(
                                        child: ListTile(
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                horizontal: 14,
                                                vertical: 6,
                                              ),
                                          leading: PetAvatar(
                                            photoUrl: p.photoUrl,
                                            radius: 24,
                                            species: p.species,
                                          ),
                                          title: Text(
                                            p.name,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          subtitle: Text(
                                            [
                                              p.species,
                                              if (p.breed.isNotEmpty) p.breed,
                                            ].join(' · '),
                                          ),
                                          trailing: const Icon(
                                            Icons.chevron_right,
                                          ),
                                          onTap: () => context.push(
                                            Routes.vetPet(p.petId),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              _pager(
                                context,
                                start,
                                end,
                                pets.length,
                                page,
                                pageCount,
                              ),
                            ],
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

  /// "Showing 1–15 of 42" with prev/next. Hidden when everything fits on one
  /// page, so a small clinic never sees paging chrome it doesn't need.
  Widget _pager(
    BuildContext context,
    int start,
    int end,
    int total,
    int page,
    int pageCount,
  ) {
    if (pageCount <= 1) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton.filledTonal(
            tooltip: 'Previous',
            onPressed: page > 0 ? () => setState(() => _page = page - 1) : null,
            icon: const Icon(Icons.chevron_left),
          ),
          Text(
            'Showing ${start + 1}\u2013$end of $total',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: scheme.onSurfaceVariant,
            ),
          ),
          IconButton.filledTonal(
            tooltip: 'Next',
            onPressed: page < pageCount - 1
                ? () => setState(() => _page = page + 1)
                : null,
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }
}
