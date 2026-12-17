import 'package:material_ui/material_ui.dart';

import '../../../core/security/account_session_cleanup.dart';
import '../../../app/localization/app_localizations.dart';
import '../home/mom_dashboard_palette.dart';
import '../home/mom_glass_card.dart';

enum BabyNameGender { girl, boy, unisex }

enum _BabyNameFilter { all, girl, boy, unisex, saved }

class BabyNameIdea {
  const BabyNameIdea({
    required this.id,
    required this.name,
    required this.meaning,
    required this.gender,
    this.isFavorite = false,
    this.isCustom = false,
  });

  final String id;
  final String name;
  final String meaning;
  final BabyNameGender gender;
  final bool isFavorite;
  final bool isCustom;

  BabyNameIdea copyWith({bool? isFavorite}) {
    return BabyNameIdea(
      id: id,
      name: name,
      meaning: meaning,
      gender: gender,
      isFavorite: isFavorite ?? this.isFavorite,
      isCustom: isCustom,
    );
  }
}

List<BabyNameIdea> _defaultSampleNames() => const [
  BabyNameIdea(
    id: 'bn_1',
    name: 'Aadhya',
    meaning: 'First power, beginning',
    gender: BabyNameGender.girl,
  ),
  BabyNameIdea(
    id: 'bn_2',
    name: 'Iniya',
    meaning: 'Sweet and gentle',
    gender: BabyNameGender.girl,
  ),
  BabyNameIdea(
    id: 'bn_3',
    name: 'Kavin',
    meaning: 'Graceful and handsome',
    gender: BabyNameGender.boy,
  ),
  BabyNameIdea(
    id: 'bn_4',
    name: 'Aarav',
    meaning: 'Peaceful and calm',
    gender: BabyNameGender.boy,
  ),
  BabyNameIdea(
    id: 'bn_5',
    name: 'Nila',
    meaning: 'Moonlight',
    gender: BabyNameGender.girl,
  ),
  BabyNameIdea(
    id: 'bn_6',
    name: 'Anbu',
    meaning: 'Love and kindness',
    gender: BabyNameGender.unisex,
  ),
  BabyNameIdea(
    id: 'bn_7',
    name: 'Vihaan',
    meaning: 'Dawn, new beginning',
    gender: BabyNameGender.boy,
  ),
  BabyNameIdea(
    id: 'bn_8',
    name: 'Yazhini',
    meaning: 'Melodious like a harp',
    gender: BabyNameGender.girl,
  ),
  BabyNameIdea(
    id: 'bn_9',
    name: 'Aryan',
    meaning: 'Noble and kind',
    gender: BabyNameGender.unisex,
  ),
];

/// Session-local store for Baby Name Ideas & saved favorites.
class LocalBabyNamesStore extends ChangeNotifier {
  LocalBabyNamesStore() : _names = List.of(_defaultSampleNames());

  static final LocalBabyNamesStore instance = _createInstance();

  static LocalBabyNamesStore _createInstance() {
    final store = LocalBabyNamesStore();
    AccountSessionCleanup.register(store, store.clearForAccountChange);
    return store;
  }

  List<BabyNameIdea> _names;

  List<BabyNameIdea> get names => List.unmodifiable(_names);
  int get savedCount => _names.where((n) => n.isFavorite).length;

  void toggleFavorite(String id) {
    final idx = _names.indexWhere((n) => n.id == id);
    if (idx != -1) {
      _names[idx] = _names[idx].copyWith(isFavorite: !_names[idx].isFavorite);
      notifyListeners();
    }
  }

  void addCustomName({
    required String name,
    required String meaning,
    required BabyNameGender gender,
  }) {
    _names.insert(
      0,
      BabyNameIdea(
        id: 'bn_custom_${DateTime.now().microsecondsSinceEpoch}',
        name: name,
        meaning: meaning,
        gender: gender,
        isFavorite: true,
        isCustom: true,
      ),
    );
    notifyListeners();
  }

  void deleteCustomName(String id) {
    _names.removeWhere((n) => n.id == id && n.isCustom);
    notifyListeners();
  }

  void resetForTest() {
    clearForAccountChange();
  }

  void clearForAccountChange() {
    _names = List.of(_defaultSampleNames());
    notifyListeners();
  }
}

/// Baby Name Ideas screen with curated sample names, search, gender/saved
/// filters, favorite toggles, and custom name addition.
class BabyNamesScreen extends StatefulWidget {
  const BabyNamesScreen({super.key});

  @override
  State<BabyNamesScreen> createState() => _BabyNamesScreenState();
}

class _BabyNamesScreenState extends State<BabyNamesScreen> {
  final LocalBabyNamesStore _store = LocalBabyNamesStore.instance;
  final TextEditingController _searchController = TextEditingController();
  _BabyNameFilter _filter = _BabyNameFilter.all;
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _genderLabel(BabyNameGender g, bool isTamil) {
    return switch (g) {
      BabyNameGender.girl => isTamil ? 'பெண்' : 'Girl',
      BabyNameGender.boy => isTamil ? 'ஆண்' : 'Boy',
      BabyNameGender.unisex => isTamil ? 'இருபாலர்' : 'Unisex',
    };
  }

  Future<void> _openAddNameDialog() async {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final nameCtrl = TextEditingController();
    final meaningCtrl = TextEditingController();
    var gender = BabyNameGender.girl;
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: palette.scaffoldBackground,
          title: Text(
            l10n.isTamil ? 'புதிய பெயர் சேர்' : 'Add Baby Name Idea',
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
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: l10n.isTamil ? 'பெயர் *' : 'Baby Name *',
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? (l10n.isTamil
                            ? 'தயவுசெய்து பெயரை உள்ளிடவும்.'
                            : 'Please enter a baby name.')
                      : null,
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<BabyNameGender>(
                  initialValue: gender,
                  dropdownColor: palette.scaffoldBackground,
                  decoration: InputDecoration(
                    labelText: l10n.isTamil ? 'வகை' : 'Category',
                  ),
                  items: BabyNameGender.values
                      .map(
                        (g) => DropdownMenuItem(
                          value: g,
                          child: Text(_genderLabel(g, l10n.isTamil)),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => gender = val);
                  },
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: meaningCtrl,
                  decoration: InputDecoration(
                    labelText: l10n.isTamil
                        ? 'பொருள் (விருப்பம்)'
                        : 'Meaning (Optional)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l10n.cancelLabel),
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
              child: Text(l10n.saveLabel),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      _store.addCustomName(
        name: nameCtrl.text.trim(),
        meaning: meaningCtrl.text.trim().isEmpty
            ? (l10n.isTamil ? 'தனிப்பயன் பெயர்' : 'Custom name idea')
            : meaningCtrl.text.trim(),
        gender: gender,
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
          l10n.babyNameIdeasTitle,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: palette.titleColor,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: _openAddNameDialog,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(l10n.addLabel),
              style: FilledButton.styleFrom(
                backgroundColor: palette.accentColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
        ],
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
              final q = _query.trim().toLowerCase();
              final filtered = _store.names.where((item) {
                final matchesFilter = switch (_filter) {
                  _BabyNameFilter.all => true,
                  _BabyNameFilter.girl => item.gender == BabyNameGender.girl,
                  _BabyNameFilter.boy => item.gender == BabyNameGender.boy,
                  _BabyNameFilter.unisex =>
                    item.gender == BabyNameGender.unisex,
                  _BabyNameFilter.saved => item.isFavorite,
                };
                if (!matchesFilter) return false;
                if (q.isEmpty) return true;
                return item.name.toLowerCase().contains(q) ||
                    item.meaning.toLowerCase().contains(q);
              }).toList();

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        MomGlassCard(
                          palette: palette,
                          borderRadius: 22,
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  color: palette.badgeFill,
                                ),
                                child: Icon(
                                  Icons.auto_awesome_rounded,
                                  color: palette.accentColor,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l10n.isTamil
                                          ? 'சேமிக்கப்பட்ட பெயர்கள்: ${_store.savedCount}'
                                          : 'Saved Favourites: ${_store.savedCount}',
                                      style: TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w700,
                                        color: palette.titleColor,
                                      ),
                                    ),
                                    Text(
                                      l10n.isTamil
                                          ? 'மாதிரிப் பெயர்கள் · உங்கள் விருப்பங்களைச் சேமிக்கலாம்'
                                          : 'Sample name ideas · Save your favourites locally',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: palette.subtitleColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _searchController,
                          onChanged: (v) => setState(() => _query = v),
                          decoration: InputDecoration(
                            hintText: l10n.isTamil
                                ? 'பெயர் அல்லது பொருள் தேடு...'
                                : 'Search names or meanings...',
                            prefixIcon: const Icon(Icons.search_rounded),
                            filled: true,
                            fillColor: palette.glassFillGradient.first,
                            isDense: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(18),
                              borderSide: BorderSide(
                                color: palette.glassBorder,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(18),
                              borderSide: BorderSide(
                                color: palette.glassBorder,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final f in _BabyNameFilter.values)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    label: Text(switch (f) {
                                      _BabyNameFilter.all =>
                                        l10n.allCategoriesLabel,
                                      _BabyNameFilter.girl =>
                                        l10n.isTamil ? 'பெண்' : 'Girl',
                                      _BabyNameFilter.boy =>
                                        l10n.isTamil ? 'ஆண்' : 'Boy',
                                      _BabyNameFilter.unisex =>
                                        l10n.isTamil ? 'இருபாலர்' : 'Unisex',
                                      _BabyNameFilter.saved =>
                                        l10n.isTamil ? 'பிடித்தவை' : 'Saved',
                                    }),
                                    selected: _filter == f,
                                    onSelected: (_) =>
                                        setState(() => _filter = f),
                                    selectedColor: palette.accentColor
                                        .withValues(alpha: 0.18),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (filtered.isEmpty)
                          MomGlassCard(
                            palette: palette,
                            borderRadius: 20,
                            padding: const EdgeInsets.all(22),
                            child: Text(
                              l10n.isTamil
                                  ? 'இந்த வடிப்பானில் பெயர்கள் எதுவும் இல்லை.'
                                  : 'No baby names match this filter yet.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13.5,
                                color: palette.subtitleColor,
                              ),
                            ),
                          )
                        else
                          ...filtered.map(
                            (item) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: MomGlassCard(
                                palette: palette,
                                borderRadius: 20,
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Text(
                                                item.name,
                                                style: TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w700,
                                                  color: palette.titleColor,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 2,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: palette.badgeFill,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                        999,
                                                      ),
                                                ),
                                                child: Text(
                                                  _genderLabel(
                                                    item.gender,
                                                    l10n.isTamil,
                                                  ),
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                    color: palette.accentColor,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            item.meaning,
                                            style: TextStyle(
                                              fontSize: 13,
                                              color: palette.subtitleColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (item.isCustom)
                                      IconButton(
                                        onPressed: () =>
                                            _store.deleteCustomName(item.id),
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          size: 19,
                                          color: Color(0xFFD9385A),
                                        ),
                                      ),
                                    IconButton(
                                      onPressed: () =>
                                          _store.toggleFavorite(item.id),
                                      icon: Icon(
                                        item.isFavorite
                                            ? Icons.favorite_rounded
                                            : Icons.favorite_border_rounded,
                                        color: item.isFavorite
                                            ? palette.accentColor
                                            : palette.subtitleColor,
                                      ),
                                    ),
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
