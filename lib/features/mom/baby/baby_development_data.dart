import 'package:material_ui/material_ui.dart';

enum BabyDevelopmentLoadStatus { loading, ready, empty, error }

class BabyDevelopmentTopic {
  const BabyDevelopmentTopic({
    required this.id,
    required this.title,
    required this.summary,
    required this.icon,
  });

  final String id;
  final String title;
  final String summary;
  final IconData icon;
}

class BabyWeekReference {
  const BabyWeekReference({
    required this.week,
    required this.trimesterLabel,
    required this.sizeComparison,
    required this.estimatedLength,
    required this.estimatedWeight,
    required this.topics,
    required this.momBodyChanges,
    required this.momBodySymptoms,
    required this.isEducationalEstimate,
  });

  final int week;
  final String trimesterLabel;
  final String sizeComparison;
  final String estimatedLength;
  final String estimatedWeight;
  final List<BabyDevelopmentTopic> topics;
  final String momBodyChanges;
  final List<String> momBodySymptoms;
  final bool isEducationalEstimate;
}

/// Educational reference source for weekly baby development.
///
/// Note: Values are general educational placeholders awaiting connection to a
/// medically reviewed pregnancy content repository.
class BabyDevelopmentDataSource {
  BabyDevelopmentDataSource._();

  static const int minWeek = 1;
  static const int maxWeek = 40;

  static Future<BabyWeekReference> loadWeek(int week) async {
    await Future<void>.delayed(const Duration(milliseconds: 60));
    final safeWeek = week.clamp(minWeek, maxWeek);
    return referenceForWeek(safeWeek);
  }

  static BabyWeekReference referenceForWeek(int week) {
    final safeWeek = week.clamp(minWeek, maxWeek);
    final trimester = safeWeek <= 13
        ? '1st Trimester'
        : (safeWeek <= 27 ? '2nd Trimester' : '3rd Trimester');

    final snapshot = _weekSnapshots[safeWeek];
    final size = snapshot?.size ?? _fallbackSize(safeWeek);
    final length = snapshot?.length ?? _fallbackLength(safeWeek);
    final weight = snapshot?.weight ?? _fallbackWeight(safeWeek);

    return BabyWeekReference(
      week: safeWeek,
      trimesterLabel: trimester,
      sizeComparison: size,
      estimatedLength: length,
      estimatedWeight: weight,
      isEducationalEstimate: true,
      topics: _topicsForTrimester(safeWeek, trimester),
      momBodyChanges: _momChangesForTrimester(safeWeek, trimester),
      momBodySymptoms: _momSymptomsForTrimester(safeWeek),
    );
  }

  static List<BabyDevelopmentTopic> _topicsForTrimester(
    int week,
    String trimester,
  ) {
    if (week <= 13) {
      return const [
        BabyDevelopmentTopic(
          id: 'physical',
          title: 'Forming tiny features',
          summary:
              'Early limb buds, facial features, and foundational structures begin taking shape.',
          icon: Icons.accessibility_new_rounded,
        ),
        BabyDevelopmentTopic(
          id: 'organs',
          title: 'Early organ foundations',
          summary:
              'Major organ systems, including the heart and digestive tract, begin developing.',
          icon: Icons.favorite_border_rounded,
        ),
        BabyDevelopmentTopic(
          id: 'brain',
          title: 'Growing neural pathways',
          summary:
              'The neural tube develops into early brain and spinal cord connections.',
          icon: Icons.psychology_outlined,
        ),
        BabyDevelopmentTopic(
          id: 'movements',
          title: 'Subtle early reflexes',
          summary:
              'Gentle reflexive movements begin, though they are usually too small to feel yet.',
          icon: Icons.waves_rounded,
        ),
      ];
    }

    if (week <= 27) {
      return const [
        BabyDevelopmentTopic(
          id: 'sensory',
          title: 'Hearing your voice',
          summary:
              'Inner ear pathways are maturing — talk, sing, or play soft music.',
          icon: Icons.hearing_rounded,
        ),
        BabyDevelopmentTopic(
          id: 'physical',
          title: 'Growing tiny nails',
          summary:
              'Fingernails, toenails, and fine protective hair continue forming.',
          icon: Icons.back_hand_outlined,
        ),
        BabyDevelopmentTopic(
          id: 'sleep',
          title: 'Sleeping & waking',
          summary:
              'Baby develops more regular rest and active cycles inside the womb.',
          icon: Icons.nightlight_outlined,
        ),
        BabyDevelopmentTopic(
          id: 'heartbeat',
          title: 'Stronger heartbeat & kicks',
          summary:
              'Muscles strengthen, turning early flutters into clearer stretches and kicks.',
          icon: Icons.favorite_border_rounded,
        ),
      ];
    }

    return const [
      BabyDevelopmentTopic(
        id: 'physical',
        title: 'Gaining healthy weight',
        summary:
            'Baby builds fat layers beneath the skin to support warmth after birth.',
        icon: Icons.accessibility_new_rounded,
      ),
      BabyDevelopmentTopic(
        id: 'organs',
        title: 'Maturing lungs & organs',
        summary:
            'Lungs and digestive organs complete final preparation steps for birth.',
        icon: Icons.favorite_border_rounded,
      ),
      BabyDevelopmentTopic(
        id: 'brain',
        title: 'Recognizing familiar voices',
        summary:
            'Rapid brain growth supports coordination, light perception, and sound recognition.',
        icon: Icons.hearing_rounded,
      ),
      BabyDevelopmentTopic(
        id: 'movements',
        title: 'Rhythmic rolls & stretches',
        summary:
            'Movements feel more like strong rolls as baby settles into position.',
        icon: Icons.waves_rounded,
      ),
    ];
  }

  static List<String> _momSymptomsForTrimester(int week) {
    if (week <= 13) {
      return const ['Fatigue', 'Nausea', 'Heightened smell', 'Tenderness'];
    }
    if (week <= 27) {
      return const ['Backache', 'Leg cramps', 'Heartburn', 'More energy'];
    }
    return const ['Pelvic pressure', 'Swelling', 'Shortness of breath', 'Restless sleep'];
  }

  static String _momChangesForTrimester(int week, String trimester) {
    if (week <= 13) {
      return 'During the 1st Trimester, rising pregnancy hormones commonly bring fatigue, heightened smell, breast tenderness, and occasional nausea. Gentle rest and small, balanced meals can help.';
    }
    if (week <= 27) {
      return 'During the 2nd Trimester, energy often steadies while your growing bump may bring mild lower-back or round-ligament tension. Supportive posture and hydration are helpful.';
    }
    return 'During the 3rd Trimester, extra weight and baby growth can cause pelvic pressure, shortness of breath, or sleep discomfort. Side-lying rest and regular prenatal checkups are important.';
  }

  static String _fallbackSize(int week) {
    if (week <= 6) return 'Tiny seed';
    if (week <= 10) return 'Strawberry';
    if (week <= 14) return 'Peach';
    if (week <= 18) return 'Sweet pepper';
    if (week <= 22) return 'Papaya';
    if (week <= 26) return 'Ear of corn';
    if (week <= 30) return 'Cabbage';
    if (week <= 34) return 'Cantaloupe';
    if (week <= 37) return 'Honeydew';
    return 'Small watermelon';
  }

  static String _fallbackLength(int week) {
    if (week < 8) return 'Under 2 cm (est.)';
    final approxCm = ((week - 6) * 1.45).round().clamp(2, 52);
    return '~$approxCm cm (est.)';
  }

  static String _fallbackWeight(int week) {
    if (week < 12) return 'Under 15 g (est.)';
    if (week <= 20) return '~${(week - 10) * 30} g (est.)';
    if (week <= 30) return '~${300 + ((week - 20) * 110)} g (est.)';
    return '~${1400 + ((week - 30) * 210)} g (est.)';
  }

  static const Map<int, ({String size, String length, String weight})>
      _weekSnapshots = {
    12: (size: 'Plum', length: '~5.4 cm (est.)', weight: '~14 g (est.)'),
    16: (size: 'Avocado', length: '~11.6 cm (est.)', weight: '~100 g (est.)'),
    20: (size: 'Banana', length: '~25.6 cm (est.)', weight: '~300 g (est.)'),
    24: (size: 'Ear of corn', length: '~30 cm (est.)', weight: '~600 g (est.)'),
    28: (size: 'Eggplant', length: '~37.6 cm (est.)', weight: '~1.0 kg (est.)'),
    32: (size: 'Squash', length: '~42.4 cm (est.)', weight: '~1.7 kg (est.)'),
    36: (size: 'Romaine', length: '~47.4 cm (est.)', weight: '~2.6 kg (est.)'),
    40: (
      size: 'Small watermelon',
      length: '~51 cm (est.)',
      weight: '~3.4 kg (est.)',
    ),
  };
}
