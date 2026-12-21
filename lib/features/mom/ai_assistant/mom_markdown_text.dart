import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/mom_ai_response_view.dart';

/// Backward-compatible wrapper around [MomAiMarkdownBody] for AI assistant
/// chat bubbles (Mom & Dad portals).
class MomMarkdownText extends StatelessWidget {
  const MomMarkdownText({
    super.key,
    required this.data,
    required this.textColor,
    required this.accentColor,
    required this.codeBackground,
  });

  final String data;
  final Color textColor;
  final Color accentColor;
  final Color codeBackground;

  @override
  Widget build(BuildContext context) {
    return MomAiMarkdownBody(
      data: data,
      textColor: textColor,
      accentColor: accentColor,
      codeBackground: codeBackground,
      baseFontSize: 14,
    );
  }
}
