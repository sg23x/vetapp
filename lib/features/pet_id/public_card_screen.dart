import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_copy.dart';
import '../../core/services/firestore_service.dart';
import '../../shared/widgets/common.dart';
import 'pet_id_card_view.dart';

/// Public, read-only Pet ID card (spec 7.4). No login required — reached via
/// the shareId link/QR. Reads the denormalized publicCards/{shareId} snapshot,
/// which Firestore rules expose without auth while pets stay locked down.
class PublicCardScreen extends StatefulWidget {
  final String shareId;
  const PublicCardScreen({super.key, required this.shareId});

  @override
  State<PublicCardScreen> createState() => _PublicCardScreenState();
}

class _PublicCardScreenState extends State<PublicCardScreen> {
  late final Future<PetCardData> _future = _load();

  Future<PetCardData> _load() async {
    final data =
        await context.read<FirestoreService>().getPublicCard(widget.shareId);
    if (data == null) throw StateError('No pet card for this link');
    return PetCardData.fromJson(data);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(AppCopy.petIdTitle)),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: FutureBuilder<PetCardData>(
              future: _future,
              builder: (context, snap) {
                if (snap.hasError) {
                  return const EmptyView(
                    icon: Icons.link_off,
                    message: 'This pet card link is invalid or unavailable.',
                  );
                }
                if (!snap.hasData) return const LoadingView();
                final scheme = Theme.of(context).colorScheme;
                return Entrance(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PetIdCardView(data: snap.data!),
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const BrandMark(size: 26),
                          const SizedBox(width: 8),
                          Text(
                            'Powered by ${AppCopy.appName}',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
