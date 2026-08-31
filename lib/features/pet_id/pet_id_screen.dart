import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/constants/analytics_events.dart';
import '../../core/services/analytics_service.dart';
import '../../core/services/firestore_service.dart';
import '../../core/services/pet_id_cache.dart';
import '../../shared/widgets/common.dart';
import 'pet_id_card_view.dart';

/// Digital Pet ID (spec 5.8). Loads live data when online (caching it), and
/// falls back to the cached card so it renders fully offline.
class PetIdScreen extends StatefulWidget {
  final String petId;
  const PetIdScreen({super.key, required this.petId});

  @override
  State<PetIdScreen> createState() => _PetIdScreenState();
}

class _PetIdScreenState extends State<PetIdScreen> {
  final _cardKey = GlobalKey();
  late Future<PetCardData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AnalyticsService>().log(AnalyticsEvents.petIdViewed);
    });
  }

  Future<PetCardData> _load() async {
    final db = context.read<FirestoreService>();
    final cache = context.read<PetIdCache>();
    try {
      final pet = await db.getPet(widget.petId);
      if (pet == null) throw StateError('Pet not found');
      final vaccinations = await db.getVaccinations(widget.petId);
      // The treating clinic brands the card; a pet not yet at a clinic simply
      // shows no clinic line.
      final clinic =
          pet.clinicId == null ? null : await db.getClinic(pet.clinicId!);
      final data = PetCardData.fromPet(pet, vaccinations, clinic: clinic);
      await cache.save(widget.petId, data.toJson());
      // Heal the public share card for pets created before mirroring existed
      // (fire-and-forget; syncPublicCard never throws).
      db.syncPublicCard(widget.petId);
      return data;
    } catch (e) {
      final cached = await cache.load(widget.petId);
      if (cached != null) return PetCardData.fromJson(cached);
      rethrow;
    }
  }

  Future<void> _share(PetCardData data) async {
    final analytics = context.read<AnalyticsService>();
    final url = data.shareUrl;
    if (url == null) {
      showSnack(context, 'This card has no share link yet.');
      return;
    }
    await SharePlus.instance.share(
      ShareParams(text: '${data.name}’s pet health card: $url'),
    );
    await analytics.log(AnalyticsEvents.petIdShared);
  }

  Future<void> _download() async {
    final analytics = context.read<AnalyticsService>();
    try {
      final boundary = _cardKey.currentContext!.findRenderObject()
          as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);
      final bytes = byteData!.buffer.asUint8List();
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(bytes,
                mimeType: 'image/png', name: 'pet_id_card.png'),
          ],
        ),
      );
      await analytics.log(AnalyticsEvents.petIdDownloaded);
    } catch (e) {
      if (mounted) showSnack(context, 'Could not export image: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Digital Pet ID')),
      body: FutureBuilder<PetCardData>(
        future: _future,
        builder: (context, snap) {
          if (snap.hasError) {
            return const EmptyView(
              icon: Icons.wifi_off,
              message:
                  'Card unavailable offline.\nOpen it once while online to cache it.',
            );
          }
          if (!snap.hasData) return const LoadingView();
          final data = snap.data!;
          final scheme = Theme.of(context).colorScheme;
          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Entrance(
                  child: Column(
                    children: [
                      RepaintBoundary(
                        key: _cardKey,
                        child: PetIdCardView(data: data),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _share(data),
                              icon: const Icon(Icons.share_outlined, size: 18),
                              label: const Text('Share'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: _download,
                              icon: const Icon(Icons.download_outlined,
                                  size: 18),
                              label: const Text('Download'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.offline_bolt_outlined,
                              size: 14, color: scheme.onSurfaceVariant),
                          const SizedBox(width: 6),
                          Text(
                            'Available offline once viewed',
                            style: TextStyle(
                              fontSize: 12,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
