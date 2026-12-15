import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../home/mom_dashboard_palette.dart';
import '../home/mom_glass_card.dart';
import 'health_records_screen.dart';
import 'health_tracking_store.dart';

enum _QuestionFilter { all, toAsk, answered }

/// Screen for noting questions/doubts before or after doctor visits and
/// recording the doctor's answers locally.
class DoctorQuestionsScreen extends StatefulWidget {
  const DoctorQuestionsScreen({super.key});

  @override
  State<DoctorQuestionsScreen> createState() => _DoctorQuestionsScreenState();
}

class _DoctorQuestionsScreenState extends State<DoctorQuestionsScreen> {
  final LocalHealthTrackingStore _store = LocalHealthTrackingStore.instance;
  final TextEditingController _quickQuestionController = TextEditingController();
  _QuestionFilter _filter = _QuestionFilter.all;

  @override
  void dispose() {
    _quickQuestionController.dispose();
    super.dispose();
  }

  void _addQuickQuestion() {
    final text = _quickQuestionController.text.trim();
    if (text.isEmpty) return;
    _store.addDoctorQuestion(text);
    _quickQuestionController.clear();
  }

  Future<void> _openEditDialog(DoctorQuestionItem item) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final qCtrl = TextEditingController(text: item.question);
    final aCtrl = TextEditingController(text: item.doctorAnswer);
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: palette.scaffoldBackground,
        title: Text(
          'Question & Doctor Answer',
          style: TextStyle(
            color: palette.titleColor,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: qCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Question *'),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Please enter a question.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: aCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: "Doctor's Answer / Notes (Optional)",
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(ctx).pop(true);
              }
            },
            style: FilledButton.styleFrom(
              backgroundColor: palette.accentColor,
              foregroundColor: Colors.white,
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved == true) {
      final answer = aCtrl.text.trim();
      _store.updateDoctorQuestion(
        item.copyWith(
          question: qCtrl.text.trim(),
          doctorAnswer: answer,
          isAnswered: answer.isNotEmpty ? true : item.isAnswered,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: palette.scaffoldBackground,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: palette.titleColor),
        title: Text(
          l10n.doctorQuestionsTitle,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: palette.titleColor,
          ),
        ),
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: palette.backgroundGradient,
          ),
        ),
        child: SafeArea(
          child: AnimatedBuilder(
            animation: _store,
            builder: (context, _) {
              final all = _store.doctorQuestions;
              final pending = _store.pendingDoctorQuestionsCount;
              final answered = all.length - pending;
              final filtered = all.where((q) {
                return switch (_filter) {
                  _QuestionFilter.all => true,
                  _QuestionFilter.toAsk => !q.isAnswered,
                  _QuestionFilter.answered => q.isAnswered,
                };
              }).toList();

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Quick add card
                        MomGlassCard(
                          palette: palette,
                          borderRadius: 24,
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                l10n.isTamil
                                    ? '$pending கேட்க வேண்டியவை · $answered பதிலளிக்கப்பட்டவை'
                                    : '$pending To Ask · $answered Answered',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: palette.accentColor,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _quickQuestionController,
                                      textInputAction: TextInputAction.done,
                                      onSubmitted: (_) => _addQuickQuestion(),
                                      decoration: InputDecoration(
                                        hintText: l10n.askQuestionHint,
                                        isDense: true,
                                        border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  FilledButton(
                                    onPressed: _addQuickQuestion,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: palette.accentColor,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 12,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    child: Text(l10n.addQuestionLabel),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Filters
                        Row(
                          children: [
                            for (final f in _QuestionFilter.values)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(switch (f) {
                                    _QuestionFilter.all =>
                                      l10n.allCategoriesLabel,
                                    _QuestionFilter.toAsk => l10n.toAskLabel,
                                    _QuestionFilter.answered =>
                                      l10n.answeredLabel,
                                  }),
                                  selected: _filter == f,
                                  onSelected: (_) => setState(() => _filter = f),
                                  selectedColor: palette.accentColor
                                      .withValues(alpha: 0.18),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        if (filtered.isEmpty)
                          MomGlassCard(
                            palette: palette,
                            borderRadius: 22,
                            padding: const EdgeInsets.all(22),
                            child: Text(
                              all.isEmpty
                                  ? l10n.noQuestionsYet
                                  : (l10n.isTamil
                                      ? 'இந்த வடிப்பானில் கேள்விகள் இல்லை.'
                                      : 'No questions in this filter.'),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13.5,
                                color: palette.subtitleColor,
                              ),
                            ),
                          )
                        else
                          ...filtered.map(
                            (q) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: MomGlassCard(
                                palette: palette,
                                borderRadius: 20,
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Checkbox(
                                          value: q.isAnswered,
                                          activeColor: palette.accentColor,
                                          onChanged: (_) =>
                                              _store.toggleDoctorQuestionAnswered(
                                            q.id,
                                          ),
                                        ),
                                        Expanded(
                                          child: Padding(
                                            padding:
                                                const EdgeInsets.only(top: 10),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  q.question,
                                                  style: TextStyle(
                                                    fontSize: 14.5,
                                                    fontWeight: FontWeight.w600,
                                                    decoration: q.isAnswered
                                                        ? TextDecoration
                                                            .lineThrough
                                                        : null,
                                                    color: q.isAnswered
                                                        ? palette.subtitleColor
                                                        : palette.titleColor,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  formatRecordDate(q.createdAt),
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    color:
                                                        palette.subtitleColor,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        IconButton(
                                          onPressed: () => _openEditDialog(q),
                                          icon: Icon(
                                            Icons.edit_outlined,
                                            size: 18,
                                            color: palette.accentColor,
                                          ),
                                        ),
                                        IconButton(
                                          onPressed: () =>
                                              _store.deleteDoctorQuestion(q.id),
                                          icon: const Icon(
                                            Icons.delete_outline_rounded,
                                            size: 18,
                                            color: Color(0xFFD9385A),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (q.doctorAnswer.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: palette.badgeFill,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Text(
                                          "Doctor's Answer: ${q.doctorAnswer}",
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: palette.titleColor,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
