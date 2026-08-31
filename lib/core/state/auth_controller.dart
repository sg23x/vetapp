import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/owner.dart';
import '../models/suspension.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';

/// Single source of truth for auth + role. Drives go_router redirects, so it
/// is exposed as the router's refreshListenable.
class AuthController extends ChangeNotifier {
  final AuthService auth;
  final FirestoreService db;
  StreamSubscription<User?>? _sub;

  User? user;
  bool isStaff = false;
  bool isAdmin = false;

  /// The clinic this staff member belongs to, and whether they run it. Null for
  /// owners and admins.
  String? clinicId;
  String clinicRole = 'clinicAdmin';
  Owner? owner;

  /// Set when an admin has blocked this account. The router parks the user on
  /// a "blocked" screen; rules independently refuse their writes, so the UI
  /// state and the server agree.
  Suspension? suspension;
  bool loading = true;

  /// True when role resolution threw (network/offline) and we could not decide
  /// whether the user is staff or owner. The router parks on splash and offers
  /// a retry rather than guessing (which would misroute staff to the owner
  /// home, or skip an owner's consent/profile creation).
  bool roleResolutionFailed = false;

  /// While a clinic registration is writing its staff/clinic docs, role
  /// resolution must not run (it would misclassify the new vet as an owner)
  /// and the router must not redirect. Cleared by the registration screen,
  /// which then calls [resolveRole].
  bool registering = false;

  AuthController({required this.auth, required this.db}) {
    _sub = auth.authState.listen(_onAuthChanged);
  }

  Future<void> _onAuthChanged(User? u) async {
    user = u;
    if (registering) {
      notifyListeners();
      return;
    }
    loading = true;
    roleResolutionFailed = false;
    notifyListeners();

    if (u == null) {
      isStaff = false;
      isAdmin = false;
      clinicId = null;
      clinicRole = 'clinicAdmin';
      owner = null;
      suspension = null;
      db.setActor(uid: null);
      loading = false;
      notifyListeners();
      return;
    }

    // The staff/{uid} rule permits reading one's own doc, so isStaff() returns
    // false (not a permission error) for owners. Any exception here is a real
    // network failure: surface it as a retry state instead of guessing a role.
    try {
      // Admin is checked first: an admin is never also treated as staff or as
      // an owner, so the audit console can't be reached with clinical write
      // access attached to it.
      isAdmin = await db.isAdmin(u.uid);
      final staffProfile = isAdmin ? null : await db.getStaffProfile(u.uid);
      isStaff = staffProfile != null;
      clinicId = staffProfile?.clinicId;
      clinicRole = staffProfile?.clinicRole ?? 'clinicAdmin';
      // Admins are never suspendable (rules refuse it too) — checking would
      // only risk locking the one account that can lift a block.
      suspension = isAdmin ? null : await db.getSuspension(u.uid);
      if (isAdmin || isStaff) {
        owner = null;
      } else {
        // Owner: create the doc on first login (spec 5.1), then load it.
        await db.ensureOwner(u.uid, phone: u.phoneNumber ?? '');
        owner = await db.getOwner(u.uid);
      }
      // Identify the actor before any screen can write, so every record the
      // session touches is attributable in the audit trail.
      db.setActor(
        uid: u.uid,
        clinicId: clinicId,
        role: isAdmin ? 'admin' : (isStaff ? 'staff' : 'owner'),
        name: isAdmin || isStaff
            ? (u.email ?? '')
            : ((owner?.name.isNotEmpty ?? false)
                ? owner!.name
                : (u.phoneNumber ?? '')),
      );
      roleResolutionFailed = false;
    } catch (e) {
      debugPrint('Auth role resolution failed: $e');
      roleResolutionFailed = true;
    }

    loading = false;
    notifyListeners();
  }

  /// Re-runs role resolution for the current user (used after clinic
  /// registration completes, and by the splash retry button).
  Future<void> resolveRole() => _onAuthChanged(auth.currentUser);

  bool get isSignedIn => user != null;
  bool get isOwner => isSignedIn && !isStaff && !isAdmin;
  bool get needsConsent => isOwner && owner != null && !owner!.hasConsented;

  /// True while an active block applies to this account.
  bool get isBlocked => suspension?.isActive ?? false;

  /// Runs the clinic: may delete records and manage the staff roster.
  /// Receptionists may add and edit, but not remove.
  bool get isClinicAdmin => isStaff && clinicRole != 'receptionist';

  Future<void> refreshOwner() async {
    if (user == null || isStaff) return;
    owner = await db.getOwner(user!.uid);
    notifyListeners();
  }

  Future<void> signOut() => auth.signOut();

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
