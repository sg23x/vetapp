import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_copy.dart';
import '../../core/models/clinic.dart';
import '../../core/routing/routes.dart';
import '../../core/services/firestore_service.dart';
import '../../core/state/auth_controller.dart';
import '../../shared/widgets/common.dart';

/// Clinic onboarding kit — the setup checklist and the waiting-room poster.
///
/// This doubles as the internal runbook: a written record of how a clinic gets
/// going, which is the mitigation for the key-person risk of everything living
/// in two founders' heads.
class ClinicSetupScreen extends StatefulWidget {
  const ClinicSetupScreen({super.key});
  @override
  State<ClinicSetupScreen> createState() => _ClinicSetupScreenState();
}

class _ChecklistItem {
  final String key;
  final String title;
  final String detail;
  final String? route;
  const _ChecklistItem(this.key, this.title, this.detail, {this.route});
}

class _ClinicSetupScreenState extends State<ClinicSetupScreen> {
  static const _items = <_ChecklistItem>[
    _ChecklistItem(
      'profile',
      'Check your clinic details',
      'Your clinic’s name appears on every owner’s pet record and on their Pet '
          'ID card. Make sure it reads the way you want to be seen.',
    ),
    _ChecklistItem(
      'team',
      'Add your reception staff',
      'Share the invite code so whoever books appointments has their own login. '
          'Receptionists can add and edit records but cannot delete them.',
      route: Routes.vetTeam,
    ),
    _ChecklistItem(
      'first-pet',
      'Enter one real patient end to end',
      'Add a pet, record today’s visit, and give a vaccination with a next-due '
          'date. Time yourself — if it takes more than a minute, tell us which '
          'part was slow.',
    ),
    _ChecklistItem(
      'poster',
      'Print the waiting-room poster',
      'Owners scan the QR code to get the app. Put it where people wait, not '
          'behind the counter.',
    ),
    _ChecklistItem(
      'offer',
      'Offer enrolment to every OPD patient',
      'The habit matters more than the technology. Ask every owner at checkout: '
          '"shall I put your pet’s records on the app?"',
    ),
    _ChecklistItem(
      'daily',
      'Do a daily entry check for the first fortnight',
      'At close of day, confirm the visits you saw are in the app. Entry that '
          'decays in week two never recovers on its own.',
    ),
  ];

  Set<String> _done = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (mounted) {
        setState(() =>
            _done = (prefs.getStringList('clinic_setup_done') ?? []).toSet());
      }
    } catch (_) {
      // Checklist ticks are a local convenience; not worth an error state.
    }
  }

  Future<void> _toggle(String key) async {
    setState(() {
      _done.contains(key) ? _done.remove(key) : _done.add(key);
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('clinic_setup_done', _done.toList());
    } catch (_) {
      // Ignore: the tick still shows for this session.
    }
  }

  /// Builds the printable poster. The QR points at the app itself, not at a
  /// pet — this is the "get the app" poster for the waiting room.
  Future<void> _printPoster(Clinic? clinic) async {
    final clinicName = clinic?.name ?? 'Our clinic';
    final link = AppCopy.publicCardBaseUrl.replaceFirst('/id', '');
    final qr = await QrPainter(
      data: link,
      version: QrVersions.auto,
      gapless: true,
    ).toImageData(600);

    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (context) => pw.Padding(
          padding: const pw.EdgeInsets.all(48),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Text(
                clinicName,
                style: pw.TextStyle(
                    fontSize: 30, fontWeight: pw.FontWeight.bold),
                textAlign: pw.TextAlign.center,
              ),
              pw.SizedBox(height: 10),
              pw.Text(
                'Your pet’s health record, on your phone',
                style: const pw.TextStyle(fontSize: 19),
                textAlign: pw.TextAlign.center,
              ),
              pw.SizedBox(height: 34),
              if (qr != null)
                pw.Container(
                  padding: const pw.EdgeInsets.all(16),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(width: 1.4),
                    borderRadius: pw.BorderRadius.circular(14),
                  ),
                  child: pw.Image(
                    pw.MemoryImage(qr.buffer.asUint8List()),
                    width: 250,
                    height: 250,
                  ),
                ),
              pw.SizedBox(height: 30),
              pw.Text('Scan to get started',
                  style: pw.TextStyle(
                      fontSize: 20, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 22),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  for (final line in const [
                    'See every vaccination, medicine and visit in one place',
                    'Get a reminder before anything falls due',
                    'Carry a Digital Pet ID with a scannable QR code',
                    'Ask us for an appointment without phoning',
                  ])
                    pw.Padding(
                      padding: const pw.EdgeInsets.only(bottom: 9),
                      child: pw.Row(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text('•  ',
                              style: const pw.TextStyle(fontSize: 15)),
                          pw.Expanded(
                            child: pw.Text(line,
                                style: const pw.TextStyle(fontSize: 15)),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              pw.Spacer(),
              pw.Text(
                'Ask at reception and we’ll set it up for you.',
                style: pw.TextStyle(
                    fontSize: 14, fontStyle: pw.FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
    );
    await Printing.layoutPdf(onLayout: (_) => doc.save());
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final db = context.read<FirestoreService>();
    final scheme = Theme.of(context).colorScheme;
    final clinicId = auth.clinicId;

    return Scaffold(
      appBar: AppBar(title: const Text('Getting started')),
      body: FutureBuilder<Clinic?>(
        future: clinicId == null ? Future.value(null) : db.getClinic(clinicId),
        builder: (context, snap) {
          final clinic = snap.data;
          final doneCount = _done.length;
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                children: [
                  Entrance(
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Row(
                          children: [
                            IconBubble(
                                icon: Icons.checklist_rounded,
                                color: scheme.primary,
                                size: 42),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '$doneCount of ${_items.length} done',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 17),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'Work through these in your first week. '
                                    'Ticks are saved on this device.',
                                    style: TextStyle(
                                        fontSize: 12.5,
                                        color: scheme.onSurfaceVariant),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  for (var i = 0; i < _items.length; i++) ...[
                    Entrance(
                      index: i,
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(6, 6, 14, 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Checkbox(
                                value: _done.contains(_items[i].key),
                                onChanged: (_) => _toggle(_items[i].key),
                              ),
                              Expanded(
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _items[i].title,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          decoration:
                                              _done.contains(_items[i].key)
                                                  ? TextDecoration.lineThrough
                                                  : null,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        _items[i].detail,
                                        style: TextStyle(
                                            fontSize: 13,
                                            height: 1.45,
                                            color: scheme.onSurfaceVariant),
                                      ),
                                      if (_items[i].key == 'poster') ...[
                                        const SizedBox(height: 10),
                                        OutlinedButton.icon(
                                          onPressed: () =>
                                              _printPoster(clinic),
                                          icon: const Icon(
                                              Icons.print_outlined, size: 18),
                                          label:
                                              const Text('Print the poster'),
                                        ),
                                      ],
                                      if (_items[i].route != null) ...[
                                        const SizedBox(height: 10),
                                        OutlinedButton.icon(
                                          onPressed: () =>
                                              context.push(_items[i].route!),
                                          icon: const Icon(
                                              Icons.arrow_forward, size: 18),
                                          label: const Text('Open'),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
