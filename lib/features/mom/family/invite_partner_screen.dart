import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../home/mom_dashboard_palette.dart';
import '../home/mom_glass_card.dart';
import 'family_linking_models.dart';

import '../../authentication/auth_controller.dart';
import '../../../core/data/backend_repositories.dart';
import '../../../core/data/family_context_store.dart';

class InvitePartnerScreen extends StatefulWidget {
  const InvitePartnerScreen({super.key});

  @override
  State<InvitePartnerScreen> createState() => _InvitePartnerScreenState();
}

class _InvitePartnerScreenState extends State<InvitePartnerScreen> {
  static final RegExp _emailRegex = RegExp(
    r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$',
  );

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();

  PartnerRelationship? _relationship;
  String? _relationshipError;
  bool _invitationSent = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  bool _sending = false;
  Future<void> _sendInvitation(AppLocalizations l10n) async {
    if (_sending) return;
    FocusScope.of(context).unfocus();
    final formValid = _formKey.currentState?.validate() ?? false;
    final relValid = _relationship != null;

    setState(() {
      _relationshipError = relValid ? null : l10n.relationshipRequired;
    });

    if (!formValid || !relValid) return;

    final auth = AuthController.instance;
    final account = auth.currentUser;
    if (account != null) {
      setState(() => _sending = true);
      try {
        await BackendFamilyDataRepository().createFamily(
          partnerEmail: _emailController.text,
        );
        if (!mounted || auth.currentUser != account) return;
        await FamilyContextStore.shared.loadAll(forceRefresh: true);
        if (!mounted || auth.currentUser != account) return;
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                l10n.isTamil
                    ? 'அழைப்பை அனுப்ப முடியவில்லை. ஏற்கனவே அழைப்பு உள்ளதா எனப் பார்க்கவும்.'
                    : 'Couldn’t send the invitation. Check for an existing invitation or try again.',
              ),
            ),
          );
        }
        return;
      } finally {
        if (mounted) setState(() => _sending = false);
      }
    }
    setState(() {
      _invitationSent = true;
    });
  }

  void _returnToOverview() {
    Navigator.of(context).pop(
      FamilyInvitationState(
        partnerName: _nameController.text.trim(),
        partnerEmail: _emailController.text.trim(),
        relationship: _relationship,
        status: MockInvitationStatus.pending,
      ),
    );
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
          l10n.invitePartnerTitle,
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
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: MomGlassCard(
                  palette: palette,
                  padding: const EdgeInsets.all(22),
                  child: _invitationSent
                      ? _buildSuccessState(palette, l10n)
                      : _buildForm(palette, l10n),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSuccessState(
    MomDashboardPalette palette,
    AppLocalizations l10n,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: palette.badgeFill,
          ),
          child: Icon(
            Icons.mark_email_read_rounded,
            size: 32,
            color: palette.accentColor,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          l10n.invitationPendingLabel,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: palette.titleColor,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.invitationSentSuccess,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13.5,
            height: 1.4,
            color: palette.subtitleColor,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          '${_nameController.text.trim()} · ${_emailController.text.trim()}',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: palette.accentColor,
          ),
        ),
        const SizedBox(height: 22),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: FilledButton(
            onPressed: _returnToOverview,
            style: FilledButton.styleFrom(
              backgroundColor: palette.accentColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: Text(
              l10n.returnToFamilyOverview,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildForm(MomDashboardPalette palette, AppLocalizations l10n) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            l10n.invitePartnerTitle,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: palette.titleColor,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            l10n.familyLinkingSubtitle,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.4,
              color: palette.subtitleColor,
            ),
          ),
          const SizedBox(height: 18),
          TextFormField(
            controller: _nameController,
            style: TextStyle(color: palette.titleColor),
            decoration: InputDecoration(
              labelText: l10n.partnerNameLabel,
              prefixIcon: const Icon(Icons.person_outline_rounded),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            validator: (v) => (v == null || v.trim().isEmpty)
                ? l10n.partnerNameRequired
                : null,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            style: TextStyle(color: palette.titleColor),
            decoration: InputDecoration(
              labelText: l10n.partnerEmailLabel,
              prefixIcon: const Icon(Icons.email_outlined),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            validator: (v) {
              final trimmed = (v ?? '').trim();
              if (trimmed.isEmpty || !_emailRegex.hasMatch(trimmed)) {
                return l10n.partnerEmailInvalid;
              }
              return null;
            },
          ),
          const SizedBox(height: 18),
          Text(
            l10n.relationshipLabel,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: palette.titleColor,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _RelationshipChip(
                palette: palette,
                label: l10n.relHusband,
                selected: _relationship == PartnerRelationship.husband,
                onTap: () => setState(() {
                  _relationship = PartnerRelationship.husband;
                  _relationshipError = null;
                }),
              ),
              _RelationshipChip(
                palette: palette,
                label: l10n.relPartner,
                selected: _relationship == PartnerRelationship.partner,
                onTap: () => setState(() {
                  _relationship = PartnerRelationship.partner;
                  _relationshipError = null;
                }),
              ),
              _RelationshipChip(
                palette: palette,
                label: l10n.relOther,
                selected: _relationship == PartnerRelationship.other,
                onTap: () => setState(() {
                  _relationship = PartnerRelationship.other;
                  _relationshipError = null;
                }),
              ),
            ],
          ),
          if (_relationshipError != null) ...[
            const SizedBox(height: 8),
            Text(
              _relationshipError!,
              style: const TextStyle(
                fontSize: 12.5,
                color: Color(0xFFD9385A),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton(
              onPressed: () => _sendInvitation(l10n),
              style: FilledButton.styleFrom(
                backgroundColor: palette.accentColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Text(
                l10n.sendInvitationButton,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RelationshipChip extends StatelessWidget {
  const _RelationshipChip({
    required this.palette,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final MomDashboardPalette palette;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: palette.accentColor,
      backgroundColor: palette.badgeFill,
      labelStyle: TextStyle(
        fontWeight: FontWeight.w600,
        color: selected ? Colors.white : palette.titleColor,
      ),
      side: BorderSide(
        color: selected ? palette.accentColor : palette.glassBorder,
      ),
    );
  }
}
