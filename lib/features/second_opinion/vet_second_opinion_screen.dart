import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/models/second_opinion_request.dart';
import '../../core/routing/routes.dart';
import '../../core/services/firestore_service.dart';
import '../../core/utils/date_format.dart';
import '../../shared/widgets/common.dart';

/// Clinic queue of pending second-opinion requests, oldest first (v1.1 §4.3).
class VetSecondOpinionScreen extends StatelessWidget {
  const VetSecondOpinionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final db = context.read<FirestoreService>();
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Second Opinions')),
      body: StreamBuilder<List<SecondOpinionRequest>>(
        stream: db.streamSecondOpinionQueue(),
        builder: (context, snap) {
          if (snap.hasError) return ErrorView(error: snap.error);
          if (!snap.hasData) return const LoadingView();
          final items = snap.data!;
          if (items.isEmpty) {
            return const EmptyView(
                icon: Icons.fact_check_outlined,
                message: 'No pending second-opinion requests.');
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final r = items[i];
              return Entrance(
                index: i,
                child: Card(
                  child: ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    leading: IconBubble(
                        icon: Icons.assignment_outlined,
                        color: scheme.primary,
                        size: 42),
                    title: const Text('Report review',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(
                      'Requested ${fmtDate(r.requestedAt)} · ${r.status}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () =>
                        context.push(Routes.vetSecondOpinion(r.requestId)),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
