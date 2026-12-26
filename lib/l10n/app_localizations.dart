import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ne.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ne'),
  ];

  /// No description provided for @mandaliJoinTitle.
  ///
  /// In ne, this message translates to:
  /// **'मण्डलीमा जोडिनुहोस्'**
  String get mandaliJoinTitle;

  /// No description provided for @mandaliJoinHelp.
  ///
  /// In ne, this message translates to:
  /// **'QR स्क्यान गर्नुहोस् वा कोड लेख्नुहोस्'**
  String get mandaliJoinHelp;

  /// No description provided for @mandaliCreateTitle.
  ///
  /// In ne, this message translates to:
  /// **'नयाँ मण्डली बनाउनुहोस्'**
  String get mandaliCreateTitle;

  /// No description provided for @mandaliCreateHelp.
  ///
  /// In ne, this message translates to:
  /// **'आफ्नो टोल वा गाउँको भजन समूह'**
  String get mandaliCreateHelp;

  /// No description provided for @mandaliEmptyTitle.
  ///
  /// In ne, this message translates to:
  /// **'सँगै कीर्तन गरौँ'**
  String get mandaliEmptyTitle;

  /// No description provided for @mandaliEmptyBody.
  ///
  /// In ne, this message translates to:
  /// **'कीर्तन कहिले र कसको घरमा छ, यहीँ हेर्नुहोस्।'**
  String get mandaliEmptyBody;

  /// No description provided for @mandaliNameQuestion.
  ///
  /// In ne, this message translates to:
  /// **'मण्डलीको नाम के हो?'**
  String get mandaliNameQuestion;

  /// No description provided for @mandaliNameExample.
  ///
  /// In ne, this message translates to:
  /// **'जस्तै: शिव भजन मण्डली'**
  String get mandaliNameExample;

  /// No description provided for @mandaliYourNameQuestion.
  ///
  /// In ne, this message translates to:
  /// **'तपाईंको नाम के हो?'**
  String get mandaliYourNameQuestion;

  /// No description provided for @mandaliNext.
  ///
  /// In ne, this message translates to:
  /// **'अर्को'**
  String get mandaliNext;

  /// No description provided for @mandaliBack.
  ///
  /// In ne, this message translates to:
  /// **'पछाडि जानुहोस्'**
  String get mandaliBack;

  /// No description provided for @mandaliScanChoice.
  ///
  /// In ne, this message translates to:
  /// **'QR स्क्यान'**
  String get mandaliScanChoice;

  /// No description provided for @mandaliCodeChoice.
  ///
  /// In ne, this message translates to:
  /// **'कोड लेख्ने'**
  String get mandaliCodeChoice;

  /// No description provided for @moreFeedbackHelp.
  ///
  /// In ne, this message translates to:
  /// **'समस्या वा सुझाव भए हामीलाई लेख्नुहोस्'**
  String get moreFeedbackHelp;

  /// No description provided for @fontSmaller.
  ///
  /// In ne, this message translates to:
  /// **'अक्षर सानो'**
  String get fontSmaller;

  /// No description provided for @fontLarger.
  ///
  /// In ne, this message translates to:
  /// **'अक्षर ठूलो'**
  String get fontLarger;

  /// No description provided for @mandaliStep.
  ///
  /// In ne, this message translates to:
  /// **'चरण {step} / {total}'**
  String mandaliStep(String step, String total);

  /// No description provided for @pujaListenAll.
  ///
  /// In ne, this message translates to:
  /// **'सबै सुन्नुहोस्'**
  String get pujaListenAll;

  /// No description provided for @pujaListenStop.
  ///
  /// In ne, this message translates to:
  /// **'रोक्नुहोस्'**
  String get pujaListenStop;

  /// No description provided for @pujaListenStep.
  ///
  /// In ne, this message translates to:
  /// **'यो चरण सुन्नुहोस्'**
  String get pujaListenStep;

  /// No description provided for @pujaListenMantra.
  ///
  /// In ne, this message translates to:
  /// **'मन्त्र वाचन सुन्नुहोस्'**
  String get pujaListenMantra;

  /// No description provided for @pujaAudioDownload.
  ///
  /// In ne, this message translates to:
  /// **'अफलाइनका लागि डाउनलोड'**
  String get pujaAudioDownload;

  /// No description provided for @pujaAudioDownloaded.
  ///
  /// In ne, this message translates to:
  /// **'अडियो डाउनलोड भइसकेको छ'**
  String get pujaAudioDownloaded;

  /// No description provided for @pujaAudioDownloading.
  ///
  /// In ne, this message translates to:
  /// **'डाउनलोड हुँदै…'**
  String get pujaAudioDownloading;

  /// No description provided for @pujaAudioDownloadFailed.
  ///
  /// In ne, this message translates to:
  /// **'{count} अडियो डाउनलोड हुन सकेन'**
  String pujaAudioDownloadFailed(String count);

  /// No description provided for @pujaAudioNote.
  ///
  /// In ne, this message translates to:
  /// **'निर्देशनहरू कम्प्युटर स्वरले वाचन गरेका हुन्। मन्त्रहरू मानिसले वाचन गरेको रेकर्डिङ हुन् — रेकर्डिङ भएका मन्त्रमा मात्र बजाउने बटन देखिन्छ।'**
  String get pujaAudioNote;

  /// No description provided for @appTitle.
  ///
  /// In ne, this message translates to:
  /// **'भजन संग्रह'**
  String get appTitle;

  /// No description provided for @noBhajansYet.
  ///
  /// In ne, this message translates to:
  /// **'अहिलेसम्म कुनै भजन छैन।'**
  String get noBhajansYet;

  /// No description provided for @allCategory.
  ///
  /// In ne, this message translates to:
  /// **'सबै'**
  String get allCategory;

  /// No description provided for @searchHint.
  ///
  /// In ne, this message translates to:
  /// **'भजन, मन्त्र, पूजा, गीता खोज्नुहोस्'**
  String get searchHint;

  /// No description provided for @noResults.
  ///
  /// In ne, this message translates to:
  /// **'कुनै नतिजा फेला परेन।'**
  String get noResults;

  /// No description provided for @viewModeDevanagari.
  ///
  /// In ne, this message translates to:
  /// **'देवनागरी'**
  String get viewModeDevanagari;

  /// No description provided for @viewModeRoman.
  ///
  /// In ne, this message translates to:
  /// **'रोमन'**
  String get viewModeRoman;

  /// No description provided for @viewModeBoth.
  ///
  /// In ne, this message translates to:
  /// **'दुवै'**
  String get viewModeBoth;

  /// No description provided for @shareTooltip.
  ///
  /// In ne, this message translates to:
  /// **'साझा गर्नुहोस्'**
  String get shareTooltip;

  /// No description provided for @bookmarkAdd.
  ///
  /// In ne, this message translates to:
  /// **'बुकमार्क गर्नुहोस्'**
  String get bookmarkAdd;

  /// No description provided for @bookmarkRemove.
  ///
  /// In ne, this message translates to:
  /// **'बुकमार्क हटाउनुहोस्'**
  String get bookmarkRemove;

  /// No description provided for @bookmarkAdded.
  ///
  /// In ne, this message translates to:
  /// **'बुकमार्क थपियो'**
  String get bookmarkAdded;

  /// No description provided for @bookmarkRemoved.
  ///
  /// In ne, this message translates to:
  /// **'बुकमार्क हटाइयो'**
  String get bookmarkRemoved;

  /// No description provided for @sourceLabel.
  ///
  /// In ne, this message translates to:
  /// **'स्रोत'**
  String get sourceLabel;

  /// No description provided for @sourceBook.
  ///
  /// In ne, this message translates to:
  /// **'पुस्तक:'**
  String get sourceBook;

  /// No description provided for @sourceAuthor.
  ///
  /// In ne, this message translates to:
  /// **'लेखक:'**
  String get sourceAuthor;

  /// No description provided for @sourcePublisher.
  ///
  /// In ne, this message translates to:
  /// **'प्रकाशक:'**
  String get sourcePublisher;

  /// No description provided for @sourceYear.
  ///
  /// In ne, this message translates to:
  /// **'वर्ष:'**
  String get sourceYear;

  /// No description provided for @sourcePage.
  ///
  /// In ne, this message translates to:
  /// **'पृष्ठ:'**
  String get sourcePage;

  /// No description provided for @signInToSync.
  ///
  /// In ne, this message translates to:
  /// **'आफ्ना बुकमार्कहरू सिंक गर्न साइन इन गर्नुहोस्'**
  String get signInToSync;

  /// No description provided for @signInToViewBookmarks.
  ///
  /// In ne, this message translates to:
  /// **'बुकमार्कहरू हेर्न र सिंक गर्न साइन इन गर्नुहोस्'**
  String get signInToViewBookmarks;

  /// No description provided for @signIn.
  ///
  /// In ne, this message translates to:
  /// **'साइन इन गर्नुहोस्'**
  String get signIn;

  /// No description provided for @signOut.
  ///
  /// In ne, this message translates to:
  /// **'साइन आउट गर्नुहोस्'**
  String get signOut;

  /// No description provided for @notSignedIn.
  ///
  /// In ne, this message translates to:
  /// **'साइन इन गरिएको छैन'**
  String get notSignedIn;

  /// No description provided for @signOutConfirm.
  ///
  /// In ne, this message translates to:
  /// **'तपाईंका बुकमार्कहरू यस डिभाइसमा रहनेछन् तर अब सिंक हुनेछैनन्। जारी राख्ने?'**
  String get signOutConfirm;

  /// No description provided for @cancel.
  ///
  /// In ne, this message translates to:
  /// **'रद्द गर्नुहोस्'**
  String get cancel;

  /// No description provided for @signedInAndSynced.
  ///
  /// In ne, this message translates to:
  /// **'{name} को रूपमा साइन इन गरियो। बुकमार्कहरू सिंक भयो।'**
  String signedInAndSynced(String name);

  /// No description provided for @signInFailed.
  ///
  /// In ne, this message translates to:
  /// **'साइन इन असफल भयो। फेरि प्रयास गर्नुहोस्।'**
  String get signInFailed;

  /// No description provided for @noBookmarksYet.
  ///
  /// In ne, this message translates to:
  /// **'अहिलेसम्म कुनै बुकमार्क छैन। भजन, श्लोक, मन्त्र, पूजा वा गीताको श्लोकमा बुकमार्क चिन्ह थिच्नुहोस्, र त्यो यहाँ आउनेछ।'**
  String get noBookmarksYet;

  /// No description provided for @navHome.
  ///
  /// In ne, this message translates to:
  /// **'गृह'**
  String get navHome;

  /// No description provided for @navBookmarks.
  ///
  /// In ne, this message translates to:
  /// **'बुकमार्क'**
  String get navBookmarks;

  /// No description provided for @navQuotes.
  ///
  /// In ne, this message translates to:
  /// **'गीता'**
  String get navQuotes;

  /// No description provided for @navSettings.
  ///
  /// In ne, this message translates to:
  /// **'सेटिङ'**
  String get navSettings;

  /// No description provided for @navBhajans.
  ///
  /// In ne, this message translates to:
  /// **'भजन'**
  String get navBhajans;

  /// No description provided for @navMore.
  ///
  /// In ne, this message translates to:
  /// **'थप'**
  String get navMore;

  /// No description provided for @homeEyebrow.
  ///
  /// In ne, this message translates to:
  /// **'आजको भक्ति'**
  String get homeEyebrow;

  /// No description provided for @homeHeadline.
  ///
  /// In ne, this message translates to:
  /// **'आजको दैनिक पाठ'**
  String get homeHeadline;

  /// No description provided for @homeSubtitle.
  ///
  /// In ne, this message translates to:
  /// **'आजको श्लोक, भजन र आरती पढ्नुहोस्।'**
  String get homeSubtitle;

  /// No description provided for @greetingMorning.
  ///
  /// In ne, this message translates to:
  /// **'शुभ बिहानी'**
  String get greetingMorning;

  /// No description provided for @greetingAfternoon.
  ///
  /// In ne, this message translates to:
  /// **'शुभ अपराह्न'**
  String get greetingAfternoon;

  /// No description provided for @greetingEvening.
  ///
  /// In ne, this message translates to:
  /// **'शुभ सन्ध्या'**
  String get greetingEvening;

  /// No description provided for @greetingNight.
  ///
  /// In ne, this message translates to:
  /// **'शुभ रात्री'**
  String get greetingNight;

  /// No description provided for @homeTodayGyan.
  ///
  /// In ne, this message translates to:
  /// **'आजको ज्ञान'**
  String get homeTodayGyan;

  /// No description provided for @homeTodayBhajan.
  ///
  /// In ne, this message translates to:
  /// **'आजको भजन'**
  String get homeTodayBhajan;

  /// No description provided for @homeNextKirtan.
  ///
  /// In ne, this message translates to:
  /// **'अर्को कीर्तन'**
  String get homeNextKirtan;

  /// No description provided for @homeSeeAll.
  ///
  /// In ne, this message translates to:
  /// **'सबै'**
  String get homeSeeAll;

  /// No description provided for @homeModules.
  ///
  /// In ne, this message translates to:
  /// **'सबै सेवा'**
  String get homeModules;

  /// No description provided for @homeTileBhajans.
  ///
  /// In ne, this message translates to:
  /// **'भजन संग्रह'**
  String get homeTileBhajans;

  /// No description provided for @homeTilePuja.
  ///
  /// In ne, this message translates to:
  /// **'गृह पूजा विधि'**
  String get homeTilePuja;

  /// No description provided for @homeTileGita.
  ///
  /// In ne, this message translates to:
  /// **'गीता ज्ञान'**
  String get homeTileGita;

  /// No description provided for @homeTileMandali.
  ///
  /// In ne, this message translates to:
  /// **'मेरो मण्डली'**
  String get homeTileMandali;

  /// No description provided for @homeTileMusic.
  ///
  /// In ne, this message translates to:
  /// **'संगीत सिकौँ'**
  String get homeTileMusic;

  /// No description provided for @homeTileStore.
  ///
  /// In ne, this message translates to:
  /// **'पूजा पसल'**
  String get homeTileStore;

  /// No description provided for @homeSoonBadge.
  ///
  /// In ne, this message translates to:
  /// **'छिट्टै'**
  String get homeSoonBadge;

  /// No description provided for @homeSoonMessage.
  ///
  /// In ne, this message translates to:
  /// **'{feature} छिट्टै आउँदैछ।'**
  String homeSoonMessage(String feature);

  /// No description provided for @comingSoonHeading.
  ///
  /// In ne, this message translates to:
  /// **'छिट्टै आउँदैछ'**
  String get comingSoonHeading;

  /// No description provided for @comingSoonBody.
  ///
  /// In ne, this message translates to:
  /// **'हामी यो सुविधामा काम गरिरहेका छौं। तयार भएपछि यहीँ उपलब्ध हुनेछ — एप अपडेट गर्दै जानुहोस्।'**
  String get comingSoonBody;

  /// No description provided for @comingSoonWhat.
  ///
  /// In ne, this message translates to:
  /// **'के के हुनेछ'**
  String get comingSoonWhat;

  /// No description provided for @pujaSoonBlurb.
  ///
  /// In ne, this message translates to:
  /// **'घरमै गर्ने दैनिक पूजा, देवता अनुसारको पूजा र विशेष पूजाको चरणबद्ध विधि — आवश्यक सामग्रीको सूची, मन्त्र र तिनको नेपाली अर्थसहित।'**
  String get pujaSoonBlurb;

  /// No description provided for @musicSoonBlurb.
  ///
  /// In ne, this message translates to:
  /// **'मादल, तबला र हार्मोनियम सिक्ने पाठहरू — भिडियो, अभ्यास र कीर्तनमा बजाउने ताल।'**
  String get musicSoonBlurb;

  /// No description provided for @storeSoonBlurb.
  ///
  /// In ne, this message translates to:
  /// **'पूजा सामग्री, दियो, धूप, माला र वाद्ययन्त्र — घरमै मगाउन मिल्ने गरी।'**
  String get storeSoonBlurb;

  /// No description provided for @moreGitaSubtitle.
  ///
  /// In ne, this message translates to:
  /// **'श्रीमद्‌भगवद्‌गीताका श्लोक'**
  String get moreGitaSubtitle;

  /// No description provided for @quotesScreenTitle.
  ///
  /// In ne, this message translates to:
  /// **'गीता ज्ञान'**
  String get quotesScreenTitle;

  /// No description provided for @noQuotesYet.
  ///
  /// In ne, this message translates to:
  /// **'अहिलेसम्म कुनै वचन छैन।'**
  String get noQuotesYet;

  /// No description provided for @copyTooltip.
  ///
  /// In ne, this message translates to:
  /// **'कपी गर्नुहोस्'**
  String get copyTooltip;

  /// No description provided for @quoteCopied.
  ///
  /// In ne, this message translates to:
  /// **'{chapterVerse} कपी भयो'**
  String quoteCopied(String chapterVerse);

  /// No description provided for @fontSize.
  ///
  /// In ne, this message translates to:
  /// **'अक्षर कति ठूलो?'**
  String get fontSize;

  /// No description provided for @theme.
  ///
  /// In ne, this message translates to:
  /// **'एपको रङ'**
  String get theme;

  /// No description provided for @themeLight.
  ///
  /// In ne, this message translates to:
  /// **'उज्यालो'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In ne, this message translates to:
  /// **'अँध्यारो'**
  String get themeDark;

  /// No description provided for @themeSystem.
  ///
  /// In ne, this message translates to:
  /// **'फोनजस्तै'**
  String get themeSystem;

  /// No description provided for @about.
  ///
  /// In ne, this message translates to:
  /// **'हाम्रो बारेमा'**
  String get about;

  /// No description provided for @language.
  ///
  /// In ne, this message translates to:
  /// **'भाषा'**
  String get language;

  /// Settings
  ///
  /// In ne, this message translates to:
  /// **'पात्रो'**
  String get calendar;

  /// Settings
  ///
  /// In ne, this message translates to:
  /// **'विक्रम सम्बत्'**
  String get calendarBs;

  /// Settings
  ///
  /// In ne, this message translates to:
  /// **'ईसवी सन्'**
  String get calendarAd;

  /// Settings
  ///
  /// In ne, this message translates to:
  /// **'उदाहरण: {date}'**
  String calendarExample(String date);

  /// No description provided for @syncFailedMessage.
  ///
  /// In ne, this message translates to:
  /// **'भजनहरू लोड गर्न सकिएन। आफ्नो इन्टरनेट जडान जाँच्नुहोस्।'**
  String get syncFailedMessage;

  /// No description provided for @refreshFailed.
  ///
  /// In ne, this message translates to:
  /// **'ताजा गर्न सकिएन। आफ्नो इन्टरनेट जडान जाँच्नुहोस्।'**
  String get refreshFailed;

  /// No description provided for @signedInSyncLater.
  ///
  /// In ne, this message translates to:
  /// **'साइन इन भयो। इन्टरनेट राम्रो भएपछि बुकमार्क र मण्डली आउनेछन्।'**
  String get signedInSyncLater;

  /// No description provided for @sessionLost.
  ///
  /// In ne, this message translates to:
  /// **'साइन इन हराएको छ। \"थप\" मा गएर फेरि साइन इन गर्नुहोस्।'**
  String get sessionLost;

  /// No description provided for @savedWillSend.
  ///
  /// In ne, this message translates to:
  /// **'यो फोनमा सुरक्षित भयो। इन्टरनेट जोडिएपछि सबैले देख्नेछन्।'**
  String get savedWillSend;

  /// No description provided for @mandaliNeedMandaliName.
  ///
  /// In ne, this message translates to:
  /// **'कृपया मण्डलीको नाम लेख्नुहोस्'**
  String get mandaliNeedMandaliName;

  /// No description provided for @retry.
  ///
  /// In ne, this message translates to:
  /// **'फेरि प्रयास गर्नुहोस्'**
  String get retry;

  /// Splash
  ///
  /// In ne, this message translates to:
  /// **'{done} / {total} भजन'**
  String syncProgress(String done, String total);

  /// No description provided for @festivalHide.
  ///
  /// In ne, this message translates to:
  /// **'हटाउनुहोस्'**
  String get festivalHide;

  /// A fast or rite for the dead, where a greeting would be wrong
  ///
  /// In ne, this message translates to:
  /// **'आज {festivalName}'**
  String festivalObservance(String festivalName);

  /// No description provided for @festivalGreeting.
  ///
  /// In ne, this message translates to:
  /// **'{festivalName} को शुभकामना!'**
  String festivalGreeting(String festivalName);

  /// No description provided for @festivalCta.
  ///
  /// In ne, this message translates to:
  /// **'{categoryName} भजनहरू हेर्न ट्याप गर्नुहोस्'**
  String festivalCta(String categoryName);

  /// No description provided for @watchOnYoutube.
  ///
  /// In ne, this message translates to:
  /// **'युट्युबमा हेर्नुहोस्'**
  String get watchOnYoutube;

  /// No description provided for @watchAgain.
  ///
  /// In ne, this message translates to:
  /// **'भिडियो फेरि हेर्नुहोस्'**
  String get watchAgain;

  /// No description provided for @relatedVideo.
  ///
  /// In ne, this message translates to:
  /// **'यो मिल्दोजुल्दो अर्को भजन हो। शब्द फरक हुन सक्छन्।'**
  String get relatedVideo;

  /// No description provided for @playerPlay.
  ///
  /// In ne, this message translates to:
  /// **'बजाउनुहोस्'**
  String get playerPlay;

  /// No description provided for @playerPause.
  ///
  /// In ne, this message translates to:
  /// **'रोक्नुहोस्'**
  String get playerPause;

  /// No description provided for @playerNext.
  ///
  /// In ne, this message translates to:
  /// **'अर्को भजन'**
  String get playerNext;

  /// No description provided for @playerClose.
  ///
  /// In ne, this message translates to:
  /// **'प्लेयर बन्द गर्नुहोस्'**
  String get playerClose;

  /// No description provided for @updateReady.
  ///
  /// In ne, this message translates to:
  /// **'नयाँ संस्करण तयार छ'**
  String get updateReady;

  /// No description provided for @updateInstall.
  ///
  /// In ne, this message translates to:
  /// **'स्थापना गर्नुहोस्'**
  String get updateInstall;

  /// No description provided for @videoOfflineTitle.
  ///
  /// In ne, this message translates to:
  /// **'भक्ति कहिल्यै अफलाइन हुँदैन'**
  String get videoOfflineTitle;

  /// No description provided for @videoOfflineBody.
  ///
  /// In ne, this message translates to:
  /// **'तपाईंको मन भगवानको भक्तिमा लीन छ, तर यो भजनको मधुर धुन सुन्न इन्टरनेट आवश्यक छ।'**
  String get videoOfflineBody;

  /// No description provided for @videoOfflineRetry.
  ///
  /// In ne, this message translates to:
  /// **'फेरि प्रयास गर्नुहोस्'**
  String get videoOfflineRetry;

  /// No description provided for @feedbackPromptTitle.
  ///
  /// In ne, this message translates to:
  /// **'तपाईंलाई यो एप कस्तो लाग्यो?'**
  String get feedbackPromptTitle;

  /// No description provided for @feedbackPromptHint.
  ///
  /// In ne, this message translates to:
  /// **'के राम्रो लाग्यो, के सुधार्न सकिन्छ भन्नुहोस्...'**
  String get feedbackPromptHint;

  /// No description provided for @feedbackSendButton.
  ///
  /// In ne, this message translates to:
  /// **'प्रतिक्रिया पठाउनुहोस्'**
  String get feedbackSendButton;

  /// No description provided for @feedbackLaterButton.
  ///
  /// In ne, this message translates to:
  /// **'पछि भन्छु'**
  String get feedbackLaterButton;

  /// No description provided for @feedbackThanks.
  ///
  /// In ne, this message translates to:
  /// **'तपाईंको प्रतिक्रियाको लागि धन्यवाद!'**
  String get feedbackThanks;

  /// No description provided for @giveFeedback.
  ///
  /// In ne, this message translates to:
  /// **'प्रतिक्रिया दिनुहोस्'**
  String get giveFeedback;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'मण्डली'**
  String get mandaliTitle;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'मण्डली'**
  String get mandaliNavLabel;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'मेरो मण्डली'**
  String get mandaliMine;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'तपाईं अहिले कुनै मण्डलीमा हुनुहुन्न'**
  String get mandaliNone;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'मण्डली बनाउनुहोस्'**
  String get mandaliCreate;

  /// Mandali: shown in place of the create form when there is no account
  ///
  /// In ne, this message translates to:
  /// **'मण्डली बनाउन साइन इन गर्नुहोस्'**
  String get mandaliSignInTitle;

  /// Mandali: why creating a group needs a Google account
  ///
  /// In ne, this message translates to:
  /// **'तपाईंले बनाउनुभएको मण्डली तपाईंकै खातामा जोडिन्छ। साइन इन गरेपछि नयाँ फोनबाट पनि त्यही मण्डली खोल्न सकिन्छ — यो फोन हरायो वा फेरियो भने पनि मण्डली र तपाईंको प्रतिनिधि अधिकार हराउँदैन।'**
  String get mandaliSignInWhy;

  /// Mandali: the sign-in button on the create screen
  ///
  /// In ne, this message translates to:
  /// **'Google बाट साइन इन गर्नुहोस्'**
  String get mandaliSignInAction;

  /// Mandali: reassurance that joining stays open to everyone
  ///
  /// In ne, this message translates to:
  /// **'मण्डलीमा जोडिन खाता चाहिँदैन। बनाउन मात्र चाहिन्छ।'**
  String get mandaliSignInJoinNote;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'QR स्क्यान गरी जोडिनुहोस्'**
  String get mandaliJoin;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'कोड लेख्नुहोस्'**
  String get mandaliJoinCode;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'मण्डलीको नाम'**
  String get mandaliName;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'तपाईंको नाम'**
  String get mandaliYourName;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'तपाईंको घरको नाम'**
  String get mandaliHouseLabel;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'कीर्तन कसरी मिलाउने?'**
  String get mandaliModeQuestion;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'लाइन कीर्तन'**
  String get mandaliModeLine;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'पालैपालो एक एक घरमा'**
  String get mandaliModeLineHelp;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'क्रम नमिलाई'**
  String get mandaliModeRandom;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'पालो तोकिँदैन, समय मात्र राखिन्छ'**
  String get mandaliModeRandomHelp;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'अहिले कीर्तन भइरहेको'**
  String get mandaliOngoing;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'अब पालो'**
  String get mandaliNextUp;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'अर्को हप्ता'**
  String get mandaliNextWeek;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'अहिलेसम्म कीर्तन तय भएको छैन'**
  String get mandaliNoPlan;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'मन्दिरमा'**
  String get mandaliAtMandir;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'लाइन'**
  String get mandaliLine;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'क्रम बदल्न तानेर सार्नुहोस्'**
  String get mandaliLineHelp;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'सदस्यहरू'**
  String get mandaliMembers;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'जोडिनको लागि QR देखाउनुहोस्'**
  String get mandaliShowQr;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'जोडिन अनुरोध गर्न यो QR क्यामेराले स्क्यान गर्नुहोस्। प्रतिनिधिले थप्नुहुनेछ।'**
  String get mandaliQrHelp;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'कोड'**
  String get mandaliCode;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'लिंक कपी गर्नुहोस्'**
  String get mandaliCopyLink;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'लिंक कपी भयो'**
  String get mandaliLinkCopied;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'कीर्तन थप्नुहोस्'**
  String get mandaliAddSession;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'अर्को ८ हप्ता भरिदिनुहोस्'**
  String get mandaliFillWeeks;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'अर्को ८ हप्ता थपियो'**
  String get mandaliFilledWeeks;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'यसपटक मन्दिरमा'**
  String get mandaliGoToMandir;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'अहिले भइरहेको भन्नुहोस्'**
  String get mandaliMarkOngoing;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'सकियो भन्नुहोस्'**
  String get mandaliMarkDone;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'हटाउनुहोस्'**
  String get mandaliDelete;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'मण्डली छोड्नुहोस्'**
  String get mandaliLeave;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'सदस्य थप्नुहोस्'**
  String get mandaliAddMember;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'प्रतिनिधि बनाउनुहोस्'**
  String get mandaliMakeAdmin;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'प्रतिनिधिबाट हटाउनुहोस्'**
  String get mandaliRemoveAdmin;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'मण्डलीबाट हटाउनुहोस्'**
  String get mandaliRemoveMember;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'{name} अब प्रतिनिधि हुनुभयो'**
  String mandaliMadeAdmin(String name);

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'{name} अब प्रतिनिधि रहनुभएन'**
  String mandaliRemovedAdmin(String name);

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'{name} हटाइयो'**
  String mandaliRemovedMember(String name);

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'मण्डली जिम्मा दिनुहोस्'**
  String get mandaliHandOver;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'{name} लाई जिम्मा दिई आफू हट्नुहोस्'**
  String mandaliHandOverTo(String name);

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'मण्डली {name} लाई जिम्मा दिइयो'**
  String mandaliHandedOver(String name);

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'तपाईं एक्लै प्रतिनिधि हुनुहुन्छ'**
  String get mandaliLastAdminTitle;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'तपाईं हट्नुभयो भने यो मण्डली कसैले चलाउन सक्दैन — नयाँ कीर्तन थप्न, पालो मिलाउन वा रोक्न कोही हुने छैन। पहिले अरू कसैलाई प्रतिनिधि बनाउनुहोस्, वा मण्डली मेटाउनुहोस्।'**
  String get mandaliLastAdminBody;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'मण्डली मेटाउनुहोस्'**
  String get mandaliDeleteMandali;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'यो मण्डली, सबै सदस्य र कीर्तनको सूची मेटिनेछ। यो फिर्ता आउँदैन।'**
  String get mandaliDeleteConfirm;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'मण्डली मेटियो'**
  String get mandaliDeleted;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'मण्डलीमा कम्तीमा एक प्रतिनिधि हुनुपर्छ'**
  String get mandaliNeedsOneAdmin;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'भयो भएन, फेरि प्रयास गर्नुहोस्'**
  String get mandaliActionFailed;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'मण्डली छोडियो'**
  String get mandaliLeft;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'प्रतिनिधि'**
  String get mandaliAdmin;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'हटाउनुहोस्'**
  String get mandaliRemove;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'सेभ गर्नुहोस्'**
  String get mandaliSave;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'रद्द गर्नुहोस्'**
  String get mandaliCancel;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'तपाईं {name} मा जोडिनुभयो'**
  String mandaliJoined(String name);

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'त्यो कोडको मण्डली भेटिएन'**
  String get mandaliNotFound;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'QR स्क्यान गर्नुहोस्'**
  String get mandaliScanTitle;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'मण्डलीको QR मा क्यामेरा देखाउनुहोस्'**
  String get mandaliScanHelp;

  /// No description provided for @mandaliJoinAction.
  ///
  /// In ne, this message translates to:
  /// **'जोडिनुहोस्'**
  String get mandaliJoinAction;

  /// No description provided for @mandaliScanOr.
  ///
  /// In ne, this message translates to:
  /// **'वा'**
  String get mandaliScanOr;

  /// No description provided for @mandaliCodeHelp.
  ///
  /// In ne, this message translates to:
  /// **'मण्डलीको ४ अक्षरको कोड'**
  String get mandaliCodeHelp;

  /// No description provided for @mandaliScanCameraFailed.
  ///
  /// In ne, this message translates to:
  /// **'क्यामेरा चलेन। यहाँ कोड लेख्नुहोस्।'**
  String get mandaliScanCameraFailed;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'कृपया आफ्नो नाम लेख्नुहोस्'**
  String get mandaliNeedName;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'कहाँ'**
  String get mandaliVenue;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'कहिले'**
  String get mandaliWhen;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'आज'**
  String get mandaliToday;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'भोलि'**
  String get mandaliTomorrow;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'मण्डली खोजिँदै…'**
  String get mandaliChecking;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'पठाउँदै…'**
  String get mandaliJoining;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'अनुरोध पठाउन सकिएन, फेरि प्रयास गर्नुहोस्'**
  String get mandaliJoinFailed;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'अहिले इन्टरनेट छैन — पहिले सुरक्षित गरिएको देखाइँदै'**
  String get mandaliOffline;

  /// Mandali notifications
  ///
  /// In ne, this message translates to:
  /// **'नयाँ कीर्तन थपियो — {venue}'**
  String mandaliChangeNew(String venue);

  /// Mandali notifications
  ///
  /// In ne, this message translates to:
  /// **'कीर्तन सारियो — {venue}'**
  String mandaliChangeMoved(String venue);

  /// Mandali notifications
  ///
  /// In ne, this message translates to:
  /// **'यसपटक मन्दिरमा कीर्तन'**
  String get mandaliChangeMandir;

  /// Mandali notifications
  ///
  /// In ne, this message translates to:
  /// **'कीर्तन रद्द भयो'**
  String get mandaliChangeCancelled;

  /// Mandali notifications
  ///
  /// In ne, this message translates to:
  /// **'कीर्तन सुरु भयो — {venue}'**
  String mandaliChangeStarted(String venue);

  /// Mandali notifications
  ///
  /// In ne, this message translates to:
  /// **'{count} वटा परिवर्तन भयो'**
  String mandaliChangeMany(int count);

  /// Mandali notifications
  ///
  /// In ne, this message translates to:
  /// **'भोलि कीर्तन — {venue}'**
  String mandaliReminderTomorrow(String venue);

  /// Mandali notifications
  ///
  /// In ne, this message translates to:
  /// **'आज कीर्तन — {venue}'**
  String mandaliReminderToday(String venue);

  /// Mandali notifications
  ///
  /// In ne, this message translates to:
  /// **'गाउँमा चिनिने नाम लेख्नुहोस्'**
  String get mandaliNameHint;

  /// Mandali
  ///
  /// In ne, this message translates to:
  /// **'मण्डली केही दिन रोक्नुहोस्'**
  String get mandaliSuspend;

  /// Mandali
  ///
  /// In ne, this message translates to:
  /// **'किन रोक्ने?'**
  String get mandaliSuspendReason;

  /// Mandali
  ///
  /// In ne, this message translates to:
  /// **'कहिलेसम्म'**
  String get mandaliSuspendUntil;

  /// Mandali
  ///
  /// In ne, this message translates to:
  /// **'मण्डली रोकिएको छ'**
  String get mandaliSuspended;

  /// Mandali
  ///
  /// In ne, this message translates to:
  /// **'{date} सम्म रोकिएको'**
  String mandaliSuspendedUntil(String date);

  /// Mandali
  ///
  /// In ne, this message translates to:
  /// **'फेरि सुरु गर्नुहोस्'**
  String get mandaliResume;

  /// Mandali
  ///
  /// In ne, this message translates to:
  /// **'मण्डली फेरि सुरु भयो'**
  String get mandaliResumed;

  /// Mandali
  ///
  /// In ne, this message translates to:
  /// **'कीर्तन सुरु भयो — {venue}'**
  String mandaliStartedNow(String venue);

  /// Mandali
  ///
  /// In ne, this message translates to:
  /// **'अर्को हप्ता — {venue}'**
  String mandaliNextAt(String venue);

  /// Mandali
  ///
  /// In ne, this message translates to:
  /// **'कीर्तन सकियो'**
  String get mandaliEndedNoNext;

  /// Mandali
  ///
  /// In ne, this message translates to:
  /// **'समय'**
  String get mandaliTime;

  /// Mandali
  ///
  /// In ne, this message translates to:
  /// **'कति बेर'**
  String get mandaliDuration;

  /// Mandali
  ///
  /// In ne, this message translates to:
  /// **'{hours} घण्टा'**
  String mandaliHours(int hours);

  /// Settings
  ///
  /// In ne, this message translates to:
  /// **'खाता'**
  String get settingsAccount;

  /// Settings
  ///
  /// In ne, this message translates to:
  /// **'पढाई'**
  String get settingsReading;

  /// Settings
  ///
  /// In ne, this message translates to:
  /// **'देखावट'**
  String get settingsAppearance;

  /// Settings
  ///
  /// In ne, this message translates to:
  /// **'अन्य'**
  String get settingsMore;

  /// Settings
  ///
  /// In ne, this message translates to:
  /// **'नमूना'**
  String get settingsPreview;

  /// Settings
  ///
  /// In ne, this message translates to:
  /// **'उज्यालो, अँध्यारो, वा फोनको सेटिङ अनुसार'**
  String get settingsThemeHelp;

  /// Settings
  ///
  /// In ne, this message translates to:
  /// **'एपको भाषा'**
  String get settingsLanguageHelp;

  /// Settings
  ///
  /// In ne, this message translates to:
  /// **'भजनको बोल कति ठूलो देखिने'**
  String get settingsFontHelp;

  /// Settings
  ///
  /// In ne, this message translates to:
  /// **'विज्ञापन गोपनीयता'**
  String get adPrivacy;

  /// Settings
  ///
  /// In ne, this message translates to:
  /// **'विज्ञापनबारे दिएको अनुमति बदल्नुहोस्'**
  String get adPrivacyHelp;

  /// Settings
  ///
  /// In ne, this message translates to:
  /// **'खोल्न सकिएन। इन्टरनेट जाँचेर फेरि प्रयास गर्नुहोस्।'**
  String get adPrivacyFailed;

  /// Settings
  ///
  /// In ne, this message translates to:
  /// **'स्रोत र श्रेय'**
  String get settingsSources;

  /// Settings
  ///
  /// In ne, this message translates to:
  /// **'केही श्लोक र स्तोत्र विकिस्रोतबाट लिइएका छन्, CC BY-SA 4.0 अनुसार। प्रत्येक भजनको पृष्ठमा त्यसको स्रोत लेखिएको छ।'**
  String get settingsSourcesBody;

  /// Settings
  ///
  /// In ne, this message translates to:
  /// **'भजन सुरक्षित गर्न र अरू फोनमा पनि पाउन खाता जोड्नुहोस्'**
  String get settingsSignedOutHint;

  /// Settings
  ///
  /// In ne, this message translates to:
  /// **'संस्करण {version}'**
  String settingsVersion(String version);

  /// Settings
  ///
  /// In ne, this message translates to:
  /// **'तपाईं मण्डलीमा जोडिनुभएको छ तर खाता छैन। फोन हराए वा एप हटाए मण्डलीको पालो र प्रतिनिधिको अधिकार फिर्ता आउँदैन — खाता जोड्नुहोस्।'**
  String get settingsAnonHint;

  /// Settings
  ///
  /// In ne, this message translates to:
  /// **'खाता जोड्नुहोस्'**
  String get settingsLinkAccount;

  /// Settings
  ///
  /// In ne, this message translates to:
  /// **'खाता जोडियो — मण्डली उस्तै रह्यो'**
  String get settingsLinked;

  /// No description provided for @settingsTransferred.
  ///
  /// In ne, this message translates to:
  /// **'साइन इन फत्यो — तपाईंको मण्डली यसै खातामा सारियो'**
  String get settingsTransferred;

  /// No description provided for @pocketLockTitle.
  ///
  /// In ne, this message translates to:
  /// **'स्क्रिन लक भयो'**
  String get pocketLockTitle;

  /// No description provided for @pocketLockBody.
  ///
  /// In ne, this message translates to:
  /// **'थिच्दा केही हुन्न। बजेको सामग्री बजिरहनेथ्यो — मोबाइल खल्तीमा राख्नुहोस्।'**
  String get pocketLockBody;

  /// No description provided for @pocketLockHoldToUnlock.
  ///
  /// In ne, this message translates to:
  /// **'खोल्न थिचिरहनुहोस्'**
  String get pocketLockHoldToUnlock;

  /// No description provided for @pocketLockHolding.
  ///
  /// In ne, this message translates to:
  /// **'थिचिरहनुहोस्…'**
  String get pocketLockHolding;

  /// No description provided for @pocketLockTapWontDoIt.
  ///
  /// In ne, this message translates to:
  /// **'केवल छुने काम गर्दैन'**
  String get pocketLockTapWontDoIt;

  /// No description provided for @pocketLockPuja.
  ///
  /// In ne, this message translates to:
  /// **'पूजा विधि'**
  String get pocketLockPuja;

  /// No description provided for @pocketLockButton.
  ///
  /// In ne, this message translates to:
  /// **'स्क्रिन लक गर्नुहोस्'**
  String get pocketLockButton;

  /// No description provided for @settingsTransferPending.
  ///
  /// In ne, this message translates to:
  /// **'साइन इन फत्यो। तपाईंको मण्डली अजै सारिने क्रममा छ — इन्टरनेट जोडियपछि पूरा हुनेछ।'**
  String get settingsTransferPending;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'तपाईं आउनुहुन्छ?'**
  String get mandaliRsvpQuestion;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'आउँछु'**
  String get mandaliRsvpYes;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'आउँदिन'**
  String get mandaliRsvpNo;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'{yes} जना आउँदै'**
  String mandaliRsvpCount(String yes);

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'अहिलेसम्म कसैले भनेको छैन'**
  String get mandaliRsvpNone;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'यसपटक तपाईंकै घरमा'**
  String get mandaliRsvpAtMyHouse;

  /// No description provided for @mandaliRsvpHostNote.
  ///
  /// In ne, this message translates to:
  /// **'कीर्तन तपाईंकै घरमा — तपाईंलाई सोध्नु परेन'**
  String get mandaliRsvpHostNote;

  /// No description provided for @mandaliRsvpYou.
  ///
  /// In ne, this message translates to:
  /// **'तपाईं'**
  String get mandaliRsvpYou;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'आउने'**
  String get mandaliRsvpComing;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'नआउने'**
  String get mandaliRsvpNotComing;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'तपाईं {venue} जाने भनी दर्ता भयो'**
  String mandaliRsvpSavedYes(String venue);

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'तपाईं {venue} नजाने भनी दर्ता भयो'**
  String mandaliRsvpSavedNo(String venue);

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'मन्दिरमा किन?'**
  String get mandaliMandirReason;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'जस्तै: आज एकादशी'**
  String get mandaliMandirReasonHint;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'छाड्नुहोस्'**
  String get mandaliMandirReasonSkip;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'ठीक छ'**
  String get mandaliMandirReasonSave;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'मण्डली छोड्ने?'**
  String get mandaliLeaveConfirmTitle;

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'{name} बाट तपाईं हट्नुहुनेछ। लाइनमा तपाईंको पालो जान्छ र कीर्तनको सम्झना आउन छाड्छ। फेरि जोडिन QR वा कोड चाहिन्छ।'**
  String mandaliLeaveConfirmBody(String name);

  /// Mandali feature
  ///
  /// In ne, this message translates to:
  /// **'{name} लाई मण्डलीबाट हटाउने? उहाँको पालो पनि जान्छ। फेरि जोडिन QR चाहिन्छ।'**
  String mandaliRemoveConfirm(String name);

  /// Sign in
  ///
  /// In ne, this message translates to:
  /// **'इन्टरनेट छैन। जोडिएपछि फेरि प्रयास गर्नुहोस्।'**
  String get signInOffline;

  /// No description provided for @gitaChapter.
  ///
  /// In ne, this message translates to:
  /// **'अध्याय {chapter}'**
  String gitaChapter(String chapter);

  /// No description provided for @gitaVerseLabel.
  ///
  /// In ne, this message translates to:
  /// **'श्लोक {verse}'**
  String gitaVerseLabel(String verse);

  /// No description provided for @gitaVerseCount.
  ///
  /// In ne, this message translates to:
  /// **'{count} श्लोक'**
  String gitaVerseCount(String count);

  /// No description provided for @gitaSpeakerKrishna.
  ///
  /// In ne, this message translates to:
  /// **'श्रीकृष्णले अर्जुनलाई भन्नुहुन्छ'**
  String get gitaSpeakerKrishna;

  /// No description provided for @gitaSpeakerArjuna.
  ///
  /// In ne, this message translates to:
  /// **'अर्जुनले श्रीकृष्णलाई सोध्छन्'**
  String get gitaSpeakerArjuna;

  /// No description provided for @gitaSpeakerSanjaya.
  ///
  /// In ne, this message translates to:
  /// **'सञ्जयले धृतराष्ट्रलाई सुनाउँछन्'**
  String get gitaSpeakerSanjaya;

  /// No description provided for @gitaSpeakerDhritarashtra.
  ///
  /// In ne, this message translates to:
  /// **'धृतराष्ट्रले सञ्जयलाई सोध्छन्'**
  String get gitaSpeakerDhritarashtra;

  /// No description provided for @gitaSectionTransliteration.
  ///
  /// In ne, this message translates to:
  /// **'उच्चारण'**
  String get gitaSectionTransliteration;

  /// No description provided for @gitaSectionMeaning.
  ///
  /// In ne, this message translates to:
  /// **'नेपाली अर्थ'**
  String get gitaSectionMeaning;

  /// No description provided for @gitaSectionExplain.
  ///
  /// In ne, this message translates to:
  /// **'व्याख्या'**
  String get gitaSectionExplain;

  /// No description provided for @gitaMeaningSoon.
  ///
  /// In ne, this message translates to:
  /// **'यो श्लोकको नेपाली अर्थ तयार हुँदैछ।'**
  String get gitaMeaningSoon;

  /// No description provided for @gitaReadFull.
  ///
  /// In ne, this message translates to:
  /// **'पूरा पढ्नुहोस्'**
  String get gitaReadFull;

  /// No description provided for @gitaChaptersHeading.
  ///
  /// In ne, this message translates to:
  /// **'अध्यायहरू'**
  String get gitaChaptersHeading;

  /// No description provided for @gitaOtherVerses.
  ///
  /// In ne, this message translates to:
  /// **'अन्य श्लोक'**
  String get gitaOtherVerses;

  /// No description provided for @betaBadge.
  ///
  /// In ne, this message translates to:
  /// **'बिटा'**
  String get betaBadge;

  /// No description provided for @gitaBetaNote.
  ///
  /// In ne, this message translates to:
  /// **'गीता ज्ञान बिटामा छ। श्लोकहरू जाँच हुँदै छन् — कतै त्रुटि भेटिएमा हामीलाई जानकारी गराउनुहोस्।'**
  String get gitaBetaNote;

  /// No description provided for @pujaScreenTitle.
  ///
  /// In ne, this message translates to:
  /// **'गृह पूजा'**
  String get pujaScreenTitle;

  /// No description provided for @pujaListSubtitle.
  ///
  /// In ne, this message translates to:
  /// **'घरमै गर्न सकिने पूजा तथा धार्मिक विधिहरू'**
  String get pujaListSubtitle;

  /// No description provided for @pujaTraditionNote.
  ///
  /// In ne, this message translates to:
  /// **'पूजा विधि परिवारको परम्परा, क्षेत्र र सम्प्रदायअनुसार फरक हुन सक्छ। यहाँ दिइएको सामान्य गृहस्थ पूजा पद्धति हो — सबै वैदिक वा पुराणोक्त विधिको विकल्प होइन।'**
  String get pujaTraditionNote;

  /// No description provided for @pujaCategoryDaily.
  ///
  /// In ne, this message translates to:
  /// **'दैनिक पूजा'**
  String get pujaCategoryDaily;

  /// No description provided for @pujaCategoryDeity.
  ///
  /// In ne, this message translates to:
  /// **'देवी-देवताको पूजा'**
  String get pujaCategoryDeity;

  /// No description provided for @pujaCategoryVrat.
  ///
  /// In ne, this message translates to:
  /// **'व्रत तथा कथा'**
  String get pujaCategoryVrat;

  /// No description provided for @pujaCategoryAartiKirtan.
  ///
  /// In ne, this message translates to:
  /// **'आरती तथा कीर्तन'**
  String get pujaCategoryAartiKirtan;

  /// No description provided for @pujaCategoryOther.
  ///
  /// In ne, this message translates to:
  /// **'अन्य पूजा'**
  String get pujaCategoryOther;

  /// No description provided for @pujaSearchHint.
  ///
  /// In ne, this message translates to:
  /// **'खोज्नुहोस्: शिव, tulsi, evening…'**
  String get pujaSearchHint;

  /// No description provided for @pujaSearchClear.
  ///
  /// In ne, this message translates to:
  /// **'खोज हटाउनुहोस्'**
  String get pujaSearchClear;

  /// No description provided for @pujaStepCount.
  ///
  /// In ne, this message translates to:
  /// **'{count} चरण'**
  String pujaStepCount(String count);

  /// No description provided for @pujaSectionPurpose.
  ///
  /// In ne, this message translates to:
  /// **'पूजाको उद्देश्य'**
  String get pujaSectionPurpose;

  /// No description provided for @pujaSectionBestTime.
  ///
  /// In ne, this message translates to:
  /// **'उपयुक्त समय'**
  String get pujaSectionBestTime;

  /// No description provided for @pujaSectionMaterials.
  ///
  /// In ne, this message translates to:
  /// **'पूजा सामग्री'**
  String get pujaSectionMaterials;

  /// No description provided for @pujaSectionPreparation.
  ///
  /// In ne, this message translates to:
  /// **'पूर्वतयारी'**
  String get pujaSectionPreparation;

  /// No description provided for @pujaSectionMantras.
  ///
  /// In ne, this message translates to:
  /// **'मन्त्र जप'**
  String get pujaSectionMantras;

  /// No description provided for @pujaSectionAarti.
  ///
  /// In ne, this message translates to:
  /// **'आरती'**
  String get pujaSectionAarti;

  /// No description provided for @pujaSectionKatha.
  ///
  /// In ne, this message translates to:
  /// **'व्रत कथा'**
  String get pujaSectionKatha;

  /// No description provided for @pujaNoPujasYet.
  ///
  /// In ne, this message translates to:
  /// **'अहिलेसम्म कुनै पूजा विधि उपलब्ध छैन।'**
  String get pujaNoPujasYet;

  /// No description provided for @pujaMantraLabel.
  ///
  /// In ne, this message translates to:
  /// **'मन्त्र'**
  String get pujaMantraLabel;

  /// No description provided for @pujaCopied.
  ///
  /// In ne, this message translates to:
  /// **'{title} कपी भयो'**
  String pujaCopied(String title);

  /// No description provided for @suggestFab.
  ///
  /// In ne, this message translates to:
  /// **'सुझाव'**
  String get suggestFab;

  /// No description provided for @suggestSheetTitle.
  ///
  /// In ne, this message translates to:
  /// **'त्रुटि वा सुझाव'**
  String get suggestSheetTitle;

  /// No description provided for @suggestSheetAbout.
  ///
  /// In ne, this message translates to:
  /// **'{subject} बारे'**
  String suggestSheetAbout(String subject);

  /// No description provided for @suggestSheetHint.
  ///
  /// In ne, this message translates to:
  /// **'कुन चरण, मन्त्र वा शब्दमा त्रुटि छ? ठीक कसरी हुनुपर्छ? तपाईंको परम्परामा कसरी गरिन्छ?'**
  String get suggestSheetHint;

  /// No description provided for @suggestSheetNote.
  ///
  /// In ne, this message translates to:
  /// **'तपाईंको सुझाव सिधै हामीलाई आउँछ। जाँचपछि मात्र एपमा सुधार हुन्छ — तुरुन्तै देखिने छैन।'**
  String get suggestSheetNote;

  /// No description provided for @suggestSend.
  ///
  /// In ne, this message translates to:
  /// **'पठाउनुहोस्'**
  String get suggestSend;

  /// No description provided for @suggestThanks.
  ///
  /// In ne, this message translates to:
  /// **'सुझाव पठाइयो। धन्यवाद!'**
  String get suggestThanks;

  /// No description provided for @suggestOffline.
  ///
  /// In ne, this message translates to:
  /// **'सुझाव सुरक्षित भयो — इन्टरनेट आएपछि आफै पठाइनेछ।'**
  String get suggestOffline;

  /// No description provided for @homeTileShlok.
  ///
  /// In ne, this message translates to:
  /// **'श्लोक सङ्ग्रह'**
  String get homeTileShlok;

  /// No description provided for @shlokScreenTitle.
  ///
  /// In ne, this message translates to:
  /// **'श्लोक सङ्ग्रह'**
  String get shlokScreenTitle;

  /// No description provided for @shlokListSubtitle.
  ///
  /// In ne, this message translates to:
  /// **'संस्कृत श्लोक र स्तोत्र — देवता अनुसार'**
  String get shlokListSubtitle;

  /// No description provided for @shlokNoShloksYet.
  ///
  /// In ne, this message translates to:
  /// **'अहिलेसम्म कुनै श्लोक उपलब्ध छैन।'**
  String get shlokNoShloksYet;

  /// No description provided for @shlokCountLabel.
  ///
  /// In ne, this message translates to:
  /// **'{count} श्लोक'**
  String shlokCountLabel(String count);

  /// No description provided for @shlokSoonBlurb.
  ///
  /// In ne, this message translates to:
  /// **'संस्कृत श्लोक र स्तोत्रहरूको सङ्ग्रह।'**
  String get shlokSoonBlurb;

  /// No description provided for @homeTileMantra.
  ///
  /// In ne, this message translates to:
  /// **'मन्त्र सङ्ग्रह'**
  String get homeTileMantra;

  /// No description provided for @mantraScreenTitle.
  ///
  /// In ne, this message translates to:
  /// **'मन्त्र सङ्ग्रह'**
  String get mantraScreenTitle;

  /// No description provided for @mantraListSubtitle.
  ///
  /// In ne, this message translates to:
  /// **'नित्य जप गरिने मन्त्रहरू — अर्थ र जप विधिसहित'**
  String get mantraListSubtitle;

  /// No description provided for @mantraPronunciationNote.
  ///
  /// In ne, this message translates to:
  /// **'मन्त्रको शुद्ध उच्चारण महत्त्वपूर्ण मानिन्छ। तल दिइएको रोमन लिपि सहयोगका लागि मात्र हो — जान्ने व्यक्तिबाट सुनेर सिक्नुको विकल्प होइन। नित्य जप गर्ने मन्त्र घरका अग्रज वा गुरुबाट सिक्नु उत्तम हुन्छ।'**
  String get mantraPronunciationNote;

  /// No description provided for @mantraNoMantrasYet.
  ///
  /// In ne, this message translates to:
  /// **'अहिलेसम्म कुनै मन्त्र उपलब्ध छैन।'**
  String get mantraNoMantrasYet;

  /// No description provided for @mantraSectionMeaning.
  ///
  /// In ne, this message translates to:
  /// **'अर्थ'**
  String get mantraSectionMeaning;

  /// No description provided for @mantraSectionPractice.
  ///
  /// In ne, this message translates to:
  /// **'जप विधि'**
  String get mantraSectionPractice;

  /// No description provided for @mantraRomanLabel.
  ///
  /// In ne, this message translates to:
  /// **'उच्चारण'**
  String get mantraRomanLabel;

  /// No description provided for @mantraJapLabel.
  ///
  /// In ne, this message translates to:
  /// **'जप सङ्ख्या'**
  String get mantraJapLabel;

  /// No description provided for @mantraJapCount.
  ///
  /// In ne, this message translates to:
  /// **'{count} पटक'**
  String mantraJapCount(String count);

  /// No description provided for @mantraBestTimeLabel.
  ///
  /// In ne, this message translates to:
  /// **'उपयुक्त समय'**
  String get mantraBestTimeLabel;

  /// No description provided for @mantraBenefitLabel.
  ///
  /// In ne, this message translates to:
  /// **'किन जप गरिन्छ'**
  String get mantraBenefitLabel;

  /// No description provided for @mantraCountLabel.
  ///
  /// In ne, this message translates to:
  /// **'{count} मन्त्र'**
  String mantraCountLabel(String count);

  /// No description provided for @mantraCopied.
  ///
  /// In ne, this message translates to:
  /// **'{title} कपी भयो'**
  String mantraCopied(String title);

  /// No description provided for @mandaliEdit.
  ///
  /// In ne, this message translates to:
  /// **'मण्डली सम्पादन गर्नुहोस्'**
  String get mandaliEdit;

  /// No description provided for @mandaliEditMember.
  ///
  /// In ne, this message translates to:
  /// **'नाम सच्याउनुहोस्'**
  String get mandaliEditMember;

  /// No description provided for @mandaliMemberName.
  ///
  /// In ne, this message translates to:
  /// **'नाम'**
  String get mandaliMemberName;

  /// No description provided for @mandaliHousePlace.
  ///
  /// In ne, this message translates to:
  /// **'कीर्तन हुने ठाउँ (ऐच्छिक)'**
  String get mandaliHousePlace;

  /// No description provided for @mandaliSaved.
  ///
  /// In ne, this message translates to:
  /// **'सेभ भयो'**
  String get mandaliSaved;

  /// No description provided for @mandaliRsvpClear.
  ///
  /// In ne, this message translates to:
  /// **'मेरो जवाफ हटाउनुहोस्'**
  String get mandaliRsvpClear;

  /// No description provided for @mandaliRsvpCleared.
  ///
  /// In ne, this message translates to:
  /// **'तपाईंको जवाफ हटाइयो'**
  String get mandaliRsvpCleared;

  /// No description provided for @kindMantra.
  ///
  /// In ne, this message translates to:
  /// **'मन्त्र'**
  String get kindMantra;

  /// No description provided for @kindPuja.
  ///
  /// In ne, this message translates to:
  /// **'पूजा'**
  String get kindPuja;

  /// No description provided for @kindGita.
  ///
  /// In ne, this message translates to:
  /// **'गीता'**
  String get kindGita;

  /// No description provided for @settingsNotifications.
  ///
  /// In ne, this message translates to:
  /// **'सूचना'**
  String get settingsNotifications;

  /// No description provided for @dailyVerse.
  ///
  /// In ne, this message translates to:
  /// **'दैनिक गीता श्लोक'**
  String get dailyVerse;

  /// No description provided for @dailyVerseHelp.
  ///
  /// In ne, this message translates to:
  /// **'हरेक बिहान ६ बजे (नेपाली समय) एउटा श्लोक'**
  String get dailyVerseHelp;

  /// No description provided for @notificationsBlocked.
  ///
  /// In ne, this message translates to:
  /// **'फोनको सेटिङमा यो एपका सूचना बन्द छन्। श्लोक आउन त्यहाँ खोल्नुहोस्।'**
  String get notificationsBlocked;

  /// No description provided for @deleteAccount.
  ///
  /// In ne, this message translates to:
  /// **'खाता मेटाउनुहोस्'**
  String get deleteAccount;

  /// No description provided for @deleteAccountQuestion.
  ///
  /// In ne, this message translates to:
  /// **'खाता मेटाउने?'**
  String get deleteAccountQuestion;

  /// No description provided for @deleteAccountBody.
  ///
  /// In ne, this message translates to:
  /// **'तपाईंको खाता, बुकमार्क, मण्डलीको सदस्यता र हाजिरी जवाफ, पठाउनुभएका सुझाव र एप प्रयोगको विवरण मेटिनेछन्।\n\nतपाईं मात्र प्रतिनिधि भएको मण्डलीमा पालोको अर्को सदस्य प्रतिनिधि बन्नेछ। अरू सदस्य नभएको मण्डली मेटिनेछ।\n\nयो फिर्ता हुँदैन।'**
  String get deleteAccountBody;

  /// No description provided for @deleteAccountWorking.
  ///
  /// In ne, this message translates to:
  /// **'खाता मेटाउँदै…'**
  String get deleteAccountWorking;

  /// No description provided for @deleteAccountDone.
  ///
  /// In ne, this message translates to:
  /// **'तपाईंको खाता मेटाइयो।'**
  String get deleteAccountDone;

  /// No description provided for @deleteAccountFailed.
  ///
  /// In ne, this message translates to:
  /// **'खाता मेटाउन सकिएन। इन्टरनेट हेरेर फेरि प्रयास गर्नुहोस्, वा bhajansangraha.org/privacy मा दिइएको ठेगानामा लेख्नुहोस्।'**
  String get deleteAccountFailed;

  /// No description provided for @mandaliAskJoin.
  ///
  /// In ne, this message translates to:
  /// **'जोडिन अनुरोध गर्नुहोस्'**
  String get mandaliAskJoin;

  /// No description provided for @mandaliAskSentTitle.
  ///
  /// In ne, this message translates to:
  /// **'अनुरोध पठाइयो'**
  String get mandaliAskSentTitle;

  /// No description provided for @mandaliAskSentBody.
  ///
  /// In ne, this message translates to:
  /// **'{name} को प्रतिनिधिले तपाईंलाई थप्नुपर्छ। थपिएपछि एपले खबर गर्नेछ।'**
  String mandaliAskSentBody(String name);

  /// No description provided for @mandaliAskSavedTitle.
  ///
  /// In ne, this message translates to:
  /// **'अझै पठाइएको छैन'**
  String get mandaliAskSavedTitle;

  /// No description provided for @mandaliAskQueued.
  ///
  /// In ne, this message translates to:
  /// **'तपाईंको अनुरोध यो फोनमा सेभ छ। इन्टरनेट आएपछि पठाइनेछ।'**
  String get mandaliAskQueued;

  /// No description provided for @mandaliOk.
  ///
  /// In ne, this message translates to:
  /// **'हुन्छ'**
  String get mandaliOk;

  /// No description provided for @mandaliWaiting.
  ///
  /// In ne, this message translates to:
  /// **'प्रतिनिधिले थप्न बाँकी छ'**
  String get mandaliWaiting;

  /// No description provided for @mandaliNotAdded.
  ///
  /// In ne, this message translates to:
  /// **'तपाईंलाई थपिएन। प्रतिनिधिसँग कुरा गर्नुहोस्।'**
  String get mandaliNotAdded;

  /// No description provided for @mandaliHide.
  ///
  /// In ne, this message translates to:
  /// **'यो सूचीबाट हटाउनुहोस्'**
  String get mandaliHide;

  /// No description provided for @mandaliCancelRequest.
  ///
  /// In ne, this message translates to:
  /// **'अनुरोध रद्द गर्नुहोस्'**
  String get mandaliCancelRequest;

  /// No description provided for @mandaliCancelRequestBody.
  ///
  /// In ne, this message translates to:
  /// **'{name} मा जोडिने तपाईंको अनुरोध हट्नेछ।'**
  String mandaliCancelRequestBody(String name);

  /// No description provided for @mandaliKeepWaiting.
  ///
  /// In ne, this message translates to:
  /// **'पर्खनुहोस्'**
  String get mandaliKeepWaiting;

  /// No description provided for @mandaliRequests.
  ///
  /// In ne, this message translates to:
  /// **'जोडिन अनुरोध'**
  String get mandaliRequests;

  /// No description provided for @mandaliRequestLineHelp.
  ///
  /// In ne, this message translates to:
  /// **'थपिएको मानिस लाइनको अन्त्यमा जान्छ। पछि सार्न सकिन्छ।'**
  String get mandaliRequestLineHelp;

  /// No description provided for @mandaliApprove.
  ///
  /// In ne, this message translates to:
  /// **'थप्नुहोस्'**
  String get mandaliApprove;

  /// No description provided for @mandaliDecline.
  ///
  /// In ne, this message translates to:
  /// **'नथप्नुहोस्'**
  String get mandaliDecline;

  /// No description provided for @mandaliDeclineQuestion.
  ///
  /// In ne, this message translates to:
  /// **'{name} लाई मण्डलीमा नथप्ने?'**
  String mandaliDeclineQuestion(String name);

  /// No description provided for @mandaliAdded.
  ///
  /// In ne, this message translates to:
  /// **'{name} लाई थपियो'**
  String mandaliAdded(String name);

  /// No description provided for @mandaliAddedAt.
  ///
  /// In ne, this message translates to:
  /// **'{name} लाई थपियो, लाइनमा {number} नम्बर'**
  String mandaliAddedAt(String name, String number);

  /// No description provided for @mandaliDeclined.
  ///
  /// In ne, this message translates to:
  /// **'{name} लाई थपिएन'**
  String mandaliDeclined(String name);

  /// No description provided for @mandaliAddFailed.
  ///
  /// In ne, this message translates to:
  /// **'थप्न सकिएन। इन्टरनेट हेरेर फेरि प्रयास गर्नुहोस्।'**
  String get mandaliAddFailed;

  /// No description provided for @mandaliRequestGone.
  ///
  /// In ne, this message translates to:
  /// **'यो अनुरोधको जवाफ दिइसकिएको वा रद्द भइसकेको छ'**
  String get mandaliRequestGone;

  /// No description provided for @mandaliRequestNotice.
  ///
  /// In ne, this message translates to:
  /// **'{name} ले जोडिन अनुरोध गर्नुभयो'**
  String mandaliRequestNotice(String name);

  /// No description provided for @mandaliRequestNoticeMany.
  ///
  /// In ne, this message translates to:
  /// **'{count} जनाले जोडिन अनुरोध गर्नुभएको छ'**
  String mandaliRequestNoticeMany(String count);

  /// No description provided for @mandaliAddedNotice.
  ///
  /// In ne, this message translates to:
  /// **'तपाईंलाई मण्डलीमा थपियो'**
  String get mandaliAddedNotice;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ne'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ne':
      return AppLocalizationsNe();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
