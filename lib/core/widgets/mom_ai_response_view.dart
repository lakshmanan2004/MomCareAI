import 'package:material_ui/material_ui.dart';

/// Shared, dependency-free Flutter Markdown renderer for Gemini / AI responses
/// across MomCare AI.
///
/// Supports:
/// - Headings (`#` through `######`)
/// - Paragraphs with comfortable line height and section spacing
/// - Bold (`**`, `__`), italic (`*`, `_`), bold-italic (`***`), inline code
/// - Bullet lists (`-`, `*`, `+`, `•`) with indentation support
/// - Ordered / numbered lists (`1.`, `1)`)
/// - GFM tables (horizontally scrollable, rounded, overflow-safe)
/// - Horizontal dividers (`---`, `***`, `___`)
/// - Blockquotes (`>`)
/// - Fenced code blocks
/// - Safe link label rendering (never launches unsafe URLs)
/// - Safe sanitization of embedded HTML tags (`<script>`, `<img>`, etc.)
/// - Graceful handling of malformed or incomplete Markdown
class MomAiMarkdownBody extends StatelessWidget {
  const MomAiMarkdownBody({
    super.key,
    required this.data,
    required this.textColor,
    this.subtitleColor,
    required this.accentColor,
    this.codeBackground,
    this.borderColor,
    this.surfaceColor,
    this.baseFontSize = 14,
  });

  final String data;
  final Color textColor;
  final Color? subtitleColor;
  final Color accentColor;
  final Color? codeBackground;
  final Color? borderColor;
  final Color? surfaceColor;
  final double baseFontSize;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveSubtitle =
        subtitleColor ?? textColor.withValues(alpha: isDark ? 0.78 : 0.72);
    final effectiveCodeBg = codeBackground ??
        accentColor.withValues(alpha: isDark ? 0.16 : 0.08);
    final effectiveBorder = borderColor ??
        accentColor.withValues(alpha: isDark ? 0.24 : 0.18);
    final effectiveSurface = surfaceColor ??
        (isDark
            ? Colors.white.withValues(alpha: 0.05)
            : Colors.white.withValues(alpha: 0.65));

    final sanitized = _sanitizeHtml(data);
    final blocks = _parseBlocks(sanitized);
    if (blocks.isEmpty) return const SizedBox.shrink();

    final children = <Widget>[];
    for (var i = 0; i < blocks.length; i++) {
      final block = blocks[i];
      final isFirst = i == 0;
      children.add(
        _buildBlock(
          block: block,
          isFirst: isFirst,
          isDark: isDark,
          subtitle: effectiveSubtitle,
          codeBg: effectiveCodeBg,
          border: effectiveBorder,
          surface: effectiveSurface,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
  }

  Widget _buildBlock({
    required _MdBlock block,
    required bool isFirst,
    required bool isDark,
    required Color subtitle,
    required Color codeBg,
    required Color border,
    required Color surface,
  }) {
    switch (block.kind) {
      case _MdBlockKind.heading:
        final fontSize = switch (block.level) {
          1 => baseFontSize + 4.0,
          2 => baseFontSize + 2.5,
          3 => baseFontSize + 1.2,
          _ => baseFontSize + 0.4,
        };
        return Padding(
          padding: EdgeInsets.only(top: isFirst ? 2 : 12, bottom: 4),
          child: _inlineText(
            block.text,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              color: textColor,
              height: 1.32,
            ),
            codeBg: codeBg,
          ),
        );

      case _MdBlockKind.paragraph:
        return Padding(
          padding: EdgeInsets.only(top: isFirst ? 0 : 6, bottom: 2),
          child: _inlineText(
            block.text,
            style: TextStyle(
              fontSize: baseFontSize,
              height: 1.52,
              color: textColor,
            ),
            codeBg: codeBg,
          ),
        );

      case _MdBlockKind.bullet:
        final indent = (block.level.clamp(0, 3)) * 14.0;
        return Padding(
          padding: EdgeInsets.only(left: 4 + indent, top: 3, bottom: 3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.only(top: baseFontSize * 0.44, right: 8),
                child: Container(
                  width: 5.5,
                  height: 5.5,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: block.level == 0
                        ? accentColor
                        : accentColor.withValues(alpha: 0.65),
                  ),
                ),
              ),
              Expanded(
                child: _inlineText(
                  block.text,
                  style: TextStyle(
                    fontSize: baseFontSize,
                    height: 1.5,
                    color: textColor,
                  ),
                  codeBg: codeBg,
                ),
              ),
            ],
          ),
        );

      case _MdBlockKind.numbered:
        final indent = (block.level.clamp(0, 3)) * 14.0;
        return Padding(
          padding: EdgeInsets.only(left: 2 + indent, top: 3, bottom: 3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 22),
                child: Text(
                  '${block.indexLabel}.',
                  style: TextStyle(
                    fontSize: baseFontSize,
                    fontWeight: FontWeight.w700,
                    color: accentColor,
                    height: 1.5,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: _inlineText(
                  block.text,
                  style: TextStyle(
                    fontSize: baseFontSize,
                    height: 1.5,
                    color: textColor,
                  ),
                  codeBg: codeBg,
                ),
              ),
            ],
          ),
        );

      case _MdBlockKind.divider:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Divider(height: 1, thickness: 1, color: border),
        );

      case _MdBlockKind.blockquote:
        return Padding(
          padding: EdgeInsets.only(top: isFirst ? 2 : 8, bottom: 6),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: isDark ? 0.10 : 0.06),
              borderRadius: BorderRadius.circular(12),
              border: Border(
                left: BorderSide(color: accentColor, width: 3),
              ),
            ),
            child: _inlineText(
              block.text,
              style: TextStyle(
                fontSize: baseFontSize - 0.3,
                height: 1.48,
                color: subtitle,
                fontStyle: FontStyle.italic,
              ),
              codeBg: codeBg,
            ),
          ),
        );

      case _MdBlockKind.codeBlock:
        return Padding(
          padding: EdgeInsets.only(top: isFirst ? 2 : 8, bottom: 6),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: codeBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: border),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Text(
                block.text,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: baseFontSize - 1.5,
                  height: 1.45,
                  color: textColor,
                ),
              ),
            ),
          ),
        );

      case _MdBlockKind.table:
        final headers = block.tableHeaders;
        final rows = block.tableRows;
        return Padding(
          padding: EdgeInsets.only(top: isFirst ? 2 : 8, bottom: 8),
          child: Container(
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: border),
            ),
            clipBehavior: Clip.antiAlias,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowHeight: 38,
                dataRowMinHeight: 36,
                dataRowMaxHeight: double.infinity,
                horizontalMargin: 12,
                columnSpacing: 18,
                dividerThickness: 0.7,
                headingRowColor: WidgetStateProperty.all(
                  accentColor.withValues(alpha: isDark ? 0.16 : 0.09),
                ),
                columns: headers
                    .map(
                      (h) => DataColumn(
                        label: _inlineText(
                          h,
                          style: TextStyle(
                            fontSize: baseFontSize - 1.2,
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                          codeBg: codeBg,
                        ),
                      ),
                    )
                    .toList(),
                rows: rows
                    .map(
                      (r) => DataRow(
                        cells: List.generate(headers.length, (col) {
                          final cellText = col < r.length ? r[col] : '';
                          return DataCell(
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 220),
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 6),
                                child: _inlineText(
                                  cellText,
                                  style: TextStyle(
                                    fontSize: baseFontSize - 1.2,
                                    height: 1.38,
                                    color: textColor,
                                  ),
                                  codeBg: codeBg,
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
        );
    }
  }

  Widget _inlineText(
    String raw, {
    required TextStyle style,
    required Color codeBg,
  }) {
    final spans = _parseInlineSpans(
      raw,
      baseStyle: style,
      codeBg: codeBg,
      accentColor: accentColor,
    );
    return Text.rich(
      TextSpan(style: style, children: spans),
      softWrap: true,
    );
  }
}

/// Separate subtle informational disclaimer container for AI-generated content.
class MomAiDisclaimerBox extends StatelessWidget {
  const MomAiDisclaimerBox({
    super.key,
    required this.text,
    required this.textColor,
    required this.accentColor,
  });

  final String text;
  final Color textColor;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: isDark ? 0.09 : 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: accentColor.withValues(alpha: isDark ? 0.22 : 0.16),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1.5),
            child: Icon(
              Icons.info_outline_rounded,
              size: 16,
              color: accentColor,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              trimmed,
              style: TextStyle(
                fontSize: 11.8,
                height: 1.42,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Combined AI response presentation block: formatted Markdown content plus an
/// optional subtle medical/educational disclaimer container.
class MomAiResponseView extends StatelessWidget {
  const MomAiResponseView({
    super.key,
    required this.content,
    this.disclaimer,
    required this.textColor,
    required this.subtitleColor,
    required this.accentColor,
    this.baseFontSize = 13.5,
  });

  final String content;
  final String? disclaimer;
  final Color textColor;
  final Color subtitleColor;
  final Color accentColor;
  final double baseFontSize;

  @override
  Widget build(BuildContext context) {
    final hasDisclaimer = disclaimer != null && disclaimer!.trim().isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        MomAiMarkdownBody(
          data: content,
          textColor: textColor,
          subtitleColor: subtitleColor,
          accentColor: accentColor,
          baseFontSize: baseFontSize,
        ),
        if (hasDisclaimer) ...[
          const SizedBox(height: 12),
          MomAiDisclaimerBox(
            text: disclaimer!,
            textColor: subtitleColor,
            accentColor: accentColor,
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Parsing helpers (pure Dart, zero external deps)
// ---------------------------------------------------------------------------

enum _MdBlockKind {
  heading,
  paragraph,
  bullet,
  numbered,
  divider,
  blockquote,
  codeBlock,
  table,
}

class _MdBlock {
  const _MdBlock({
    required this.kind,
    this.text = '',
    this.level = 0,
    this.indexLabel = '',
    this.tableHeaders = const [],
    this.tableRows = const [],
  });

  final _MdBlockKind kind;
  final String text;
  final int level;
  final String indexLabel;
  final List<String> tableHeaders;
  final List<List<String>> tableRows;
}

final RegExp _scriptStyleTagRe = RegExp(
  r'<(script|style)[^>]*>[\s\S]*?</\1>',
  caseSensitive: false,
);
final RegExp _brTagRe = RegExp(r'<br\s*/?>', caseSensitive: false);
final RegExp _htmlTagRe = RegExp(r'</?[a-zA-Z][^>]*>');
final RegExp _headingRe = RegExp(r'^(#{1,6})\s+(.+)$');
final RegExp _dividerRe = RegExp(r'^([-*_])\s*\1\s*\1[\s\-*_]*$');
final RegExp _bulletRe = RegExp(r'^(\s*)([-*+•])\s+(.+)$');
final RegExp _numberedRe = RegExp(r'^(\s*)(\d+)[.)]\s+(.+)$');
final RegExp _tableSepRe = RegExp(r'^\s*\|?\s*:?-{2,}:?\s*(\|\s*:?-{2,}:?\s*)*\|?\s*$');

String _sanitizeHtml(String input) {
  var out = input.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  out = out.replaceAll(_scriptStyleTagRe, '');
  out = out.replaceAll(_brTagRe, '\n');
  out = out.replaceAll(_htmlTagRe, '');
  return out;
}

List<String> _splitTableRow(String line) {
  var trimmed = line.trim();
  if (trimmed.startsWith('|')) trimmed = trimmed.substring(1);
  if (trimmed.endsWith('|')) trimmed = trimmed.substring(0, trimmed.length - 1);
  return trimmed.split('|').map((c) => c.trim()).toList();
}

List<_MdBlock> _parseBlocks(String source) {
  final lines = source.split('\n');
  final blocks = <_MdBlock>[];
  final paragraphBuf = <String>[];
  final quoteBuf = <String>[];

  void flushParagraph() {
    if (paragraphBuf.isEmpty) return;
    final joined = paragraphBuf.join(' ').trim();
    paragraphBuf.clear();
    if (joined.isNotEmpty) {
      blocks.add(_MdBlock(kind: _MdBlockKind.paragraph, text: joined));
    }
  }

  void flushQuote() {
    if (quoteBuf.isEmpty) return;
    final joined = quoteBuf.join('\n').trim();
    quoteBuf.clear();
    if (joined.isNotEmpty) {
      blocks.add(_MdBlock(kind: _MdBlockKind.blockquote, text: joined));
    }
  }

  var i = 0;
  while (i < lines.length) {
    final raw = lines[i];
    final trimmed = raw.trim();

    if (trimmed.startsWith('```')) {
      flushParagraph();
      flushQuote();
      final codeLines = <String>[];
      i++;
      while (i < lines.length && !lines[i].trim().startsWith('```')) {
        codeLines.add(lines[i]);
        i++;
      }
      if (i < lines.length) i++; // skip closing fence if present
      blocks.add(
        _MdBlock(
          kind: _MdBlockKind.codeBlock,
          text: codeLines.join('\n'),
        ),
      );
      continue;
    }

    if (trimmed.isEmpty) {
      flushParagraph();
      flushQuote();
      i++;
      continue;
    }

    if (_dividerRe.hasMatch(trimmed)) {
      flushParagraph();
      flushQuote();
      blocks.add(const _MdBlock(kind: _MdBlockKind.divider));
      i++;
      continue;
    }

    final headingMatch = _headingRe.firstMatch(trimmed);
    if (headingMatch != null) {
      flushParagraph();
      flushQuote();
      final level = headingMatch.group(1)!.length;
      final headingText =
          headingMatch.group(2)!.replaceFirst(RegExp(r'\s+#+$'), '').trim();
      blocks.add(
        _MdBlock(
          kind: _MdBlockKind.heading,
          level: level,
          text: headingText,
        ),
      );
      i++;
      continue;
    }

    // GFM Table detection: header line with '|' followed by separator line.
    if (trimmed.contains('|') &&
        i + 1 < lines.length &&
        _tableSepRe.hasMatch(lines[i + 1])) {
      flushParagraph();
      flushQuote();
      final headers = _splitTableRow(raw);
      final rows = <List<String>>[];
      i += 2;
      while (i < lines.length) {
        final rowLine = lines[i].trim();
        if (rowLine.isEmpty || !rowLine.contains('|')) break;
        rows.add(_splitTableRow(rowLine));
        i++;
      }
      if (headers.isNotEmpty) {
        blocks.add(
          _MdBlock(
            kind: _MdBlockKind.table,
            tableHeaders: headers,
            tableRows: rows,
          ),
        );
      }
      continue;
    }

    if (trimmed.startsWith('>')) {
      flushParagraph();
      final quoteLine = trimmed.replaceFirst(RegExp(r'^>\s?'), '');
      quoteBuf.add(quoteLine);
      i++;
      continue;
    } else {
      flushQuote();
    }

    final bulletMatch = _bulletRe.firstMatch(raw);
    if (bulletMatch != null) {
      flushParagraph();
      final leadingSpaces = bulletMatch.group(1)!.length;
      final level = (leadingSpaces / 2).floor();
      blocks.add(
        _MdBlock(
          kind: _MdBlockKind.bullet,
          level: level,
          text: bulletMatch.group(3)!.trim(),
        ),
      );
      i++;
      continue;
    }

    final numberedMatch = _numberedRe.firstMatch(raw);
    if (numberedMatch != null) {
      flushParagraph();
      final leadingSpaces = numberedMatch.group(1)!.length;
      final level = (leadingSpaces / 2).floor();
      blocks.add(
        _MdBlock(
          kind: _MdBlockKind.numbered,
          level: level,
          indexLabel: numberedMatch.group(2)!,
          text: numberedMatch.group(3)!.trim(),
        ),
      );
      i++;
      continue;
    }

    paragraphBuf.add(trimmed);
    i++;
  }

  flushParagraph();
  flushQuote();
  return blocks;
}

final RegExp _inlinePattern = RegExp(
  r'(\*\*\*[^*]+?\*\*\*|\*\*[^*]+?\*\*|__[^_]+?__|`[^`]+`|\[([^\]]+)\]\(([^)]+)\)|\*[^*\n]+?\*|_[^_\n]+?_)',
);

List<InlineSpan> _parseInlineSpans(
  String text, {
  required TextStyle baseStyle,
  required Color codeBg,
  required Color accentColor,
}) {
  final spans = <InlineSpan>[];
  var cursor = 0;

  for (final match in _inlinePattern.allMatches(text)) {
    if (match.start > cursor) {
      spans.add(TextSpan(text: text.substring(cursor, match.start)));
    }
    final token = match.group(0)!;
    if (token.startsWith('***') && token.endsWith('***') && token.length > 6) {
      spans.add(
        TextSpan(
          text: token.substring(3, token.length - 3),
          style: baseStyle.copyWith(
            fontWeight: FontWeight.w700,
            fontStyle: FontStyle.italic,
          ),
        ),
      );
    } else if ((token.startsWith('**') && token.endsWith('**')) ||
        (token.startsWith('__') && token.endsWith('__'))) {
      final inner = token.substring(2, token.length - 2);
      spans.add(
        TextSpan(
          text: inner,
          style: baseStyle.copyWith(fontWeight: FontWeight.w700),
        ),
      );
    } else if (token.startsWith('`') && token.endsWith('`') && token.length > 2) {
      spans.add(
        TextSpan(
          text: ' ${token.substring(1, token.length - 1)} ',
          style: baseStyle.copyWith(
            fontFamily: 'monospace',
            fontSize: (baseStyle.fontSize ?? 14) - 1.2,
            backgroundColor: codeBg,
          ),
        ),
      );
    } else if (token.startsWith('[') && match.group(2) != null) {
      // Render link label safely without launching untrusted/unsafe URLs.
      spans.add(
        TextSpan(
          text: match.group(2)!,
          style: baseStyle.copyWith(
            color: accentColor,
            fontWeight: FontWeight.w600,
            decoration: TextDecoration.underline,
            decorationColor: accentColor.withValues(alpha: 0.45),
          ),
        ),
      );
    } else if ((token.startsWith('*') && token.endsWith('*')) ||
        (token.startsWith('_') && token.endsWith('_'))) {
      final inner = token.substring(1, token.length - 1);
      spans.add(
        TextSpan(
          text: inner,
          style: baseStyle.copyWith(fontStyle: FontStyle.italic),
        ),
      );
    } else {
      spans.add(TextSpan(text: token));
    }
    cursor = match.end;
  }

  if (cursor < text.length) {
    spans.add(TextSpan(text: text.substring(cursor)));
  }
  return spans;
}
