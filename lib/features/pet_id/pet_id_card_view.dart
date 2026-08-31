import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/constants/app_copy.dart';
import '../../core/models/clinic.dart';
import '../../core/models/pet.dart';
import '../../core/models/vaccination.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_format.dart';
import '../../shared/widgets/common.dart';

/// The data shown on the Digital Pet ID. Serializable so it can be cached for
/// offline display (spec 5.8 / 7.2).
class PetCardData {
  final String name;
  final String species;
  final String breed;
  final DateTime? dob;
  final String? photoUrl;
  final String? microchip;
  final String? rabiesTag;
  final String? shareId;
  final DateTime? rabiesValidTill;
  /// The treating clinic, shown as "Cared for by …" on the card.
  final String? clinicName;
  final String? clinicLogoUrl;

  const PetCardData({
    required this.name,
    required this.species,
    required this.breed,
    this.dob,
    this.photoUrl,
    this.microchip,
    this.rabiesTag,
    this.shareId,
    this.rabiesValidTill,
    this.clinicName,
    this.clinicLogoUrl,
  });

  String get rabiesStatus {
    if (rabiesValidTill == null) return 'Rabies: not recorded';
    final now = DateTime.now();
    return rabiesValidTill!.isAfter(now)
        ? 'Rabies: valid till ${fmtDate(rabiesValidTill)}'
        : 'Rabies: expired ${fmtDate(rabiesValidTill)}';
  }

  String? get shareUrl =>
      shareId == null ? null : '${AppCopy.publicCardBaseUrl}/$shareId';

  factory PetCardData.fromPet(Pet pet, List<Vaccination> vaccinations,
      {Clinic? clinic}) {
    DateTime? rabies;
    for (final v in vaccinations) {
      if (v.vaccineType.toLowerCase().contains('rabies') &&
          v.nextDueDate != null) {
        if (rabies == null || v.nextDueDate!.isAfter(rabies)) {
          rabies = v.nextDueDate;
        }
      }
    }
    return PetCardData(
      name: pet.name,
      species: pet.species,
      breed: pet.breed,
      dob: pet.dob,
      photoUrl: pet.photoUrl,
      microchip: pet.microchipNumber,
      rabiesTag: pet.rabiesTagNumber,
      shareId: pet.shareId,
      rabiesValidTill: rabies,
      clinicName: clinic?.name,
      clinicLogoUrl: clinic?.logoUrl,
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'species': species,
        'breed': breed,
        'dob': dob?.toIso8601String(),
        'photoUrl': photoUrl,
        'microchip': microchip,
        'rabiesTag': rabiesTag,
        'shareId': shareId,
        'rabiesValidTill': rabiesValidTill?.toIso8601String(),
        'clinicName': clinicName,
        'clinicLogoUrl': clinicLogoUrl,
      };

  factory PetCardData.fromJson(Map<String, dynamic> j) => PetCardData(
        name: j['name'] ?? '',
        species: j['species'] ?? '',
        breed: j['breed'] ?? '',
        dob: _parse(j['dob']),
        photoUrl: j['photoUrl'],
        microchip: j['microchip'],
        rabiesTag: j['rabiesTag'],
        shareId: j['shareId'],
        rabiesValidTill: _parse(j['rabiesValidTill']),
        clinicName: j['clinicName'],
        clinicLogoUrl: j['clinicLogoUrl'],
      );

  static DateTime? _parse(dynamic v) =>
      v is String ? DateTime.tryParse(v) : null;
}

/// Visually distinct Pet ID card. Reused by the owner screen and the public
/// web view. Painted on a fixed deep-pine gradient (independent of the app
/// theme) so the card — and its PNG export — looks identical everywhere.
class PetIdCardView extends StatelessWidget {
  final PetCardData data;
  const PetIdCardView({super.key, required this.data});

  static const _onCard = Colors.white;
  static const _muted = Color(0xCCFFFFFF);
  static const _faint = Color(0x99FFFFFF);

  @override
  Widget build(BuildContext context) {
    final rabiesValid =
        data.rabiesValidTill != null && data.rabiesValidTill!.isAfter(DateTime.now());
    final rabiesTint = data.rabiesValidTill == null
        ? _muted
        : (rabiesValid ? const Color(0xFFB9F0D4) : const Color(0xFFFFC9BE));
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          colors: [
            AppTheme.pineDeepest,
            AppTheme.pineDeep,
            Color(0xFF1D7A5D),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.pineDeepest.withValues(alpha: 0.35),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        painter: PawPatternPainter(color: Colors.white.withValues(alpha: 0.05)),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    height: 30,
                    width: 30,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Icon(Icons.pets_rounded,
                        color: _onCard, size: 16),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    AppCopy.petIdTitle.toUpperCase(),
                    style: const TextStyle(
                      color: _onCard,
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                      letterSpacing: 1.6,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    AppCopy.petIdSubtitle,
                    style: const TextStyle(color: _faint, fontSize: 11),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    height: 84,
                    width: 84,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.15),
                      border: Border.all(
                          color: Colors.white.withValues(alpha: 0.7),
                          width: 2.5),
                      image: (data.photoUrl != null &&
                              data.photoUrl!.isNotEmpty)
                          ? DecorationImage(
                              image:
                                  CachedNetworkImageProvider(data.photoUrl!),
                              fit: BoxFit.cover,
                            )
                          : null,
                    ),
                    child: (data.photoUrl == null || data.photoUrl!.isEmpty)
                        ? const Icon(Icons.pets_rounded,
                            color: _onCard, size: 36)
                        : null,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          data.name,
                          style: const TextStyle(
                            color: _onCard,
                            fontFamily: AppTheme.displayFont,
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          [data.species, if (data.breed.isNotEmpty) data.breed]
                              .join(' · '),
                          style: const TextStyle(
                              color: _muted,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Born ${fmtDate(data.dob)}',
                          style:
                              const TextStyle(color: _faint, fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(height: 1, color: Colors.white.withValues(alpha: 0.18)),
              const SizedBox(height: 14),
              _row('MICROCHIP', data.microchip),
              _row('RABIES TAG', data.rabiesTag),
              const SizedBox(height: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color: Colors.white.withValues(alpha: 0.2)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      data.rabiesValidTill == null
                          ? Icons.shield_outlined
                          : (rabiesValid
                              ? Icons.verified_user_outlined
                              : Icons.gpp_maybe_outlined),
                      size: 15,
                      color: rabiesTint,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      data.rabiesStatus,
                      style: TextStyle(
                        color: rabiesTint,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              if (data.shareUrl != null) ...[
                const SizedBox(height: 20),
                Center(
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: QrImageView(
                          data: data.shareUrl!,
                          size: 124,
                          padding: EdgeInsets.zero,
                          eyeStyle: const QrEyeStyle(
                            eyeShape: QrEyeShape.square,
                            color: AppTheme.pineDeepest,
                          ),
                          dataModuleStyle: const QrDataModuleStyle(
                            dataModuleShape: QrDataModuleShape.square,
                            color: AppTheme.pineDeepest,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Scan to view this card',
                        style: TextStyle(color: _faint, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ],
              if ((data.clinicName ?? '').trim().isNotEmpty) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    if ((data.clinicLogoUrl ?? '').trim().isNotEmpty) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: CachedNetworkImage(
                          imageUrl: data.clinicLogoUrl!,
                          width: 22,
                          height: 22,
                          fit: BoxFit.cover,
                          errorWidget: (_, _, _) => const SizedBox.shrink(),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: Text(
                        'Cared for by ${data.clinicName}',
                        style: const TextStyle(
                          color: _muted,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              Text(
                AppCopy.petIdDisclaimer,
                style: const TextStyle(
                  color: _faint,
                  fontSize: 10,
                  fontStyle: FontStyle.italic,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(String label, String? value) {
    if (value == null || value.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: const TextStyle(
                color: _faint,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: _onCard,
                fontWeight: FontWeight.w600,
                fontSize: 13.5,
                letterSpacing: 0.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
