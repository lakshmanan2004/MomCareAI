import 'auth_models.dart';

class AuthStrings {
  const AuthStrings._(this.isTamil);

  final bool isTamil;

  factory AuthStrings.fromLanguage(AuthLanguage language) {
    return AuthStrings._(language == AuthLanguage.tamil);
  }

  String portalTag(AuthPortalRole role) {
    if (role == AuthPortalRole.mom) {
      return isTamil ? 'அம்மா போர்டல்' : 'Mom Portal';
    }
    return isTamil ? 'அப்பா போர்டல்' : 'Dad Portal';
  }

  String get loginTitle => isTamil ? 'மீண்டும் வருக' : 'Welcome Back';
  String get loginSubtitle => isTamil
      ? 'உங்கள் கர்ப்ப காலப் பயணத்தைத் தொடர உள்நுழையவும்.'
      : 'Sign in to continue your connected pregnancy journey.';
  String get emailLabel => isTamil ? 'மின்னஞ்சல் முகவரி' : 'Email Address';
  String get emailHint => 'name@example.com';
  String get passwordLabel => isTamil ? 'கடவுச்சொல்' : 'Password';
  String get passwordHint => isTamil ? 'உங்கள் கடவுச்சொல்' : 'Enter your password';
  String get rememberMe => isTamil ? 'என்னை நினைவில் கொள்' : 'Remember me';
  String get forgotPasswordLink =>
      isTamil ? 'கடவுச்சொல் மறந்துவிட்டதா?' : 'Forgot Password?';
  String get loginButton => isTamil ? 'உள்நுழைக' : 'Sign In';
  String get noAccountPrompt =>
      isTamil ? 'கணக்கு இல்லையா?' : "Don't have an account?";
  String get goToSignUp => isTamil ? 'பதிவு செய்க' : 'Sign Up';

  String get signUpTitle => isTamil ? 'கணக்கை உருவாக்கவும்' : 'Create Account';
  String get signUpSubtitle => isTamil
      ? 'உங்கள் தனிப்பட்ட கர்ப்பப் பராமரிப்பு இடத்தைத் தொடங்குங்கள்.'
      : 'Start your personalized pregnancy care space.';
  String get fullNameLabel => isTamil ? 'முழுப் பெயர்' : 'Full Name';
  String get fullNameHint => isTamil ? 'உங்கள் பெயர்' : 'Enter your full name';
  String get confirmPasswordLabel =>
      isTamil ? 'கடவுச்சொல்லை உறுதி செய்க' : 'Confirm Password';
  String get confirmPasswordHint =>
      isTamil ? 'கடவுச்சொல்லை மீண்டும் உள்ளிடவும்' : 'Re-enter your password';
  String get acceptTermsPrefix => isTamil ? 'நான் ஏற்கிறேன் ' : 'I accept the ';
  String get termsAndPrivacy =>
      isTamil ? 'விதிமுறைகள் & தனியுரிமைக் கொள்கை' : 'Terms & Privacy Policy';
  String get termsRequiredError => isTamil
      ? 'தொடர விதிமுறைகள் மற்றும் தனியுரிமைக் கொள்கையை ஏற்கவும்.'
      : 'Please accept the Terms and Privacy Policy to continue.';
  String get createAccountButton =>
      isTamil ? 'கணக்கை உருவாக்கு' : 'Create Account';
  String get haveAccountPrompt =>
      isTamil ? 'ஏற்கனவே கணக்கு உள்ளதா?' : 'Already have an account?';
  String get goToLogin => isTamil ? 'உள்நுழைக' : 'Sign In';

  String get verifyTitle =>
      isTamil ? 'உங்கள் மின்னஞ்சலைப் பாருங்கள்' : 'Check your email';
  String get verifySubtitle => isTamil
      ? 'கீழே உள்ள மின்னஞ்சலுக்கு சரிபார்ப்பு இணைப்பை அனுப்பியுள்ளோம்.'
      : 'We sent a verification link to your registered email address.';
  String get verifyInstructions => isTamil
      ? 'உங்கள் மின்னஞ்சலில் உள்ள இணைப்பைத் திறந்த பிறகு இந்தத் திரைக்குத் திரும்பவும்.'
      : 'Open the link in your email to verify your account, then return here.';
  String get verifySpamHint => isTamil
      ? 'மின்னஞ்சல் கிடைக்கவில்லையா? ஸ்பேம் அல்லது Promotions கோப்புறையைப் பார்க்கவும்.'
      : "Can't find it? Check your spam or promotions folder.";
  String get verifyPullHint => isTamil
      ? 'நிலையைப் புதுப்பிக்க கீழே இழுக்கவும்'
      : 'Pull down to refresh status';
  String get verifyCheckingStatus => isTamil
      ? 'சரிபார்ப்பு நிலை சரிபார்க்கப்படுகிறது...'
      : 'Checking verification status...';
  String get resendEmailAction =>
      isTamil ? 'மின்னஞ்சலை மீண்டும் அனுப்பு' : 'Resend email';
  String resendCooldownLabel(int seconds) => isTamil
      ? '$seconds வினாடிகளில் மீண்டும் அனுப்பலாம்'
      : 'Resend email in ${seconds}s';
  String get changeEmailAction =>
      isTamil ? 'மின்னஞ்சல் முகவரியை மாற்று' : 'Change email address';
  String get verifiedTitle =>
      isTamil ? 'மின்னஞ்சல் சரிபார்க்கப்பட்டது' : 'Email verified';
  String get verifiedSubtitle => isTamil
      ? 'உங்கள் கணக்கு உறுதிப்படுத்தப்பட்டது. இப்போது உங்கள் பயணத்தைத் தொடரலாம்.'
      : 'Your account is confirmed. You are ready to continue.';
  String get resendVerification =>
      isTamil ? 'மின்னஞ்சலை மீண்டும் அனுப்பு' : 'Resend email';
  String get refreshStatus =>
      isTamil ? 'நிலையைப் புதுப்பி' : 'Refresh Verification Status';
  String get continueButton => isTamil ? 'தொடரவும்' : 'Continue';
  String get signOutButton => isTamil ? 'வெளியேறு' : 'Sign Out';
  String get verificationPendingHint => isTamil
      ? 'தொடர்வதற்கு முன் உங்கள் மின்னஞ்சலை சரிபார்க்கவும்.'
      : 'Please verify your email before continuing.';
  String get verificationConfirmed => isTamil
      ? 'மின்னஞ்சல் சரிபார்க்கப்பட்டது! இப்போது தொடரலாம்.'
      : 'Email verified! You are ready to continue.';

  String get forgotTitle =>
      isTamil ? 'கடவுச்சொல் மீட்டமைப்பு' : 'Reset Password';
  String get forgotSubtitle => isTamil
      ? 'உங்கள் பதிவு செய்த மின்னஞ்சலை உள்ளிடவும்; மீட்டமைப்பு இணைப்பை அனுப்புவோம்.'
      : 'Enter your registered email and we will send a password reset link.';
  String get sendResetButton =>
      isTamil ? 'மீட்டமைப்பு இணைப்பு அனுப்பு' : 'Send Reset Link';
  String get backToLogin => isTamil ? 'உள்நுழைவுக்குத் திரும்பு' : 'Back to Sign In';
  String get resetSentSuccess => isTamil
      ? 'கடவுச்சொல் மீட்டமைப்பு மின்னஞ்சல் அனுப்பப்பட்டது. உங்கள் இன்பாக்ஸைப் பார்க்கவும்.'
      : 'Password reset email sent. Please check your inbox.';

  String get profileSetupTitle =>
      isTamil ? 'சுயவிவர அமைப்பு' : 'Complete Your Profile';
  String get profileSetupSubtitle => isTamil
      ? 'உங்கள் போர்டலைத் தனிப்பயனாக்க உங்கள் விவரங்களை உறுதிப்படுத்தவும்.'
      : 'Confirm your details to personalize your portal experience.';
  String get saveAndContinue =>
      isTamil ? 'சேமித்து தொடரவும்' : 'Save & Continue';
  String get personalInfoSection =>
      isTamil ? 'தனிப்பட்ட தகவல்கள்' : 'Personal Information';
  String get basicPreferencesSection =>
      isTamil ? 'அடிப்படை விருப்பங்கள்' : 'Basic Preferences';
  String get dobLabel => isTamil ? 'பிறந்த தேதி *' : 'Date of Birth *';
  String get dobPlaceholder =>
      isTamil ? 'பிறந்த தேதியைத் தேர்ந்தெடுக்கவும்' : 'Select your date of birth';
  String get dobRequired =>
      isTamil ? 'பிறந்த தேதி தேவை.' : 'Date of birth is required.';
  String get phoneLabel => isTamil ? 'தொலைபேசி எண் *' : 'Phone Number *';
  String get phoneHint => '+91 98765 43210';
  String get phoneRequired =>
      isTamil ? 'தொலைபேசி எண் தேவை.' : 'Phone number is required.';
  String get phoneInvalid => isTamil
      ? 'சரியான தொலைபேசி எண்ணை உள்ளிடவும்.'
      : 'Please enter a valid phone number.';
  String get addressLabel =>
      isTamil ? 'முகவரி (விருப்பம்)' : 'Address (Optional)';
  String get addressHint =>
      isTamil ? 'நகரம் அல்லது முகவரி' : 'City or home address';
  String get photoLabel =>
      isTamil ? 'சுயவிவரப் படம் (விருப்பம்)' : 'Profile Photo (Optional)';
  String get photoHint =>
      isTamil ? 'பட இணைப்பு அல்லது காலியாக விடவும்' : 'Optional photo URL';
  String get preferredLanguageLabel =>
      isTamil ? 'விருப்ப மொழி' : 'Preferred Language';
  String get notificationsPrefLabel => isTamil
      ? 'மருந்து & வாராந்திர அறிவிப்புகள்'
      : 'Medicine & Weekly Updates';
  String get timezoneLabel => isTamil ? 'நேர மண்டலம்' : 'Time Zone';
  String get setupStepOneMom =>
      isTamil ? 'படி 1 / 2 · சுயவிவர அமைப்பு' : 'Step 1 of 2 · Profile Setup';
  String get setupStepOneDad =>
      isTamil ? 'படி 1 / 1 · சுயவிவர அமைப்பு' : 'Step 1 of 1 · Profile Setup';
  String get pregnancyStep1Label =>
      isTamil ? 'படி 1 – கர்ப்ப கால விவரங்கள்' : 'Step 1 – Pregnancy Details';
  String get pregnancyStep1Title => isTamil
      ? 'உங்கள் பயணத்தை அறிந்து கொள்வோம்'
      : "Let's Get to Know Your Journey";
  String get pregnancyStep1Subtitle => isTamil
      ? 'உங்கள் கர்ப்பத்தைப் பற்றி சிறிது கூறுங்கள்.'
      : 'Tell us a little about your pregnancy.';
  String get pregnancyDateQuestion => isTamil
      ? 'நீங்கள் எந்த தேதியை வழங்க விரும்புகிறீர்கள்?'
      : 'Which date would you like to provide?';
  String get lmpCardTitle => isTamil
      ? 'கடைசி மாதவிடாய் தேதி (LMP)'
      : 'Last Menstrual Period (LMP)';
  String get lmpCardSubtitle => isTamil
      ? 'என் கடைசி மாதவிடாயின் முதல் நாள் எனக்குத் தெரியும்.'
      : 'I know the first day of my last period.';
  String get eddCardTitle => isTamil
      ? 'எதிர்பார்க்கப்படும் பிரசவ தேதி (EDD)'
      : 'Estimated Due Date (EDD)';
  String get eddCardSubtitle => isTamil
      ? 'என் மதிப்பிடப்பட்ட பிரசவ தேதி ஏற்கனவே தெரியும்.'
      : 'I already know my estimated delivery date.';
  String get selectedDateLabel =>
      isTamil ? 'தேர்ந்தெடுக்கப்பட்ட தேதி' : 'Selected Date';
  String get changeDateLabel => isTamil ? 'தேதியை மாற்று' : 'Change';
  String get selectDateButton =>
      isTamil ? 'தேதியைத் தேர்ந்தெடுக்கவும்' : 'Select Date';
  String get pregnancyTypeQuestion => isTamil
      ? 'எத்தனை குழந்தைகள் பிறக்கவுள்ளன?'
      : 'How many babies are you expecting?';
  String get singletonTitle => isTamil ? 'ஒற்றை குழந்தை' : 'Singleton';
  String get singletonSubtitle => isTamil ? 'ஒரு குழந்தை' : 'One baby';
  String get twinsTitle => isTamil ? 'இரட்டை குழந்தைகள்' : 'Twins';
  String get twinsSubtitle => isTamil ? 'இரண்டு குழந்தைகள்' : 'Two babies';
  String get tripletsTitle => isTamil ? 'மூன்று குழந்தைகள்' : 'Triplets';
  String get tripletsSubtitle => isTamil ? 'மூன்று குழந்தைகள்' : 'Three babies';
  String get notSureTitle => isTamil ? 'உறுதியாகத் தெரியவில்லை' : 'Not Sure';
  String get notSureSubtitle =>
      isTamil ? 'இன்னும் உறுதியாகத் தெரியவில்லை' : 'I am not sure yet';
  String get selectDateOptionError => isTamil
      ? 'தொடர LMP அல்லது EDD விருப்பத்தைத் தேர்ந்தெடுக்கவும்.'
      : 'Please select either Last Menstrual Period (LMP) or Estimated Due Date (EDD).';
  String get selectDateValueError => isTamil
      ? 'தொடர ஒரு செல்லுபடியாகும் தேதியைத் தேர்ந்தெடுக்கவும்.'
      : 'Please select a valid pregnancy date.';
  String get selectPregnancyTypeError => isTamil
      ? 'எத்தனை குழந்தைகள் என்பதைத் தேர்ந்தெடுக்கவும்.'
      : 'Please select how many babies you are expecting.';
  String get step1TempSavedMessage => isTamil
      ? 'படி 1 விவரங்கள் தற்காலிகமாகப் பதிவு செய்யப்பட்டன. படி 2 அடுத்து வரும்.'
      : 'Step 1 details retained locally. Step 2 will be available next.';

  // Step 2 – Additional Pregnancy Information.
  String get pregnancyStep2Label => isTamil
      ? 'படி 2 – கூடுதல் கர்ப்ப கால விவரங்கள்'
      : 'Step 2 – Additional Information';
  String get pregnancyStep2Title => isTamil
      ? 'உங்கள் பயணத்தைப் பற்றி மேலும் சிறிது'
      : 'A Little More About Your Journey';
  String get pregnancyStep2Subtitle => isTamil
      ? 'உங்கள் கர்ப்பப் பயணத்தை நன்கு புரிந்துகொள்ள உதவுங்கள்.'
      : 'Help us understand your pregnancy journey better.';
  String get confirmationQuestion => isTamil
      ? 'உங்கள் கர்ப்பத்தை உறுதிப்படுத்திவிட்டீர்களா?'
      : 'Have you confirmed your pregnancy?';
  String get confirmHomeTest => isTamil
      ? 'ஆம், வீட்டுக் கர்ப்பப் பரிசோதனை மூலம்.'
      : 'Yes, through a home pregnancy test.';
  String get confirmDoctorScan => isTamil
      ? 'ஆம், மருத்துவர் அல்லது ஸ்கேன் மூலம்.'
      : 'Yes, through a doctor or scan.';
  String get confirmNotYet =>
      isTamil ? 'இன்னும் உறுதிப்படுத்தவில்லை.' : 'Not yet confirmed.';
  String get firstPregnancyQuestion =>
      isTamil ? 'இது உங்கள் முதல் கர்ப்பமா?' : 'Is this your first pregnancy?';
  String get optionYes => isTamil ? 'ஆம்' : 'Yes';
  String get optionNo => isTamil ? 'இல்லை' : 'No';
  String get optionPreferNotToSay =>
      isTamil ? 'சொல்ல விரும்பவில்லை' : 'Prefer not to say';
  String get additionalInfoQuestion => isTamil
      ? 'வேறு ஏதேனும் பகிர விரும்புகிறீர்களா?'
      : 'Would you like to share anything else?';
  String get additionalInfoPlaceholder => isTamil
      ? 'கூடுதல் தகவல்களைப் பகிரவும்...'
      : 'Share any additional information...';
  String get backButton => isTamil ? 'பின்செல்' : 'Back';
  String get confirmationRequiredError => isTamil
      ? 'உங்கள் கர்ப்ப உறுதிப்படுத்தல் நிலையைத் தேர்ந்தெடுக்கவும்.'
      : 'Please select whether your pregnancy is confirmed.';
  String get firstPregnancyRequiredError => isTamil
      ? 'இது உங்கள் முதல் கர்ப்பமா என்பதைத் தேர்ந்தெடுக்கவும்.'
      : 'Please select an option for first pregnancy.';
  String get step2TempSavedMessage => isTamil
      ? 'படி 2 விவரங்கள் தற்காலிகமாகப் பதிவு செய்யப்பட்டன. படி 3 அடுத்து வரும்.'
      : 'Step 2 details retained locally. Step 3 will be available next.';

  // Step 3 – Profile Photo.
  String get pregnancyStep3Label =>
      isTamil ? 'படி 3 – சுயவிவரப் படம்' : 'Step 3 – Profile Photo';
  String get pregnancyStep3Title => isTamil
      ? 'தனிப்பட்ட தொடுதலைச் சேர்ப்போம்'
      : "Let's Add a Personal Touch";
  String get pregnancyStep3Subtitle => isTamil
      ? 'உங்கள் MomCare அனுபவத்தைத் தனிப்பயனாக்க ஒரு படத்தைச் சேர்க்கவும்.'
      : 'Add a profile photo to make your MomCare experience yours.';
  String get addPhotoLabel => isTamil ? 'படம் சேர்க்கவும்' : 'Add Photo';
  String get choosePhotoButton =>
      isTamil ? 'படம் தேர்ந்தெடுக்கவும்' : 'Choose Photo';
  String get changePhotoButton => isTamil ? 'படம் மாற்று' : 'Change Photo';
  String get removePhotoButton => isTamil ? 'படம் நீக்கு' : 'Remove Photo';
  String get photoOptionalHint => isTamil
      ? 'விருப்பமானது · JPG அல்லது PNG'
      : 'Optional · JPG, JPEG, or PNG';
  String get invalidPhotoFormatError => isTamil
      ? 'JPG, JPEG அல்லது PNG படத்தை மட்டும் தேர்ந்தெடுக்கவும்.'
      : 'Please select a valid JPG, JPEG, or PNG image.';
  String get photoPermissionError => isTamil
      ? 'கேலரி அனுமதி மறுக்கப்பட்டது. அமைப்புகளில் அனுமதி வழங்கவும்.'
      : 'Gallery permission was denied. Please allow photo access in settings.';
  String get photoPickFailedError => isTamil
      ? 'படத்தைத் தேர்ந்தெடுக்க முடியவில்லை. மீண்டும் முயற்சிக்கவும்.'
      : 'Could not select the image. Please try another photo.';
  String get step3TempSavedMessage => isTamil
      ? 'படி 3 விவரங்கள் தற்காலிகமாகப் பதிவு செய்யப்பட்டன. படி 4 அடுத்து வரும்.'
      : 'Step 3 details retained locally. Step 4 will be available next.';

  // Step 4 – Review & Confirmation.
  String get pregnancyStep4Label =>
      isTamil ? 'இறுதி படி – படி 4' : 'Final Step – Step 4';
  String get pregnancyStep4Title =>
      isTamil ? 'எல்லாம் சரியாக உள்ளதா?' : 'Everything Looks Good?';
  String get pregnancyStep4Subtitle => isTamil
      ? 'உங்கள் அமைப்பை முடிக்கும் முன் கர்ப்ப விவரங்களைச் சரிபார்க்கவும்.'
      : 'Review your pregnancy information before completing your setup.';
  String get summaryDateSection =>
      isTamil ? 'கர்ப்ப தேதி' : 'Pregnancy Date';
  String get summaryTypeSection =>
      isTamil ? 'கர்ப்ப வகை' : 'Pregnancy Type';
  String get summaryConfirmationSection =>
      isTamil ? 'கர்ப்ப உறுதிப்படுத்தல்' : 'Pregnancy Confirmation';
  String get summaryHistorySection =>
      isTamil ? 'கர்ப்ப வரலாறு' : 'Pregnancy History';
  String get summaryAdditionalSection =>
      isTamil ? 'கூடுதல் தகவல்கள்' : 'Additional Information';
  String get summaryPhotoSection =>
      isTamil ? 'சுயவிவரப் படம்' : 'Profile Photo';
  String get editButton => isTamil ? 'திருத்து' : 'Edit';
  String get noNotesProvided =>
      isTamil ? 'கூடுதல் குறிப்புகள் இல்லை' : 'No additional notes provided';
  String get defaultAvatarLabel =>
      isTamil ? 'இயல்புநிலை சுயவிவரப் படம்' : 'Default profile avatar';
  String get finalConfirmCheckbox => isTamil
      ? 'மேலே வழங்கப்பட்ட தகவல்கள் சரியானவை என உறுதிப்படுத்துகிறேன்.'
      : 'I confirm that the information provided above is correct.';
  String get finalConfirmRequiredError => isTamil
      ? 'அமைப்பை முடிக்க தகவல்கள் சரியானவை என உறுதிப்படுத்தவும்.'
      : 'Please confirm that the information provided above is correct.';
  String get completeSetupButton =>
      isTamil ? 'அமைப்பை முடிக்கவும்' : 'Complete Setup';
  String get setupCompletedLocalMessage => isTamil
      ? 'உங்கள் கர்ப்ப கால அமைப்பு தற்காலிகமாக உறுதிப்படுத்தப்பட்டது!'
      : 'Setup review confirmed locally!';
  String get requiredHint =>
      isTamil ? '* கட்டாயப் புலங்கள்' : '* Required fields';
  String get pregnancyDetailsSection =>
      isTamil ? 'கர்ப்ப கால விவரங்கள்' : 'Pregnancy Details';
  String get additionalInfoSection =>
      isTamil ? 'கூடுதல் தகவல்கள்' : 'Additional Information';
  String get lmpLabel =>
      isTamil ? 'கடைசி மாதவிடாய் தேதி (LMP)' : 'Last Menstrual Period (LMP)';
  String get pickDateHint =>
      isTamil ? 'தேதியைத் தேர்ந்தெடுக்கவும்' : 'Select date';
  String get calculatedEstimateBadge => isTamil
      ? 'மதிப்பீடு (280-நாள் கணிப்பு)'
      : 'Estimate (280-day standard)';
  String get doctorProvidedEddLabel => isTamil
      ? 'மருத்துவர் வழங்கிய பிரசவ தேதி'
      : 'Doctor-provided due date';
  String get confirmDueDateLabel => isTamil
      ? 'கணக்கிடப்பட்ட பிரசவ தேதியை உறுதிப்படுத்துகிறேன்'
      : 'I confirm this estimated due date';
  String get confirmDueDateRequired => isTamil
      ? 'தொடர பிரசவ தேதியை உறுதிப்படுத்தவும்.'
      : 'Please review and confirm your due date to continue.';
  String get pregnancyTypeLabel =>
      isTamil ? 'கர்ப்ப வகை' : 'Pregnancy Type';
  String get pregnancyStatusLabel =>
      isTamil ? 'தற்போதைய நிலை' : 'Current Pregnancy Status';
  String get previousPregnanciesLabel => isTamil
      ? 'முந்தைய கர்ப்பங்களின் எண்ணிக்கை'
      : 'Number of Previous Pregnancies';
  String get pregnancyNotesLabel => isTamil
      ? 'குறிப்புகள் (விருப்பம்)'
      : 'Pregnancy Notes (Optional)';
  String get pregnancyNotesHint => isTamil
      ? 'மருத்துவர் குறிப்புகள் அல்லது நினைவூட்டல்கள்'
      : 'Add any doctor notes or preferences';
  String get invalidLmpFuture => isTamil
      ? 'LMP தேதி எதிர்காலத்தில் இருக்க முடியாது.'
      : 'Last menstrual period cannot be in the future.';
  String get invalidEddBeforeLmp => isTamil
      ? 'பிரசவ தேதி LMP தேதிக்கு முன் இருக்க முடியாது.'
      : 'Estimated due date cannot be before LMP.';
  String get invalidPreviousCount => isTamil
      ? 'சரியான எண்ணிக்கையை உள்ளிடவும் (1 அல்லது அதற்கு மேல்).'
      : 'Enter a valid count (1 or more).';

  String get pregnancySetupTitle =>
      isTamil ? 'கர்ப்ப கால விவரங்கள்' : 'Pregnancy Information';
  String get pregnancySetupSubtitle => isTamil
      ? 'வாராந்திர வளர்ச்சியைக் கண்காணிக்க உங்கள் பிரசவ தேதி அல்லது கடைசி மாதவிடாய் தேதியைத் தேர்ந்தெடுக்கவும்.'
      : 'Set your estimated due date or last menstrual period to personalize your weekly tracker.';
  String get dueDateLabel => isTamil ? 'எதிர்பார்க்கப்படும் பிரசவ தேதி' : 'Estimated Due Date';
  String get firstPregnancyLabel =>
      isTamil ? 'முதல் கர்ப்பம்' : 'First pregnancy';
  String get skipForNow => isTamil ? 'இப்போது தவிர்க்கவும்' : 'Skip for now';

  // Validation messages.
  String get emailRequired =>
      isTamil ? 'மின்னஞ்சல் முகவரி தேவை.' : 'Email address is required.';
  String get emailInvalid => isTamil
      ? 'சரியான மின்னஞ்சல் முகவரியை உள்ளிடவும்.'
      : 'Please enter a valid email address.';
  String get nameRequired =>
      isTamil ? 'முழுப் பெயர் தேவை.' : 'Full name is required.';
  String get nameLength => isTamil
      ? 'பெயர் 2 முதல் 80 எழுத்துகளுக்குள் இருக்க வேண்டும்.'
      : 'Full name must be between 2 and 80 characters.';
  String get passwordRequired =>
      isTamil ? 'கடவுச்சொல் தேவை.' : 'Password is required.';
  String get passwordTooShort => isTamil
      ? 'கடவுச்சொல் குறைந்தது 8 எழுத்துகள் இருக்க வேண்டும்.'
      : 'Password must be at least 8 characters.';
  String get passwordComplexity => isTamil
      ? 'பெரிய எழுத்து, சிறிய எழுத்து மற்றும் எண் சேர்க்கவும்.'
      : 'Include uppercase, lowercase, and at least one number.';
  String get confirmPasswordRequired => isTamil
      ? 'உங்கள் கடவுச்சொல்லை உறுதிப்படுத்தவும்.'
      : 'Please confirm your password.';
  String get passwordsDoNotMatch => isTamil
      ? 'கடவுச்சொற்கள் பொருந்தவில்லை.'
      : 'Passwords do not match.';
}
