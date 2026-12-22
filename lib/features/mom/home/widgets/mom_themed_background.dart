import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/portal_background_controller.dart';
import '../mom_dashboard_palette.dart';

/// Shared full-screen Mom Portal background that mirrors Mom Home's live
/// [PortalBackgroundController.momBg] setting (themed artwork or pastel
/// gradient) so every sub-page matches seamlessly.
class MomThemedBackground extends StatelessWidget {
  const MomThemedBackground({
    super.key,
    required this.palette,
    required this.child,
  });

  final MomDashboardPalette palette;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final overlayAlpha = isDark ? 0.46 : 0.22;

    return ValueListenableBuilder<String>(
      valueListenable: PortalBackgroundController.momBg,
      builder: (context, bgMode, _) {
        final useArtwork = bgMode == PortalBackgroundController.artworkMode;
        return Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (useArtwork)
                    Image.asset(
                      'assets/images/mom_theme_bg.jpg',
                      fit: BoxFit.cover,
                      alignment: Alignment.center,
                      cacheWidth: 1080,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: useArtwork
                            ? palette.backgroundGradient
                                .map((c) => c.withValues(alpha: overlayAlpha))
                                .toList()
                            : palette.backgroundGradient,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            child,
          ],
        );
      },
    );
  }
}
