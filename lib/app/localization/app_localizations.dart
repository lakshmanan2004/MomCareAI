import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'app_locale_controller.dart';

/// Centralized English and Tamil strings for MomCare AI.
class AppLocalizations {
  const AppLocalizations(this.locale);

  final Locale locale;

  bool get isTamil => locale.languageCode == 'ta';

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        AppLocalizations(AppLocaleController.locale.value);
  }

  // Language Selection Screen
  String get chooseLanguageTitle =>
      isTamil ? 'உங்கள் மொழியைத் தேர்ந்தெடுக்கவும்' : 'Choose Your Language';
  String get chooseLanguageSubtitle => isTamil
      ? 'உங்கள் கர்ப்பப் பயணத்திற்கு விருப்பமான மொழியைத் தேர்ந்தெடுக்கவும்.'
      : 'Select your preferred language for your pregnancy journey.';
  String get englishTitle => 'English';
  String get englishSubtitle => 'Continue in English';
  String get tamilTitle => 'தமிழ்';
  String get tamilSubtitle => 'தமிழில் தொடரவும்';
  String get continueLabel => isTamil ? 'தொடரவும்' : 'Continue';

  // Splash Screen
  String get splashTagline => isTamil
      ? 'அன்புடன் இணைந்த கர்ப்பப் பராமரிப்பு'
      : 'Connected Pregnancy Care';

  // Onboarding Screen
  String get onboardingTitle1 =>
      isTamil ? 'உங்கள் பயணம், எங்கள் அக்கறை' : 'Your Journey, Our Care';
  String get onboardingDesc1 => isTamil
      ? 'கர்ப்ப காலத்தின் ஒவ்வொரு வாரத்தையும் தனிப்பட்ட வழிகாட்டுதலுடன் கண்காணிக்கவும்.'
      : 'Track every week of your pregnancy with thoughtful, personalized guidance.';
  String get onboardingTitle2 => isTamil
      ? 'ஒவ்வொரு தருணத்திற்கும் பராமரிப்பு'
      : 'Care for Every Little Moment';
  String get onboardingDesc2 => isTamil
      ? 'ஆரோக்கியம், ஊட்டச்சத்து மற்றும் மருத்துவப் பதிவுகளை ஒரே இடத்தில் பாதுகாக்கவும்.'
      : 'Keep vitals, nutrition, and clinic notes organized in one calm place.';
  String get onboardingTitle3 => isTamil
      ? 'ஒவ்வொரு அடியிலும் ஒன்றாக'
      : 'Together Through Every Step';
  String get onboardingDesc3 => isTamil
      ? 'முக்கிய மைல்கற்களை உங்கள் துணையுடன் பகிர்ந்து இணைந்திருங்கள்.'
      : 'Stay connected with your partner through every milestone.';
  String get onboardingNext => isTamil ? 'அடுத்து' : 'Next';
  String get onboardingBack => isTamil ? 'பின்செல்' : 'Back';
  String get onboardingSkip => isTamil ? 'தவிர்' : 'Skip';
  String get onboardingGetStarted => isTamil ? 'தொடங்குங்கள்' : 'Get Started';

  // Portal Selection Screen
  String get portalWelcomeTitle =>
      isTamil ? 'MomCare AI-க்கு வரவேற்கிறோம்' : 'Welcome to MomCare AI';
  String get portalWelcomeSubtitle => isTamil
      ? 'இணைந்த கர்ப்பப் பயணத்திற்கு உங்கள் இடத்தைத் தேர்ந்தெடுக்கவும்.'
      : 'Choose your space for a more connected pregnancy journey.';
  String get momPortalTitle => isTamil ? 'அம்மா போர்டல்' : 'Mom Portal';
  String get momPortalDesc => isTamil
      ? 'கர்ப்பப் பராமரிப்பு, ஆரோக்கியம் மற்றும் குழந்தையின் வளர்ச்சிக்கான உங்கள் தனிப்பட்ட இடம்.'
      : 'Your personal space for pregnancy care, health tracking and baby development.';
  String get dadPortalTitle => isTamil ? 'அப்பா போர்டல்' : 'Dad Portal';
  String get dadPortalDesc => isTamil
      ? 'உங்கள் துணையை ஆதரித்து ஒவ்வொரு சிறப்பு மைல்கல்லையும் பின்தொடரவும்.'
      : 'Stay connected, support your partner and follow every special milestone.';

  // Mom Bottom Navigation
  String get navHome => isTamil ? 'முகப்பு' : 'Home';
  String get navBaby => isTamil ? 'குழந்தை' : 'Baby';
  String get navHealth => isTamil ? 'நலம்' : 'Health';
  String get navAi => isTamil ? 'AI' : 'AI';
  String get navProfile => isTamil ? 'சுயவிவரம்' : 'Profile';

  // Mom Home Dashboard
  String get goodMorningMom =>
      isTamil ? 'காலை வணக்கம் அம்மா!' : 'Good Morning Mom!';
  String get homeSubtitle => isTamil
      ? 'ஒவ்வொரு நாளும் அழகான ஒரு பயணம்.'
      : 'One beautiful day at a time.';
  String get quickAccess => isTamil ? 'விரைவு அணுகல்' : 'Quick Access';
  String get dailyWellness => isTamil ? 'தினசரி நலம்' : 'Daily Wellness';
  String get samplePreview => isTamil ? 'மாதிரி காட்சி' : 'Sample Preview';
  String get notificationsTitle => isTamil ? 'அறிவிப்புகள்' : 'Notifications';
  String get closeLabel => isTamil ? 'மூடு' : 'Close';
  String get weekLabel => isTamil ? 'வாரம்' : 'Week';
  String get daysRemainingLabel =>
      isTamil ? 'மீதமுள்ள நாட்கள்' : 'Days remaining';
  String get waterIntakeLabel =>
      isTamil ? 'நீர் அருந்திய அளவு' : 'Water Intake';
  String get glassesLabel => isTamil ? 'குவளைகள்' : 'glasses';
  String get todaysChecklistLabel =>
      isTamil ? 'இன்றைய சரிபார்ப்பு பட்டியல்' : "Today's Checklist";
  String get dailyCareTipLabel =>
      isTamil ? 'தினசரி பராமரிப்பு குறிப்பு' : 'Daily Care Tip';

  String quickFeatureTitle(String id, String fallback) {
    if (!isTamil) return fallback;
    return switch (id) {
      'baby_development' => 'குழந்தை வளர்ச்சி',
      'health_records' => 'மருத்துவப் பதிவுகள்',
      'nutrition_diet' => 'ஊட்டச்சத்து & உணவு',
      'appointments' => 'மருத்துவ சந்திப்புகள்',
      'mood_tracker' => 'மனநிலை கண்காணிப்பு',
      'kick_counter' => 'உதை எண்ணிக்கை',
      _ => fallback,
    };
  }

  String quickFeatureDesc(String id, String fallback) {
    if (!isTamil) return fallback;
    return switch (id) {
      'baby_development' => 'வாராந்திர வளர்ச்சி & மைல்கற்கள்',
      'health_records' => 'உடல் நலம், அறிக்கைகள் & குறிப்புகள்',
      'nutrition_diet' => 'சமச்சீர் உணவு வழிகாட்டுதல்',
      'appointments' => 'வரவிருக்கும் மருத்துவ வருகைகள்',
      'mood_tracker' => 'தினசரி மனநிலை பதிவு',
      'kick_counter' => 'குழந்தை அசைவுகளைக் கண்காணிக்கவும்',
      _ => fallback,
    };
  }

  // Baby Development
  String get babyDevelopmentTitle =>
      isTamil ? 'குழந்தை வளர்ச்சி' : 'Baby Development';
  String get keyMilestonesLabel =>
      isTamil ? 'முக்கிய மைல்கற்கள்' : 'Key Milestones';

  // Baby Development detail labels and educational content.
  String get yourBabyLabel => isTamil ? 'உங்கள் குழந்தை' : 'Your baby';
  String trimesterLabel(int week) {
    if (!isTamil) return week <= 13 ? '1st trimester' : (week <= 27 ? '2nd trimester' : '3rd trimester');
    return week <= 13 ? 'முதல் மூன்று மாதம்' : (week <= 27 ? 'இரண்டாம் மூன்று மாதம்' : 'மூன்றாம் மூன்று மாதம்');
  }
  String get weekShortLabel => isTamil ? 'வா.' : 'Wk';
  String get educationalEstimateLabel => isTamil ? 'கல்வி மதிப்பீடு' : 'Educational Estimate';
  String get bookmarkLabel => isTamil ? 'இந்த வாரத்தை சேமி' : 'Bookmark week';
  String get removeBookmarkLabel => isTamil ? 'சேமித்த வாரத்தை நீக்கு' : 'Remove bookmark';
  String sizeOfLabel(String size) => isTamil ? '$size அளவு' : 'Size of a $size';
  String get lengthLabel => isTamil ? 'நீளம்' : 'Length';
  String get weightLabel => isTamil ? 'எடை' : 'Weight';
  String get thisWeekBabyLabel => isTamil ? 'இந்த வாரம் குழந்தையின் வளர்ச்சி' : 'This week baby is...';
  String get momsBodyThisWeekLabel => isTamil ? 'இந்த வாரம் அம்மாவின் உடலில்' : "Mom's body this week";
  String loadingWeekLabel(int week) => isTamil ? '$week-ஆம் வார விவரங்கள் ஏற்றப்படுகின்றன...' : 'Loading Week $week...';
  String get noDevelopmentDetailsLabel => isTamil ? 'இந்த வாரத்திற்கான வளர்ச்சி விவரங்கள் இன்னும் இல்லை.' : 'No development details available for this week yet.';
  String get unableToLoadWeekLabel => isTamil ? 'வார விவரங்களை ஏற்ற முடியவில்லை' : 'Unable to load week details';
  String get tryAgainLabel => isTamil ? 'மீண்டும் முயற்சி' : 'Try Again';

  String babyTopicTitle(String id, String fallback) {
    if (!isTamil) return fallback;
    return switch (id) {
      'sensory' => 'உங்கள் குரலைக் கேட்கிறது',
      'physical' => fallback == 'Growing tiny nails' ? 'சிறிய நகங்கள் வளர்கின்றன' : 'ஆரோக்கியமான எடை அதிகரிப்பு',
      'sleep' => 'தூக்கம் மற்றும் விழிப்பு',
      'heartbeat' => 'வலுவான இதயத் துடிப்பு மற்றும் அசைவுகள்',
      'organs' => 'நுரையீரல் மற்றும் உறுப்புகள் முதிர்கின்றன',
      'brain' => 'பழக்கமான குரல்களை அறிதல்',
      'movements' => 'ஒழுங்கான உருளல்கள் மற்றும் நீட்டல்கள்',
      _ => fallback,
    };
  }

  String babyTopicSummary(String id, String fallback) {
    if (!isTamil) return fallback;
    return switch (id) {
      'sensory' => 'உள் காது வளர்ந்து வருகிறது — பேசவும், பாடவும் அல்லது மென்மையான இசையை ஒலிக்கவும்.',
      'physical' => fallback.startsWith('Fingernails') ? 'கைநகங்கள், கால்நகங்கள் மற்றும் மென்மையான பாதுகாப்பு முடி தொடர்ந்து உருவாகின்றன.' : 'பிறந்த பிறகு உடல் வெப்பத்தைப் பாதுகாக்க தோலுக்குக் கீழ் கொழுப்பு அடுக்குகள் உருவாகின்றன.',
      'sleep' => 'கருப்பையில் குழந்தையின் ஓய்வு மற்றும் செயல்பாட்டு சுழற்சிகள் மேலும் ஒழுங்காகின்றன.',
      'heartbeat' => 'தசைகள் வலுப்பெற்று, மென்மையான அசைவுகள் தெளிவான நீட்டல்கள் மற்றும் உதைகளாக மாறுகின்றன.',
      'organs' => 'பிறப்புக்கான இறுதி தயாரிப்புகளில் நுரையீரலும் செரிமான உறுப்புகளும் முன்னேறுகின்றன.',
      'brain' => 'மூளை வளர்ச்சி, ஒத்திசைவு, ஒளி உணர்வு மற்றும் ஒலி அறிதலை ஆதரிக்கிறது.',
      'movements' => 'குழந்தை நிலைபெறும்போது அசைவுகள் வலுவான உருளல்களாக உணரப்படலாம்.',
      _ => fallback,
    };
  }

  String babyBodyChanges(String fallback) {
    if (!isTamil) return fallback;
    if (fallback.startsWith('During the 1st')) return 'முதல் மூன்று மாதங்களில் ஹார்மோன் மாற்றங்களால் சோர்வு, வாசனை உணர்வு அதிகரிப்பு, மார்பக மென்மை மற்றும் அவ்வப்போது வாந்தி உணர்வு ஏற்படலாம். மென்மையான ஓய்வும் சமநிலையான சிறு உணவுகளும் உதவலாம்.';
    if (fallback.startsWith('During the 2nd')) return 'இரண்டாம் மூன்று மாதங்களில் சக்தி சீராகலாம்; வளர்ந்து வரும் வயிற்றால் லேசான கீழ்முதுகு அல்லது தசைநார் இழுப்பு இருக்கலாம். சரியான உட்காரும் நிலையும் போதுமான நீரும் உதவும்.';
    return 'மூன்றாம் மூன்று மாதங்களில் கூடுதல் எடை மற்றும் குழந்தையின் வளர்ச்சியால் இடுப்பில் அழுத்தம், மூச்சுத்திணறல் அல்லது தூக்க சிரமம் இருக்கலாம். பக்கவாட்டில் ஓய்வும் வழக்கமான கர்ப்ப பரிசோதனைகளும் முக்கியம்.';
  }

  String babySymptom(String symptom) {
    if (!isTamil) return symptom;
    return switch (symptom) {
      'Fatigue' => 'சோர்வு', 'Nausea' => 'வாந்தி உணர்வு', 'Heightened smell' => 'வாசனை உணர்வு அதிகம்', 'Tenderness' => 'மென்மை',
      'Backache' => 'முதுகுவலி', 'Leg cramps' => 'கால் தசைப்பிடிப்பு', 'Heartburn' => 'நெஞ்செரிச்சல்', 'More energy' => 'அதிக சக்தி',
      'Pelvic pressure' => 'இடுப்பு அழுத்தம்', 'Swelling' => 'வீக்கம்', 'Shortness of breath' => 'மூச்சுத்திணறல்', 'Restless sleep' => 'அமைதியற்ற தூக்கம்', _ => symptom,
    };
  }

  // Mom Health
  String get healthTitle => isTamil ? 'ஆரோக்கியம்' : 'Health';
  String get logButtonLabel => isTamil ? 'பதிவு' : 'Log';
  String get healthTabTracker => isTamil ? 'கண்காணிப்பு' : 'Tracker';
  String get healthTabDiet => isTamil ? 'உணவு' : 'Diet';
  String get healthTabExercise => isTamil ? 'உடற்பயிற்சி' : 'Exercise';
  String get healthTabReminders => isTamil ? 'நினைவூட்டல்கள்' : 'Reminders';
  String get healthTabReports => isTamil ? 'அறிக்கைகள்' : 'Reports';
  String get todaysMoodLabel => isTamil ? 'இன்றைய மனநிலை' : "Today's Mood";

  // AI Assistant
  String get aiAssistantTitle => isTamil ? 'MomCare AI' : 'MomCare AI';
  String get aiWelcomeTitle => isTamil
      ? 'உங்கள் கர்ப்ப கால AI துணை'
      : 'Your Pregnancy AI Companion';
  String get aiInputHint => isTamil
      ? 'MomCare AI-யிடம் கேளுங்கள்...'
      : 'Ask MomCare AI anything...';

  // Mom Profile & Settings
  String get myProfileTitle => isTamil ? 'என் சுயவிவரம்' : 'My Profile';
  String get partnerSection => isTamil ? 'துணை' : 'Partner';
  String get preferencesSection => isTamil ? 'விருப்பங்கள்' : 'Preferences';
  String get languageLabel => isTamil ? 'மொழி' : 'Language';
  String get appearanceLabel => isTamil ? 'தோற்றம்' : 'Appearance';
  String get themeSystem => isTamil ? 'கணினி' : 'System';
  String get themeLight => isTamil ? 'ஒளி' : 'Light';
  String get themeDark => isTamil ? 'இருள்' : 'Dark';
  String get medicineRemindersLabel =>
      isTamil ? 'மருந்து நினைவூட்டல்கள்' : 'Medicine reminders';
  String get weeklyBabyUpdatesLabel =>
      isTamil ? 'வாராந்திர குழந்தை தகவல்கள்' : 'Weekly baby updates';
  String get quietHoursLabel => isTamil
      ? 'அமைதி நேரம் (10 PM–7 AM)'
      : 'Quiet hours (10 PM–7 AM)';
  String get emergencyContactsSection =>
      isTamil ? 'அவசர தொடர்புகள்' : 'Emergency contacts';
  String get accountSection => isTamil ? 'கணக்கு' : 'Account';
  String get editProfileLabel =>
      isTamil ? 'சுயவிவரத்தைத் திருத்து' : 'Edit Profile';
  String get pregnancyInfoLabel =>
      isTamil ? 'கர்ப்ப கால விவரங்கள்' : 'Pregnancy Information';
  String get accountSecurityLabel =>
      isTamil ? 'கணக்கு பாதுகாப்பு' : 'Account Security';
  String get deleteAccountLabel =>
      isTamil ? 'கணக்கை நீக்கு' : 'Delete Account';
  String get supportSection => isTamil ? 'ஆதரவு' : 'Support';
  String get helpSupportLabel =>
      isTamil ? 'உதவி & ஆதரவு' : 'Help & Support';
  String get aboutAppLabel =>
      isTamil ? 'MomCare AI பற்றி' : 'About MomCare AI';
  String get privacyPolicyLabel =>
      isTamil ? 'தனியுரிமைக் கொள்கை' : 'Privacy Policy';
  String get termsConditionsLabel =>
      isTamil ? 'விதிமுறைகள் மற்றும் நிபந்தனைகள்' : 'Terms and Conditions';
  String get logoutLabel => isTamil ? 'வெளியேறு' : 'Log out';
  String get addLabel => isTamil ? 'சேர்' : 'Add';

  // Family Linking & Partner Invitation
  String get familyLinkingTitle => isTamil
      ? 'உங்கள் கர்ப்பப் பயணம், ஒன்றாக'
      : 'Your Pregnancy Journey, Together';
  String get familyLinkingSubtitle => isTamil
      ? 'இந்த அழகான பயணத்தைப் பகிர உங்கள் துணையை அழைக்கவும்.'
      : 'Invite your partner to share this beautiful journey with you.';
  String get connectedLabel => isTamil ? 'இணைக்கப்பட்டது' : 'Connected';
  String get notConnectedLabel =>
      isTamil ? 'இணைக்கப்படவில்லை' : 'Not Connected';
  String get invitePartnerButton =>
      isTamil ? 'துணையை அழைக்கவும்' : 'Invite Partner';
  String get invitePartnerTitle =>
      isTamil ? 'துணையை அழைக்கவும்' : 'Invite Partner';
  String get partnerNameLabel =>
      isTamil ? 'துணையின் பெயர்' : "Partner's Name";
  String get partnerEmailLabel =>
      isTamil ? 'துணையின் மின்னஞ்சல்' : "Partner's Email Address";
  String get relationshipLabel => isTamil ? 'உறவு முறை' : 'Relationship';
  String get relHusband => isTamil ? 'கணவர்' : 'Husband';
  String get relPartner => isTamil ? 'துணை' : 'Partner';
  String get relOther => isTamil ? 'மற்றவை' : 'Other';
  String get sendInvitationButton =>
      isTamil ? 'அழைப்பை அனுப்பவும்' : 'Send Invitation';
  String get partnerNameRequired =>
      isTamil ? 'துணையின் பெயர் தேவை.' : "Partner's name is required.";
  String get partnerEmailInvalid => isTamil
      ? 'சரியான மின்னஞ்சல் முகவரியை உள்ளிடவும்.'
      : 'Please enter a valid email address.';
  String get relationshipRequired =>
      isTamil ? 'உறவு முறையைத் தேர்ந்தெடுக்கவும்.' : 'Please select a relationship.';
  String get invitationSentSuccess => isTamil
      ? 'அழைப்பு சேமிக்கப்பட்டது! அப்பா தனது சரிபார்த்த மின்னஞ்சலில் உள்நுழைந்து இதை ஏற்கலாம் (7 நாட்கள் செல்லும்).'
      : 'Invitation saved! Ask Dad to sign in with this verified email to accept (valid for 7 days).';
  String get returnToFamilyOverview =>
      isTamil ? 'குடும்பப் பக்கத்திற்குத் திரும்பு' : 'Return to Family Overview';
  String get invitationPendingLabel =>
      isTamil ? 'அழைப்பு நிலுவையில் உள்ளது' : 'Invitation Pending';
  String get invitationAcceptedLabel =>
      isTamil ? 'அழைப்பு ஏற்கப்பட்டது' : 'Invitation Accepted';
  String get invitationExpiredLabel =>
      isTamil ? 'அழைப்பு காலாவதியானது' : 'Invitation Expired';
  String get viewDetailsLabel => isTamil ? 'விவரங்கள்' : 'View Details';
  String get cancelInvitationLabel =>
      isTamil ? 'அழைப்பை ரத்து செய்' : 'Cancel Invitation';
  String get simulateAcceptLabel =>
      isTamil ? 'ஏற்பதைச் சோதிக்கவும்' : 'Simulate Accept';
  String get simulateExpireLabel =>
      isTamil ? 'காலாவதியைச் சோதிக்கவும்' : 'Simulate Expired';
  String get familySharingPreviewTitle =>
      isTamil ? 'குடும்பப் பகிர்வு முன்னோட்டம்' : 'Family Sharing Preview';
  String get familySharingPreviewNotice => isTamil
      ? 'இவை முன்னோட்ட விருப்பங்கள் மட்டுமே — எந்த சேவையகத்துடனும் பகிரப்படாது.'
      : 'Preview preferences only — not synchronized or shared.';
  String get shareBabyDev => isTamil ? 'குழந்தை வளர்ச்சி' : 'Baby Development';
  String get shareAppointments =>
      isTamil ? 'மருத்துவ சந்திப்புகள்' : 'Appointments';
  String get shareHealthRecords =>
      isTamil ? 'மருத்துவப் பதிவுகள்' : 'Health Records';
  String get shareMoodUpdates =>
      isTamil ? 'மனநிலை தகவல்கள்' : 'Mood Updates';
  String get shareKickCounter => isTamil ? 'உதை எண்ணிக்கை' : 'Kick Counter';
  String get shareNutritionUpdates =>
      isTamil ? 'ஊட்டச்சத்து தகவல்கள்' : 'Nutrition Updates';

  // Prompt 15 – Pregnancy Tracker, Mood Tracker & Kick Counter
  String get pregnancyTrackerTitle =>
      isTamil ? 'கர்ப்ப கால கண்காணிப்பு' : 'Pregnancy Tracker';
  String get moodTrackerTitle =>
      isTamil ? 'மனநிலை கண்காணிப்பு' : 'Mood Tracker';
  String get kickCounterTitle =>
      isTamil ? 'குழந்தை உதை எண்ணிக்கை' : 'Baby Kick Counter';
  String get kickCounterSubtitle => isTamil
      ? 'உங்கள் குழந்தையின் அசைவுகளைக் கண்காணிக்கவும்.'
      : "Track your baby's movements.";
  String get iFeltAKick =>
      isTamil ? 'உதை உணர்ந்தேன்' : 'I Felt a Kick';
  String get startSessionLabel =>
      isTamil ? 'தொடங்கு' : 'Start Session';
  String get endSessionLabel => isTamil ? 'முடிக்கவும்' : 'End Session';
  String get resetSessionLabel => isTamil ? 'மீட்டமை' : 'Reset Session';
  String get sessionHistoryLabel =>
      isTamil ? 'கடந்த அமர்வுகள்' : 'Session History';
  String get howFeelingToday =>
      isTamil ? 'இன்று நீங்கள் எப்படி உணர்கிறீர்கள்?' : 'How are you feeling today?';
  String get moodHistoryLabel =>
      isTamil ? 'மனநிலை வரலாறு' : 'Mood History';
  String get weeklyMoodOverview =>
      isTamil ? 'வாராந்திர மனநிலை சுருக்கம்' : 'Weekly Mood Overview';
  String get healthVitalsLabel =>
      isTamil ? 'உடல் நல அளவுகள்' : 'Health Vitals';
  String get progressHistoryLabel =>
      isTamil ? 'பதிவு வரலாறு' : 'Progress History';
  String get addReadingLabel => isTamil ? 'புதிய பதிவு' : 'Add Reading';
  String get kickSafetyNote => isTamil
      ? 'இது ஒரு தனிப்பட்ட கண்காணிப்பு மட்டுமே, மருத்துவ ஆலோசனை அல்ல. குழந்தையின் வழக்கமான அசைவுகளில் மாற்றம் இருந்தால் உடனே உங்கள் மருத்துவரை அணுகவும்.'
      : 'For personal tracking only — not a medical assessment. Contact your maternity care team promptly if you notice changes in your baby’s usual movement pattern.';

  // Health Records & Health Entry (Prompt 16)
  String get healthRecordsTitle =>
      isTamil ? 'மருத்துவ பதிவுகள்' : 'Health Records';
  String get healthRecordsSubtitle => isTamil
      ? 'உங்கள் மருத்துவ அறிக்கைகள் மற்றும் ஆவணங்களை பாதுகாப்பாக நிர்வகிக்கவும்.'
      : 'Organize your medical reports, scans, and visit notes.';
  String get addRecordLabel => isTamil ? 'பதிவு சேர்' : 'Add Record';
  String get editRecordLabel => isTamil ? 'பதிவைத் திருத்து' : 'Edit Record';
  String get recordDetailsLabel =>
      isTamil ? 'பதிவு விவரங்கள்' : 'Record Details';
  String get deleteRecordLabel => isTamil ? 'பதிவை நீக்கு' : 'Delete Record';
  String get searchRecordsHint => isTamil
      ? 'தலைப்பு, மருத்துவர் அல்லது குறிப்புகள் தேடு...'
      : 'Search by title, doctor, or notes...';
  String get allCategoriesLabel => isTamil ? 'அனைத்தும்' : 'All';
  String get sortNewestFirst =>
      isTamil ? 'புதியது முதலில்' : 'Newest First';
  String get sortOldestFirst =>
      isTamil ? 'பழையது முதலில்' : 'Oldest First';
  String get noRecordsYet =>
      isTamil ? 'மருத்துவ பதிவுகள் இல்லை' : 'No medical records yet';
  String get healthEntryTitle =>
      isTamil ? 'உடல் நலப் பதிவு' : 'Health Entry';
  String get healthEntrySubtitle => isTamil
      ? 'உங்கள் உடல் நல அளவுகளை தற்காலிகமாக பதிவு செய்யுங்கள்.'
      : 'Record your daily health measurements locally.';
  String get logHealthEntryLabel =>
      isTamil ? 'உடல் நலப் பதிவு சேர்' : 'Log Health Entry';
  String get healthEntryHistoryLabel =>
      isTamil ? 'உடல் நலப் பதிவு வரலாறு' : 'Health Entry History';
  String get medicalRecordHistoryLabel =>
      isTamil ? 'மருத்துவ ஆவண வரலாறு' : 'Medical Record History';
  String get reportsAndHistoryTitle =>
      isTamil ? 'அறிக்கைகள் & வரலாறு' : 'Reports & History';

  // Nutrition, Diet & Exercise (Prompt 17)
  String get nutritionDashboardTitle =>
      isTamil ? 'ஊட்டச்சத்து & உணவு' : 'Nutrition & Diet';
  String get wellnessEducationNote => isTamil
      ? 'பொதுவான கர்ப்பகால ஆரோக்கிய கல்வி மட்டுமே — தனிப்பட்ட மருத்துவ உணவுப் பரிந்துரை அல்ல. உங்கள் மருத்துவரின் ஆலோசனையைப் பின்பற்றவும்.'
      : 'General pregnancy wellness education only — not a personalized medical diet. Please follow your maternity care team’s guidance.';
  String get dailyNutritionSummaryLabel =>
      isTamil ? 'தினசரி ஊட்டச்சத்து சுருக்கம்' : 'Daily Nutrition Summary';
  String get mealsCompletedTodayLabel =>
      isTamil ? 'இன்றைய உணவுகள்' : 'Meals Completed Today';
  String get waterIntakeTrackerLabel =>
      isTamil ? 'தண்ணீர் அளவு கண்காணிப்பு' : 'Water Intake Tracker';
  String get dailyMealPlannerLabel =>
      isTamil ? 'தினசரி உணவு திட்டம்' : 'Daily Meal Planner';
  String get wellnessHistoryTitle =>
      isTamil ? 'ஆரோக்கிய வரலாறு' : 'Wellness History';
  String get exerciseWellnessTitle =>
      isTamil ? 'உடற்பயிற்சி & நலம்' : 'Exercise & Wellness';
  String get exerciseSafetyNote => isTamil
      ? 'பொதுவான கர்ப்பகால உடற்பயிற்சி தகவல் மட்டுமே. அசௌகரியம் இருந்தால் உடனே நிறுத்தி மருத்துவரை அணுகவும்.'
      : 'General pregnancy movement education only. Stop immediately if you feel discomfort and follow your maternity care team’s guidance.';

  // Appointments & Reminders (Prompt 18)
  String get appointmentsTitle =>
      isTamil ? 'மருத்துவர் சந்திப்புகள்' : 'Appointments';
  String get bookAppointmentLabel =>
      isTamil ? 'சந்திப்பு பதிவு' : 'Book Appointment';
  String get noAppointmentsYet =>
      isTamil ? 'சந்திப்புகள் எதுவும் இல்லை' : 'No appointments yet';
  String get todaysAppointmentsLabel =>
      isTamil ? 'இன்றைய சந்திப்புகள்' : "Today's Appointments";
  String get upcomingAppointmentsLabel =>
      isTamil ? 'வரவிருக்கும் சந்திப்புகள்' : 'Upcoming Appointments';
  String get appointmentRemindersTitle =>
      isTamil ? 'சந்திப்பு நினைவூட்டல்கள்' : 'Appointment Reminders';

  // Family Sharing & Notifications Center (Prompt 19)
  String get familySharingTitle =>
      isTamil ? 'குடும்பப் பகிர்வு' : 'Family Sharing';
  String get momViewLabel => isTamil ? 'அம்மா பார்வை' : 'Mom View';
  String get partnerViewLabel => isTamil ? 'துணை பார்வை' : 'Partner View';
  String get notificationsCenterTitle =>
      isTamil ? 'அறிவிப்புகள்' : 'Notifications';
  String get noNotificationsYet =>
      isTamil ? 'அறிவிப்புகள் இல்லை' : 'No notifications yet';

  // Privacy, Security & Account Management (Prompt 20)
  String get privacySecurityTitle =>
      isTamil ? 'தனியுரிமை & பாதுகாப்பு' : 'Privacy & Security';
  String get privacyDashboardTitle =>
      isTamil ? 'தனியுரிமை முகப்பு' : 'Privacy Dashboard';
  String get securitySettingsTitle =>
      isTamil ? 'பாதுகாப்பு அமைப்புகள்' : 'Security Settings';

  // Memories & Pregnancy Checklist (Prompt 21)
  String get pregnancyMemoriesTitle =>
      isTamil ? 'கர்ப்பகால நினைவுகள்' : 'Pregnancy Memories';
  String get addMemoryLabel => isTamil ? 'நினைவு சேர்' : 'Add Memory';
  String get noMemoriesYet =>
      isTamil ? 'நினைவுகள் எதுவும் இல்லை' : 'No memories yet';
  String get pregnancyChecklistTitle =>
      isTamil ? 'கர்ப்பகால சரிபார்ப்பு பட்டியல்' : 'Pregnancy Checklist';

  // Delivery Preparation & Postpartum (Prompt 22)
  String get deliveryPrepTitle =>
      isTamil ? 'பிரசவ தயாரிப்பு' : 'Delivery Preparation';
  String get postpartumDashboardTitle =>
      isTamil ? 'பிரசவத்திற்குப் பிந்தைய பராமரிப்பு' : 'Postpartum Care';
  String get momRecoveryTitle =>
      isTamil ? 'தாய் மீட்பு' : 'Mom Recovery';
  String get babyCareTitle =>
      isTamil ? 'குழந்தை பராமரிப்பு' : 'Baby Care';
  String get vaccinationTrackerTitle =>
      isTamil ? 'தடுப்பூசி கண்காணிப்பு' : 'Vaccination Tracker';

  // Doctor Questions
  String get doctorQuestionsTitle => isTamil
      ? 'மருத்துவரிடம் கேட்க வேண்டிய கேள்விகள்'
      : 'Questions for Doctor';
  String get addQuestionLabel => isTamil ? 'கேள்வி சேர்' : 'Add Question';
  String get babyNameIdeasTitle =>
      isTamil ? 'குழந்தைப் பெயர்கள்' : 'Baby Name Ideas';

  // Common UI Actions & Statuses
  String get saveLabel => isTamil ? 'சேமி' : 'Save';
  String get cancelLabel => isTamil ? 'ரத்து செய்' : 'Cancel';
  String get deleteLabel => isTamil ? 'நீக்கு' : 'Delete';
  String get editLabel => isTamil ? 'திருத்து' : 'Edit';
  String get updateLabel => isTamil ? 'புதுப்பி' : 'Update';
  String get resetLabel => isTamil ? 'மீட்டமை' : 'Reset';
  String get confirmLabel => isTamil ? 'உறுதிப்படுத்து' : 'Confirm';
  String get pendingLabel => isTamil ? 'நிலுவையில்' : 'Pending';
  String get completedLabel => isTamil ? 'நிறைவடைந்தது' : 'Completed';
  String get listLabel => isTamil ? 'பட்டியல்' : 'List';
  String get calendarLabel => isTamil ? 'நாட்காட்டி' : 'Calendar';
  String get viewAllLabel => isTamil ? 'அனைத்தையும் பார்' : 'View All';

  // Dad Portal
  String get dadPortalSubtitle => isTamil
      ? 'உங்கள் துணை ஆதரவு மற்றும் மைல்கல் முகப்பு விரைவில் வருகிறது.'
      : 'Your partner support & milestone dashboard is coming next.';

  // AI Assistant
  List<String> get aiSuggestedPrompts => isTamil
      ? const [
          'என் குழந்தையின் வளர்ச்சி எப்படி உள்ளது?',
          'இந்த வாரம் என்ன சத்தான உணவுகள் சாப்பிடலாம்?',
          'கர்ப்பகால பொதுவான உடல் மாற்றங்களை விளக்குங்கள்.',
          'இன்றைய கர்ப்பகால பராமரிப்பு குறிப்புகள் தரவும்.',
          'அடுத்த மருத்துவர் சந்திப்புக்குத் தயாராக உதவுங்கள்.',
        ]
      : const [
          'How is my baby developing?',
          'What should I eat this week?',
          'Explain common pregnancy changes.',
          "Give me today's pregnancy care tips.",
          'Help me prepare for my next appointment.',
        ];
  String get aiEducationalDisclaimer => isTamil
      ? 'இது பொதுவான கர்ப்பகால கல்வித் தகவல் மட்டுமே. MomCare AI மருத்துவ நோயறிதல் அல்லது மருந்து பரிந்துரை செய்யாது.'
      : 'Educational pregnancy guidance only. MomCare AI does not diagnose, prescribe, or replace your doctor.';
  String get aiUrgentCareNotice => isTamil
      ? 'அதிக ரத்தப்போக்கு, கடுமையான வயிற்று வலி, அதிக காய்ச்சல், பார்வை மாற்றம் அல்லது குழந்தையின் அசைவு குறைதல் போன்ற அறிகுறிகள் இருந்தால் உடனே மருத்துவரை அணுகவும்.'
      : 'If you are experiencing urgent symptoms (such as heavy bleeding, severe abdominal pain, high fever, vision changes, or decreased fetal movement), please contact your doctor or emergency medical services right away.';
  String get aiHistoryLoadError => isTamil
      ? 'உரையாடல் வரலாற்றை ஏற்ற முடியவில்லை.'
      : 'Unable to load chat history.';

  // Doctor Questions
  String get doctorQuestionsSubtitle => isTamil
      ? 'சந்திப்புக்கு முன் அல்லது பின் உங்கள் சந்தேகங்களைக் குறிக்கவும்'
      : 'Jot down doubts before or after your visit';
  String get askQuestionHint => isTamil
      ? 'மருத்துவரிடம் கேட்க வேண்டிய கேள்வி அல்லது சந்தேகம்...'
      : 'Jot down a question or doubt...';
  String get toAskLabel => isTamil ? 'கேட்க வேண்டியவை' : 'To Ask';
  String get answeredLabel => isTamil ? 'பதிலளிக்கப்பட்டவை' : 'Answered';
  String get noQuestionsYet => isTamil
      ? 'இன்னும் கேள்விகள் எதுவும் சேர்க்கப்படவில்லை. உங்கள் சந்தேகங்களை இங்கே குறித்து வைக்கவும்.'
      : 'No questions noted yet. Jot down any doubts before or after your visit.';

  // Nutrition & Exercise
  String get setTargetLabel => isTamil ? 'இலக்கு அமை' : 'Set Target';
  String get undoLabel => isTamil ? 'செயல்தவிர்' : 'Undo';
  String get resetTodayLabel => isTamil ? 'இன்றையதை மீட்டமை' : 'Reset Today';
  String get addMealLabel => isTamil ? 'உணவு சேர்' : 'Add Meal';
  String get editMealLabel => isTamil ? 'உணவைத் திருத்து' : 'Edit Meal';
  String get instructionsLabel => isTamil ? 'வழிமுறைகள்' : 'Instructions';
  String get completeSessionLabel =>
      isTamil ? 'பயிற்சியை நிறைவு செய்' : 'Complete Session';
  String get stopLabel => isTamil ? 'நிறுத்து' : 'Stop';

  // Family Sharing & Notifications
  String get noPartnerConnectedLabel =>
      isTamil ? 'இன்னும் துணை இணைக்கப்படவில்லை' : 'No partner connected yet';
  String get connectPartnerLabel =>
      isTamil ? 'துணையை இணை' : 'Connect Partner';
  String get resetPreferencesLabel =>
      isTamil ? 'விருப்பங்களை மீட்டமை' : 'Reset Preferences';
  String get markAllReadLabel =>
      isTamil ? 'அனைத்தையும் படித்ததாகக் குறி' : 'Mark All as Read';
  String get clearAllLabel => isTamil ? 'அனைத்தையும் அழி' : 'Clear All';
  String get unreadSuffix => isTamil ? 'படிக்காதவை' : 'Unread';
  String get notificationSettingsTitle =>
      isTamil ? 'அறிவிப்பு அமைப்புகள்' : 'Notification Settings';

  // Privacy & Security
  String get personalInfoSectionLabel =>
      isTamil ? 'தனிப்பட்ட தகவல்கள்' : 'Personal Information';
  String get dataPrivacySectionLabel =>
      isTamil ? 'தரவு தனியுரிமை' : 'Data Privacy';
  String get privacyControlsSectionLabel =>
      isTamil ? 'தனியுரிமைக் கட்டுப்பாடுகள்' : 'Privacy Controls';
  String get accountControlsSectionLabel =>
      isTamil ? 'கணக்குக் கட்டுப்பாடுகள்' : 'Account Controls';
  String get newPasswordLabel =>
      isTamil ? 'புதிய கடவுச்சொல் *' : 'New Password *';
  String get confirmPasswordLabel =>
      isTamil ? 'கடவுச்சொல்லை உறுதிப்படுத்து *' : 'Confirm Password *';
  String get updatePasswordPreviewLabel =>
      isTamil ? 'கடவுச்சொல் முன்னோட்டத்தைப் புதுப்பி' : 'Update Password Preview';
  String get whatAccountDeletionMeans => isTamil
      ? 'கணக்கு நீக்கம் என்றால் என்ன'
      : 'What Account Deletion Means';

  // Memories & Checklist
  String get searchMemoriesHint =>
      isTamil ? 'நினைவுகளைத் தேடு...' : 'Search memories...';
  String get saveMemoryLabel => isTamil ? 'நினைவைச் சேமி' : 'Save Memory';
  String get updateMemoryLabel => isTamil ? 'நினைவைப் புதுப்பி' : 'Update Memory';
  String get memoryDetailsTitle =>
      isTamil ? 'நினைவு விவரங்கள்' : 'Memory Details';
  String get addTaskLabel => isTamil ? 'பணி சேர்' : 'Add Task';
  String get dailyChecklistLabel =>
      isTamil ? 'தினசரி பட்டியல்' : 'Daily Checklist';
  String get preparationChecklistLabel =>
      isTamil ? 'தயாரிப்பு பட்டியல்' : 'Preparation Checklist';
  String get customChecklistLabel =>
      isTamil ? 'தனிப்பயன் பட்டியல்' : 'Custom Checklist';

  // Delivery & Postpartum
  String get hospitalBagChecklistLabel =>
      isTamil ? 'மருத்துவமனை பை பட்டியல்' : 'Hospital Bag Checklist';
  String get importantDocumentsLabel =>
      isTamil ? 'முக்கிய ஆவணங்கள்' : 'Important Documents';
  String get birthPlanLabel => isTamil ? 'பிரசவத் திட்டம்' : 'Birth Plan';
  String get saveBirthPlanLabel =>
      isTamil ? 'பிரசவத் திட்டத்தைச் சேமி' : 'Save Birth Plan';
  String get emergencyContactsLabel =>
      isTamil ? 'அவசரத் தொடர்புகள்' : 'Emergency Contacts';
  String get addContactLabel => isTamil ? 'தொடர்பு சேர்' : 'Add Contact';
  String get dailyWellnessCheckInLabel =>
      isTamil ? 'தினசரி நலச் சரிபார்ப்பு' : 'Daily Wellness Check-In';
  String get recoveryJournalLabel =>
      isTamil ? 'மீட்பு நாட்குறிப்பு' : 'Recovery Journal';
  String get careRecordsLabel =>
      isTamil ? 'பராமரிப்புப் பதிவுகள்' : 'Care Records';
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      locale.languageCode == 'en' || locale.languageCode == 'ta';

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(AppLocalizations(locale));
  }

  @override
  bool shouldReload(covariant LocalizationsDelegate<AppLocalizations> old) =>
      false;
}
