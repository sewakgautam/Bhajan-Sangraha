// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Nepali (`ne`).
class AppLocalizationsNe extends AppLocalizations {
  AppLocalizationsNe([String locale = 'ne']) : super(locale);

  @override
  String get appTitle => 'भजन संग्रह';

  @override
  String get noBhajansYet => 'अहिलेसम्म कुनै भजन छैन।';

  @override
  String get allCategory => 'सबै';

  @override
  String get searchHint => 'भजन खोज्नुहोस्...';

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
      'अहिलेसम्म कुनै बुकमार्क छैन। यहाँ सेभ गर्न कुनै पनि भजनमा ⭐ थिच्नुहोस्।';

  @override
  String get navHome => 'गृह';

  @override
  String get navBookmarks => 'बुकमार्क';

  @override
  String get navQuotes => 'गीता';

  @override
  String get navSettings => 'सेटिङ';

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
  String get fontSize => 'फन्ट साइज';

  @override
  String get theme => 'थिम';

  @override
  String get themeLight => 'उज्यालो';

  @override
  String get themeDark => 'अँध्यारो';

  @override
  String get themeSystem => 'प्रणाली';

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
  String get retry => 'फेरि प्रयास गर्नुहोस्';

  @override
  String syncProgress(String done, String total) {
    return '$done / $total भजन';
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
  String get mandaliQrHelp => 'जोडिन यो QR क्यामेराले स्क्यान गर्नुहोस्';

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
  String get mandaliJoining => 'जोडिँदै…';

  @override
  String get mandaliJoinFailed => 'जोडिन सकिएन, फेरि प्रयास गर्नुहोस्';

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
  String get settingsSwitched =>
      'यो Google खाता अर्कै हो, त्यसैले पुरानो पहिचान रहेन। मण्डलीमा फेरि जोडिनुपर्छ।';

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
  String get signInSwitchTitle => 'यो Google खाता पहिले नै छ';

  @override
  String get signInSwitchBody =>
      'यो खाता अर्कै पहिचानसँग जोडिएको छ, त्यसैले यो फोनको अहिलेको पहिचानसँग मिल्दैन। अगाडि बढ्नुभयो भने यो फोन मण्डलीबाट छुट्टिन्छ — सूचीमा तपाईंको नाम रहन्छ तर सम्पादन गर्न सकिँदैन, र तपाईं प्रतिनिधि हुनुहुन्थ्यो भने मण्डलीले प्रतिनिधि गुमाउँछ। मण्डली राख्न चाहनुहुन्छ भने रद्द गर्नुहोस्।';

  @override
  String get signInSwitchConfirm => 'जे भए पनि साइन इन गर्नुहोस्';
}
