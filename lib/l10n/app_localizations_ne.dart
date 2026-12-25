// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Nepali (`ne`).
class AppLocalizationsNe extends AppLocalizations {
  AppLocalizationsNe([String locale = 'ne']) : super(locale);

  @override
  String get mandaliJoinTitle => 'मण्डलीमा जोडिनुहोस्';

  @override
  String get mandaliJoinHelp => 'QR स्क्यान गर्नुहोस् वा कोड लेख्नुहोस्';

  @override
  String get mandaliCreateTitle => 'नयाँ मण्डली बनाउनुहोस्';

  @override
  String get mandaliCreateHelp => 'आफ्नो टोल वा गाउँको भजन समूह';

  @override
  String get mandaliEmptyTitle => 'सँगै कीर्तन गरौँ';

  @override
  String get mandaliEmptyBody => 'कीर्तन कहिले र कसको घरमा छ, यहीँ हेर्नुहोस्।';

  @override
  String get mandaliNameQuestion => 'मण्डलीको नाम के हो?';

  @override
  String get mandaliNameExample => 'जस्तै: शिव भजन मण्डली';

  @override
  String get mandaliYourNameQuestion => 'तपाईंको नाम के हो?';

  @override
  String get mandaliNext => 'अर्को';

  @override
  String get mandaliBack => 'पछाडि जानुहोस्';

  @override
  String get mandaliScanChoice => 'QR स्क्यान';

  @override
  String get mandaliCodeChoice => 'कोड लेख्ने';

  @override
  String get moreFeedbackHelp => 'समस्या वा सुझाव भए हामीलाई लेख्नुहोस्';

  @override
  String get fontSmaller => 'अक्षर सानो';

  @override
  String get fontLarger => 'अक्षर ठूलो';

  @override
  String mandaliStep(String step, String total) {
    return 'चरण $step / $total';
  }

  @override
  String get pujaListenAll => 'सबै सुन्नुहोस्';

  @override
  String get pujaListenStop => 'रोक्नुहोस्';

  @override
  String get pujaListenStep => 'यो चरण सुन्नुहोस्';

  @override
  String get pujaListenMantra => 'मन्त्र वाचन सुन्नुहोस्';

  @override
  String get pujaAudioDownload => 'अफलाइनका लागि डाउनलोड';

  @override
  String get pujaAudioDownloaded => 'अडियो डाउनलोड भइसकेको छ';

  @override
  String get pujaAudioDownloading => 'डाउनलोड हुँदै…';

  @override
  String pujaAudioDownloadFailed(String count) {
    return '$count अडियो डाउनलोड हुन सकेन';
  }

  @override
  String get pujaAudioNote =>
      'निर्देशनहरू कम्प्युटर स्वरले वाचन गरेका हुन्। मन्त्रहरू मानिसले वाचन गरेको रेकर्डिङ हुन् — रेकर्डिङ भएका मन्त्रमा मात्र बजाउने बटन देखिन्छ।';

  @override
  String get appTitle => 'भजन संग्रह';

  @override
  String get noBhajansYet => 'अहिलेसम्म कुनै भजन छैन।';

  @override
  String get allCategory => 'सबै';

  @override
  String get searchHint => 'भजन, मन्त्र, पूजा, गीता खोज्नुहोस्';

  @override
  String get noResults => 'कुनै नतिजा फेला परेन।';

  @override
  String get viewModeDevanagari => 'देवनागरी';

  @override
  String get viewModeRoman => 'रोमन';

  @override
  String get viewModeBoth => 'दुवै';

  @override
  String get shareTooltip => 'साझा गर्नुहोस्';

  @override
  String get bookmarkAdd => 'बुकमार्क गर्नुहोस्';

  @override
  String get bookmarkRemove => 'बुकमार्क हटाउनुहोस्';

  @override
  String get bookmarkAdded => 'बुकमार्क थपियो';

  @override
  String get bookmarkRemoved => 'बुकमार्क हटाइयो';

  @override
  String get sourceLabel => 'स्रोत';

  @override
  String get sourceBook => 'पुस्तक:';

  @override
  String get sourceAuthor => 'लेखक:';

  @override
  String get sourcePublisher => 'प्रकाशक:';

  @override
  String get sourceYear => 'वर्ष:';

  @override
  String get sourcePage => 'पृष्ठ:';

  @override
  String get signInToSync => 'आफ्ना बुकमार्कहरू सिंक गर्न साइन इन गर्नुहोस्';

  @override
  String get signInToViewBookmarks =>
      'बुकमार्कहरू हेर्न र सिंक गर्न साइन इन गर्नुहोस्';

  @override
  String get signIn => 'साइन इन गर्नुहोस्';

  @override
  String get signOut => 'साइन आउट गर्नुहोस्';

  @override
  String get notSignedIn => 'साइन इन गरिएको छैन';

  @override
  String get signOutConfirm =>
      'तपाईंका बुकमार्कहरू यस डिभाइसमा रहनेछन् तर अब सिंक हुनेछैनन्। जारी राख्ने?';

  @override
  String get cancel => 'रद्द गर्नुहोस्';

  @override
  String signedInAndSynced(String name) {
    return '$name को रूपमा साइन इन गरियो। बुकमार्कहरू सिंक भयो।';
  }

  @override
  String get signInFailed => 'साइन इन असफल भयो। फेरि प्रयास गर्नुहोस्।';

  @override
  String get noBookmarksYet =>
      'अहिलेसम्म कुनै बुकमार्क छैन। भजन, श्लोक, मन्त्र, पूजा वा गीताको श्लोकमा बुकमार्क चिन्ह थिच्नुहोस्, र त्यो यहाँ आउनेछ।';

  @override
  String get navHome => 'गृह';

  @override
  String get navBookmarks => 'बुकमार्क';

  @override
  String get navQuotes => 'गीता';

  @override
  String get navSettings => 'सेटिङ';

  @override
  String get navBhajans => 'भजन';

  @override
  String get navMore => 'थप';

  @override
  String get homeEyebrow => 'आजको भक्ति';

  @override
  String get homeHeadline => 'आजको दैनिक पाठ';

  @override
  String get homeSubtitle => 'आजको श्लोक, भजन र आरती पढ्नुहोस्।';

  @override
  String get greetingMorning => 'शुभ बिहानी';

  @override
  String get greetingAfternoon => 'शुभ अपराह्न';

  @override
  String get greetingEvening => 'शुभ सन्ध्या';

  @override
  String get greetingNight => 'शुभ रात्री';

  @override
  String get homeTodayGyan => 'आजको ज्ञान';

  @override
  String get homeTodayBhajan => 'आजको भजन';

  @override
  String get homeNextKirtan => 'अर्को कीर्तन';

  @override
  String get homeSeeAll => 'सबै';

  @override
  String get homeModules => 'सबै सेवा';

  @override
  String get homeTileBhajans => 'भजन संग्रह';

  @override
  String get homeTilePuja => 'गृह पूजा विधि';

  @override
  String get homeTileGita => 'गीता ज्ञान';

  @override
  String get homeTileMandali => 'मेरो मण्डली';

  @override
  String get homeTileMusic => 'संगीत सिकौँ';

  @override
  String get homeTileStore => 'पूजा पसल';

  @override
  String get homeSoonBadge => 'छिट्टै';

  @override
  String homeSoonMessage(String feature) {
    return '$feature छिट्टै आउँदैछ।';
  }

  @override
  String get comingSoonHeading => 'छिट्टै आउँदैछ';

  @override
  String get comingSoonBody =>
      'हामी यो सुविधामा काम गरिरहेका छौं। तयार भएपछि यहीँ उपलब्ध हुनेछ — एप अपडेट गर्दै जानुहोस्।';

  @override
  String get comingSoonWhat => 'के के हुनेछ';

  @override
  String get pujaSoonBlurb =>
      'घरमै गर्ने दैनिक पूजा, देवता अनुसारको पूजा र विशेष पूजाको चरणबद्ध विधि — आवश्यक सामग्रीको सूची, मन्त्र र तिनको नेपाली अर्थसहित।';

  @override
  String get musicSoonBlurb =>
      'मादल, तबला र हार्मोनियम सिक्ने पाठहरू — भिडियो, अभ्यास र कीर्तनमा बजाउने ताल।';

  @override
  String get storeSoonBlurb =>
      'पूजा सामग्री, दियो, धूप, माला र वाद्ययन्त्र — घरमै मगाउन मिल्ने गरी।';

  @override
  String get moreGitaSubtitle => 'श्रीमद्‌भगवद्‌गीताका श्लोक';

  @override
  String get quotesScreenTitle => 'गीता ज्ञान';

  @override
  String get noQuotesYet => 'अहिलेसम्म कुनै वचन छैन।';

  @override
  String get copyTooltip => 'कपी गर्नुहोस्';

  @override
  String quoteCopied(String chapterVerse) {
    return '$chapterVerse कपी भयो';
  }

  @override
  String get fontSize => 'अक्षर कति ठूलो?';

  @override
  String get theme => 'एपको रङ';

  @override
  String get themeLight => 'उज्यालो';

  @override
  String get themeDark => 'अँध्यारो';

  @override
  String get themeSystem => 'फोनजस्तै';

  @override
  String get about => 'हाम्रो बारेमा';

  @override
  String get language => 'भाषा';

  @override
  String get calendar => 'पात्रो';

  @override
  String get calendarBs => 'विक्रम सम्बत्';

  @override
  String get calendarAd => 'ईसवी सन्';

  @override
  String calendarExample(String date) {
    return 'उदाहरण: $date';
  }

  @override
  String get syncFailedMessage =>
      'भजनहरू लोड गर्न सकिएन। आफ्नो इन्टरनेट जडान जाँच्नुहोस्।';

  @override
  String get refreshFailed =>
      'ताजा गर्न सकिएन। आफ्नो इन्टरनेट जडान जाँच्नुहोस्।';

  @override
  String get signedInSyncLater =>
      'साइन इन भयो। इन्टरनेट राम्रो भएपछि बुकमार्क र मण्डली आउनेछन्।';

  @override
  String get sessionLost =>
      'साइन इन हराएको छ। \"थप\" मा गएर फेरि साइन इन गर्नुहोस्।';

  @override
  String get savedWillSend =>
      'यो फोनमा सुरक्षित भयो। इन्टरनेट जोडिएपछि सबैले देख्नेछन्।';

  @override
  String get mandaliNeedMandaliName => 'कृपया मण्डलीको नाम लेख्नुहोस्';

  @override
  String get retry => 'फेरि प्रयास गर्नुहोस्';

  @override
  String syncProgress(String done, String total) {
    return '$done / $total भजन';
  }

  @override
  String get festivalHide => 'हटाउनुहोस्';

  @override
  String festivalObservance(String festivalName) {
    return 'आज $festivalName';
  }

  @override
  String festivalGreeting(String festivalName) {
    return '$festivalName को शुभकामना!';
  }

  @override
  String festivalCta(String categoryName) {
    return '$categoryName भजनहरू हेर्न ट्याप गर्नुहोस्';
  }

  @override
  String get watchOnYoutube => 'युट्युबमा हेर्नुहोस्';

  @override
  String get watchAgain => 'भिडियो फेरि हेर्नुहोस्';

  @override
  String get relatedVideo =>
      'यो मिल्दोजुल्दो अर्को भजन हो। शब्द फरक हुन सक्छन्।';

  @override
  String get playerPlay => 'बजाउनुहोस्';

  @override
  String get playerPause => 'रोक्नुहोस्';

  @override
  String get playerNext => 'अर्को भजन';

  @override
  String get playerClose => 'प्लेयर बन्द गर्नुहोस्';

  @override
  String get updateReady => 'नयाँ संस्करण तयार छ';

  @override
  String get updateInstall => 'स्थापना गर्नुहोस्';

  @override
  String get videoOfflineTitle => 'भक्ति कहिल्यै अफलाइन हुँदैन';

  @override
  String get videoOfflineBody =>
      'तपाईंको मन भगवानको भक्तिमा लीन छ, तर यो भजनको मधुर धुन सुन्न इन्टरनेट आवश्यक छ।';

  @override
  String get videoOfflineRetry => 'फेरि प्रयास गर्नुहोस्';

  @override
  String get feedbackPromptTitle => 'तपाईंलाई यो एप कस्तो लाग्यो?';

  @override
  String get feedbackPromptHint =>
      'के राम्रो लाग्यो, के सुधार्न सकिन्छ भन्नुहोस्...';

  @override
  String get feedbackSendButton => 'प्रतिक्रिया पठाउनुहोस्';

  @override
  String get feedbackLaterButton => 'पछि भन्छु';

  @override
  String get feedbackThanks => 'तपाईंको प्रतिक्रियाको लागि धन्यवाद!';

  @override
  String get giveFeedback => 'प्रतिक्रिया दिनुहोस्';

  @override
  String get mandaliTitle => 'मण्डली';

  @override
  String get mandaliNavLabel => 'मण्डली';

  @override
  String get mandaliMine => 'मेरो मण्डली';

  @override
  String get mandaliNone => 'तपाईं अहिले कुनै मण्डलीमा हुनुहुन्न';

  @override
  String get mandaliCreate => 'मण्डली बनाउनुहोस्';

  @override
  String get mandaliSignInTitle => 'मण्डली बनाउन साइन इन गर्नुहोस्';

  @override
  String get mandaliSignInWhy =>
      'तपाईंले बनाउनुभएको मण्डली तपाईंकै खातामा जोडिन्छ। साइन इन गरेपछि नयाँ फोनबाट पनि त्यही मण्डली खोल्न सकिन्छ — यो फोन हरायो वा फेरियो भने पनि मण्डली र तपाईंको प्रतिनिधि अधिकार हराउँदैन।';

  @override
  String get mandaliSignInAction => 'Google बाट साइन इन गर्नुहोस्';

  @override
  String get mandaliSignInJoinNote =>
      'मण्डलीमा जोडिन खाता चाहिँदैन। बनाउन मात्र चाहिन्छ।';

  @override
  String get mandaliJoin => 'QR स्क्यान गरी जोडिनुहोस्';

  @override
  String get mandaliJoinCode => 'कोड लेख्नुहोस्';

  @override
  String get mandaliName => 'मण्डलीको नाम';

  @override
  String get mandaliYourName => 'तपाईंको नाम';

  @override
  String get mandaliHouseLabel => 'तपाईंको घरको नाम';

  @override
  String get mandaliModeQuestion => 'कीर्तन कसरी मिलाउने?';

  @override
  String get mandaliModeLine => 'लाइन कीर्तन';

  @override
  String get mandaliModeLineHelp => 'पालैपालो एक एक घरमा';

  @override
  String get mandaliModeRandom => 'क्रम नमिलाई';

  @override
  String get mandaliModeRandomHelp => 'पालो तोकिँदैन, समय मात्र राखिन्छ';

  @override
  String get mandaliOngoing => 'अहिले कीर्तन भइरहेको';

  @override
  String get mandaliNextUp => 'अब पालो';

  @override
  String get mandaliNextWeek => 'अर्को हप्ता';

  @override
  String get mandaliNoPlan => 'अहिलेसम्म कीर्तन तय भएको छैन';

  @override
  String get mandaliAtMandir => 'मन्दिरमा';

  @override
  String get mandaliLine => 'लाइन';

  @override
  String get mandaliLineHelp => 'क्रम बदल्न तानेर सार्नुहोस्';

  @override
  String get mandaliMembers => 'सदस्यहरू';

  @override
  String get mandaliShowQr => 'जोडिनको लागि QR देखाउनुहोस्';

  @override
  String get mandaliQrHelp =>
      'जोडिन अनुरोध गर्न यो QR क्यामेराले स्क्यान गर्नुहोस्। प्रतिनिधिले थप्नुहुनेछ।';

  @override
  String get mandaliCode => 'कोड';

  @override
  String get mandaliCopyLink => 'लिंक कपी गर्नुहोस्';

  @override
  String get mandaliLinkCopied => 'लिंक कपी भयो';

  @override
  String get mandaliAddSession => 'कीर्तन थप्नुहोस्';

  @override
  String get mandaliFillWeeks => 'अर्को ८ हप्ता भरिदिनुहोस्';

  @override
  String get mandaliFilledWeeks => 'अर्को ८ हप्ता थपियो';

  @override
  String get mandaliGoToMandir => 'यसपटक मन्दिरमा';

  @override
  String get mandaliMarkOngoing => 'अहिले भइरहेको भन्नुहोस्';

  @override
  String get mandaliMarkDone => 'सकियो भन्नुहोस्';

  @override
  String get mandaliDelete => 'हटाउनुहोस्';

  @override
  String get mandaliLeave => 'मण्डली छोड्नुहोस्';

  @override
  String get mandaliAddMember => 'सदस्य थप्नुहोस्';

  @override
  String get mandaliMakeAdmin => 'प्रतिनिधि बनाउनुहोस्';

  @override
  String get mandaliRemoveAdmin => 'प्रतिनिधिबाट हटाउनुहोस्';

  @override
  String get mandaliRemoveMember => 'मण्डलीबाट हटाउनुहोस्';

  @override
  String mandaliMadeAdmin(String name) {
    return '$name अब प्रतिनिधि हुनुभयो';
  }

  @override
  String mandaliRemovedAdmin(String name) {
    return '$name अब प्रतिनिधि रहनुभएन';
  }

  @override
  String mandaliRemovedMember(String name) {
    return '$name हटाइयो';
  }

  @override
  String get mandaliHandOver => 'मण्डली जिम्मा दिनुहोस्';

  @override
  String mandaliHandOverTo(String name) {
    return '$name लाई जिम्मा दिई आफू हट्नुहोस्';
  }

  @override
  String mandaliHandedOver(String name) {
    return 'मण्डली $name लाई जिम्मा दिइयो';
  }

  @override
  String get mandaliLastAdminTitle => 'तपाईं एक्लै प्रतिनिधि हुनुहुन्छ';

  @override
  String get mandaliLastAdminBody =>
      'तपाईं हट्नुभयो भने यो मण्डली कसैले चलाउन सक्दैन — नयाँ कीर्तन थप्न, पालो मिलाउन वा रोक्न कोही हुने छैन। पहिले अरू कसैलाई प्रतिनिधि बनाउनुहोस्, वा मण्डली मेटाउनुहोस्।';

  @override
  String get mandaliDeleteMandali => 'मण्डली मेटाउनुहोस्';

  @override
  String get mandaliDeleteConfirm =>
      'यो मण्डली, सबै सदस्य र कीर्तनको सूची मेटिनेछ। यो फिर्ता आउँदैन।';

  @override
  String get mandaliDeleted => 'मण्डली मेटियो';

  @override
  String get mandaliNeedsOneAdmin => 'मण्डलीमा कम्तीमा एक प्रतिनिधि हुनुपर्छ';

  @override
  String get mandaliActionFailed => 'भयो भएन, फेरि प्रयास गर्नुहोस्';

  @override
  String get mandaliLeft => 'मण्डली छोडियो';

  @override
  String get mandaliAdmin => 'प्रतिनिधि';

  @override
  String get mandaliRemove => 'हटाउनुहोस्';

  @override
  String get mandaliSave => 'सेभ गर्नुहोस्';

  @override
  String get mandaliCancel => 'रद्द गर्नुहोस्';

  @override
  String mandaliJoined(String name) {
    return 'तपाईं $name मा जोडिनुभयो';
  }

  @override
  String get mandaliNotFound => 'त्यो कोडको मण्डली भेटिएन';

  @override
  String get mandaliScanTitle => 'QR स्क्यान गर्नुहोस्';

  @override
  String get mandaliScanHelp => 'मण्डलीको QR मा क्यामेरा देखाउनुहोस्';

  @override
  String get mandaliJoinAction => 'जोडिनुहोस्';

  @override
  String get mandaliScanOr => 'वा';

  @override
  String get mandaliCodeHelp => 'मण्डलीको ४ अक्षरको कोड';

  @override
  String get mandaliScanCameraFailed => 'क्यामेरा चलेन। यहाँ कोड लेख्नुहोस्।';

  @override
  String get mandaliNeedName => 'कृपया आफ्नो नाम लेख्नुहोस्';

  @override
  String get mandaliVenue => 'कहाँ';

  @override
  String get mandaliWhen => 'कहिले';

  @override
  String get mandaliToday => 'आज';

  @override
  String get mandaliTomorrow => 'भोलि';

  @override
  String get mandaliChecking => 'मण्डली खोजिँदै…';

  @override
  String get mandaliJoining => 'पठाउँदै…';

  @override
  String get mandaliJoinFailed => 'अनुरोध पठाउन सकिएन, फेरि प्रयास गर्नुहोस्';

  @override
  String get mandaliOffline =>
      'अहिले इन्टरनेट छैन — पहिले सुरक्षित गरिएको देखाइँदै';

  @override
  String mandaliChangeNew(String venue) {
    return 'नयाँ कीर्तन थपियो — $venue';
  }

  @override
  String mandaliChangeMoved(String venue) {
    return 'कीर्तन सारियो — $venue';
  }

  @override
  String get mandaliChangeMandir => 'यसपटक मन्दिरमा कीर्तन';

  @override
  String get mandaliChangeCancelled => 'कीर्तन रद्द भयो';

  @override
  String mandaliChangeStarted(String venue) {
    return 'कीर्तन सुरु भयो — $venue';
  }

  @override
  String mandaliChangeMany(int count) {
    return '$count वटा परिवर्तन भयो';
  }

  @override
  String mandaliReminderTomorrow(String venue) {
    return 'भोलि कीर्तन — $venue';
  }

  @override
  String mandaliReminderToday(String venue) {
    return 'आज कीर्तन — $venue';
  }

  @override
  String get mandaliNameHint => 'गाउँमा चिनिने नाम लेख्नुहोस्';

  @override
  String get mandaliSuspend => 'मण्डली केही दिन रोक्नुहोस्';

  @override
  String get mandaliSuspendReason => 'किन रोक्ने?';

  @override
  String get mandaliSuspendUntil => 'कहिलेसम्म';

  @override
  String get mandaliSuspended => 'मण्डली रोकिएको छ';

  @override
  String mandaliSuspendedUntil(String date) {
    return '$date सम्म रोकिएको';
  }

  @override
  String get mandaliResume => 'फेरि सुरु गर्नुहोस्';

  @override
  String get mandaliResumed => 'मण्डली फेरि सुरु भयो';

  @override
  String mandaliStartedNow(String venue) {
    return 'कीर्तन सुरु भयो — $venue';
  }

  @override
  String mandaliNextAt(String venue) {
    return 'अर्को हप्ता — $venue';
  }

  @override
  String get mandaliEndedNoNext => 'कीर्तन सकियो';

  @override
  String get mandaliTime => 'समय';

  @override
  String get mandaliDuration => 'कति बेर';

  @override
  String mandaliHours(int hours) {
    return '$hours घण्टा';
  }

  @override
  String get settingsAccount => 'खाता';

  @override
  String get settingsReading => 'पढाई';

  @override
  String get settingsAppearance => 'देखावट';

  @override
  String get settingsMore => 'अन्य';

  @override
  String get settingsPreview => 'नमूना';

  @override
  String get settingsThemeHelp => 'उज्यालो, अँध्यारो, वा फोनको सेटिङ अनुसार';

  @override
  String get settingsLanguageHelp => 'एपको भाषा';

  @override
  String get settingsFontHelp => 'भजनको बोल कति ठूलो देखिने';

  @override
  String get adPrivacy => 'विज्ञापन गोपनीयता';

  @override
  String get adPrivacyHelp => 'विज्ञापनबारे दिएको अनुमति बदल्नुहोस्';

  @override
  String get adPrivacyFailed =>
      'खोल्न सकिएन। इन्टरनेट जाँचेर फेरि प्रयास गर्नुहोस्।';

  @override
  String get settingsSources => 'स्रोत र श्रेय';

  @override
  String get settingsSourcesBody =>
      'केही श्लोक र स्तोत्र विकिस्रोतबाट लिइएका छन्, CC BY-SA 4.0 अनुसार। प्रत्येक भजनको पृष्ठमा त्यसको स्रोत लेखिएको छ।';

  @override
  String get settingsSignedOutHint =>
      'भजन सुरक्षित गर्न र अरू फोनमा पनि पाउन खाता जोड्नुहोस्';

  @override
  String settingsVersion(String version) {
    return 'संस्करण $version';
  }

  @override
  String get settingsAnonHint =>
      'तपाईं मण्डलीमा जोडिनुभएको छ तर खाता छैन। फोन हराए वा एप हटाए मण्डलीको पालो र प्रतिनिधिको अधिकार फिर्ता आउँदैन — खाता जोड्नुहोस्।';

  @override
  String get settingsLinkAccount => 'खाता जोड्नुहोस्';

  @override
  String get settingsLinked => 'खाता जोडियो — मण्डली उस्तै रह्यो';

  @override
  String get settingsTransferred =>
      'साइन इन फत्यो — तपाईंको मण्डली यसै खातामा सारियो';

  @override
  String get pocketLockTitle => 'स्क्रिन लक भयो';

  @override
  String get pocketLockBody =>
      'थिच्दा केही हुन्न। बजेको सामग्री बजिरहनेथ्यो — मोबाइल खल्तीमा राख्नुहोस्।';

  @override
  String get pocketLockHoldToUnlock => 'खोल्न थिचिरहनुहोस्';

  @override
  String get pocketLockHolding => 'थिचिरहनुहोस्…';

  @override
  String get pocketLockTapWontDoIt => 'केवल छुने काम गर्दैन';

  @override
  String get pocketLockPuja => 'पूजा विधि';

  @override
  String get pocketLockButton => 'स्क्रिन लक गर्नुहोस्';

  @override
  String get settingsTransferPending =>
      'साइन इन फत्यो। तपाईंको मण्डली अजै सारिने क्रममा छ — इन्टरनेट जोडियपछि पूरा हुनेछ।';

  @override
  String get mandaliRsvpQuestion => 'तपाईं आउनुहुन्छ?';

  @override
  String get mandaliRsvpYes => 'आउँछु';

  @override
  String get mandaliRsvpNo => 'आउँदिन';

  @override
  String mandaliRsvpCount(String yes) {
    return '$yes जना आउँदै';
  }

  @override
  String get mandaliRsvpNone => 'अहिलेसम्म कसैले भनेको छैन';

  @override
  String get mandaliRsvpAtMyHouse => 'यसपटक तपाईंकै घरमा';

  @override
  String get mandaliRsvpHostNote =>
      'कीर्तन तपाईंकै घरमा — तपाईंलाई सोध्नु परेन';

  @override
  String get mandaliRsvpYou => 'तपाईं';

  @override
  String get mandaliRsvpComing => 'आउने';

  @override
  String get mandaliRsvpNotComing => 'नआउने';

  @override
  String mandaliRsvpSavedYes(String venue) {
    return 'तपाईं $venue जाने भनी दर्ता भयो';
  }

  @override
  String mandaliRsvpSavedNo(String venue) {
    return 'तपाईं $venue नजाने भनी दर्ता भयो';
  }

  @override
  String get mandaliMandirReason => 'मन्दिरमा किन?';

  @override
  String get mandaliMandirReasonHint => 'जस्तै: आज एकादशी';

  @override
  String get mandaliMandirReasonSkip => 'छाड्नुहोस्';

  @override
  String get mandaliMandirReasonSave => 'ठीक छ';

  @override
  String get mandaliLeaveConfirmTitle => 'मण्डली छोड्ने?';

  @override
  String mandaliLeaveConfirmBody(String name) {
    return '$name बाट तपाईं हट्नुहुनेछ। लाइनमा तपाईंको पालो जान्छ र कीर्तनको सम्झना आउन छाड्छ। फेरि जोडिन QR वा कोड चाहिन्छ।';
  }

  @override
  String mandaliRemoveConfirm(String name) {
    return '$name लाई मण्डलीबाट हटाउने? उहाँको पालो पनि जान्छ। फेरि जोडिन QR चाहिन्छ।';
  }

  @override
  String get signInOffline => 'इन्टरनेट छैन। जोडिएपछि फेरि प्रयास गर्नुहोस्।';

  @override
  String gitaChapter(String chapter) {
    return 'अध्याय $chapter';
  }

  @override
  String gitaVerseLabel(String verse) {
    return 'श्लोक $verse';
  }

  @override
  String gitaVerseCount(String count) {
    return '$count श्लोक';
  }

  @override
  String get gitaSpeakerKrishna => 'श्रीकृष्णले अर्जुनलाई भन्नुहुन्छ';

  @override
  String get gitaSpeakerArjuna => 'अर्जुनले श्रीकृष्णलाई सोध्छन्';

  @override
  String get gitaSpeakerSanjaya => 'सञ्जयले धृतराष्ट्रलाई सुनाउँछन्';

  @override
  String get gitaSpeakerDhritarashtra => 'धृतराष्ट्रले सञ्जयलाई सोध्छन्';

  @override
  String get gitaSectionTransliteration => 'उच्चारण';

  @override
  String get gitaSectionMeaning => 'नेपाली अर्थ';

  @override
  String get gitaSectionExplain => 'व्याख्या';

  @override
  String get gitaMeaningSoon => 'यो श्लोकको नेपाली अर्थ तयार हुँदैछ।';

  @override
  String get gitaReadFull => 'पूरा पढ्नुहोस्';

  @override
  String get gitaChaptersHeading => 'अध्यायहरू';

  @override
  String get gitaOtherVerses => 'अन्य श्लोक';

  @override
  String get betaBadge => 'बिटा';

  @override
  String get gitaBetaNote =>
      'गीता ज्ञान बिटामा छ। श्लोकहरू जाँच हुँदै छन् — कतै त्रुटि भेटिएमा हामीलाई जानकारी गराउनुहोस्।';

  @override
  String get pujaScreenTitle => 'गृह पूजा';

  @override
  String get pujaListSubtitle => 'घरमै गर्न सकिने पूजा तथा धार्मिक विधिहरू';

  @override
  String get pujaTraditionNote =>
      'पूजा विधि परिवारको परम्परा, क्षेत्र र सम्प्रदायअनुसार फरक हुन सक्छ। यहाँ दिइएको सामान्य गृहस्थ पूजा पद्धति हो — सबै वैदिक वा पुराणोक्त विधिको विकल्प होइन।';

  @override
  String get pujaCategoryDaily => 'दैनिक पूजा';

  @override
  String get pujaCategoryDeity => 'देवी-देवताको पूजा';

  @override
  String get pujaCategoryVrat => 'व्रत तथा कथा';

  @override
  String get pujaCategoryAartiKirtan => 'आरती तथा कीर्तन';

  @override
  String get pujaCategoryOther => 'अन्य पूजा';

  @override
  String get pujaSearchHint => 'खोज्नुहोस्: शिव, tulsi, evening…';

  @override
  String get pujaSearchClear => 'खोज हटाउनुहोस्';

  @override
  String pujaStepCount(String count) {
    return '$count चरण';
  }

  @override
  String get pujaSectionPurpose => 'पूजाको उद्देश्य';

  @override
  String get pujaSectionBestTime => 'उपयुक्त समय';

  @override
  String get pujaSectionMaterials => 'पूजा सामग्री';

  @override
  String get pujaSectionPreparation => 'पूर्वतयारी';

  @override
  String get pujaSectionMantras => 'मन्त्र जप';

  @override
  String get pujaSectionAarti => 'आरती';

  @override
  String get pujaSectionKatha => 'व्रत कथा';

  @override
  String get pujaNoPujasYet => 'अहिलेसम्म कुनै पूजा विधि उपलब्ध छैन।';

  @override
  String get pujaMantraLabel => 'मन्त्र';

  @override
  String pujaCopied(String title) {
    return '$title कपी भयो';
  }

  @override
  String get suggestFab => 'सुझाव';

  @override
  String get suggestSheetTitle => 'त्रुटि वा सुझाव';

  @override
  String suggestSheetAbout(String subject) {
    return '$subject बारे';
  }

  @override
  String get suggestSheetHint =>
      'कुन चरण, मन्त्र वा शब्दमा त्रुटि छ? ठीक कसरी हुनुपर्छ? तपाईंको परम्परामा कसरी गरिन्छ?';

  @override
  String get suggestSheetNote =>
      'तपाईंको सुझाव सिधै हामीलाई आउँछ। जाँचपछि मात्र एपमा सुधार हुन्छ — तुरुन्तै देखिने छैन।';

  @override
  String get suggestSend => 'पठाउनुहोस्';

  @override
  String get suggestThanks => 'सुझाव पठाइयो। धन्यवाद!';

  @override
  String get suggestOffline =>
      'सुझाव सुरक्षित भयो — इन्टरनेट आएपछि आफै पठाइनेछ।';

  @override
  String get homeTileShlok => 'श्लोक सङ्ग्रह';

  @override
  String get shlokScreenTitle => 'श्लोक सङ्ग्रह';

  @override
  String get shlokListSubtitle => 'संस्कृत श्लोक र स्तोत्र — देवता अनुसार';

  @override
  String get shlokNoShloksYet => 'अहिलेसम्म कुनै श्लोक उपलब्ध छैन।';

  @override
  String shlokCountLabel(String count) {
    return '$count श्लोक';
  }

  @override
  String get shlokSoonBlurb => 'संस्कृत श्लोक र स्तोत्रहरूको सङ्ग्रह।';

  @override
  String get homeTileMantra => 'मन्त्र सङ्ग्रह';

  @override
  String get mantraScreenTitle => 'मन्त्र सङ्ग्रह';

  @override
  String get mantraListSubtitle =>
      'नित्य जप गरिने मन्त्रहरू — अर्थ र जप विधिसहित';

  @override
  String get mantraPronunciationNote =>
      'मन्त्रको शुद्ध उच्चारण महत्त्वपूर्ण मानिन्छ। तल दिइएको रोमन लिपि सहयोगका लागि मात्र हो — जान्ने व्यक्तिबाट सुनेर सिक्नुको विकल्प होइन। नित्य जप गर्ने मन्त्र घरका अग्रज वा गुरुबाट सिक्नु उत्तम हुन्छ।';

  @override
  String get mantraNoMantrasYet => 'अहिलेसम्म कुनै मन्त्र उपलब्ध छैन।';

  @override
  String get mantraSectionMeaning => 'अर्थ';

  @override
  String get mantraSectionPractice => 'जप विधि';

  @override
  String get mantraRomanLabel => 'उच्चारण';

  @override
  String get mantraJapLabel => 'जप सङ्ख्या';

  @override
  String mantraJapCount(String count) {
    return '$count पटक';
  }

  @override
  String get mantraBestTimeLabel => 'उपयुक्त समय';

  @override
  String get mantraBenefitLabel => 'किन जप गरिन्छ';

  @override
  String mantraCountLabel(String count) {
    return '$count मन्त्र';
  }

  @override
  String mantraCopied(String title) {
    return '$title कपी भयो';
  }

  @override
  String get mandaliEdit => 'मण्डली सम्पादन गर्नुहोस्';

  @override
  String get mandaliEditMember => 'नाम सच्याउनुहोस्';

  @override
  String get mandaliMemberName => 'नाम';

  @override
  String get mandaliHousePlace => 'कीर्तन हुने ठाउँ (ऐच्छिक)';

  @override
  String get mandaliSaved => 'सेभ भयो';

  @override
  String get mandaliRsvpClear => 'मेरो जवाफ हटाउनुहोस्';

  @override
  String get mandaliRsvpCleared => 'तपाईंको जवाफ हटाइयो';

  @override
  String get kindMantra => 'मन्त्र';

  @override
  String get kindPuja => 'पूजा';

  @override
  String get kindGita => 'गीता';

  @override
  String get settingsNotifications => 'सूचना';

  @override
  String get dailyVerse => 'दैनिक गीता श्लोक';

  @override
  String get dailyVerseHelp => 'हरेक बिहान ६ बजे (नेपाली समय) एउटा श्लोक';

  @override
  String get notificationsBlocked =>
      'फोनको सेटिङमा यो एपका सूचना बन्द छन्। श्लोक आउन त्यहाँ खोल्नुहोस्।';

  @override
  String get deleteAccount => 'खाता मेटाउनुहोस्';

  @override
  String get deleteAccountQuestion => 'खाता मेटाउने?';

  @override
  String get deleteAccountBody =>
      'तपाईंको खाता, बुकमार्क, मण्डलीको सदस्यता र हाजिरी जवाफ, पठाउनुभएका सुझाव र एप प्रयोगको विवरण मेटिनेछन्।\n\nतपाईं मात्र प्रतिनिधि भएको मण्डलीमा पालोको अर्को सदस्य प्रतिनिधि बन्नेछ। अरू सदस्य नभएको मण्डली मेटिनेछ।\n\nयो फिर्ता हुँदैन।';

  @override
  String get deleteAccountWorking => 'खाता मेटाउँदै…';

  @override
  String get deleteAccountDone => 'तपाईंको खाता मेटाइयो।';

  @override
  String get deleteAccountFailed =>
      'खाता मेटाउन सकिएन। इन्टरनेट हेरेर फेरि प्रयास गर्नुहोस्, वा bhajansangraha.org/privacy मा दिइएको ठेगानामा लेख्नुहोस्।';

  @override
  String get mandaliAskJoin => 'जोडिन अनुरोध गर्नुहोस्';

  @override
  String get mandaliAskSentTitle => 'अनुरोध पठाइयो';

  @override
  String mandaliAskSentBody(String name) {
    return '$name को प्रतिनिधिले तपाईंलाई थप्नुपर्छ। थपिएपछि एपले खबर गर्नेछ।';
  }

  @override
  String get mandaliAskSavedTitle => 'अझै पठाइएको छैन';

  @override
  String get mandaliAskQueued =>
      'तपाईंको अनुरोध यो फोनमा सेभ छ। इन्टरनेट आएपछि पठाइनेछ।';

  @override
  String get mandaliOk => 'हुन्छ';

  @override
  String get mandaliWaiting => 'प्रतिनिधिले थप्न बाँकी छ';

  @override
  String get mandaliNotAdded => 'तपाईंलाई थपिएन। प्रतिनिधिसँग कुरा गर्नुहोस्।';

  @override
  String get mandaliHide => 'यो सूचीबाट हटाउनुहोस्';

  @override
  String get mandaliCancelRequest => 'अनुरोध रद्द गर्नुहोस्';

  @override
  String mandaliCancelRequestBody(String name) {
    return '$name मा जोडिने तपाईंको अनुरोध हट्नेछ।';
  }

  @override
  String get mandaliKeepWaiting => 'पर्खनुहोस्';

  @override
  String get mandaliRequests => 'जोडिन अनुरोध';

  @override
  String get mandaliRequestLineHelp =>
      'थपिएको मानिस लाइनको अन्त्यमा जान्छ। पछि सार्न सकिन्छ।';

  @override
  String get mandaliApprove => 'थप्नुहोस्';

  @override
  String get mandaliDecline => 'नथप्नुहोस्';

  @override
  String mandaliDeclineQuestion(String name) {
    return '$name लाई मण्डलीमा नथप्ने?';
  }

  @override
  String mandaliAdded(String name) {
    return '$name लाई थपियो';
  }

  @override
  String mandaliAddedAt(String name, String number) {
    return '$name लाई थपियो, लाइनमा $number नम्बर';
  }

  @override
  String mandaliDeclined(String name) {
    return '$name लाई थपिएन';
  }

  @override
  String get mandaliAddFailed =>
      'थप्न सकिएन। इन्टरनेट हेरेर फेरि प्रयास गर्नुहोस्।';

  @override
  String get mandaliRequestGone =>
      'यो अनुरोधको जवाफ दिइसकिएको वा रद्द भइसकेको छ';

  @override
  String mandaliRequestNotice(String name) {
    return '$name ले जोडिन अनुरोध गर्नुभयो';
  }

  @override
  String mandaliRequestNoticeMany(String count) {
    return '$count जनाले जोडिन अनुरोध गर्नुभएको छ';
  }

  @override
  String get mandaliAddedNotice => 'तपाईंलाई मण्डलीमा थपियो';
}
