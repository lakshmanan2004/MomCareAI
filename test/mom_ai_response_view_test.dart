import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momcareai/core/widgets/mom_ai_response_view.dart';

Widget _wrap({
  required Widget child,
  Brightness brightness = Brightness.light,
  double width = 360,
  double textScale = 1.0,
}) {
  return MaterialApp(
    theme: ThemeData(brightness: brightness),
    home: Scaffold(
      body: MediaQuery(
        data: MediaQueryData(
          size: Size(width, 800),
          textScaler: TextScaler.linear(textScale),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: SizedBox(width: width - 32, child: child),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'renders headings, bold, italic, bullets, numbers, divider, and disclaimer without raw Markdown syntax',
    (tester) async {
      const sample = '''
### Understanding your report
Your **Hemoglobin** is recorded as **10.6 g/dL**, which is *important to review* with your obstetrician.

---

### Key measurements and their meanings
| Test | Value | Note |
| --- | --- | --- |
| Hemoglobin | 10.6 g/dL | Discuss with doctor |
| Blood Pressure | 118/76 mmHg | Recorded in visit |

- Keep all original **lab sheets** for your next visit.
- Mention any *fatigue or dizziness* right away.

1. Should I adjust my iron-rich foods?
2. When should we repeat this blood test?
''';

      await tester.pumpWidget(
        _wrap(
          child: const MomAiResponseView(
            content: sample,
            disclaimer:
                'Educational summary only — not a medical diagnosis or prescription.',
            textColor: Color(0xFF3E2230),
            subtitleColor: Color(0xFF6B4C5B),
            accentColor: Color(0xFFD94A7B),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Raw Markdown tokens should not be exposed as visible text.
      expect(find.textContaining('###'), findsNothing);
      expect(find.textContaining('**'), findsNothing);
      expect(find.textContaining('---'), findsNothing);

      // Clean headings and preserved medical values.
      expect(find.text('Understanding your report'), findsOneWidget);
      expect(
        find.text('Key measurements and their meanings'),
        findsOneWidget,
      );
      expect(find.textContaining('10.6 g/dL'), findsWidgets);
      expect(find.textContaining('118/76 mmHg'), findsOneWidget);
      expect(find.text('1.'), findsOneWidget);
      expect(find.text('2.'), findsOneWidget);
      expect(find.byType(Divider), findsOneWidget);
      expect(find.byType(DataTable), findsOneWidget);
      expect(find.byType(MomAiDisclaimerBox), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('strips unsafe HTML and handles malformed Markdown gracefully',
      (tester) async {
    const malformed = '''
<script>alert("xss")</script>
**Unclosed bold heading
<b>Hemoglobin</b> 11.2 g/dL
[Visit Guide](javascript:alert(1))
```
unclosed code block
''';

    await tester.pumpWidget(
      _wrap(
        brightness: Brightness.dark,
        width: 320,
        textScale: 1.4,
        child: const MomAiMarkdownBody(
          data: malformed,
          textColor: Colors.white,
          accentColor: Color(0xFFF48FB1),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('<script>'), findsNothing);
    expect(find.textContaining('alert("xss")'), findsNothing);
    expect(find.textContaining('javascript:'), findsNothing);
    expect(find.textContaining('11.2 g/dL'), findsOneWidget);
    expect(find.textContaining('Visit Guide'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('does not overflow on narrow screens with long responses',
      (tester) async {
    final longText = List.generate(
      12,
      (i) =>
          'Paragraph ${i + 1}: This is a detailed educational explanation for parents with **important medical values** such as 120/80 mmHg that must wrap cleanly on small phones.',
    ).join('\n\n');

    await tester.pumpWidget(
      _wrap(
        width: 320,
        textScale: 1.35,
        child: MomAiResponseView(
          content: longText,
          disclaimer: 'Always review medical results with your doctor.',
          textColor: const Color(0xFF3E2230),
          subtitleColor: const Color(0xFF6B4C5B),
          accentColor: const Color(0xFFD94A7B),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
