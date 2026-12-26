import 'package:animations/animations.dart';
import 'package:budget/functions.dart';
import 'package:budget/struct/appLock.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/animatedExpanded.dart';
import 'package:budget/widgets/breathingAnimation.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';

enum AuthResult {
  waiting,
  authenticated,
  unauthenticated,
  error,
  errorBackupRestoreLaunch,
}

bool authAvailable = false;

Future<AuthResult> checkBiometrics({
  bool checkAlways = false,
}) async {
  try {
    if (kIsWeb) {
      authAvailable = false;
      await updateSettings("requireAuth", false, updateGlobalState: false);
      return AuthResult.authenticated;
    }

    final LocalAuthentication auth = LocalAuthentication();
    authAvailable =
        await auth.isDeviceSupported() || await auth.canCheckBiometrics;

    final bool requireAuth =
        checkAlways || appStateSettings["requireAuth"] == true;
    if (requireAuth == false) return AuthResult.authenticated;

    await auth.stopAuthentication();

    if (authAvailable) {
      //bool biometricsOnly = (await auth.canCheckBiometrics);
      return (await auth.authenticate(
        localizedReason: "verify-identity".tr(),
        options: AuthenticationOptions(biometricOnly: false),
      ))
          ? AuthResult.authenticated
          : AuthResult.unauthenticated;
    }

    return isDatabaseImportedOnThisSession
        ? AuthResult.errorBackupRestoreLaunch
        : AuthResult.error;
  } catch (e) {
    return isDatabaseImportedOnThisSession
        ? AuthResult.errorBackupRestoreLaunch
        : AuthResult.error;
  }
}

class InitializeBiometrics extends StatefulWidget {
  final Widget child;
  const InitializeBiometrics({required this.child, super.key});

  @override
  State<InitializeBiometrics> createState() => _InitializeBiometricsState();
}

class _InitializeBiometricsState extends State<InitializeBiometrics>
    with WidgetsBindingObserver {
  AuthResult authResult = AuthResult.waiting;
  // After the first unlock the app stays built under the lock screen,
  // so locking again keeps the page you were on
  bool unlockedOnce = false;
  // The system's own prompt (and the PIN screen) moves the app to the
  // background, which must not count as leaving the app
  bool authenticating = false;
  DateTime? backgroundedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.delayed(Duration.zero, () async {
      _biometricCheck();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (appStateSettings["requireAuth"] != true || authenticating) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      backgroundedAt ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      DateTime? since = backgroundedAt;
      backgroundedAt = null;
      if (authResult == AuthResult.authenticated &&
          AppLock.shouldLock(
            backgroundedAt: since,
            now: DateTime.now(),
            relockAfterMinutes: appStateSettings["relockAfterMinutes"] is int
                ? appStateSettings["relockAfterMinutes"]
                : 1,
          )) {
        setState(() {
          authResult = AuthResult.waiting;
        });
        _biometricCheck();
      }
    }
  }

  _biometricCheck() async {
    authenticating = true;
    AuthResult result = await checkBiometrics();
    authenticating = false;
    backgroundedAt = null;
    if (!mounted) return;
    setState(() {
      authResult = result;
      if (result == AuthResult.authenticated) unlockedOnce = true;
    });
    if (authResult == AuthResult.errorBackupRestoreLaunch) {
      // Allow bypass on initial backup restore launch
      _biometricErrorPopup();
      setState(() {
        authResult = AuthResult.authenticated;
        unlockedOnce = true;
      });
    }
  }

  _biometricErrorPopup() {
    // Wait so that we get a context on the navigatorKey
    // Since Initialize biometrics does not have access to Material navigator in the widget tree
    // because we want to keep the app fully locked
    Future.delayed(Duration(milliseconds: 500), () {
      openPopup(
        null,
        barrierDismissible: false,
        icon: appStateSettings["outlinedIcons"]
            ? Icons.warning_outlined
            : Icons.warning_rounded,
        title: "biometrics-error".tr(),
        description: "biometrics-error-description".tr(),
        onSubmitLabel: "ok".tr(),
        onSubmit: () {
          updateSettings("requireAuth", false, updateGlobalState: false);
          popRoute(null);
        },
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    Widget child = Scaffold(
      resizeToAvoidBottomInset: false,
      body: Tappable(
        onTap: () async {
          setState(() {
            authResult = AuthResult.waiting;
          });
          _biometricCheck();
        },
        child: Column(
          key: ValueKey(0),
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            BreathingWidget(
              child: Center(
                child: AnimatedSwitcher(
                  duration: Duration(milliseconds: 500),
                  switchInCurve: Curves.easeInOut,
                  switchOutCurve: Curves.easeInOut,
                  transitionBuilder:
                      (Widget child, Animation<double> animation) {
                    return FadeScaleTransition(
                        animation: animation, child: child);
                  },
                  child: authResult != AuthResult.waiting
                      ? Icon(
                          Icons.lock,
                          size: 50,
                          color: Theme.of(context).colorScheme.secondary,
                        )
                      : SizedBox.shrink(),
                ),
              ),
            ),
            AnimatedExpanded(
              expand: authResult == AuthResult.error ||
                  authResult == AuthResult.errorBackupRestoreLaunch,
              child: Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: 18, vertical: 20),
                child: TextFont(
                  text: "biometrics-error-description".tr() +
                      "\n" +
                      "please-check-your-system-settings".tr(),
                  textAlign: TextAlign.center,
                  maxLines: 5,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    // The same widgets are built whether the lock is on or off, so switching
    // it in Settings doesn't rebuild the app from scratch
    bool locked = appStateSettings["requireAuth"] == true &&
        authResult != AuthResult.authenticated;
    return Stack(
      fit: StackFit.expand,
      children: [
        // Not built until the first unlock, then kept while locked
        if (unlockedOnce || locked == false)
          KeyedSubtree(
            key: ValueKey("app"),
            child: ExcludeSemantics(
              excluding: locked,
              child: IgnorePointer(
                ignoring: locked,
                child: widget.child,
              ),
            ),
          ),
        AnimatedSwitcher(
          key: ValueKey("lock"),
          duration: Duration(milliseconds: 500),
          switchInCurve: Curves.easeInOut,
          switchOutCurve: Curves.easeInOut,
          transitionBuilder: (Widget child, Animation<double> animation) {
            return FadeScaleTransition(animation: animation, child: child);
          },
          child: locked ? child : SizedBox.shrink(key: ValueKey(1)),
        ),
      ],
    );
  }
}
