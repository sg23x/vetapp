import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/analytics_events.dart';
import '../../core/models/report.dart';
import '../../core/models/second_opinion_request.dart';
import '../../core/routing/routes.dart';
import '../../core/services/analytics_service.dart';
import '../../core/services/firestore_service.dart';
import '../../core/state/auth_controller.dart';
import '../../core/utils/date_format.dart';
import '../../shared/widgets/common.dart';

/// Staff writes a second opinion on the reviewed report (v1.1 §4.3).
class VetSecondOpinionDetailScreen extends StatefulWidget {
  final String requestId;
  const VetSecondOpinionDetailScreen({super.key, required this.requestId});
  @override
  State<VetSecondOpinionDetailScreen> createState() =>
      _VetSecondOpinionDetailScreenState();
}

class _VetSecondOpinionDetailScreenState
    extends State<VetSecondOpinionDetailScreen> {
  final _opinion = TextEditingController();
  SecondOpinionRequest? _req;
  Report? _report;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _opinion.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final db = context.read<FirestoreService>();
    final auth = context.read<AuthController>();
    try {
      final req = await db.getSecondOpinion(widget.requestId);
      final report =
          req == null ? null : await db.getReport(req.reportId);
      if (req != null && req.opinionText.isNotEmpty) {
        _opinion.text = req.opinionText;
      }
      // Claim it for review on first open.
      if (req != null &&
          req.status == SecondOpinionRequest.statusRequested &&
          auth.user != null) {
        await db.markSecondOpinionInReview(req.requestId, auth.user!.uid);
      }
      if (mounted) {
        setState(() {
          _req = req;
          _report = report;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        showSnack(context, 'Could not load: $e');
      }
    }
  }

  Future<void> _openReport() async {
    final url = _report?.fileUrl;
    if (url == null || url.isEmpty) return;
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) showSnack(context, 'Could not open the report');
    }
  }

  Future<void> _submit() async {
    final req = _req;
    if (req == null) return;
    final text = _opinion.text.trim();
    if (text.isEmpty) {
      showSnack(context, 'Write your opinion first');
      return;
    }
    final db = context.read<FirestoreService>();
    final auth = context.read<AuthController>();
    final analytics = context.read<AnalyticsService>();
    setState(() => _busy = true);
    try {
      await db.submitSecondOpinion(
        id: req.requestId,
        opinionText: text,
        vetId: auth.user!.uid,
      );
      await analytics.log(AnalyticsEvents.secondOpinionCompleted);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showSnack(context, 'Could not submit: $e');
      return;
    }
    if (mounted) popOrGo(context, Routes.vetSecondOpinions);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: LoadingView());
    final req = _req;
    if (req == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyView(
            icon: Icons.error_outline, message: 'Request not found.'),
      );
    }
    final done = req.isCompleted;
    return Scaffold(
      appBar: AppBar(title: const Text('Second Opinion')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          InfoRow(label: 'Requested', value: fmtDate(req.requestedAt)),
          InfoRow(label: 'Status', value: req.status),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _report == null ? null : _openReport,
            icon: const Icon(Icons.description_outlined),
            label: Text(_report == null
                ? 'Report unavailable'
                : 'Open report (${_report!.type})'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => context.push(Routes.vetPet(req.petId)),
            icon: const Icon(Icons.pets),
            label: const Text('Open pet history'),
          ),
          const Divider(height: 32),
          Text('Your opinion',
              style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          TextField(
            controller: _opinion,
            enabled: !done,
            minLines: 5,
            maxLines: 12,
            decoration: const InputDecoration(
              hintText: 'Additional professional opinion on this report…',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 16),
          if (!done)
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Submit opinion'),
            )
          else
            Text('Submitted ${fmtDate(req.completedAt)}.',
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}
