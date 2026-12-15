import 'package:material_ui/material_ui.dart';

import '../dad/home/dad_home_screen.dart';
import '../mom/home/mom_home_screen.dart';
import 'auth_controller.dart';
import 'auth_models.dart';
import 'email_verification_screen.dart';
import 'initial_profile_setup_screen.dart';
import 'login_screen.dart';
import 'pregnancy_setup_screen.dart';

/// Builds the destination widget for a resolved [AuthDestination].
Widget buildAuthDestinationWidget({
  required AuthDestination destination,
  required AuthPortalRole role,
  required AuthController controller,
}) {
  switch (destination) {
    case AuthDestination.login:
      return LoginScreen(role: role, controller: controller);
    case AuthDestination.emailVerification:
      return EmailVerificationScreen(role: role, controller: controller);
    case AuthDestination.profileSetup:
      return InitialProfileSetupScreen(role: role, controller: controller);
    case AuthDestination.pregnancySetup:
      return PregnancySetupScreen(controller: controller);
    case AuthDestination.momDashboard:
      return const MomHomeScreen();
    case AuthDestination.dadDashboard:
      return const DadHomeScreen();
  }
}

Future<void> navigateToAuthDestination(
  BuildContext context, {
  required AuthDestination destination,
  required AuthPortalRole role,
  required AuthController controller,
  bool clearStack = false,
}) async {
  final target = buildAuthDestinationWidget(
    destination: destination,
    role: role,
    controller: controller,
  );

  final route = PageRouteBuilder<void>(
    transitionDuration: const Duration(milliseconds: 360),
    pageBuilder: (context, animation, secondaryAnimation) => target,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.03),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );

  if (clearStack) {
    await Navigator.of(context).pushAndRemoveUntil(route, (route) => false);
  } else {
    await Navigator.of(context).pushReplacement(route);
  }
}
