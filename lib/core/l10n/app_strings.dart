import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'locale_controller.dart';

/// All user-facing text, in Bangla (default) and English.
///
/// A hand-written class instead of ARB code generation keeps the build free
/// of generated files; every string still lives in exactly one place.
class AppStrings {
  const AppStrings(this.bn);

  /// True when the app language is Bangla.
  final bool bn;

  String t(String bangla, String english) => bn ? bangla : english;

  // General
  String get appName => 'Kinbo';
  String get tagline => t('সবাই মিলে বাজার, এক লিস্টে', 'Shop together, one list');
  String get splashTagline => t('সবাই মিলে বাজার, এক লিস্টে', 'Shop Together. Live Better.');
  String get splashLoading => t('আপনার বাজার প্রস্তুত হচ্ছে…', 'Loading your smart shopping…');
  String get splashFailed => t('অ্যাপ চালু করা যায়নি।', 'Kinbo could not start.');
  String get cancel => t('বাতিল', 'Cancel');
  String get save => t('সংরক্ষণ', 'Save');
  String get delete => t('মুছুন', 'Delete');
  String get retry => t('আবার চেষ্টা করুন', 'Try again');
  String get somethingWrong => t('কিছু একটা সমস্যা হয়েছে।', 'Something went wrong.');
  String get offlineSaved => t('অফলাইনে সংরক্ষিত, নেট এলে সিঙ্ক হবে', 'Saved offline, will sync when online');

  // Navigation
  String get navHome => t('হোম', 'Home');
  String get navLists => t('আমার লিস্ট', 'My lists');
  String get navActivity => t('অ্যাক্টিভিটি', 'Activity');
  String get navInsights => t('ইনসাইট', 'Insights');
  String get navProfile => t('প্রোফাইল', 'Profile');

  // Auth
  String get email => t('ইমেইল', 'Email');
  String get password => t('পাসওয়ার্ড', 'Password');
  String get name => t('নাম', 'Name');
  String get login => t('লগইন', 'Log in');
  String get register => t('রেজিস্টার করুন', 'Sign up');
  String get createAccount => t('অ্যাকাউন্ট খুলুন', 'Create account');
  String get forgotPassword => t('পাসওয়ার্ড ভুলে গেছেন?', 'Forgot password?');
  String get resetPassword => t('পাসওয়ার্ড রিসেট', 'Reset password');
  String get sendResetLink => t('রিসেট লিংক পাঠান', 'Send reset link');
  String get resetSent => t('ইমেইলে রিসেট লিংক পাঠানো হয়েছে।', 'Reset link sent to your email.');
  String get or => t('অথবা', 'or');
  String get signInWithGoogle => t('Google দিয়ে সাইন ইন করুন', 'Sign in with Google');
  String googleFailed(String code) => t('Google দিয়ে লগইন হয়নি ($code)।', 'Google sign-in failed ($code).');
  String get noAccount => t('অ্যাকাউন্ট নেই?', "Don't have an account?");
  String get haveAccount => t('অ্যাকাউন্ট আছে?', 'Already have an account?');
  String get invalidEmail => t('সঠিক ইমেইল দিন', 'Enter a valid email');
  String get shortPassword => t('পাসওয়ার্ড অন্তত ৬ অক্ষরের হতে হবে', 'Password must be at least 6 characters');
  String get nameRequired => t('নাম লিখুন', 'Enter your name');

  String authError(String code) => switch (code) {
        'invalid-credential' || 'wrong-password' || 'user-not-found' =>
          t('ইমেইল বা পাসওয়ার্ড ভুল।', 'Wrong email or password.'),
        'email-already-in-use' => t('এই ইমেইলে আগেই অ্যাকাউন্ট আছে।', 'An account already exists for this email.'),
        'weak-password' => shortPassword,
        'invalid-email' => invalidEmail,
        'network-request-failed' => t('ইন্টারনেট সংযোগ নেই।', 'No internet connection.'),
        'too-many-requests' => t('অনেকবার চেষ্টা হয়েছে, একটু পরে আবার করুন।', 'Too many attempts, try again later.'),
        'requires-recent-login' =>
          t('নিরাপত্তার জন্য আবার লগইন করে চেষ্টা করুন।', 'For security, log in again and retry.'),
        'web-context-canceled' || 'canceled' => t('লগইন বাতিল হয়েছে।', 'Sign-in was cancelled.'),
        _ when code.startsWith('google-') => googleFailed(code.substring('google-'.length)),
        _ => somethingWrong,
      };

  // Home
  String greeting(int hour) {
    if (hour < 12) return t('শুভ সকাল', 'Good morning');
    if (hour < 17) return t('শুভ দুপুর', 'Good afternoon');
    return t('শুভ সন্ধ্যা', 'Good evening');
  }

  String monthSpend(String month) => t('$month মাসের খরচ', 'Spent in $month');
  String get details => t('বিস্তারিত →', 'Details →');
  String get activeLists => t('সক্রিয় লিস্ট', 'Active lists');
  String get seeAll => t('সব দেখুন', 'See all');
  String get quickAddHint => t('যেমন: ২ কেজি চাল', 'e.g. 2 kg rice');
  String get quickAddNoList => t('আগে একটা লিস্ট বানান', 'Create a list first');
  String addedTo(String list) => t('"$list"-এ যোগ হয়েছে', 'Added to "$list"');

  String get homeLists => t('চলমান লিস্ট', 'Current lists');
  String get spendingNews => t('খরচের খবর', 'Spending');
  String get thisWeek => t('এই সপ্তাহে', 'This week');
  String boughtOf(String done, String total) => t('$done/$total কেনা', '$done/$total bought');
  String get budget => t('বাজেট', 'Budget');
  String get left => t('বাকি', 'Left');

  /// Saturday first, as weeks run in Bangladesh.
  List<String> get weekDays => bn
      ? const ['শনি', 'রবি', 'সোম', 'মঙ্গল', 'বুধ', 'বৃহঃ', 'শুক্র']
      : const ['Sat', 'Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri'];

  // Lists
  String get newList => t('নতুন লিস্ট', 'New list');
  String get emptyList => t('খালি লিস্ট', 'Empty list');
  String get fromRecipe => t('রান্না অনুযায়ী', 'From a recipe');
  String get addIngredients => t('রান্নার উপকরণ যোগ করুন', 'Add ingredients for a dish');
  String get servings => t('কতজনের জন্য', 'Servings');
  String people(String n) => t('$n জন', '$n people');
  String get morePeople => t('আরও একজন', 'One more person');
  String get fewerPeople => t('একজন কম', 'One person fewer');
  String get readyMadeLists => t('তৈরি লিস্ট', 'Ready-made lists');
  String itemCount(String n) => t('$n-টি পণ্য', '$n items');
  String createWithItems(String n) => t('লিস্ট তৈরি করুন ($n-টি পণ্য)', 'Create list ($n items)');
  String get listName => t('লিস্টের নাম', 'List name');
  String get listNameHint => t('যেমন: সাপ্তাহিক বাজার', 'e.g. Weekly groceries');
  String get create => t('তৈরি করুন', 'Create');
  String get rename => t('নাম বদলান', 'Rename');
  String get duplicate => t('কপি করুন', 'Duplicate');
  String get archive => t('আর্কাইভ', 'Archive');
  String get unarchive => t('আবার সক্রিয় করুন', 'Restore');
  String get deleteList => t('লিস্ট মুছুন', 'Delete list');
  String deleteListConfirm(String n) =>
      t('"$n" লিস্ট ও এর সব পণ্য মুছে যাবে। এটা ফেরানো যাবে না।', '"$n" and all its items will be deleted. This cannot be undone.');
  String get filterActive => t('সক্রিয়', 'Active');
  String get filterShared => t('শেয়ার্ড', 'Shared');
  String get filterArchived => t('আর্কাইভ', 'Archived');
  String get shared => t('শেয়ার্ড', 'Shared');
  String get onlyMe => t('শুধু আমার', 'Only me');
  String get noLists => t('এখনো কোনো লিস্ট নেই', 'No lists yet');
  String get noListsBody => t('প্রথম বাজারের লিস্ট বানিয়ে শুরু করুন।', 'Start by creating your first shopping list.');
  String progress(String done, String total) => t('$total-টির মধ্যে $done-টি কেনা', '$done of $total bought');
  String estimated(String amount) => t('আনুমানিক $amount', 'Est. $amount');
  String spent(String amount) => t('খরচ $amount', 'Spent $amount');
  String spentTogether(String amount) => t('সবাই মিলে খরচ $amount', 'Spent together $amount');

  /// What a list cost: the person's own total, or everyone's on a shared list.
  String listSpent(bool shared, String amount) => shared ? spentTogether(amount) : spent(amount);
  String get youShort => t('আপনি', 'You');
  String get spendingSplit => t('কে কত খরচ করেছে', 'Who spent how much');
  String copyOf(String n) => t('$n (কপি)', '$n (copy)');

  // Products
  String get remaining => t('বাকি আছে', 'To buy');
  String get bought => t('কেনা হয়েছে', 'Bought');
  String get addProductHint => t('পণ্য যোগ করুন…', 'Add an item…');
  String get emptyListTitle => t('লিস্ট খালি', 'This list is empty');
  String get emptyListBody => t('নিচের ঘরে পণ্যের নাম লিখে যোগ করুন।', 'Type an item name below to add it.');
  String addedBy(String n) => t('যোগ: $n', 'Added by $n');
  String boughtBy(String n) => t('কিনেছে: $n', 'Bought by $n');
  String markBought(String n) => t('কেনা হয়েছে: $n', 'Mark bought: $n');
  String unmarkBought(String n) => t('কেনা বাতিল: $n', 'Unmark: $n');
  String get alreadyBoughtByOther => t('এটা অন্য কেউ কিনে ফেলেছে', 'Someone else already bought this');
  String get onlyBuyerCanUndo => t('যিনি কিনেছেন শুধু তিনিই এটা বাতিল করতে পারবেন।', 'Only the buyer can undo this.');
  String get editProduct => t('পণ্য এডিট', 'Edit item');
  String get productName => t('পণ্যের নাম', 'Item name');
  String get quantity => t('পরিমাণ', 'Quantity');
  String get unit => t('একক', 'Unit');
  String get estimatedPrice => t('আনুমানিক দাম (৳)', 'Estimated price (৳)');
  String get actualPrice => t('আসল দাম (৳)', 'Actual price (৳)');
  String get category => t('ক্যাটাগরি', 'Category');
  String get note => t('নোট', 'Note');
  String get brand => t('ব্র্যান্ড', 'Brand');
  String get brandHint => t('যেমন: প্রাণ, তীর, চাষী', 'e.g. Pran, Teer, Chashi');
  String get removeProduct => t('পণ্য মুছুন', 'Remove item');
  String get undo => t('ফেরান', 'Undo');
  String get removed => t('মুছে ফেলা হয়েছে', 'Removed');
  String get possibleDuplicate => t('এই নামে পণ্য আগেই লিস্টে আছে।', 'An item with this name is already on the list.');
  String get addAnyway => t('তবুও যোগ করুন', 'Add anyway');

  // Voice and barcode
  String get voiceInput => t('বলে যোগ করুন', 'Add by voice');
  String get listening => t('শুনছি… বলুন', 'Listening… speak now');
  String get tapToSpeak => t('মাইকে চাপ দিয়ে বলুন', 'Tap the mic and speak');
  String get heard => t('যা শুনেছি', 'I heard');
  String get voiceExample => t('যেমন: "দুই কেজি চাল আর এক হালি ডিম"', 'e.g. "2 kg rice and a dozen eggs"');
  String get voiceUnavailable => t('এই ফোনে ভয়েস চালু করা যায়নি। মাইক্রোফোনের অনুমতি দিন বা Google অ্যাপ আপডেট করুন।',
      'Voice input is not available. Allow the microphone or update the Google app.');
  String get voiceNothingHeard => t('কিছু শুনতে পাইনি — মাইকে চাপ দিয়ে আবার বলুন', 'Heard nothing — tap the mic and try again');
  String get voiceNoPermission => t('মাইক্রোফোনের অনুমতি নেই। Settings › Apps › Kinbo › Permissions-এ Microphone চালু করুন।',
      'No microphone permission. Turn on Microphone in Settings › Apps › Kinbo › Permissions.');
  String get voiceNetwork => t('ইন্টারনেট লাগবে, সংযোগ দেখে আবার চেষ্টা করুন', 'Needs internet; check the connection and try again');
  String get voiceNoLanguage => t('এই ফোনের ভয়েস সার্ভিসে বাংলা নেই। Google অ্যাপে বাংলা (বাংলাদেশ) যোগ করুন।',
      'This phone\'s speech service has no Bangla. Add Bangla in the Google app.');
  String get voiceKeyboardTip => t('বিকল্প: লেখার বক্সে কিবোর্ডের মাইক 🎤 চেপেও বলতে পারেন',
      'Tip: you can also use the keyboard\'s mic 🎤 in the text box');
  String get voiceError => t('শুনতে সমস্যা হয়েছে, আবার চেষ্টা করুন', 'Could not hear that, try again');
  String addItems(String n) => t('$n-টি পণ্য যোগ করুন', 'Add $n items');
  String get goingShopping => t('আমি বাজারে যাচ্ছি', 'I am going shopping');
  String get doneShopping => t('বাজার শেষ', 'Done');
  String get goingShoppingHelp => t('বাজারে গেলে জানান, সবাই শেষ মুহূর্তের পণ্য যোগ করতে পারবে', 'Going shopping? Let the others add last-minute items');
  String atMarket(String names) => t('$names এখন বাজারে, কিছু লাগলে লিস্টে যোগ করুন', '$names is at the market now. Add anything you need');
  String get youAtMarket => t('আপনি বাজারে আছেন। কোনো পণ্য না পেলে পাশের কার্ট বাটন চাপুন', 'You are at the market. Tap the cart button on an item you cannot find');
  String youAndOthersAtMarket(String names) => t('আপনি আর $names বাজারে আছেন', 'You and $names are at the market');
  String notFoundBy(String name) => t('$name পাননি', '$name could not find it');
  String markNotFound(String item) => t('$item পাওয়া যায়নি', '$item not found');
  String markFound(String item) => t('$item পাওয়া গেছে', '$item found');
  String get pasteList => t('লেখা লিস্ট যোগ করুন', 'Add a written list');
  String get pasteListHelp => t('WhatsApp, Messenger বা নোট থেকে লিস্ট কপি করে এখানে বসান। প্রতি লাইনে বা কমা দিয়ে একটা করে পণ্য।',
      'Copy a list from WhatsApp, Messenger or notes and paste it here. One item per line, or separated by commas.');
  String get pasteListHint => t('যেমন:\n১। আলু ২ কেজি\n২। ডিম ২ হালি\n৩। তেল ১ লিটার', 'e.g.\n1. Potatoes 2 kg\n2. Eggs 2 hali\n3. Oil 1 litre');
  String get photoOfList => t('লিস্টের ছবি তুলুন', 'Photo of a list');
  String get photoFromGallery => t('গ্যালারি থেকে', 'From gallery');
  String get photoReading => t('ছবি থেকে লিস্ট পড়া হচ্ছে…', 'Reading the list from the photo…');
  String get photoNoList => t('ছবিতে কোনো লিস্ট পাওয়া যায়নি', 'No list found in the photo');
  String get photoReadFailed => t('ছবি পড়া যায়নি, ইন্টারনেট দেখে আবার চেষ্টা করুন', 'Could not read the photo. Check the internet and try again');
  String get pasteFromClipboard => t('কপি করা লেখা বসান', 'Paste copied text');
  String itemsFound(String n) => t('$n-টি পণ্য পাওয়া গেছে', '$n items found');
  String addItemsCount(String n) => t('$n-টি পণ্য যোগ করুন', 'Add $n items');
  String addedCount(String n, String list) => t('$n-টি পণ্য "$list"-এ যোগ হয়েছে', '$n items added to "$list"');
  String get scanBarcode => t('বারকোড স্ক্যান', 'Scan barcode');
  String get scanHint => t('পণ্যের বারকোড ফ্রেমের ভেতরে ধরুন', 'Hold the barcode inside the frame');
  String get typeInstead => t('স্ক্যান না করে লিখে দিন', 'Type it instead');
  String get flashlight => t('ফ্ল্যাশলাইট', 'Flashlight');
  String get newBarcodeTitle => t('নতুন পণ্য', 'New product');
  String newBarcodeHint(String code) => t('বারকোড $code — একবার নাম দিলে সবার জন্য মনে থাকবে', 'Barcode $code — name it once and everyone gets it');

  // Smart suggestions
  String get oftenBought => t('প্রায়ই কেনেন', 'You often buy');
  String probablyRunningOut(String n) => t('$n সম্ভবত শেষ হয়ে এসেছে', '$n is probably running low');
  String addItemNamed(String n) => t('$n যোগ করুন', 'Add $n');
  String get groupByCategory => t('ক্যাটাগরি অনুযায়ী সাজান', 'Group by category');
  String get smartSuggestions => t('স্মার্ট সাজেশন', 'Smart suggestions');
  String get smartSuggestionsHelp => t('ফোনেই চলে, কোনো ডেটা বাইরে যায় না', 'Runs on your phone; nothing is sent anywhere');
  String get smartTips => t('স্মার্ট পরামর্শ', 'Smart tips');
  String tipDailyAllowance(String perDay, String days) =>
      t('বাজেটে থাকতে বাকি $days দিন দিনে গড়ে $perDay পর্যন্ত খরচ করুন।', 'To stay on budget, spend up to $perDay a day for the remaining $days days.');
  String tipOverPace(String projected, String over) =>
      t('এই গতিতে মাস শেষে খরচ হবে প্রায় $projected, বাজেটের চেয়ে $over বেশি।', 'At this pace you will spend about $projected, $over over budget.');
  String tipTopCategory(String cat, String pct) =>
      t('এ মাসের খরচের $pct% গেছে $cat-এ।', '$pct% of this month went on $cat.');
  String tipCategoryRise(String cat, String amount) =>
      t('$cat-এ গত মাসের চেয়ে $amount বেশি খরচ হচ্ছে।', 'You are spending $amount more on $cat than last month.');

  // Activity
  String get activityEmpty => t('এখনো কোনো অ্যাক্টিভিটি নেই', 'No activity yet');
  String get today => t('আজ', 'Today');
  String get yesterday => t('গতকাল', 'Yesterday');
  String get earlier => t('আগে', 'Earlier');
  String activityText(String type, String product) => switch (type) {
        'added' => t('$product যোগ করেছে', 'added $product'),
        'bought' => t('$product কিনেছে', 'bought $product'),
        'unbought' => t('$product কেনা বাতিল করেছে', 'unmarked $product'),
        'removed' => t('$product মুছেছে', 'removed $product'),
        'created_list' => t('লিস্টটি তৈরি করেছে', 'created the list'),
        'joined' => t('লিস্টে যোগ দিয়েছে', 'joined the list'),
        _ => product,
      };

  // Collaboration
  String get members => t('সদস্য', 'Members');
  String membersCount(String n) => t('$n জন সদস্য', '$n members');
  String get inviteMember => t('সদস্য আমন্ত্রণ', 'Invite someone');
  String get inviteAs => t('কী হিসেবে আমন্ত্রণ জানাবেন?', 'Invite as');
  String get roleOwner => t('মালিক', 'Owner');
  String get roleEditor => t('এডিটর', 'Editor');
  String get roleViewer => t('দর্শক', 'Viewer');
  String get roleEditorHelp => t('পণ্য যোগ, এডিট ও কেনা টিক দিতে পারবে', 'Can add, edit and tick items');
  String get roleViewerHelp => t('শুধু দেখতে পারবে', 'Can only view');
  String get inviteCode => t('ইনভাইট কোড', 'Invite code');
  String validUntil(String date) => t('$date পর্যন্ত চালু', 'valid until $date');
  String get inviteHow => t('সামনে থাকলে Kinbo-র স্ক্যানার দিয়ে QR স্ক্যান করলেই যোগ হবে। দূরে থাকলে নিচ থেকে পাঠান।',
      "Nearby? Scan this QR with Kinbo's scanner. Far away? Send it below.");
  String inviteMessage(String from, String list, String code, String link) => t(
        '$from আপনাকে Kinbo-র "$list" বাজারের লিস্টে যোগ দিতে ডেকেছেন 🛒\n\nযোগ দিতে চাপুন: $link\n\nঅথবা Kinbo অ্যাপের অ্যাক্টিভিটি ট্যাবে কোড দিন: $code',
        '$from invited you to the "$list" shopping list on Kinbo 🛒\n\nTap to join: $link\n\nOr enter this code in the Kinbo app, Activity tab: $code',
      );
  String inviteFrom(String from, String list) => t('$from আপনাকে "$list" লিস্টে যোগ দিতে ডেকেছেন', '$from invited you to the "$list" list');
  String inviteTo(String list) => t('"$list" লিস্টে যোগ দেওয়ার দাওয়াত', 'An invite to the "$list" list');
  String get alreadyInList => t('আপনি আগে থেকেই এই লিস্টে আছেন', 'You are already in this list');
  String get openList => t('লিস্ট খুলুন', 'Open list');
  String get joinThisList => t('লিস্টে যোগ দিন', 'Join the list');
  String get notNow => t('এখন না', 'Not now');
  String inviteTitle(String list) => t('"$list" লিস্টে দাওয়াত', 'Invite to "$list"');
  String get sendOnWhatsApp => t('WhatsApp-এ পাঠান', 'Send on WhatsApp');
  String get sendOnMessenger => t('Messenger-এ পাঠান', 'Send on Messenger');
  String get sendOtherApp => t('অন্য অ্যাপে (imo, SMS…)', 'Other apps (SMS, email…)');
  String appNotInstalled(String app) => t('$app নেই, অন্য অ্যাপ বেছে নিন', '$app is not installed; pick another app');
  String get changePicture => t('ছবি বদলান', 'Change picture');
  String get pickPicture => t('ছবি বেছে নিন', 'Pick a picture');
  String get noPicture => t('ছবি ছাড়া', 'No picture');
  String get requestPicture => t('মানানসই ছবি নেই? নতুন ছবি চেয়ে পাঠান', 'No good picture? Ask for a new one');
  String get pictureRequested => t('ধন্যবাদ! পরের আপডেটে ছবিটা যোগ করার চেষ্টা করব', 'Thanks! We will try to add it in an update');
  String get pasteCode => t('পেস্ট করুন', 'Paste');
  String get scanInviteQr => t('QR স্ক্যান করুন', 'Scan QR');
  String get noCodeFound => t('এতে কোনো ইনভাইট কোড পাওয়া যায়নি', 'No invite code found in that');
  String get copyCode => t('কোড কপি', 'Copy code');
  String get copyMessage => t('মেসেজ কপি করুন', 'Copy message');
  String get copied => t('কপি হয়েছে', 'Copied');
  String get messageCopied => t('মেসেজ কপি হয়েছে, WhatsApp-এ পেস্ট করে পাঠান', 'Message copied — paste it in WhatsApp');
  String get haveInviteCode => t('ইনভাইট কোড পেয়েছেন?', 'Got an invite code?');
  String get join => t('যোগ দিন', 'Join');
  String get joined => t('লিস্টে যোগ দিয়েছেন', 'You joined the list');
  String get inviteInvalid => t('কোডটা সঠিক নয়', 'That code is not valid');
  String get inviteExpired => t('কোডের মেয়াদ শেষ, নতুন কোড চান', 'This code has expired — ask for a new one');
  String get inviteNeedsInternet => t('ইন্টারনেট সংযোগ লাগবে', 'Needs an internet connection');
  String get you => t('আপনি', 'you');
  String get manageMember => t('সদস্য ব্যবস্থাপনা', 'Manage member');
  String get makeEditor => t('এডিটর বানান', 'Make editor');
  String get makeViewer => t('দর্শক বানান', 'Make viewer');
  String get removeMember => t('লিস্ট থেকে সরান', 'Remove from list');
  String get revokeInvites => t('সব ইনভাইট কোড বাতিল করুন', 'Revoke all invite codes');
  String get revokeInvitesConfirm =>
      t('এ পর্যন্ত বানানো কোনো কোড দিয়ে আর কেউ যোগ দিতে পারবে না। যারা আগেই যোগ দিয়েছে তারা থাকবে।',
        'No code made so far will work any more. People who already joined stay.');
  String get revoke => t('বাতিল করুন', 'Revoke');
  String get invitesRevoked => t('আগের সব কোড বাতিল হয়েছে', 'All earlier codes are revoked');
  String removeMemberConfirm(String n) => t('$n আর এই লিস্ট দেখতে পারবে না, আর আগের সব ইনভাইট কোড বাতিল হবে।', '$n will no longer see this list, and all earlier invite codes stop working.');
  String get hideForMe => t('আমার কাছ থেকে সরান', 'Hide for me');
  String get showForMe => t('আবার দেখান', 'Show again');
  String get hideForMeHelp => t('অন্যরা আগের মতোই দেখবে; আপনি "আর্কাইভ"-এ পাবেন', 'Others still see it; you will find it under Archived');
  String get hiddenForMe => t('সরানো হয়েছে, "আর্কাইভ"-এ আছে', 'Hidden; find it under Archived');
  String get leaveList => t('লিস্ট ছেড়ে দিন', 'Leave list');
  String get leave => t('ছেড়ে দিন', 'Leave');
  String leaveListConfirm(String n) => t('"$n" লিস্ট আপনার কাছ থেকে সরে যাবে। আবার যোগ দিতে নতুন কোড লাগবে।', '"$n" will be removed for you. You will need a new code to rejoin.');

  // Insights
  String get totalSpent => t('মোট খরচ', 'Total spent');
  String get byCategory => t('ক্যাটাগরি অনুযায়ী', 'By category');
  String get noSpendYet => t('এই মাসে এখনো কোনো খরচ নেই।', 'No spending this month yet.');
  String get previousMonth => t('আগের মাস', 'Previous month');
  String get nextMonth => t('পরের মাস', 'Next month');
  String get setBudget => t('বাজেট ঠিক করুন', 'Set budget');
  String get editBudget => t('বাজেট বদলান', 'Edit budget');
  String get monthlyBudget => t('মাসিক বাজেট', 'Monthly budget');
  String get budgetAmount => t('বাজেট (৳), মুছতে খালি রাখুন', 'Budget (৳), leave empty to remove');
  String budgetLeft(String amount) => t('বাকি $amount', '$amount left');
  String get budgetUsedAll => t('বাজেট শেষ', 'Budget used up');
  String budgetNear(String pct) => t('বাজেটের $pct% খরচ হয়ে গেছে', '$pct% of the budget is spent');
  String budgetOver(String amount) => t('বাজেটের চেয়ে $amount বেশি খরচ হয়েছে', '$amount over budget');
  String budgetHint(String amount) =>
      t('গত মাসগুলোর গড় খরচ প্রায় $amount। এর কাছাকাছি একটা বাজেট ঠিক করবেন?', 'You usually spend about $amount. Set a budget near that?');
  String moreThanLastMonth(String amount) => t('গত মাসের চেয়ে $amount বেশি', '$amount more than last month');
  String lessThanLastMonth(String amount) => t('গত মাসের চেয়ে $amount কম', '$amount less than last month');
  String get lastSixMonths => t('গত ৬ মাস', 'Last 6 months');
  String get expenseHistory => t('কেনাকাটার তালিকা', 'Purchases');
  String purchases(String n) => t('$n-টি কেনাকাটা', '$n purchases');

  // Profile
  String get editName => t('নাম বদলান', 'Edit name');
  String get language => t('ভাষা', 'Language');
  String get theme => t('থিম', 'Theme');
  String get themeSystem => t('ফোনের মতো', 'System');
  String get themeLight => t('লাইট', 'Light');
  String get themeDark => t('ডার্ক', 'Dark');
  String get bengaliDigits => t('বাংলা সংখ্যা (১২৩)', 'Bengali digits (১২৩)');
  String get logout => t('লগআউট', 'Log out');
  String get deleteAccount => t('অ্যাকাউন্ট মুছে ফেলুন', 'Delete account');
  String get deleteAccountConfirm => t(
        'আপনার অ্যাকাউন্ট, নিজের লিস্ট ও খরচের হিসাব মুছে যাবে। শেয়ার্ড লিস্ট থেকে আপনাকে সরানো হবে। এটা ফেরানো যাবে না।',
        'Your account, your own lists and expense history will be deleted. You will be removed from shared lists. This cannot be undone.',
      );
  String get version => 'Kinbo 0.1.0';

  // Privacy
  String get privacy => t('প্রাইভেসি ও নিরাপত্তা', 'Privacy & security');
  String get privacyHelp => t('কে কী দেখে, আপনার ডেটা নিয়ন্ত্রণ', 'Who sees what, control your data');
  String get privacyWhoSees => t('কে কী দেখতে পায়', 'Who sees what');
  String get privacyWhoSeesBody => t(
        '• আপনার একার লিস্ট, খরচ, বাজেট আর ইনসাইট শুধু আপনিই দেখেন।\n'
            '• শেয়ার্ড লিস্টের সদস্যরা দেখেন: আপনার নাম, ছবি (চাইলে বন্ধ করতে পারেন), আপনি কী যোগ করেছেন ও কিনেছেন, কত দাম দিয়েছেন।\n'
            '• বারকোড স্ক্যান করে যে নাম দেন, সেটা সবার জন্য শেয়ার্ড ক্যাটালগে যায়; অন্যরা আপনার নাম দেখেন না।\n'
            '• কোনো বিজ্ঞাপন বা ট্র্যাকার নেই; আপনার ডেটা বিক্রি করা হয় না।',
        '• Your solo lists, expenses, budgets and insights are visible only to you.\n'
            '• Members of a shared list see your name, your photo (you can turn it off), what you added and bought, and what you paid.\n'
            '• Names you give to scanned barcodes go into a shared catalog for everyone; others do not see your name.\n'
            '• No ads or trackers; your data is not sold.',
      );
  String get showPhotoOnLists => t('শেয়ার্ড লিস্টে আমার ছবি দেখান', 'Show my photo on shared lists');
  String get showPhotoOnListsHelp =>
      t('বন্ধ করলে সদস্যরা শুধু নামের আদ্যক্ষর দেখবেন', 'When off, members see only your initial');
  String get yourData => t('আপনার ডেটা', 'Your data');
  String get clearItemMemory => t('মনে রাখা জিনিস মুছুন', 'Clear remembered items');
  String get clearItemMemoryHelp =>
      t('আগের পরিমাণ, একক ও দাম যা সাজেশনে আসে', 'Past amounts, units and prices used for suggestions');
  String get clearItemMemoryConfirm => t(
        'Kinbo যত জিনিসের পরিমাণ, একক ও দাম মনে রেখেছে, সব মুছে যাবে। লিস্ট আর খরচের হিসাব থাকবে।',
        'Everything Kinbo remembered about your items (amounts, units, prices) will be erased. Your lists and expenses stay.',
      );
  String get clear => t('মুছুন', 'Clear');
  String itemMemoryCleared(int n) => t('$nটি মনে রাখা জিনিস মোছা হয়েছে', '$n remembered items cleared');
  String get privacyPolicy => t('প্রাইভেসি পলিসি', 'Privacy policy');
  String get privacyPolicyUrl => 'https://kinbo-1ac5d.web.app/privacy';
  String get linkCopied => t('লিংক কপি হয়েছে', 'Link copied');
  String get privacyPolicyBody => t(
        'যা রাখা হয়: আপনার নাম, ইমেইল ও (Google লগইনে) ছবি; লিস্ট, জিনিস, দাম, খরচ, বাজেট; '
            'সাজেশনের জন্য মনে রাখা জিনিস। সবকিছু Google Firebase-এ নিরাপদে থাকে, শুধু Kinbo চালানোর জন্য।\n\n'
            'ভয়েস ইনপুট: ফোনের নিজস্ব কথা-চেনার সার্ভিস (যেমন Google) ব্যবহার হয়; Kinbo কোনো রেকর্ডিং রাখে না।\n'
            'ক্যামেরা: শুধু বারকোড পড়তে, ফোনের ভেতরেই; ছবি কোথাও যায় না।\n\n'
            'অ্যাকাউন্ট মুছলে আপনার নিজের লিস্ট, খরচ, বাজেট, মনে রাখা জিনিস ও প্রোফাইল মুছে যায়। '
            'শেয়ার্ড লিস্টে আগের কেনাকাটার পাশে আপনার নাম ও অ্যাক্টিভিটি অন্য সদস্যদের জন্য থেকে যেতে পারে।',
        'What is stored: your name, email and (with Google sign-in) photo; lists, items, prices, expenses, budgets; '
            'items remembered for suggestions. Everything is kept in Google Firebase, only to run Kinbo.\n\n'
            'Voice input uses your phone\'s own speech service (such as Google); Kinbo keeps no recordings.\n'
            'Camera: only to read barcodes, on the phone; no pictures are sent anywhere.\n\n'
            'Deleting your account removes your own lists, expenses, budgets, remembered items and profile. '
            'On shared lists, your name next to past purchases and your activity may stay for the other members.',
      );

  // Ad-free
  String get adFree => t('বিজ্ঞাপনমুক্ত Kinbo', 'Ad-free Kinbo');
  String get adFreeHelp => t('শীঘ্রই আসছে', 'Coming soon');
  String get adFreeBody => t(
        'এখন Kinbo-তে কোনো বিজ্ঞাপন নেই। ভবিষ্যতে ফ্রি ভার্সনে বিজ্ঞাপন এলে, বিজ্ঞাপনমুক্ত প্ল্যান নিলে কোনো বিজ্ঞাপন দেখাবে না। '
            'প্ল্যান চালু হলে এখান থেকেই নিতে পারবেন।',
        'Kinbo has no ads today. If the free version gets ads later, the ad-free plan will show none. '
            'You will be able to get it right here once it launches.',
      );
  String get ok => t('ঠিক আছে', 'OK');
}

/// Strings for the current language.
final stringsProvider = Provider<AppStrings>((ref) {
  final locale = ref.watch(localeProvider);
  return AppStrings(locale.languageCode == 'bn');
});

extension StringsX on WidgetRef {
  AppStrings get s => watch(stringsProvider);
}
