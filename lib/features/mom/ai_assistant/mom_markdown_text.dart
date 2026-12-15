import 'package:material_ui/material_ui.dart';

/// Lightweight Flutter-native Markdown renderer for AI assistant responses
/// supporting headings, bold, italic, inline code, and bullet lists without
/// external package dependencies.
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
    final lines = data.split('\n');
    final widgets = <Widget>[];

    for (var i = 0; i < lines.length; i++) {
      final rawLine = lines[i];
      final trimmed = rawLine.trimRight();

      if (trimmed.trim().isEmpty) {
        widgets.add(const SizedBox(height: 6));
        continue;
      }

      if (trimmed.startsWith('### ') ||
          trimmed.startsWith('## ') ||
          trimmed.startsWith('# ')) {
        final headingText = trimmed.replaceFirst(RegExp(r'^#{1,3}\s+'), '');
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 2),
            child: Text(
              headingText,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: textColor,
                height: 1.35,
              ),
            ),
          ),
        );
        continue;
      }

      if (trimmed.startsWith('- ') || trimmed.startsWith('* ')) {
        final bulletBody = trimmed.substring(2).trimLeft();
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(left: 4, top: 2, bottom: 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '•  ',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: accentColor,
                    height: 1.45,
                  ),
                ),
                Expanded(
                  child: _buildInlineRichText(bulletBody),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      widgets.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: _buildInlineRichText(trimmed),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: widgets,
    );
  }

  Widget _buildInlineRichText(String text) {
    final baseStyle = TextStyle(
      fontSize: 14,
      height: 1.45,
      color: textColor,
    );
    final spans = <InlineSpan>[];
    final pattern = RegExp(r'(\*\*.*?\*\*|\*[^*]+\*|`[^`]+`)');
    var currentIndex = 0;

    for (final match in pattern.allMatches(text)) {
      if (match.start > currentIndex) {
        spans.add(TextSpan(text: text.substring(currentIndex, match.start)));
      }
      final token = match.group(0)!;
      if (token.startsWith('**') && token.endsWith('**') && token.length > 4) {
        spans.add(
          TextSpan(
            text: token.substring(2, token.length - 2),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        );
      } else if (token.startsWith('*') &&
          token.endsWith('*') &&
          token.length > 2) {
        spans.add(
          TextSpan(
            text: token.substring(1, token.length - 1),
            style: const TextStyle(fontStyle: FontStyle.italic),
          ),
        );
      } else if (token.startsWith('`') &&
          token.endsWith('`') &&
          token.length > 2) {
        spans.add(
          TextSpan(
            text: ' ${token.substring(1, token.length - 1)} ',
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 12.5,
              backgroundColor: codeBackground,
            ),
          ),
        );
      } else {
        spans.add(TextSpan(text: token));
      }
      currentIndex = match.end;
    }

    if (currentIndex < text.length) {
      spans.add(TextSpan(text: text.substring(currentIndex)));
    }

    return Text.rich(
      TextSpan(style: baseStyle, children: spans),
    );
  }
}
