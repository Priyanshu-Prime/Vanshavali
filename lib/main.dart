import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import 'config/app_config.dart';
import 'screens/force_update_screen.dart';
import 'providers/auth_provider.dart';
import 'providers/family_provider.dart';
import 'providers/settings_provider.dart';
import 'services/supabase_service.dart';
import 'services/local_storage_service.dart';
import 'services/deep_link_service.dart';
import 'services/error_reporting_service.dart';
import 'services/gujarat_places_service.dart';
import 'theme/app_theme.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/signup_screen.dart';
import 'screens/auth/set_password_screen.dart';
import 'screens/auth/link_existing_account_screen.dart';
import 'screens/home/home_screen.dart';
import 'screens/profile/profile_form_screen.dart';
import 'screens/onboarding/onboarding_screen.dart';
import 'widgets/common_widgets.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // First, so any failure during the initialization below is also caught
  // (best-effort — reporting itself needs Supabase ready, see
  // ErrorReportingService's doc comment on why an early failure to persist
  // is an acceptable, silently-swallowed degradation).
  ErrorReportingService.initialize();

  // Initialize local storage
  try {
    await LocalStorageService.initialize();
  } catch (e) {
    debugPrint('Error initializing LocalStorageService: $e');
  }
  
  // Place directory: needed to show village names in Gujarati from the first
  // frame. Parsed in parallel with Supabase init; on failure places simply
  // display in English (displayName falls back to the stored value).
  final places = GujaratPlacesService.load().catchError(
      (Object e) => debugPrint('Error loading GujaratPlacesService: $e'));

  // Initialize Supabase
  try {
    await SupabaseService.initialize();
  } catch (e) {
    debugPrint('Error initializing SupabaseService: $e');
  }
  await places;

  runApp(const VanshavaliApp());
}

class VanshavaliApp extends StatefulWidget {
  const VanshavaliApp({super.key});

  @override
  State<VanshavaliApp> createState() => _VanshavaliAppState();
}

class _VanshavaliAppState extends State<VanshavaliApp> {
  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => FamilyProvider()),
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
      ],
      child: Consumer<SettingsProvider>(
        builder: (context, settingsProvider, child) {
          return MaterialApp(
            title: AppConfig.appName,
            debugShowCheckedModeBanner: false,
            
            // Theme
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: settingsProvider.themeMode,
            
            // Localization
            locale: settingsProvider.locale,
            supportedLocales: const [
              Locale('en'), // English
              Locale('gu'), // Gujarati
            ],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            
            // Screens without an AppBar (login, sign-up, onboarding) got the
            // platform default white status-bar icons on our near-white
            // background — invisible. AppBars still apply their own style.
            builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
              value: AppTheme.bodyOverlayStyle(Theme.of(context).brightness),
              child: child!,
            ),

            home: const AppNavigator(),
          );
        },
      ),
    );
  }
}

/// Main navigator that handles auth state and deep links
class AppNavigator extends StatefulWidget {
  const AppNavigator({super.key});

  @override
  State<AppNavigator> createState() => _AppNavigatorState();
}

class _AppNavigatorState extends State<AppNavigator> {
  bool _showOnboarding = false;
  String? _forceUpdateUrl; // set when this build is below app_release.min_build

  // Guards against showing the duplicate-profile dialog more than once for
  // the same flagged conflict (build() re-runs on every notifyListeners()).
  // Reset once the dialog has actually been shown and dismissed.
  bool _mergeConflictDialogPending = false;

  @override
  void initState() {
    super.initState();
    _checkOnboarding();
    _initDeepLinks();
    _checkForceUpdate();
  }

  // Fails open: offline / table missing / slow network -> app opens normally,
  // so a backend hiccup never locks everyone out.
  // ponytail: checked once per cold start; add an app-resume re-check if
  // people keep the app open for days.
  Future<void> _checkForceUpdate() async {
    try {
      final row = await SupabaseService.client
          .from('app_release')
          .select('min_build, update_url')
          .maybeSingle()
          .timeout(const Duration(seconds: 8));
      if (row == null || !mounted) return;
      if (AppConfig.buildNumber < (row['min_build'] as int)) {
        setState(() => _forceUpdateUrl = row['update_url'] as String);
      }
    } catch (_) {}
  }

  void _checkOnboarding() {
    _showOnboarding = !LocalStorageService.hasCompletedOnboarding();
  }

  Future<void> _initDeepLinks() async {
    // Handle initial deep link
    final initialUri = await DeepLinkService.initialize();
    if (initialUri != null) {
      _handleDeepLink(initialUri);
    }

    // Listen for subsequent deep links
    DeepLinkService.listen(_handleDeepLink);
  }

  void _handleDeepLink(Uri uri) {
    debugPrint('deeplink: link received: $uri');
    try {
      // Preferred: an invite CODE carried by the hosted landing page or the
      // vanshavali://invite custom scheme (docs/whatsapp_invite_flow.md).
      final code = DeepLinkService.parseInviteCodeFromUri(uri);
      if (code != null) {
        debugPrint('deeplink: invite code parsed: $code');
        _routeToSignupWithCode(code);
        return;
      }

      // Legacy defensive fallback: vanshavali://invite/<memberId> path form.
      final memberId = DeepLinkService.parseInviteLink(uri);
      if (memberId != null) {
        debugPrint('deeplink: legacy invite memberId parsed: $memberId');
        context.read<AuthProvider>().setPendingInvite(memberId);
        return;
      }

      // Auth callback (magic link / password recovery): explicitly exchange the
      // code for a session rather than relying on the SDK's cold-start-unreliable
      // auto-handler — otherwise the link opens the app but never signs the user
      // in.
      if (DeepLinkService.isAuthCallback(uri)) {
        debugPrint('deeplink: auth callback — completing sign-in');
        _completeAuthFromUrl(uri);
        return;
      }
    } catch (e, st) {
      ErrorReportingService.reportCaught(e, st, context: 'deeplink.handle');
    }
  }

  /// Exchanges the auth code on [uri] for a session. On success the SDK's
  /// `signedIn` event (which AuthProvider listens for) routes the user to Home.
  Future<void> _completeAuthFromUrl(Uri uri) async {
    try {
      await SupabaseService.completeSignInFromUrl(uri);
      debugPrint('deeplink: signed in from magic link');
    } catch (e, st) {
      // The SDK may have already consumed the single-use code — if we ARE now
      // authenticated, that's success; otherwise the exchange genuinely failed.
      if (SupabaseService.currentUser != null) {
        debugPrint('deeplink: already signed in (SDK handled the callback)');
      } else {
        debugPrint('deeplink: magic-link sign-in failed: $e');
        ErrorReportingService.reportCaught(e, st,
            context: 'deeplink.auth_exchange');
      }
    }
  }

  /// Routes to the signup/claim screen with [code] prefilled. Deferred to a
  /// post-frame callback so the root Navigator is guaranteed to be mounted
  /// (an initial deep link can resolve before the first frame is laid out).
  void _routeToSignupWithCode(String code) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        debugPrint('deeplink: routed to signup with prefilled code');
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => SignupScreen(prefilledInviteCode: code),
          ),
        );
      } catch (e, st) {
        ErrorReportingService.reportCaught(
          e,
          st,
          context: 'deeplink.route_signup',
        );
      }
    });
  }

  @override
  void dispose() {
    DeepLinkService.dispose();
    super.dispose();
  }

  /// Shows a reassuring, non-alarming dialog when a claim attempt triggered
  /// via a deep-link invite (claimProfile-by-id, see
  /// AuthProvider.signInWithEmail/signUpWithEmail's pendingInviteMemberId
  /// handling) fails because the user already has their own claimed
  /// profile. The conflict has already been recorded for manual review
  /// (see AuthProvider.claimProfile) by the time this fires — this dialog
  /// is purely informational, never a raw exception string.
  void _maybeShowMergeConflictDialog(AuthProvider authProvider) {
    if (!authProvider.hasPendingMergeConflict || _mergeConflictDialogPending) {
      return;
    }
    _mergeConflictDialogPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final l10n = context.l10n;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(l10n.duplicateProfileTitle),
          content: Text(l10n.duplicateProfileFlaggedForReview),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.close),
            ),
          ],
        ),
      );
      authProvider.acknowledgeMergeConflict();
      _mergeConflictDialogPending = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    _maybeShowMergeConflictDialog(authProvider);

    if (_forceUpdateUrl != null) {
      return ForceUpdateScreen(updateUrl: _forceUpdateUrl!);
    }

    // A sign-in/sign-up in progress from the login screen: keep LoginScreen
    // mounted (it shows its own button spinner). Swapping in the full-screen
    // spinner below unmounted it, so a wrong password came back as a fresh
    // login screen — typed email gone, error snackbar never shown (on-device).
    if (authProvider.status == AuthStatus.loading &&
        authProvider.user == null &&
        !_showOnboarding) {
      return const LoginScreen();
    }

    // Show loading while checking auth state
    if (authProvider.status == AuthStatus.initial ||
        authProvider.status == AuthStatus.loading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    // Show onboarding for first-time users
    if (_showOnboarding) {
      return OnboardingScreen(
        onComplete: () {
          setState(() => _showOnboarding = false);
        },
      );
    }

    // Show login if not authenticated
    if (authProvider.status == AuthStatus.unauthenticated) {
      return const LoginScreen();
    }

    // Fresh phone account (no profile, no email): "I'm new" vs "I already
    // have an account" before profile creation, so an existing email user
    // signing in by phone is mapped instead of duplicated.
    if (authProvider.needsAccountChoice) {
      return const LinkExistingAccountScreen();
    }

    // Show profile form if authenticated but no profile
    if (!authProvider.hasProfile) {
      return const ProfileFormScreen(isCreatingProfile: true);
    }

    // Forgot-password recovery: a reset link was opened, so force choosing a
    // new password before anything else (even if one was already set).
    if (authProvider.needsPasswordReset) {
      return const SetPasswordScreen();
    }

    // Mandatory, non-dismissible: a magic-link-only account has no password
    // yet. Phone accounts skip it (password login is email-only). See
    // AuthProvider.needsPasswordPrompt and SetPasswordScreen.
    if (authProvider.needsPasswordPrompt) {
      return const SetPasswordScreen();
    }

    // Show main app
    return const HomeScreen();
  }
}