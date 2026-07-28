// TEMPORARY probe (delete after run): reproduces the fact-pill overflow claim
// in lib/features/owner/pet_dashboard_screen.dart _Header.
// The subtree below is copied verbatim from _Header.build (lines 71-139),
// with pet.* fields inlined; HeroPanel/PetAvatar/accents/theme are the REAL
// app implementations, and the real bundled Manrope/Fraunces fonts are loaded.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petapp/core/theme/app_theme.dart';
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
    'Manrope-ExtraBold.ttf',
  ]);
  await load('Fraunces', ['Fraunces-SemiBold.ttf', 'Fraunces-Bold.ttf']);
}

/// Verbatim copy of _Header.build with pet fields parameterized.
class HeaderCopy extends StatelessWidget {
  final String name;
  final String species;
  final String breed;
  final String ageLabel;
  final String sex;
  const HeaderCopy({
    super.key,
    required this.name,
    required this.species,
    required this.breed,
    required this.ageLabel,
    required this.sex,
  });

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
            PetAvatar(photoUrl: null, radius: 38, species: species),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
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
                          [species, if (breed.isNotEmpty) breed].join(' · ')),
                      fact(Icons.cake_outlined, ageLabel),
                      if (sex.isNotEmpty)
                        fact(
                            sex == 'Male'
                                ? Icons.male_rounded
                                : Icons.female_rounded,
                            sex),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

double _textWidth(String text, TextStyle style) {
  final tp = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
  )..layout();
  return tp.width;
}

void main() {
  setUpAll(_loadFonts);

  test('intrinsic pill-text widths with real Manrope w600 12', () {
    const style = TextStyle(
      fontFamily: 'Manrope',
      fontSize: 12,
      fontWeight: FontWeight.w600,
    );
    for (final s in [
      'Dog · Labrador Retriever',
      'Dog · Golden Retriever',
      'Dog · German Shorthaired Pointer',
      'Cat · Beagle',
      'Dog · Beagle',
    ]) {
      final w = _textWidth(s, style);
      // Pill overflows when textWidth > screen - 202.
      // ignore: avoid_print
      print('TEXT "$s" width=$w  -> overflows below screen '
          'width ${w + 202}dp');
    }
  });

  const breeds = [
    'Beagle',
    'Labrador Retriever',
    'Golden Retriever',
    'German Shorthaired Pointer',
  ];

  for (final width in [320.0, 360.0, 375.0, 393.0, 412.0]) {
    for (final breed in breeds) {
      testWidgets('header at ${width}dp breed=$breed', (tester) async {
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
                body: Align(
                  alignment: Alignment.topCenter,
                  child: HeaderCopy(
                    name: 'Milo',
                    species: 'Dog',
                    breed: breed,
                    ageLabel: '2 yr',
                    sex: 'Male',
                  ),
                ),
              ),
            ),
          );
          await tester.pump(const Duration(seconds: 1));
        } finally {
          FlutterError.onError = oldOnError;
        }

        final overflows = errors
            .where((e) => e.toString().contains('overflowed'))
            .map((e) => e.exceptionAsString().split('\n').first)
            .toList();
        // ignore: avoid_print
        print(overflows.isEmpty
            ? 'WIDTH=$width BREED="$breed": NO OVERFLOW'
            : 'WIDTH=$width BREED="$breed": ${overflows.join(' | ')}');
      });
    }
  }
}
