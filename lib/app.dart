import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'core/constants/analytics_events.dart';
import 'core/constants/app_copy.dart';
import 'core/models/pet.dart';
import 'core/routing/routes.dart';
import 'core/services/analytics_service.dart';
import 'core/services/auth_service.dart';
import 'core/services/firestore_service.dart';
import 'core/services/notification_service.dart';
import 'core/services/pet_id_cache.dart';
import 'core/services/storage_service.dart';
import 'core/i18n/strings.dart';
import 'core/state/auth_controller.dart';
import 'core/state/locale_controller.dart';
import 'core/theme/app_theme.dart';
import 'features/appointments/book_appointment_screen.dart';
import 'features/appointments/my_appointments_screen.dart';
import 'features/appointments/vet_appointment_detail_screen.dart';
import 'features/appointments/vet_appointments_screen.dart';
import 'features/auth/clinic_register_screen.dart';
import 'features/auth/consent_screen.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/otp_screen.dart';
import 'features/admin/admin_accounts_screen.dart';
import 'features/admin/admin_audit_screen.dart';
import 'features/admin/blocked_screen.dart';
import 'features/auth/vet_login_screen.dart';
import 'features/legal/legal_screen.dart';
import 'features/second_opinion/vet_second_opinion_detail_screen.dart';
import 'features/second_opinion/vet_second_opinion_screen.dart';
import 'features/owner/health_record_screen.dart';
import 'features/owner/home_screen.dart';
import 'features/owner/onboarding_screen.dart';
import 'features/owner/pet_dashboard_screen.dart';
import 'features/owner/pet_form_screen.dart';
import 'features/owner/settings_screen.dart';
import 'features/pet_id/pet_id_screen.dart';
import 'features/pet_id/public_card_screen.dart';
import 'features/reminders/reminders_screen.dart';
import 'features/reports/upload_report_screen.dart';
import 'features/vet/add_deworming_screen.dart';
import 'features/vet/add_medication_screen.dart';
import 'features/vet/add_vaccination_screen.dart';
import 'features/vet/add_visit_screen.dart';
import 'features/vet/clinic_setup_screen.dart';
import 'features/vet/clinic_team_screen.dart';
import 'features/vet/vet_home_screen.dart';
import 'features/vet/vet_pet_record_screen.dart';
import 'shared/widgets/common.dart';
import 'shared/widgets/feedback_button.dart';

class PetHealthApp extends StatefulWidget {
  const PetHealthApp({super.key});
  @override
  State<PetHealthApp> createState() => _PetHealthAppState();
}

class _PetHealthAppState extends State<PetHealthApp> {
  late final AuthService _authService;
  late final FirestoreService _db;
  late final StorageService _storage;
  late final AnalyticsService _analytics;
  late final NotificationService _notifications;
  late final PetIdCache _cache;
  late final AuthController _authController;
  late final LocaleController _localeController;
  late final GoRouter _router;
  bool _tokenRegistered = false;

  @override
  void initState() {
    super.initState();
    _authService = AuthService();
    _db = FirestoreService();
    _storage = StorageService();
    _analytics = AnalyticsService();
    _notifications = NotificationService();
    _cache = PetIdCache();
    _authController = AuthController(auth: _authService, db: _db);
    _localeController = LocaleController()..load();
    _router = _buildRouter(_authController, _analytics);
    _authController.addListener(_maybeRegisterToken);
    _init();
  }

  Future<void> _init() async {
    await _analytics.log(AnalyticsEvents.appOpen);
    await _notifications.initTapHandling((msg) {
      _analytics.log(AnalyticsEvents.reminderNotificationTapped);
      final petId = msg.data['petId'];
      // 'book' (vaccination / deworming / checkup due) opens booking so the
      // reminder can convert; 'record' (a dose due at home) opens the record.
      final target = msg.data['target'] as String? ?? 'book';
      if (petId is String && petId.isNotEmpty) {
        _openPetWhenReady(petId, target: target);
      }
    });
    _notifications.onForegroundMessage.listen((_) {
      _analytics.log(AnalyticsEvents.reminderNotificationReceived);
    });
  }

  /// Navigates to a pet's health record from a notification tap. On a cold
  /// start the auth/role may still be resolving, and the router would rewrite
  /// the push to /splash → /home; defer until an owner session is ready.
  void _openPetWhenReady(String petId, {String target = 'book'}) {
    String path() => target == 'record'
        ? Routes.health(petId)
        : Routes.bookAppointment(petId);
    if (!_authController.loading && _authController.isOwner) {
      _router.push(path());
      return;
    }
    void listener() {
      if (_authController.loading) return;
      _authController.removeListener(listener);
      if (_authController.isOwner) _router.push(path());
    }

    _authController.addListener(listener);
  }

  /// Registers the owner's FCM token once role resolution has finished and the
  /// owner doc exists (spec 7.1). Guarding on loading/owner avoids racing
  /// ensureOwner() (which would make the update fail NOT_FOUND) and prevents a
  /// spurious notification-permission prompt on staff login.
  Future<void> _maybeRegisterToken() async {
    if (_authController.loading) return;
    if (!_authController.isOwner ||
        _authController.owner == null ||
        _tokenRegistered) {
      return;
    }
    _tokenRegistered = true;
    final user = _authController.user;
    if (user == null) {
      _tokenRegistered = false;
      return;
    }
    final token = await _notifications.requestAndGetToken();
    if (token == null) {
      _tokenRegistered = false; // token may arrive later; allow a retry
      return;
    }
    try {
      await _db.updateFcmToken(user.uid, token);
    } catch (_) {
      _tokenRegistered = false; // transient failure; retry on next notify
    }
  }

  @override
  void dispose() {
    _authController.removeListener(_maybeRegisterToken);
    _authController.dispose();
    _localeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AuthService>.value(value: _authService),
        Provider<FirestoreService>.value(value: _db),
        Provider<StorageService>.value(value: _storage),
        Provider<AnalyticsService>.value(value: _analytics),
        Provider<NotificationService>.value(value: _notifications),
        Provider<PetIdCache>.value(value: _cache),
        ChangeNotifierProvider<AuthController>.value(value: _authController),
        ChangeNotifierProvider<LocaleController>.value(
            value: _localeController),
      ],
      // Watching the locale here rebuilds the whole app when the language
      // changes, which is what makes the toggle take effect immediately
      // rather than on next launch.
      child: Consumer<LocaleController>(
        builder: (context, localeCtrl, _) => MaterialApp.router(
          title: 'Pet Health',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          locale: localeCtrl.locale,
          supportedLocales: L.supported,
          localizationsDelegates: const [
            LDelegate(),
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          routerConfig: _router,
        ),
      ),
    );
  }
}

GoRouter _buildRouter(AuthController auth, AnalyticsService analytics) {
  return GoRouter(
    initialLocation: Routes.splash,
    refreshListenable: auth,
    observers: [analytics.navigatorObserver],
    redirect: (context, state) {
      final loc = state.matchedLocation;

      // Public Pet ID card and the legal pages are always accessible, no auth
      // — the consent screen links to them before anyone has signed in.
      if (loc.startsWith('/id/') || loc.startsWith('/legal/')) return null;

      // Clinic registration signs the user in mid-flow; hold all redirects
      // until it finishes writing the staff/clinic docs and resolves the role.
      if (auth.registering) return null;

      final loggingIn = loc == Routes.login ||
          loc == Routes.otp ||
          loc == Routes.vetLogin ||
          loc == Routes.clinicRegister;
      // A signed-in staff user is only "in" the vet panel on real vet routes,
      // not on /vet-login (which startsWith('/vet') would wrongly match).
      final inVetPanel = loc == Routes.vetHome || loc.startsWith('/vet/');
      final inAdmin = loc.startsWith('/admin');

      // While auth resolves (or a resolution failure is awaiting retry), park
      // on /splash but remember where the user was headed (a deep link / web
      // refresh) so we can restore it afterwards.
      if (auth.loading || auth.roleResolutionFailed) {
        if (loc == Routes.splash) return null;
        return '${Routes.splash}?from=${Uri.encodeComponent(state.uri.toString())}';
      }

      final from = state.uri.queryParameters['from'];
      String restore(String fallback) {
        if (from == null) return fallback;
        final decoded = Uri.decodeComponent(from);
        // Only honour internal, non-auth destinations.
        const authPaths = {
          Routes.splash,
          Routes.login,
          Routes.otp,
          Routes.vetLogin,
          Routes.clinicRegister,
          Routes.consent,
        };
        if (!decoded.startsWith('/') || authPaths.contains(decoded)) {
          return fallback;
        }
        return decoded;
      }

      if (!auth.isSignedIn) {
        return loggingIn ? null : Routes.login;
      }
      // A blocked account gets one screen explaining why. Admins are never
      // blockable, so this can never lock out the account that lifts blocks.
      if (auth.isBlocked) {
        return loc == Routes.blocked ? null : Routes.blocked;
      }
      // Landed on /blocked but no longer blocked — send them where they belong.
      if (loc == Routes.blocked) {
        return auth.isAdmin
            ? Routes.adminAudit
            : (auth.isStaff ? Routes.vetHome : Routes.home);
      }
      if (auth.isAdmin) {
        // Admins hold staff-level write access, so the vet panel is theirs too.
        if (inAdmin || inVetPanel) return null;
        return Routes.adminAudit;
      }
      if (auth.isStaff) {
        if (inVetPanel) return null;
        final target = restore(Routes.vetHome);
        return target.startsWith('/vet') ? target : Routes.vetHome;
      }
      // Owner from here on.
      if (auth.needsConsent) {
        return loc == Routes.consent ? null : Routes.consent;
      }
      // The intro is a one-time stop after consent; the screen itself decides
      // when it is finished, so the router just lets it be.
      if (loc == Routes.onboarding) return null;
      if (loc == Routes.splash || loggingIn || loc == Routes.consent) {
        final target = restore(Routes.home);
        return target.startsWith('/vet') ? Routes.home : target;
      }
      if (loc.startsWith('/vet') || inAdmin) return Routes.home;
      return null;
    },
    routes: [
      GoRoute(path: Routes.splash, builder: (_, _) => const _SplashScreen()),
      GoRoute(path: Routes.login, builder: (_, _) => const LoginScreen()),
      GoRoute(
        path: Routes.otp,
        builder: (_, state) {
          final extra = state.extra as Map<String, dynamic>? ?? const {};
          return OtpScreen(
            session: extra['session'] as PhoneOtpSession?,
            phone: extra['phone'] as String? ?? '',
          );
        },
      ),
      GoRoute(
          path: Routes.vetLogin, builder: (_, _) => const VetLoginScreen()),
      GoRoute(
          path: Routes.clinicRegister,
          builder: (_, _) => const ClinicRegisterScreen()),
      GoRoute(path: Routes.consent, builder: (_, _) => const ConsentScreen()),
      GoRoute(
          path: Routes.privacyPolicy,
          builder: (_, _) => const LegalScreen(privacy: true)),
      GoRoute(
          path: Routes.terms,
          builder: (_, _) => const LegalScreen(privacy: false)),
      GoRoute(
          path: Routes.onboarding,
          builder: (_, _) => const OnboardingScreen()),

      // Admin
      GoRoute(
          path: Routes.adminAudit, builder: (_, _) => const AdminAuditScreen()),
      GoRoute(
          path: Routes.adminAccounts,
          builder: (_, _) => const AdminAccountsScreen()),
      GoRoute(path: Routes.blocked, builder: (_, _) => const BlockedScreen()),
      GoRoute(
          path: Routes.adminFeedback,
          builder: (_, _) => const AdminFeedbackScreen()),

      // Owner
      GoRoute(path: Routes.home, builder: (_, _) => const HomeScreen()),
      GoRoute(path: Routes.addPet, builder: (_, _) => const PetFormScreen()),
      GoRoute(
          path: Routes.reminders,
          builder: (_, _) => const RemindersScreen()),
      GoRoute(
          path: Routes.settings, builder: (_, _) => const SettingsScreen()),
      GoRoute(
        path: '/pet/:petId',
        builder: (_, s) =>
            PetDashboardScreen(petId: s.pathParameters['petId']!),
      ),
      GoRoute(
        path: '/pet/:petId/edit',
        builder: (_, s) {
          final extra = s.extra as Pet?;
          if (extra != null) return PetFormScreen(existing: extra);
          // Deep link / web refresh: no in-memory Pet — load it by id so the
          // form edits the existing pet instead of silently adding a new one.
          return _PetEditLoader(petId: s.pathParameters['petId']!);
        },
      ),
      GoRoute(
        path: '/pet/:petId/health',
        builder: (_, s) =>
            HealthRecordScreen(petId: s.pathParameters['petId']!),
      ),
      GoRoute(
        path: '/pet/:petId/id',
        builder: (_, s) => PetIdScreen(petId: s.pathParameters['petId']!),
      ),
      GoRoute(
        path: '/pet/:petId/upload-report',
        builder: (_, s) => UploadReportScreen(
            petId: s.pathParameters['petId']!, uploadedBy: 'owner'),
      ),
      GoRoute(
        path: '/pet/:petId/book',
        builder: (_, s) =>
            BookAppointmentScreen(petId: s.pathParameters['petId']!),
      ),
      GoRoute(
        path: '/pet/:petId/add-vaccination',
        builder: (_, s) => AddVaccinationScreen(
            petId: s.pathParameters['petId']!, isOwner: true),
      ),
      GoRoute(
        path: '/pet/:petId/add-deworming',
        builder: (_, s) => AddDewormingScreen(
            petId: s.pathParameters['petId']!, isOwner: true),
      ),
      GoRoute(
        path: '/pet/:petId/add-medication',
        builder: (_, s) => AddMedicationScreen(
            petId: s.pathParameters['petId']!, isOwner: true),
      ),
      GoRoute(
          path: Routes.appointments,
          builder: (_, _) => const MyAppointmentsScreen()),

      // Vet panel
      GoRoute(path: Routes.vetHome, builder: (_, _) => const VetHomeScreen()),
      GoRoute(
          path: Routes.vetTeam, builder: (_, _) => const ClinicTeamScreen()),
      GoRoute(
          path: Routes.vetSetup, builder: (_, _) => const ClinicSetupScreen()),
      GoRoute(
          path: Routes.vetAppointments,
          builder: (_, _) => const VetAppointmentsScreen()),
      GoRoute(
        path: '/vet/appointments/:id',
        builder: (_, s) => VetAppointmentDetailScreen(
            appointmentId: s.pathParameters['id']!),
      ),
      GoRoute(
          path: Routes.vetSecondOpinions,
          builder: (_, _) => const VetSecondOpinionScreen()),
      GoRoute(
        path: '/vet/second-opinions/:id',
        builder: (_, s) => VetSecondOpinionDetailScreen(
            requestId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/vet/pet/:petId',
        builder: (_, s) =>
            VetPetRecordScreen(petId: s.pathParameters['petId']!),
      ),
      GoRoute(
        path: '/vet/pet/:petId/add-visit',
        builder: (_, s) => AddVisitScreen(petId: s.pathParameters['petId']!),
      ),
      GoRoute(
        path: '/vet/pet/:petId/add-vaccination',
        builder: (_, s) =>
            AddVaccinationScreen(petId: s.pathParameters['petId']!),
      ),
      GoRoute(
        path: '/vet/pet/:petId/add-deworming',
        builder: (_, s) =>
            AddDewormingScreen(petId: s.pathParameters['petId']!),
      ),
      GoRoute(
        path: '/vet/pet/:petId/add-medication',
        builder: (_, s) =>
            AddMedicationScreen(petId: s.pathParameters['petId']!),
      ),
      GoRoute(
        path: '/vet/pet/:petId/upload-report',
        builder: (_, s) => UploadReportScreen(
            petId: s.pathParameters['petId']!, uploadedBy: 'vet'),
      ),

      // Public (no auth)
      GoRoute(
        path: '/id/:shareId',
        builder: (_, s) =>
            PublicCardScreen(shareId: s.pathParameters['shareId']!),
      ),
    ],
  );
}

/// Loads a pet by id and shows the edit form, for when the route was reached
/// without an in-memory Pet (deep link / web refresh).
class _PetEditLoader extends StatelessWidget {
  final String petId;
  const _PetEditLoader({required this.petId});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Pet?>(
      future: context.read<FirestoreService>().getPet(petId),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: LoadingView());
        }
        final pet = snap.data;
        if (pet == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const EmptyView(
              icon: Icons.pets_outlined,
              message: 'This pet could not be found.',
            ),
          );
        }
        return PetFormScreen(existing: pet);
      },
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();
  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: Center(
        child: Entrance(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const BrandMark(size: 88),
              const SizedBox(height: 26),
              Text(AppCopy.appName,
                  style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 6),
              Text(
                'Your pet’s health record, always with you.',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 36),
              if (auth.roleResolutionFailed) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Text(
                    "Couldn't connect. Check your internet and try again.",
                    textAlign: TextAlign.center,
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => auth.resolveRole(),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                ),
                TextButton(
                  onPressed: () => auth.signOut(),
                  child: const Text('Sign out'),
                ),
              ] else
                const SizedBox(
                  height: 28,
                  width: 28,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    strokeCap: StrokeCap.round,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
