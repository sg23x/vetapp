import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/constants/analytics_events.dart';
import '../../core/constants/app_copy.dart';
import '../../core/constants/features.dart';
import '../../core/models/pet.dart';
import '../../core/routing/routes.dart';
import '../../core/services/analytics_service.dart';
import '../../core/services/firestore_service.dart';
import '../../core/services/storage_service.dart';
import '../../core/state/auth_controller.dart';
import '../../core/utils/converters.dart';
import '../../core/utils/date_format.dart';
import '../../shared/image_pick.dart';
import '../../shared/widgets/common.dart';

/// Add or edit a pet (spec 5.4). [existing] is null when adding.
class PetFormScreen extends StatefulWidget {
  final Pet? existing;
  const PetFormScreen({super.key, this.existing});

  @override
  State<PetFormScreen> createState() => _PetFormScreenState();
}

class _PetFormScreenState extends State<PetFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _breed;
  late final TextEditingController _microchip;
  late final TextEditingController _rabiesTag;

  String _species = FormOptions.species.first;
  String? _sex;
  DateTime? _dob;
  Uint8List? _newPhotoBytes;
  String _newPhotoCt = 'image/jpeg';
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final p = widget.existing;
    _name = TextEditingController(text: p?.name ?? '');
    _breed = TextEditingController(text: p?.breed ?? '');
    _microchip = TextEditingController(text: p?.microchipNumber ?? '');
    _rabiesTag = TextEditingController(text: p?.rabiesTagNumber ?? '');
    if (p != null) {
      if (FormOptions.species.contains(p.species)) _species = p.species;
      if (FormOptions.sexes.contains(p.sex)) _sex = p.sex;
      _dob = p.dob;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _breed.dispose();
    _microchip.dispose();
    _rabiesTag.dispose();
    super.dispose();
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dob ?? DateTime(now.year - 1, now.month, now.day),
      firstDate: DateTime(now.year - 40),
      lastDate: now,
    );
    if (!mounted) return;
    if (picked != null) setState(() => _dob = picked);
  }

  Future<void> _pickPhoto() async {
    if (!kUploadsEnabled) {
      showSnack(context, '$kUploadsDisabledMessage You can add a photo later.');
      return;
    }
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (_) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Take photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    final picked = await pickImage(source: source);
    if (!mounted) return;
    if (picked != null) {
      setState(() {
        _newPhotoBytes = picked.bytes;
        _newPhotoCt = picked.contentType;
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final db = context.read<FirestoreService>();
    final storage = context.read<StorageService>();
    final analytics = context.read<AnalyticsService>();
    final uid = context.read<AuthController>().user!.uid;

    setState(() => _saving = true);
    String destination;
    try {
      if (_isEdit) {
        final petId = widget.existing!.petId;
        String? photoUrl;
        if (_newPhotoBytes != null) {
          photoUrl = await storage.uploadPetPhoto(
              petId: petId, bytes: _newPhotoBytes!, contentType: _newPhotoCt);
        }
        await db.updatePet(petId, {
          'name': _name.text.trim(),
          'species': _species,
          'breed': _breed.text.trim(),
          'sex': _sex ?? '',
          'dob': dateToTs(_dob),
          'microchipNumber': _nullIfEmpty(_microchip.text),
          'rabiesTagNumber': _nullIfEmpty(_rabiesTag.text),
          'photoUrl': ?photoUrl,
        });
        destination = Routes.petDashboard(petId);
      } else {
        final petId = await db.addPet(
          ownerId: uid,
          name: _name.text.trim(),
          species: _species,
          breed: _breed.text.trim(),
          sex: _sex ?? '',
          dob: _dob,
          microchipNumber: _nullIfEmpty(_microchip.text),
          rabiesTagNumber: _nullIfEmpty(_rabiesTag.text),
        );
        destination = Routes.home;
        // The pet is saved. Photo upload and analytics must NOT turn a
        // successful save into an error (which would invite a duplicate pet on
        // retry) — keep them non-fatal.
        if (_newPhotoBytes != null) {
          try {
            final url = await storage.uploadPetPhoto(
                petId: petId, bytes: _newPhotoBytes!, contentType: _newPhotoCt);
            await db.setPetPhoto(petId, url);
          } catch (_) {
            if (mounted) {
              showSnack(context, 'Pet saved. The photo could not be uploaded.');
            }
          }
        }
        await analytics.log(AnalyticsEvents.petAdded, {'species': _species});
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showSnack(context, 'Could not save: $e');
      return;
    }
    if (mounted) popOrGo(context, destination);
  }

  static String? _nullIfEmpty(String s) => s.trim().isEmpty ? null : s.trim();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit Pet' : 'Add Pet')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Center(
                child: GestureDetector(
                  onTap: _pickPhoto,
                  child: Stack(
                    children: [
                      Container(
                        height: 112,
                        width: 112,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            colors: [Color(0xFF57BA9B), Color(0xFF1D7A5D)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          border: Border.all(
                            color: scheme.outlineVariant
                                .withValues(alpha: 0.6),
                            width: 2,
                          ),
                          image: _newPhotoBytes != null
                              ? DecorationImage(
                                  image: MemoryImage(_newPhotoBytes!),
                                  fit: BoxFit.cover)
                              : (widget.existing?.photoUrl != null &&
                                      widget.existing!.photoUrl!.isNotEmpty
                                  ? DecorationImage(
                                      image: NetworkImage(
                                          widget.existing!.photoUrl!),
                                      fit: BoxFit.cover)
                                  : null),
                        ),
                        child: (_newPhotoBytes == null &&
                                (widget.existing?.photoUrl ?? '').isEmpty)
                            ? const Icon(Icons.pets_rounded,
                                color: Colors.white, size: 44)
                            : null,
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          height: 36,
                          width: 36,
                          decoration: BoxDecoration(
                            color: scheme.primary,
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: scheme.surface, width: 2.5),
                          ),
                          child: Icon(Icons.photo_camera_outlined,
                              size: 17, color: scheme.onPrimary),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Center(
                child: Text(
                  'Tap to add a photo',
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Name is required' : null,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _species,
                decoration: const InputDecoration(labelText: 'Species'),
                items: FormOptions.species
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (v) => setState(() => _species = v ?? _species),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _breed,
                decoration: const InputDecoration(labelText: 'Breed'),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _sex,
                decoration: const InputDecoration(labelText: 'Sex'),
                items: FormOptions.sexes
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (v) => setState(() => _sex = v),
              ),
              const SizedBox(height: 16),
              InkWell(
                onTap: _pickDob,
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Date of birth',
                    suffixIcon: Icon(Icons.calendar_today),
                  ),
                  child: Text(_dob == null ? 'Not set' : fmtDate(_dob)),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _microchip,
                decoration: const InputDecoration(
                    labelText: 'Microchip number (optional)'),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _rabiesTag,
                decoration: const InputDecoration(
                    labelText: 'Rabies tag number (optional)'),
              ),
              const SizedBox(height: 28),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(_isEdit ? 'Save changes' : 'Add Pet'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
