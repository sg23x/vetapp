import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/models/pet.dart';
import '../../core/models/clinic.dart';
import '../../core/routing/routes.dart';
import '../../core/services/firestore_service.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/due_status.dart';
import '../../shared/widgets/common.dart';
import '../reminders/reminder_item.dart';

/// Per-pet dashboard (spec 5.5).
class PetDashboardScreen extends StatelessWidget {
  final String petId;
  const PetDashboardScreen({super.key, required this.petId});

  @override
  Widget build(BuildContext context) {
    final db = context.read<FirestoreService>();
    return Scaffold(
      body: StreamBuilder<Pet?>(
        stream: db.streamPet(petId),
        builder: (context, snap) {
          if (snap.hasError) return ErrorView(error: snap.error);
          // A null emission means "pet deleted"; only the initial
          // waiting state is a genuine loading state.
          if (snap.connectionState == ConnectionState.waiting) {
            return const Scaffold(body: LoadingView());
          }
          final pet = snap.data;
          if (pet == null) {
            return const EmptyView(
                icon: Icons.pets, message: 'This pet no longer exists.');
          }
          return CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                title: Text(pet.name),
                actions: [
                  IconButton(
                    tooltip: 'Edit',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => context.push(Routes.petEdit(pet.petId),
                        extra: pet),
                  ),
                ],
              ),
              SliverToBoxAdapter(
                  child: Entrance(child: _Header(pet: pet))),
              SliverToBoxAdapter(
                  child: Entrance(index: 1, child: _Tiles(pet: pet))),
              SliverToBoxAdapter(
                  child:
                      Entrance(index: 2, child: _RemindersPreview(pet: pet))),
              const SliverToBoxAdapter(child: SizedBox(height: 32)),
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
    final accents = context.accents;
    Widget fact(IconData icon, String text) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: accents.onHeroMuted),
              const SizedBox(width: 5),
              Text(
                text,
                style: TextStyle(
                  color: accents.onHero,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: HeroPanel(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            PetAvatar(
                photoUrl: pet.photoUrl, radius: 38, species: pet.species),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    pet.name,
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(color: accents.onHero),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      fact(Icons.pets_rounded,
                          [pet.species, if (pet.breed.isNotEmpty) pet.breed]
                              .join(' · ')),
                      fact(Icons.cake_outlined, pet.ageLabel),
                      if (pet.sex.isNotEmpty)
                        fact(
                            pet.sex == 'Male'
                                ? Icons.male_rounded
                                : Icons.female_rounded,
                            pet.sex),
                    ],
                  ),
                  // A pet no clinic has claimed yet: say so plainly, rather
                  // than leaving the owner to wonder why their vet cannot see
                  // it and why the record stays empty.
                  if (pet.clinicId == null) ...[
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline,
                            size: 15,
                            color: Theme.of(context).colorScheme.onSurfaceVariant),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Not linked to a clinic yet. Ask your vet to add '
                            '${pet.name} at your next visit, and their records '
                            'will appear here.',
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.4,
                              color:
                                  Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  // The treating clinic, so an owner always knows who holds
                  // their pet's records. Loaded separately and silently absent
                  // for a pet not yet registered at a clinic.
                  if (pet.clinicId != null) ...[
                    const SizedBox(height: 10),
                    FutureBuilder<Clinic?>(
                      future: context.read<FirestoreService>().getClinic(pet.clinicId!),
                      builder: (context, snap) {
                        final clinic = snap.data;
                        if (clinic == null || clinic.name.isEmpty) {
                          return const SizedBox.shrink();
                        }
                        return Row(
                          children: [
                            Icon(Icons.local_hospital_outlined,
                                size: 15,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Cared for by ${clinic.name}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tiles extends StatelessWidget {
  final Pet pet;
  const _Tiles({required this.pet});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // Each action gets its own hue so the grid reads at a glance.
    final health = isDark ? AppTheme.mint : AppTheme.pine;
    final petId = isDark ? const Color(0xFFB3A5E3) : const Color(0xFF6F5BA8);
    final upload = isDark ? const Color(0xFFF2C55C) : const Color(0xFF8F6400);
    final book = isDark ? const Color(0xFFEFB08C) : const Color(0xFFAC5B32);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: Row(
        children: [
          _DashTile(
            icon: Icons.medical_information_outlined,
            color: health,
            label: 'Health\nRecord',
            onTap: () => context.push(Routes.health(pet.petId)),
          ),
          _DashTile(
            icon: Icons.badge_outlined,
            color: petId,
            label: 'Digital\nPet ID',
            onTap: () => context.push(Routes.petIdCard(pet.petId)),
          ),
          _DashTile(
            icon: Icons.upload_file_outlined,
            color: upload,
            label: 'Upload\nOld Report',
            onTap: () => context.push(Routes.uploadReport(pet.petId)),
          ),
          _DashTile(
            icon: Icons.calendar_month_outlined,
            color: book,
            label: 'Book\nAppointment',
            onTap: () => context.push(Routes.bookAppointment(pet.petId)),
          ),
        ],
      ),
    );
  }
}

class _DashTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _DashTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: color.withValues(alpha: 0.22)),
            ),
            child: Column(
              children: [
                IconBubble(icon: icon, color: color, size: 38),
                const SizedBox(height: 8),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RemindersPreview extends StatefulWidget {
  final Pet pet;
  const _RemindersPreview({required this.pet});

  @override
  State<_RemindersPreview> createState() => _RemindersPreviewState();
}

class _RemindersPreviewState extends State<_RemindersPreview> {
  late Future<List<ReminderItem>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(_RemindersPreview old) {
    super.didUpdateWidget(old);
    // The parent StreamBuilder rebuilds on every pet-doc change; only refetch
    // reminders when the pet actually changed, not on each rebuild.
    if (old.pet.petId != widget.pet.petId) _future = _load();
  }

  Future<List<ReminderItem>> _load() =>
      RemindersRepository(context.read<FirestoreService>()).forPet(widget.pet);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: SectionCard(
        title: 'Upcoming reminders',
        icon: Icons.notifications_outlined,
        child: FutureBuilder<List<ReminderItem>>(
          future: _future,
          builder: (context, snap) {
            if (!snap.hasData) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Center(
                  child: SizedBox(
                    height: 24,
                    width: 24,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.5, strokeCap: StrokeCap.round),
                  ),
                ),
              );
            }
            final items = snap.data!.take(3).toList();
            if (items.isEmpty) {
              return Row(
                children: [
                  Icon(Icons.check_circle_outline,
                      size: 18, color: context.accents.success),
                  const SizedBox(width: 8),
                  Text(
                    'Nothing due right now.',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ],
              );
            }
            return Column(
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  _ReminderRow(item: items[i]),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ReminderRow extends StatelessWidget {
  final ReminderItem item;
  const _ReminderRow({required this.item});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = dueColor(dueStatusFor(item.dueDate), scheme);
    return Row(
      children: [
        IconBubble(icon: Icons.event_outlined, color: color, size: 36),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${item.kindLabel}: ${item.title}',
                style: const TextStyle(fontWeight: FontWeight.w600),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        StatusPill(label: dueRelativeLabel(item.dueDate), color: color),
      ],
    );
  }
}
