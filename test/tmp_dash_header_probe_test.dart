// TEMP probe (delete after verification): replicates the _Header subtree of
// lib/features/owner/pet_dashboard_screen.dart EXACTLY (same paddings, same
// shared widgets, same styles) and pumps it at common phone widths with the
// real bundled Manrope/Fraunces fonts, capturing RenderFlex overflow errors.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petapp/core/models/pet.dart';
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

/// Verbatim replica of _Header in pet_dashboard_screen.dart.
class HeaderReplica extends StatelessWidget {
  final Pet pet;
  const HeaderReplica({super.key, required this.pet});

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
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Pet _pet(String breed) => Pet(
      petId: 'p1',
      ownerId: 'o1',
      name: 'Milo',
      species: 'Dog',
      breed: breed,
      sex: 'Male',
      dob: DateTime(2023, 3, 1),
    );

void main() {
  setUpAll(_loadFonts);

  test('measure pill text widths (Manrope w600 12px, as inherited)', () {
    // Effective style: pill TextStyle(fontSize 12, w600) merged over the
    // ambient bodyMedium (Manrope, letterSpacing 0). Width-relevant fields:
    const style = TextStyle(
      fontFamily: 'Manrope',
      fontSize: 12,
      fontWeight: FontWeight.w600,
      letterSpacing: 0,
    );
    double w(String s) {
      final tp = TextPainter(
          text: TextSpan(text: s, style: style),
          textDirection: TextDirection.ltr)
        ..layout();
      return tp.width;
    }

    for (final text in [
      'Dog · Labrador Retriever',
      'Dog · German Shorthaired Pointer',
      'Dog · Golden Retriever',
      'Dog · Staffordshire Bull Terrier',
      'Dog · Beagle',
    ]) {
      final tw = w(text);
      // Pill row cap = screen - 32(outer) - 40(hero pad) - 76(avatar)
      //                - 16(gap) - 20(pill pad); row content = 13 + 5 + tw.
      // ignore: avoid_print
      print('TEXT "$text" width=${tw.toStringAsFixed(1)}  '
          'rowContent=${(18 + tw).toStringAsFixed(1)}  '
          'overflow@320=${(18 + tw - (320 - 184)).toStringAsFixed(1)}  '
          'overflow@360=${(18 + tw - (360 - 184)).toStringAsFixed(1)}  '
          'overflow@393=${(18 + tw - (393 - 184)).toStringAsFixed(1)}');
    }
  });

  for (final (width, breed) in <(double, String)>[
    (320.0, 'Labrador Retriever'),
    (360.0, 'Labrador Retriever'),
    (393.0, 'Labrador Retriever'),
    (320.0, 'German Shorthaired Pointer'),
    (360.0, 'German Shorthaired Pointer'),
    (393.0, 'German Shorthaired Pointer'),
    (412.0, 'German Shorthaired Pointer'),
    (320.0, 'Beagle'),
  ]) {
    testWidgets('header at ${width}dp with "$breed"', (tester) async {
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
              body: CustomScrollView(
                slivers: [
                  SliverAppBar(pinned: true, title: Text(_pet(breed).name)),
                  SliverToBoxAdapter(
                      child: Entrance(child: HeaderReplica(pet: _pet(breed)))),
                ],
              ),
            ),
          ),
        );
        await tester.pump(const Duration(seconds: 1));
      } finally {
        FlutterError.onError = oldOnError;
      }

      final overflow =
          errors.where((e) => e.toString().contains('overflowed')).toList();
      if (overflow.isEmpty) {
        // ignore: avoid_print
        print('W=$width "$breed": NO OVERFLOW');
      } else {
        for (final e in overflow) {
          // ignore: avoid_print
          print('W=$width "$breed": ${e.exceptionAsString().split('\n').first}');
        }
        // Identify the overflowing render object's creator chain once.
        final creator = overflow.first
            .toString()
            .split('\n')
            .where((l) =>
                l.contains('creator:') || l.contains('pet_dashboard') ||
                l.contains('tmp_dash_header_probe'))
            .take(4)
            .join(' | ');
        // ignore: avoid_print
        print('   creator: $creator');
      }
      for (final e
          in errors.where((e) => !e.toString().contains('overflowed'))) {
        // ignore: avoid_print
        print('W=$width OTHER: ${e.exceptionAsString().split('\n').first}');
      }
    });
  }
}
