import 'package:cached_network_image/cached_network_image.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/analytics_events.dart';
import '../../core/models/models.dart';
import '../../core/routing/routes.dart';
import '../../core/services/analytics_service.dart';
import '../../core/services/firestore_service.dart';
import '../../core/state/auth_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_format.dart';
import '../../shared/due_status.dart';
import '../../shared/widgets/common.dart';

/// The viewer is a clinic staff member (vet panel) vs. a pet owner. Controls
/// verify actions, owner "+ Add" buttons, and which weight source is written.
/// "Is this person entering records on the clinic's behalf?"
///
/// Admins are not staff — they belong to no clinic — but they hold full write
/// access and can work in the vet panel, so they count here. Without this an
/// admin sees the owner-side UI: no verify action, and anything they add is
/// filed as an unverified self-report.
bool _isVet(BuildContext context) {
  final auth = context.read<AuthController>();
  return auth.isStaff || auth.isAdmin;
}

/// A leading "+ Add" button that owners see at the top of each self-reportable
/// section (v1.1 §3.4b).
class _OwnerAddButton extends StatelessWidget {
  final String label;
  final String route;
  const _OwnerAddButton({required this.label, required this.route});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: OutlinedButton.icon(
          onPressed: () => context.push(route),
          icon: const Icon(Icons.add, size: 18),
          label: Text(label),
        ),
      );
}

/// Staff-only "Verify" affordance for an owner-reported, unverified entry.
class _VerifyButton extends StatelessWidget {
  final String collection;
  final String docId;
  final String petId;
  const _VerifyButton({
    required this.collection,
    required this.docId,
    required this.petId,
  });

  Future<void> _verify(BuildContext context) async {
    final db = context.read<FirestoreService>();
    try {
      await db.verifyClinicalEntry(
          collection: collection, docId: docId, petId: petId);
      if (context.mounted) {
        await context
            .read<AnalyticsService>()
            .log(AnalyticsEvents.ownerEntryVerified);
        if (context.mounted) showSnack(context, 'Marked verified');
      }
    } catch (e) {
      if (context.mounted) showSnack(context, 'Could not verify: $e');
    }
  }

  @override
  Widget build(BuildContext context) => TextButton.icon(
        onPressed: () => _verify(context),
        icon: const Icon(Icons.verified_outlined, size: 18),
        label: const Text('Verify'),
      );
}

/// The six read-only clinical sections, shared by the owner Health Record
/// screen (spec 5.6) and the vet Pet Record (spec 6.3).
class ClinicalTabs extends StatelessWidget {
  final String petId;
  const ClinicalTabs({super.key, required this.petId});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 6,
      child: Column(
        children: [
          const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Vaccinations'),
              Tab(text: 'Deworming'),
              Tab(text: 'Medications'),
              Tab(text: 'Visits'),
              Tab(text: 'Reports'),
              Tab(text: 'Weight'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                VaccinationsTab(petId: petId),
                DewormingsTab(petId: petId),
                MedicationsTab(petId: petId),
                VisitsTab(petId: petId),
                ReportsTab(petId: petId),
                WeightTab(petId: petId),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class VaccinationsTab extends StatelessWidget {
  final String petId;
  const VaccinationsTab({super.key, required this.petId});
  @override
  Widget build(BuildContext context) {
    final db = context.read<FirestoreService>();
    final isVet = _isVet(context);
    return StreamBuilder<List<Vaccination>>(
      stream: db.streamVaccinations(petId),
      builder: (context, snap) {
        if (snap.hasError) return ErrorView(error: snap.error);
        if (!snap.hasData) return const LoadingView();
        final items = snap.data!;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
          children: [
            if (!isVet)
              _OwnerAddButton(
                  label: 'Add vaccination',
                  route: Routes.ownerAddVaccination(petId)),
            if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 40),
                child: EmptyView(
                    icon: Icons.vaccines_outlined,
                    message: 'No vaccinations recorded yet.'),
              ),
            for (var i = 0; i < items.length; i++) ...[
              Entrance(
                index: i,
                child: _ClinicalCard(
                  icon: Icons.vaccines_outlined,
                  title: items[i].vaccineType,
                  subtitle: 'Given ${fmtDate(items[i].dateGiven)}'
                      '${items[i].nextDueDate == null ? '' : ' · next due ${fmtDate(items[i].nextDueDate)}'}',
                  nextDue: items[i].nextDueDate,
                  isOwnerReported: items[i].isOwnerReported,
                  verified: items[i].verified,
                  verify: isVet &&
                          items[i].isOwnerReported &&
                          !items[i].verified
                      ? _VerifyButton(
                          collection: 'vaccinations',
                          docId: items[i].vaccinationId,
                          petId: petId)
                      : null,
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
        );
      },
    );
  }
}

/// A clinical record card: due-tinted icon, provenance badge, relative due
/// pill, and an optional staff verify action.
class _ClinicalCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final DateTime? nextDue;
  final bool isOwnerReported;
  final bool verified;
  final Widget? verify;
  const _ClinicalCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.nextDue,
    required this.isOwnerReported,
    required this.verified,
    this.verify,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = dueColor(dueStatusFor(nextDue), scheme);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconBubble(icon: icon, color: color, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(title,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)),
                          ),
                          const SizedBox(width: 8),
                          SourceBadge(
                              isOwnerReported: isOwnerReported,
                              verified: verified),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                if (nextDue != null) ...[
                  const SizedBox(width: 8),
                  StatusPill(label: dueRelativeLabel(nextDue), color: color),
                ],
              ],
            ),
            if (verify != null)
              Align(alignment: Alignment.centerRight, child: verify)
            else
              const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class DewormingsTab extends StatelessWidget {
  final String petId;
  const DewormingsTab({super.key, required this.petId});
  @override
  Widget build(BuildContext context) {
    final db = context.read<FirestoreService>();
    final isVet = _isVet(context);
    return StreamBuilder<List<Deworming>>(
      stream: db.streamDewormings(petId),
      builder: (context, snap) {
        if (snap.hasError) return ErrorView(error: snap.error);
        if (!snap.hasData) return const LoadingView();
        final items = snap.data!;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
          children: [
            if (!isVet)
              _OwnerAddButton(
                  label: 'Add deworming',
                  route: Routes.ownerAddDeworming(petId)),
            if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 40),
                child: EmptyView(
                    icon: Icons.bug_report_outlined,
                    message: 'No deworming recorded yet.'),
              ),
            for (var i = 0; i < items.length; i++) ...[
              Entrance(
                index: i,
                child: _ClinicalCard(
                  icon: Icons.bug_report_outlined,
                  title: 'Deworming',
                  subtitle: 'Given ${fmtDate(items[i].dateGiven)}'
                      '${items[i].nextDueDate == null ? '' : ' · next due ${fmtDate(items[i].nextDueDate)}'}',
                  nextDue: items[i].nextDueDate,
                  isOwnerReported: items[i].isOwnerReported,
                  verified: items[i].verified,
                  verify: isVet &&
                          items[i].isOwnerReported &&
                          !items[i].verified
                      ? _VerifyButton(
                          collection: 'dewormings',
                          docId: items[i].dewormingId,
                          petId: petId)
                      : null,
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
        );
      },
    );
  }
}

class MedicationsTab extends StatelessWidget {
  final String petId;
  const MedicationsTab({super.key, required this.petId});
  @override
  Widget build(BuildContext context) {
    final db = context.read<FirestoreService>();
    return StreamBuilder<List<Medication>>(
      stream: db.streamMedications(petId),
      builder: (context, snap) {
        if (snap.hasError) return ErrorView(error: snap.error);
        if (!snap.hasData) return const LoadingView();
        final items = snap.data!;
        final isVet = _isVet(context);
        final active = items.where((m) => m.active).toList();
        final past = items.where((m) => !m.active).toList();
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
          children: [
            if (!isVet)
              _OwnerAddButton(
                  label: 'Add medication',
                  route: Routes.ownerAddMedication(petId)),
            if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 40),
                child: EmptyView(
                    icon: Icons.medication_outlined,
                    message: 'No medications recorded yet.'),
              ),
            if (active.isNotEmpty) ...[
              _sectionLabel(context, 'Active courses'),
              for (var i = 0; i < active.length; i++) ...[
                Entrance(
                    index: i,
                    child: _MedCard(m: active[i], petId: petId, isVet: isVet)),
                const SizedBox(height: 10),
              ],
            ],
            if (past.isNotEmpty) ...[
              const SizedBox(height: 4),
              ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(horizontal: 4),
                title: Text(
                  'Past courses (${past.length})',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
                childrenPadding: EdgeInsets.zero,
                children: [
                  for (final m in past) ...[
                    _MedCard(m: m, petId: petId, isVet: isVet),
                    const SizedBox(height: 10),
                  ],
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

class _MedCard extends StatelessWidget {
  final Medication m;
  final String petId;
  final bool isVet;
  const _MedCard(
      {required this.m, required this.petId, required this.isVet});
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final success = context.accents.success;
    final showVerify = isVet && m.isOwnerReported && !m.verified;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconBubble(
                  icon: Icons.medication_outlined,
                  color: m.active ? success : scheme.outline,
                  size: 40,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(m.drugName,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)),
                          ),
                          const SizedBox(width: 8),
                          SourceBadge(
                              isOwnerReported: m.isOwnerReported,
                              verified: m.verified),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${m.dose.isEmpty ? '' : '${m.dose} · '}${m.frequency}\n'
                        '${fmtDate(m.startDate)} → ${fmtDate(m.endDate)}',
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12.5,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                if (m.active) ...[
                  const SizedBox(width: 8),
                  StatusPill(
                      label: 'Active',
                      color: success,
                      icon: Icons.play_arrow_rounded),
                ],
              ],
            ),
            if (showVerify)
              Align(
                alignment: Alignment.centerRight,
                child: _VerifyButton(
                    collection: 'medications',
                    docId: m.medicationId,
                    petId: petId),
              )
            else
              const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class VisitsTab extends StatelessWidget {
  final String petId;
  const VisitsTab({super.key, required this.petId});
  @override
  Widget build(BuildContext context) {
    final db = context.read<FirestoreService>();
    return StreamBuilder<List<Visit>>(
      stream: db.streamVisits(petId),
      builder: (context, snap) {
        if (snap.hasError) return ErrorView(error: snap.error);
        if (!snap.hasData) return const LoadingView();
        final items = snap.data!;
        if (items.isEmpty) {
          return const EmptyView(
              icon: Icons.event_note_outlined,
              message: 'No visits recorded yet.');
        }
        final scheme = Theme.of(context).colorScheme;
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final v = items[i];
            return Entrance(
              index: i,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          IconBubble(
                              icon: Icons.event_note_outlined,
                              color: scheme.primary,
                              size: 36),
                          const SizedBox(width: 10),
                          Text(fmtDate(v.date),
                              style:
                                  Theme.of(context).textTheme.titleMedium),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (v.complaint.isNotEmpty)
                        InfoRow(label: 'Complaint', value: v.complaint),
                      if (v.diagnosis.isNotEmpty)
                        InfoRow(label: 'Diagnosis', value: v.diagnosis),
                      if (v.treatment.isNotEmpty)
                        InfoRow(label: 'Treatment', value: v.treatment),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class ReportsTab extends StatelessWidget {
  final String petId;
  const ReportsTab({super.key, required this.petId});

  void _openReport(BuildContext context, Report r) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ReportSheet(report: r),
    );
  }

  @override
  Widget build(BuildContext context) {
    final db = context.read<FirestoreService>();
    final scheme = Theme.of(context).colorScheme;
    return StreamBuilder<List<Report>>(
      stream: db.streamReports(petId),
      builder: (context, snap) {
        if (snap.hasError) return ErrorView(error: snap.error);
        if (!snap.hasData) return const LoadingView();
        final items = snap.data!;
        if (items.isEmpty) {
          return const EmptyView(
              icon: Icons.description_outlined,
              message: 'No reports uploaded yet.');
        }
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 180,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.85,
          ),
          itemCount: items.length,
          itemBuilder: (context, i) {
            final r = items[i];
            return Card(
              child: InkWell(
                onTap: () => _openReport(context, r),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: r.isPdf
                          ? Container(
                              color: scheme.primaryContainer
                                  .withValues(alpha: 0.35),
                              child: Icon(Icons.picture_as_pdf_outlined,
                                  size: 44, color: scheme.primary),
                            )
                          : CachedNetworkImage(
                              imageUrl: r.fileUrl,
                              fit: BoxFit.cover,
                              errorWidget: (_, _, _) => Icon(
                                  Icons.broken_image_outlined,
                                  color: scheme.outline),
                            ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r.type,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            fmtDate(r.date),
                            style: TextStyle(
                                fontSize: 11.5,
                                color: scheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// Report detail sheet: open the file, and request / view a second opinion
/// (v1.1 §3.5). The opinion is shown as an *additional* professional view,
/// clearly labeled — never a replacement for the original diagnosis.
class _ReportSheet extends StatelessWidget {
  final Report report;
  const _ReportSheet({required this.report});

  Future<void> _openFile(BuildContext context) async {
    final uri = Uri.tryParse(report.fileUrl);
    if (uri == null) return;
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (context.mounted) showSnack(context, 'Could not open the report');
    }
  }

  Future<void> _request(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Request a second opinion?'),
        content: const Text(
            'A clinic vet will review this report and add an additional '
            'professional opinion. Your clinic may charge a fee for this, '
            'collected separately.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Not now')),
          FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Request')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final db = context.read<FirestoreService>();
    final ownerId = context.read<AuthController>().user!.uid;
    try {
      await db.createSecondOpinion(
        petId: report.petId,
        ownerId: ownerId,
        reportId: report.reportId,
      );
      if (context.mounted) {
        await context
            .read<AnalyticsService>()
            .log(AnalyticsEvents.secondOpinionRequested);
        if (context.mounted) {
          showSnack(context, 'Second opinion requested');
          Navigator.of(context).pop();
        }
      }
    } catch (e) {
      if (context.mounted) showSnack(context, 'Could not request: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final db = context.read<FirestoreService>();
    final isVet = _isVet(context);
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 4,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconBubble(
                  icon: Icons.description_outlined,
                  color: scheme.primary,
                  size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Text('${report.type} · ${fmtDate(report.date)}',
                    style: Theme.of(context).textTheme.titleMedium),
              ),
            ],
          ),
          if (report.note != null && report.note!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(report.note!,
                style: TextStyle(color: scheme.onSurfaceVariant)),
          ],
          const SizedBox(height: 16),
          FilledButton.tonalIcon(
            onPressed: () => _openFile(context),
            icon: const Icon(Icons.open_in_new),
            label: const Text('Open report'),
          ),
          const SizedBox(height: 16),
          StreamBuilder<List<SecondOpinionRequest>>(
            stream: db.streamSecondOpinionsForReport(report.reportId),
            builder: (context, snap) {
              final reqs = snap.data ?? const <SecondOpinionRequest>[];
              final completed =
                  reqs.where((r) => r.isCompleted).toList();
              final pending = reqs.where((r) => !r.isCompleted).toList();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final r in completed) _OpinionCard(req: r),
                  if (pending.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.hourglass_top_rounded,
                              size: 15, color: scheme.onSurfaceVariant),
                          const SizedBox(width: 6),
                          Text('Second opinion — ${pending.first.status}',
                              style: TextStyle(
                                  color: scheme.onSurfaceVariant)),
                        ],
                      ),
                    ),
                  // Owners can request one when none is pending/complete.
                  if (!isVet && reqs.isEmpty)
                    OutlinedButton.icon(
                      onPressed: () => _request(context),
                      icon: const Icon(Icons.fact_check_outlined),
                      label: const Text('Request second opinion'),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _OpinionCard extends StatelessWidget {
  final SecondOpinionRequest req;
  const _OpinionCard({required this.req});
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: scheme.secondary.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.fact_check_outlined, size: 18, color: scheme.primary),
              const SizedBox(width: 6),
              Text('Second Opinion',
                  style: TextStyle(
                      fontWeight: FontWeight.w700, color: scheme.primary)),
              const Spacer(),
              Text(fmtDate(req.completedAt),
                  style: TextStyle(
                      fontSize: 12, color: scheme.onSurfaceVariant)),
            ],
          ),
          const SizedBox(height: 8),
          Text(req.opinionText, style: const TextStyle(height: 1.5)),
          const SizedBox(height: 6),
          Text('Additional professional opinion — does not replace the '
              'original diagnosis.',
              style: TextStyle(
                  fontSize: 11,
                  fontStyle: FontStyle.italic,
                  color: scheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

class WeightTab extends StatelessWidget {
  final String petId;
  const WeightTab({super.key, required this.petId});

  Future<void> _addWeight(BuildContext context) async {
    final source = _isVet(context) ? 'vet' : 'owner';
    final analytics = context.read<AnalyticsService>();
    final entry = await showDialog<WeightEntry>(
      context: context,
      builder: (_) => _AddWeightDialog(),
    );
    if (entry == null || !context.mounted) return;
    // Stamp who logged it (the dialog doesn't know the viewer's role).
    final sourced = WeightEntry(
        date: entry.date, weightKg: entry.weightKg, source: source);
    try {
      await context.read<FirestoreService>().addWeightEntry(petId, sourced);
      if (source == 'owner') {
        await analytics.log(AnalyticsEvents.ownerWeightLogged);
      }
    } catch (e) {
      if (context.mounted) showSnack(context, 'Could not add weight: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final db = context.read<FirestoreService>();
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      children: [
        StreamBuilder<Pet?>(
          stream: db.streamPet(petId),
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return const LoadingView();
            }
            final pet = snap.data;
            final log = [...(pet?.weightLog ?? <WeightEntry>[])]..sort((a, b) =>
                (a.date ?? DateTime(1900)).compareTo(b.date ?? DateTime(1900)));
            if (log.isEmpty) {
              return EmptyView(
                icon: Icons.monitor_weight_outlined,
                message: 'No weight entries yet.',
                action: FilledButton.icon(
                  onPressed: () => _addWeight(context),
                  icon: const Icon(Icons.add),
                  label: const Text('Add weight'),
                ),
              );
            }
            final hasOwnerLogged = log.any((w) => w.isOwnerLogged);
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
              children: [
                if (log.length >= 2)
                  Entrance(
                    child: SectionCard(
                      title: 'Weight trend',
                      icon: Icons.monitor_weight_outlined,
                      trailing: StatusPill(
                        label:
                            '${log.last.weightKg.toStringAsFixed(1)} kg now',
                        color: scheme.primary,
                      ),
                      child: Column(
                        children: [
                          SizedBox(
                            height: 210,
                            child: LineChart(
                              LineChartData(
                                gridData: FlGridData(
                                  show: true,
                                  drawVerticalLine: false,
                                  getDrawingHorizontalLine: (_) => FlLine(
                                    color: scheme.outlineVariant
                                        .withValues(alpha: 0.6),
                                    strokeWidth: 1,
                                    dashArray: [4, 4],
                                  ),
                                ),
                                borderData: FlBorderData(show: false),
                                titlesData: FlTitlesData(
                                  topTitles: const AxisTitles(
                                      sideTitles:
                                          SideTitles(showTitles: false)),
                                  rightTitles: const AxisTitles(
                                      sideTitles:
                                          SideTitles(showTitles: false)),
                                  bottomTitles: const AxisTitles(
                                      sideTitles:
                                          SideTitles(showTitles: false)),
                                  leftTitles: AxisTitles(
                                    sideTitles: SideTitles(
                                      showTitles: true,
                                      reservedSize: 40,
                                      getTitlesWidget: (value, meta) =>
                                          Padding(
                                        padding: const EdgeInsets.only(
                                            right: 6),
                                        child: Text(
                                          meta.formattedValue,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                lineBarsData: [
                                  LineChartBarData(
                                    spots: [
                                      for (var i = 0; i < log.length; i++)
                                        FlSpot(i.toDouble(), log[i].weightKg),
                                    ],
                                    isCurved: true,
                                    barWidth: 3.5,
                                    color: scheme.primary,
                                    belowBarData: BarAreaData(
                                      show: true,
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          scheme.primary
                                              .withValues(alpha: 0.22),
                                          scheme.primary
                                              .withValues(alpha: 0.0),
                                        ],
                                      ),
                                    ),
                                    // Owner-logged points are drawn in a
                                    // distinct colour so self-reported data
                                    // reads apart from clinic-recorded
                                    // measurements.
                                    dotData: FlDotData(
                                      show: true,
                                      getDotPainter: (spot, _, _, index) =>
                                          FlDotCirclePainter(
                                        radius: 4.5,
                                        color: log[index].isOwnerLogged
                                            ? scheme.tertiary
                                            : scheme.primary,
                                        strokeWidth: 2,
                                        strokeColor:
                                            scheme.surfaceContainerLowest,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (hasOwnerLogged)
                            Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  _LegendDot(
                                      color: scheme.primary, label: 'Clinic'),
                                  const SizedBox(width: 16),
                                  _LegendDot(
                                      color: scheme.tertiary,
                                      label: 'Owner-logged'),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 14),
                for (var i = 0; i < log.length; i++) ...[
                  Entrance(
                    index: i + 1,
                    child: Card(
                      child: ListTile(
                        leading: IconBubble(
                          icon: Icons.monitor_weight_outlined,
                          color: log[log.length - 1 - i].isOwnerLogged
                              ? scheme.tertiary
                              : scheme.primary,
                          size: 40,
                        ),
                        title: Text(
                          '${log[log.length - 1 - i].weightKg.toStringAsFixed(1)} kg',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(fmtDate(log[log.length - 1 - i].date)),
                        trailing: log[log.length - 1 - i].isOwnerLogged
                            ? StatusPill(
                                label: 'Owner-logged',
                                color: scheme.tertiary,
                              )
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            );
          },
        ),
        Positioned(
          right: 16,
          bottom: 16,
          child: FloatingActionButton.extended(
            heroTag: 'addWeight',
            onPressed: () => _addWeight(context),
            icon: const Icon(Icons.add),
            label: const Text('Add weight'),
          ),
        ),
      ],
    );
  }
}

/// Dialog to capture a weight (kg) and the date it was measured.
class _AddWeightDialog extends StatefulWidget {
  @override
  State<_AddWeightDialog> createState() => _AddWeightDialogState();
}

class _AddWeightDialogState extends State<_AddWeightDialog> {
  final _weight = TextEditingController();
  DateTime _date = DateTime.now();
  String? _error;

  @override
  void dispose() {
    _weight.dispose();
    super.dispose();
  }

  void _submit() {
    final kg = double.tryParse(_weight.text.trim());
    if (kg == null || kg <= 0 || kg > 200) {
      setState(() => _error = 'Enter a weight in kg (0–200)');
      return;
    }
    Navigator.of(context).pop(WeightEntry(date: _date, weightKg: kg));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add weight'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _weight,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            autofocus: true,
            decoration: InputDecoration(
              labelText: 'Weight (kg)',
              errorText: _error,
              suffixText: 'kg',
            ),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 12),
          DateField(
            label: 'Measured on',
            value: _date,
            lastDate: DateTime.now(),
            onChanged: (d) => setState(() => _date = d),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Add')),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label,
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ],
    );
  }
}

Widget _sectionLabel(BuildContext context, String text) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
      child: Text(text,
          style: Theme.of(context)
              .textTheme
              .titleSmall
              ?.copyWith(color: Theme.of(context).colorScheme.primary)),
    );
