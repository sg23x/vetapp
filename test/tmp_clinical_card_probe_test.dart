// TEMPORARY probe (deleted after run): reproduces the claimed _ClinicalCard
// title-row overflow. The card build method is copied VERBATIM from
// lib/features/health/clinical_tabs.dart (_ClinicalCard, lines 194-251) since
// the class is library-private. Ambient context matches production exactly:
// Scaffold body -> ListView(padding fromLTRB(16,14,16,96)) -> Card
// (theme margin: zero). Real bundled Manrope/Fraunces fonts are loaded so
// text measurement matches production.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';
import 'package:petapp/core/theme/app_theme.dart';
import 'package:petapp/shared/due_status.dart';
import 'package:petapp/shared/widgets/common.dart';

Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      final bytes = File('assets/fonts/$f').readAsBytesSync();
      loader.addFont(Future.value(bytes.buffer.asByteData()));
    }
    await loader.load();
  }

  await load('Manrope', [
    'Manrope-Regular.ttf',
    'Manrope-Medium.ttf',
    'Manrope-SemiBold.ttf',
    'Manrope-Bold.ttf',
  ]);
  await load('Fraunces', ['Fraunces-SemiBold.ttf', 'Fraunces-Bold.ttf']);
}

/// Verbatim copy of _ClinicalCard from clinical_tabs.dart.
class ClinicalCardCopy extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final DateTime? nextDue;
  final bool isOwnerReported;
  final bool verified;
  final Widget? verify;
  const ClinicalCardCopy({
    super.key,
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

void main() {
  setUpAll(_loadFonts);

  Future<void> probe(
    WidgetTester tester, {
    required double width,
    required int overdueDays,
    required bool ownerReported,
    required bool verified,
    String title = 'Rabies',
  }) async {
    final nextDue = DateTime.now().subtract(Duration(days: overdueDays));
    final errors = <FlutterErrorDetails>[];
    final oldOnError = FlutterError.onError;
    FlutterError.onError = errors.add;

    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    try {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
              children: [
                ClinicalCardCopy(
                  icon: Icons.vaccines_outlined,
                  title: title,
                  subtitle: 'Given 01 Jan 2025 · next due 01 Jul 2025',
                  nextDue: nextDue,
                  isOwnerReported: ownerReported,
                  verified: verified,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
    } finally {
      FlutterError.onError = oldOnError;
    }

    final pillSize = tester.getSize(find.byType(StatusPill));
    final badgeFinder = find.byType(SourceBadge);
    final badgeSize = tester.getSize(badgeFinder);
    final label = dueRelativeLabel(nextDue);

    final overflowLines = errors
        .where((e) => e.toString().contains('overflowed'))
        .map((e) => e.exceptionAsString().split('\n').first.trim())
        .toList();
    // ignore: avoid_print
    print('WIDTH=$width days=$overdueDays owner=$ownerReported '
        'verified=$verified label="$label" pill=${pillSize.width.toStringAsFixed(1)} '
        'badge=${badgeSize.width.toStringAsFixed(1)} -> '
        '${overflowLines.isEmpty ? 'NO OVERFLOW' : overflowLines.join(' | ')}');
    for (final e
        in errors.where((e) => !e.toString().contains('overflowed'))) {
      // ignore: avoid_print
      print('WIDTH=$width OTHER ERROR: ${e.exceptionAsString()}');
    }
  }

  for (final width in [320.0, 330.0, 340.0, 350.0, 355.0, 360.0, 375.0]) {
    testWidgets('owner-reported unverified, 365d overdue @ $width', (t) async {
      await probe(t,
          width: width, overdueDays: 365, ownerReported: true, verified: false);
    });
  }

  testWidgets('owner-reported unverified, 123d overdue @ 320', (t) async {
    await probe(t,
        width: 320, overdueDays: 123, ownerReported: true, verified: false);
  });
  testWidgets('owner-reported unverified, 45d overdue @ 320', (t) async {
    await probe(t,
        width: 320, overdueDays: 45, ownerReported: true, verified: false);
  });
  testWidgets('control: clinic-entered (no badge), 365d overdue @ 320',
      (t) async {
    await probe(t,
        width: 320, overdueDays: 365, ownerReported: false, verified: true);
  });
}
