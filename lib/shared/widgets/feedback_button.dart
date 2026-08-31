import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models/staff_member.dart';
import '../../core/services/firestore_service.dart';
import 'common.dart';

/// One-tap bug report / idea, available from both the owner app and the vet
/// panel. Writes to the `feedback` collection an admin reviews weekly.
///
/// [screen] records where the person was when they hit the button, which is
/// usually the single most useful field in a bug report.
class FeedbackButton extends StatelessWidget {
  final String screen;
  final bool compact;
  const FeedbackButton({super.key, required this.screen, this.compact = true});

  static Future<void> open(BuildContext context, String screen) async {
    final result = await showDialog<({String kind, String message})>(
      context: context,
      builder: (_) => _FeedbackDialog(screen: screen),
    );
    if (result == null || !context.mounted) return;
    try {
      await context.read<FirestoreService>().submitFeedback(
            kind: result.kind,
            message: result.message,
            screen: screen,
          );
      if (context.mounted) {
        showSnack(context, 'Thanks — that’s been sent to the team.');
      }
    } catch (e) {
      if (context.mounted) showSnack(context, 'Could not send that: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return IconButton(
        tooltip: 'Report a problem or idea',
        icon: const Icon(Icons.feedback_outlined),
        onPressed: () => open(context, screen),
      );
    }
    return OutlinedButton.icon(
      onPressed: () => open(context, screen),
      icon: const Icon(Icons.feedback_outlined, size: 18),
      label: const Text('Report a problem or idea'),
    );
  }
}

class _FeedbackDialog extends StatefulWidget {
  final String screen;
  const _FeedbackDialog({required this.screen});
  @override
  State<_FeedbackDialog> createState() => _FeedbackDialogState();
}

class _FeedbackDialogState extends State<_FeedbackDialog> {
  final _message = TextEditingController();
  String _kind = 'Bug';

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Text('Tell us what happened'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'Bug', label: Text('Something broke')),
                ButtonSegment(value: 'Idea', label: Text('An idea')),
                ButtonSegment(value: 'Other', label: Text('Other')),
              ],
              selected: {_kind},
              onSelectionChanged: (s) => setState(() => _kind = s.first),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _message,
              autofocus: true,
              maxLines: 5,
              minLines: 3,
              decoration: InputDecoration(
                hintText: _kind == 'Bug'
                    ? 'What were you doing, and what went wrong?'
                    : 'What would make this easier?',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'We’ll also record which screen you were on (${widget.screen}). '
              'Nothing about your pets’ records is included.',
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final text = _message.text.trim();
            if (text.isEmpty) return;
            Navigator.pop(context, (kind: _kind, message: text));
          },
          child: const Text('Send'),
        ),
      ],
    );
  }
}

/// Admin inbox for everything the feedback button collects.
class AdminFeedbackScreen extends StatefulWidget {
  const AdminFeedbackScreen({super.key});
  @override
  State<AdminFeedbackScreen> createState() => _AdminFeedbackScreenState();
}

class _AdminFeedbackScreenState extends State<AdminFeedbackScreen> {
  String _filter = 'open'; // open | all | bug

  bool _matches(FeedbackReport f) {
    if (_filter == 'open') return f.isOpen;
    if (_filter == 'bug') return f.isBug;
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final db = context.read<FirestoreService>();
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Feedback')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: StreamBuilder<List<FeedbackReport>>(
            stream: db.streamFeedback(),
            builder: (context, snap) {
              if (snap.hasError) return ErrorView(error: snap.error);
              if (!snap.hasData) return const LoadingView();
              final shown = snap.data!.where(_matches).toList();
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'open', label: Text('Open')),
                        ButtonSegment(value: 'bug', label: Text('Bugs')),
                        ButtonSegment(value: 'all', label: Text('All')),
                      ],
                      selected: {_filter},
                      onSelectionChanged: (s) =>
                          setState(() => _filter = s.first),
                    ),
                  ),
                  Expanded(
                    child: shown.isEmpty
                        ? const EmptyView(
                            icon: Icons.inbox_outlined,
                            message: 'Nothing here yet.')
                        : ListView.separated(
                            padding:
                                const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            itemCount: shown.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, i) {
                              final f = shown[i];
                              return Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          StatusPill(
                                            label: f.kind,
                                            color: f.isBug
                                                ? scheme.error
                                                : scheme.primary,
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            '${f.actorLabel} · ${f.actorRole}'
                                            '${f.screen.isEmpty ? '' : ' · ${f.screen}'}',
                                            style: TextStyle(
                                                fontSize: 12,
                                                color:
                                                    scheme.onSurfaceVariant),
                                          ),
                                          const Spacer(),
                                          if (f.isOpen)
                                            TextButton(
                                              onPressed: () => db
                                                  .setFeedbackStatus(
                                                      f.id, 'Done'),
                                              child: const Text('Mark done'),
                                            )
                                          else
                                            Text('Done',
                                                style: TextStyle(
                                                    fontSize: 12,
                                                    color: scheme
                                                        .onSurfaceVariant)),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(f.message),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
