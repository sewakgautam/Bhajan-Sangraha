// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get mandaliJoinTitle => 'Join a mandali';

  @override
  String get mandaliJoinHelp => 'Scan the QR or type the code';

  @override
  String get mandaliCreateTitle => 'Make a new mandali';

  @override
  String get mandaliCreateHelp =>
      'For the bhajan group of your tole or village';

  @override
  String get mandaliEmptyTitle => 'Sing kirtan together';

  @override
  String get mandaliEmptyBody =>
      'See when the next kirtan is, and at whose house.';

  @override
  String get mandaliNameQuestion => 'What is your mandali called?';

  @override
  String get mandaliNameExample => 'For example: Shiva Bhajan Mandali';

  @override
  String get mandaliYourNameQuestion => 'What is your name?';

  @override
  String get mandaliNext => 'Next';

  @override
  String get mandaliBack => 'Go back';

  @override
  String get mandaliScanChoice => 'Scan QR';

  @override
  String get mandaliCodeChoice => 'Type code';

  @override
  String get moreFeedbackHelp => 'Tell us about a problem or an idea';

  @override
  String get fontSmaller => 'Smaller letters';

  @override
  String get fontLarger => 'Larger letters';

  @override
  String mandaliStep(String step, String total) {
    return 'Step $step of $total';
  }

  @override
  String get pujaListenAll => 'Play the whole vidhi';

  @override
  String get pujaListenStop => 'Stop';

  @override
  String get pujaListenStep => 'Listen to this step';

  @override
  String get pujaListenMantra => 'Hear the recitation';

  @override
  String get pujaAudioDownload => 'Download for offline';

  @override
  String get pujaAudioDownloaded => 'Audio already downloaded';

  @override
  String get pujaAudioDownloading => 'Downloading…';

  @override
  String pujaAudioDownloadFailed(String count) {
    return '$count clips could not be downloaded';
  }

  @override
  String get pujaAudioNote =>
      'The instructions are read by a synthetic voice. The mantras are recordings of a human reciter — a play button appears only on the ones that have been recorded.';

  @override
  String get appTitle => 'Bhajan Sangraha';

  @override
  String get noBhajansYet => 'No bhajans yet.';

  @override
  String get allCategory => 'All';

  @override
  String get searchHint => 'Search bhajans, mantras, pujas, Gita';

  @override
  String get noResults => 'No results.';

  @override
  String get viewModeDevanagari => 'Devanagari';

  @override
  String get viewModeRoman => 'Roman';

  @override
  String get viewModeBoth => 'Both';

  @override
  String get shareTooltip => 'Share';

  @override
  String get bookmarkAdd => 'Bookmark';

  @override
  String get bookmarkRemove => 'Remove bookmark';

  @override
  String get bookmarkAdded => 'Bookmark added';

  @override
  String get bookmarkRemoved => 'Bookmark removed';

  @override
  String get sourceLabel => 'Source';

  @override
  String get sourceBook => 'Book:';

  @override
  String get sourceAuthor => 'Author:';

  @override
  String get sourcePublisher => 'Publisher:';

  @override
  String get sourceYear => 'Year:';

  @override
  String get sourcePage => 'Page:';

  @override
  String get signInToSync => 'Sign in to sync your bookmarks across devices';

  @override
  String get signInToViewBookmarks => 'Sign in to view and sync your bookmarks';

  @override
  String get signIn => 'Sign In';

  @override
  String get signOut => 'Sign Out';

  @override
  String get notSignedIn => 'Not signed in';

  @override
  String get signOutConfirm =>
      'Your bookmarks will remain on this device but will no longer sync. Continue?';

  @override
  String get cancel => 'Cancel';

  @override
  String signedInAndSynced(String name) {
    return 'Signed in as $name. Bookmarks synced.';
  }

  @override
  String get signInFailed => 'Sign in failed. Try again.';

  @override
  String get noBookmarksYet =>
      'No bookmarks yet. Tap the bookmark sign on a bhajan, shlok, mantra, puja or Gita verse to keep it here.';

  @override
  String get navHome => 'Home';

  @override
  String get navBookmarks => 'Bookmarks';

  @override
  String get navQuotes => 'Gita';

  @override
  String get navSettings => 'Settings';

  @override
  String get navBhajans => 'Bhajans';

  @override
  String get navMore => 'More';

  @override
  String get homeEyebrow => 'Today\'s devotion';

  @override
  String get homeHeadline => 'Daily reading';

  @override
  String get homeSubtitle => 'Read today\'s shlok, bhajan and aarti.';

  @override
  String get greetingMorning => 'Good morning';

  @override
  String get greetingAfternoon => 'Good afternoon';

  @override
  String get greetingEvening => 'Good evening';

  @override
  String get greetingNight => 'Good night';

  @override
  String get homeTodayGyan => 'Today\'s Gyan';

  @override
  String get homeTodayBhajan => 'Today\'s bhajan';

  @override
  String get homeNextKirtan => 'Next kirtan';

  @override
  String get homeSeeAll => 'See all';

  @override
  String get homeModules => 'Everything else';

  @override
  String get homeTileBhajans => 'Bhajan library';

  @override
  String get homeTilePuja => 'Home puja guide';

  @override
  String get homeTileGita => 'Gita Gyan';

  @override
  String get homeTileMandali => 'My Mandali';

  @override
  String get homeTileMusic => 'Learn music';

  @override
  String get homeTileStore => 'Puja store';

  @override
  String get homeSoonBadge => 'Soon';

  @override
  String homeSoonMessage(String feature) {
    return '$feature is coming soon.';
  }

  @override
  String get comingSoonHeading => 'Coming soon';

  @override
  String get comingSoonBody =>
      'We\'re working on this. It will appear right here as soon as it is ready — keep the app updated.';

  @override
  String get comingSoonWhat => 'What it will include';

  @override
  String get pujaSoonBlurb =>
      'Step-by-step guidance for daily household puja, puja by deity and special occasions — with the materials needed, the mantras, and what they mean in Nepali.';

  @override
  String get musicSoonBlurb =>
      'Lessons for madal, tabla and harmonium — video demonstrations, practice exercises and the rhythms used in kirtan.';

  @override
  String get storeSoonBlurb =>
      'Puja materials, lamps, incense, malas and instruments — ordered and delivered to your home.';

  @override
  String get moreGitaSubtitle => 'Verses from the Bhagavad Gita';

  @override
  String get quotesScreenTitle => 'Gita Quotes';

  @override
  String get noQuotesYet => 'No quotes yet.';

  @override
  String get copyTooltip => 'Copy';

  @override
  String quoteCopied(String chapterVerse) {
    return '$chapterVerse copied';
  }

  @override
  String get fontSize => 'Font size';

  @override
  String get theme => 'Theme';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeSystem => 'System';

  @override
  String get about => 'About US';

  @override
  String get language => 'Language';

  @override
  String get calendar => 'Calendar';

  @override
  String get calendarBs => 'Bikram Sambat';

  @override
  String get calendarAd => 'Gregorian';

  @override
  String calendarExample(String date) {
    return 'For example: $date';
  }

  @override
  String get syncFailedMessage =>
      'Could not load bhajans. Check your connection.';

  @override
  String get refreshFailed => 'Could not refresh. Check your connection.';

  @override
  String get signedInSyncLater =>
      'Signed in. Your bookmarks and mandalis will follow when the connection is better.';

  @override
  String get sessionLost =>
      'You are no longer signed in. Open More and sign in again.';

  @override
  String get savedWillSend =>
      'Saved on this phone. Everyone will see it once you are online.';

  @override
  String get mandaliNeedMandaliName => 'Please write a name for the mandali';

  @override
  String get retry => 'Retry';

  @override
  String syncProgress(String done, String total) {
    return '$done / $total bhajans';
  }

  @override
  String get festivalHide => 'Hide this';

  @override
  String festivalObservance(String festivalName) {
    return 'Today: $festivalName';
  }

  @override
  String festivalGreeting(String festivalName) {
    return 'Happy $festivalName!';
  }

  @override
  String festivalCta(String categoryName) {
    return 'Tap to view $categoryName bhajans';
  }

  @override
  String get watchOnYoutube => 'Watch on YouTube';

  @override
  String get watchAgain => 'Watch video again';

  @override
  String get relatedVideo =>
      'This is a related bhajan. Its words may be different.';

  @override
  String get playerPlay => 'Play';

  @override
  String get playerPause => 'Pause';

  @override
  String get playerNext => 'Next bhajan';

  @override
  String get playerClose => 'Close player';

  @override
  String get updateReady => 'The new version is ready';

  @override
  String get updateInstall => 'Install';

  @override
  String get videoOfflineTitle => 'Devotion Never Goes Offline';

  @override
  String get videoOfflineBody =>
      'Your soul is immersed in devotion, but an internet connection is needed to hear this divine melody.';

  @override
  String get videoOfflineRetry => 'Try Again';

  @override
  String get feedbackPromptTitle => 'How do you like the app?';

  @override
  String get feedbackPromptHint =>
      'Tell us what you think, or what could be better...';

  @override
  String get feedbackSendButton => 'Send Feedback';

  @override
  String get feedbackLaterButton => 'Ask Me Later';

  @override
  String get feedbackThanks => 'Thanks for your feedback!';

  @override
  String get giveFeedback => 'Give Feedback';

  @override
  String get mandaliTitle => 'Mandali';

  @override
  String get mandaliNavLabel => 'Mandali';

  @override
  String get mandaliMine => 'My mandali';

  @override
  String get mandaliNone => 'You are not in any mandali yet';

  @override
  String get mandaliCreate => 'Create a mandali';

  @override
  String get mandaliSignInTitle => 'Sign in to create a mandali';

  @override
  String get mandaliSignInWhy =>
      'A mandali you create belongs to your account. Signing in means you can open it again on a new phone — if this one is lost or replaced, the group and your representative rights are not lost with it.';

  @override
  String get mandaliSignInAction => 'Sign in with Google';

  @override
  String get mandaliSignInJoinNote =>
      'Joining a mandali does not need an account. Only creating one does.';

  @override
  String get mandaliJoin => 'Join with QR';

  @override
  String get mandaliJoinCode => 'Enter code';

  @override
  String get mandaliName => 'Mandali name';

  @override
  String get mandaliYourName => 'Your name';

  @override
  String get mandaliHouseLabel => 'Your house name';

  @override
  String get mandaliModeQuestion => 'How is the kirtan arranged?';

  @override
  String get mandaliModeLine => 'Line kirtan';

  @override
  String get mandaliModeLineHelp => 'Each house takes a turn, in order';

  @override
  String get mandaliModeRandom => 'Random';

  @override
  String get mandaliModeRandomHelp => 'No fixed order, just a timetable';

  @override
  String get mandaliOngoing => 'Kirtan going on now';

  @override
  String get mandaliNextUp => 'Next';

  @override
  String get mandaliNextWeek => 'Next week';

  @override
  String get mandaliNoPlan => 'No kirtan planned yet';

  @override
  String get mandaliAtMandir => 'At the mandir';

  @override
  String get mandaliLine => 'The line';

  @override
  String get mandaliLineHelp => 'Drag to change the order';

  @override
  String get mandaliMembers => 'Members';

  @override
  String get mandaliShowQr => 'Show QR to join';

  @override
  String get mandaliQrHelp =>
      'Scan this with any camera to ask to join. The representative adds each person.';

  @override
  String get mandaliCode => 'Code';

  @override
  String get mandaliCopyLink => 'Copy link';

  @override
  String get mandaliLinkCopied => 'Link copied';

  @override
  String get mandaliAddSession => 'Add a kirtan';

  @override
  String get mandaliFillWeeks => 'Fill the next 8 weeks';

  @override
  String get mandaliFilledWeeks => 'Added the next 8 weeks';

  @override
  String get mandaliGoToMandir => 'Go to the mandir instead';

  @override
  String get mandaliMarkOngoing => 'Mark as going on now';

  @override
  String get mandaliMarkDone => 'Mark finished';

  @override
  String get mandaliDelete => 'Delete';

  @override
  String get mandaliLeave => 'Leave this mandali';

  @override
  String get mandaliAddMember => 'Add member';

  @override
  String get mandaliMakeAdmin => 'Make representative';

  @override
  String get mandaliRemoveAdmin => 'Remove as representative';

  @override
  String get mandaliRemoveMember => 'Remove from mandali';

  @override
  String mandaliMadeAdmin(String name) {
    return '$name is now a representative';
  }

  @override
  String mandaliRemovedAdmin(String name) {
    return '$name is no longer a representative';
  }

  @override
  String mandaliRemovedMember(String name) {
    return 'Removed $name';
  }

  @override
  String get mandaliHandOver => 'Hand over the mandali';

  @override
  String mandaliHandOverTo(String name) {
    return 'Hand over to $name and step down';
  }

  @override
  String mandaliHandedOver(String name) {
    return 'Handed the mandali to $name';
  }

  @override
  String get mandaliLastAdminTitle => 'You are the only representative';

  @override
  String get mandaliLastAdminBody =>
      'If you leave, nobody can run this mandali — no one will be able to add a kirtan, set the order, or pause it. Make someone else a representative first, or delete the mandali.';

  @override
  String get mandaliDeleteMandali => 'Delete the mandali';

  @override
  String get mandaliDeleteConfirm =>
      'This removes the mandali, every member and the whole kirtan programme. It cannot be undone.';

  @override
  String get mandaliDeleted => 'Mandali deleted';

  @override
  String get mandaliNeedsOneAdmin =>
      'A mandali must keep at least one representative';

  @override
  String get mandaliActionFailed => 'That did not work. Please try again.';

  @override
  String get mandaliLeft => 'You have left the mandali';

  @override
  String get mandaliAdmin => 'Representative';

  @override
  String get mandaliRemove => 'Remove';

  @override
  String get mandaliSave => 'Save';

  @override
  String get mandaliCancel => 'Cancel';

  @override
  String mandaliJoined(String name) {
    return 'You joined $name';
  }

  @override
  String get mandaliNotFound => 'No mandali found with that code';

  @override
  String get mandaliScanTitle => 'Scan the QR';

  @override
  String get mandaliScanHelp => 'Point the camera at the mandali QR';

  @override
  String get mandaliJoinAction => 'Join';

  @override
  String get mandaliScanOr => 'or';

  @override
  String get mandaliCodeHelp => 'The mandali\'s 4-character code';

  @override
  String get mandaliScanCameraFailed =>
      'The camera did not open. Type the code here instead.';

  @override
  String get mandaliNeedName => 'Please write your name';

  @override
  String get mandaliVenue => 'Where';

  @override
  String get mandaliWhen => 'When';

  @override
  String get mandaliToday => 'Today';

  @override
  String get mandaliTomorrow => 'Tomorrow';

  @override
  String get mandaliChecking => 'Finding the mandali…';

  @override
  String get mandaliJoining => 'Sending…';

  @override
  String get mandaliJoinFailed =>
      'The request could not be sent. Please try again.';

  @override
  String get mandaliOffline => 'No connection — showing what was saved earlier';

  @override
  String mandaliChangeNew(String venue) {
    return 'New kirtan added — $venue';
  }

  @override
  String mandaliChangeMoved(String venue) {
    return 'Kirtan moved — $venue';
  }

  @override
  String get mandaliChangeMandir => 'This time the kirtan is at the mandir';

  @override
  String get mandaliChangeCancelled => 'A kirtan was cancelled';

  @override
  String mandaliChangeStarted(String venue) {
    return 'Kirtan has started — $venue';
  }

  @override
  String mandaliChangeMany(int count) {
    return '$count changes to the programme';
  }

  @override
  String mandaliReminderTomorrow(String venue) {
    return 'Kirtan tomorrow — $venue';
  }

  @override
  String mandaliReminderToday(String venue) {
    return 'Kirtan today — $venue';
  }

  @override
  String get mandaliNameHint => 'The name people know you by in the village';

  @override
  String get mandaliSuspend => 'Pause the mandali';

  @override
  String get mandaliSuspendReason => 'Why are you pausing?';

  @override
  String get mandaliSuspendUntil => 'Until when';

  @override
  String get mandaliSuspended => 'The mandali is paused';

  @override
  String mandaliSuspendedUntil(String date) {
    return 'Paused until $date';
  }

  @override
  String get mandaliResume => 'Start again';

  @override
  String get mandaliResumed => 'The mandali has resumed';

  @override
  String mandaliStartedNow(String venue) {
    return 'Kirtan has started — $venue';
  }

  @override
  String mandaliNextAt(String venue) {
    return 'Next week — $venue';
  }

  @override
  String get mandaliEndedNoNext => 'The kirtan has finished';

  @override
  String get mandaliTime => 'Time';

  @override
  String get mandaliDuration => 'How long';

  @override
  String mandaliHours(int hours) {
    return '$hours hours';
  }

  @override
  String get settingsAccount => 'Account';

  @override
  String get settingsReading => 'Reading';

  @override
  String get settingsAppearance => 'Appearance';

  @override
  String get settingsMore => 'More';

  @override
  String get settingsPreview => 'Preview';

  @override
  String get settingsThemeHelp => 'Light, dark, or follow the phone';

  @override
  String get settingsLanguageHelp => 'The language of the app';

  @override
  String get settingsFontHelp => 'How large the bhajan lyrics appear';

  @override
  String get adPrivacy => 'Ad privacy choices';

  @override
  String get adPrivacyHelp => 'Change what you agreed to about ads';

  @override
  String get adPrivacyFailed =>
      'Could not open this. Check your internet and try again.';

  @override
  String get settingsSources => 'Sources and credits';

  @override
  String get settingsSourcesBody =>
      'Some shlok and stotra come from Wikisource under CC BY-SA 4.0. Every bhajan page names where its text came from.';

  @override
  String get settingsSignedOutHint =>
      'Sign in to keep your bookmarks and find them on another phone';

  @override
  String settingsVersion(String version) {
    return 'Version $version';
  }

  @override
  String get settingsAnonHint =>
      'You are in a mandali but have no account. If you lose this phone or remove the app, your place in the line and any representative rights cannot be recovered. Add an account to keep them.';

  @override
  String get settingsLinkAccount => 'Add an account';

  @override
  String get settingsLinked => 'Account added — your mandali is unchanged';

  @override
  String get settingsTransferred =>
      'Signed in — your mandali moved across to this account';

  @override
  String get pocketLockTitle => 'Screen locked';

  @override
  String get pocketLockBody =>
      'Taps do nothing. Whatever is playing keeps playing — put the phone in your pocket.';

  @override
  String get pocketLockHoldToUnlock => 'Hold to unlock';

  @override
  String get pocketLockHolding => 'Keep holding…';

  @override
  String get pocketLockTapWontDoIt => 'A tap will not do it';

  @override
  String get pocketLockPuja => 'Puja vidhi';

  @override
  String get pocketLockButton => 'Lock the screen';

  @override
  String get settingsTransferPending =>
      'Signed in. Your mandali is still being moved across — it will finish next time you are online.';

  @override
  String get mandaliRsvpQuestion => 'Are you coming?';

  @override
  String get mandaliRsvpYes => 'Coming';

  @override
  String get mandaliRsvpNo => 'Not coming';

  @override
  String mandaliRsvpCount(String yes) {
    return '$yes coming';
  }

  @override
  String get mandaliRsvpNone => 'Nobody has answered yet';

  @override
  String get mandaliRsvpAtMyHouse => 'At your house this time';

  @override
  String get mandaliRsvpHostNote =>
      'The kirtan is at your house — nothing for you to answer';

  @override
  String get mandaliRsvpYou => 'You';

  @override
  String get mandaliRsvpComing => 'Coming';

  @override
  String get mandaliRsvpNotComing => 'Not coming';

  @override
  String mandaliRsvpSavedYes(String venue) {
    return 'Noted: you are going to $venue';
  }

  @override
  String mandaliRsvpSavedNo(String venue) {
    return 'Noted: you are not going to $venue';
  }

  @override
  String get mandaliMandirReason => 'Why at the mandir?';

  @override
  String get mandaliMandirReasonHint => 'For example: Ekadasi today';

  @override
  String get mandaliMandirReasonSkip => 'Skip';

  @override
  String get mandaliMandirReasonSave => 'Done';

  @override
  String get mandaliLeaveConfirmTitle => 'Leave the mandali?';

  @override
  String mandaliLeaveConfirmBody(String name) {
    return 'You will be taken out of $name. Your turn in the line goes with you and the kirtan reminders stop. Joining again needs the QR or the code.';
  }

  @override
  String mandaliRemoveConfirm(String name) {
    return 'Remove $name from the mandali? Their turn in the line goes too, and they would need the QR to join again.';
  }

  @override
  String get signInOffline =>
      'No connection. Try again once you are back online.';

  @override
  String gitaChapter(String chapter) {
    return 'Chapter $chapter';
  }

  @override
  String gitaVerseLabel(String verse) {
    return 'Verse $verse';
  }

  @override
  String gitaVerseCount(String count) {
    return '$count verses';
  }

  @override
  String get gitaSpeakerKrishna => 'Shri Krishna says to Arjuna';

  @override
  String get gitaSpeakerArjuna => 'Arjuna asks Shri Krishna';

  @override
  String get gitaSpeakerSanjaya => 'Sanjaya recounts to Dhritarashtra';

  @override
  String get gitaSpeakerDhritarashtra => 'Dhritarashtra asks Sanjaya';

  @override
  String get gitaSectionTransliteration => 'Transliteration';

  @override
  String get gitaSectionMeaning => 'Meaning in Nepali';

  @override
  String get gitaSectionExplain => 'Explanation';

  @override
  String get gitaMeaningSoon =>
      'The Nepali meaning for this verse is on its way.';

  @override
  String get gitaReadFull => 'Read in full';

  @override
  String get gitaChaptersHeading => 'Chapters';

  @override
  String get gitaOtherVerses => 'Other verses';

  @override
  String get betaBadge => 'Beta';

  @override
  String get gitaBetaNote =>
      'Gita Gyan is in beta. The verses are still being checked — tell us if you find a mistake.';

  @override
  String get pujaScreenTitle => 'Home Puja';

  @override
  String get pujaListSubtitle => 'Pujas and rituals you can perform at home';

  @override
  String get pujaTraditionNote =>
      'Puja practice varies by family tradition, region and sampradaya. What follows is a common household method — not a substitute for the full Vedic or Puranic vidhi.';

  @override
  String get pujaCategoryDaily => 'Daily puja';

  @override
  String get pujaCategoryDeity => 'Puja by deity';

  @override
  String get pujaCategoryVrat => 'Vrat and katha';

  @override
  String get pujaCategoryAartiKirtan => 'Aarti and kirtan';

  @override
  String get pujaCategoryOther => 'Other pujas';

  @override
  String get pujaSearchHint => 'Search: Shiva, tulsi, evening…';

  @override
  String get pujaSearchClear => 'Clear search';

  @override
  String pujaStepCount(String count) {
    return '$count steps';
  }

  @override
  String get pujaSectionPurpose => 'Purpose';

  @override
  String get pujaSectionBestTime => 'When to perform it';

  @override
  String get pujaSectionMaterials => 'Materials';

  @override
  String get pujaSectionPreparation => 'Preparation';

  @override
  String get pujaSectionMantras => 'Mantra japa';

  @override
  String get pujaSectionAarti => 'Aarti';

  @override
  String get pujaSectionKatha => 'Vrat katha';

  @override
  String get pujaNoPujasYet => 'No puja vidhi available yet.';

  @override
  String get pujaMantraLabel => 'Mantra';

  @override
  String pujaCopied(String title) {
    return '$title copied';
  }

  @override
  String get suggestFab => 'Suggest';

  @override
  String get suggestSheetTitle => 'Report a mistake or suggest a change';

  @override
  String suggestSheetAbout(String subject) {
    return 'About $subject';
  }

  @override
  String get suggestSheetHint =>
      'Which step, mantra or word is wrong? What should it say? How is it done in your tradition?';

  @override
  String get suggestSheetNote =>
      'This comes straight to us. It is reviewed before anything changes in the app, so you will not see it update right away.';

  @override
  String get suggestSend => 'Send';

  @override
  String get suggestThanks => 'Suggestion sent. Thank you!';

  @override
  String get suggestOffline =>
      'Suggestion saved — it will send itself once you are online.';

  @override
  String get homeTileShlok => 'Shlok collection';

  @override
  String get shlokScreenTitle => 'Shlok Collection';

  @override
  String get shlokListSubtitle => 'Sanskrit shlok and stotra, grouped by deity';

  @override
  String get shlokNoShloksYet => 'No shlok available yet.';

  @override
  String shlokCountLabel(String count) {
    return '$count shlok';
  }

  @override
  String get shlokSoonBlurb => 'A collection of Sanskrit shlok and stotra.';

  @override
  String get homeTileMantra => 'Mantra collection';

  @override
  String get mantraScreenTitle => 'Mantra Collection';

  @override
  String get mantraListSubtitle =>
      'Nitya mantras, with their meaning and how each is recited';

  @override
  String get mantraPronunciationNote =>
      'A mantra depends on being said correctly. The transliteration under each one is a guide, not a substitute for hearing it from somebody who knows it — learn the ones you intend to recite daily from an elder or a guru.';

  @override
  String get mantraNoMantrasYet => 'No mantras available yet.';

  @override
  String get mantraSectionMeaning => 'Meaning';

  @override
  String get mantraSectionPractice => 'How it is recited';

  @override
  String get mantraRomanLabel => 'Pronunciation';

  @override
  String get mantraJapLabel => 'Repetitions';

  @override
  String mantraJapCount(String count) {
    return '$count times';
  }

  @override
  String get mantraBestTimeLabel => 'When to recite';

  @override
  String get mantraBenefitLabel => 'Why it is recited';

  @override
  String mantraCountLabel(String count) {
    return '$count mantras';
  }

  @override
  String mantraCopied(String title) {
    return '$title copied';
  }

  @override
  String get mandaliEdit => 'Edit mandali';

  @override
  String get mandaliEditMember => 'Edit name';

  @override
  String get mandaliMemberName => 'Name';

  @override
  String get mandaliHousePlace => 'What their house is called (optional)';

  @override
  String get mandaliSaved => 'Saved';

  @override
  String get mandaliRsvpClear => 'Remove my answer';

  @override
  String get mandaliRsvpCleared => 'Your answer was removed';

  @override
  String get kindMantra => 'Mantra';

  @override
  String get kindPuja => 'Puja';

  @override
  String get kindGita => 'Gita';

  @override
  String get settingsNotifications => 'Notifications';

  @override
  String get dailyVerse => 'Daily Gita verse';

  @override
  String get dailyVerseHelp => 'One verse every morning at 6, Nepal time';

  @override
  String get notificationsBlocked =>
      'Notifications for this app are turned off in the phone\'s settings. Turn them on there to get the verse.';

  @override
  String get deleteAccount => 'Delete account';

  @override
  String get deleteAccountQuestion => 'Delete your account?';

  @override
  String get deleteAccountBody =>
      'This deletes your account, your bookmarks, your place and answers in your mandalis, the feedback you sent, and the record of how you used the app.\n\nWhere you are the only representative, the next member in the line takes over. A mandali with nobody else in it is deleted.\n\nThis cannot be undone.';

  @override
  String get deleteAccountWorking => 'Deleting your account…';

  @override
  String get deleteAccountDone => 'Your account has been deleted.';

  @override
  String get deleteAccountFailed =>
      'Your account could not be deleted. Check your connection and try again, or write to the address at bhajansangraha.org/privacy.';

  @override
  String get mandaliAskJoin => 'Ask to join';

  @override
  String get mandaliAskSentTitle => 'Request sent';

  @override
  String mandaliAskSentBody(String name) {
    return 'The representative of $name has to add you. The app will tell you when they do.';
  }

  @override
  String get mandaliAskSavedTitle => 'Not sent yet';

  @override
  String get mandaliAskQueued =>
      'Your request is saved on this phone. It will be sent once you are online.';

  @override
  String get mandaliOk => 'OK';

  @override
  String get mandaliWaiting => 'Waiting for the representative to add you';

  @override
  String get mandaliNotAdded =>
      'You were not added. Please speak to the representative.';

  @override
  String get mandaliHide => 'Remove from this list';

  @override
  String get mandaliCancelRequest => 'Cancel request';

  @override
  String mandaliCancelRequestBody(String name) {
    return 'You will no longer be asking to join $name.';
  }

  @override
  String get mandaliKeepWaiting => 'Keep waiting';

  @override
  String get mandaliRequests => 'Asking to join';

  @override
  String get mandaliRequestLineHelp =>
      'Whoever you add goes to the end of the line. You can move them after.';

  @override
  String get mandaliApprove => 'Add';

  @override
  String get mandaliDecline => 'Do not add';

  @override
  String mandaliDeclineQuestion(String name) {
    return 'Do not add $name to the mandali?';
  }

  @override
  String mandaliAdded(String name) {
    return '$name was added';
  }

  @override
  String mandaliAddedAt(String name, String number) {
    return '$name was added, number $number in the line';
  }

  @override
  String mandaliDeclined(String name) {
    return '$name was not added';
  }

  @override
  String get mandaliAddFailed =>
      'Could not add them. Check the internet and try again.';

  @override
  String get mandaliRequestGone =>
      'This request was already answered or cancelled';

  @override
  String mandaliRequestNotice(String name) {
    return '$name is asking to join';
  }

  @override
  String mandaliRequestNoticeMany(String count) {
    return '$count people are asking to join';
  }

  @override
  String get mandaliAddedNotice => 'You were added to the mandali';
}
