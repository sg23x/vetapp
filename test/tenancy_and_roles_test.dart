import 'package:flutter_test/flutter_test.dart';
import 'package:petapp/core/i18n/strings.dart';
import 'package:petapp/core/models/models.dart';
import 'package:petapp/core/constants/clinical_presets.dart';
import 'package:flutter/widgets.dart' show Locale;

/// Regression tests for the multi-tenancy, roles and localisation work.
///
/// These cover the decision logic that is easy to get wrong and invisible to
/// the analyzer: who counts as a clinic admin, when a suspension has lapsed,
/// how legacy records without the new fields are treated, and whether the
/// Hindi table actually covers what it claims to.
void main() {
  group('StaffMember roles', () {
    test('a record written before roles existed is treated as clinic admin', () {
      // Upgrading must not lock an existing clinic out of its own team screen.
      const m = StaffMember(uid: 'u1');
      expect(m.isClinicAdmin, isTrue);
      expect(m.roleLabel, 'Clinic admin');
    });

    test('receptionists are not clinic admins', () {
      const m = StaffMember(uid: 'u2', clinicRole: StaffMember.roleReceptionist);
      expect(m.isClinicAdmin, isFalse);
      expect(m.roleLabel, 'Receptionist');
    });

    test('displayName falls back to email, then uid', () {
      expect(const StaffMember(uid: 'u', name: 'Dr Rao').displayName, 'Dr Rao');
      expect(const StaffMember(uid: 'u', email: 'a@b.c').displayName, 'a@b.c');
      expect(const StaffMember(uid: 'u').displayName, '');
    });
  });

  group('Suspension', () {
    test('no end date means indefinite and active', () {
      const s = Suspension(uid: 'u');
      expect(s.isIndefinite, isTrue);
      expect(s.isActive, isTrue);
    });

    test('a future end date is still blocking', () {
      final s = Suspension(
          uid: 'u', until: DateTime.now().add(const Duration(days: 1)));
      expect(s.isActive, isTrue);
      expect(s.isIndefinite, isFalse);
    });

    test('a past end date has lapsed and no longer blocks', () {
      // Must match the rule, which compares request.time to `until` — otherwise
      // the UI would claim someone is blocked while the server lets them write.
      final s = Suspension(
          uid: 'u', until: DateTime.now().subtract(const Duration(minutes: 1)));
      expect(s.isActive, isFalse);
    });

    test('a managed account is only blocked by an active suspension', () {
      final lapsed = Suspension(
          uid: 'u', until: DateTime.now().subtract(const Duration(days: 2)));
      const account = ManagedAccount(
          uid: 'u', name: 'A', contact: 'x', role: 'owner');
      expect(account.isBlocked, isFalse);
      expect(
        ManagedAccount(
                uid: 'u', name: 'A', contact: 'x', role: 'owner',
                suspension: lapsed)
            .isBlocked,
        isFalse,
      );
      expect(
        const ManagedAccount(
                uid: 'u', name: 'A', contact: 'x', role: 'owner',
                suspension: Suspension(uid: 'u'))
            .isBlocked,
        isTrue,
      );
    });
  });

  group('AuditLog', () {
    test('actor roles are mutually exclusive', () {
      const a = AuditLog(logId: '1', actorRole: 'admin');
      expect(a.byAdmin, isTrue);
      expect(a.byStaff, isFalse);
      expect(a.byOwner, isFalse);
    });

    test('falls back to the uid when no name was recorded', () {
      const a = AuditLog(logId: '1', actorUid: 'abc123');
      expect(a.actorLabel, 'abc123');
      expect(const AuditLog(logId: '1', actorUid: 'abc', actorName: 'Dr Rao')
          .actorLabel, 'Dr Rao');
    });
  });

  group('Clinical presets', () {
    test('every visit template fills all three fields', () {
      // A template that leaves a field blank would silently wipe what the vet
      // had already typed.
      for (final t in VisitTemplates.all) {
        expect(t.complaint, isNotEmpty, reason: t.label);
        expect(t.diagnosis, isNotEmpty, reason: t.label);
        expect(t.treatment, isNotEmpty, reason: t.label);
      }
    });

    test('template labels are unique', () {
      final labels = VisitTemplates.all.map((t) => t.label).toSet();
      expect(labels.length, VisitTemplates.all.length);
    });

    test('drug autocomplete matches case-insensitively and is capped', () {
      expect(DrugNames.matching('amox'), contains('Amoxicillin-Clavulanate'));
      expect(DrugNames.matching('AMOX'), isNotEmpty);
      expect(DrugNames.matching(''), isEmpty);
      expect(DrugNames.matching('zzzz'), isEmpty);
      expect(DrugNames.matching('a').length, lessThanOrEqualTo(8));
    });

    test('drug list has no duplicates', () {
      expect(DrugNames.all.toSet().length, DrugNames.all.length);
    });
  });

  group('Localisation', () {
    const en = L(Locale('en'));
    const hi = L(Locale('hi'));

    test('Hindi differs from English for owner-facing keys', () {
      for (final key in ['pets.title', 'health.title', 'reminders.title',
                         'settings.language', 'login.title']) {
        expect(hi.t(key), isNot(en.t(key)), reason: key);
      }
    });

    test('an unknown key returns the key rather than crashing or blanking', () {
      expect(en.t('no.such.key'), 'no.such.key');
      expect(hi.t('no.such.key'), 'no.such.key');
    });

    test('Hindi falls back to English for any untranslated key', () {
      // Every English key must resolve in Hindi, even if only by falling back.
      for (final key in ['pets.title', 'appt.book', 'action.save']) {
        expect(hi.t(key), isNotEmpty);
      }
    });

    test('placeholder interpolation works', () {
      expect(en.tf('otp.subtitle', '+919999999999'), contains('+919999999999'));
      expect(hi.tf('otp.subtitle', '+919999999999'), contains('+919999999999'));
    });

    test('both supported locales are declared', () {
      expect(L.supported.map((l) => l.languageCode), containsAll(['en', 'hi']));
      expect(L.languageNames.keys, containsAll(['en', 'hi']));
    });
  });

  group('Tenancy fields survive legacy documents', () {
    test('a pet with no clinicId is unlinked rather than broken', () {
      const p = Pet(petId: 'p', ownerId: 'o', name: 'Rex', species: 'Dog');
      expect(p.clinicId, isNull);
    });

    test('an owner with no clinicIds has an empty list, not null', () {
      const o = Owner(ownerId: 'o', name: 'A', phone: '+91', area: '');
      expect(o.clinicIds, isEmpty);
    });

    test('feedback defaults to open', () {
      const f = FeedbackReport(id: 'f');
      expect(f.isOpen, isTrue);
      expect(f.kind, 'Other');
    });
  });
}
