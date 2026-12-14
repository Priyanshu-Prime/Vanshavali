// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Vanshavali';

  @override
  String get welcomeMessage => 'Welcome to Vanshavali';

  @override
  String get welcomeSubtitle =>
      'Connect with your roots, discover your lineage';

  @override
  String get login => 'Login';

  @override
  String get signUp => 'Sign Up';

  @override
  String get email => 'Email';

  @override
  String get password => 'Password';

  @override
  String get confirmPassword => 'Confirm Password';

  @override
  String get forgotPassword => 'Forgot Password?';

  @override
  String get sendMagicLink => 'Send Magic Link';

  @override
  String get magicLinkSent => 'Magic link sent! Check your email.';

  @override
  String get orContinueWith => 'Or continue with';

  @override
  String get emailPassword => 'Email & Password';

  @override
  String get createAccount => 'Create Account';

  @override
  String get alreadyHaveAccount => 'Already have an account?';

  @override
  String get dontHaveAccount => 'Don\'t have an account?';

  @override
  String get logout => 'Logout';

  @override
  String get profile => 'Profile';

  @override
  String get editProfile => 'Edit Profile';

  @override
  String get saveChanges => 'Save Changes';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get firstName => 'First Name';

  @override
  String get firstNameGujarati => 'First Name (Gujarati)';

  @override
  String get lastName => 'Last Name';

  @override
  String get lastNameGujarati => 'Last Name (Gujarati)';

  @override
  String get gender => 'Gender';

  @override
  String get male => 'Male';

  @override
  String get female => 'Female';

  @override
  String get other => 'Other';

  @override
  String get dateOfBirth => 'Date of Birth';

  @override
  String get isAlive => 'Living';

  @override
  String get deceased => 'Deceased';

  @override
  String get villageOrigin => 'Village of Origin';

  @override
  String get villageRequired => 'Please select a village';

  @override
  String get selectVillage => 'Select village';

  @override
  String get searchVillage => 'Search district, taluka or village';

  @override
  String get useThisPlace => 'Use this place';

  @override
  String get levelDistrict => 'District';

  @override
  String get levelTaluka => 'Taluka';

  @override
  String get currentCity => 'Current City';

  @override
  String get education => 'Education';

  @override
  String get occupation => 'Occupation';

  @override
  String get medicalInfo => 'Medical Information';

  @override
  String get familyTree => 'Family Tree';

  @override
  String exploreBranch(String name) {
    return 'Explore $name\'s family';
  }

  @override
  String get exploreBranchDesc =>
      'Re-root the tree on their side of the family';

  @override
  String viewingFamily(String name) {
    return 'Viewing $name\'s family';
  }

  @override
  String get backToMyFamily => 'Back to mine';

  @override
  String get myFamily => 'My Family';

  @override
  String get father => 'Father';

  @override
  String get mother => 'Mother';

  @override
  String get spouse => 'Spouse';

  @override
  String get spouses => 'Spouses';

  @override
  String get children => 'Children';

  @override
  String get siblings => 'Siblings';

  @override
  String get relationChildSingular => 'child';

  @override
  String get relationSiblingSingular => 'sibling';

  @override
  String get addFather => 'Add Father';

  @override
  String get addMother => 'Add Mother';

  @override
  String get addSpouse => 'Add Spouse';

  @override
  String get addChild => 'Add Child';

  @override
  String get addSibling => 'Add Sibling';

  @override
  String get addFamilyMember => 'Add Family Member';

  @override
  String get linkExisting => 'Link Existing Member';

  @override
  String get createNew => 'Create New';

  @override
  String get searchMembers => 'Search Members';

  @override
  String get inviteMember => 'Invite Member';

  @override
  String get inviteSent => 'Invitation sent!';

  @override
  String get claimProfile => 'Claim Profile';

  @override
  String get viewProfile => 'View Profile';

  @override
  String get settings => 'Settings';

  @override
  String get language => 'Language';

  @override
  String get english => 'English';

  @override
  String get gujarati => 'ગુજરાતી';

  @override
  String get theme => 'Theme';

  @override
  String get darkMode => 'Dark Mode';

  @override
  String get offlineMode => 'Offline Mode';

  @override
  String get syncData => 'Sync Data';

  @override
  String lastSynced(String time) {
    return 'Last synced: $time';
  }

  @override
  String get noInternet => 'No internet connection';

  @override
  String get dataWillSync => 'Your changes will sync when online';

  @override
  String get error => 'Error';

  @override
  String get success => 'Success';

  @override
  String get loading => 'Loading...';

  @override
  String get retry => 'Retry';

  @override
  String get required => 'Required';

  @override
  String get invalidEmail => 'Invalid email address';

  @override
  String get passwordTooShort => 'Password must be at least 6 characters';

  @override
  String get passwordsDoNotMatch => 'Passwords do not match';

  @override
  String get completeProfile => 'Complete Your Profile';

  @override
  String get profileCompleted => 'Profile completed successfully!';

  @override
  String get translateToGujarati => 'Translate to Gujarati';

  @override
  String get noFamilyMembers => 'No family members added yet';

  @override
  String get tapToAdd => 'Tap + to add family members';

  @override
  String relationshipWith(String name) {
    return 'Relationship with $name';
  }

  @override
  String get confirmDelete => 'Are you sure you want to delete?';

  @override
  String get deleteWarning => 'This action cannot be undone';

  @override
  String get share => 'Share';

  @override
  String get copyInviteLink => 'Copy Invite Message';

  @override
  String get linkCopied => 'Message copied to clipboard';

  @override
  String get aboutApp => 'About Vanshavali';

  @override
  String get version => 'Version';

  @override
  String get privacyPolicy => 'Privacy Policy';

  @override
  String get termsOfService => 'Terms of Service';

  @override
  String get home => 'Home';

  @override
  String get search => 'Search';

  @override
  String get directory => 'Directory';

  @override
  String get searchByName => 'Search by name';

  @override
  String get allVillages => 'All villages';

  @override
  String peopleCount(int count) {
    return '$count people';
  }

  @override
  String get you => 'You';

  @override
  String get directoryMyFamily => 'My family';

  @override
  String get directoryAll => 'Everyone';

  @override
  String get noMembersYet => 'No members yet';

  @override
  String get showingSavedMembers =>
      'Couldn\'t load the latest list — showing saved members';

  @override
  String get notifications => 'Notifications';

  @override
  String get pendingInvites => 'Pending Invites';

  @override
  String get acceptInvite => 'Accept';

  @override
  String get declineInvite => 'Decline';

  @override
  String get selectDate => 'Select Date';

  @override
  String get selectGender => 'Select Gender';

  @override
  String get continueText => 'Continue';

  @override
  String get skip => 'Skip';

  @override
  String get getStarted => 'Get Started';

  @override
  String get onboardingTitle1 => 'Discover Your Roots';

  @override
  String get onboardingDesc1 =>
      'Explore your family history and connect generations';

  @override
  String get onboardingTitle2 => 'Build Your Tree';

  @override
  String get onboardingDesc2 =>
      'Add family members and create visual connections';

  @override
  String get onboardingTitle3 => 'Stay Connected';

  @override
  String get onboardingDesc3 => 'Invite relatives and grow your family network';

  @override
  String get onboardingTitle4 => 'Your Privacy';

  @override
  String get onboardingDesc4 =>
      'Your family details are visible to other logged-in members of this app and stored securely with Supabase. You can review this anytime in Settings.';

  @override
  String get privacyNotice => 'Privacy Notice';

  @override
  String get privacyNoticeBody =>
      'Vanshavali stores your family tree data (names, relationships, and any details you add) with Supabase, our hosting provider. Once you\'re logged in, other members of this app\'s community can view the shared family tree. Only you can edit your own profile, or an unclaimed relative\'s profile until they claim it themselves.';

  @override
  String get close => 'Close';

  @override
  String get unknown => 'Unknown';

  @override
  String get name => 'Name';

  @override
  String get basicInformation => 'Basic Information';

  @override
  String get location => 'Location';

  @override
  String get additionalDetails => 'Additional Details';

  @override
  String get relationship => 'Relationship';

  @override
  String get addMethod => 'Add Method';

  @override
  String get pleaseSelectRelationship => 'Please select a relationship';

  @override
  String get pleaseSelectGender => 'Please select a gender';

  @override
  String get completeProfileFirst => 'Please complete your profile first';

  @override
  String alreadyExists(String relation) {
    return '$relation already exists. Edit the existing one instead.';
  }

  @override
  String ancestryCycleBlocked(String name) {
    return '$name can\'t be set as this relation — they\'re already a descendant, and this would create a loop in the family tree.';
  }

  @override
  String confirmAddMemberTarget(
    String name,
    String ownerName,
    String relation,
  ) {
    return 'Add \"$name\" as $ownerName\'s $relation?';
  }

  @override
  String confirmAddMemberSelf(String name, String relation) {
    return 'Add \"$name\" as your $relation?';
  }

  @override
  String get confirm => 'Confirm';

  @override
  String get add => 'Add';

  @override
  String get parentsMarriedTitle => 'Marriage';

  @override
  String parentsMarriedQuestion(String newParent, String existingParent) {
    return 'Is $newParent married to $existingParent?';
  }

  @override
  String get yesMarried => 'Yes, they are married';

  @override
  String get noDifferentMarriage => 'No, a step-parent';

  @override
  String get sharedParentsTitle => 'Shared parents';

  @override
  String sharedParentsQuestion(String name, String self) {
    return 'Which parents does $name share with $self?';
  }

  @override
  String get bothParents => 'Both parents';

  @override
  String onlyParent(String name) {
    return 'Only $name (half-sibling)';
  }

  @override
  String get familyMemberAdded => 'Family member added successfully';

  @override
  String get familyMemberAddedPartial =>
      'Family member added, but linking some existing children to them failed — please check and try again';

  @override
  String get noResultsFound => 'No matching members found';

  @override
  String whoIsThe(String relation) {
    return 'Who is the $relation?';
  }

  @override
  String get selectOtherParent => 'Select the other parent of this child.';

  @override
  String get verified => 'Verified';

  @override
  String get unclaimed => 'Unclaimed';

  @override
  String addRelation(String relation) {
    return 'Add $relation';
  }

  @override
  String get someoneElse => 'Someone else';

  @override
  String get createNewProfile => 'Create a new profile';

  @override
  String newRelation(String relation) {
    return 'New $relation';
  }

  @override
  String get firstNameRequired => 'First Name *';

  @override
  String get lastNameRequired => 'Last Name *';

  @override
  String get enterBothNames => 'Please enter both first and last name';

  @override
  String get skipOtherParent => 'Skip — Don\'t set other parent';

  @override
  String get verifiedMember => 'Verified Member';

  @override
  String get unclaimedProfile => 'Unclaimed Profile';

  @override
  String get status => 'Status';

  @override
  String get inviteDescription =>
      'This profile hasn\'t been claimed yet. Share the invite code below so they can join and manage their own profile.';

  @override
  String get deleteProfile => 'Delete Profile';

  @override
  String confirmDeleteMember(String name) {
    return 'Are you sure you want to delete $name\'s profile? This action cannot be undone.';
  }

  @override
  String memberDeleted(String name) {
    return '$name has been deleted.';
  }

  @override
  String failedToDelete(String error) {
    return 'Failed to delete profile: $error';
  }

  @override
  String errorMessage(String error) {
    return 'Error: $error';
  }

  @override
  String get familyRelations => 'Family Relations';

  @override
  String get centerOnMe => 'Center on me';

  @override
  String get centerOnMember => 'Center on this member';

  @override
  String get viewFamilyTree => 'View family tree';

  @override
  String get addRelativeForYourself => 'Add a relative for yourself';

  @override
  String addRelativeFor(String name) {
    return 'Add a relative for $name';
  }

  @override
  String get online => 'Online';

  @override
  String get fullSyncComplete => 'Full sync complete';

  @override
  String get fullSync => 'Full Sync';

  @override
  String get confirmLogout => 'Are you sure you want to logout?';

  @override
  String get justNow => 'Just now';

  @override
  String minutesAgo(int count) {
    return '$count min ago';
  }

  @override
  String hoursAgo(int count) {
    return '$count hours ago';
  }

  @override
  String daysAgo(int count) {
    return '$count days ago';
  }

  @override
  String get defaultView => 'Nearby';

  @override
  String get fullTreeView => 'Full tree';

  @override
  String get pedigreeView => 'Pedigree';

  @override
  String get editGujaratiSpelling => 'Edit Gujarati Spelling';

  @override
  String get autoTranslation => 'Auto Translation';

  @override
  String get transliteration => 'Transliteration';

  @override
  String get typeNameInEnglish => 'Type the name in English';

  @override
  String get gujaratiSpellingOptions => 'Tap a Gujarati spelling';

  @override
  String get noSpellingSuggestions =>
      'No suggestions — type the spelling below';

  @override
  String get typeManually => 'Type manually in Gujarati';

  @override
  String get apply => 'Apply';

  @override
  String get noEnglishText => 'Enter the English name first';

  @override
  String get resetPasswordTitle => 'Reset Password';

  @override
  String get resetPasswordDesc =>
      'Enter your email and we will send you a password reset link.';

  @override
  String get resetLinkSent => 'Password reset link sent! Check your email.';

  @override
  String get send => 'Send';

  @override
  String get comingSoon => 'Coming Soon';

  @override
  String get featureComingSoon => 'This feature is coming soon.';

  @override
  String get inviteCode => 'Invite Code';

  @override
  String get inviteCodeDesc =>
      'Share this code with the person. They can enter it during sign up to claim this profile.';

  @override
  String get enterInviteCode => 'Have an invite code?';

  @override
  String get enterInviteCodeHint => 'Enter 6-character code';

  @override
  String get claimWithCode => 'Claim Profile';

  @override
  String get invalidInviteCode => 'Invalid or expired invite code';

  @override
  String get profileClaimed => 'Profile claimed successfully!';

  @override
  String get codeCopied => 'Invite code copied';

  @override
  String get generatingCode => 'Generating code...';

  @override
  String get orUseInviteCode => 'Or enter an invite code';

  @override
  String get scanInviteCode => 'Scan invite code';

  @override
  String get scanQrInstruction => 'Point your camera at the invite QR code';

  @override
  String get cameraPermissionNeeded =>
      'Camera access is needed to scan. You can still enter the code by hand.';

  @override
  String get scanInvalidCode =>
      'No valid 6-character invite code found in that QR code.';

  @override
  String get inviteQrCode => 'Invite QR code';

  @override
  String get enterManually => 'Enter code manually';

  @override
  String get linkChildrenToSpouse => 'Link children to spouse?';

  @override
  String get linkChildrenToSpouseDesc =>
      'These children don\'t have the other parent set. Would you like to link them to the new spouse?';

  @override
  String get zoomIn => 'Zoom In';

  @override
  String get zoomOut => 'Zoom Out';

  @override
  String get resetView => 'Center View';

  @override
  String get showSiblings => 'Tap to show';

  @override
  String get addingAdditionalSpouse =>
      'Adding another spouse. Existing spouse(s) stay linked — this does not replace them.';

  @override
  String get currentSpousesLabel => 'Currently linked as spouse:';

  @override
  String spouseAlreadyLinked(String name) {
    return '$name is already linked as a spouse.';
  }

  @override
  String get removeSpouse => 'Remove Spouse';

  @override
  String confirmRemoveSpouse(String name) {
    return 'Remove $name as a spouse? Their profile will not be deleted.';
  }

  @override
  String get remove => 'Remove';

  @override
  String get spouseRemoved => 'Spouse link removed';

  @override
  String get errorNoInternet =>
      'No internet connection. Please check your network and try again.';

  @override
  String get errorTimeout => 'That took too long. Please try again.';

  @override
  String get errorServiceFailure =>
      'Something went wrong on our end. Please try again in a moment.';

  @override
  String get errorGeneric => 'Something went wrong. Please try again.';

  @override
  String get errorEditNotPermitted =>
      'This change couldn\'t be saved. You may not have permission to edit this person.';

  @override
  String get errorEmailAlreadyRegistered =>
      'An account with this email already exists. Please log in instead — if you signed up with a magic link, you\'ll be asked to set a password the next time you log in.';

  @override
  String get setPasswordTitle => 'Set a Password';

  @override
  String get setPasswordDescription =>
      'You signed in using a magic link. Please set a password now so you can log in on any device without needing to check your email every time.';

  @override
  String get setPasswordButton => 'Set Password';

  @override
  String get passwordSetSuccess => 'Password set successfully';

  @override
  String get duplicateProfileTitle => 'Profile Already Linked';

  @override
  String get duplicateProfileFlaggedForReview =>
      'This profile appears to already be linked to another account of yours. We\'ve flagged it for review so it can be sorted out — no need to do anything else for now.';

  @override
  String get errorEmailConfirmationRequired =>
      'Account created! Please check your email and tap the confirmation link, then come back and log in to finish joining your family tree.';

  @override
  String get errorEmailNotConfirmed =>
      'Please confirm your email first — check your inbox for the confirmation link we sent when you signed up.';

  @override
  String get errorPasswordSameAsOld =>
      'Please choose a different password than the one you already have.';

  @override
  String get addPhoto => 'Add Photo';

  @override
  String get changePhoto => 'Change Photo';

  @override
  String get removePhoto => 'Remove Photo';

  @override
  String get takePhoto => 'Take Photo';

  @override
  String get chooseFromGallery => 'Choose from Gallery';

  @override
  String get photoUploadFailed =>
      'Couldn\'t upload the photo. Your other details were saved.';

  @override
  String get photoTooLarge =>
      'That photo is too large. Please choose a smaller one.';

  @override
  String get photoUploadFailedRetry =>
      'Couldn\'t upload the photo. Please try again.';

  @override
  String get duplicateAlreadyClaimed =>
      'This person already has their own account, so nothing was saved. If this is you, log in with that account. Otherwise, save again and choose \"No — create new\".';

  @override
  String get duplicateSheetTitle => 'Is this the same person?';

  @override
  String get duplicateSheetSubtitle =>
      'We found people already in the tree who look similar. Tap one if it\'s the same person, or create a new entry.';

  @override
  String get duplicateCreateNewButton => 'No — create new';

  @override
  String duplicateBornYear(Object year) {
    return 'Born $year';
  }

  @override
  String get claimRequestSent =>
      'Request sent. A relative can approve it to link you to this profile.';

  @override
  String get requestsTitle => 'Requests';

  @override
  String get claimRequestPrompt => 'Someone says this profile is them.';

  @override
  String get approve => 'Approve';

  @override
  String get reject => 'Reject';

  @override
  String get noPendingRequests => 'No pending requests';

  @override
  String get claimApproved => 'Claim approved';

  @override
  String get claimRejected => 'Claim rejected';

  @override
  String approveClaimConfirm(Object name) {
    return 'Link this account to $name? This gives them ownership of the profile.';
  }

  @override
  String get errorParentAlreadySet =>
      'This person already has a different father or mother. Please check before linking.';

  @override
  String matchHasOtherParent(String name) {
    return '$name already has a different parent in the tree, so they cannot be linked here.';
  }

  @override
  String matchIsRegistered(String name) {
    return '$name has their own account. Only they can change their family links.';
  }

  @override
  String get addAsNewPerson => 'Add as new person';

  @override
  String get claimWaitingTitle => 'Waiting for approval';

  @override
  String get claimWaitingBody =>
      'Your request was sent. A relative needs to approve it. You can check again later.';

  @override
  String get checkAgain => 'Check again';

  @override
  String get claimStillWaiting => 'Not approved yet. Please check again later.';

  @override
  String get createNewProfileInstead => 'Create a new profile instead';

  @override
  String claimRequestedBy(String email) {
    return 'Requested by $email';
  }

  @override
  String claimRequestedOn(String date) {
    return 'Requested on $date';
  }

  @override
  String get unknownRequester => 'Unknown person';

  @override
  String get formHasErrors => 'Please fill the fields marked in red';

  @override
  String get cropPhoto => 'Crop photo';

  @override
  String get errorWrongPassword =>
      'Email or password is not correct. If you forgot your password, tap \"Forgot Password?\".';

  @override
  String get errorTooManyEmails =>
      'Too many emails were sent just now. Please wait a few minutes and try again.';

  @override
  String get villageHintFemale =>
      'For a woman, choose her father\'s village (maika), not her in-laws\' village.';

  @override
  String get errorEmailSendFailed =>
      'We couldn\'t send the email right now. Please try again in a few minutes.';

  @override
  String get viewPhoto => 'View photo';

  @override
  String get phoneNumber => 'Mobile number';

  @override
  String get countryCode => 'Country code';

  @override
  String get sendCode => 'Send code';

  @override
  String get useEmailInstead => 'Use email instead';

  @override
  String get usePhoneInstead => 'Use mobile number instead';

  @override
  String get invalidPhone =>
      'Enter your 10-digit mobile number (without 0 or +91)';

  @override
  String get enterCodeTitle => 'Enter the code';

  @override
  String codeSentTo(String destination) {
    return 'We sent a 6-digit code to $destination';
  }

  @override
  String get verifyCode => 'Verify';

  @override
  String get changeNumber => 'Change number';

  @override
  String get changeEmail => 'Change email';

  @override
  String get resendCode => 'Resend code';

  @override
  String resendCodeIn(int seconds) {
    return 'Resend code in $seconds s';
  }

  @override
  String get codeResent => 'A new code was sent';

  @override
  String get enterSixDigits => 'Enter the 6-digit code';

  @override
  String get errorCodeInvalid =>
      'That code is wrong or has expired. Please check it or tap \"Resend code\".';

  @override
  String get errorSmsSendFailed =>
      'We couldn\'t send the code. Please try again, or use email instead.';

  @override
  String get errorTooManySms =>
      'Please wait a minute before asking for another code.';

  @override
  String get errorAlreadyUsedByOther =>
      'This is already used by another account.';

  @override
  String get errorNoAccountWithEmail => 'No account with this email.';

  @override
  String get errorLinkPhoneNotEmpty =>
      'This mobile number already has its own profile, so it can\'t be joined to another account.';

  @override
  String get errorLinkOtherPhone =>
      'That account already has a different mobile number.';

  @override
  String get accountChoiceTitle => 'Have you used Vanshavali before?';

  @override
  String get accountChoiceBody =>
      'If yes, we\'ll connect this number to your old profile.';

  @override
  String get imNewHere => 'No, I\'m new';

  @override
  String get iHaveAccount => 'Yes, I signed up with my email';

  @override
  String get existingAccountEmailHint =>
      'Use the same email you signed up with.';

  @override
  String get continueAsNew => 'Create a new profile instead';

  @override
  String get loginDetails => 'Login details';

  @override
  String get notAdded => 'Not added';

  @override
  String get addPhone => 'Add mobile number';

  @override
  String get addEmail => 'Add email';

  @override
  String get phoneAdded => 'Mobile number added';

  @override
  String get emailAdded => 'Email added';

  @override
  String get addEmailHint =>
      'We\'ll send a 6-digit code to this email. Type it on the next screen.';

  @override
  String get errorLinkTooManyAttempts =>
      'Too many wrong codes. Please try again later.';

  @override
  String get otpHelperSms => 'Wait for the SMS, or type the 6 digits';

  @override
  String get otpHelperEmail => 'Check your email and type the 6 digits';

  @override
  String get updateRequiredTitle => 'Update required';

  @override
  String get updateRequiredBody =>
      'A new version of Vanshavali is available. Please update to keep using the app.';

  @override
  String get updateNow => 'Update now';
}
