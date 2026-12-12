import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:android_intent_plus/android_intent.dart';
import 'package:flutter/material.dart' as material;
import 'package:flutter/services.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:livekit_client/livekit_client.dart' as livekit;
import 'smash_point_championship.dart';


/// Launch a game using the current device's supported app/launcher route.
/// Browsers cannot inspect installed desktop apps; custom protocols may ask
/// the user to confirm before opening Steam or another installed launcher.
Future<void> _launchGameForDevice(Map<String, String> game) async {
  final packageName = game['package']?.trim();
  final website = game['website']?.trim();
  final iosUrl = game['ios']?.trim();
  final desktopLaunch = game['desktopLaunch']?.trim();

  Future<bool> openExternal(String? value) async {
    if (value == null || value.isEmpty) return false;
    final uri = Uri.tryParse(value);
    if (uri == null) return false;
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  // Android: open the installed app directly; otherwise its official store.
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    if (packageName != null && packageName.isNotEmpty) {
      try {
        await AndroidIntent(
          action: 'android.intent.action.MAIN',
          category: 'android.intent.category.LAUNCHER',
          package: packageName,
        ).launch();
        return;
      } catch (_) {}
      if (await openExternal(game['store'])) return;
    }
    if (await openExternal(website)) return;
  }

  // iPhone/iPad: publisher universal links may open the installed app;
  // otherwise send the user to the official App Store page when supplied.
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
    if (iosUrl != null && iosUrl.isNotEmpty) {
      if (await openExternal(iosUrl)) return;
    }
    if (await openExternal(website)) return;
  }

  // Windows/macOS/Linux: use the installed desktop launcher protocol when
  // known (for example Steam); fall back to the publisher's official page.
  if (!kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
       defaultTargetPlatform == TargetPlatform.macOS ||
       defaultTargetPlatform == TargetPlatform.linux)) {
    if (await openExternal(desktopLaunch)) return;
    if (await openExternal(website)) return;
  }

  // Web/Chrome: try an Android intent for Android game entries, then the
  // official publisher/store page. Desktop launch protocols may be blocked
  // by browser policy and are therefore not assumed to have succeeded.
  if (kIsWeb && packageName != null && packageName.isNotEmpty) {
    final intent = Uri.parse(
      'intent://launch/#Intent;scheme=android-app;package=$packageName;end',
    );
    if (await openExternal(intent.toString())) return;
  }
  if (kIsWeb && desktopLaunch != null && desktopLaunch.isNotEmpty) {
    if (await openExternal(desktopLaunch)) return;
  }
  if (await openExternal(website)) return;
  if (await openExternal(game['store'])) return;
}

const String supabaseUrl = 'https://mljecunjrfgicasyhwac.supabase.co';
const String firebaseWebVapidKey = 'BEdtpbTmREuw47VFEzamd7b6cnJSPfqqdhNE41fsreD15yrctWf7h9RJE5gTGJvKoKLPltcbN1p6LFEGdFRJVOo';
bool _firebaseWebReady = false;
const String supabasePublishableKey = String.fromEnvironment(
  'SUPABASE_PUBLISHABLE_KEY',
  defaultValue: 'sb_publishable_wEsKbJU1SvggtGJGPNeVew_uNquBwOI',
);


// App-wide translated Text widget. Keeping a const constructor means existing
// const widget trees remain valid; translation happens when each widget builds.
class Text extends StatelessWidget {
  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  const Text(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
  });

  @override
  Widget build(BuildContext context) {
    // Register this widget as a language-dependent descendant. This makes
    // already-open pages and dialogs repaint immediately after language change.
    _LanguageScope.of(context);
    return material.Text(
      tr(data),
      style: style,
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: overflow,
    );
  }
}

// Selectable user-facing text must participate in the same app-wide translation
// notifications as ordinary Text widgets. Data/code values remain SelectableText.
class LocalizedSelectableText extends StatelessWidget {
  const LocalizedSelectableText(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
  });

  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    _LanguageScope.of(context);
    return SelectableText(tr(data), style: style, textAlign: textAlign);
  }
}

class _LanguageScope extends InheritedNotifier<ValueNotifier<String>> {
  const _LanguageScope({
    required ValueNotifier<String> notifier,
    required super.child,
  }) : super(notifier: notifier);

  static String of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_LanguageScope>();
    return scope?.notifier?.value ?? appLanguage.value;
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await livekit.LiveKitClient.initialize();

  if (supabasePublishableKey.isNotEmpty) {
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabasePublishableKey,
      // On web, exchange the callback only after the listener is attached.
      // This prevents losing the one-time passwordRecovery event on cold start.
      authOptions: FlutterAuthClientOptions(detectSessionInUri: !kIsWeb),
    );
  }

  if (kIsWeb) {
    try {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: 'AIzaSyDy75ggyAbrsCjXGlqahRjxqfA8TUwhDJs',
          authDomain: 'kickoff-wins.firebaseapp.com',
          projectId: 'kickoff-wins',
          storageBucket: 'kickoff-wins.firebasestorage.app',
          messagingSenderId: '269534824496',
          appId: '1:269534824496:web:ff1fc62402282b02f885f5',
          measurementId: 'G-MRBDC8P3YB',
        ),
      );
      _firebaseWebReady = true;
      FirebaseMessaging.instance.onTokenRefresh.listen((token) {
        unawaited(_saveWebPushToken(token));
      });
    } catch (error) {
      debugPrint('Firebase Web initialization failed: $error');
    }
  }

  final auth = Supabase.instance.client.auth;
  auth.onAuthStateChange.listen((data) {
    if (data.event == AuthChangeEvent.passwordRecovery) {
      _setPasswordRecoveryActive(true);
    }
  }, onError: (error, stackTrace) {
    _showGlobalAuthMessage('Tatizo la uthibitisho wa akaunti: $error');
  });

  // Dart's client-only Supabase Auth flow uses implicit callbacks by default
  // (tokens in the URL fragment), while PKCE callbacks use ?code=.
  // Process either format after the listener is attached so passwordRecovery
  // is received before the app chooses between the reset page and home screen.
  final callbackUri = Uri.base;
  final callbackFragment = Uri.splitQueryString(callbackUri.fragment);
  final hasImplicitAuthTokens =
      callbackFragment.containsKey('access_token') &&
      callbackFragment.containsKey('refresh_token');
  final hasPkceAuthCode = callbackUri.queryParameters.containsKey('code');
  if (supabaseReady && kIsWeb && (hasPkceAuthCode || hasImplicitAuthTokens)) {
    try {
      await auth.getSessionFromUrl(callbackUri);
    } on AuthException catch (error) {
      _showGlobalAuthMessage('Kiungo cha kubadilisha nenosiri hakitumiki tena: ${error.message}');
    } catch (error) {
      _showGlobalAuthMessage('Imeshindikana kuthibitisha kiungo: $error');
    }
  }

  runApp(const KickOffWinsApp());
}

Future<void> _saveWebPushToken(String token) async {
  if (!kIsWeb || !supabaseReady) return;
  final user = Supabase.instance.client.auth.currentUser;
  if (user == null) return;
  await Supabase.instance.client.from('push_subscriptions').upsert({
    'user_id': user.id,
    'endpoint': token,
    'subscription': {
      'provider': 'firebase',
      'platform': 'web',
      'token': token,
    },
    'updated_at': DateTime.now().toUtc().toIso8601String(),
  }, onConflict: 'endpoint');
}

Future<void> _enableWebPushNotifications(BuildContext context) async {
  if (!_firebaseWebReady || !supabaseReady) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Firebase haijaanzishwa. Tafadhali refresh ukurasa.')),
    );
    return;
  }
  if (Supabase.instance.client.auth.currentUser == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Ingia kwenye akaunti kwanza ili kuwasha taarifa.')),
    );
    return;
  }
  try {
    final settings = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    if (settings.authorizationStatus == AuthorizationStatus.denied) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ruhusa ya notifications imekataliwa kwenye Chrome.')),
      );
      return;
    }
    final token = await FirebaseMessaging.instance.getToken(
      vapidKey: firebaseWebVapidKey,
      serviceWorkerScriptPath: Uri.base.resolve('/Kickoff-wins-gifts-/firebase-messaging-sw.js').toString(),
    );
    if (token == null || token.isEmpty) {
      throw StateError('Chrome haikutoa Firebase token.');
    }
    await _saveWebPushToken(token);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Chrome notifications zimewashwa kikamilifu.')),
    );
  } catch (error) {
    debugPrint('Enable web push failed: $error');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Imeshindikana kuwasha notifications: $error')),
    );
  }
}

Future<void> _sendWebPushTest(BuildContext context) async {
  if (Supabase.instance.client.auth.currentUser == null) return;
  try {
    final response = await Supabase.instance.client.functions.invoke(
      'send-firebase-push',
      body: {
        'title': 'KICK OFF AND WINS',
        'body': 'Chrome push notifications zimeunganishwa. Mfumo uko tayari kukutumia taarifa.',
        'url': '/',
      },
    );
    if (response.status < 200 || response.status >= 300 ||
        response.data is Map && response.data['success'] != true) {
      throw StateError('Push test failed: ${response.data}');
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Jaribio la Chrome limetumwa.'))),
      );
    }
  } catch (error) {
    debugPrint('Chrome push test failed: $error');
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${tr('Jaribio la Chrome limeshindwa: ')}$error')),
      );
    }
  }
}


Future<void> _sendDarsmsTest(BuildContext context) async {
  if (Supabase.instance.client.auth.currentUser?.email?.toLowerCase() !=
      'mbisemeshack102@gmail.com') {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('SMS test is restricted to the system owner.')),
    );
    return;
  }
  try {
    final response = await Supabase.instance.client.functions.invoke(
      'send-darsms-sms',
      body: {
        'to': '0725110652',
        'message': 'KICK OFF AND WINS: Huu ni ujumbe wa majaribio wa kuthibitisha muunganisho wa SMS wa DARSMS. Usijibu ujumbe huu.',
      },
    );
    if (response.status < 200 || response.status >= 300 ||
        response.data is Map && response.data['success'] != true) {
      throw StateError('DARSMS SMS test failed: ${response.data}');
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('SMS imekubaliwa na DARSMS na kuwekwa kwenye foleni.')),
      );
    }
  } catch (error) {
    debugPrint('DARSMS SMS test failed: $error');
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('SMS ya majaribio imeshindwa: $error')),
      );
    }
  }
}

bool get supabaseReady => supabasePublishableKey.isNotEmpty;

/// App-wide language preference. English is the default; Swahili can be selected
/// from the language menu in the main app bar.
final ValueNotifier<String> appLanguage = ValueNotifier<String>('en');

const Map<String, Map<String, String>> _appTranslations = {
  'en': {
    "Jaribu SMS ya majaribio": "Send test SMS",
    "Firebase haijaanzishwa. Tafadhali refresh ukurasa.": "Firebase has not initialized. Please refresh the page.",
    "Ingia kwenye akaunti kwanza ili kuwasha taarifa.": "Sign in first to enable notifications.",
    "Ruhusa ya notifications imekataliwa kwenye Chrome.": "Notification permission was denied in Chrome.",
    "Chrome notifications zimewashwa kikamilifu.": "Chrome notifications have been enabled.",
    "Imeshindikana kuwasha notifications: ": "Could not enable notifications: ",
    "Washa taarifa za Chrome": "Enable Chrome notifications",
    "Jaribu notification ya Chrome": "Send Chrome test notification",
    "Jaribio la Chrome limetumwa.": "Chrome test notification sent.",
    "Jaribio la Chrome limeshindwa: ": "Chrome test failed: ",

    "Continue with Facebook": "Continue with Facebook",
    "Continue with phone number": "Continue with phone number",
    "Sign in with phone": "Sign in with phone",
    "Phone number": "Phone number",
    "Include country code, for example +255": "Include country code, for example +255",
    "Send code": "Send code",
    "Enter a valid phone number with country code.": "Enter a valid phone number with country code.",
    "Verify phone number": "Verify phone number",
    "SMS verification code": "SMS verification code",
    "Verify and sign in": "Verify and sign in",
    "Phone number verified. You are signed in.": "Phone number verified. You are signed in.",
    "Cancel": "Cancel",
    "Continue with Google": "Continue with Google",
    "Please wait...": "Please wait...",
    "FREE TRIAL ACTIVE": "FREE TRIAL ACTIVE",
    "YOUR SUBSCRIPTION STATUS": "YOUR SUBSCRIPTION STATUS",
    "Your free 7-day trial is active. You can use organizer features without paying.": "Your free 7-day trial is active. You can use organizer features without paying.",
    "days remaining": "days remaining",
    "Free trial": "Free trial",
    "Admin amekuruhusu kuendelea na mashindano.": "The Admin has approved you to continue in this tournament.",
    "Admin amekuondoa au amekataa ombi lako la kushiriki. Wasiliana na Admin ikiwa unahitaji ufafanuzi.": "The Admin has removed you or rejected your participation request. Contact the Admin if you need clarification.",

    "MATOKEO NA MAPATO": "RESULTS & INCOME",
    "WEKA MATOKEO": "ENTER RESULTS",
    "MAPATO HALISI YALIYOTHIBITISHWA": "CONFIRMED ACTUAL INCOME",
    "MATOKEO YA eFOOTBALL": "eFOOTBALL RESULTS",
    "MATOKEO YA BATTLE ROYALE": "BATTLE ROYALE RESULTS",
    "Jina la mchezaji / timu": "Player / team name",
    "Magoli yaliyofungwa": "Goals scored",
    "Magoli ya mpinzani": "Opponent goals",
    "Kills": "Kills",
    "Nafasi ya mwisho": "Final placement",
    "Pointi za jumla": "Total points",
    "Taarifa hizi ni za kuangalia tu; wanachama hawawezi kuzibadilisha.": "This information is view-only; members cannot change it.",

    'team_label': 'Team', 'points_label': 'Points', 'wins_label': 'Wins',
    'draws_label': 'Draws', 'losses_label': 'Losses',
    'goal_difference_label': 'Goal difference',
    'leaderboard_title': 'LEADERBOARD & RESULTS',
    'match_timer_title': 'MATCH TIMER',
    'no_results_yet': 'No results have been added yet.',
    'reports_title': 'PLAYER REPORTS',
    'account': 'Account', 'home': 'Home', 'tournaments': 'Tournaments',
    'match_rooms': 'Match Rooms', 'language': 'Language',
    'swahili': 'Swahili', 'english': 'English', 'choose_language': 'Choose language',
    'play_compete_win': 'PLAY. COMPETE. WIN.',
    'your_tournaments': 'Your tournaments,\nyour victory!',
    'join_players': 'Join players, create teams and track results in one place.',
    'choose_game': 'CHOOSE A GAME', 'main_features': 'KEY FEATURES',
    'solo_duo_squad': 'Solo, Duo and Squad',
    'play_alone_team': 'Play alone or as a team.',
    'match_rooms_invite': 'Match Rooms and Invite Codes',
    'join_with_code': 'Join a room using an invite code.',
    'live_chat_voice': 'Live Chat and Voice Rooms',
    'communicate_players': 'Communicate with players in your room.',
    'results_rankings': 'Results and Rankings',
    'track_progress': 'Track tournament standings and progress.',
    'supabase_ready': 'Supabase connected',
    'supabase_waiting': 'Supabase: waiting for Publishable Key',
    "Edit platform payment details": "Edit platform payment details",
    "Platform payment destination": "Platform payment destination",
    "Change payment numbers": "Change payment numbers",
    "Copy number": "Copy number",
    "Payment number copied.": "Payment number copied.",
    "Payment details updated successfully.": "Payment details updated successfully.",
    "Could not save payment details": "Could not save payment details",
    "At least one payment number is required.": "At least one payment number is required.",
    "Enter the account holder name.": "Enter the account holder name.",
    "Create a new password": "Create a new password",
    "Enter your new password below to secure your account.": "Enter your new password below to secure your account.",
    "New password": "New password",
    "Use at least 8 characters.": "Use at least 8 characters.",
    "Confirm new password": "Confirm new password",
    "Save new password": "Save new password",
    "Saving...": "Saving...",
    "Use at least 8 characters for your new password.": "Use at least 8 characters for your new password.",
    "The passwords do not match.": "The passwords do not match.",
    "Password updated. Sign in with your new password.": "Password updated. Sign in with your new password.",
    "Could not update password": "Could not update password",
  },
  'sw': {
    "Jaribu SMS ya majaribio": "Jaribu SMS ya majaribio",
    "Firebase haijaanzishwa. Tafadhali refresh ukurasa.": "Firebase haijaanzishwa. Tafadhali refresh ukurasa.",
    "Ingia kwenye akaunti kwanza ili kuwasha taarifa.": "Ingia kwenye akaunti kwanza ili kuwasha taarifa.",
    "Ruhusa ya notifications imekataliwa kwenye Chrome.": "Ruhusa ya notifications imekataliwa kwenye Chrome.",
    "Chrome notifications zimewashwa kikamilifu.": "Chrome notifications zimewashwa kikamilifu.",
    "Imeshindikana kuwasha notifications: ": "Imeshindikana kuwasha notifications: ",
    "Washa taarifa za Chrome": "Washa taarifa za Chrome",
    "Jaribu notification ya Chrome": "Jaribu notification ya Chrome",
    "Jaribio la Chrome limetumwa.": "Jaribio la Chrome limetumwa.",
    "Jaribio la Chrome limeshindwa: ": "Jaribio la Chrome limeshindwa: ",

    "Continue with Facebook": "Endelea kwa Facebook",
    "Continue with phone number": "Endelea kwa namba ya simu",
    "Sign in with phone": "Ingia kwa simu",
    "Phone number": "Namba ya simu",
    "Include country code, for example +255": "Weka msimbo wa nchi, mfano +255",
    "Send code": "Tuma msimbo",
    "Enter a valid phone number with country code.": "Weka namba sahihi yenye msimbo wa nchi.",
    "Verify phone number": "Thibitisha namba ya simu",
    "SMS verification code": "Msimbo wa uthibitisho wa SMS",
    "Verify and sign in": "Thibitisha na uingie",
    "Phone number verified. You are signed in.": "Namba imethibitishwa. Umeingia.",
    "Cancel": "Ghairi",
    "Continue with Google": "Endelea kwa Google",
    "Please wait...": "Subiri...",
    "FREE TRIAL ACTIVE": "JARIBIO LA BURE LINAENDELEA",
    "YOUR SUBSCRIPTION STATUS": "HALI YA USAJILI WAKO",
    "Your free 7-day trial is active. You can use organizer features without paying.": "Jaribio lako la bure la siku 7 linaendelea. Unaweza kutumia vipengele vya mwandaaji bila kulipa.",
    "days remaining": "siku zimebaki",
    "Free trial": "Jaribio la bure",
    "Admin amekuruhusu kuendelea na mashindano.": "Admin amekuruhusu kuendelea na mashindano.",
    "Admin amekuondoa au amekataa ombi lako la kushiriki. Wasiliana na Admin ikiwa unahitaji ufafanuzi.": "Admin amekuondoa au amekataa ombi lako la kushiriki. Wasiliana na Admin ikiwa unahitaji ufafanuzi.",

    "USIMAMIZI WA MASHINDANO • ADMIN": "USIMAMIZI WA MASHINDANO • ADMIN",
    "BEI YA KUINGIA": "BEI YA KUINGIA",
    "NAMBA YA MALIPO YA ADMIN": "NAMBA YA MALIPO YA ADMIN",
    "BAJETI, MAPATO NA MATUMIZI": "BAJETI, MAPATO NA MATUMIZI",
    "UJUMBE WA ADMIN KWA MEMBA": "UJUMBE WA ADMIN KWA MEMBA",
    "HIFADHI BEI": "HIFADHI BEI",
    "HIFADHI NAMBA YA MALIPO": "HIFADHI NAMBA YA MALIPO",
    "HIFADHI NA ONYESHA KWA MEMBA": "HIFADHI NA ONYESHA KWA MEMBA",
    "APPROVE / ONDOA WASHIRIKI • ADMIN": "IDHINISHA / ONDOA WASHIRIKI • ADMIN",
    "FUTA POINTI / MATOKEO": "FUTA POINTI / MATOKEO",
    "Una uhakika unataka kufuta matokeo haya?": "Una uhakika unataka kufuta matokeo haya?",
    "Admin bado hajaweka taarifa za bajeti au mapato.": "Admin bado hajaweka taarifa za bajeti au mapato.",
    "Hakuna ujumbe mpya wa Admin.": "Hakuna ujumbe mpya wa Admin.",
    "Mtoa huduma (M-Pesa/Airtel Money/Tigo Pesa/Benki)": "Mtoa huduma (M-Pesa/Airtel Money/Tigo Pesa/Benki)",
    "Jina la mmiliki wa akaunti": "Jina la mmiliki wa akaunti",
    "Namba ya malipo / akaunti": "Namba ya malipo / akaunti",
    "Namba ya simu (hiari)": "Namba ya simu (hiari)",
    "Bei ya kuingia (TZS)": "Bei ya kuingia (TZS)",
    "Jina / kichwa cha taarifa": "Jina / kichwa cha taarifa",
    "Maelezo ya ziada (hiari)": "Maelezo ya ziada (hiari)",
    "Aina ya taarifa": "Aina ya taarifa",
    "Aina ya akaunti": "Aina ya akaunti",
    "Sarafu": "Sarafu",
    "Sarafu ya mashindano": "Sarafu ya mashindano",
    "Sarafu ya zawadi": "Sarafu ya zawadi",
    "Ada ya kuingia": "Ada ya kuingia",
    "Ada ya kuingia (0 = bure)": "Ada ya kuingia (0 = bure)",
    "Income and expenses are recorded in the selected tournament currency; currencies are never converted automatically.": "Mapato na matumizi yatarekodiwa kwa sarafu ya mashindano; sarafu hazibadilishwi moja kwa moja.",
    "Income report must use the tournament currency and be positive.": "Ripoti ya mapato itumie sarafu ya mashindano na kiasi kiwe zaidi ya sifuri.",
    "Bajeti": "Bajeti", "Mapato": "Mapato", "Matumizi": "Matumizi", "Zawadi": "Zawadi",
    "Malipo ya simu": "Malipo ya simu", "Benki": "Benki",
    "Huna ruhusa ya kusimamia mashindano haya.": "Huna ruhusa ya kusimamia mashindano haya.",

    "MATOKEO NA MAPATO": "MATOKEO NA MAPATO",
    "WEKA MATOKEO": "WEKA MATOKEO",
    "MAPATO HALISI YALIYOTHIBITISHWA": "MAPATO HALISI YALIYOTHIBITISHWA",
    "MATOKEO YA eFOOTBALL": "MATOKEO YA eFOOTBALL",
    "MATOKEO YA BATTLE ROYALE": "MATOKEO YA BATTLE ROYALE",
    "Jina la mchezaji / timu": "Jina la mchezaji / timu",
    "Magoli yaliyofungwa": "Magoli yaliyofungwa",
    "Magoli ya mpinzani": "Magoli ya mpinzani",
    "Kills": "Kills",
    "Nafasi ya mwisho": "Nafasi ya mwisho",
    "Pointi za jumla": "Pointi za jumla",
    "Taarifa hizi ni za kuangalia tu; wanachama hawawezi kuzibadilisha.": "Taarifa hizi ni za kuangalia tu; wanachama hawawezi kuzibadilisha.",

    'team_label': 'Timu', 'points_label': 'Pointi', 'wins_label': 'Ushindi',
    'draws_label': 'Sare', 'losses_label': 'Vipigo',
    'goal_difference_label': 'Tofauti ya magoli',
    'leaderboard_title': 'NAFASI NA MATOKEO',
    'match_timer_title': 'MUDA WA MECHI',
    'no_results_yet': 'Bado hakuna matokeo yaliyowekwa.',
    'reports_title': 'RIPOTI ZA WACHEZAJI',
    'account': 'Akaunti', 'home': 'Nyumbani', 'tournaments': 'Mashindano',
    'match_rooms': 'Vyumba vya Mechi', 'language': 'Lugha',
    'swahili': 'Kiswahili', 'english': 'English', 'choose_language': 'Chagua lugha',
    'play_compete_win': 'CHEZA. SHINDANA. SHINDA.',
    'your_tournaments': 'Mashindano yako,\nushindi wako!',
    'join_players': 'Jiunge na wachezaji, tengeneza timu na fuatilia matokeo sehemu moja.',
    'choose_game': 'CHAGUA MCHEZO', 'main_features': 'VIPENGELE VIKUU',
    'solo_duo_squad': 'Solo, Duo na Squad',
    'play_alone_team': 'Cheza mwenyewe au kwa timu.',
    'match_rooms_invite': 'Match Rooms na Invite Codes',
    'join_with_code': 'Jiunge kwenye chumba kwa kutumia code.',
    'live_chat_voice': 'Live Chat na Voice Rooms',
    'communicate_players': 'Wasiliana na washiriki wa chumba chako.',
    'results_rankings': 'Matokeo na Rankings',
    'track_progress': 'Fuatilia nafasi na maendeleo ya mashindano.',
    'supabase_ready': 'Supabase imeunganishwa',
    'supabase_waiting': 'Supabase: inasubiri Publishable Key',
    "Edit platform payment details": "Badilisha taarifa za malipo ya mfumo",
    "Platform payment destination": "Taarifa za kupokea malipo ya mfumo",
    "Change payment numbers": "Badilisha namba za malipo",
    "Copy number": "Nakili namba",
    "Payment number copied.": "Namba ya malipo imenakiliwa.",
    "Payment details updated successfully.": "Taarifa za malipo zimebadilishwa kikamilifu.",
    "Could not save payment details": "Imeshindikana kuhifadhi taarifa za malipo",
    "At least one payment number is required.": "Weka angalau namba moja ya malipo.",
    "Enter the account holder name.": "Weka jina la mmiliki wa akaunti.",
    "Create a new password": "Tengeneza siri mpya",
    "Enter your new password below to secure your account.": "Ingiza siri yako mpya hapa chini ili kulinda akaunti yako.",
    "New password": "Siri mpya",
    "Use at least 8 characters.": "Tumia angalau herufi au namba 8.",
    "Confirm new password": "Thibitisha siri mpya",
    "Save new password": "Hifadhi siri mpya",
    "Saving...": "Inahifadhi...",
    "Use at least 8 characters for your new password.": "Siri mpya iwe na angalau herufi au namba 8.",
    "The passwords do not match.": "Siri ulizoingiza hazifanani.",
    "Password updated. Sign in with your new password.": "Siri imebadilishwa. Ingia kwa kutumia siri yako mpya.",
    "Could not update password": "Imeshindikana kubadilisha siri",
  },
  'fr': {
    "Jaribu SMS ya majaribio": "Envoyer un SMS de test",
    "Firebase haijaanzishwa. Tafadhali refresh ukurasa.": "Firebase n’a pas démarré. Veuillez actualiser la page.",
    "Ingia kwenye akaunti kwanza ili kuwasha taarifa.": "Connectez-vous d’abord pour activer les notifications.",
    "Ruhusa ya notifications imekataliwa kwenye Chrome.": "L’autorisation des notifications a été refusée dans Chrome.",
    "Chrome notifications zimewashwa kikamilifu.": "Les notifications Chrome sont activées.",
    "Imeshindikana kuwasha notifications: ": "Impossible d’activer les notifications : ",
    "Washa taarifa za Chrome": "Activer les notifications Chrome",
    "Jaribu notification ya Chrome": "Envoyer une notification test Chrome",
    "Jaribio la Chrome limetumwa.": "La notification test Chrome a été envoyée.",
    "Jaribio la Chrome limeshindwa: ": "Échec du test Chrome : ",

    "Continue with Facebook": "Continuer avec Facebook",
    "Continue with phone number": "Continuer avec un numéro de téléphone",
    "Sign in with phone": "Connexion par téléphone",
    "Phone number": "Numéro de téléphone",
    "Include country code, for example +255": "Incluez l’indicatif du pays, par exemple +255",
    "Send code": "Envoyer le code",
    "Enter a valid phone number with country code.": "Saisissez un numéro valide avec l’indicatif du pays.",
    "Verify phone number": "Vérifier le numéro de téléphone",
    "SMS verification code": "Code de vérification SMS",
    "Verify and sign in": "Vérifier et se connecter",
    "Phone number verified. You are signed in.": "Numéro vérifié. Vous êtes connecté.",
    "Cancel": "Annuler",
    "Continue with Google": "Continuer avec Google",
    "Please wait...": "Veuillez patienter...",
    "FREE TRIAL ACTIVE": "ESSAI GRATUIT EN COURS",
    "YOUR SUBSCRIPTION STATUS": "ÉTAT DE VOTRE ABONNEMENT",
    "Your free 7-day trial is active. You can use organizer features without paying.": "Votre essai gratuit de 7 jours est actif. Vous pouvez utiliser les fonctions d’organisateur sans payer.",
    "days remaining": "jours restants",
    "Free trial": "Essai gratuit",
    "Admin amekuruhusu kuendelea na mashindano.": "L’administrateur vous autorise à continuer dans ce tournoi.",
    "Admin amekuondoa au amekataa ombi lako la kushiriki. Wasiliana na Admin ikiwa unahitaji ufafanuzi.": "L’administrateur vous a retiré du tournoi ou a refusé votre demande. Contactez-le pour plus de précisions.",

    "USIMAMIZI WA MASHINDANO • ADMIN": "GESTION DU TOURNOI • ADMIN",
    "BEI YA KUINGIA": "FRAIS D’INSCRIPTION",
    "NAMBA YA MALIPO YA ADMIN": "NUMÉRO DE PAIEMENT ADMIN",
    "BAJETI, MAPATO NA MATUMIZI": "BUDGET, REVENUS ET DÉPENSES",
    "UJUMBE WA ADMIN KWA MEMBA": "MESSAGES DE L’ADMIN AUX MEMBRES",
    "HIFADHI BEI": "ENREGISTRER LE TARIF",
    "HIFADHI NAMBA YA MALIPO": "ENREGISTRER LE PAIEMENT",
    "HIFADHI NA ONYESHA KWA MEMBA": "ENREGISTRER ET AFFICHER AUX MEMBRES",
    "APPROVE / ONDOA WASHIRIKI • ADMIN": "APPROUVER / RETIRER DES JOUEURS • ADMIN",
    "FUTA POINTI / MATOKEO": "SUPPRIMER LES POINTS / RÉSULTATS",
    "Una uhakika unataka kufuta matokeo haya?": "Voulez-vous vraiment supprimer ces résultats ?",
    "Admin bado hajaweka taarifa za bajeti au mapato.": "L’admin n’a pas encore ajouté de budget ni de revenus.",
    "Hakuna ujumbe mpya wa Admin.": "Aucun nouveau message de l’admin.",
    "Mtoa huduma (M-Pesa/Airtel Money/Tigo Pesa/Benki)": "Fournisseur (M-Pesa/Airtel Money/Tigo Pesa/Banque)",
    "Jina la mmiliki wa akaunti": "Nom du titulaire du compte",
    "Namba ya malipo / akaunti": "Numéro de paiement / compte",
    "Namba ya simu (hiari)": "Numéro de téléphone (facultatif)",
    "Bei ya kuingia (TZS)": "Frais d’inscription (TZS)",
    "Jina / kichwa cha taarifa": "Titre de l’entrée",
    "Maelezo ya ziada (hiari)": "Détails supplémentaires (facultatif)",
    "Aina ya taarifa": "Type d’entrée",
    "Aina ya akaunti": "Type de compte",
    "Sarafu": "Devise",
    "Sarafu ya mashindano": "Devise du tournoi",
    "Sarafu ya zawadi": "Devise du prix",
    "Ada ya kuingia": "Frais d’entrée",
    "Ada ya kuingia (0 = bure)": "Frais d’entrée (0 = gratuit)",
    "Income and expenses are recorded in the selected tournament currency; currencies are never converted automatically.": "Les revenus et dépenses utilisent la devise du tournoi, sans conversion automatique.",
    "Income report must use the tournament currency and be positive.": "Le rapport de revenus doit utiliser la devise du tournoi et un montant positif.",
    "Bajeti": "Budget", "Mapato": "Revenus", "Matumizi": "Dépenses", "Zawadi": "Prix",
    "Malipo ya simu": "Paiement mobile", "Benki": "Banque",
    "Huna ruhusa ya kusimamia mashindano haya.": "Vous n’êtes pas autorisé à gérer ce tournoi.",

    "MATOKEO NA MAPATO": "RÉSULTATS ET REVENUS",
    "WEKA MATOKEO": "SAISIR LES RÉSULTATS",
    "MAPATO HALISI YALIYOTHIBITISHWA": "REVENUS RÉELLEMENT CONFIRMÉS",
    "MATOKEO YA eFOOTBALL": "RÉSULTATS eFOOTBALL",
    "MATOKEO YA BATTLE ROYALE": "RÉSULTATS BATTLE ROYALE",
    "Jina la mchezaji / timu": "Nom du joueur / équipe",
    "Magoli yaliyofungwa": "Buts marqués",
    "Magoli ya mpinzani": "Buts adverses",
    "Kills": "Éliminations",
    "Nafasi ya mwisho": "Classement final",
    "Pointi za jumla": "Points totaux",
    "Taarifa hizi ni za kuangalia tu; wanachama hawawezi kuzibadilisha.": "Ces informations sont en lecture seule pour les membres.",

    'team_label': 'Équipe', 'points_label': 'Points', 'wins_label': 'Victoires',
    'draws_label': 'Matchs nuls', 'losses_label': 'Défaites',
    'goal_difference_label': 'Différence de buts',
    'leaderboard_title': 'CLASSEMENT ET RÉSULTATS',
    'match_timer_title': 'CHRONOMÈTRE DU MATCH',
    'no_results_yet': 'Aucun résultat n’a encore été ajouté.',
    'reports_title': 'RAPPORTS DES JOUEURS',
    'account': 'Compte', 'home': 'Accueil', 'tournaments': 'Tournois',
    'match_rooms': 'Salons de match', 'language': 'Langue',
    'swahili': 'Swahili', 'english': 'Anglais', 'choose_language': 'Choisir la langue',
    'play_compete_win': 'JOUER. CONCOURIR. GAGNER.',
    'your_tournaments': 'Vos tournois,\nvotre victoire !',
    'join_players': 'Rejoignez des joueurs, créez des équipes et suivez les résultats au même endroit.',
    'choose_game': 'CHOISIR UN JEU', 'main_features': 'FONCTIONNALITÉS PRINCIPALES',
    'solo_duo_squad': 'Solo, Duo et Escouade',
    'play_alone_team': 'Jouez seul ou en équipe.',
    'match_rooms_invite': 'Salons de match et codes d’invitation',
    'join_with_code': 'Rejoignez un salon avec un code.',
    'live_chat_voice': 'Chat en direct et salons vocaux',
    'communicate_players': 'Communiquez avec les joueurs de votre salon.',
    'results_rankings': 'Résultats et classements',
    'track_progress': 'Suivez le classement et la progression du tournoi.',
    'supabase_ready': 'Supabase connecté',
    'supabase_waiting': 'Supabase : clé publique en attente',
    "Edit platform payment details": "Modifier les coordonnées de paiement",
    "Platform payment destination": "Coordonnées de paiement de la plateforme",
    "Change payment numbers": "Modifier les numéros de paiement",
    "Copy number": "Copier le numéro",
    "Payment number copied.": "Numéro de paiement copié.",
    "Payment details updated successfully.": "Les coordonnées de paiement ont été mises à jour.",
    "Could not save payment details": "Impossible d’enregistrer les coordonnées de paiement",
    "At least one payment number is required.": "Au moins un numéro de paiement est requis.",
    "Enter the account holder name.": "Saisissez le nom du titulaire du compte.",
    "Create a new password": "Créer un nouveau mot de passe",
    "Enter your new password below to secure your account.": "Saisissez ci-dessous votre nouveau mot de passe pour sécuriser votre compte.",
    "New password": "Nouveau mot de passe",
    "Use at least 8 characters.": "Utilisez au moins 8 caractères.",
    "Confirm new password": "Confirmer le nouveau mot de passe",
    "Save new password": "Enregistrer le nouveau mot de passe",
    "Saving...": "Enregistrement...",
    "Use at least 8 characters for your new password.": "Le nouveau mot de passe doit contenir au moins 8 caractères.",
    "The passwords do not match.": "Les mots de passe ne correspondent pas.",
    "Password updated. Sign in with your new password.": "Mot de passe modifié. Connectez-vous avec votre nouveau mot de passe.",
    "Could not update password": "Impossible de modifier le mot de passe",
  },
  'ar': {
    "Jaribu SMS ya majaribio": "إرسال رسالة تجريبية",
    "Firebase haijaanzishwa. Tafadhali refresh ukurasa.": "لم يتم تشغيل Firebase. يرجى تحديث الصفحة.",
    "Ingia kwenye akaunti kwanza ili kuwasha taarifa.": "سجّل الدخول أولاً لتفعيل الإشعارات.",
    "Ruhusa ya notifications imekataliwa kwenye Chrome.": "تم رفض إذن الإشعارات في Chrome.",
    "Chrome notifications zimewashwa kikamilifu.": "تم تفعيل إشعارات Chrome.",
    "Imeshindikana kuwasha notifications: ": "تعذر تفعيل الإشعارات: ",
    "Washa taarifa za Chrome": "تفعيل إشعارات Chrome",
    "Jaribu notification ya Chrome": "إرسال إشعار تجريبي من Chrome",
    "Jaribio la Chrome limetumwa.": "تم إرسال إشعار Chrome التجريبي.",
    "Jaribio la Chrome limeshindwa: ": "فشل اختبار Chrome: ",

    "Continue with Facebook": "المتابعة باستخدام Facebook",
    "Continue with phone number": "المتابعة برقم الهاتف",
    "Sign in with phone": "تسجيل الدخول بالهاتف",
    "Phone number": "رقم الهاتف",
    "Include country code, for example +255": "أدرج رمز الدولة، مثل ‎+255",
    "Send code": "إرسال الرمز",
    "Enter a valid phone number with country code.": "أدخل رقم هاتف صحيحًا مع رمز الدولة.",
    "Verify phone number": "التحقق من رقم الهاتف",
    "SMS verification code": "رمز التحقق عبر SMS",
    "Verify and sign in": "تحقق وسجّل الدخول",
    "Phone number verified. You are signed in.": "تم التحقق من رقم الهاتف. تم تسجيل الدخول.",
    "Cancel": "إلغاء",
    "Continue with Google": "المتابعة باستخدام Google",
    "Please wait...": "يرجى الانتظار...",
    "FREE TRIAL ACTIVE": "الفترة التجريبية المجانية نشطة",
    "YOUR SUBSCRIPTION STATUS": "حالة اشتراكك",
    "Your free 7-day trial is active. You can use organizer features without paying.": "فترتك التجريبية المجانية لمدة 7 أيام نشطة. يمكنك استخدام ميزات المنظم دون دفع.",
    "days remaining": "أيام متبقية",
    "Free trial": "تجربة مجانية",
    "Admin amekuruhusu kuendelea na mashindano.": "وافق المسؤول على استمرارك في هذه البطولة.",
    "Admin amekuondoa au amekataa ombi lako la kushiriki. Wasiliana na Admin ikiwa unahitaji ufafanuzi.": "أزالك المسؤول من البطولة أو رفض طلب مشاركتك. تواصل مع المسؤول لمزيد من التوضيح.",

    "USIMAMIZI WA MASHINDANO • ADMIN": "إدارة البطولة • المسؤول",
    "BEI YA KUINGIA": "رسوم الدخول",
    "NAMBA YA MALIPO YA ADMIN": "رقم دفع المسؤول",
    "BAJETI, MAPATO NA MATUMIZI": "الميزانية والإيرادات والمصروفات",
    "UJUMBE WA ADMIN KWA MEMBA": "رسائل المسؤول للأعضاء",
    "HIFADHI BEI": "حفظ السعر",
    "HIFADHI NAMBA YA MALIPO": "حفظ بيانات الدفع",
    "HIFADHI NA ONYESHA KWA MEMBA": "حفظ وعرض للأعضاء",
    "APPROVE / ONDOA WASHIRIKI • ADMIN": "الموافقة / إزالة اللاعبين • المسؤول",
    "FUTA POINTI / MATOKEO": "حذف النقاط / النتائج",
    "Una uhakika unataka kufuta matokeo haya?": "هل أنت متأكد أنك تريد حذف هذه النتائج؟",
    "Admin bado hajaweka taarifa za bajeti au mapato.": "لم يضف المسؤول بيانات الميزانية أو الإيرادات بعد.",
    "Hakuna ujumbe mpya wa Admin.": "لا توجد رسائل جديدة من المسؤول.",
    "Mtoa huduma (M-Pesa/Airtel Money/Tigo Pesa/Benki)": "مزود الخدمة (M-Pesa/Airtel Money/Tigo Pesa/البنك)",
    "Jina la mmiliki wa akaunti": "اسم صاحب الحساب",
    "Namba ya malipo / akaunti": "رقم الدفع / الحساب",
    "Namba ya simu (hiari)": "رقم الهاتف (اختياري)",
    "Bei ya kuingia (TZS)": "رسوم الدخول (TZS)",
    "Jina / kichwa cha taarifa": "عنوان السجل",
    "Maelezo ya ziada (hiari)": "تفاصيل إضافية (اختياري)",
    "Aina ya taarifa": "نوع السجل",
    "Aina ya akaunti": "نوع الحساب",
    "Sarafu": "العملة",
    "Sarafu ya mashindano": "عملة البطولة",
    "Sarafu ya zawadi": "عملة الجائزة",
    "Ada ya kuingia": "رسوم الدخول",
    "Ada ya kuingia (0 = bure)": "رسوم الدخول (0 = مجاني)",
    "Income and expenses are recorded in the selected tournament currency; currencies are never converted automatically.": "تُسجّل الإيرادات والمصروفات بعملة البطولة المختارة دون تحويل تلقائي.",
    "Income report must use the tournament currency and be positive.": "يجب أن يستخدم تقرير الإيرادات عملة البطولة وأن يكون المبلغ موجباً.",
    "Bajeti": "الميزانية", "Mapato": "الإيرادات", "Matumizi": "المصروفات", "Zawadi": "الجائزة",
    "Malipo ya simu": "الدفع عبر الهاتف", "Benki": "البنك",
    "Huna ruhusa ya kusimamia mashindano haya.": "ليس لديك إذن لإدارة هذه البطولة.",

    "MATOKEO NA MAPATO": "النتائج والإيرادات",
    "WEKA MATOKEO": "إدخال النتائج",
    "MAPATO HALISI YALIYOTHIBITISHWA": "الإيرادات الفعلية المؤكدة",
    "MATOKEO YA eFOOTBALL": "نتائج eFootball",
    "MATOKEO YA BATTLE ROYALE": "نتائج باتل رويال",
    "Jina la mchezaji / timu": "اسم اللاعب / الفريق",
    "Magoli yaliyofungwa": "الأهداف المسجلة",
    "Magoli ya mpinzani": "أهداف الخصم",
    "Kills": "الإقصاءات",
    "Nafasi ya mwisho": "المركز النهائي",
    "Pointi za jumla": "إجمالي النقاط",
    "Taarifa hizi ni za kuangalia tu; wanachama hawawezi kuzibadilisha.": "هذه المعلومات للعرض فقط ولا يمكن للأعضاء تعديلها.",

    'team_label': 'الفريق', 'points_label': 'النقاط', 'wins_label': 'الانتصارات',
    'draws_label': 'التعادلات', 'losses_label': 'الهزائم',
    'goal_difference_label': 'فارق الأهداف',
    'leaderboard_title': 'الترتيب والنتائج',
    'match_timer_title': 'مؤقت المباراة',
    'no_results_yet': 'لم تتم إضافة نتائج بعد.',
    'reports_title': 'تقارير اللاعبين',
    'account': 'الحساب', 'home': 'الرئيسية', 'tournaments': 'البطولات',
    'match_rooms': 'غرف المباريات', 'language': 'اللغة',
    'swahili': 'السواحيلية', 'english': 'الإنجليزية', 'choose_language': 'اختر اللغة',
    'play_compete_win': 'العب. نافس. اربح.',
    'your_tournaments': 'بطولاتك،\nانتصارك!',
    'join_players': 'انضم إلى اللاعبين وأنشئ الفرق وتابع النتائج في مكان واحد.',
    'choose_game': 'اختر لعبة', 'main_features': 'الميزات الرئيسية',
    'solo_duo_squad': 'فردي وثنائي وفريق',
    'play_alone_team': 'العب بمفردك أو ضمن فريق.',
    'match_rooms_invite': 'غرف المباريات ورموز الدعوة',
    'join_with_code': 'انضم إلى الغرفة باستخدام رمز الدعوة.',
    'live_chat_voice': 'دردشة مباشرة وغرف صوتية',
    'communicate_players': 'تواصل مع لاعبي غرفتك.',
    'results_rankings': 'النتائج والترتيب',
    'track_progress': 'تابع ترتيب البطولة والتقدم.',
    'supabase_ready': 'Supabase متصل',
    'supabase_waiting': 'Supabase: بانتظار المفتاح العام',
    "Edit platform payment details": "تعديل تفاصيل دفع المنصة",
    "Platform payment destination": "بيانات الدفع الخاصة بالمنصة",
    "Change payment numbers": "تغيير أرقام الدفع",
    "Copy number": "نسخ الرقم",
    "Payment number copied.": "تم نسخ رقم الدفع.",
    "Payment details updated successfully.": "تم تحديث بيانات الدفع بنجاح.",
    "Could not save payment details": "تعذر حفظ بيانات الدفع",
    "At least one payment number is required.": "يجب إدخال رقم دفع واحد على الأقل.",
    "Enter the account holder name.": "أدخل اسم صاحب الحساب.",
    "Create a new password": "إنشاء كلمة مرور جديدة",
    "Enter your new password below to secure your account.": "أدخل كلمة المرور الجديدة أدناه لتأمين حسابك.",
    "New password": "كلمة المرور الجديدة",
    "Use at least 8 characters.": "استخدم 8 أحرف على الأقل.",
    "Confirm new password": "تأكيد كلمة المرور الجديدة",
    "Save new password": "حفظ كلمة المرور الجديدة",
    "Saving...": "جارٍ الحفظ...",
    "Use at least 8 characters for your new password.": "يجب أن تتكون كلمة المرور من 8 أحرف على الأقل.",
    "The passwords do not match.": "كلمتا المرور غير متطابقتين.",
    "Password updated. Sign in with your new password.": "تم تحديث كلمة المرور. سجّل الدخول باستخدام كلمة المرور الجديدة.",
    "Could not update password": "تعذر تحديث كلمة المرور",
  },
};

// Screen-wide UI translations. Keys are the original Swahili labels so existing
// screens can be localized without changing their business logic.
const Map<String, Map<String, String>> _screenTranslations = {
  'en': {
    "Game Tracker": "Game Tracker",
    "GAME TRACKER": "GAME TRACKER",
    "Fuatilia mashindano yote yanayoandaliwa na Admin wote.": "Track all tournaments created by all admins.",
    "Mashindano yote": "All tournaments",
    "Yanayokuja": "Upcoming",
    "Yanayoendelea": "Ongoing",
    "Yaliyokamilika": "Completed",
    "Yaliyositishwa": "Cancelled",
    "Tafuta mchezo, mashindano au Admin": "Search games, tournaments or admins",
    "Hakuna mashindano yanayolingana na utafutaji.": "No tournaments match your search.",
    "Fungua mashindano": "Open tournament",
    "Washiriki": "Players",
    "Mchezo": "Game",
    "Bure": "Free",
    "Admin": "Admin",
    "Group": "Group",
    "Tracker imeshindwa kupakia": "Tracker failed to load",
    "Yote": "All",
    "Password / PIN ya Admin": "Admin password / PIN",
    "THIBITISHA PASSWORD YA ADMIN": "VERIFY ADMIN PASSWORD",
    "THIBITISHA": "VERIFY",
    "ANDIKA UJUMBE KWA WANACHAMA": "WRITE A MESSAGE TO MEMBERS",
    "Andika tangazo, taarifa au maelekezo kwa wanachama wote...": "Write an announcement, update or instructions for all members...",
    "TUMA UJUMBE KWA MEMBA": "SEND MESSAGE TO MEMBERS",
    "THIBITISHA KUTUMA UJUMBE": "CONFIRM SEND MESSAGE",
    "Unataka kutuma ujumbe huu kwa wanachama wote wa mashindano haya?": "Send this message to all members of this tournament?",
    "TUMA": "SEND",
    "Ghairi": "Cancel",
    "Andika ujumbe wenye maelezo ya kutosha.": "Please write a meaningful message.",
    "Ujumbe umetumwa kwa wanachama wa mashindano haya.": "Message sent to members of this tournament.",
    "WEKA MAPATO": "ADD INCOME",
    "BADILISHA MAPATO": "EDIT INCOME",
    "BADILISHA": "EDIT",
    "HIFADHI MABADILIKO": "SAVE CHANGES",
    "GHAIRI MABADILIKO": "CANCEL CHANGES",
    "TAARIFA ZA FEDHA ZILIZOWEKWA": "SAVED FINANCIAL ENTRIES",
    "Bado hakuna taarifa za fedha.": "No financial entries yet.",
    "FUTA TAARIFA YA FEDHA": "DELETE FINANCIAL ENTRY",
    "Una uhakika unataka kufuta taarifa hii?": "Are you sure you want to delete this entry?",
    "FUTA": "DELETE",
    "USIMAMIZI WA MASHINDANO • ADMIN": "TOURNAMENT MANAGEMENT • ADMIN",
    "SIMAMIA MAPATO NA UJUMBE • ADMIN": "MANAGE INCOME & MESSAGES • ADMIN",
    "BEI YA KUINGIA": "ENTRY PRICE",
    "NAMBA YA MALIPO YA ADMIN": "ADMIN PAYMENT NUMBER",
    "BAJETI, MAPATO NA MATUMIZI": "BUDGET, INCOME AND EXPENSES",
    "UJUMBE WA ADMIN KWA MEMBA": "ADMIN MESSAGES TO MEMBERS",
    "HIFADHI BEI": "SAVE ENTRY PRICE",
    "HIFADHI NAMBA YA MALIPO": "SAVE PAYMENT DETAILS",
    "HIFADHI NA ONYESHA KWA MEMBA": "SAVE AND SHOW TO MEMBERS",
    "APPROVE / ONDOA WASHIRIKI • ADMIN": "APPROVE / REMOVE PLAYERS • ADMIN",
    "FUTA POINTI / MATOKEO": "DELETE POINTS / RESULTS",
    "Una uhakika unataka kufuta matokeo haya?": "Are you sure you want to delete these results?",
    "Admin bado hajaweka taarifa za bajeti au mapato.": "The Admin has not added budget or income details yet.",
    "Hakuna ujumbe mpya wa Admin.": "There are no new Admin messages.",
    "Mtoa huduma (M-Pesa/Airtel Money/Tigo Pesa/Benki)": "Provider (M-Pesa/Airtel Money/Tigo Pesa/Bank)",
    "Jina la mmiliki wa akaunti": "Account holder name",
    "Namba ya malipo / akaunti": "Payment / account number",
    "Namba ya simu (hiari)": "Phone number (optional)",
    "Bei ya kuingia (TZS)": "Entry price (TZS)",
    "Jina / kichwa cha taarifa": "Entry title",
    "Maelezo ya ziada (hiari)": "Additional details (optional)",
    "Aina ya taarifa": "Entry type",
    "Aina ya akaunti": "Account type",
    "Sarafu": "Currency",
    "Sarafu ya mashindano": "Tournament currency",
    "Sarafu ya zawadi": "Prize currency",
    "Ada ya kuingia": "Entry fee",
    "Ada ya kuingia (0 = bure)": "Entry fee (0 = free)",
    "Income and expenses are recorded in the selected tournament currency; currencies are never converted automatically.": "Income and expenses use the selected tournament currency; no automatic conversion is applied.",
    "Income report must use the tournament currency and be positive.": "Income reports must use the tournament currency and a positive amount.",
    "Bajeti": "Budget", "Mapato": "Income", "Matumizi": "Expenses", "Zawadi": "Prize",
    "Malipo ya simu": "Mobile money", "Benki": "Bank",
    "Huna ruhusa ya kusimamia mashindano haya.": "You are not authorized to manage this tournament.",

    "Weka password mpya": "Enter new password",
    "Hifadhi password": "Save password",
    "Ujumbe umenakiliwa.": "Message copied.",
    "NAKILI": "COPY",
    "LUGHA": "LANGUAGE",
    "Mashindano yako,\nushindi wako!": "Your tournaments,\nyour victory!",
    "Futa mashindano?": "Delete tournament?",
    "ENDELEA": "CONTINUE",
    "PASSWORD YA ADMIN WA GROUP": "GROUP ADMIN PASSWORD",
    "Weka password kamili ya Admin wa group (herufi, namba na alama kama ulivyoiweka).": "Enter the group's Admin password exactly as set, including letters, numbers and symbols.",
    "GHAIRI": "CANCEL",
    "THIBITISHA NA FUTA": "CONFIRM AND DELETE",
    "Tengeneza": "Create",
    "Jiunge": "Join",
    "JIUNGE / FUNGUA MATCH ROOM": "JOIN / OPEN MATCH ROOM",
    "OMBA VERIFICATION KWA ADMIN": "REQUEST ADMIN VERIFICATION",
    "ANGALIA MAOMBI YA VERIFY • ADMIN": "VIEW VERIFICATION REQUESTS • ADMIN",
    "USIMAMIZI WA MALIPO • ADMIN": "PAYMENT MANAGEMENT • ADMIN",
    "USIMAMIZI WA ZAWADI • ADMIN": "PRIZE MANAGEMENT • ADMIN",
    "RANKINGS NA REPORTS": "RANKINGS AND REPORTS",
    "FUTA MASHINDANO": "DELETE TOURNAMENT",
    "THIBITISHA MALIPO": "CONFIRM PAYMENT",
    "NDIYO, THIBITISHA": "YES, CONFIRM",
    "USIMAMIZI WA MALIPO": "PAYMENT MANAGEMENT",
    "MAOMBI YA VERIFY YA WACHEZAJI": "PLAYER VERIFICATION REQUESTS",
    "ORODHA YA WASHIRIKI NA MALIPO": "PLAYERS AND PAYMENTS LIST",
    "Bado hakuna mchezaji aliyeanzisha ombi la malipo.": "No player has submitted a payment request yet.",
    "Imethibitishwa na Admin": "Verified by Admin",
    "Muhimu: Admin athibitishe tu baada ya kuona muamala halisi. Usithibitishe kwa kutegemea picha au ujumbe usiothibitishwa.": "Important: Admins should confirm only after seeing the actual transaction. Do not rely on screenshots or unverified messages.",
    "THIBITISHA PASSWORD YA GROUP": "CONFIRM GROUP PASSWORD",
    "Ingiza password ya Admin iliyowekwa kwa group hili. Admin wa group ndiye mwenye ruhusa ya kuhakiki maombi ya washiriki.": "Enter the Admin password set for this group. Only the group Admin can review player requests.",
    "MWONDOE MSHIRIKI?": "REMOVE PLAYER?",
    "NDIYO, MWONDOE": "YES, REMOVE",
    "MAOMBI YA VERIFY": "VERIFICATION REQUESTS",
    "Bado hakuna maombi ya verify.": "There are no verification requests yet.",
    "KATAA": "REJECT",
    "VERIFY / RUHUSU": "VERIFY / ALLOW",
    "Admin amemruhusu kuingia Match Room bila kujali malipo.": "The Admin has allowed entry to the Match Room regardless of payment.",
    "KAMILISHA MALIPO": "COMPLETE PAYMENT",
    "Ada ya kujiunga": "Entry fee",
    "CHAGUA NJIA YA MALIPO": "CHOOSE PAYMENT METHOD",
    "M-Pesa / Mobile Money": "M-Pesa / Mobile Money",
    "Visa / Mastercard": "Visa / Mastercard",
    "ANGALIA HALI YA MALIPO": "CHECK PAYMENT STATUS",
    "Utaingia Match Room baada tu ya mfumo kuthibitisha malipo. Usitume PIN au nenosiri lako kwa mtu yeyote.": "You can enter the Match Room only after the system confirms payment. Never share your PIN or password.",
    "Haijachaguliwa": "Not selected",
    "Imepangwa": "Scheduled",
    "LIVE": "LIVE",
    "Imekamilika": "Completed",
    "Imeahirishwa": "Postponed",
    "Imefutwa": "Cancelled",
    "HIFADHI": "SAVE",
    "Futa mechi?": "Delete match?",
    "Mechi hii itaondolewa kwenye ratiba.": "This match will be removed from the schedule.",
    "Futa": "Delete",
    "MATCH ROOM": "MATCH ROOM",
    "MALIPO YANAHITAJIKA": "PAYMENT REQUIRED",
    "Huwezi kuingia Match Room. Malipo ya dau hayajathibitishwa.": "You cannot enter the Match Room. The entry-fee payment has not been verified.",
    "RUDI NA LIPA": "GO BACK AND PAY",
    "UMEINGIA MATCH ROOM": "YOU HAVE ENTERED THE MATCH ROOM",
    "Ratiba na matokeo ya mashindano yataonekana hapa.": "Tournament schedules and results will appear here.",
    "Panga mechi": "Schedule match",
    "Weka password": "Set password",
    "Hariri": "Edit",
    "Ripoti mchezaji": "Report player",
    "Udanganyifu / Cheat": "Cheating",
    "Matusi": "Insults",
    "Unyanyasaji": "Harassment",
    "Spam": "Spam",
    "Nyingine": "Other",
    "Tuma ripoti": "Submit report",
    "Maelezo ya Admin": "Admin notes",
    "Timu": "Team",
    "PTS": "PTS",
    "Ripoti": "Reports",
    "Inachunguzwa": "Under review",
    "Tatua": "Resolve",
    "Funga": "Close",
    "ONGEZA ZAWADI": "ADD PRIZE",
    "Fedha taslimu": "Cash",
    "Zawadi ya kitu": "Physical prize",
    "USIMAMIZI WA ZAWADI": "PRIZE MANAGEMENT",
    "Ongeza zawadi": "Add prize",
    "Admin wa mashindano haya anaweza kuweka zawadi za fedha au vitu na kusasisha utoaji wake.": "The tournament Admin can add cash or physical prizes and update their payout status.",
    "Thibitisha mshindi": "Confirm winner",
    "Weka imetolewa": "Mark as awarded",
    "TENGENEZA MASHINDANO": "CREATE TOURNAMENT",
    "Solo": "Solo",
    "Duo": "Duo",
    "Squad": "Squad",
    "Custom": "Custom",
    "Knockout": "Knockout",
    "Round Robin": "Round Robin",
    "League": "League",
    "Wachezaji waliopo online": "Players online",
    "TAARIFA ZA GROUP": "GROUP INFORMATION",
    "Muhtasari umenakiliwa.": "Summary copied.",
    "Hakuna taarifa zilizohifadhiwa.": "No saved information.",
    "USALAMA WA AKAUNTI YA ADMIN": "ADMIN ACCOUNT SECURITY",
    "BADILISHA PASSWORD": "CHANGE PASSWORD",
    "Hatua ya 2: Weka password mpya": "Step 2: Set a new password",
    "ADMIN DASHBOARD": "ADMIN DASHBOARD",
    "JARIBU TENA": "TRY AGAIN",
    "KARIBU KWENYE PANELI YA ADMIN": "WELCOME TO THE ADMIN PANEL",
    "SIMAMIA / UNDA MASHINDANO": "MANAGE / CREATE TOURNAMENTS",
    "MATUKIO YA MASHINDANO": "TOURNAMENT EVENTS",
    "Hakuna mashindano bado": "No tournaments yet",
    "MECHI ZINAZOFUATA / MATUKIO": "UPCOMING MATCHES / EVENTS",
    "Hakuna mechi zilizopangwa": "No matches scheduled",
    "WANACHAMA WA GROUP": "GROUP MEMBERS",
    "OWNER": "OWNER",
    "Ondoa": "Remove",
    "Ondoka kwenye group?": "Leave group?",
    "Ondoka": "Leave",
    "Futa group lote?": "Delete the entire group?",
    "Futa kabisa": "Delete permanently",
    "Hamisha umiliki wa group?": "Transfer group ownership?",
    "Hamisha umiliki": "Transfer ownership",
    "GROUPS ZANGU": "MY GROUPS",
    "CREATE GROUP": "CREATE GROUP",
    "JOIN GROUP": "JOIN GROUP",
    "Hakuna backup za Group zilizohifadhiwa bado.": "No group backups have been saved yet.",
    "REJESHA": "RESTORE",
    "WEKA / BADILI PIN YA ADMIN (OWNER)": "SET / CHANGE ADMIN PIN (OWNER)",
    "INGIA ADMIN • WEKA PIN": "ADMIN LOGIN • ENTER PIN",
    "FUNGUA ADMIN": "UNLOCK ADMIN",
    "ORODHA YA WANACHAMA": "MEMBER LIST",
    "Mteue Admin": "Make Admin",
    "Mshushe kuwa Player": "Change to Player",
    "Hamisha umiliki hapa": "Transfer ownership here",
    "Ondoa kwenye group": "Remove from group",
    "LEAVE GROUP": "LEAVE GROUP",
    "FUTA GROUP ZIMA": "DELETE ENTIRE GROUP",
    "Akaunti": "Account",
    "Groups zangu / Create Group": "My Groups / Create Group",
    "Toka kwenye akaunti": "Sign out",
    "Umesahau password? / Forgot Password": "Forgot password?",
    "Password mpya": "New password",
    "Password kamili ya Admin": "Full Admin password",
    "Invite code": "Invite code",
    "Password ya akaunti yako ya Admin": "Your Admin account password",
    "Password ya group": "Group password",
    "Njia ya malipo": "Payment method",
    "Namba ya simu ya kulipia": "Payment phone number",
    "Round / Hatua": "Round / Stage",
    "Namba ya mechi": "Match number",
    "Timu A": "Team A",
    "Timu B": "Team B",
    "Hali": "Status",
    "Score A": "Score A",
    "Score B": "Score B",
    "Maelezo (hiari)": "Notes (optional)",
    "Aina ya tatizo": "Issue type",
    "Player ID (si lazima)": "Player ID (optional)",
    "Eleza kilichotokea (herufi 10+)": "Describe what happened (10+ characters)",
    "Andika hatua au maelezo (si lazima)": "Enter stage or notes (optional)",
    "Aina ya zawadi": "Prize type",
    "Jina la zawadi": "Prize name",
    "Kiasi (TZS)": "Amount (TZS)",
    "Jina la mshindi (hiari)": "Winner name (optional)",
    "Group unayosimamia": "Group you manage",
    "Jina la mashindano": "Tournament name",

    "Aina ya mchezo": "Game mode",
    "Mpangilio wa mashindano": "Tournament format",
    "Muda wa mechi (dakika 1–240)": "Match duration (1–240 minutes)",
    "Ada ya kujiunga (TSh 0 = bure)": "Entry fee (TSh 0 = free)",
    "Hatua ya 1: Password ya zamani": "Step 1: Old password",
    "Password mpya (angalau herufi/namba 6)": "New password (at least 6 letters/numbers)",
    "Rudia password mpya": "Repeat new password",
    "PIN/Password ya sasa": "Current PIN/Password",
    "PIN/Password mpya (herufi, namba au alama 6+)": "New PIN/Password (6+ letters, numbers or symbols)",
    "Rudia PIN/Password mpya": "Repeat new PIN/Password",
    "Jina la group": "Group name",
    "Maelezo (si lazima)": "Description (optional)",
    "Group Invite Code": "Group Invite Code",
    "Jina la mchezaji": "Player name",
    "Email": "Email",
    "Password": "Password",
    "Fuatilia mashindano yote na mechi zake za Admin wote.": "Track all tournaments and their matches created by every admin.",
    "Live": "Live",
    "Yajayo": "Upcoming",
    "Zilizomalizika": "Completed",
    "Zote": "All",
    "Hali ya mashindano": "Tournament status",
    "Aina ya dau": "Entry fee type",
    "Dau zote": "All entry fees",
    "Zenye dau": "Paid entry",
    "Bila dau": "Free entry",
    "Dau": "Entry fee",
    "MECHI ZOTE": "ALL MATCHES",
    "Mechi": "Match",
    "Muda haujapangwa": "Time not scheduled",
    "Bado hakuna mechi zilizopangwa.": "No matches have been scheduled yet.",
    "Tafuta mchezo, mashindano, mechi au Admin": "Search game, tournament, match or Admin",
    "Hakuna mashindano au mechi zinazolingana na vichujio.": "No tournaments or matches match these filters.",

  },
  'fr': {
    "Game Tracker": "Suivi des jeux",
    "GAME TRACKER": "SUIVI DES JEUX",
    "Fuatilia mashindano yote yanayoandaliwa na Admin wote.": "Suivez tous les tournois créés par les administrateurs.",
    "Mashindano yote": "Tous les tournois",
    "Yanayokuja": "À venir",
    "Yanayoendelea": "En cours",
    "Yaliyokamilika": "Terminés",
    "Yaliyositishwa": "Annulés",
    "Tafuta mchezo, mashindano au Admin": "Rechercher un jeu, un tournoi ou un administrateur",
    "Hakuna mashindano yanayolingana na utafutaji.": "Aucun tournoi ne correspond à votre recherche.",
    "Fungua mashindano": "Ouvrir le tournoi",
    "Washiriki": "Participants",
    "Mchezo": "Jeu",
    "Bure": "Gratuit",
    "Admin": "Administrateur",
    "Group": "Groupe",
    "Tracker imeshindwa kupakia": "Échec du chargement du suivi",
    "Yote": "Tout",
    "Password / PIN ya Admin": "Mot de passe / code PIN de l’admin",
    "Mtoa huduma (M-Pesa/Airtel Money/Tigo Pesa/Benki)": "Prestataire (M-Pesa/Airtel Money/Tigo Pesa/Banque)",
    "Jina la mmiliki wa akaunti": "Nom du titulaire du compte",
    "Namba ya malipo / akaunti": "Numéro de paiement / compte",
    "Namba ya simu (hiari)": "Numéro de téléphone (facultatif)",
    "Bei ya kuingia (TZS)": "Frais d’inscription (TZS)",
    "Jina / kichwa cha taarifa": "Nom / titre de l’entrée",
    "Maelezo ya ziada (hiari)": "Informations supplémentaires (facultatif)",
    "Kiasi": "Montant",
    "Andika ujumbe wenye maelezo ya kutosha.": "Veuillez saisir un message suffisamment détaillé.",
    "Ujumbe umetumwa kwa wanachama wa mashindano haya.": "Le message a été envoyé aux membres de ce tournoi.",
    "Imeshindikana kuhifadhi:": "Échec de l’enregistrement :",
    "THIBITISHA PASSWORD YA ADMIN": "CONFIRMER LE MOT DE PASSE ADMIN",
    "THIBITISHA": "CONFIRMER",
    "ANDIKA UJUMBE KWA WANACHAMA": "ÉCRIRE AUX MEMBRES",
    "Andika tangazo, taarifa au maelekezo kwa wanachama wote...": "Rédigez une annonce, une information ou des instructions pour tous les membres...",
    "TUMA UJUMBE KWA MEMBA": "ENVOYER AUX MEMBRES",
    "THIBITISHA KUTUMA UJUMBE": "CONFIRMER L’ENVOI",
    "Unataka kutuma ujumbe huu kwa wanachama wote wa mashindano haya?": "Envoyer ce message à tous les membres de ce tournoi ?",
    "TUMA": "ENVOYER",
    "Ghairi": "Annuler",
    "WEKA MAPATO": "AJOUTER UN REVENU",
    "BADILISHA MAPATO": "MODIFIER LE REVENU",
    "BADILISHA": "MODIFIER",
    "HIFADHI MABADILIKO": "ENREGISTRER LES MODIFICATIONS",
    "GHAIRI MABADILIKO": "ANNULER LES MODIFICATIONS",
    "TAARIFA ZA FEDHA ZILIZOWEKWA": "ENTRÉES FINANCIÈRES ENREGISTRÉES",
    "Bado hakuna taarifa za fedha.": "Aucune entrée financière pour le moment.",
    "FUTA TAARIFA YA FEDHA": "SUPPRIMER L’ENTRÉE FINANCIÈRE",
    "Una uhakika unataka kufuta taarifa hii?": "Voulez-vous vraiment supprimer cette entrée ?",
    "FUTA": "SUPPRIMER",
    "Weka password mpya": "Saisissez un nouveau mot de passe",
    "Hifadhi password": "Enregistrer le mot de passe",
    "Ujumbe umenakiliwa.": "Message copié.",
    "NAKILI": "COPIER",
    "LUGHA": "LANGUE",
    "Mashindano yako,\nushindi wako!": "Vos tournois,\nvotre victoire !",
    "Futa mashindano?": "Supprimer le tournoi ?",
    "ENDELEA": "CONTINUER",
    "PASSWORD YA ADMIN WA GROUP": "MOT DE PASSE DE L’ADMIN DU GROUPE",
    "Weka password kamili ya Admin wa group (herufi, namba na alama kama ulivyoiweka).": "Saisissez exactement le mot de passe de l’administrateur du groupe, avec lettres, chiffres et symboles.",
    "GHAIRI": "ANNULER",
    "THIBITISHA NA FUTA": "CONFIRMER ET SUPPRIMER",
    "Tengeneza": "Créer",
    "Jiunge": "Rejoindre",
    "JIUNGE / FUNGUA MATCH ROOM": "REJOINDRE / OUVRIR LE SALON DE MATCH",
    "OMBA VERIFICATION KWA ADMIN": "DEMANDER LA VÉRIFICATION DE L’ADMIN",
    "ANGALIA MAOMBI YA VERIFY • ADMIN": "VOIR LES DEMANDES DE VÉRIFICATION • ADMIN",
    "USIMAMIZI WA MALIPO • ADMIN": "GESTION DES PAIEMENTS • ADMIN",
    "USIMAMIZI WA ZAWADI • ADMIN": "GESTION DES PRIX • ADMIN",
    "RANKINGS NA REPORTS": "CLASSEMENTS ET RAPPORTS",
    "FUTA MASHINDANO": "SUPPRIMER LE TOURNOI",
    "THIBITISHA MALIPO": "CONFIRMER LE PAIEMENT",
    "NDIYO, THIBITISHA": "OUI, CONFIRMER",
    "USIMAMIZI WA MALIPO": "GESTION DES PAIEMENTS",
    "MAOMBI YA VERIFY YA WACHEZAJI": "DEMANDES DE VÉRIFICATION DES JOUEURS",
    "ORODHA YA WASHIRIKI NA MALIPO": "LISTE DES JOUEURS ET DES PAIEMENTS",
    "Bado hakuna mchezaji aliyeanzisha ombi la malipo.": "Aucun joueur n’a encore envoyé de demande de paiement.",
    "Imethibitishwa na Admin": "Vérifié par l’admin",
    "Muhimu: Admin athibitishe tu baada ya kuona muamala halisi. Usithibitishe kwa kutegemea picha au ujumbe usiothibitishwa.": "Important : l’admin ne doit confirmer qu’après avoir vu la transaction réelle. Ne vous fiez pas aux captures d’écran ni aux messages non vérifiés.",
    "THIBITISHA PASSWORD YA GROUP": "CONFIRMER LE MOT DE PASSE DU GROUPE",
    "Ingiza password ya Admin iliyowekwa kwa group hili. Admin wa group ndiye mwenye ruhusa ya kuhakiki maombi ya washiriki.": "Saisissez le mot de passe administrateur de ce groupe. Seul l’admin du groupe peut examiner les demandes des joueurs.",
    "MWONDOE MSHIRIKI?": "RETIRER LE JOUEUR ?",
    "NDIYO, MWONDOE": "OUI, RETIRER",
    "MAOMBI YA VERIFY": "DEMANDES DE VÉRIFICATION",
    "Bado hakuna maombi ya verify.": "Il n’y a pas encore de demandes de vérification.",
    "KATAA": "REFUSER",
    "VERIFY / RUHUSU": "VÉRIFIER / AUTORISER",
    "Admin amemruhusu kuingia Match Room bila kujali malipo.": "L’admin a autorisé l’accès au salon de match, indépendamment du paiement.",
    "KAMILISHA MALIPO": "EFFECTUER LE PAIEMENT",
    "Ada ya kujiunga": "Frais d’inscription",
    "CHAGUA NJIA YA MALIPO": "CHOISIR LE MODE DE PAIEMENT",
    "M-Pesa / Mobile Money": "M-Pesa / paiement mobile",
    "Visa / Mastercard": "Visa / Mastercard",
    "ANGALIA HALI YA MALIPO": "VÉRIFIER L’ÉTAT DU PAIEMENT",
    "Utaingia Match Room baada tu ya mfumo kuthibitisha malipo. Usitume PIN au nenosiri lako kwa mtu yeyote.": "Vous pourrez entrer dans le salon de match uniquement après confirmation du paiement par le système. Ne partagez jamais votre code PIN ni votre mot de passe.",
    "Haijachaguliwa": "Non sélectionné",
    "Imepangwa": "Programmé",
    "LIVE": "EN DIRECT",
    "Imekamilika": "Terminé",
    "Imeahirishwa": "Reporté",
    "Imefutwa": "Annulé",
    "HIFADHI": "ENREGISTRER",
    "Futa mechi?": "Supprimer le match ?",
    "Mechi hii itaondolewa kwenye ratiba.": "Ce match sera supprimé du calendrier.",
    "Futa": "Supprimer",
    "MATCH ROOM": "SALON DE MATCH",
    "MALIPO YANAHITAJIKA": "PAIEMENT REQUIS",
    "Huwezi kuingia Match Room. Malipo ya dau hayajathibitishwa.": "Vous ne pouvez pas entrer dans le salon de match. Le paiement des frais d’inscription n’a pas été vérifié.",
    "RUDI NA LIPA": "RETOUR ET PAIEMENT",
    "UMEINGIA MATCH ROOM": "VOUS ÊTES ENTRÉ DANS LE SALON DE MATCH",
    "Ratiba na matokeo ya mashindano yataonekana hapa.": "Les calendriers et résultats des tournois apparaîtront ici.",
    "Panga mechi": "Programmer un match",
    "Weka password": "Définir le mot de passe",
    "Hariri": "Modifier",
    "Ripoti mchezaji": "Signaler un joueur",
    "Udanganyifu / Cheat": "Tricherie",
    "Matusi": "Insultes",
    "Unyanyasaji": "Harcèlement",
    "Spam": "Spam",
    "Nyingine": "Autre",
    "Tuma ripoti": "Envoyer le signalement",
    "Maelezo ya Admin": "Notes de l’admin",
    "Timu": "Équipe",
    "PTS": "PTS",
    "Ripoti": "Signalements",
    "Inachunguzwa": "En cours d’examen",
    "Tatua": "Résoudre",
    "Funga": "Fermer",
    "ONGEZA ZAWADI": "AJOUTER UN PRIX",
    "Fedha taslimu": "Espèces",
    "Zawadi ya kitu": "Prix matériel",
    "USIMAMIZI WA ZAWADI": "GESTION DES PRIX",
    "Ongeza zawadi": "Ajouter un prix",
    "Admin wa mashindano haya anaweza kuweka zawadi za fedha au vitu na kusasisha utoaji wake.": "L’admin du tournoi peut ajouter des prix en espèces ou matériels et mettre à jour leur remise.",
    "Thibitisha mshindi": "Confirmer le gagnant",
    "Weka imetolewa": "Marquer comme remis",
    "TENGENEZA MASHINDANO": "CRÉER UN TOURNOI",
    "Solo": "Solo",
    "Duo": "Duo",
    "Squad": "Escouade",
    "Custom": "Personnalisé",
    "Knockout": "Élimination directe",
    "Round Robin": "Toutes rondes",
    "League": "Ligue",
    "Wachezaji waliopo online": "Joueurs en ligne",
    "TAARIFA ZA GROUP": "INFORMATIONS DU GROUPE",
    "Muhtasari umenakiliwa.": "Résumé copié.",
    "Hakuna taarifa zilizohifadhiwa.": "Aucune information enregistrée.",
    "USALAMA WA AKAUNTI YA ADMIN": "SÉCURITÉ DU COMPTE ADMIN",
    "BADILISHA PASSWORD": "CHANGER LE MOT DE PASSE",
    "Hatua ya 2: Weka password mpya": "Étape 2 : définir un nouveau mot de passe",
    "ADMIN DASHBOARD": "TABLEAU DE BORD ADMIN",
    "JARIBU TENA": "RÉESSAYER",
    "KARIBU KWENYE PANELI YA ADMIN": "BIENVENUE DANS LE PANNEAU ADMIN",
    "SIMAMIA / UNDA MASHINDANO": "GÉRER / CRÉER DES TOURNOIS",
    "MATUKIO YA MASHINDANO": "ÉVÉNEMENTS DU TOURNOI",
    "Hakuna mashindano bado": "Aucun tournoi pour le moment",
    "MECHI ZINAZOFUATA / MATUKIO": "MATCHS / ÉVÉNEMENTS À VENIR",
    "Hakuna mechi zilizopangwa": "Aucun match programmé",
    "WANACHAMA WA GROUP": "MEMBRES DU GROUPE",
    "OWNER": "PROPRIÉTAIRE",
    "Ondoa": "Retirer",
    "Ondoka kwenye group?": "Quitter le groupe ?",
    "Ondoka": "Quitter",
    "Futa group lote?": "Supprimer tout le groupe ?",
    "Futa kabisa": "Supprimer définitivement",
    "Hamisha umiliki wa group?": "Transférer la propriété du groupe ?",
    "Hamisha umiliki": "Transférer la propriété",
    "GROUPS ZANGU": "MES GROUPES",
    "CREATE GROUP": "CRÉER UN GROUPE",
    "JOIN GROUP": "REJOINDRE UN GROUPE",
    "Hakuna backup za Group zilizohifadhiwa bado.": "Aucune sauvegarde de groupe n’a encore été enregistrée.",
    "REJESHA": "RESTAURER",
    "WEKA / BADILI PIN YA ADMIN (OWNER)": "DÉFINIR / MODIFIER LE CODE ADMIN (PROPRIÉTAIRE)",
    "INGIA ADMIN • WEKA PIN": "CONNEXION ADMIN • SAISIR LE CODE",
    "FUNGUA ADMIN": "DÉVERROUILLER ADMIN",
    "ORODHA YA WANACHAMA": "LISTE DES MEMBRES",
    "Mteue Admin": "Nommer administrateur",
    "Mshushe kuwa Player": "Rétrograder en joueur",
    "Hamisha umiliki hapa": "Transférer la propriété ici",
    "Ondoa kwenye group": "Retirer du groupe",
    "LEAVE GROUP": "QUITTER LE GROUPE",
    "FUTA GROUP ZIMA": "SUPPRIMER TOUT LE GROUPE",
    "Akaunti": "Compte",
    "Groups zangu / Create Group": "Mes groupes / Créer un groupe",
    "Toka kwenye akaunti": "Se déconnecter",
    "Umesahau password? / Forgot Password": "Mot de passe oublié ?",
    "Password mpya": "Nouveau mot de passe",
    "Password kamili ya Admin": "Mot de passe complet de l’admin",
    "Invite code": "Code d’invitation",
    "Password ya akaunti yako ya Admin": "Mot de passe de votre compte admin",
    "Password ya group": "Mot de passe du groupe",
    "Njia ya malipo": "Mode de paiement",
    "Namba ya simu ya kulipia": "Numéro de téléphone de paiement",
    "Round / Hatua": "Manche / Étape",
    "Namba ya mechi": "Numéro du match",
    "Timu A": "Équipe A",
    "Timu B": "Équipe B",
    "Hali": "Statut",
    "Score A": "Score A",
    "Score B": "Score B",
    "Maelezo (hiari)": "Notes (facultatif)",
    "Aina ya tatizo": "Type de problème",
    "Player ID (si lazima)": "ID du joueur (facultatif)",
    "Eleza kilichotokea (herufi 10+)": "Décrivez ce qui s’est passé (10 caractères ou plus)",
    "Andika hatua au maelezo (si lazima)": "Saisissez l’étape ou des notes (facultatif)",
    "Aina ya zawadi": "Type de prix",
    "Jina la zawadi": "Nom du prix",
    "Kiasi (TZS)": "Montant (TZS)",
    "Jina la mshindi (hiari)": "Nom du gagnant (facultatif)",
    "Group unayosimamia": "Groupe que vous gérez",
    "Jina la mashindano": "Nom du tournoi",

    "Aina ya mchezo": "Mode de jeu",
    "Mpangilio wa mashindano": "Format du tournoi",
    "Muda wa mechi (dakika 1–240)": "Durée du match (1 à 240 minutes)",
    "Ada ya kujiunga (TSh 0 = bure)": "Frais d’inscription (0 TSh = gratuit)",
    "Hatua ya 1: Password ya zamani": "Étape 1 : ancien mot de passe",
    "Password mpya (angalau herufi/namba 6)": "Nouveau mot de passe (au moins 6 lettres/chiffres)",
    "Rudia password mpya": "Répétez le nouveau mot de passe",
    "PIN/Password ya sasa": "Code / mot de passe actuel",
    "PIN/Password mpya (herufi, namba au alama 6+)": "Nouveau code / mot de passe (6 caractères ou plus)",
    "Rudia PIN/Password mpya": "Répétez le nouveau code / mot de passe",
    "Jina la group": "Nom du groupe",
    "Maelezo (si lazima)": "Description (facultatif)",
    "Group Invite Code": "Code d’invitation du groupe",
    "Jina la mchezaji": "Nom du joueur",
    "Email": "E-mail",
    "Password": "Mot de passe",
    "HIFADHI NA ONYESHA KWA MEMBA": "ENREGISTRER ET AFFICHER AUX MEMBRES",
    "HIFADHI BEI": "ENREGISTRER LE TARIF",
    "HIFADHI NAMBA YA MALIPO": "ENREGISTRER LES COORDONNÉES DE PAIEMENT",
    "USIMAMIZI WA MASHINDANO • ADMIN": "GESTION DU TOURNOI • ADMIN",
    "SIMAMIA MAPATO NA UJUMBE • ADMIN": "GÉRER LES REVENUS ET MESSAGES • ADMIN",
    "Fuatilia mashindano yote na mechi zake za Admin wote.": "Suivez tous les tournois et leurs matchs organisés par tous les administrateurs.",
    "Live": "En direct",
    "Yajayo": "À venir",
    "Zilizomalizika": "Terminés",
    "Zote": "Tous",
    "Hali ya mashindano": "État du tournoi",
    "Aina ya dau": "Type de frais",
    "Dau zote": "Tous les frais",
    "Zenye dau": "Avec frais",
    "Bila dau": "Gratuit",
    "Dau": "Frais",
    "MECHI ZOTE": "TOUS LES MATCHS",
    "Mechi": "Match",
    "Muda haujapangwa": "Horaire non défini",
    "Bado hakuna mechi zilizopangwa.": "Aucun match n’a encore été programmé.",
    "Tafuta mchezo, mashindano, mechi au Admin": "Rechercher un jeu, tournoi, match ou administrateur",
    "Hakuna mashindano au mechi zinazolingana na vichujio.": "Aucun tournoi ni match ne correspond à ces filtres.",

  },
  'ar': {
    "Game Tracker": "متتبع الألعاب",
    "GAME TRACKER": "متتبع الألعاب",
    "Fuatilia mashindano yote yanayoandaliwa na Admin wote.": "تابع جميع البطولات التي ينظمها المشرفون.",
    "Mashindano yote": "جميع البطولات",
    "Yanayokuja": "القادمة",
    "Yanayoendelea": "جارية",
    "Yaliyokamilika": "مكتملة",
    "Yaliyositishwa": "ملغاة",
    "Tafuta mchezo, mashindano au Admin": "ابحث عن لعبة أو بطولة أو مشرف",
    "Hakuna mashindano yanayolingana na utafutaji.": "لا توجد بطولات تطابق بحثك.",
    "Fungua mashindano": "افتح البطولة",
    "Washiriki": "المشاركون",
    "Mchezo": "اللعبة",
    "Bure": "مجاني",
    "Admin": "المشرف",
    "Group": "المجموعة",
    "Tracker imeshindwa kupakia": "تعذر تحميل المتتبع",
    "Yote": "الكل",
    "Password / PIN ya Admin": "كلمة مرور / رمز PIN المشرف",
    "Mtoa huduma (M-Pesa/Airtel Money/Tigo Pesa/Benki)": "مزود الخدمة (M-Pesa / Airtel Money / Tigo Pesa / البنك)",
    "Jina la mmiliki wa akaunti": "اسم صاحب الحساب",
    "Namba ya malipo / akaunti": "رقم الدفع / الحساب",
    "Namba ya simu (hiari)": "رقم الهاتف (اختياري)",
    "Bei ya kuingia (TZS)": "رسوم الدخول (TZS)",
    "Jina / kichwa cha taarifa": "اسم / عنوان السجل",
    "Maelezo ya ziada (hiari)": "تفاصيل إضافية (اختياري)",
    "Kiasi": "المبلغ",
    "Andika ujumbe wenye maelezo ya kutosha.": "يرجى كتابة رسالة واضحة ومفصلة.",
    "Ujumbe umetumwa kwa wanachama wa mashindano haya.": "تم إرسال الرسالة إلى أعضاء هذه البطولة.",
    "Imeshindikana kuhifadhi:": "تعذر الحفظ:",
    "THIBITISHA PASSWORD YA ADMIN": "تأكيد كلمة مرور المشرف",
    "THIBITISHA": "تأكيد",
    "ANDIKA UJUMBE KWA WANACHAMA": "اكتب رسالة للأعضاء",
    "Andika tangazo, taarifa au maelekezo kwa wanachama wote...": "اكتب إعلانًا أو تحديثًا أو تعليمات لجميع الأعضاء...",
    "TUMA UJUMBE KWA MEMBA": "إرسال رسالة للأعضاء",
    "THIBITISHA KUTUMA UJUMBE": "تأكيد إرسال الرسالة",
    "Unataka kutuma ujumbe huu kwa wanachama wote wa mashindano haya?": "هل تريد إرسال هذه الرسالة إلى جميع أعضاء هذه البطولة؟",
    "TUMA": "إرسال",
    "Ghairi": "إلغاء",
    "WEKA MAPATO": "إضافة الإيرادات",
    "BADILISHA MAPATO": "تعديل الإيرادات",
    "BADILISHA": "تعديل",
    "HIFADHI MABADILIKO": "حفظ التغييرات",
    "GHAIRI MABADILIKO": "إلغاء التغييرات",
    "TAARIFA ZA FEDHA ZILIZOWEKWA": "السجلات المالية المحفوظة",
    "Bado hakuna taarifa za fedha.": "لا توجد سجلات مالية بعد.",
    "FUTA TAARIFA YA FEDHA": "حذف السجل المالي",
    "Una uhakika unataka kufuta taarifa hii?": "هل أنت متأكد أنك تريد حذف هذا السجل؟",
    "FUTA": "حذف",
    "Weka password mpya": "أدخل كلمة مرور جديدة",
    "Hifadhi password": "احفظ كلمة المرور",
    "Ujumbe umenakiliwa.": "تم نسخ الرسالة.",
    "NAKILI": "نسخ",
    "LUGHA": "اللغة",
    "Mashindano yako,\nushindi wako!": "بطولاتك،\nانتصارك!",
    "Futa mashindano?": "حذف البطولة؟",
    "ENDELEA": "متابعة",
    "PASSWORD YA ADMIN WA GROUP": "كلمة مرور مشرف المجموعة",
    "Weka password kamili ya Admin wa group (herufi, namba na alama kama ulivyoiweka).": "أدخل كلمة مرور مشرف المجموعة تمامًا كما تم تعيينها، بما في ذلك الأحرف والأرقام والرموز.",
    "GHAIRI": "إلغاء",
    "THIBITISHA NA FUTA": "تأكيد وحذف",
    "Tengeneza": "إنشاء",
    "Jiunge": "انضم",
    "JIUNGE / FUNGUA MATCH ROOM": "انضم / افتح غرفة المباراة",
    "OMBA VERIFICATION KWA ADMIN": "اطلب تحقق المشرف",
    "ANGALIA MAOMBI YA VERIFY • ADMIN": "عرض طلبات التحقق • المشرف",
    "USIMAMIZI WA MALIPO • ADMIN": "إدارة المدفوعات • المشرف",
    "USIMAMIZI WA ZAWADI • ADMIN": "إدارة الجوائز • المشرف",
    "RANKINGS NA REPORTS": "التصنيفات والتقارير",
    "FUTA MASHINDANO": "حذف البطولة",
    "THIBITISHA MALIPO": "تأكيد الدفع",
    "NDIYO, THIBITISHA": "نعم، تأكيد",
    "USIMAMIZI WA MALIPO": "إدارة المدفوعات",
    "MAOMBI YA VERIFY YA WACHEZAJI": "طلبات التحقق من اللاعبين",
    "ORODHA YA WASHIRIKI NA MALIPO": "قائمة اللاعبين والمدفوعات",
    "Bado hakuna mchezaji aliyeanzisha ombi la malipo.": "لم يرسل أي لاعب طلب دفع بعد.",
    "Imethibitishwa na Admin": "تم التحقق بواسطة المشرف",
    "Muhimu: Admin athibitishe tu baada ya kuona muamala halisi. Usithibitishe kwa kutegemea picha au ujumbe usiothibitishwa.": "مهم: يجب على المشرف التأكيد بعد رؤية المعاملة الفعلية فقط. لا تعتمد على لقطات الشاشة أو الرسائل غير المؤكدة.",
    "THIBITISHA PASSWORD YA GROUP": "تأكيد كلمة مرور المجموعة",
    "Ingiza password ya Admin iliyowekwa kwa group hili. Admin wa group ndiye mwenye ruhusa ya kuhakiki maombi ya washiriki.": "أدخل كلمة مرور المشرف المحددة لهذه المجموعة. مشرف المجموعة فقط يمكنه مراجعة طلبات اللاعبين.",
    "MWONDOE MSHIRIKI?": "إزالة اللاعب؟",
    "NDIYO, MWONDOE": "نعم، إزالة",
    "MAOMBI YA VERIFY": "طلبات التحقق",
    "Bado hakuna maombi ya verify.": "لا توجد طلبات تحقق حتى الآن.",
    "KATAA": "رفض",
    "VERIFY / RUHUSU": "تحقق / سماح",
    "Admin amemruhusu kuingia Match Room bila kujali malipo.": "سمح المشرف بالدخول إلى غرفة المباراة بغض النظر عن الدفع.",
    "KAMILISHA MALIPO": "إكمال الدفع",
    "Ada ya kujiunga": "رسوم الاشتراك",
    "CHAGUA NJIA YA MALIPO": "اختر طريقة الدفع",
    "M-Pesa / Mobile Money": "M-Pesa / الدفع عبر الهاتف",
    "Visa / Mastercard": "Visa / ماستركارد",
    "ANGALIA HALI YA MALIPO": "تحقق من حالة الدفع",
    "Utaingia Match Room baada tu ya mfumo kuthibitisha malipo. Usitume PIN au nenosiri lako kwa mtu yeyote.": "لن تتمكن من دخول غرفة المباراة إلا بعد تأكيد النظام للدفع. لا تشارك رقمك السري أو كلمة مرورك مع أي شخص.",
    "Haijachaguliwa": "غير محدد",
    "Imepangwa": "مجدول",
    "LIVE": "مباشر",
    "Imekamilika": "مكتمل",
    "Imeahirishwa": "مؤجل",
    "Imefutwa": "ملغى",
    "HIFADHI": "حفظ",
    "Futa mechi?": "حذف المباراة؟",
    "Mechi hii itaondolewa kwenye ratiba.": "ستتم إزالة هذه المباراة من الجدول.",
    "Futa": "حذف",
    "MATCH ROOM": "غرفة المباراة",
    "MALIPO YANAHITAJIKA": "الدفع مطلوب",
    "Huwezi kuingia Match Room. Malipo ya dau hayajathibitishwa.": "لا يمكنك دخول غرفة المباراة. لم يتم التحقق من دفع رسوم الاشتراك.",
    "RUDI NA LIPA": "العودة والدفع",
    "UMEINGIA MATCH ROOM": "لقد دخلت غرفة المباراة",
    "Ratiba na matokeo ya mashindano yataonekana hapa.": "ستظهر جداول البطولة ونتائجها هنا.",
    "Panga mechi": "جدولة مباراة",
    "Weka password": "تعيين كلمة المرور",
    "Hariri": "تعديل",
    "Ripoti mchezaji": "الإبلاغ عن لاعب",
    "Udanganyifu / Cheat": "غش",
    "Matusi": "إهانات",
    "Unyanyasaji": "مضايقة",
    "Spam": "رسائل مزعجة",
    "Nyingine": "أخرى",
    "Tuma ripoti": "إرسال البلاغ",
    "Maelezo ya Admin": "ملاحظات المشرف",
    "Timu": "فريق",
    "PTS": "النقاط",
    "Ripoti": "البلاغات",
    "Inachunguzwa": "قيد المراجعة",
    "Tatua": "حل",
    "Funga": "إغلاق",
    "ONGEZA ZAWADI": "إضافة جائزة",
    "Fedha taslimu": "نقدًا",
    "Zawadi ya kitu": "جائزة عينية",
    "USIMAMIZI WA ZAWADI": "إدارة الجوائز",
    "Ongeza zawadi": "إضافة جائزة",
    "Admin wa mashindano haya anaweza kuweka zawadi za fedha au vitu na kusasisha utoaji wake.": "يمكن لمشرف البطولة إضافة جوائز نقدية أو عينية وتحديث حالة تسليمها.",
    "Thibitisha mshindi": "تأكيد الفائز",
    "Weka imetolewa": "تحديد كتم تسليمه",
    "TENGENEZA MASHINDANO": "إنشاء بطولة",
    "Solo": "فردي",
    "Duo": "ثنائي",
    "Squad": "فريق",
    "Custom": "مخصص",
    "Knockout": "خروج المغلوب",
    "Round Robin": "دوري من دور واحد",
    "League": "دوري",
    "Wachezaji waliopo online": "اللاعبون المتصلون",
    "TAARIFA ZA GROUP": "معلومات المجموعة",
    "Muhtasari umenakiliwa.": "تم نسخ الملخص.",
    "Hakuna taarifa zilizohifadhiwa.": "لا توجد معلومات محفوظة.",
    "USALAMA WA AKAUNTI YA ADMIN": "أمان حساب المشرف",
    "BADILISHA PASSWORD": "تغيير كلمة المرور",
    "Hatua ya 2: Weka password mpya": "الخطوة 2: تعيين كلمة مرور جديدة",
    "ADMIN DASHBOARD": "لوحة تحكم المشرف",
    "JARIBU TENA": "حاول مرة أخرى",
    "KARIBU KWENYE PANELI YA ADMIN": "مرحبًا بك في لوحة المشرف",
    "SIMAMIA / UNDA MASHINDANO": "إدارة / إنشاء البطولات",
    "MATUKIO YA MASHINDANO": "أحداث البطولة",
    "Hakuna mashindano bado": "لا توجد بطولات بعد",
    "MECHI ZINAZOFUATA / MATUKIO": "المباريات / الفعاليات القادمة",
    "Hakuna mechi zilizopangwa": "لا توجد مباريات مجدولة",
    "WANACHAMA WA GROUP": "أعضاء المجموعة",
    "OWNER": "المالك",
    "Ondoa": "إزالة",
    "Ondoka kwenye group?": "مغادرة المجموعة؟",
    "Ondoka": "مغادرة",
    "Futa group lote?": "حذف المجموعة بالكامل؟",
    "Futa kabisa": "حذف نهائي",
    "Hamisha umiliki wa group?": "نقل ملكية المجموعة؟",
    "Hamisha umiliki": "نقل الملكية",
    "GROUPS ZANGU": "مجموعاتي",
    "CREATE GROUP": "إنشاء مجموعة",
    "JOIN GROUP": "الانضمام إلى مجموعة",
    "Hakuna backup za Group zilizohifadhiwa bado.": "لم يتم حفظ أي نسخ احتياطية للمجموعة بعد.",
    "REJESHA": "استعادة",
    "WEKA / BADILI PIN YA ADMIN (OWNER)": "تعيين / تغيير رمز المشرف (المالك)",
    "INGIA ADMIN • WEKA PIN": "دخول المشرف • أدخل الرمز",
    "FUNGUA ADMIN": "فتح لوحة المشرف",
    "ORODHA YA WANACHAMA": "قائمة الأعضاء",
    "Mteue Admin": "تعيين مشرف",
    "Mshushe kuwa Player": "تغيير إلى لاعب",
    "Hamisha umiliki hapa": "نقل الملكية هنا",
    "Ondoa kwenye group": "إزالة من المجموعة",
    "LEAVE GROUP": "مغادرة المجموعة",
    "FUTA GROUP ZIMA": "حذف المجموعة بالكامل",
    "Akaunti": "الحساب",
    "Groups zangu / Create Group": "مجموعاتي / إنشاء مجموعة",
    "Toka kwenye akaunti": "تسجيل الخروج",
    "Umesahau password? / Forgot Password": "هل نسيت كلمة المرور؟",
    "Password mpya": "كلمة مرور جديدة",
    "Password kamili ya Admin": "كلمة مرور المشرف كاملة",
    "Invite code": "رمز الدعوة",
    "Password ya akaunti yako ya Admin": "كلمة مرور حساب المشرف",
    "Password ya group": "كلمة مرور المجموعة",
    "Njia ya malipo": "طريقة الدفع",
    "Namba ya simu ya kulipia": "رقم هاتف الدفع",
    "Round / Hatua": "الجولة / المرحلة",
    "Namba ya mechi": "رقم المباراة",
    "Timu A": "الفريق أ",
    "Timu B": "الفريق ب",
    "Hali": "الحالة",
    "Score A": "نتيجة أ",
    "Score B": "نتيجة ب",
    "Maelezo (hiari)": "ملاحظات (اختياري)",
    "Aina ya tatizo": "نوع المشكلة",
    "Player ID (si lazima)": "معرّف اللاعب (اختياري)",
    "Eleza kilichotokea (herufi 10+)": "اشرح ما حدث (10 أحرف أو أكثر)",
    "Andika hatua au maelezo (si lazima)": "أدخل المرحلة أو ملاحظات (اختياري)",
    "Aina ya zawadi": "نوع الجائزة",
    "Jina la zawadi": "اسم الجائزة",
    "Kiasi (TZS)": "المبلغ (شلن تنزاني)",
    "Jina la mshindi (hiari)": "اسم الفائز (اختياري)",
    "Group unayosimamia": "المجموعة التي تديرها",
    "Jina la mashindano": "اسم البطولة",

    "Aina ya mchezo": "وضع اللعبة",
    "Mpangilio wa mashindano": "نظام البطولة",
    "Muda wa mechi (dakika 1–240)": "مدة المباراة (1–240 دقيقة)",
    "Ada ya kujiunga (TSh 0 = bure)": "رسوم الاشتراك (0 شلن = مجاني)",
    "Hatua ya 1: Password ya zamani": "الخطوة 1: كلمة المرور القديمة",
    "Password mpya (angalau herufi/namba 6)": "كلمة مرور جديدة (6 أحرف/أرقام على الأقل)",
    "Rudia password mpya": "أعد كلمة المرور الجديدة",
    "PIN/Password ya sasa": "الرمز / كلمة المرور الحالية",
    "PIN/Password mpya (herufi, namba au alama 6+)": "رمز / كلمة مرور جديدة (6 أحرف أو أرقام أو رموز فأكثر)",
    "Rudia PIN/Password mpya": "أعد الرمز / كلمة المرور الجديدة",
    "Jina la group": "اسم المجموعة",
    "Maelezo (si lazima)": "الوصف (اختياري)",
    "Group Invite Code": "رمز دعوة المجموعة",
    "Jina la mchezaji": "اسم اللاعب",
    "Email": "البريد الإلكتروني",
    "Password": "كلمة المرور",
    "HIFADHI NA ONYESHA KWA MEMBA": "حفظ وعرض للأعضاء",
    "HIFADHI BEI": "حفظ رسوم الدخول",
    "HIFADHI NAMBA YA MALIPO": "حفظ بيانات الدفع",
    "USIMAMIZI WA MASHINDANO • ADMIN": "إدارة البطولة • المسؤول",
    "SIMAMIA MAPATO NA UJUMBE • ADMIN": "إدارة الإيرادات والرسائل • المسؤول",
    "Fuatilia mashindano yote na mechi zake za Admin wote.": "تابع جميع البطولات ومبارياتها التي ينظمها جميع المشرفين.",
    "Live": "مباشر",
    "Yajayo": "القادمة",
    "Zilizomalizika": "المكتملة",
    "Zote": "الكل",
    "Hali ya mashindano": "حالة البطولة",
    "Aina ya dau": "نوع رسوم الدخول",
    "Dau zote": "كل الرسوم",
    "Zenye dau": "برسوم",
    "Bila dau": "مجانًا",
    "Dau": "رسوم الدخول",
    "MECHI ZOTE": "جميع المباريات",
    "Mechi": "مباراة",
    "Muda haujapangwa": "لم يُحدد الموعد",
    "Bado hakuna mechi zilizopangwa.": "لم تتم جدولة أي مباريات بعد.",
    "Tafuta mchezo, mashindano, mechi au Admin": "ابحث عن لعبة أو بطولة أو مباراة أو مشرف",
    "Hakuna mashindano au mechi zinazolingana na vichujio.": "لا توجد بطولات أو مباريات تطابق عوامل التصفية.",

  },
};

const Map<String, Map<String, String>> _extraScreenTranslations = {
  'en': {
    "Password mpya ya mechi": "New match password",
    "Password ya mechi": "Match password",
    "Refresh": "Refresh",
    "Shiriki / Nakili taarifa": "Share / Copy information",
    "Usalama wa akaunti / Badilisha password": "Account security / Change password",
    "Futa mechi/tukio": "Delete match/event",
    "Ondoa mwanachama": "Remove member",
    "Simamia mwanachama": "Manage member",
    "Weka password yako ya zamani kwanza.": "Enter your old password first.",
    "Ingia tena kwenye akaunti yako kwanza.": "Please sign in to your account again first.",
    "Password ya zamani imethibitishwa. Sasa weka password mpya.": "Old password verified. Now enter a new password.",
    "Thibitisha password ya zamani kwanza.": "Verify the old password first.",
    "Password mpya lazima iwe tofauti na ya zamani.": "The new password must be different from the old one.",
    "Password ya akaunti imebadilishwa kikamilifu.": "Account password changed successfully.",
    "Hatua ya 2: Weka password mpya": "Step 2: Enter a new password",
    "Toka kwenye akaunti": "Sign out",
    "Umeondolewa kwenye group hili.": "You have been removed from this group.",
    "Weka jina la zawadi na kiasi sahihi cha fedha.": "Enter a prize name and a valid amount.",
    "Hifadhi password": "Save password",
    "Password kamili ya Admin": "Full Admin password",
    "Invite code": "Invite code",
    "Password ya akaunti yako ya Admin": "Your Admin account password",
    "Password ya group": "Group password",
    "Njia ya malipo": "Payment method",
    "Namba ya simu ya kulipia": "Payment phone number",
    "Round / Hatua": "Round / Stage",
    "Namba ya mechi": "Match number",
    "Timu A": "Team A",
    "Timu B": "Team B",
    "Hali": "Status",
    "Score A": "Score A",
    "Score B": "Score B",
    "Maelezo (hiari)": "Notes (optional)",
    "Aina ya tatizo": "Issue type",
    "Player ID (si lazima)": "Player ID (optional)",
    "Eleza kilichotokea (herufi 10+)": "Describe what happened (10+ characters)",
    "Andika hatua au maelezo (si lazima)": "Enter stage or notes (optional)",
    "Aina ya zawadi": "Prize type",
    "Jina la zawadi": "Prize name",
    "Kiasi (TZS)": "Amount (TZS)",
    "Jina la mshindi (hiari)": "Winner name (optional)",
    "Group unayosimamia": "Group you manage",
    "Jina la mashindano": "Tournament name",
    "Mchezo": "Game",
    "Aina ya mchezo": "Game mode",
    "Mpangilio wa mashindano": "Tournament format",
    "Muda wa mechi (dakika 1–240)": "Match duration (1–240 minutes)",
    "Ada ya kujiunga (TSh 0 = bure)": "Entry fee (TSh 0 = free)",
    "Hatua ya 1: Password ya zamani": "Step 1: Old password",
    "Password mpya (angalau herufi/namba 6)": "New password (at least 6 letters/numbers)",
    "Rudia password mpya": "Repeat new password",
    "PIN/Password ya sasa": "Current PIN/Password",
    "PIN/Password mpya (herufi, namba au alama 6+)": "New PIN/Password (6+ letters, numbers or symbols)",
    "Rudia PIN/Password mpya": "Repeat new PIN/Password",
    "Jina la group": "Group name",
    "Group Invite Code": "Group Invite Code",
    "Jina la mchezaji": "Player name",
    "Email": "Email",
    "Password": "Password",
    "MAZUNGUMZO YA PAPO HAPO": "LIVE CHAT",
    "Andika ujumbe hapa...": "Write a message...",
    "Tuma": "Send",
    "Bado hakuna ujumbe. Anza mazungumzo!": "No messages yet. Start the conversation!",
    "Wewe": "You",
    "Mshiriki": "Player",
    "Ujumbe usizidi herufi 2,000.": "Message must not exceed 2,000 characters.",
    "Ujumbe haujatumwa": "Message was not sent",
    "Imeshindikana kupakia chat": "Could not load chat",
    "Ujumbe ufutike baada ya": "Delete messages after",
    "Hifadhi muda": "Save duration",
    "dakika": "minutes",
    "saa": "hours",
    "Muda wa ujumbe umehifadhiwa.": "Message duration saved.",
    "Imeshindikana kuhifadhi muda": "Could not save duration",
    "Futa ujumbe": "Delete message",
    "Huna ruhusa ya kufuta ujumbe huu.": "You are not allowed to delete this message.",
    "Ujumbe umefutwa kwa washiriki wote.": "Message deleted for everyone.",
    "Imeshindikana kufuta ujumbe": "Could not delete message",
  },
  'fr': {
    "Password mpya ya mechi": "Nouveau mot de passe du match",
    "Password ya mechi": "Mot de passe du match",
    "Refresh": "Actualiser",
    "Shiriki / Nakili taarifa": "Partager / Copier les informations",
    "Usalama wa akaunti / Badilisha password": "Sécurité du compte / Modifier le mot de passe",
    "Futa mechi/tukio": "Supprimer le match/l’événement",
    "Ondoa mwanachama": "Retirer le membre",
    "Simamia mwanachama": "Gérer le membre",
    "Weka password yako ya zamani kwanza.": "Saisissez d’abord votre ancien mot de passe.",
    "Ingia tena kwenye akaunti yako kwanza.": "Veuillez d’abord vous reconnecter à votre compte.",
    "Password ya zamani imethibitishwa. Sasa weka password mpya.": "Ancien mot de passe vérifié. Saisissez maintenant un nouveau mot de passe.",
    "Thibitisha password ya zamani kwanza.": "Vérifiez d’abord l’ancien mot de passe.",
    "Password mpya lazima iwe tofauti na ya zamani.": "Le nouveau mot de passe doit être différent de l’ancien.",
    "Password ya akaunti imebadilishwa kikamilifu.": "Le mot de passe du compte a été modifié avec succès.",
    "Hatua ya 2: Weka password mpya": "Étape 2 : Saisir un nouveau mot de passe",
    "Toka kwenye akaunti": "Se déconnecter",
    "Umeondolewa kwenye group hili.": "Vous avez été retiré de ce groupe.",
    "Weka jina la zawadi na kiasi sahihi cha fedha.": "Saisissez le nom du prix et un montant valide.",
    "Hifadhi password": "Enregistrer le mot de passe",
    "Password kamili ya Admin": "Mot de passe complet de l’admin",
    "Invite code": "Code d’invitation",
    "Password ya akaunti yako ya Admin": "Mot de passe de votre compte admin",
    "Password ya group": "Mot de passe du groupe",
    "Njia ya malipo": "Mode de paiement",
    "Namba ya simu ya kulipia": "Numéro de téléphone de paiement",
    "Round / Hatua": "Manche / Étape",
    "Namba ya mechi": "Numéro du match",
    "Timu A": "Équipe A",
    "Timu B": "Équipe B",
    "Hali": "Statut",
    "Score A": "Score A",
    "Score B": "Score B",
    "Maelezo (hiari)": "Notes (facultatif)",
    "Aina ya tatizo": "Type de problème",
    "Player ID (si lazima)": "ID du joueur (facultatif)",
    "Eleza kilichotokea (herufi 10+)": "Décrivez ce qui s’est passé (10 caractères ou plus)",
    "Andika hatua au maelezo (si lazima)": "Saisissez l’étape ou des notes (facultatif)",
    "Aina ya zawadi": "Type de prix",
    "Jina la zawadi": "Nom du prix",
    "Kiasi (TZS)": "Montant (TZS)",
    "Jina la mshindi (hiari)": "Nom du gagnant (facultatif)",
    "Group unayosimamia": "Groupe que vous gérez",
    "Jina la mashindano": "Nom du tournoi",
    "Mchezo": "Jeu",
    "Aina ya mchezo": "Mode de jeu",
    "Mpangilio wa mashindano": "Format du tournoi",
    "Muda wa mechi (dakika 1–240)": "Durée du match (1 à 240 minutes)",
    "Ada ya kujiunga (TSh 0 = bure)": "Frais d’inscription (0 TSh = gratuit)",
    "Hatua ya 1: Password ya zamani": "Étape 1 : ancien mot de passe",
    "Password mpya (angalau herufi/namba 6)": "Nouveau mot de passe (au moins 6 lettres/chiffres)",
    "Rudia password mpya": "Répétez le nouveau mot de passe",
    "PIN/Password ya sasa": "Code / mot de passe actuel",
    "PIN/Password mpya (herufi, namba au alama 6+)": "Nouveau code / mot de passe (6 caractères ou plus)",
    "Rudia PIN/Password mpya": "Répétez le nouveau code / mot de passe",
    "Jina la group": "Nom du groupe",
    "Group Invite Code": "Code d’invitation du groupe",
    "Jina la mchezaji": "Nom du joueur",
    "Email": "E-mail",
    "Password": "Mot de passe",
    "MAZUNGUMZO YA PAPO HAPO": "DISCUSSION EN DIRECT",
    "Andika ujumbe hapa...": "Écrivez un message...",
    "Tuma": "Envoyer",
    "Bado hakuna ujumbe. Anza mazungumzo!": "Aucun message. Lancez la conversation !",
    "Wewe": "Vous",
    "Mshiriki": "Joueur",
    "Ujumbe usizidi herufi 2,000.": "Le message ne doit pas dépasser 2 000 caractères.",
    "Ujumbe haujatumwa": "Le message n’a pas été envoyé",
    "Imeshindikana kupakia chat": "Impossible de charger la discussion",
    "Ujumbe ufutike baada ya": "Supprimer les messages après",
    "Hifadhi muda": "Enregistrer la durée",
    "dakika": "minutes",
    "saa": "heures",
    "Muda wa ujumbe umehifadhiwa.": "Durée des messages enregistrée.",
    "Imeshindikana kuhifadhi muda": "Impossible d’enregistrer la durée",
    "Futa ujumbe": "Supprimer le message",
    "Huna ruhusa ya kufuta ujumbe huu.": "Vous n’êtes pas autorisé à supprimer ce message.",
    "Ujumbe umefutwa kwa washiriki wote.": "Message supprimé pour tous les participants.",
    "Imeshindikana kufuta ujumbe": "Impossible de supprimer le message",
  },
  'ar': {
    "Password mpya ya mechi": "كلمة مرور المباراة الجديدة",
    "Password ya mechi": "كلمة مرور المباراة",
    "Refresh": "تحديث",
    "Shiriki / Nakili taarifa": "مشاركة / نسخ المعلومات",
    "Usalama wa akaunti / Badilisha password": "أمان الحساب / تغيير كلمة المرور",
    "Futa mechi/tukio": "حذف المباراة / الحدث",
    "Ondoa mwanachama": "إزالة العضو",
    "Simamia mwanachama": "إدارة العضو",
    "Weka password yako ya zamani kwanza.": "أدخل كلمة المرور القديمة أولاً.",
    "Ingia tena kwenye akaunti yako kwanza.": "يرجى تسجيل الدخول إلى حسابك مرة أخرى أولاً.",
    "Password ya zamani imethibitishwa. Sasa weka password mpya.": "تم التحقق من كلمة المرور القديمة. أدخل كلمة مرور جديدة الآن.",
    "Thibitisha password ya zamani kwanza.": "تحقق من كلمة المرور القديمة أولاً.",
    "Password mpya lazima iwe tofauti na ya zamani.": "يجب أن تختلف كلمة المرور الجديدة عن القديمة.",
    "Password ya akaunti imebadilishwa kikamilifu.": "تم تغيير كلمة مرور الحساب بنجاح.",
    "Hatua ya 2: Weka password mpya": "الخطوة 2: أدخل كلمة مرور جديدة",
    "Toka kwenye akaunti": "تسجيل الخروج",
    "Umeondolewa kwenye group hili.": "تمت إزالتك من هذه المجموعة.",
    "Weka jina la zawadi na kiasi sahihi cha fedha.": "أدخل اسم الجائزة ومبلغًا صحيحًا.",
    "Hifadhi password": "حفظ كلمة المرور",
    "Password kamili ya Admin": "كلمة مرور المشرف كاملة",
    "Invite code": "رمز الدعوة",
    "Password ya akaunti yako ya Admin": "كلمة مرور حساب المشرف",
    "Password ya group": "كلمة مرور المجموعة",
    "Njia ya malipo": "طريقة الدفع",
    "Namba ya simu ya kulipia": "رقم هاتف الدفع",
    "Round / Hatua": "الجولة / المرحلة",
    "Namba ya mechi": "رقم المباراة",
    "Timu A": "الفريق أ",
    "Timu B": "الفريق ب",
    "Hali": "الحالة",
    "Score A": "نتيجة أ",
    "Score B": "نتيجة ب",
    "Maelezo (hiari)": "ملاحظات (اختياري)",
    "Aina ya tatizo": "نوع المشكلة",
    "Player ID (si lazima)": "معرّف اللاعب (اختياري)",
    "Eleza kilichotokea (herufi 10+)": "اشرح ما حدث (10 أحرف أو أكثر)",
    "Andika hatua au maelezo (si lazima)": "أدخل المرحلة أو ملاحظات (اختياري)",
    "Aina ya zawadi": "نوع الجائزة",
    "Jina la zawadi": "اسم الجائزة",
    "Kiasi (TZS)": "المبلغ (شلن تنزاني)",
    "Jina la mshindi (hiari)": "اسم الفائز (اختياري)",
    "Group unayosimamia": "المجموعة التي تديرها",
    "Jina la mashindano": "اسم البطولة",
    "Mchezo": "اللعبة",
    "Aina ya mchezo": "وضع اللعبة",
    "Mpangilio wa mashindano": "نظام البطولة",
    "Muda wa mechi (dakika 1–240)": "مدة المباراة (1–240 دقيقة)",
    "Ada ya kujiunga (TSh 0 = bure)": "رسوم الاشتراك (0 شلن = مجاني)",
    "Hatua ya 1: Password ya zamani": "الخطوة 1: كلمة المرور القديمة",
    "Password mpya (angalau herufi/namba 6)": "كلمة مرور جديدة (6 أحرف/أرقام على الأقل)",
    "Rudia password mpya": "أعد كلمة المرور الجديدة",
    "PIN/Password ya sasa": "الرمز / كلمة المرور الحالية",
    "PIN/Password mpya (herufi, namba au alama 6+)": "رمز / كلمة مرور جديدة (6 أحرف أو أرقام أو رموز فأكثر)",
    "Rudia PIN/Password mpya": "أعد الرمز / كلمة المرور الجديدة",
    "Jina la group": "اسم المجموعة",
    "Group Invite Code": "رمز دعوة المجموعة",
    "Jina la mchezaji": "اسم اللاعب",
    "Email": "البريد الإلكتروني",
    "Password": "كلمة المرور",
    "MAZUNGUMZO YA PAPO HAPO": "محادثة مباشرة",
    "Andika ujumbe hapa...": "اكتب رسالة...",
    "Tuma": "إرسال",
    "Bado hakuna ujumbe. Anza mazungumzo!": "لا توجد رسائل بعد. ابدأ المحادثة!",
    "Wewe": "أنت",
    "Mshiriki": "لاعب",
    "Ujumbe usizidi herufi 2,000.": "يجب ألا تتجاوز الرسالة 2000 حرف.",
    "Ujumbe haujatumwa": "لم يتم إرسال الرسالة",
    "Imeshindikana kupakia chat": "تعذر تحميل المحادثة",
    "Ujumbe ufutike baada ya": "حذف الرسائل بعد",
    "Hifadhi muda": "حفظ المدة",
    "dakika": "دقائق",
    "saa": "ساعات",
    "Muda wa ujumbe umehifadhiwa.": "تم حفظ مدة الرسائل.",
    "Imeshindikana kuhifadhi muda": "تعذر حفظ المدة",
    "Futa ujumbe": "حذف الرسالة",
    "Huna ruhusa ya kufuta ujumbe huu.": "ليس لديك إذن لحذف هذه الرسالة.",
    "Ujumbe umefutwa kwa washiriki wote.": "تم حذف الرسالة لدى جميع المشاركين.",
    "Imeshindikana kufuta ujumbe": "تعذر حذف الرسالة",
  },
};

const Map<String, Map<String, String>> _actionTranslations = {
  'en': {
    "Inahifadhi...": "Saving...",
    "Hifadhi mashindano": "Save tournament",
    "INATHIBITISHA...": "VERIFYING...",
    "THIBITISHA PASSWORD": "CONFIRM PASSWORD",
    "THIBITISHA": "CONFIRM",
    "MWONDOE MSHIRIKI": "REMOVE PLAYER",
    "ONDOA OMBI / MSHIRIKI": "REMOVE REQUEST / PLAYER",
    "WEKA PASSWORD YA MECHI HII": "SET THIS MATCH PASSWORD",
    "THIBITISHA PASSWORD YA MECHI": "CONFIRM MATCH PASSWORD",
    "PANGA MECHI": "SCHEDULE MATCH",
    "HARIRI MECHI": "EDIT MATCH",
    "Chagua tarehe na muda": "Choose date and time",
    "INAHIFADHI...": "SAVING...",
    "INATENGENEZA BACKUP...": "CREATING BACKUP...",
    "ANGALIA TAARIFA ZA BACKUP": "VIEW BACKUP INFORMATION",
    "Inapakia picha...": "Uploading image...",
    "Pakia picha ya profile": "Upload profile picture",
    "Fungua akaunti": "Create account",
    "Ingia kwenye akaunti": "Sign in",
    "Subiri...": "Please wait...",
    "Jisajili": "Register",
    "Tayari una akaunti? Ingia": "Already have an account? Sign in",
    "Huna akaunti? Jisajili": "Don't have an account? Register",
    "AMELIPA": "PAID",
    "Mchezaji": "Player",
    "Timu": "Team",
    "Mchezo": "Game",
    "Mechi": "Match",
    "Zawadi": "Prize",
    "Inasubiri": "Pending",
    "Imetolewa": "Delivered",
    "Imekabidhiwa": "Awarded",
    "Mshindi:": "Winner:",
    "Hali:": "Status:",
    "Muda:": "Time:",
    "Nafasi:": "Role:",
    "Marejesho:": "Restores:",
    "Muhtasari wa Group:": "Group summary:",
    "Akaunti:": "Account:",
    "Haijaingia": "Not signed in",
    "OWNER / ADMIN": "OWNER / ADMIN",
    "FICHA": "HIDE",
    "ONYESHA": "SHOW",
    "PASSWORD YA ZAMANI IMETHIBITISHWA": "OLD PASSWORD VERIFIED",
    "THIBITISHA PASSWORD YA ZAMANI": "VERIFY OLD PASSWORD",
    "BADILISHA PASSWORD": "CHANGE PASSWORD",
    "Taarifa": "Information",
    "Mashindano": "Tournament",
  },
  'fr': {
    "Inahifadhi...": "Enregistrement...",
    "Hifadhi mashindano": "Enregistrer le tournoi",
    "INATHIBITISHA...": "VÉRIFICATION...",
    "THIBITISHA PASSWORD": "CONFIRMER LE MOT DE PASSE",
    "THIBITISHA": "CONFIRMER",
    "MWONDOE MSHIRIKI": "RETIRER LE JOUEUR",
    "ONDOA OMBI / MSHIRIKI": "RETIRER LA DEMANDE / LE JOUEUR",
    "WEKA PASSWORD YA MECHI HII": "DÉFINIR LE MOT DE PASSE DE CE MATCH",
    "THIBITISHA PASSWORD YA MECHI": "CONFIRMER LE MOT DE PASSE DU MATCH",
    "PANGA MECHI": "PROGRAMMER UN MATCH",
    "HARIRI MECHI": "MODIFIER LE MATCH",
    "Chagua tarehe na muda": "Choisir la date et l’heure",
    "INAHIFADHI...": "ENREGISTREMENT...",
    "INATENGENEZA BACKUP...": "CRÉATION DE LA SAUVEGARDE...",
    "ANGALIA TAARIFA ZA BACKUP": "VOIR LES INFORMATIONS DE SAUVEGARDE",
    "Inapakia picha...": "Téléchargement de l’image...",
    "Pakia picha ya profile": "Téléverser une photo de profil",
    "Fungua akaunti": "Créer un compte",
    "Ingia kwenye akaunti": "Se connecter",
    "Subiri...": "Veuillez patienter...",
    "Jisajili": "S’inscrire",
    "Tayari una akaunti? Ingia": "Vous avez déjà un compte ? Connectez-vous",
    "Huna akaunti? Jisajili": "Vous n’avez pas de compte ? Inscrivez-vous",
    "AMELIPA": "PAYÉ",
    "Mchezaji": "Joueur",
    "Timu": "Équipe",
    "Mchezo": "Jeu",
    "Mechi": "Match",
    "Zawadi": "Prix",
    "Inasubiri": "En attente",
    "Imetolewa": "Remis",
    "Imekabidhiwa": "Attribué",
    "Mshindi:": "Gagnant :",
    "Hali:": "Statut :",
    "Muda:": "Heure :",
    "Nafasi:": "Rôle :",
    "Marejesho:": "Restaurations :",
    "Muhtasari wa Group:": "Résumé du groupe :",
    "Akaunti:": "Compte :",
    "Haijaingia": "Non connecté",
    "OWNER / ADMIN": "PROPRIÉTAIRE / ADMIN",
    "FICHA": "MASQUER",
    "ONYESHA": "AFFICHER",
    "PASSWORD YA ZAMANI IMETHIBITISHWA": "ANCIEN MOT DE PASSE VÉRIFIÉ",
    "THIBITISHA PASSWORD YA ZAMANI": "VÉRIFIER L’ANCIEN MOT DE PASSE",
    "BADILISHA PASSWORD": "CHANGER LE MOT DE PASSE",
    "Taarifa": "Information",
    "Mashindano": "Tournoi",
  },
  'ar': {
    "Inahifadhi...": "جارٍ الحفظ...",
    "Hifadhi mashindano": "حفظ البطولة",
    "INATHIBITISHA...": "جارٍ التحقق...",
    "THIBITISHA PASSWORD": "تأكيد كلمة المرور",
    "THIBITISHA": "تأكيد",
    "MWONDOE MSHIRIKI": "إزالة اللاعب",
    "ONDOA OMBI / MSHIRIKI": "إزالة الطلب / اللاعب",
    "WEKA PASSWORD YA MECHI HII": "تعيين كلمة مرور هذه المباراة",
    "THIBITISHA PASSWORD YA MECHI": "تأكيد كلمة مرور المباراة",
    "PANGA MECHI": "جدولة مباراة",
    "HARIRI MECHI": "تعديل المباراة",
    "Chagua tarehe na muda": "اختر التاريخ والوقت",
    "INAHIFADHI...": "جارٍ الحفظ...",
    "INATENGENEZA BACKUP...": "جارٍ إنشاء النسخة الاحتياطية...",
    "ANGALIA TAARIFA ZA BACKUP": "عرض معلومات النسخ الاحتياطي",
    "Inapakia picha...": "جارٍ رفع الصورة...",
    "Pakia picha ya profile": "رفع صورة الملف الشخصي",
    "Fungua akaunti": "إنشاء حساب",
    "Ingia kwenye akaunti": "تسجيل الدخول",
    "Subiri...": "يرجى الانتظار...",
    "Jisajili": "التسجيل",
    "Tayari una akaunti? Ingia": "لديك حساب بالفعل؟ سجّل الدخول",
    "Huna akaunti? Jisajili": "ليس لديك حساب؟ سجّل",
    "AMELIPA": "مدفوع",
    "Mchezaji": "لاعب",
    "Timu": "فريق",
    "Mchezo": "اللعبة",
    "Mechi": "مباراة",
    "Zawadi": "جائزة",
    "Inasubiri": "قيد الانتظار",
    "Imetolewa": "تم التسليم",
    "Imekabidhiwa": "تم منحها",
    "Mshindi:": "الفائز:",
    "Hali:": "الحالة:",
    "Muda:": "الوقت:",
    "Nafasi:": "الدور:",
    "Marejesho:": "مرات الاستعادة:",
    "Muhtasari wa Group:": "ملخص المجموعة:",
    "Akaunti:": "الحساب:",
    "Haijaingia": "لم يتم تسجيل الدخول",
    "OWNER / ADMIN": "المالك / المشرف",
    "FICHA": "إخفاء",
    "ONYESHA": "إظهار",
    "PASSWORD YA ZAMANI IMETHIBITISHWA": "تم التحقق من كلمة المرور القديمة",
    "THIBITISHA PASSWORD YA ZAMANI": "تحقق من كلمة المرور القديمة",
    "BADILISHA PASSWORD": "تغيير كلمة المرور",
    "Taarifa": "معلومات",
    "Mashindano": "بطولة",
  },
};

const Map<String, Map<String, String>> _completeUiTranslations = {
  'en': {
    'Français':'French','العربية':'Arabic',
    'MASHINDANO':'TOURNAMENTS','MECHI NA RATIBA':'MATCHES & SCHEDULE',
    'LEADERBOARD / RANKINGS':'LEADERBOARD / RANKINGS','MATCH TIMER':'MATCH TIMER','PLAYER REPORTS':'PLAYER REPORTS',
    'MATCH ROOMS':'MATCH ROOMS','BACKUP ZILIZOHIFADHIWA':'SAVED BACKUPS','GROUPS ULIZOJIUNGA':'JOINED GROUPS',
    'Unganisha Publishable Key ya Supabase ili kuona mashindano yaliyopo.':'Connect the Supabase Publishable Key to view available tournaments.',
    'Bado hakuna mashindano yaliyochapishwa.':'No tournaments have been published yet.',
    'Muda wa mechi: ':'Match duration: ',' dakika':' minutes','Ada ya kujiunga: TSh ':'Entry fee: TSh ',
    'Bado Admin hajaweka mechi. Admin anaweza kubonyeza Panga mechi kuweka ratiba.':'The Admin has not added matches yet. The Admin can select Schedule match to add a fixture.',
    'Bado hakuna matokeo yaliyowekwa.':'No results have been added yet.','Bado hakuna mechi zilizopangwa.':'No matches have been scheduled yet.',
    'Hakuna ripoti zilizotumwa.':'No reports have been submitted.','Mshindi: ':'Winner: ',
    'Match Rooms zitaonekana hapa baada ya kuunganisha akaunti na kuingia kwenye mashindano.':'Match Rooms will appear here after you connect your account and join a tournament.',
    'Jiunge kwa Invite Code':'Join with Invite Code','Sehemu ya kuingiza code itaongezwa kwenye hatua ya Match Rooms.':'The code-entry section will be added to the Match Rooms flow.',
    'Sauti ya moja kwa moja bado inahitaji huduma ya WebRTC.':'Live voice still requires a WebRTC service.',
    'Muhtasari wa Group: ':'Group summary: ','Taarifa ':'Report ','Password ya zamani si sahihi: ':'The old password is incorrect: ',
    'Akaunti: ':'Account: ','Haijaingia':'Not signed in','Group: ':'Group: ','Muda: ':'Time: ','Hali: ':'Status: ',
    'Bado haujapangwa':'Not scheduled yet','Inasubiri':'Pending','Nafasi: ':'Role: ','Alijiunga: ':'Joined: ',
    'Ingia kwenye akaunti kwanza ili kuunda au kujiunga na group.':'Sign in first to create or join a group.',
    'Backup • ':'Backup • ','Marejesho: ':'Restores: ','Bado hujaunda au kujiunga na group.':'You have not created or joined a group yet.',
    'wanachama':'members','Mchezaji ':'Player ','Tumia angalau herufi/namba 6.':'Use at least 6 letters or numbers.',
    'KWG-XXXXXXXX':'KWG-XXXXXXXX','255712345678':'255712345678',
    'TSh ':'TSh ','Admin: ':'Admin: ','ID: ':'ID: ','Code: ':'Code: ','W ':'W ','D ':'D ','L ':'L ','GD ':'GD ',
    'Ingia kwenye akaunti ili kuona hali ya online':'Sign in to see online status',
    'wameunganishwa sasa hivi':'connected right now',
    'Imeshindikana kupakia mashindano: ':'Could not load tournaments: ',
    'Imeshindikana kupakia maombi: ':'Could not load requests: ',
    'Imeshindikana kupakia mechi: ':'Could not load matches: ',
    'Imeshindikana kupakia zawadi: ':'Could not load prizes: ',
    'Imeshindikana kuhifadhi: ':'Could not save: ','Imeshindikana kubadili hali: ':'Could not change status: ',
    'Ratiba haijapatikana: ':'Schedule unavailable: ','Rankings hazijapatikana: ':'Rankings unavailable: ',
    'Reports hazijapatikana: ':'Reports unavailable: ','Imeshindikana kupakia taarifa za Admin: ':'Could not load Admin information: ',
    'Backup history haijapatikana: ':'Backup history is unavailable: ','Imeshindikana kupakia wanachama: ':'Could not load members: ',
    'Ingia kwenye akaunti kwanza ili kutuma ombi.':'Sign in first to submit a request.',
    'Ombi lako limetumwa kwa Admin. Subiri uthibitisho.':'Your request has been sent to the Admin. Please wait for approval.',
    'Admin tayari amekuruhusu. Bonyeza Jiunge / Fungua Match Room.':'The Admin has approved you. Select Join / Open Match Room.',
  },
  'sw': {
    "Game Tracker": "Kifuatilia Michezo",
    "GAME TRACKER": "KIFUATILIA MICHEZO",
    "Fuatilia mashindano yote yanayoandaliwa na Admin wote.": "Fuatilia mashindano yote yanayoandaliwa na Admin wote.",
    "Mashindano yote": "Mashindano yote",
    "Yanayokuja": "Yanayokuja",
    "Yanayoendelea": "Yanayoendelea",
    "Yaliyokamilika": "Yaliyokamilika",
    "Yaliyositishwa": "Yaliyositishwa",
    "Tafuta mchezo, mashindano au Admin": "Tafuta mchezo, mashindano au Admin",
    "Hakuna mashindano yanayolingana na utafutaji.": "Hakuna mashindano yanayolingana na utafutaji.",
    "Fungua mashindano": "Fungua mashindano",
    "Washiriki": "Washiriki",
    "Mchezo": "Mchezo",
    "Bure": "Bure",
    "Admin": "Admin",
    "Group": "Group",
    "Tracker imeshindwa kupakia": "Tracker imeshindwa kupakia",
    "Yote": "Yote",
    "ANDIKA UJUMBE KWA WANACHAMA": "ANDIKA UJUMBE KWA WANACHAMA",
    "Andika tangazo, taarifa au maelekezo kwa wanachama wote...": "Andika tangazo, taarifa au maelekezo kwa wanachama wote...",
    "TUMA UJUMBE KWA MEMBA": "TUMA UJUMBE KWA MEMBA",
    "THIBITISHA KUTUMA UJUMBE": "THIBITISHA KUTUMA UJUMBE",
    "Unataka kutuma ujumbe huu kwa wanachama wote wa mashindano haya?": "Unataka kutuma ujumbe huu kwa wanachama wote wa mashindano haya?",
    "TUMA": "TUMA",
    "Ghairi": "Ghairi",
    "Andika ujumbe wenye maelezo ya kutosha.": "Andika ujumbe wenye maelezo ya kutosha.",
    "Ujumbe umetumwa kwa wanachama wa mashindano haya.": "Ujumbe umetumwa kwa wanachama wa mashindano haya.",
    "WEKA MAPATO": "WEKA MAPATO",
    "BADILISHA MAPATO": "BADILISHA MAPATO",
    "BADILISHA": "BADILISHA",
    "HIFADHI MABADILIKO": "HIFADHI MABADILIKO",
    "GHAIRI MABADILIKO": "GHAIRI MABADILIKO",
    "TAARIFA ZA FEDHA ZILIZOWEKWA": "TAARIFA ZA FEDHA ZILIZOWEKWA",
    "Bado hakuna taarifa za fedha.": "Bado hakuna taarifa za fedha.",
    "FUTA TAARIFA YA FEDHA": "FUTA TAARIFA YA FEDHA",
    "Una uhakika unataka kufuta taarifa hii?": "Una uhakika unataka kufuta taarifa hii?",
    "FUTA": "FUTA",},
  'fr': {
    'Français':'Français','العربية':'Arabe','MASHINDANO':'TOURNOIS','MECHI NA RATIBA':'MATCHS ET CALENDRIER',
    'LEADERBOARD / RANKINGS':'CLASSEMENT','MATCH TIMER':'MINUTEUR DU MATCH','PLAYER REPORTS':'RAPPORTS DES JOUEURS',
    'MATCH ROOMS':'SALONS DE MATCH','BACKUP ZILIZOHIFADHIWA':'SAUVEGARDES ENREGISTRÉES','GROUPS ULIZOJIUNGA':'GROUPES REJOINTS',
    'Unganisha Publishable Key ya Supabase ili kuona mashindano yaliyopo.':'Connectez la clé publique Supabase pour voir les tournois disponibles.',
    'Bado hakuna mashindano yaliyochapishwa.':'Aucun tournoi n’a encore été publié.',
    'Muda wa mechi: ':'Durée du match : ',' dakika':' minutes','Ada ya kujiunga: TSh ':'Frais d’inscription : TSh ',
    'Bado Admin hajaweka mechi. Admin anaweza kubonyeza Panga mechi kuweka ratiba.':'L’administrateur n’a pas encore ajouté de matchs. Il peut sélectionner Programmer un match.',
    'Bado hakuna matokeo yaliyowekwa.':'Aucun résultat n’a encore été ajouté.','Bado hakuna mechi zilizopangwa.':'Aucun match n’a été programmé.',
    'Hakuna ripoti zilizotumwa.':'Aucun rapport envoyé.','Mshindi: ':'Gagnant : ',
    'Match Rooms zitaonekana hapa baada ya kuunganisha akaunti na kuingia kwenye mashindano.':'Les salons de match apparaîtront après la connexion et l’inscription à un tournoi.',
    'Jiunge kwa Invite Code':'Rejoindre avec un code','Sehemu ya kuingiza code itaongezwa kwenye hatua ya Match Rooms.':'La saisie du code sera ajoutée au parcours des salons.',
    'Sauti ya moja kwa moja bado inahitaji huduma ya WebRTC.':'La voix en direct nécessite encore un service WebRTC.',
    'Muhtasari wa Group: ':'Résumé du groupe : ','Taarifa ':'Rapport ','Password ya zamani si sahihi: ':'Ancien mot de passe incorrect : ',
    'Akaunti: ':'Compte : ','Haijaingia':'Non connecté','Group: ':'Groupe : ','Muda: ':'Heure : ','Hali: ':'État : ',
    'Bado haujapangwa':'Pas encore programmé','Inasubiri':'En attente','Nafasi: ':'Rôle : ','Alijiunga: ':'Inscrit le : ',
    'Ingia kwenye akaunti kwanza ili kuunda au kujiunga na group.':'Connectez-vous pour créer ou rejoindre un groupe.',
    'Backup • ':'Sauvegarde • ','Marejesho: ':'Restaurations : ','Bado hujaunda au kujiunga na group.':'Vous n’avez pas encore créé ou rejoint de groupe.',
    'wanachama':'membres','Mchezaji ':'Joueur ','Tumia angalau herufi/namba 6.':'Utilisez au moins 6 lettres ou chiffres.',
    'KWG-XXXXXXXX':'KWG-XXXXXXXX','255712345678':'255712345678',
    'TSh ':'TSh ','Admin: ':'Admin : ','ID: ':'ID : ','Code: ':'Code : ','W ':'V ','D ':'N ','L ':'D ','GD ':'DB ',
    'Ingia kwenye akaunti ili kuona hali ya online':'Connectez-vous pour voir le statut en ligne',
    'wameunganishwa sasa hivi':'connectés actuellement',
    'Imeshindikana kupakia mashindano: ':'Impossible de charger les tournois : ',
    'Imeshindikana kupakia maombi: ':'Impossible de charger les demandes : ',
    'Imeshindikana kupakia mechi: ':'Impossible de charger les matchs : ',
    'Imeshindikana kupakia zawadi: ':'Impossible de charger les prix : ',
    'Imeshindikana kuhifadhi: ':'Impossible d’enregistrer : ','Imeshindikana kubadili hali: ':'Impossible de modifier le statut : ',
    'Ratiba haijapatikana: ':'Calendrier indisponible : ','Rankings hazijapatikana: ':'Classement indisponible : ',
    'Reports hazijapatikana: ':'Rapports indisponibles : ','Imeshindikana kupakia taarifa za Admin: ':'Impossible de charger les informations Admin : ',
    'Backup history haijapatikana: ':'Historique des sauvegardes indisponible : ','Imeshindikana kupakia wanachama: ':'Impossible de charger les membres : ',
    'Ingia kwenye akaunti kwanza ili kutuma ombi.':'Connectez-vous pour envoyer une demande.',
    'Ombi lako limetumwa kwa Admin. Subiri uthibitisho.':'Votre demande a été envoyée à l’administrateur. Attendez son approbation.',
    'Admin tayari amekuruhusu. Bonyeza Jiunge / Fungua Match Room.':'L’administrateur vous a approuvé. Sélectionnez Rejoindre / Ouvrir le salon.',
    "THIBITISHA PASSWORD YA ADMIN": "THIBITISHA PASSWORD YA ADMIN",
    "THIBITISHA": "THIBITISHA",
    "HIFADHI NA ONYESHA KWA MEMBA": "HIFADHI NA ONYESHA KWA MEMBA",
    "HIFADHI BEI": "HIFADHI BEI",
    "HIFADHI NAMBA YA MALIPO": "HIFADHI NAMBA YA MALIPO",
    "USIMAMIZI WA MASHINDANO • ADMIN": "USIMAMIZI WA MASHINDANO • ADMIN",
    "SIMAMIA MAPATO NA UJUMBE • ADMIN": "SIMAMIA MAPATO NA UJUMBE • ADMIN",
    "MAZUNGUMZO YA PAPO HAPO": "MAZUNGUMZO YA PAPO HAPO",
    "Andika ujumbe hapa...": "Andika ujumbe hapa...",
    "Tuma": "Tuma",
    "Bado hakuna ujumbe. Anza mazungumzo!": "Bado hakuna ujumbe. Anza mazungumzo!",
    "Wewe": "Wewe",
    "Mshiriki": "Mshiriki",
    "Ujumbe usizidi herufi 2,000.": "Ujumbe usizidi herufi 2,000.",
    "Ujumbe haujatumwa": "Ujumbe haujatumwa",
    "Imeshindikana kupakia chat": "Imeshindikana kupakia chat",
    "Fuatilia mashindano yote na mechi zake za Admin wote.": "Fuatilia mashindano yote na mechi zake zinazoandaliwa na Admin wote.",
    "Live": "Live",
    "Yajayo": "Yajayo",
    "Zilizomalizika": "Zilizomalizika",
    "Zote": "Zote",
    "Hali ya mashindano": "Hali ya mashindano",
    "Aina ya dau": "Aina ya dau",
    "Dau zote": "Dau zote",
    "Zenye dau": "Zenye dau",
    "Bila dau": "Bila dau",
    "Dau": "Dau",
    "MECHI ZOTE": "MECHI ZOTE",
    "Mechi": "Mechi",
    "Muda haujapangwa": "Muda haujapangwa",

    "Tafuta mchezo, mashindano, mechi au Admin": "Tafuta mchezo, mashindano, mechi au Admin",
    "Hakuna mashindano au mechi zinazolingana na vichujio.": "Hakuna mashindano au mechi zinazolingana na vichujio.",

  },
  'ar': {
    'Français':'الفرنسية','العربية':'العربية','MASHINDANO':'البطولات','MECHI NA RATIBA':'المباريات والجدول',
    'LEADERBOARD / RANKINGS':'لوحة الصدارة والترتيب','MATCH TIMER':'مؤقت المباراة','PLAYER REPORTS':'تقارير اللاعبين',
    'MATCH ROOMS':'غرف المباريات','BACKUP ZILIZOHIFADHIWA':'النسخ الاحتياطية المحفوظة','GROUPS ULIZOJIUNGA':'المجموعات المنضم إليها',
    'Unganisha Publishable Key ya Supabase ili kuona mashindano yaliyopo.':'اربط مفتاح Supabase العام لعرض البطولات المتاحة.',
    'Bado hakuna mashindano yaliyochapishwa.':'لم يتم نشر أي بطولة بعد.',
    'Muda wa mechi: ':'مدة المباراة: ',' dakika':' دقيقة','Ada ya kujiunga: TSh ':'رسوم الاشتراك: TSh ',
    'Bado Admin hajaweka mechi. Admin anaweza kubonyeza Panga mechi kuweka ratiba.':'لم يضف المشرف مباريات بعد. يمكنه اختيار جدولة مباراة لإضافة موعد.',
    'Bado hakuna matokeo yaliyowekwa.':'لم تتم إضافة نتائج بعد.','Bado hakuna mechi zilizopangwa.':'لم تتم جدولة مباريات بعد.',
    'Hakuna ripoti zilizotumwa.':'لم يتم إرسال تقارير.','Mshindi: ':'الفائز: ',
    'Match Rooms zitaonekana hapa baada ya kuunganisha akaunti na kuingia kwenye mashindano.':'ستظهر غرف المباريات بعد ربط الحساب والانضمام إلى بطولة.',
    'Jiunge kwa Invite Code':'انضم باستخدام رمز الدعوة','Sehemu ya kuingiza code itaongezwa kwenye hatua ya Match Rooms.':'ستتم إضافة إدخال الرمز إلى قسم غرف المباريات.',
    'Sauti ya moja kwa moja bado inahitaji huduma ya WebRTC.':'لا يزال الصوت المباشر يحتاج إلى خدمة WebRTC.',
    'Muhtasari wa Group: ':'ملخص المجموعة: ','Taarifa ':'تقرير ','Password ya zamani si sahihi: ':'كلمة المرور القديمة غير صحيحة: ',
    'Akaunti: ':'الحساب: ','Haijaingia':'لم يسجل الدخول','Group: ':'المجموعة: ','Muda: ':'الوقت: ','Hali: ':'الحالة: ',
    'Bado haujapangwa':'لم تتم الجدولة بعد','Inasubiri':'قيد الانتظار','Nafasi: ':'الدور: ','Alijiunga: ':'تاريخ الانضمام: ',
    'Ingia kwenye akaunti kwanza ili kuunda au kujiunga na group.':'سجل الدخول أولاً لإنشاء مجموعة أو الانضمام إليها.',
    'Backup • ':'نسخة احتياطية • ','Marejesho: ':'مرات الاستعادة: ','Bado hujaunda au kujiunga na group.':'لم تنشئ مجموعة أو تنضم إلى مجموعة بعد.',
    'wanachama':'أعضاء','Mchezaji ':'اللاعب ','Tumia angalau herufi/namba 6.':'استخدم 6 أحرف أو أرقام على الأقل.',
    'KWG-XXXXXXXX':'KWG-XXXXXXXX','255712345678':'255712345678',
    'TSh ':'TSh ','Admin: ':'المشرف: ','ID: ':'المعرّف: ','Code: ':'الرمز: ','W ':'ف ','D ':'ت ','L ':'خ ','GD ':'فارق ',
    'Ingia kwenye akaunti ili kuona hali ya online':'سجل الدخول لرؤية حالة الاتصال',
    'wameunganishwa sasa hivi':'متصلون الآن',
    'Imeshindikana kupakia mashindano: ':'تعذر تحميل البطولات: ',
    'Imeshindikana kupakia maombi: ':'تعذر تحميل الطلبات: ',
    'Imeshindikana kupakia mechi: ':'تعذر تحميل المباريات: ',
    'Imeshindikana kupakia zawadi: ':'تعذر تحميل الجوائز: ',
    'Imeshindikana kuhifadhi: ':'تعذر الحفظ: ','Imeshindikana kubadili hali: ':'تعذر تغيير الحالة: ',
    'Ratiba haijapatikana: ':'الجدول غير متاح: ','Rankings hazijapatikana: ':'الترتيب غير متاح: ',
    'Reports hazijapatikana: ':'التقارير غير متاحة: ','Imeshindikana kupakia taarifa za Admin: ':'تعذر تحميل معلومات المشرف: ',
    'Backup history haijapatikana: ':'سجل النسخ الاحتياطية غير متاح: ','Imeshindikana kupakia wanachama: ':'تعذر تحميل الأعضاء: ',
    'Ingia kwenye akaunti kwanza ili kutuma ombi.':'سجل الدخول أولاً لإرسال الطلب.',
    'Ombi lako limetumwa kwa Admin. Subiri uthibitisho.':'تم إرسال طلبك إلى المشرف. يرجى انتظار الموافقة.',
    'Admin tayari amekuruhusu. Bonyeza Jiunge / Fungua Match Room.':'وافق المشرف عليك. اختر انضمام / فتح غرفة المباراة.',
  },
};


const Map<String, Map<String, String>> _runtimeTextTranslations = {
  'sw': {
    'KICK OFF AND WINS': 'KICK OFF AND WINS',
    'CHEZA. SHINDANA. SHINDA.': 'CHEZA. SHINDANA. SHINDA.',
    'Jiunge na wachezaji, tengeneza timu na fuatilia matokeo sehemu moja.': 'Jiunge na wachezaji, tengeneza timu na fuatilia matokeo sehemu moja.',
    'Hifadhi': 'Hifadhi',
    'Ingia kwenye akaunti ya Group Admin kwanza.': 'Ingia kwenye akaunti ya Admin wa Group kwanza.',
    'THIBITISHA PASSWORD YA ADMIN WA GROUP': 'THIBITISHA PASSWORD YA ADMIN WA GROUP',
    'Zawadi imehifadhiwa kikamilifu.': 'Zawadi imehifadhiwa kikamilifu.',
    'Hali ya zawadi imebadilishwa.': 'Hali ya zawadi imebadilishwa.',
    'Taarifa hizi ni muonekano wa kusomeka wa backup. Faili ya JSON ya kurejesha data imehifadhiwa tofauti.': 'Hizi ni taarifa za backup za kusomeka. Faili ya JSON ya kurejesha data imehifadhiwa tofauti.',
    'Weka password ya zamani, password mpya ya angalau herufi/namba 6, na zirudie zifanane.': 'Weka password ya zamani, password mpya yenye angalau herufi/namba 6, kisha irudie.',
    'Ondoa mwanachama?': 'Ondoa mwanachama?',
    'ONDOA MWANACHAMA': 'ONDOA MWANACHAMA',
    'Futa mechi/tukio?': 'Futa mechi/tukio?',
    'FUTA': 'FUTA',
    'Mechi/tukio limefutwa.': 'Mechi/tukio limefutwa.',
    'Tumia kitufe hapo juu kuunda mashindano ya group hili.': 'Tumia kitufe hapo juu kuunda mashindano ya group hili.',
    'Mechi zitaonekana hapa zikishapangwa kwenye mashindano.': 'Mechi zitaonekana hapa baada ya kupangwa kwenye mashindano.',
    'Mwanachama huyu ataondolewa kwenye group hili.': 'Mwanachama huyu ataondolewa kwenye group hili.',
    'Ingiza password ya Group iliyowekwa kwenye Usalama wa Admin.': 'Ingiza password ya Group iliyowekwa kwenye Usalama wa Admin.',
    'Tumia keyboard ya kawaida: unaweza kuweka herufi kubwa/ndogo, namba na alama. Angalau vibambo 6.': 'Tumia keyboard ya kawaida: herufi kubwa/ndogo, namba na alama. Angalau vibambo 6.',
    'Weka PIN au password ya kwanza ya Admin wa group hili.': 'Weka PIN au password ya kwanza ya Admin wa group hili.',
    'PIN mpya lazima iwe na angalau herufi/namba 6 na zote mbili zifanane.': 'PIN mpya iwe na angalau herufi/namba 6 na sehemu zote mbili zifanane.',
    'Rejesha backup ya Group?': 'Rejesha backup ya Group?',
    'Rejesha sasa': 'Rejesha sasa',
    'Create Group — kuwa Admin': 'Tengeneza Group — kuwa Admin',
    'Join Group': 'Jiunge na Group',
    'FUNGA ADMIN': 'FUNGA ADMIN',
    'Wachezaji waliojisajili kwenye group': 'Wachezaji waliojisajili kwenye group',
    'Akaunti moja kwa mashindano, timu na Match Rooms.': 'Akaunti moja kwa mashindano, timu na Match Rooms.',
    'Muunganisho wa Supabase utawashwa baada ya kuweka Publishable Key salama wakati wa build.': 'Supabase itaunganishwa baada ya kuweka Publishable Key salama wakati wa kutengeneza programu.',
  },
  'en': {
    'CHEZA. SHINDANA. SHINDA.': 'PLAY. COMPETE. WIN.',
    'Jiunge na wachezaji, tengeneza timu na fuatilia matokeo sehemu moja.': 'Join players, create teams and track results in one place.',
    'Je, umepokea na kuthibitisha TSh ': 'Have you received and verified TSh ',
    'Imeshindikana kupakia washiriki: ': 'Could not load participants: ',
    'Ada ya kushiriki: TSh ': 'Entry fee: TSh ',
    'Maombi ya malipo: ': 'Payment requests: ',
    'Njia: ': 'Method: ',
    'Simu: ': 'Phone: ',
    'Washiriki: ': 'Participants: ',
    'Hifadhi': 'Save',
    'Ingia kwenye akaunti ya Group Admin kwanza.': 'Sign in to the Group Admin account first.',
    'THIBITISHA PASSWORD YA ADMIN WA GROUP': 'CONFIRM GROUP ADMIN PASSWORD',
    'Zawadi imehifadhiwa kikamilifu.': 'Prize saved successfully.',
    'Hali ya zawadi imebadilishwa.': 'Prize status updated.',
    'Taarifa hizi ni muonekano wa kusomeka wa backup. Faili ya JSON ya kurejesha data imehifadhiwa tofauti.': 'This is a readable backup report. The JSON restore file is stored separately.',
    'Weka password ya zamani, password mpya ya angalau herufi/namba 6, na zirudie zifanane.': 'Enter your old password, a new password of at least 6 letters/numbers, and confirm it.',
    'Kumbuka: Password hii ni ya akaunti yako ya kuingia. PIN ya Admin ya Group ni tofauti na itaendelea kusimamiwa kwenye Usalama wa Group.': 'Note: This password is for signing in to your account. The Group Admin PIN is separate and is managed in Group Security.',
    'Ondoa mwanachama?': 'Remove member?',
    'ONDOA MWANACHAMA': 'REMOVE MEMBER',
    'Futa mechi/tukio?': 'Delete match/event?',
    'FUTA': 'DELETE',
    'Mechi/tukio limefutwa.': 'Match/event deleted.',
    'Tumia kitufe hapo juu kuunda mashindano ya group hili.': 'Use the button above to create a tournament for this group.',
    'Mechi zitaonekana hapa zikishapangwa kwenye mashindano.': 'Matches will appear here once scheduled in a tournament.',
    'Mwanachama huyu ataondolewa kwenye group hili.': 'This member will be removed from this group.',
    'Ingiza password ya Group iliyowekwa kwenye Usalama wa Admin.': 'Enter the Group password set in Admin Security.',
    'Tumia keyboard ya kawaida: unaweza kuweka herufi kubwa/ndogo, namba na alama. Angalau vibambo 6.': 'Use the regular keyboard: uppercase/lowercase letters, numbers and symbols. At least 6 characters.',
    'Weka PIN au password ya kwanza ya Admin wa group hili.': 'Set the first PIN or password for this Group Admin.',
    'PIN mpya lazima iwe na angalau herufi/namba 6 na zote mbili zifanane.': 'The new PIN must contain at least 6 letters/numbers and both entries must match.',
    'Rejesha backup ya Group?': 'Restore group backup?',
    'Taarifa za backup zitaunganishwa kwenye database. Kama Group lilifutwa, litaundwa tena na wewe utakuwa Owner; roles za zamani za Admin hazitarejeshwa moja kwa moja.': 'Backup data will be merged into the database. If the group was deleted, it will be recreated with you as Owner; previous Admin roles will not automatically be restored.',
    'Rejesha sasa': 'Restore now',
    'Create Group — kuwa Admin': 'Create Group — become Admin',
    'Join Group': 'Join Group',
    'FUNGA ADMIN': 'LOCK ADMIN',
    'Wachezaji waliojisajili kwenye group': 'Players registered in this group',
    'Akaunti moja kwa mashindano, timu na Match Rooms.': 'One account for tournaments, teams and Match Rooms.',
    'Muunganisho wa Supabase utawashwa baada ya kuweka Publishable Key salama wakati wa build.': 'Supabase connection will be enabled after adding a secure Publishable Key during the build.',
  },
  'fr': {
    'CHEZA. SHINDANA. SHINDA.': 'JOUEZ. AFFRONTEZ. GAGNEZ.',
    'Jiunge na wachezaji, tengeneza timu na fuatilia matokeo sehemu moja.': 'Rejoignez des joueurs, créez des équipes et suivez les résultats au même endroit.',
    'Je, umepokea na kuthibitisha TSh ': 'Avez-vous reçu et confirmé TSh ',
    'Imeshindikana kupakia washiriki: ': 'Impossible de charger les participants : ',
    'Ada ya kushiriki: TSh ': 'Frais de participation : TSh ',
    'Maombi ya malipo: ': 'Demandes de paiement : ',
    'Njia: ': 'Méthode : ',
    'Simu: ': 'Téléphone : ',
    'Washiriki: ': 'Participants : ',
    'Hifadhi': 'Enregistrer',
    'Ingia kwenye akaunti ya Group Admin kwanza.': 'Connectez-vous d’abord au compte administrateur du groupe.',
    'THIBITISHA PASSWORD YA ADMIN WA GROUP': 'CONFIRMER LE MOT DE PASSE ADMIN DU GROUPE',
    'Zawadi imehifadhiwa kikamilifu.': 'Le prix a été enregistré.',
    'Hali ya zawadi imebadilishwa.': 'Le statut du prix a été mis à jour.',
    'Taarifa hizi ni muonekano wa kusomeka wa backup. Faili ya JSON ya kurejesha data imehifadhiwa tofauti.': 'Ceci est un rapport de sauvegarde lisible. Le fichier JSON de restauration est enregistré séparément.',
    'Weka password ya zamani, password mpya ya angalau herufi/namba 6, na zirudie zifanane.': 'Saisissez l’ancien mot de passe, un nouveau mot de passe de 6 caractères minimum, puis confirmez-le.',
    'Kumbuka: Password hii ni ya akaunti yako ya kuingia. PIN ya Admin ya Group ni tofauti na itaendelea kusimamiwa kwenye Usalama wa Group.': 'Remarque : ce mot de passe sert à vous connecter. Le code PIN administrateur du groupe est distinct et reste géré dans la sécurité du groupe.',
    'Ondoa mwanachama?': 'Retirer ce membre ?',
    'ONDOA MWANACHAMA': 'RETIRER LE MEMBRE',
    'Futa mechi/tukio?': 'Supprimer le match/l’événement ?',
    'FUTA': 'SUPPRIMER',
    'Mechi/tukio limefutwa.': 'Match/événement supprimé.',
    'Tumia kitufe hapo juu kuunda mashindano ya group hili.': 'Utilisez le bouton ci-dessus pour créer un tournoi pour ce groupe.',
    'Mechi zitaonekana hapa zikishapangwa kwenye mashindano.': 'Les matchs apparaîtront ici une fois programmés dans un tournoi.',
    'Mwanachama huyu ataondolewa kwenye group hili.': 'Ce membre sera retiré de ce groupe.',
    'Ingiza password ya Group iliyowekwa kwenye Usalama wa Admin.': 'Saisissez le mot de passe du groupe défini dans la sécurité administrateur.',
    'Tumia keyboard ya kawaida: unaweza kuweka herufi kubwa/ndogo, namba na alama. Angalau vibambo 6.': 'Utilisez le clavier normal : majuscules, minuscules, chiffres et symboles. Au moins 6 caractères.',
    'Weka PIN au password ya kwanza ya Admin wa group hili.': 'Définissez le premier code PIN ou mot de passe de l’administrateur du groupe.',
    'PIN mpya lazima iwe na angalau herufi/namba 6 na zote mbili zifanane.': 'Le nouveau code PIN doit contenir au moins 6 caractères et les deux saisies doivent correspondre.',
    'Rejesha backup ya Group?': 'Restaurer la sauvegarde du groupe ?',
    'Taarifa za backup zitaunganishwa kwenye database. Kama Group lilifutwa, litaundwa tena na wewe utakuwa Owner; roles za zamani za Admin hazitarejeshwa moja kwa moja.': 'Les données de sauvegarde seront fusionnées dans la base. Si le groupe a été supprimé, il sera recréé avec vous comme propriétaire ; les anciens rôles administrateur ne seront pas rétablis automatiquement.',
    'Rejesha sasa': 'Restaurer maintenant',
    'Create Group — kuwa Admin': 'Créer un groupe — devenir administrateur',
    'Join Group': 'Rejoindre un groupe',
    'FUNGA ADMIN': 'VERROUILLER ADMIN',
    'Wachezaji waliojisajili kwenye group': 'Joueurs inscrits dans ce groupe',
    'Akaunti moja kwa mashindano, timu na Match Rooms.': 'Un seul compte pour les tournois, les équipes et les salons de match.',
    'Muunganisho wa Supabase utawashwa baada ya kuweka Publishable Key salama wakati wa build.': 'La connexion Supabase sera activée après l’ajout d’une clé publique sécurisée lors de la compilation.',
  },
  'ar': {
    'CHEZA. SHINDANA. SHINDA.': 'العب. نافس. اربح.',
    'Jiunge na wachezaji, tengeneza timu na fuatilia matokeo sehemu moja.': 'انضم إلى اللاعبين وأنشئ الفرق وتابع النتائج في مكان واحد.',
    'Je, umepokea na kuthibitisha TSh ': 'هل استلمت وأكدت مبلغ TSh ',
    'Imeshindikana kupakia washiriki: ': 'تعذر تحميل المشاركين: ',
    'Ada ya kushiriki: TSh ': 'رسوم المشاركة: TSh ',
    'Maombi ya malipo: ': 'طلبات الدفع: ',
    'Njia: ': 'الطريقة: ',
    'Simu: ': 'الهاتف: ',
    'Washiriki: ': 'المشاركون: ',
    'Hifadhi': 'حفظ',
    'Ingia kwenye akaunti ya Group Admin kwanza.': 'سجّل الدخول أولاً إلى حساب مشرف المجموعة.',
    'THIBITISHA PASSWORD YA ADMIN WA GROUP': 'تأكيد كلمة مرور مشرف المجموعة',
    'Zawadi imehifadhiwa kikamilifu.': 'تم حفظ الجائزة بنجاح.',
    'Hali ya zawadi imebadilishwa.': 'تم تحديث حالة الجائزة.',
    'Taarifa hizi ni muonekano wa kusomeka wa backup. Faili ya JSON ya kurejesha data imehifadhiwa tofauti.': 'هذا تقرير مقروء للنسخة الاحتياطية. ملف JSON للاستعادة محفوظ بشكل منفصل.',
    'Weka password ya zamani, password mpya ya angalau herufi/namba 6, na zirudie zifanane.': 'أدخل كلمة المرور القديمة وكلمة مرور جديدة من 6 أحرف أو أرقام على الأقل ثم أكدها.',
    'Kumbuka: Password hii ni ya akaunti yako ya kuingia. PIN ya Admin ya Group ni tofauti na itaendelea kusimamiwa kwenye Usalama wa Group.': 'ملاحظة: كلمة المرور هذه لتسجيل الدخول إلى حسابك. رمز مشرف المجموعة منفصل ويُدار من إعدادات أمان المجموعة.',
    'Ondoa mwanachama?': 'إزالة العضو؟',
    'ONDOA MWANACHAMA': 'إزالة العضو',
    'Futa mechi/tukio?': 'حذف المباراة/الحدث؟',
    'FUTA': 'حذف',
    'Mechi/tukio limefutwa.': 'تم حذف المباراة/الحدث.',
    'Tumia kitufe hapo juu kuunda mashindano ya group hili.': 'استخدم الزر أعلاه لإنشاء بطولة لهذه المجموعة.',
    'Mechi zitaonekana hapa zikishapangwa kwenye mashindano.': 'ستظهر المباريات هنا بعد جدولتها في البطولة.',
    'Mwanachama huyu ataondolewa kwenye group hili.': 'ستتم إزالة هذا العضو من المجموعة.',
    'Ingiza password ya Group iliyowekwa kwenye Usalama wa Admin.': 'أدخل كلمة مرور المجموعة المحددة في إعدادات أمان المشرف.',
    'Tumia keyboard ya kawaida: unaweza kuweka herufi kubwa/ndogo, namba na alama. Angalau vibambo 6.': 'استخدم لوحة المفاتيح العادية: أحرف كبيرة وصغيرة وأرقام ورموز. 6 أحرف على الأقل.',
    'Weka PIN au password ya kwanza ya Admin wa group hili.': 'عيّن أول رمز أو كلمة مرور لمشرف هذه المجموعة.',
    'PIN mpya lazima iwe na angalau herufi/namba 6 na zote mbili zifanane.': 'يجب أن يتكون الرمز الجديد من 6 أحرف أو أرقام على الأقل وأن يتطابق الإدخالان.',
    'Rejesha backup ya Group?': 'استعادة نسخة المجموعة الاحتياطية؟',
    'Taarifa za backup zitaunganishwa kwenye database. Kama Group lilifutwa, litaundwa tena na wewe utakuwa Owner; roles za zamani za Admin hazitarejeshwa moja kwa moja.': 'ستُدمج بيانات النسخة الاحتياطية في قاعدة البيانات. إذا حُذفت المجموعة فستُنشأ مجدداً وستصبح أنت المالك؛ ولن تُستعاد أدوار المشرفين السابقة تلقائياً.',
    'Rejesha sasa': 'استعد الآن',
    'Create Group — kuwa Admin': 'إنشاء مجموعة — كن مشرفاً',
    'Join Group': 'انضم إلى مجموعة',
    'FUNGA ADMIN': 'قفل المشرف',
    'Wachezaji waliojisajili kwenye group': 'اللاعبون المسجلون في المجموعة',
    'Akaunti moja kwa mashindano, timu na Match Rooms.': 'حساب واحد للبطولات والفرق وغرف المباريات.',
    'Muunganisho wa Supabase utawashwa baada ya kuweka Publishable Key salama wakati wa build.': 'سيتم تفعيل اتصال Supabase بعد إضافة المفتاح العام الآمن أثناء البناء.',
  },
};

// Last-mile translations for UI strings that were previously left in Swahili.
// Keep the source phrases as keys so existing Text widgets and dialogs localize too.
const Map<String, Map<String, String>> _remainingUiTranslations = {
  'en': {
    'Mashindano yako,\nushindi wako!': 'Your tournaments,\nyour victory!',
    'ULINZI: PIN YA ADMIN WA GROUP': 'SECURITY: GROUP ADMIN PIN',
    'FUTA GROUP LOTE KABISA?': 'PERMANENTLY DELETE THE ENTIRE GROUP?',
    'NDIYO, FUTA GROUP KABISA': 'YES, PERMANENTLY DELETE GROUP',
    'Ingiza PIN/Password ya Admin ya group hili. PIN ya group nyingine haitaruhusu kufuta backup hii.': 'Enter this group’s Admin PIN/password. A PIN from another group cannot delete this backup.',
    'FUTA BACKUP KABISA?': 'PERMANENTLY DELETE BACKUP?',
    'PIN ya Admin wa group imethibitishwa. Backup hii na faili lake zitafutwa kabisa. Group lenyewe na data zake hazitafutwa. HATUA HII HAIWEZI KURUDISHWA.': 'The group Admin PIN has been verified. This backup and its file will be permanently deleted. The group and its data will not be deleted. THIS ACTION CANNOT BE UNDONE.',
    'NDIYO, FUTA KABISA': 'YES, DELETE PERMANENTLY',
    'FUTA KABISA': 'DELETE PERMANENTLY',
    'Unataka kumwondoa ': 'Do you want to remove ',
    ' kwenye mashindano haya? Hatakuwa na ruhusa ya kuingia Match Room mpaka Admin amthibitishe tena.': ' from this tournament? They will not be allowed to enter the Match Room until an Admin verifies them again.',
    ' ameondolewa kwenye mashindano.': ' has been removed from the tournament.',
    'Imeshindikana kufungua uthibitisho wa Admin: ': 'Could not open Admin verification: ',
    'Imeshindikana kuhifadhi zawadi: ': 'Could not save the prize: ',
    'Imeshindikana kubadili hali ya zawadi: ': 'Could not update the prize status: ',
    'Imeshindikana kubadilisha password: ': 'Could not change the password: ',
    'Una uhakika unataka kumwondoa ': 'Are you sure you want to remove ',
    ' kwenye group hili?': ' from this group?',
    ' ameondolewa kwenye group.': ' has been removed from the group.',
    'Una uhakika unataka kufuta "': 'Are you sure you want to delete "',
    '"? Hatua hii haiwezi kurudishwa.': '"? This action cannot be undone.',

    'Ingiza PIN/Password ya Admin wa "': 'Enter the Admin PIN/password for "',
    '". PIN ya group nyingine haitaruhusu kufuta group hili.': '". A PIN from another group cannot delete this group.',
    'INGIA ADMIN • ': 'ADMIN LOGIN • ',
    'Usalama wa Admin • ': 'Admin security • ',

    'Utaondolewa kwenye "': 'You will be removed from "',
    '" na hutakuwa tena mwanachama. Unaweza kujiunga tena kwa Invite Code ikiwa group lipo wazi.': '" and will no longer be a member. You can rejoin with an Invite Code if the group is open.',
    'PIN imethibitishwa. Una uhakika unataka kufuta "': 'PIN verified. Are you sure you want to delete "',
    '"? Mashindano na taarifa zake zinazohusiana na group hili pia zinaweza kufutwa. HATUA HII HAIWEZI KURUDISHWA.': '"? Tournaments and related information for this group may also be deleted. THIS ACTION CANNOT BE UNDONE.',
    'Unahamisha umiliki wa "': 'You are transferring ownership of "',
    '" kwa mwanachama huyu. Wewe utakuwa Admin badala ya Owner.': '" to this member. You will become an Admin instead of the Owner.',

    'PIN/Password ya Admin wa group': 'Group Admin PIN/password',
    'Tumia angalau herufi/namba 6.': 'Use at least 6 letters or numbers.',
    'Code: ': 'Code: ',
    'Invite Code: ': 'Invite Code: ',

  },
  'sw': {
    'Mashindano yako,\nushindi wako!': 'Mashindano yako,\nushindi wako!',
    'ULINZI: PIN YA ADMIN WA GROUP': 'ULINZI: PIN YA ADMIN WA GROUP',
    'FUTA GROUP LOTE KABISA?': 'FUTA GROUP LOTE KABISA?',
    'NDIYO, FUTA GROUP KABISA': 'NDIYO, FUTA GROUP KABISA',
    'Ingiza PIN/Password ya Admin ya group hili. PIN ya group nyingine haitaruhusu kufuta backup hii.': 'Ingiza PIN/Password ya Admin ya group hili. PIN ya group nyingine haitaruhusu kufuta backup hii.',
    'FUTA BACKUP KABISA?': 'FUTA BACKUP KABISA?',
    'PIN ya Admin wa group imethibitishwa. Backup hii na faili lake zitafutwa kabisa. Group lenyewe na data zake hazitafutwa. HATUA HII HAIWEZI KURUDISHWA.': 'PIN ya Admin wa group imethibitishwa. Backup hii na faili lake zitafutwa kabisa. Group lenyewe na data zake hazitafutwa. HATUA HII HAIWEZI KURUDISHWA.',
    'NDIYO, FUTA KABISA': 'NDIYO, FUTA KABISA',
    'FUTA KABISA': 'FUTA KABISA',
    'Unataka kumwondoa ': 'Unataka kumwondoa ',
    ' kwenye mashindano haya? Hatakuwa na ruhusa ya kuingia Match Room mpaka Admin amthibitishe tena.': ' kwenye mashindano haya? Hatakuwa na ruhusa ya kuingia Match Room mpaka Admin amthibitishe tena.',
    ' ameondolewa kwenye mashindano.': ' ameondolewa kwenye mashindano.',
    'Imeshindikana kufungua uthibitisho wa Admin: ': 'Imeshindikana kufungua uthibitisho wa Admin: ',
    'Imeshindikana kuhifadhi zawadi: ': 'Imeshindikana kuhifadhi zawadi: ',
    'Imeshindikana kubadili hali ya zawadi: ': 'Imeshindikana kubadili hali ya zawadi: ',
    'Imeshindikana kubadilisha password: ': 'Imeshindikana kubadilisha password: ',
    'Una uhakika unataka kumwondoa ': 'Una uhakika unataka kumwondoa ',
    ' kwenye group hili?': ' kwenye group hili?',
    ' ameondolewa kwenye group.': ' ameondolewa kwenye group.',
    'Una uhakika unataka kufuta "': 'Una uhakika unataka kufuta "',
    '"? Hatua hii haiwezi kurudishwa.': '"? Hatua hii haiwezi kurudishwa.',

    'Ingiza PIN/Password ya Admin wa "': 'Ingiza PIN/Password ya Admin wa "',
    '". PIN ya group nyingine haitaruhusu kufuta group hili.': '". PIN ya group nyingine haitaruhusu kufuta group hili.',
    'INGIA ADMIN • ': 'INGIA ADMIN • ',
    'Usalama wa Admin • ': 'Usalama wa Admin • ',

    'Utaondolewa kwenye "': 'Utaondolewa kwenye "',
    '" na hutakuwa tena mwanachama. Unaweza kujiunga tena kwa Invite Code ikiwa group lipo wazi.': '" na hutakuwa tena mwanachama. Unaweza kujiunga tena kwa Invite Code ikiwa group lipo wazi.',
    'PIN imethibitishwa. Una uhakika unataka kufuta "': 'PIN imethibitishwa. Una uhakika unataka kufuta "',
    '"? Mashindano na taarifa zake zinazohusiana na group hili pia zinaweza kufutwa. HATUA HII HAIWEZI KURUDISHWA.': '"? Mashindano na taarifa zake zinazohusiana na group hili pia zinaweza kufutwa. HATUA HII HAIWEZI KURUDISHWA.',
    'Unahamisha umiliki wa "': 'Unahamisha umiliki wa "',
    '" kwa mwanachama huyu. Wewe utakuwa Admin badala ya Owner.': '" kwa mwanachama huyu. Wewe utakuwa Admin badala ya Owner.',

    'PIN/Password ya Admin wa group': 'PIN/Password ya Admin wa group',
    'Tumia angalau herufi/namba 6.': 'Tumia angalau herufi/namba 6.',
    'Code: ': 'Code: ',
    'Invite Code: ': 'Invite Code: ',

    'LEADERBOARD / RANKINGS': 'NAFASI ZA WACHEZAJI',
    'MATCH TIMER': 'MUDA WA MECHI',
    'PLAYER REPORTS': 'RIPOTI ZA WACHEZAJI',
    'MATCH ROOMS': 'VYUMBA VYA MECHI',
    'Group Invite Code': 'Msimbo wa mwaliko wa kundi',
    'Invite code': 'Msimbo wa mwaliko',
    'Password': 'Nenosiri',
    'Email': 'Barua pepe',
    'OWNER / ADMIN': 'MMILIKI / MSIMAMIZI',
    'Refresh': 'Onyesha upya',
    'Share / Copy information': 'Shiriki / Nakili taarifa',
    'Solo': 'Mchezaji mmoja',
    'Duo': 'Wachezaji wawili',
    'Squad': 'Kikosi',
    'Custom': 'Maalum',
    'Knockout': 'Mfumo wa mtoano',
    'Round Robin': 'Mfumo wa kila timu kucheza na nyingine',
    'League': 'Ligi',
    'Score A': 'Alama za timu A',
    'Score B': 'Alama za timu B',
    'Player ID (si lazima)': 'Kitambulisho cha mchezaji (si lazima)',
    'M-Pesa / Mobile Money': 'M-Pesa / Pesa kwa simu',
    'Visa / Mastercard': 'Visa / Mastercard',
    'Group': 'Kundi',
    'Match Room': 'Chumba cha mechi',
    'Voice Chat': 'Mazungumzo ya sauti',
    'Share': 'Shiriki',
    'Copy': 'Nakili',

  },
  'fr': {
    'Mashindano yako,\nushindi wako!': 'Vos tournois,\nvotre victoire !',
    'ULINZI: PIN YA ADMIN WA GROUP': 'SÉCURITÉ : CODE ADMIN DU GROUPE',
    'FUTA GROUP LOTE KABISA?': 'SUPPRIMER DÉFINITIVEMENT TOUT LE GROUPE ?',
    'NDIYO, FUTA GROUP KABISA': 'OUI, SUPPRIMER DÉFINITIVEMENT LE GROUPE',
    'Ingiza PIN/Password ya Admin ya group hili. PIN ya group nyingine haitaruhusu kufuta backup hii.': 'Saisissez le code ou mot de passe administrateur de ce groupe. Le code d’un autre groupe ne permet pas de supprimer cette sauvegarde.',
    'FUTA BACKUP KABISA?': 'SUPPRIMER DÉFINITIVEMENT LA SAUVEGARDE ?',
    'PIN ya Admin wa group imethibitishwa. Backup hii na faili lake zitafutwa kabisa. Group lenyewe na data zake hazitafutwa. HATUA HII HAIWEZI KURUDISHWA.': 'Le code administrateur du groupe a été vérifié. Cette sauvegarde et son fichier seront supprimés définitivement. Le groupe et ses données ne seront pas supprimés. CETTE ACTION EST IRRÉVERSIBLE.',
    'NDIYO, FUTA KABISA': 'OUI, SUPPRIMER DÉFINITIVEMENT',
    'FUTA KABISA': 'SUPPRIMER DÉFINITIVEMENT',
    'Unataka kumwondoa ': 'Voulez-vous retirer ',
    ' kwenye mashindano haya? Hatakuwa na ruhusa ya kuingia Match Room mpaka Admin amthibitishe tena.': ' de ce tournoi ? Il ne pourra pas entrer dans le salon de match avant une nouvelle vérification par un administrateur.',
    ' ameondolewa kwenye mashindano.': ' a été retiré du tournoi.',
    'Imeshindikana kufungua uthibitisho wa Admin: ': 'Impossible d’ouvrir la vérification administrateur : ',
    'Imeshindikana kuhifadhi zawadi: ': 'Impossible d’enregistrer le prix : ',
    'Imeshindikana kubadili hali ya zawadi: ': 'Impossible de modifier le statut du prix : ',
    'Imeshindikana kubadilisha password: ': 'Impossible de modifier le mot de passe : ',
    'Una uhakika unataka kumwondoa ': 'Voulez-vous vraiment retirer ',
    ' kwenye group hili?': ' de ce groupe ?',
    ' ameondolewa kwenye group.': ' a été retiré du groupe.',
    'Una uhakika unataka kufuta "': 'Voulez-vous vraiment supprimer « ',
    '"? Hatua hii haiwezi kurudishwa.': ' » ? Cette action est irréversible.',

    'Ingiza PIN/Password ya Admin wa "': 'Saisissez le code ou mot de passe administrateur de "',
    '". PIN ya group nyingine haitaruhusu kufuta group hili.': '". Le code d’un autre groupe ne permet pas de supprimer celui-ci.',
    'INGIA ADMIN • ': 'CONNEXION ADMIN • ',
    'Usalama wa Admin • ': 'Sécurité administrateur • ',

    'Utaondolewa kwenye "': 'Vous serez retiré de « ',
    '" na hutakuwa tena mwanachama. Unaweza kujiunga tena kwa Invite Code ikiwa group lipo wazi.': ' » et ne serez plus membre. Vous pourrez rejoindre à nouveau le groupe avec un code d’invitation s’il est ouvert.',
    'PIN imethibitishwa. Una uhakika unataka kufuta "': 'Code vérifié. Voulez-vous vraiment supprimer « ',
    '"? Mashindano na taarifa zake zinazohusiana na group hili pia zinaweza kufutwa. HATUA HII HAIWEZI KURUDISHWA.': ' » ? Les tournois et les informations associées à ce groupe peuvent également être supprimés. CETTE ACTION EST IRRÉVERSIBLE.',
    'Unahamisha umiliki wa "': 'Vous transférez la propriété de « ',
    '" kwa mwanachama huyu. Wewe utakuwa Admin badala ya Owner.': ' » à ce membre. Vous deviendrez administrateur au lieu de propriétaire.',

    'PIN/Password ya Admin wa group': 'Code ou mot de passe de l’administrateur du groupe',
    'Tumia angalau herufi/namba 6.': 'Utilisez au moins 6 lettres ou chiffres.',
    'Code: ': 'Code : ',
    'Invite Code: ': 'Code d’invitation : ',

  },
  'ar': {
    'Mashindano yako,\nushindi wako!': 'بطولاتك،\nانتصارك!',
    'ULINZI: PIN YA ADMIN WA GROUP': 'الأمان: رمز مشرف المجموعة',
    'FUTA GROUP LOTE KABISA?': 'هل تريد حذف المجموعة بالكامل نهائيًا؟',
    'NDIYO, FUTA GROUP KABISA': 'نعم، احذف المجموعة نهائيًا',
    'Ingiza PIN/Password ya Admin ya group hili. PIN ya group nyingine haitaruhusu kufuta backup hii.': 'أدخل رمز أو كلمة مرور مشرف هذه المجموعة. لن يسمح رمز مجموعة أخرى بحذف هذه النسخة الاحتياطية.',
    'FUTA BACKUP KABISA?': 'هل تريد حذف النسخة الاحتياطية نهائيًا؟',
    'PIN ya Admin wa group imethibitishwa. Backup hii na faili lake zitafutwa kabisa. Group lenyewe na data zake hazitafutwa. HATUA HII HAIWEZI KURUDISHWA.': 'تم التحقق من رمز مشرف المجموعة. سيتم حذف هذه النسخة الاحتياطية وملفها نهائيًا. لن يتم حذف المجموعة أو بياناتها. لا يمكن التراجع عن هذا الإجراء.',
    'NDIYO, FUTA KABISA': 'نعم، احذف نهائيًا',
    'FUTA KABISA': 'حذف نهائي',
    'Unataka kumwondoa ': 'هل تريد إزالة ',
    ' kwenye mashindano haya? Hatakuwa na ruhusa ya kuingia Match Room mpaka Admin amthibitishe tena.': ' من هذه البطولة؟ لن يتمكن من دخول غرفة المباراة حتى يعيد المشرف التحقق منه.',
    ' ameondolewa kwenye mashindano.': ' تمت إزالته من البطولة.',
    'Imeshindikana kufungua uthibitisho wa Admin: ': 'تعذر فتح تحقق المشرف: ',
    'Imeshindikana kuhifadhi zawadi: ': 'تعذر حفظ الجائزة: ',
    'Imeshindikana kubadili hali ya zawadi: ': 'تعذر تحديث حالة الجائزة: ',
    'Imeshindikana kubadilisha password: ': 'تعذر تغيير كلمة المرور: ',
    'Una uhakika unataka kumwondoa ': 'هل تريد بالتأكيد إزالة ',
    ' kwenye group hili?': ' من هذه المجموعة؟',
    ' ameondolewa kwenye group.': ' تمت إزالته من المجموعة.',
    'Una uhakika unataka kufuta "': 'هل تريد بالتأكيد حذف « ',
    '"? Hatua hii haiwezi kurudishwa.': ' »؟ لا يمكن التراجع عن هذا الإجراء.',

    'Ingiza PIN/Password ya Admin wa "': 'أدخل رمز أو كلمة مرور مشرف المجموعة "',
    '". PIN ya group nyingine haitaruhusu kufuta group hili.': '". لن يسمح رمز مجموعة أخرى بحذف هذه المجموعة.',
    'INGIA ADMIN • ': 'تسجيل دخول المشرف • ',
    'Usalama wa Admin • ': 'أمان المشرف • ',

    'Utaondolewa kwenye "': 'ستتم إزالتك من المجموعة «',
    '" na hutakuwa tena mwanachama. Unaweza kujiunga tena kwa Invite Code ikiwa group lipo wazi.': '» ولن تعود عضوًا فيها. يمكنك الانضمام مجددًا باستخدام رمز الدعوة إذا كانت المجموعة مفتوحة.',
    'PIN imethibitishwa. Una uhakika unataka kufuta "': 'تم التحقق من الرمز. هل تريد بالتأكيد حذف «',
    '"? Mashindano na taarifa zake zinazohusiana na group hili pia zinaweza kufutwa. HATUA HII HAIWEZI KURUDISHWA.': '»؟ قد تُحذف البطولات والمعلومات المرتبطة بهذه المجموعة أيضًا. لا يمكن التراجع عن هذا الإجراء.',
    'Unahamisha umiliki wa "': 'أنت تنقل ملكية المجموعة «',
    '" kwa mwanachama huyu. Wewe utakuwa Admin badala ya Owner.': '» إلى هذا العضو. ستصبح مشرفًا بدلًا من المالك.',

    'PIN/Password ya Admin wa group': 'رمز أو كلمة مرور مشرف المجموعة',
    'Tumia angalau herufi/namba 6.': 'استخدم 6 أحرف أو أرقام على الأقل.',
    'Code: ': 'الرمز: ',
    'Invite Code: ': 'رمز الدعوة: ',

  },
};

const Map<String, Map<String, String>> _paymentTranslations = {
  'en': {
    'Chagua njia ya malipo ili kuendelea.': 'Choose a payment method to continue.',
    'Weka namba sahihi ya Tanzania, mfano 255712345678.': 'Enter a valid Tanzania phone number, for example 255712345678.',
    'Tunaandaa ombi la malipo...': 'Preparing your payment request...',
    'Malipo hayajaanzishwa.': 'Payment has not started.',
    'Majibu ya malipo si sahihi.': 'The payment response is invalid.',
    'Mfumo haukurudisha namba ya ombi la malipo. Jaribu tena.': 'The system did not return a payment reference. Try again.',
    'Ombi limehifadhiwa lakini kiungo salama cha Visa/Mastercard hakijarudishwa. Bonyeza ENDELEA KULIPA tena kujaribu kufungua ombi hilo hilo.': 'Your request was saved, but a secure Visa/Mastercard link was not returned. Select CONTINUE TO PAY to retry the same request.',
    'Kiungo cha malipo kipo, lakini simu haikuweza kukifungua. Bonyeza ENDELEA KULIPA tena.': 'The payment link is ready, but your phone could not open it. Select CONTINUE TO PAY again.',
    'Ombi la M-Pesa limeanzishwa. Angalia simu yako na thibitisha malipo; bonyeza ANGALIA HALI YA MALIPO kama uthibitisho haujaja.': 'The M-Pesa request has started. Check your phone and approve the payment; select CHECK PAYMENT STATUS if confirmation does not arrive.',
    'Ukurasa salama wa Visa/Mastercard umefunguliwa. Kamilisha malipo kisha urudi hapa.': 'The secure Visa/Mastercard page is open. Complete the payment and return here.',
    'Malipo yamethibitishwa kikamilifu. Tunakupeleka kwenye Match Room...': 'Payment confirmed. Taking you to the Match Room...',
    'Malipo hayajakamilika (': 'Payment not completed (',
    '). Unaweza kuanzisha malipo mapya.': '). You can start a new payment.',
    'Bado tunasubiri uthibitisho wa malipo (': 'Waiting for payment confirmation (',
    'Imeshindikana kukagua malipo: ': 'Could not check payment: ',
    'Malipo yameshindwa: ': 'Payment failed: ',
    'KAMILISHA MALIPO': 'COMPLETE PAYMENT',
    'CHAGUA NJIA YA MALIPO': 'CHOOSE PAYMENT METHOD',
    'Njia ya malipo': 'Payment method',
    'Namba ya simu ya kulipia': 'Payment phone number',
    'INAANDAA...': 'PREPARING...',
    'ENDELEA KULIPA': 'CONTINUE TO PAY',
    'ENDELEA NA OMBI HILI': 'CONTINUE WITH THIS REQUEST',
    'ANGALIA HALI YA MALIPO': 'CHECK PAYMENT STATUS',
    'Utaingia Match Room baada tu ya mfumo kuthibitisha malipo. Usitume PIN au nenosiri lako kwa mtu yeyote.': 'You will enter the Match Room only after the system confirms payment. Never share your PIN or password.',
    'Ada ya kujiunga': 'Entry fee',
  },
  'fr': {
    'Chagua njia ya malipo ili kuendelea.': 'Choisissez un mode de paiement pour continuer.',
    'Weka namba sahihi ya Tanzania, mfano 255712345678.': 'Saisissez un numéro tanzanien valide, par exemple 255712345678.',
    'Tunaandaa ombi la malipo...': 'Préparation de votre demande de paiement...',
    'Malipo hayajaanzishwa.': 'Le paiement n’a pas commencé.',
    'Majibu ya malipo si sahihi.': 'La réponse de paiement est invalide.',
    'Mfumo haukurudisha namba ya ombi la malipo. Jaribu tena.': 'Le système n’a pas renvoyé de référence de paiement. Réessayez.',
    'Malipo yamethibitishwa kikamilifu. Tunakupeleka kwenye Match Room...': 'Paiement confirmé. Redirection vers le salon de match...',
    'Malipo hayajakamilika (': 'Paiement non terminé (',
    '). Unaweza kuanzisha malipo mapya.': '). Vous pouvez lancer un nouveau paiement.',
    'Bado tunasubiri uthibitisho wa malipo (': 'En attente de confirmation du paiement (',
    'Imeshindikana kukagua malipo: ': 'Impossible de vérifier le paiement : ',
    'Malipo yameshindwa: ': 'Échec du paiement : ',
    'KAMILISHA MALIPO': 'EFFECTUER LE PAIEMENT',
    'CHAGUA NJIA YA MALIPO': 'CHOISIR LE MODE DE PAIEMENT',
    'Njia ya malipo': 'Mode de paiement',
    'Namba ya simu ya kulipia': 'Numéro de téléphone de paiement',
    'INAANDAA...': 'PRÉPARATION...',
    'ENDELEA KULIPA': 'CONTINUER LE PAIEMENT',
    'ENDELEA NA OMBI HILI': 'CONTINUER CETTE DEMANDE',
    'ANGALIA HALI YA MALIPO': 'VÉRIFIER LE PAIEMENT',
    'Utaingia Match Room baada tu ya mfumo kuthibitisha malipo. Usitume PIN au nenosiri lako kwa mtu yeyote.': 'Vous accéderez au salon de match uniquement après confirmation du paiement. Ne partagez jamais votre code PIN ni votre mot de passe.',
    'Ada ya kujiunga': 'Frais d’inscription',
  },
  'ar': {
    'Chagua njia ya malipo ili kuendelea.': 'اختر طريقة الدفع للمتابعة.',
    'Weka namba sahihi ya Tanzania, mfano 255712345678.': 'أدخل رقم هاتف تنزانياً صحيحاً، مثال 255712345678.',
    'Tunaandaa ombi la malipo...': 'جارٍ تجهيز طلب الدفع...',
    'Malipo hayajaanzishwa.': 'لم يبدأ الدفع.',
    'Majibu ya malipo si sahihi.': 'استجابة الدفع غير صحيحة.',
    'Mfumo haukurudisha namba ya ombi la malipo. Jaribu tena.': 'لم يُرجع النظام مرجع الدفع. حاول مرة أخرى.',
    'Malipo yamethibitishwa kikamilifu. Tunakupeleka kwenye Match Room...': 'تم تأكيد الدفع. جارٍ نقلك إلى غرفة المباراة...',
    'Malipo hayajakamilika (': 'لم يكتمل الدفع (',
    '). Unaweza kuanzisha malipo mapya.': '). يمكنك بدء عملية دفع جديدة.',
    'Bado tunasubiri uthibitisho wa malipo (': 'بانتظار تأكيد الدفع (',
    'Imeshindikana kukagua malipo: ': 'تعذر التحقق من الدفع: ',
    'Malipo yameshindwa: ': 'فشل الدفع: ',
    'KAMILISHA MALIPO': 'إكمال الدفع',
    'CHAGUA NJIA YA MALIPO': 'اختر طريقة الدفع',
    'Njia ya malipo': 'طريقة الدفع',
    'Namba ya simu ya kulipia': 'رقم هاتف الدفع',
    'INAANDAA...': 'جارٍ التجهيز...',
    'ENDELEA KULIPA': 'متابعة الدفع',
    'ENDELEA NA OMBI HILI': 'متابعة هذا الطلب',
    'ANGALIA HALI YA MALIPO': 'تحقق من حالة الدفع',
    'Utaingia Match Room baada tu ya mfumo kuthibitisha malipo. Usitume PIN au nenosiri lako kwa mtu yeyote.': 'لن تدخل غرفة المباراة إلا بعد تأكيد النظام للدفع. لا تشارك رقمك السري أو كلمة مرورك.',
    'Ada ya kujiunga': 'رسوم الاشتراك',
  },
};


String tournamentDeleteConfirmation(String title) {
  final messages = <String, String>{
    'en': 'Are you sure you want to delete "$title"? Matches, registrations and related information will also be deleted.',
    'sw': 'Una uhakika unataka kufuta "$title"? Mechi, usajili na taarifa zote zinazohusiana nazo pia zitafutwa.',
    'ar': 'هل أنت متأكد أنك تريد حذف "$title"؟ سيتم أيضًا حذف المباريات والتسجيلات والمعلومات المرتبطة بها.',
    'fr': 'Voulez-vous vraiment supprimer « $title » ? Les matchs, les inscriptions et les informations associées seront également supprimés.',
  };
  return messages[appLanguage.value] ?? messages['en']!;
}

// Centralized translations for the Admin Wallet, owner commission and prize distribution.
// Keep all new wallet UI labels in all four supported languages before exposing the feature.
const Map<String, Map<String, String>> _walletTranslations = {
  'en': {
    'wallet': 'Wallet',
    'admin_wallet': 'Admin Wallet',
    'owner_wallet': 'Owner Wallet',
    'available_balance': 'Available balance',
    'pending_balance': 'Pending balance',
    'total_earnings': 'Total earnings',
    'transaction_history': 'Transaction history',
    'withdraw': 'Withdraw',
    'withdrawal_request': 'Withdrawal request',
    'payout_method': 'Payout method',
    'payout_account': 'Payout account',
    'request_withdrawal': 'Request withdrawal',
    'withdrawal_status': 'Withdrawal status',
    'commission': 'Platform commission',
    'commission_rate': 'Commission rate',
    'prize_distribution': 'Prize distribution',
    'distribute_prizes': 'Distribute prizes',
    'winner': 'Winner',
    'placement': 'Position',
    'prize_amount': 'Prize amount',
    'manual_distribution': 'Manual distribution',
    'automatic_distribution': 'Automatic distribution',
    'approve_payout': 'Approve payout',
    'payment_pending': 'Payment pending confirmation',
    'payment_confirmed': 'Payment confirmed',
    'insufficient_balance': 'Insufficient available balance',
    'no_transactions': 'No transactions yet',
    'save_changes': 'Save changes',
    'cancel': 'Cancel',
    'wallet_dashboard': 'Wallet dashboard',
    'currency_tzs': 'Tanzanian shillings (TZS)',
    'no_wallet_yet': 'No wallet activity yet',
    'wallet_load_error': 'Could not load wallet',
    'wallet_refresh': 'Refresh',
    'gross_credits': 'Total credits',
    'gross_debits': 'Total debits',
    'ledger_credit': 'Credit',
    'ledger_debit': 'Debit',
    'wallet_security_note': 'Only confirmed funds are shown. Withdrawals require owner approval.',
    'open_wallet': 'Open Wallet',
    'created_at_label': 'Date',
    'configure_commission': 'Configure commission',
    'commission_not_set': 'Commission rate has not been set',
    'save_commission': 'Save commission rate',
    'commission_updated': 'Commission rate saved',
    'owner_commission_title': 'Owner commission settings',
    'commission_percent': 'Commission percentage',
    'paybill_accounts': 'My PayBill accounts',
    'add_paybill': 'Add PayBill',
    'paybill_provider': 'Mobile money provider',
    'paybill_business': 'Business / account name',
    'paybill_number': 'PayBill / merchant number',
    'paybill_reference': 'Account reference (optional)',
    'paybill_label': 'Display name (optional)',
    'save_paybill': 'Submit PayBill details',
    'paybill_pending': 'Waiting for provider verification',
    'paybill_verified': 'Verified',
    'paybill_rejected': 'Rejected',
    'paybill_suspended': 'Suspended',
    'no_paybill': 'No PayBill account added yet',
    'paybill_notice': 'Your PayBill details will be checked before they can receive tournament payments. Do not enter API secrets here.',
    'paybill_saved': 'PayBill details submitted for verification',
    'provider_vodacom': 'Vodacom M-Pesa',
    'provider_airtel': 'Airtel Money',
    'provider_mixx': 'Mixx by Yas',
    'provider_halo': 'HaloPesa',
    'provider_other': 'Other provider',
  },
  'sw': {
    'wallet': 'Pochi la fedha',
    'admin_wallet': 'Pochi la Admin',
    'owner_wallet': 'Pochi la Mmiliki',
    'available_balance': 'Salio linalopatikana',
    'pending_balance': 'Salio linalosubiri',
    'total_earnings': 'Jumla ya mapato',
    'transaction_history': 'Historia ya miamala',
    'withdraw': 'Toa pesa',
    'withdrawal_request': 'Ombi la kutoa pesa',
    'payout_method': 'Njia ya kupokea pesa',
    'payout_account': 'Akaunti ya kupokea pesa',
    'request_withdrawal': 'Omba kutoa pesa',
    'withdrawal_status': 'Hali ya ombi la kutoa pesa',
    'commission': 'Kamisheni ya mfumo',
    'commission_rate': 'Asilimia ya kamisheni',
    'prize_distribution': 'Mgawanyo wa zawadi',
    'distribute_prizes': 'Gawa zawadi',
    'winner': 'Mshindi',
    'placement': 'Nafasi',
    'prize_amount': 'Kiasi cha zawadi',
    'manual_distribution': 'Mgawanyo wa mkono',
    'automatic_distribution': 'Mgawanyo wa moja kwa moja',
    'approve_payout': 'Idhinisha malipo',
    'payment_pending': 'Malipo yanasubiri uthibitisho',
    'payment_confirmed': 'Malipo yamethibitishwa',
    'insufficient_balance': 'Salio linalopatikana halitoshi',
    'no_transactions': 'Bado hakuna miamala',
    'save_changes': 'Hifadhi mabadiliko',
    'cancel': 'Ghairi',
    'wallet_dashboard': 'Dashibodi ya Wallet',
    'currency_tzs': 'Shilingi za Tanzania (TZS)',
    'no_wallet_yet': 'Bado hakuna miamala kwenye Wallet',
    'wallet_load_error': 'Imeshindikana kupakia Wallet',
    'wallet_refresh': 'Onyesha upya',
    'gross_credits': 'Jumla ya fedha zilizoingia',
    'gross_debits': 'Jumla ya fedha zilizotoka',
    'ledger_credit': 'Fedha zimeingia',
    'ledger_debit': 'Fedha zimetoka',
    'wallet_security_note': 'Fedha zinazoonekana zimethibitishwa tu. Maombi ya kutoa pesa yanahitaji idhini ya mmiliki.',
    'open_wallet': 'Fungua Wallet',
    'created_at_label': 'Tarehe',
    'configure_commission': 'Weka kamisheni',
    'commission_not_set': 'Asilimia ya kamisheni bado haijawekwa',
    'save_commission': 'Hifadhi asilimia ya kamisheni',
    'commission_updated': 'Asilimia ya kamisheni imehifadhiwa',
    'owner_commission_title': 'Mipangilio ya kamisheni ya mmiliki',
    'commission_percent': 'Asilimia ya kamisheni',
    'paybill_accounts': 'Akaunti zangu za PayBill',
    'add_paybill': 'Ongeza PayBill',
    'paybill_provider': 'Mtoa huduma wa fedha kwa simu',
    'paybill_business': 'Jina la biashara / akaunti',
    'paybill_number': 'Namba ya PayBill / mfanyabiashara',
    'paybill_reference': 'Namba ya kumbukumbu ya akaunti (si lazima)',
    'paybill_label': 'Jina la kuonyesha (si lazima)',
    'save_paybill': 'Wasilisha taarifa za PayBill',
    'paybill_pending': 'Inasubiri uthibitisho wa mtoa huduma',
    'paybill_verified': 'Imethibitishwa',
    'paybill_rejected': 'Imekataliwa',
    'paybill_suspended': 'Imesimamishwa',
    'no_paybill': 'Bado hujaongeza PayBill',
    'paybill_notice': 'Taarifa zako za PayBill zitakaguliwa kabla hazijatumika kupokea ada za mashindano. Usiweke siri za API hapa.',
    'paybill_saved': 'Taarifa za PayBill zimewasilishwa kwa uthibitisho',
    'provider_vodacom': 'Vodacom M-Pesa',
    'provider_airtel': 'Airtel Money',
    'provider_mixx': 'Mixx by Yas',
    'provider_halo': 'HaloPesa',
    'provider_other': 'Mtoa huduma mwingine',
  },
  'fr': {
    'wallet': 'Portefeuille',
    'admin_wallet': 'Portefeuille de l’administrateur',
    'owner_wallet': 'Portefeuille du propriétaire',
    'available_balance': 'Solde disponible',
    'pending_balance': 'Solde en attente',
    'total_earnings': 'Gains totaux',
    'transaction_history': 'Historique des transactions',
    'withdraw': 'Retirer',
    'withdrawal_request': 'Demande de retrait',
    'payout_method': 'Mode de versement',
    'payout_account': 'Compte de versement',
    'request_withdrawal': 'Demander un retrait',
    'withdrawal_status': 'Statut du retrait',
    'commission': 'Commission de la plateforme',
    'commission_rate': 'Taux de commission',
    'prize_distribution': 'Répartition des prix',
    'distribute_prizes': 'Distribuer les prix',
    'winner': 'Gagnant',
    'placement': 'Position',
    'prize_amount': 'Montant du prix',
    'manual_distribution': 'Répartition manuelle',
    'automatic_distribution': 'Répartition automatique',
    'approve_payout': 'Approuver le versement',
    'payment_pending': 'Paiement en attente de confirmation',
    'payment_confirmed': 'Paiement confirmé',
    'insufficient_balance': 'Solde disponible insuffisant',
    'no_transactions': 'Aucune transaction pour le moment',
    'save_changes': 'Enregistrer les modifications',
    'cancel': 'Annuler',
    'wallet_dashboard': 'Tableau du portefeuille',
    'currency_tzs': 'Shillings tanzaniens (TZS)',
    'no_wallet_yet': 'Aucune activité du portefeuille pour le moment',
    'wallet_load_error': 'Impossible de charger le portefeuille',
    'wallet_refresh': 'Actualiser',
    'gross_credits': 'Total des crédits',
    'gross_debits': 'Total des débits',
    'ledger_credit': 'Crédit',
    'ledger_debit': 'Débit',
    'wallet_security_note': 'Seuls les fonds confirmés sont affichés. Les retraits nécessitent l’approbation du propriétaire.',
    'open_wallet': 'Ouvrir le portefeuille',
    'created_at_label': 'Date',
    'configure_commission': 'Configurer la commission',
    'commission_not_set': 'Le taux de commission n’est pas encore défini',
    'save_commission': 'Enregistrer le taux de commission',
    'commission_updated': 'Taux de commission enregistré',
    'owner_commission_title': 'Paramètres de commission du propriétaire',
    'commission_percent': 'Pourcentage de commission',
    'paybill_accounts': 'Mes comptes PayBill',
    'add_paybill': 'Ajouter un PayBill',
    'paybill_provider': 'Fournisseur de paiement mobile',
    'paybill_business': 'Nom de l’entreprise / du compte',
    'paybill_number': 'Numéro PayBill / marchand',
    'paybill_reference': 'Référence du compte (facultatif)',
    'paybill_label': 'Nom d’affichage (facultatif)',
    'save_paybill': 'Soumettre les informations PayBill',
    'paybill_pending': 'En attente de vérification du fournisseur',
    'paybill_verified': 'Vérifié',
    'paybill_rejected': 'Rejeté',
    'paybill_suspended': 'Suspendu',
    'no_paybill': 'Aucun compte PayBill ajouté',
    'paybill_notice': 'Vos informations PayBill seront vérifiées avant de recevoir les frais du tournoi. Ne saisissez pas de secrets API ici.',
    'paybill_saved': 'Informations PayBill envoyées pour vérification',
    'provider_vodacom': 'Vodacom M-Pesa',
    'provider_airtel': 'Airtel Money',
    'provider_mixx': 'Mixx by Yas',
    'provider_halo': 'HaloPesa',
    'provider_other': 'Autre fournisseur',
  },
  'ar': {
    'wallet': 'المحفظة',
    'admin_wallet': 'محفظة المشرف',
    'owner_wallet': 'محفظة المالك',
    'available_balance': 'الرصيد المتاح',
    'pending_balance': 'الرصيد المعلّق',
    'total_earnings': 'إجمالي الأرباح',
    'transaction_history': 'سجل المعاملات',
    'withdraw': 'سحب',
    'withdrawal_request': 'طلب سحب',
    'payout_method': 'طريقة استلام الأموال',
    'payout_account': 'حساب استلام الأموال',
    'request_withdrawal': 'طلب سحب الأموال',
    'withdrawal_status': 'حالة السحب',
    'commission': 'عمولة المنصة',
    'commission_rate': 'نسبة العمولة',
    'prize_distribution': 'توزيع الجوائز',
    'distribute_prizes': 'توزيع الجوائز',
    'winner': 'الفائز',
    'placement': 'المركز',
    'prize_amount': 'قيمة الجائزة',
    'manual_distribution': 'توزيع يدوي',
    'automatic_distribution': 'توزيع تلقائي',
    'approve_payout': 'الموافقة على الدفع',
    'payment_pending': 'الدفع بانتظار التأكيد',
    'payment_confirmed': 'تم تأكيد الدفع',
    'insufficient_balance': 'الرصيد المتاح غير كافٍ',
    'no_transactions': 'لا توجد معاملات بعد',
    'save_changes': 'حفظ التغييرات',
    'cancel': 'إلغاء',
    'wallet_dashboard': 'لوحة المحفظة',
    'currency_tzs': 'شلن تنزاني (TZS)',
    'no_wallet_yet': 'لا توجد معاملات في المحفظة بعد',
    'wallet_load_error': 'تعذر تحميل المحفظة',
    'wallet_refresh': 'تحديث',
    'gross_credits': 'إجمالي الإيداعات',
    'gross_debits': 'إجمالي السحوبات',
    'ledger_credit': 'إيداع',
    'ledger_debit': 'سحب',
    'wallet_security_note': 'تظهر الأموال المؤكدة فقط. تتطلب عمليات السحب موافقة المالك.',
    'open_wallet': 'فتح المحفظة',
    'created_at_label': 'التاريخ',
    'configure_commission': 'إعداد العمولة',
    'commission_not_set': 'لم يتم تحديد نسبة العمولة بعد',
    'save_commission': 'حفظ نسبة العمولة',
    'commission_updated': 'تم حفظ نسبة العمولة',
    'owner_commission_title': 'إعدادات عمولة المالك',
    'commission_percent': 'نسبة العمولة',
    'paybill_accounts': 'حسابات PayBill الخاصة بي',
    'add_paybill': 'إضافة PayBill',
    'paybill_provider': 'مزود الدفع عبر الهاتف',
    'paybill_business': 'اسم النشاط التجاري / الحساب',
    'paybill_number': 'رقم PayBill / التاجر',
    'paybill_reference': 'مرجع الحساب (اختياري)',
    'paybill_label': 'اسم العرض (اختياري)',
    'save_paybill': 'إرسال بيانات PayBill',
    'paybill_pending': 'بانتظار تحقق مزود الخدمة',
    'paybill_verified': 'تم التحقق',
    'paybill_rejected': 'مرفوض',
    'paybill_suspended': 'موقوف',
    'no_paybill': 'لم تتم إضافة حساب PayBill بعد',
    'paybill_notice': 'سيتم التحقق من بيانات PayBill قبل استخدامها لاستلام رسوم البطولات. لا تدخل أسرار API هنا.',
    'paybill_saved': 'تم إرسال بيانات PayBill للتحقق',
    'provider_vodacom': 'Vodacom M-Pesa',
    'provider_airtel': 'Airtel Money',
    'provider_mixx': 'Mixx by Yas',
    'provider_halo': 'HaloPesa',
    'provider_other': 'مزود آخر',
  },
};

const Map<String, Map<String, String>> _tournamentAccessTranslations = {
  'en': {
    'Ingia kwenye akaunti ili kujiandikisha.': 'Sign in to join.',
    'Mashindano haya hayapokei washiriki kwa sasa.': 'This tournament is not accepting players right now.',
    'Ombi lako limekataliwa na Admin wa match hii.': 'Your request was rejected by this match Admin.',
    'Unasubiri Admin athibitishe ushiriki wako.': 'Waiting for the match Admin to approve your participation.',
    'Usajili umeshindikana': 'Registration failed',
    'Imeshindikana kuthibitisha ruhusa': 'Could not verify access',
    'Hitilafu ya usajili': 'Registration error',
    'Admin tayari amekuruhusu. Bonyeza Jiunge.': 'The Admin has approved you. Tap Join.',
    'UNASUBIRI UTHIBITISHO WA ADMIN': 'WAITING FOR ADMIN APPROVAL',
    'Match hii ina dau. Unasubiri Admin athibitishe ushiriki wako.': 'This match has a stake. Wait for the Admin to approve your participation.',
    'RUDI KWENYE MATCH': 'BACK TO MATCHES',
    'Weka Dau': 'Stake',
    'FREE • Hakuna dau': 'FREE • No stake',
    'JIUNGE': 'JOIN',
    'JIUNGE / TUMA OMBI TENA': 'JOIN / RESUBMIT REQUEST',
    'Weka Dau (TSh 0 = bure)': 'Set Stake (TSh 0 = free)',
    'Weka 0 kama mashindano ni bure.': 'Enter 0 if the tournament is free.',
  },
  'sw': {
    'Ingia kwenye akaunti ili kujiandikisha.': 'Ingia kwenye akaunti ili kujiandikisha.',
    'Mashindano haya hayapokei washiriki kwa sasa.': 'Mashindano haya hayapokei washiriki kwa sasa.',
    'Ombi lako limekataliwa na Admin wa match hii.': 'Ombi lako limekataliwa na Admin wa match hii.',
    'Unasubiri Admin athibitishe ushiriki wako.': 'Unasubiri Admin athibitishe ushiriki wako.',
    'Usajili umeshindikana': 'Usajili umeshindikana',
    'Imeshindikana kuthibitisha ruhusa': 'Imeshindikana kuthibitisha ruhusa',
    'Hitilafu ya usajili': 'Hitilafu ya usajili',
    'Admin tayari amekuruhusu. Bonyeza Jiunge.': 'Admin tayari amekuruhusu. Bonyeza Jiunge.',
    'UNASUBIRI UTHIBITISHO WA ADMIN': 'UNASUBIRI UTHIBITISHO WA ADMIN',
    'Match hii ina dau. Unasubiri Admin athibitishe ushiriki wako.': 'Match hii ina dau. Unasubiri Admin athibitishe ushiriki wako.',
    'RUDI KWENYE MATCH': 'RUDI KWENYE MATCH',
    'Weka Dau': 'Weka Dau',
    'FREE • Hakuna dau': 'BURE • Hakuna dau',
    'JIUNGE': 'JIUNGE',
    'JIUNGE / TUMA OMBI TENA': 'JIUNGE / TUMA OMBI TENA',
    'Weka Dau (TSh 0 = bure)': 'Weka Dau (TSh 0 = bure)',
    'Weka 0 kama mashindano ni bure.': 'Weka 0 kama mashindano ni bure.',
  },
  'fr': {
    'Ingia kwenye akaunti ili kujiandikisha.': 'Connectez-vous pour rejoindre.',
    'Mashindano haya hayapokei washiriki kwa sasa.': 'Ce tournoi n’accepte pas de joueurs actuellement.',
    'Ombi lako limekataliwa na Admin wa match hii.': 'Votre demande a été refusée par l’administrateur du match.',
    'Unasubiri Admin athibitishe ushiriki wako.': 'En attente de l’approbation de l’administrateur du match.',
    'Usajili umeshindikana': 'Échec de l’inscription',
    'Imeshindikana kuthibitisha ruhusa': 'Impossible de vérifier l’accès',
    'Hitilafu ya usajili': 'Erreur d’inscription',
    'Admin tayari amekuruhusu. Bonyeza Jiunge.': 'L’administrateur vous a approuvé. Appuyez sur Rejoindre.',
    'UNASUBIRI UTHIBITISHO WA ADMIN': 'EN ATTENTE DE L’APPROBATION',
    'Match hii ina dau. Unasubiri Admin athibitishe ushiriki wako.': 'Ce match comporte une mise. Attendez l’approbation de l’administrateur.',
    'RUDI KWENYE MATCH': 'RETOUR AUX MATCHS',
    'Weka Dau': 'Mise',
    'FREE • Hakuna dau': 'GRATUIT • Sans mise',
    'JIUNGE': 'REJOINDRE',
    'JIUNGE / TUMA OMBI TENA': 'REJOINDRE / RENVOYER LA DEMANDE',
    'Weka Dau (TSh 0 = bure)': 'Définir la mise (0 TSh = gratuit)',
    'Weka 0 kama mashindano ni bure.': 'Saisissez 0 si le tournoi est gratuit.',
  },
  'ar': {
    'Ingia kwenye akaunti ili kujiandikisha.': 'سجّل الدخول للانضمام.',
    'Mashindano haya hayapokei washiriki kwa sasa.': 'هذه البطولة لا تستقبل لاعبين حالياً.',
    'Ombi lako limekataliwa na Admin wa match hii.': 'رفض مشرف المباراة طلبك.',
    'Unasubiri Admin athibitishe ushiriki wako.': 'بانتظار موافقة مشرف المباراة على مشاركتك.',
    'Usajili umeshindikana': 'فشل التسجيل',
    'Imeshindikana kuthibitisha ruhusa': 'تعذر التحقق من صلاحية الدخول',
    'Hitilafu ya usajili': 'خطأ في التسجيل',
    'Admin tayari amekuruhusu. Bonyeza Jiunge.': 'وافق المشرف. اضغط انضمام.',
    'UNASUBIRI UTHIBITISHO WA ADMIN': 'بانتظار موافقة المشرف',
    'Match hii ina dau. Unasubiri Admin athibitishe ushiriki wako.': 'تتطلب هذه المباراة رهانا. انتظر موافقة المشرف على مشاركتك.',
    'RUDI KWENYE MATCH': 'العودة إلى المباريات',
    'Weka Dau': 'الرهان',
    'FREE • Hakuna dau': 'مجاناً • بدون رهان',
    'JIUNGE': 'انضم',
    'JIUNGE / TUMA OMBI TENA': 'انضم / أعد إرسال الطلب',
    'Weka Dau (TSh 0 = bure)': 'تحديد الرهان (0 شلن = مجاني)',
    'Weka 0 kama mashindano ni bure.': 'أدخل 0 إذا كانت البطولة مجانية.',
  },
};

const Map<String, Map<String, String>> _memberFinanceTranslations = {
  'en': {
    'TAARIFA ZA FEDHA • MEMBA': 'FINANCIAL INFORMATION • MEMBER',
    'TAARIFA ZA FEDHA': 'FINANCIAL INFORMATION',
    'TAARIFA ZA KUANGALIA PEKEE': 'VIEW-ONLY INFORMATION',
    'Ada ya kuingia': 'Entry fee',
    'Washiriki waliosajiliwa': 'Registered participants',
    'Makusanyo yanayotarajiwa (kadirio)': 'Expected collections (estimate)',
    'Jumla ya zawadi zilizotengwa': 'Total prizes allocated',
    'AKAUNTI YA MALIPO YA ADMIN': 'TOURNAMENT ADMIN PAYMENT ACCOUNT',
    'Admin bado hajaweka akaunti ya malipo.': 'The Admin has not added a payment account yet.',
    'Benki': 'Bank',
    'Malipo ya simu': 'Mobile money',
    'ZAWADI ZA MASHINDANO': 'TOURNAMENT PRIZES',
    'Hakuna zawadi zilizowekwa bado.': 'No prizes have been added yet.',
    'Mshindi': 'Winner',
    'Kiasi': 'Amount',
    'Hali': 'Status',
    'Inasubiri': 'Pending',
    'HISTORIA YA ZAWADI ZILIZOLIPWA': 'PAID PRIZE HISTORY',
    'Hakuna malipo ya zawadi yaliyorekodiwa bado.': 'No prize payments have been recorded yet.',
    'Njia': 'Method',
    'Rejea': 'Reference',
    'Huu ni ukurasa wa kuangalia tu. Memba hawezi kuongeza, kubadilisha, kufuta au kurekodi taarifa za fedha.': 'This page is view-only. Members cannot add, change, delete or record financial information.',
    'Taarifa hazijapatikana': 'Financial information is unavailable',
    'Taarifa hizi zinaonekana kwa memba aliyejiunga na mashindano haya pekee.': 'This information is only available to members registered in this tournament.',
  },
  'sw': {
    'TAARIFA ZA FEDHA • MEMBA': 'TAARIFA ZA FEDHA • MEMBA',
    'TAARIFA ZA FEDHA': 'TAARIFA ZA FEDHA',
    'TAARIFA ZA KUANGALIA PEKEE': 'TAARIFA ZA KUANGALIA PEKEE',
    'Ada ya kuingia': 'Ada ya kuingia',
    'Washiriki waliosajiliwa': 'Washiriki waliosajiliwa',
    'Makusanyo yanayotarajiwa (kadirio)': 'Makusanyo yanayotarajiwa (kadirio)',
    'Jumla ya zawadi zilizotengwa': 'Jumla ya zawadi zilizotengwa',
    'AKAUNTI YA MALIPO YA ADMIN': 'AKAUNTI YA MALIPO YA ADMIN',
    'Admin bado hajaweka akaunti ya malipo.': 'Admin bado hajaweka akaunti ya malipo.',
    'Benki': 'Benki',
    'Malipo ya simu': 'Malipo ya simu',
    'ZAWADI ZA MASHINDANO': 'ZAWADI ZA MASHINDANO',
    'Hakuna zawadi zilizowekwa bado.': 'Hakuna zawadi zilizowekwa bado.',
    'Mshindi': 'Mshindi',
    'Kiasi': 'Kiasi',
    'Hali': 'Hali',
    'Inasubiri': 'Inasubiri',
    'HISTORIA YA ZAWADI ZILIZOLIPWA': 'HISTORIA YA ZAWADI ZILIZOLIPWA',
    'Hakuna malipo ya zawadi yaliyorekodiwa bado.': 'Hakuna malipo ya zawadi yaliyorekodiwa bado.',
    'Njia': 'Njia',
    'Rejea': 'Rejea',
    'Huu ni ukurasa wa kuangalia tu. Memba hawezi kuongeza, kubadilisha, kufuta au kurekodi taarifa za fedha.': 'Huu ni ukurasa wa kuangalia tu. Memba hawezi kuongeza, kubadilisha, kufuta au kurekodi taarifa za fedha.',
    'Taarifa hazijapatikana': 'Taarifa hazijapatikana',
    'Taarifa hizi zinaonekana kwa memba aliyejiunga na mashindano haya pekee.': 'Taarifa hizi zinaonekana kwa memba aliyejiunga na mashindano haya pekee.',
  },
  'fr': {
    'TAARIFA ZA FEDHA • MEMBA': 'INFORMATIONS FINANCIÈRES • MEMBRE',
    'TAARIFA ZA FEDHA': 'INFORMATIONS FINANCIÈRES',
    'TAARIFA ZA KUANGALIA PEKEE': 'INFORMATIONS EN LECTURE SEULE',
    'Ada ya kuingia': 'Frais d’inscription',
    'Washiriki waliosajiliwa': 'Participants inscrits',
    'Makusanyo yanayotarajiwa (kadirio)': 'Recettes prévues (estimation)',
    'Jumla ya zawadi zilizotengwa': 'Total des prix attribués',
    'AKAUNTI YA MALIPO YA ADMIN': 'COMPTE DE PAIEMENT DE L’ADMIN',
    'Admin bado hajaweka akaunti ya malipo.': 'L’admin n’a pas encore ajouté de compte de paiement.',
    'Benki': 'Banque',
    'Malipo ya simu': 'Paiement mobile',
    'ZAWADI ZA MASHINDANO': 'PRIX DU TOURNOI',
    'Hakuna zawadi zilizowekwa bado.': 'Aucun prix n’a encore été ajouté.',
    'Mshindi': 'Gagnant',
    'Kiasi': 'Montant',
    'Hali': 'Statut',
    'Inasubiri': 'En attente',
    'HISTORIA YA ZAWADI ZILIZOLIPWA': 'HISTORIQUE DES PRIX PAYÉS',
    'Hakuna malipo ya zawadi yaliyorekodiwa bado.': 'Aucun paiement de prix n’a encore été enregistré.',
    'Njia': 'Méthode',
    'Rejea': 'Référence',
    'Huu ni ukurasa wa kuangalia tu. Memba hawezi kuongeza, kubadilisha, kufuta au kurekodi taarifa za fedha.': 'Cette page est en lecture seule. Les membres ne peuvent pas ajouter, modifier, supprimer ou enregistrer des informations financières.',
    'Taarifa hazijapatikana': 'Informations financières indisponibles',
    'Taarifa hizi zinaonekana kwa memba aliyejiunga na mashindano haya pekee.': 'Ces informations sont réservées aux membres inscrits à ce tournoi.',
  },
  'ar': {
    'TAARIFA ZA FEDHA • MEMBA': 'المعلومات المالية • الأعضاء',
    'TAARIFA ZA FEDHA': 'المعلومات المالية',
    'TAARIFA ZA KUANGALIA PEKEE': 'معلومات للعرض فقط',
    'Ada ya kuingia': 'رسوم الاشتراك',
    'Washiriki waliosajiliwa': 'المشاركون المسجلون',
    'Makusanyo yanayotarajiwa (kadirio)': 'الإيرادات المتوقعة (تقديري)',
    'Jumla ya zawadi zilizotengwa': 'إجمالي الجوائز المخصصة',
    'AKAUNTI YA MALIPO YA ADMIN': 'حساب دفع مشرف البطولة',
    'Admin bado hajaweka akaunti ya malipo.': 'لم يضف المشرف حساب دفع بعد.',
    'Benki': 'بنك',
    'Malipo ya simu': 'دفع عبر الهاتف',
    'ZAWADI ZA MASHINDANO': 'جوائز البطولة',
    'Hakuna zawadi zilizowekwa bado.': 'لم تتم إضافة جوائز بعد.',
    'Mshindi': 'الفائز',
    'Kiasi': 'المبلغ',
    'Hali': 'الحالة',
    'Inasubiri': 'قيد الانتظار',
    'HISTORIA YA ZAWADI ZILIZOLIPWA': 'سجل الجوائز المدفوعة',
    'Hakuna malipo ya zawadi yaliyorekodiwa bado.': 'لم يتم تسجيل مدفوعات الجوائز بعد.',
    'Njia': 'الطريقة',
    'Rejea': 'المرجع',
    'Huu ni ukurasa wa kuangalia tu. Memba hawezi kuongeza, kubadilisha, kufuta au kurekodi taarifa za fedha.': 'هذه الصفحة للعرض فقط. لا يمكن للأعضاء إضافة المعلومات المالية أو تعديلها أو حذفها أو تسجيلها.',
    'Taarifa hazijapatikana': 'المعلومات المالية غير متاحة',
    'Taarifa hizi zinaonekana kwa memba aliyejiunga na mashindano haya pekee.': 'هذه المعلومات متاحة فقط للأعضاء المسجلين في هذه البطولة.',
  },
};


final Map<String, Map<String, String>> _voiceChatTranslations = {
  'en': {
    'VOICE CHAT': 'VOICE CHAT',
    'Jiunge na mazungumzo ya sauti': 'Join voice chat',
    'Unaunganisha...': 'Connecting...',
    'Ondoka kwenye sauti': 'Leave voice chat',
    'Washa kipaza sauti': 'Unmute microphone',
    'Zima kipaza sauti': 'Mute microphone',
    'Bonyeza na ushikilie kuzungumza': 'Press and hold to talk',
    'Achia ili kunyamazisha': 'Release to mute',
    'Wachezaji mtandaoni': 'Players online',
    'Hakuna mchezaji mwingine bado': 'No other players yet',
    'Ruhusu matumizi ya kipaza sauti': 'Allow microphone access',
    'Huduma ya sauti haijawekwa bado. Admin anahitaji kuweka LiveKit URL, API Key na API Secret kwenye Supabase Secrets.': 'Voice service is not configured yet. The admin must add the LiveKit URL, API Key and API Secret to Supabase Secrets.',
    'Imeshindikana kuunganisha sauti': 'Could not connect to voice chat',
    'Sauti imekatika': 'Voice chat disconnected',
    'Tayari uko kwenye voice chat': 'You are already in voice chat',
    'Sauti ya timu': 'Team voice',
    'Sauti ya chumba': 'Room voice',
    'Sauti ya kikundi': 'Group only',
    'Watumiaji wote': 'All app users',
  },
  'sw': {
    'VOICE CHAT': 'MAZUNGUMZO YA SAUTI',
    'Jiunge na mazungumzo ya sauti': 'Jiunge na mazungumzo ya sauti',
    'Unaunganisha...': 'Inaunganisha...',
    'Ondoka kwenye sauti': 'Ondoka kwenye mazungumzo ya sauti',
    'Washa kipaza sauti': 'Washa kipaza sauti',
    'Zima kipaza sauti': 'Zima kipaza sauti',
    'Bonyeza na ushikilie kuzungumza': 'Bonyeza na ushikilie kuzungumza',
    'Achia ili kunyamazisha': 'Achia ili kunyamazisha',
    'Wachezaji mtandaoni': 'Wachezaji walio mtandaoni',
    'Hakuna mchezaji mwingine bado': 'Bado hakuna mchezaji mwingine',
    'Ruhusu matumizi ya kipaza sauti': 'Ruhusu matumizi ya kipaza sauti',
    'Huduma ya sauti haijawekwa bado. Admin anahitaji kuweka LiveKit URL, API Key na API Secret kwenye Supabase Secrets.': 'Huduma ya sauti haijawekwa bado. Admin anahitaji kuweka LiveKit URL, API Key na API Secret kwenye Supabase Secrets.',
    'Imeshindikana kuunganisha sauti': 'Imeshindikana kuunganisha sauti',
    'Sauti imekatika': 'Sauti imekatika',
    'Tayari uko kwenye voice chat': 'Tayari uko kwenye mazungumzo ya sauti',
    'Sauti ya timu': 'Sauti ya timu',
    'Sauti ya chumba': 'Sauti ya chumba',
    'Sauti ya kikundi': 'Kikundi pekee',
    'Watumiaji wote': 'Watumiaji wote wa programu',
  },
  'fr': {
    'VOICE CHAT': 'DISCUSSION VOCALE',
    'Jiunge na mazungumzo ya sauti': 'Rejoindre le chat vocal',
    'Unaunganisha...': 'Connexion...',
    'Ondoka kwenye sauti': 'Quitter le chat vocal',
    'Washa kipaza sauti': 'Activer le microphone',
    'Zima kipaza sauti': 'Couper le microphone',
    'Bonyeza na ushikilie kuzungumza': 'Maintenez pour parler',
    'Achia ili kunyamazisha': 'Relâchez pour couper le micro',
    'Wachezaji mtandaoni': 'Joueurs en ligne',
    'Hakuna mchezaji mwingine bado': 'Aucun autre joueur pour le moment',
    'Ruhusu matumizi ya kipaza sauti': 'Autoriser l’accès au microphone',
    'Huduma ya sauti haijawekwa bado. Admin anahitaji kuweka LiveKit URL, API Key na API Secret kwenye Supabase Secrets.': 'Le service vocal n’est pas encore configuré. L’administrateur doit ajouter LiveKit URL, API Key et API Secret dans Supabase Secrets.',
    'Imeshindikana kuunganisha sauti': 'Impossible de rejoindre le chat vocal',
    'Sauti imekatika': 'Chat vocal déconnecté',
    'Tayari uko kwenye voice chat': 'Vous êtes déjà dans le chat vocal',
    'Sauti ya timu': 'Voix de l’équipe',
    'Sauti ya chumba': 'Voix du salon',
    'Sauti ya kikundi': 'Groupe uniquement',
    'Watumiaji wote': 'Tous les utilisateurs de l’application',
  },
  'ar': {
    'VOICE CHAT': 'محادثة صوتية',
    'Jiunge na mazungumzo ya sauti': 'انضم إلى المحادثة الصوتية',
    'Unaunganisha...': 'جارٍ الاتصال...',
    'Ondoka kwenye sauti': 'مغادرة المحادثة الصوتية',
    'Washa kipaza sauti': 'تشغيل الميكروفون',
    'Zima kipaza sauti': 'كتم الميكروفون',
    'Bonyeza na ushikilie kuzungumza': 'اضغط مطولاً للتحدث',
    'Achia ili kunyamazisha': 'اترك الزر لكتم الصوت',
    'Wachezaji mtandaoni': 'اللاعبون المتصلون',
    'Hakuna mchezaji mwingine bado': 'لا يوجد لاعبون آخرون بعد',
    'Ruhusu matumizi ya kipaza sauti': 'السماح باستخدام الميكروفون',
    'Huduma ya sauti haijawekwa bado. Admin anahitaji kuweka LiveKit URL, API Key na API Secret kwenye Supabase Secrets.': 'لم يتم إعداد خدمة الصوت بعد. يجب على المسؤول إضافة LiveKit URL وAPI Key وAPI Secret إلى أسرار Supabase.',
    'Imeshindikana kuunganisha sauti': 'تعذر الاتصال بالمحادثة الصوتية',
    'Sauti imekatika': 'انقطع الاتصال الصوتي',
    'Tayari uko kwenye voice chat': 'أنت بالفعل في المحادثة الصوتية',
    'Sauti ya timu': 'صوت الفريق',
    'Sauti ya chumba': 'صوت الغرفة',
    'Sauti ya kikundi': 'المجموعة فقط',
    'Watumiaji wote': 'جميع مستخدمي التطبيق',
  },
};


const Map<String, Map<String, String>> _gameResourceTranslations = {
  'en': {
    'Play game':'Play game',
    'Open game / sign in':'Open game / sign in',
    'Account help / recovery':'Account help / recovery',
    'Login to game':'Login to game',
    'This game has no verified web login page. Open the installed official game and sign in there. KICK will not redirect you to a download page.':'This game has no verified web login page. Open the installed official game and sign in there. KICK will not redirect you to a download page.',
    'Some games do not provide a separate web login. Open the official game and sign in there. KICK never asks for your game password.':'Some games do not provide a separate web login. Open the official game and sign in there. KICK never asks for your game password.',
    'Open the game. If sign-in is required, use the game company login screen.':'Open the game. If sign-in is required, use the game company login screen.',
    'If installed, the game opens. Otherwise its official Play Store page opens.':'If installed, the game opens. Otherwise its official page or store opens.',
    'GAME DOWNLOADS & LINKS':'GAME DOWNLOADS & LINKS','Official game links':'Official game links',
    'Open store':'Open store','Available':'Available','Page available':'Page available','This page is available and verified safe. Open it in your browser?':'This page is available and verified safe. Open it in your browser?','Open page':'Open page','Files shared by tournament Admin':'Files shared by tournament Admin',
    'Add game link':'Add game link','Upload game file':'Upload game file','Game':'Game',
    'Link title':'Link title','Paste game URL':'Paste game URL','Save link':'Save link',
    'Enter a valid https link.':'Enter a valid HTTPS link.',
    'This link is blocked or could not be verified.':'This link is blocked or could not be verified.',
    'Link verified safe.':'Link verified safe.','Link not yet scanned':'Link not yet scanned',
    'Choose game':'Choose game','Download':'Download','Delete resource?':'Delete resource?',
    'Remove this resource from this Match Room?':'Remove this resource from this Match Room?',
    'Only the tournament Admin can add or remove resources.':'Only the tournament Admin can add or remove resources.',
    'Use official store links. Only download files you trust.':'Use official store links. Only download files you trust.',
    'This file is too large. Maximum size is 200 MB.':'This file is too large. Maximum size is 200 MB.',
    'No shared game files yet.':'No shared game files yet.','Resource saved.':'Resource saved.',
    'Resource removed.':'Resource removed.','Enter a valid http or https link.':'Enter a valid http or https link.',
    'Could not load game resources.':'Could not load game resources.','Could not save resource:':'Could not save resource:',
    'Could not upload file:':'Could not upload file:','Could not open resource.':'Could not open resource.',
    'Could not delete resource:':'Could not delete resource:','Unsupported file type. Use APK, XAPK, OBB, ZIP, PDF or MP4.':'Unsupported file type. Use APK, XAPK, OBB, ZIP, PDF or MP4.',
    'Select a file to upload.':'Select a file to upload.','Cancel':'Cancel','Delete':'Delete','Continue':'Continue',
  },
  'sw': {
    'Play game':'Cheza mchezo',
    'Open game / sign in':'Fungua mchezo / Ingia',
    'Account help / recovery':'Msaada / Rejesha akaunti',
    'Login to game':'Ingia kwenye mchezo',
    'This game has no verified web login page. Open the installed official game and sign in there. KICK will not redirect you to a download page.':'Mchezo huu hauna ukurasa rasmi wa kuingia kupitia wavuti. Fungua mchezo rasmi uliosakinishwa uingie humo. KICK haitakuelekeza kwenye ukurasa wa kupakua.',
    'Some games do not provide a separate web login. Open the official game and sign in there. KICK never asks for your game password.':'Baadhi ya michezo haina ukurasa tofauti wa kuingia kupitia wavuti. Fungua mchezo rasmi na uingie humo. KICK haiombi nenosiri la mchezo wako.',
    'Open the game. If sign-in is required, use the game company login screen.':'Fungua mchezo. Ikiwa unatakiwa kuingia, tumia ukurasa rasmi wa kuingia wa kampuni ya mchezo.',
    'If installed, the game opens. Otherwise its official page or store opens.':'Kama mchezo umewekwa, utafunguka. Vinginevyo ukurasa wake rasmi wa Play Store utafunguka.',
    'GAME DOWNLOADS & LINKS':'VIUNGO NA LINK ZA MICHEZO','Official game links':'Link rasmi za michezo',
    'Open store':'Fungua duka','Available':'Inapatikana','Page available':'Ukurasa unapatikana','This page is available and verified safe. Open it in your browser?':'Ukurasa huu unapatikana na umethibitishwa kuwa salama. Uufungue kwenye browser?','Open page':'Fungua ukurasa','Files shared by tournament Admin':'Mafaili yaliyowekwa na Admin wa mashindano',
    'Add game link':'Ongeza link ya mchezo','Upload game file':'Pakia faili la mchezo','Game':'Mchezo',
    'Link title':'Jina la link','Paste game URL':'Bandika link ya mchezo','Save link':'Hifadhi link',
    'Enter a valid https link.':'Weka link sahihi ya HTTPS.',
    'This link is blocked or could not be verified.':'Link hii imezuiwa au haikuweza kuthibitishwa.',
    'Link verified safe.':'Link imethibitishwa kuwa salama.','Link not yet scanned':'Link bado haijakaguliwa',
    'Choose game':'Chagua mchezo','Download':'Pakua','Delete resource?':'Ondoa rasilimali?',
    'Remove this resource from this Match Room?':'Unataka kuondoa rasilimali hii kwenye Match Room?',
    'Only the tournament Admin can add or remove resources.':'Admin wa mashindano pekee ndiye anayeweza kuongeza au kuondoa rasilimali.',
    'Use official store links. Only download files you trust.':'Tumia link rasmi za maduka. Pakua mafaili unayoyaamini pekee.',
    'This file is too large. Maximum size is 200 MB.':'Faili ni kubwa mno. Ukubwa wa juu ni MB 200.',
    'No shared game files yet.':'Bado hakuna mafaili ya mchezo yaliyowekwa.','Resource saved.':'Rasilimali imehifadhiwa.',
    'Resource removed.':'Rasilimali imeondolewa.','Enter a valid http or https link.':'Weka link sahihi ya http au https.',
    'Could not load game resources.':'Imeshindikana kupakia rasilimali za michezo.','Could not save resource:':'Imeshindikana kuhifadhi rasilimali:',
    'Could not upload file:':'Imeshindikana kupakia faili:','Could not open resource.':'Imeshindikana kufungua rasilimali.',
    'Could not delete resource:':'Imeshindikana kufuta rasilimali:','Unsupported file type. Use APK, XAPK, OBB, ZIP, PDF or MP4.':'Aina ya faili hairuhusiwi. Tumia APK, XAPK, OBB, ZIP, PDF au MP4.',
    'Select a file to upload.':'Chagua faili la kupakia.','Cancel':'Ghairi','Delete':'Futa','Continue':'Endelea',
  },
  'fr': {
    'Play game':'Jouer',
    'Open game / sign in':'Ouvrir le jeu / Se connecter',
    'Account help / recovery':'Aide / Récupération du compte',
    'Login to game':'Se connecter au jeu',
    'This game has no verified web login page. Open the installed official game and sign in there. KICK will not redirect you to a download page.':'Ce jeu ne possède pas de page de connexion Web vérifiée. Ouvrez le jeu officiel installé pour vous connecter. KICK ne vous redirigera pas vers une page de téléchargement.',
    'Some games do not provide a separate web login. Open the official game and sign in there. KICK never asks for your game password.':'Certains jeux ne proposent pas de connexion Web séparée. Ouvrez le jeu officiel et connectez-vous dedans. KICK ne demande jamais votre mot de passe de jeu.',
    'Open the game. If sign-in is required, use the game company login screen.':'Ouvrez le jeu. Si une connexion est requise, utilisez l’écran officiel de connexion du jeu.',
    'If installed, the game opens. Otherwise its official page or store opens.':'Si le jeu est installé, il s’ouvre. Sinon, sa page officielle Play Store s’ouvre.',
    'GAME DOWNLOADS & LINKS':'TÉLÉCHARGEMENTS ET LIENS DE JEUX','Official game links':'Liens officiels des jeux',
    'Open store':'Ouvrir la boutique','Available':'Disponible','Page available':'Page disponible','This page is available and verified safe. Open it in your browser?':'Cette page est disponible et vérifiée comme sûre. Voulez-vous l’ouvrir dans votre navigateur ?','Open page':'Ouvrir la page','Files shared by tournament Admin':'Fichiers partagés par l’administrateur du tournoi',
    'Add game link':'Ajouter un lien de jeu','Upload game file':'Importer un fichier de jeu','Game':'Jeu',
    'Link title':'Titre du lien','Paste game URL':'Coller le lien du jeu','Save link':'Enregistrer le lien',
    'Enter a valid https link.':'Saisissez un lien HTTPS valide.',
    'This link is blocked or could not be verified.':'Ce lien est bloqué ou n’a pas pu être vérifié.',
    'Link verified safe.':'Lien vérifié comme sûr.','Link not yet scanned':'Lien pas encore vérifié',
    'Choose game':'Choisir un jeu','Download':'Télécharger','Delete resource?':'Supprimer la ressource ?',
    'Remove this resource from this Match Room?':'Retirer cette ressource de cette salle de match ?',
    'Only the tournament Admin can add or remove resources.':'Seul l’administrateur du tournoi peut ajouter ou retirer des ressources.',
    'Use official store links. Only download files you trust.':'Utilisez les liens officiels. Téléchargez uniquement les fichiers fiables.',
    'This file is too large. Maximum size is 200 MB.':'Ce fichier est trop volumineux. Taille maximale : 200 Mo.',
    'No shared game files yet.':'Aucun fichier de jeu partagé pour le moment.','Resource saved.':'Ressource enregistrée.',
    'Resource removed.':'Ressource supprimée.','Enter a valid http or https link.':'Saisissez un lien http ou https valide.',
    'Could not load game resources.':'Impossible de charger les ressources du jeu.','Could not save resource:':'Impossible d’enregistrer la ressource :',
    'Could not upload file:':'Impossible d’importer le fichier :','Could not open resource.':'Impossible d’ouvrir la ressource.',
    'Could not delete resource:':'Impossible de supprimer la ressource :','Unsupported file type. Use APK, XAPK, OBB, ZIP, PDF or MP4.':'Type non pris en charge. Utilisez APK, XAPK, OBB, ZIP, PDF ou MP4.',
    'Select a file to upload.':'Sélectionnez un fichier à importer.','Cancel':'Annuler','Delete':'Supprimer','Continue':'Continuer',
  },
  'ar': {
    'Play game':'العب اللعبة',
    'Open game / sign in':'افتح اللعبة / تسجيل الدخول',
    'Account help / recovery':'صفحة الحساب الرسمية',
    'Login to game':'تسجيل الدخول إلى اللعبة',
    'This game has no verified web login page. Open the installed official game and sign in there. KICK will not redirect you to a download page.':'لا توجد صفحة ويب موثقة لتسجيل الدخول لهذه اللعبة. افتح اللعبة الرسمية المثبتة وسجّل الدخول من داخلها. لن يوجّهك KICK إلى صفحة تنزيل.',
    'Some games do not provide a separate web login. Open the official game and sign in there. KICK never asks for your game password.':'بعض الألعاب لا توفر صفحة ويب منفصلة لتسجيل الدخول. افتح اللعبة الرسمية وسجّل الدخول من داخلها. لا يطلب KICK كلمة مرور لعبتك.',
    'Open the game. If sign-in is required, use the game company login screen.':'افتح اللعبة. إذا طُلب تسجيل الدخول، فاستخدم شاشة تسجيل الدخول الرسمية للشركة.',
    'If installed, the game opens. Otherwise its official page or store opens.':'إذا كانت اللعبة مثبتة فستُفتح، وإلا فستُفتح صفحتها الرسمية على Play Store.',
    'GAME DOWNLOADS & LINKS':'تنزيلات وروابط الألعاب','Official game links':'روابط الألعاب الرسمية',
    'Open store':'فتح المتجر','Available':'متاح','Page available':'الصفحة متاحة','This page is available and verified safe. Open it in your browser?':'هذه الصفحة متاحة وتم التحقق من سلامتها. هل تريد فتحها في المتصفح؟','Open page':'فتح الصفحة','Files shared by tournament Admin':'الملفات التي شاركها مشرف البطولة',
    'Add game link':'إضافة رابط لعبة','Upload game file':'رفع ملف لعبة','Game':'اللعبة',
    'Link title':'عنوان الرابط','Paste game URL':'ألصق رابط اللعبة','Save link':'حفظ الرابط',
    'Enter a valid https link.':'أدخل رابط HTTPS صالحًا.',
    'This link is blocked or could not be verified.':'تم حظر هذا الرابط أو تعذّر التحقق منه.',
    'Link verified safe.':'تم التحقق من سلامة الرابط.','Link not yet scanned':'لم يتم فحص الرابط بعد',
    'Choose game':'اختر لعبة','Download':'تنزيل','Delete resource?':'حذف المورد؟',
    'Remove this resource from this Match Room?':'هل تريد إزالة هذا المورد من غرفة المباراة؟',
    'Only the tournament Admin can add or remove resources.':'مشرف البطولة فقط يمكنه إضافة الموارد أو إزالتها.',
    'Use official store links. Only download files you trust.':'استخدم روابط المتاجر الرسمية. نزّل الملفات الموثوقة فقط.',
    'This file is too large. Maximum size is 200 MB.':'الملف كبير جدًا. الحد الأقصى 200 ميجابايت.',
    'No shared game files yet.':'لا توجد ملفات ألعاب مشتركة حتى الآن.','Resource saved.':'تم حفظ المورد.',
    'Resource removed.':'تمت إزالة المورد.','Enter a valid http or https link.':'أدخل رابط http أو https صالحًا.',
    'Could not load game resources.':'تعذر تحميل موارد اللعبة.','Could not save resource:':'تعذر حفظ المورد:',
    'Could not upload file:':'تعذر رفع الملف:','Could not open resource.':'تعذر فتح المورد.',
    'Could not delete resource:':'تعذر حذف المورد:','Unsupported file type. Use APK, XAPK, OBB, ZIP, PDF or MP4.':'نوع الملف غير مدعوم. استخدم APK أو XAPK أو OBB أو ZIP أو PDF أو MP4.',
    'Select a file to upload.':'اختر ملفًا لرفعه.','Cancel':'إلغاء','Delete':'حذف','Continue':'متابعة',
  },
};


const Map<String, Map<String, String>> _subscriptionUiTranslations = {
  'en': {
    'PLATFORM MONTHLY SUBSCRIPTION':'PLATFORM MONTHLY SUBSCRIPTION',
    'PLATFORM PAYMENT DETAILS':'PLATFORM PAYMENT DETAILS',
    'MONTHLY PLAN PRICES':'MONTHLY PLAN PRICES','Edit plan prices':'Edit plan prices','Starter monthly price (TZS)':'Starter monthly price (TZS)','Pro monthly price (TZS)':'Pro monthly price (TZS)','Business monthly price (TZS)':'Business monthly price (TZS)','New prices apply to future payment submissions only.':'New prices apply to future payment submissions only.','Save plan prices':'Save plan prices',
    'SUBSCRIPTION EXPIRY MONITOR':'SUBSCRIPTION EXPIRY MONITOR','Expiring within 7 days':'Expiring within 7 days','ADMIN ALERT: Some subscriptions need attention.':'ADMIN ALERT: Some subscriptions need attention.','Only Admin Mkuu can view these subscription monitoring alerts.':'Only Admin Mkuu can view these subscription monitoring alerts.','No subscription records found.':'No subscription records found.','days left':'days left','days ago':'days ago','Less than one day':'Less than one day',
    'Add payment method':'Add payment method','Edit payment method':'Edit payment method','Payment category':'Payment category','Mobile money networks':'Mobile money networks','Banks':'Banks','Bank name':'Bank name','Network name':'Network name','Account holder name':'Account holder name','Bank account number':'Bank account number','Payment number':'Payment number','Phone number (optional)':'Phone number (optional)','Phone number':'Phone number','Complete all required payment details.':'Complete all required payment details.','Delete payment method':'Delete payment method','Are you sure you want to delete this payment method?':'Are you sure you want to delete this payment method?','No payment methods added yet.':'No payment methods added yet.',
    'PayBill number':'PayBill number','Mobile payment number':'Mobile payment number','Account name':'Account name',
    'Active plan':'Active plan','Expires':'Expires',
    'No active subscription. Submit payment for monthly verification.':'No active subscription. Submit payment for monthly verification.',
    'Choose monthly plan':'Choose monthly plan',
    'Mobile money transaction reference':'Mobile money transaction reference',
    'Pay using the platform payment details provided by the owner, then enter the transaction code.':'Pay using the platform payment details provided by the owner, then enter the transaction code.',
    'Submit payment for verification':'Submit payment for verification','Submitting...':'Submitting...',
    'Enter a valid payment transaction reference.':'Enter a valid payment transaction reference.',
    'Payment submitted for admin verification.':'Payment submitted for admin verification.',
    'Could not submit payment':'Could not submit payment','Review failed':'Review failed',
    'PENDING SUBSCRIPTION PAYMENTS':'PENDING SUBSCRIPTION PAYMENTS',
    'No pending subscription payments.':'No pending subscription payments.',
    'Enter your verified access code.':'Enter your verified access code.',
    'Access code is invalid, expired, or already used.':'Access code is invalid, expired, or already used.',
    'PAYMENT BEFORE REGISTRATION':'PAYMENT BEFORE REGISTRATION',
    'Pay the monthly plan first. Send your transaction reference to the system administrator. After payment is verified, the administrator will give you a one-time access code.':'Pay the monthly plan first. Send your transaction reference to the system administrator. After payment is verified, the administrator will give you a one-time access code.',
    'Verified access code':'Verified access code',
    'Enter the one-time code the administrator gave you after verifying payment.':'Enter the one-time code the administrator gave you after verifying payment.',
    'GENERATE CUSTOMER ACCESS CODE':'GENERATE CUSTOMER ACCESS CODE',
    'Generate one-time code':'Generate one-time code',
    'Generating...':'Generating...',
    'Could not generate access code':'Could not generate access code',
    'Share this code only after confirming payment. It can be used once before expiry. The monthly subscription starts when the customer uses it to create a group.':'Share this code only after confirming payment. It can be used once before expiry. The monthly subscription starts when the customer uses it to create a group.',
    'Copy code':'Copy code',
    'Code copied.':'Code copied.',
    'per month':'per month',
    'Starter: TZS 10,000/month • Pro: TZS 25,000/month • Business: TZS 50,000/month':'Starter: TZS 10,000/month • Pro: TZS 25,000/month • Business: TZS 50,000/month',
    'PAYMENT HISTORY':'PAYMENT HISTORY','Approve':'Approve','Reject':'Reject',
    'An active monthly organizer subscription is required to create tournaments. Open Account to subscribe.':'An active monthly organizer subscription is required to create tournaments. Open Account to subscribe.',
    'CREATE MY GROUP':'CREATE MY GROUP','7-DAY FREE TRIAL: Create your group without an access code.':'7-DAY FREE TRIAL: Create your group without an access code.','ACTIVE SUBSCRIPTION: Create your group without an access code.':'ACTIVE SUBSCRIPTION: Create your group without an access code.','Verify code':'Verify code','Checking...':'Checking...','Access code verified.':'Access code verified.',
    'Group name must be at least 3 characters.':'Group name must be at least 3 characters.','Group created successfully. You are the Admin/Owner.':'Group created successfully. You are the Admin/Owner.','Could not create group:':'Could not create group:','Unexpected error:':'Unexpected error:','CREATE GROUP':'CREATE GROUP','Create Group — kuwa Admin':'Create Group — become Admin',
    "Organizer revenue limit":"Organizer revenue limit",
    "Plan":"Plan",
    "Verified entry-fee revenue":"Verified entry-fee revenue",
    "Income you reported":"Income you reported",
    "Participants who paid":"Participants who paid",
    "Monthly revenue limit":"Monthly revenue limit",
    "Remaining limit":"Remaining limit",
    "Unlimited":"Unlimited",
    "Revenue limit reached. Upgrade to Pro or Business to resume service.":"Revenue limit reached. Upgrade to Pro or Business to resume service.",
    "Enter income for every tournament with paid participants before continuing.":"Enter income for every tournament with paid participants before continuing.",
    "Every paid tournament must have an income report in TZS.":"Every paid tournament must have an income report in TZS.",
    'Could not start payment. Please try again.':"Could not start payment. Please try again.",
    'Payment failed: ':"Payment failed: ",
    'Income report must be a positive TZS amount.':"Income report must be a positive TZS amount.",
    'Could not verify the revenue limit. Please try again.':"Could not verify the revenue limit. Please try again.",
    'ACCOUNT HEALTH':'ACCOUNT HEALTH','Healthy / Active':'Healthy / Active','Expiring soon':'Expiring soon','Expired':'Expired','Inactive':'Inactive',
    'Tournament schedule':'Tournament schedule','Choose date':'Choose date','Choose start time':'Choose start time','Choose tournament date and start time.':'Choose tournament date and start time.','Tournament start time must be in the future.':'Tournament start time must be in the future.',
  },
  'sw': {
    'PLATFORM MONTHLY SUBSCRIPTION':'USAJILI WA MFUMO KWA MWEZI',
    'PLATFORM PAYMENT DETAILS':'TAARIFA ZA MALIPO YA MFUMO',
    'MONTHLY PLAN PRICES':'BEI ZA VIFURUSHI KWA MWEZI','Edit plan prices':'Badili bei za vifurushi','Starter monthly price (TZS)':'Bei ya Starter kwa mwezi (TZS)','Pro monthly price (TZS)':'Bei ya Pro kwa mwezi (TZS)','Business monthly price (TZS)':'Bei ya Business kwa mwezi (TZS)','New prices apply to future payment submissions only.':'Bei mpya zitatumika kwa maombi mapya ya malipo pekee.','Save plan prices':'Hifadhi bei za vifurushi',
    'SUBSCRIPTION EXPIRY MONITOR':'UFUATILIAJI WA MUDA WA VIFURUSHI','Expiring within 7 days':'Vifurushi vinavyoisha ndani ya siku 7','ADMIN ALERT: Some subscriptions need attention.':'TAARIFA KWA ADMIN MKUU: Kuna vifurushi vinavyohitaji uangalizi.','Only Admin Mkuu can view these subscription monitoring alerts.':'Ni Admin Mkuu pekee anayeona taarifa hizi za ufuatiliaji.','No subscription records found.':'Hakuna rekodi za vifurushi.','days left':'siku zimebaki','days ago':'siku zilizopita','Less than one day':'Chini ya siku moja',
    'Add payment method':'Ongeza njia ya malipo','Edit payment method':'Hariri njia ya malipo','Payment category':'Aina ya malipo','Mobile money networks':'Mitandao ya simu','Banks':'Benki','Bank name':'Jina la benki','Network name':'Jina la mtandao','Account holder name':'Jina la mwenye akaunti','Bank account number':'Namba ya akaunti ya benki','Payment number':'Namba ya malipo','Phone number (optional)':'Namba ya simu (si lazima)','Phone number':'Namba ya simu','Complete all required payment details.':'Jaza taarifa zote zinazohitajika.','Delete payment method':'Futa njia ya malipo','Are you sure you want to delete this payment method?':'Una uhakika unataka kufuta njia hii ya malipo?','No payment methods added yet.':'Bado hakuna njia ya malipo iliyowekwa.',
    'PayBill number':'Namba ya PayBill','Mobile payment number':'Namba ya simu ya malipo','Account name':'Jina la akaunti',
    'Active plan':'Kifurushi kinachotumika','Expires':'Kinaisha',
    'No active subscription. Submit payment for monthly verification.':'Huna usajili unaotumika. Wasilisha malipo ili yakaguliwe.',
    'Choose monthly plan':'Chagua kifurushi cha mwezi',
    'Mobile money transaction reference':'Namba ya muamala wa simu',
    'Pay using the platform payment details provided by the owner, then enter the transaction code.':'Lipa kwa kutumia taarifa za malipo utakazopewa na mmiliki wa mfumo, kisha weka kumbukumbu ya muamala.',
    'Submit payment for verification':'Wasilisha malipo yakaguliwe','Submitting...':'Inawasilisha...',
    'Enter a valid payment transaction reference.':'Weka kumbukumbu sahihi ya muamala.',
    'Payment submitted for admin verification.':'Malipo yamewasilishwa kwa Admin kwa uthibitisho.',
    'Could not submit payment':'Imeshindikana kuwasilisha malipo','Review failed':'Uhakiki umeshindikana',
    'PENDING SUBSCRIPTION PAYMENTS':'MALIPO YANAYOSUBIRI UTHIBITISHO',
    'No pending subscription payments.':'Hakuna malipo yanayosubiri.',
    'Enter your verified access code.':'Weka msimbo wako wa ufikiaji uliothibitishwa.',
    'Access code is invalid, expired, or already used.':'Msimbo si sahihi, muda wake umeisha, au umetumika.',
    'PAYMENT BEFORE REGISTRATION':'MALIPO KABLA YA USAJILI',
    'Pay the monthly plan first. Send your transaction reference to the system administrator. After payment is verified, the administrator will give you a one-time access code.':'Lipa kifurushi cha mwezi kwanza. Tuma kumbukumbu ya muamala kwa msimamizi wa mfumo. Baada ya malipo kuthibitishwa, msimamizi atakupa msimbo wa matumizi ya mara moja.',
    'Verified access code':'Msimbo wa ufikiaji uliothibitishwa',
    'Enter the one-time code the administrator gave you after verifying payment.':'Weka msimbo wa mara moja uliopewa na msimamizi baada ya kuthibitisha malipo.',
    'GENERATE CUSTOMER ACCESS CODE':'TENGENEZA MSIMBO WA MTEJA',
    'Generate one-time code':'Tengeneza msimbo wa mara moja',
    'Generating...':'Inatengeneza...',
    'Could not generate access code':'Imeshindikana kutengeneza msimbo',
    'Share this code only after confirming payment. It can be used once before expiry. The monthly subscription starts when the customer uses it to create a group.':'Mpe mteja msimbo huu baada tu ya kuthibitisha malipo. Una matumizi moja kabla ya muda wake kuisha. Usajili wa mwezi huanza mteja anapotumia msimbo huu kuunda group.',
    'Copy code':'Nakili msimbo',
    'Code copied.':'Msimbo umenakiliwa.',
    'per month':'kwa mwezi',
    'Starter: TZS 10,000/month • Pro: TZS 25,000/month • Business: TZS 50,000/month':'Starter: TZS 10,000/mwezi • Pro: TZS 25,000/mwezi • Business: TZS 50,000/mwezi',
    'PAYMENT HISTORY':'HISTORIA YA MALIPO','Approve':'Idhinisha','Reject':'Kataa',
    'An active monthly organizer subscription is required to create tournaments. Open Account to subscribe.':'Unahitaji usajili hai wa mwezi ili kuunda mashindano mapya. Fungua Akaunti ili kujisajili.',
    'CREATE MY GROUP':'UNDA GROUP YANGU','7-DAY FREE TRIAL: Create your group without an access code.':'SIKU 7 ZA MAJARIBIO: Unda group bila msimbo wa malipo.','ACTIVE SUBSCRIPTION: Create your group without an access code.':'USAJILI ULIO HAI: Unda group bila msimbo wa malipo.','Verify code':'Thibitisha msimbo','Checking...':'Inakagua...','Access code verified.':'Msimbo umethibitishwa.',
    'Group name must be at least 3 characters.':'Jina la group lazima liwe na herufi angalau 3.','Group created successfully. You are the Admin/Owner.':'Group limeundwa kikamilifu. Wewe ni Admin/Mmiliki.','Could not create group:':'Imeshindikana kuunda group:','Unexpected error:':'Hitilafu isiyotarajiwa:','CREATE GROUP':'UNDA GROUP','Create Group — kuwa Admin':'Unda Group — kuwa Admin',
    "Organizer revenue limit":"Kikomo cha mapato cha msimamizi",
    "Plan":"Kifurushi",
    "Verified entry-fee revenue":"Mapato ya ada yaliyothibitishwa",
    "Income you reported":"Mapato uliyoandika",
    "Participants who paid":"Washiriki waliolipa",
    "Monthly revenue limit":"Kikomo cha mapato kwa mwezi",
    "Remaining limit":"Kiasi kilichobaki",
    "Unlimited":"Hakuna kikomo",
    "Revenue limit reached. Upgrade to Pro or Business to resume service.":"Kikomo cha mapato kimefikiwa. Boresha kwenda Pro au Business ili huduma iendelee.",
    "Enter income for every tournament with paid participants before continuing.":"Andika mapato ya kila mashindano yenye washiriki waliolipa kabla ya kuendelea.",
    "Every paid tournament must have an income report in TZS.":"Lazima uandike mapato ya kila mashindano yenye washiriki waliolipa kwa TZS.",
    'Could not start payment. Please try again.':"Imeshindikana kuanzisha malipo. Jaribu tena.",
    'Payment failed: ':"Malipo yameshindwa: ",
    'Income report must be a positive TZS amount.':"Ripoti ya mapato lazima iwe kiasi chanya cha TZS.",
    'Could not verify the revenue limit. Please try again.':"Imeshindikana kukagua kikomo cha mapato. Jaribu tena.",
    'ACCOUNT HEALTH':'AFYA YA AKAUNTI','Healthy / Active':'Salama / Hai','Expiring soon':'Inakaribia kuisha','Expired':'Muda umeisha','Inactive':'Haijatumika',
    'Tournament schedule':'Ratiba ya mashindano','Choose date':'Chagua tarehe','Choose start time':'Chagua saa ya kuanza','Choose tournament date and start time.':'Chagua tarehe na saa ya kuanza mashindano.','Tournament start time must be in the future.':'Muda wa kuanza mashindano lazima uwe wa baadaye.',
  },
  'fr': {
    'PLATFORM MONTHLY SUBSCRIPTION':'ABONNEMENT MENSUEL À LA PLATEFORME',
    'PLATFORM PAYMENT DETAILS':'COORDONNÉES DE PAIEMENT',
    'MONTHLY PLAN PRICES':'TARIFS DES FORFAITS MENSUELS','Edit plan prices':'Modifier les tarifs','Starter monthly price (TZS)':'Tarif mensuel Starter (TZS)','Pro monthly price (TZS)':'Tarif mensuel Pro (TZS)','Business monthly price (TZS)':'Tarif mensuel Business (TZS)','New prices apply to future payment submissions only.':'Les nouveaux tarifs concernent uniquement les futures demandes de paiement.','Save plan prices':'Enregistrer les tarifs',
    'SUBSCRIPTION EXPIRY MONITOR':'SUIVI DES EXPIRATIONS D’ABONNEMENT','Expiring within 7 days':'Expirent dans les 7 jours','ADMIN ALERT: Some subscriptions need attention.':'ALERTE ADMIN : certains abonnements nécessitent une attention.','Only Admin Mkuu can view these subscription monitoring alerts.':'Seul Admin Mkuu peut voir ces alertes de suivi.','No subscription records found.':'Aucun abonnement trouvé.','days left':'jours restants','days ago':'jours auparavant','Less than one day':'Moins d’un jour',
    'Add payment method':'Ajouter un moyen de paiement','Edit payment method':'Modifier le moyen de paiement','Payment category':'Catégorie de paiement','Mobile money networks':'Réseaux mobiles','Banks':'Banques','Bank name':'Nom de la banque','Network name':'Nom du réseau','Account holder name':'Titulaire du compte','Bank account number':'Numéro de compte bancaire','Payment number':'Numéro de paiement','Phone number (optional)':'Téléphone (facultatif)','Phone number':'Téléphone','Complete all required payment details.':'Remplissez tous les champs obligatoires.','Delete payment method':'Supprimer le moyen de paiement','Are you sure you want to delete this payment method?':'Voulez-vous vraiment supprimer ce moyen de paiement ?','No payment methods added yet.':'Aucun moyen de paiement ajouté.',
    'PayBill number':'Numéro PayBill','Mobile payment number':'Numéro mobile de paiement','Account name':'Nom du compte',
    'Active plan':'Forfait actif','Expires':'Expire le',
    'No active subscription. Submit payment for monthly verification.':'Aucun abonnement actif. Envoyez le paiement pour vérification.',
    'Choose monthly plan':'Choisir un forfait mensuel',
    'Mobile money transaction reference':'Référence de transaction mobile',
    'Pay using the platform payment details provided by the owner, then enter the transaction code.':'Payez avec les coordonnées fournies par le propriétaire, puis saisissez la référence.',
    'Submit payment for verification':'Envoyer le paiement pour vérification','Submitting...':'Envoi...',
    'Enter a valid payment transaction reference.':'Saisissez une référence de transaction valide.',
    'Payment submitted for admin verification.':'Paiement envoyé à l’administrateur pour vérification.',
    'Could not submit payment':'Échec de l’envoi du paiement','Review failed':'Échec de la vérification',
    'PENDING SUBSCRIPTION PAYMENTS':'PAIEMENTS EN ATTENTE',
    'No pending subscription payments.':'Aucun paiement en attente.',
    'Enter your verified access code.':'Saisissez votre code d’accès vérifié.',
    'Access code is invalid, expired, or already used.':'Le code est invalide, expiré ou déjà utilisé.',
    'PAYMENT BEFORE REGISTRATION':'PAIEMENT AVANT INSCRIPTION',
    'Pay the monthly plan first. Send your transaction reference to the system administrator. After payment is verified, the administrator will give you a one-time access code.':'Payez d’abord le forfait mensuel. Envoyez la référence de transaction à l’administrateur. Après vérification du paiement, il vous donnera un code à usage unique.',
    'Verified access code':'Code d’accès vérifié',
    'Enter the one-time code the administrator gave you after verifying payment.':'Saisissez le code unique reçu après vérification du paiement.',
    'GENERATE CUSTOMER ACCESS CODE':'GÉNÉRER UN CODE CLIENT',
    'Generate one-time code':'Générer un code unique',
    'Generating...':'Génération...',
    'Could not generate access code':'Impossible de générer le code',
    'Share this code only after confirming payment. It can be used once before expiry. The monthly subscription starts when the customer uses it to create a group.':'Partagez ce code uniquement après confirmation du paiement. Il ne peut être utilisé qu’une seule fois avant son expiration. L’abonnement mensuel commence lorsque le client l’utilise pour créer un groupe.',
    'Copy code':'Copier le code',
    'Code copied.':'Code copié.',
    'per month':'par mois',
    'Starter: TZS 10,000/month • Pro: TZS 25,000/month • Business: TZS 50,000/month':'Starter : 10 000 TZS/mois • Pro : 25 000 TZS/mois • Business : 50 000 TZS/mois',
    'PAYMENT HISTORY':'HISTORIQUE DES PAIEMENTS','Approve':'Approuver','Reject':'Refuser',
    'An active monthly organizer subscription is required to create tournaments. Open Account to subscribe.':'Un abonnement mensuel actif est requis pour créer des tournois. Ouvrez Compte pour vous abonner.',
    'CREATE MY GROUP':'CRÉER MON GROUPE','7-DAY FREE TRIAL: Create your group without an access code.':'ESSAI GRATUIT DE 7 JOURS : créez votre groupe sans code d’accès.','ACTIVE SUBSCRIPTION: Create your group without an access code.':'ABONNEMENT ACTIF : créez votre groupe sans code d’accès.','Verify code':'Vérifier le code','Checking...':'Vérification...','Access code verified.':'Code vérifié.',
    'Group name must be at least 3 characters.':'Le nom du groupe doit contenir au moins 3 caractères.','Group created successfully. You are the Admin/Owner.':'Groupe créé. Vous êtes administrateur/propriétaire.','Could not create group:':'Impossible de créer le groupe :','Unexpected error:':'Erreur inattendue :','CREATE GROUP':'CRÉER UN GROUPE','Create Group — kuwa Admin':'Créer un groupe — devenir administrateur',
    "Organizer revenue limit":"Limite de revenus de l’organisateur",
    "Plan":"Forfait",
    "Verified entry-fee revenue":"Revenus vérifiés des frais d’inscription",
    "Income you reported":"Revenus déclarés",
    "Participants who paid":"Participants ayant payé",
    "Monthly revenue limit":"Limite mensuelle de revenus",
    "Remaining limit":"Limite restante",
    "Unlimited":"Illimité",
    "Revenue limit reached. Upgrade to Pro or Business to resume service.":"Limite atteinte. Passez à Pro ou Business pour rétablir le service.",
    "Enter income for every tournament with paid participants before continuing.":"Déclarez les revenus de chaque tournoi avec des participants payants avant de continuer.",
    "Every paid tournament must have an income report in TZS.":"Chaque tournoi payant doit avoir une déclaration de revenus en TZS.",
    'Could not start payment. Please try again.':"Impossible de démarrer le paiement. Réessayez.",
    'Payment failed: ':"Échec du paiement : ",
    'Income report must be a positive TZS amount.':"La déclaration de revenus doit être un montant TZS positif.",
    'Could not verify the revenue limit. Please try again.':"Impossible de vérifier la limite de revenus. Réessayez.",
    'ACCOUNT HEALTH':'ÉTAT DU COMPTE','Healthy / Active':'Sain / Actif','Expiring soon':'Expire bientôt','Expired':'Expiré','Inactive':'Inactif',
    'Tournament schedule':'Calendrier du tournoi','Choose date':'Choisir la date','Choose start time':'Choisir l’heure de début','Choose tournament date and start time.':'Choisissez la date et l’heure de début du tournoi.','Tournament start time must be in the future.':'L’heure de début du tournoi doit être dans le futur.',
  },
  'ar': {
    'PLATFORM MONTHLY SUBSCRIPTION':'الاشتراك الشهري في المنصة',
    'PLATFORM PAYMENT DETAILS':'بيانات الدفع للمنصة',
    'MONTHLY PLAN PRICES':'أسعار الباقات الشهرية','Edit plan prices':'تعديل أسعار الباقات','Starter monthly price (TZS)':'سعر Starter الشهري (TZS)','Pro monthly price (TZS)':'سعر Pro الشهري (TZS)','Business monthly price (TZS)':'سعر Business الشهري (TZS)','New prices apply to future payment submissions only.':'تُطبق الأسعار الجديدة على طلبات الدفع المستقبلية فقط.','Save plan prices':'حفظ أسعار الباقات',
    'SUBSCRIPTION EXPIRY MONITOR':'مراقبة انتهاء الاشتراكات','Expiring within 7 days':'تنتهي خلال 7 أيام','ADMIN ALERT: Some subscriptions need attention.':'تنبيه للمسؤول: بعض الاشتراكات تحتاج إلى متابعة.','Only Admin Mkuu can view these subscription monitoring alerts.':'يمكن للمسؤول الرئيسي فقط رؤية هذه التنبيهات.','No subscription records found.':'لا توجد اشتراكات.','days left':'أيام متبقية','days ago':'أيام مضت','Less than one day':'أقل من يوم',
    'Add payment method':'إضافة طريقة دفع','Edit payment method':'تعديل طريقة الدفع','Payment category':'فئة الدفع','Mobile money networks':'شبكات الدفع عبر الهاتف','Banks':'البنوك','Bank name':'اسم البنك','Network name':'اسم الشبكة','Account holder name':'اسم صاحب الحساب','Bank account number':'رقم الحساب البنكي','Payment number':'رقم الدفع','Phone number (optional)':'رقم الهاتف (اختياري)','Phone number':'رقم الهاتف','Complete all required payment details.':'أكمل جميع بيانات الدفع المطلوبة.','Delete payment method':'حذف طريقة الدفع','Are you sure you want to delete this payment method?':'هل أنت متأكد أنك تريد حذف طريقة الدفع هذه؟','No payment methods added yet.':'لم تتم إضافة طرق دفع بعد.',
    'PayBill number':'رقم PayBill','Mobile payment number':'رقم الهاتف للدفع','Account name':'اسم الحساب',
    'Active plan':'الباقة النشطة','Expires':'ينتهي في',
    'No active subscription. Submit payment for monthly verification.':'لا يوجد اشتراك نشط. أرسل الدفع للتحقق الشهري.',
    'Choose monthly plan':'اختر الباقة الشهرية',
    'Mobile money transaction reference':'مرجع معاملة الهاتف',
    'Pay using the platform payment details provided by the owner, then enter the transaction code.':'ادفع باستخدام تفاصيل الدفع التي يقدمها مالك المنصة، ثم أدخل رمز المعاملة.',
    'Submit payment for verification':'إرسال الدفع للتحقق','Submitting...':'جارٍ الإرسال...',
    'Enter a valid payment transaction reference.':'أدخل مرجع معاملة صحيحًا.',
    'Payment submitted for admin verification.':'تم إرسال الدفع للتحقق من المسؤول.',
    'Could not submit payment':'تعذر إرسال الدفع','Review failed':'فشلت المراجعة',
    'PENDING SUBSCRIPTION PAYMENTS':'مدفوعات الاشتراك المعلقة',
    'No pending subscription payments.':'لا توجد مدفوعات معلقة.',
    'Enter your verified access code.':'أدخل رمز الوصول الذي تم التحقق منه.',
    'Access code is invalid, expired, or already used.':'رمز الوصول غير صالح أو منتهي الصلاحية أو مستخدم بالفعل.',
    'PAYMENT BEFORE REGISTRATION':'الدفع قبل التسجيل',
    'Pay the monthly plan first. Send your transaction reference to the system administrator. After payment is verified, the administrator will give you a one-time access code.':'ادفع قيمة الباقة الشهرية أولاً. أرسل مرجع المعاملة إلى مسؤول النظام. بعد التحقق من الدفع، سيمنحك المسؤول رمز وصول لمرة واحدة.',
    'Verified access code':'رمز الوصول المؤكد',
    'Enter the one-time code the administrator gave you after verifying payment.':'أدخل الرمز لمرة واحدة الذي منحه لك المسؤول بعد التحقق من الدفع.',
    'GENERATE CUSTOMER ACCESS CODE':'إنشاء رمز وصول للعميل',
    'Generate one-time code':'إنشاء رمز لمرة واحدة',
    'Generating...':'جارٍ الإنشاء...',
    'Could not generate access code':'تعذر إنشاء رمز الوصول',
    'Share this code only after confirming payment. It can be used once before expiry. The monthly subscription starts when the customer uses it to create a group.':'شارك هذا الرمز فقط بعد تأكيد الدفع. يمكن استخدامه مرة واحدة قبل انتهاء صلاحيته. يبدأ الاشتراك الشهري عندما يستخدمه العميل لإنشاء مجموعة.',
    'Copy code':'نسخ الرمز',
    'Code copied.':'تم نسخ الرمز.',
    'per month':'شهريًا',
    'Starter: TZS 10,000/month • Pro: TZS 25,000/month • Business: TZS 50,000/month':'Starter: 10,000 TZS/شهر • Pro: 25,000 TZS/شهر • Business: 50,000 TZS/شهر',
    'PAYMENT HISTORY':'سجل المدفوعات','Approve':'موافقة','Reject':'رفض',
    'An active monthly organizer subscription is required to create tournaments. Open Account to subscribe.':'يلزم اشتراك شهري نشط لإنشاء البطولات. افتح الحساب للاشتراك.',
    'CREATE MY GROUP':'إنشاء مجموعتي','7-DAY FREE TRIAL: Create your group without an access code.':'تجربة مجانية لمدة 7 أيام: أنشئ مجموعتك دون رمز وصول.','ACTIVE SUBSCRIPTION: Create your group without an access code.':'اشتراك نشط: أنشئ مجموعتك دون رمز وصول.','Verify code':'تحقق من الرمز','Checking...':'جارٍ التحقق...','Access code verified.':'تم التحقق من الرمز.',
    'Group name must be at least 3 characters.':'يجب أن يتكون اسم المجموعة من 3 أحرف على الأقل.','Group created successfully. You are the Admin/Owner.':'تم إنشاء المجموعة. أنت المشرف والمالك.','Could not create group:':'تعذر إنشاء المجموعة:','Unexpected error:':'خطأ غير متوقع:','CREATE GROUP':'إنشاء مجموعة','Create Group — kuwa Admin':'إنشاء مجموعة — كن مشرفًا',
    "Organizer revenue limit":"حد إيرادات المنظم",
    "Plan":"الباقة",
    "Verified entry-fee revenue":"إيرادات رسوم الدخول المؤكدة",
    "Income you reported":"الإيرادات التي أبلغت عنها",
    "Participants who paid":"المشاركون الذين دفعوا",
    "Monthly revenue limit":"حد الإيرادات الشهري",
    "Remaining limit":"الحد المتبقي",
    "Unlimited":"غير محدود",
    "Revenue limit reached. Upgrade to Pro or Business to resume service.":"تم بلوغ حد الإيرادات. قم بالترقية إلى Pro أو Business لاستئناف الخدمة.",
    "Enter income for every tournament with paid participants before continuing.":"أدخل إيرادات كل بطولة تضم مشاركين دفعوا قبل المتابعة.",
    "Every paid tournament must have an income report in TZS.":"يجب تسجيل إيرادات كل بطولة مدفوعة بعملة TZS.",
    'Could not start payment. Please try again.':"تعذر بدء الدفع. حاول مرة أخرى.",
    'Payment failed: ':"فشل الدفع: ",
    'Income report must be a positive TZS amount.':"يجب أن يكون تقرير الإيرادات مبلغًا موجبًا بعملة TZS.",
    'Could not verify the revenue limit. Please try again.':"تعذر التحقق من حد الإيرادات. حاول مرة أخرى.",
    'ACCOUNT HEALTH':'حالة الحساب','Healthy / Active':'سليم / نشط','Expiring soon':'قارب على الانتهاء','Expired':'منتهي','Inactive':'غير نشط',
    'Tournament schedule':'جدول البطولة','Choose date':'اختر التاريخ','Choose start time':'اختر وقت البدء','Choose tournament date and start time.':'يرجى اختيار تاريخ ووقت بدء البطولة.','Tournament start time must be in the future.':'يجب أن يكون وقت بدء البطولة في المستقبل.',
  },
};

const Map<String, Map<String, String>> _notificationTranslations = {
  'en': {
    'Subscribe to updates':'Subscribe to updates',
    'Choose the updates you want to receive inside KICK OFF AND WINS.':'Choose the updates you want to receive inside KICK OFF AND WINS.',
    'New matches':'New matches','Featured matches':'Featured matches',
    'Match schedules and start times':'Match schedules and start times',
    'Match results':'Match results','Announcements':'Announcements',
    'Sign in to manage subscriptions.':'Sign in to manage subscriptions.',
    'Your notification preferences have been saved.':'Your notification preferences have been saved.',
    'Could not save your preference. Please try again.':'Could not save your preference. Please try again.',
    'Notifications':'Notifications','New notification':'New notification',
    'View':'View','No notifications yet.':'No notifications yet.',
    'Could not load notifications':'Could not load notifications',
    'Delete':'Delete',
    'Delete selected':'Delete selected',
    'Delete all':'Delete all',
    'Mark all as read':'Mark all as read',
    'Select notifications':'Select notifications',
    'Cancel':'Cancel',
    'Are you sure you want to delete this notification?':'Are you sure you want to delete this notification?',
    'Delete all notifications?':'Delete all notifications?',
    'This only removes notifications from your account.':'This only removes notifications from your account.',
    'No notifications selected.':'No notifications selected.',
    'Notification deleted.':'Notification deleted.',
    'Notifications deleted.':'Notifications deleted.',
    'Could not delete notifications. Please try again.':'Could not delete notifications. Please try again.',
    'All notifications marked as read.':'All notifications marked as read.',
  },
  'sw': {
    'Subscribe to updates':'Jisajili kupata taarifa',
    'Choose the updates you want to receive inside KICK OFF AND WINS.':'Chagua taarifa unazotaka kupokea ndani ya KICK OFF AND WINS.',
    'New matches':'Mechi mpya','Featured matches':'Mechi maalum',
    'Match schedules and start times':'Ratiba na muda wa kuanza mechi',
    'Match results':'Matokeo ya mechi','Announcements':'Matangazo',
    'Sign in to manage subscriptions.':'Ingia kwenye akaunti ili kusimamia usajili wa taarifa.',
    'Your notification preferences have been saved.':'Machaguo yako ya taarifa yamehifadhiwa.',
    'Could not save your preference. Please try again.':'Imeshindikana kuhifadhi chaguo lako. Jaribu tena.',
    'Notifications':'Taarifa','New notification':'Taarifa mpya',
    'View':'Tazama','No notifications yet.':'Bado hakuna taarifa.',
    'Could not load notifications':'Imeshindikana kupakia taarifa',
    'Delete':'Futa',
    'Delete selected':'Futa zilizochaguliwa',
    'Delete all':'Futa zote',
    'Mark all as read':'Weka zote kuwa zimesomwa',
    'Select notifications':'Chagua taarifa',
    'Cancel':'Ghairi',
    'Are you sure you want to delete this notification?':'Una uhakika unataka kufuta taarifa hii?',
    'Delete all notifications?':'Ufute taarifa zote?',
    'This only removes notifications from your account.':'Hii itafuta taarifa kwenye akaunti yako pekee.',
    'No notifications selected.':'Hujachagua taarifa.',
    'Notification deleted.':'Taarifa imefutwa.',
    'Notifications deleted.':'Taarifa zimefutwa.',
    'Could not delete notifications. Please try again.':'Imeshindikana kufuta taarifa. Jaribu tena.',
    'All notifications marked as read.':'Taarifa zote zimewekwa kuwa zimesomwa.',
  },
  'fr': {
    'Subscribe to updates':'S’abonner aux notifications',
    'Choose the updates you want to receive inside KICK OFF AND WINS.':'Choisissez les notifications à recevoir dans KICK OFF AND WINS.',
    'New matches':'Nouveaux matchs','Featured matches':'Matchs à la une',
    'Match schedules and start times':'Calendriers et heures de début',
    'Match results':'Résultats des matchs','Announcements':'Annonces',
    'Sign in to manage subscriptions.':'Connectez-vous pour gérer vos abonnements.',
    'Your notification preferences have been saved.':'Vos préférences ont été enregistrées.',
    'Could not save your preference. Please try again.':'Impossible d’enregistrer votre choix. Réessayez.',
    'Notifications':'Notifications','New notification':'Nouvelle notification',
    'View':'Voir','No notifications yet.':'Aucune notification pour le moment.',
    'Could not load notifications':'Impossible de charger les notifications',
    'Delete':'Supprimer',
    'Delete selected':'Supprimer la sélection',
    'Delete all':'Tout supprimer',
    'Mark all as read':'Tout marquer comme lu',
    'Select notifications':'Sélectionner les notifications',
    'Cancel':'Annuler',
    'Are you sure you want to delete this notification?':'Voulez-vous vraiment supprimer cette notification ?',
    'Delete all notifications?':'Supprimer toutes les notifications ?',
    'This only removes notifications from your account.':'Cela supprime uniquement les notifications de votre compte.',
    'No notifications selected.':'Aucune notification sélectionnée.',
    'Notification deleted.':'Notification supprimée.',
    'Notifications deleted.':'Notifications supprimées.',
    'Could not delete notifications. Please try again.':'Impossible de supprimer les notifications. Réessayez.',
    'All notifications marked as read.':'Toutes les notifications sont marquées comme lues.',
  },
  'ar': {
    'Subscribe to updates':'الاشتراك في التحديثات',
    'Choose the updates you want to receive inside KICK OFF AND WINS.':'اختر التحديثات التي تريد تلقيها داخل KICK OFF AND WINS.',
    'New matches':'مباريات جديدة','Featured matches':'مباريات مميزة',
    'Match schedules and start times':'جداول المباريات وأوقات البدء',
    'Match results':'نتائج المباريات','Announcements':'الإعلانات',
    'Sign in to manage subscriptions.':'سجّل الدخول لإدارة الاشتراكات.',
    'Your notification preferences have been saved.':'تم حفظ تفضيلات الإشعارات.',
    'Could not save your preference. Please try again.':'تعذر حفظ اختيارك. حاول مرة أخرى.',
    'Notifications':'الإشعارات','New notification':'إشعار جديد',
    'View':'عرض','No notifications yet.':'لا توجد إشعارات بعد.',
    'Could not load notifications':'تعذر تحميل الإشعارات',
    'Delete':'حذف',
    'Delete selected':'حذف المحدد',
    'Delete all':'حذف الكل',
    'Mark all as read':'تحديد الكل كمقروء',
    'Select notifications':'تحديد الإشعارات',
    'Cancel':'إلغاء',
    'Are you sure you want to delete this notification?':'هل تريد بالتأكيد حذف هذا الإشعار؟',
    'Delete all notifications?':'هل تريد حذف جميع الإشعارات؟',
    'This only removes notifications from your account.':'سيؤدي هذا إلى حذف الإشعارات من حسابك فقط.',
    'No notifications selected.':'لم يتم تحديد أي إشعارات.',
    'Notification deleted.':'تم حذف الإشعار.',
    'Notifications deleted.':'تم حذف الإشعارات.',
    'Could not delete notifications. Please try again.':'تعذر حذف الإشعارات. حاول مرة أخرى.',
    'All notifications marked as read.':'تم تحديد جميع الإشعارات كمقروءة.',
  },
};

const Map<String, Map<String, String>> _linkSecurityTranslations = {
  'en': {
    'This link is blocked or could not be verified.': 'This link is blocked or could not be verified.',
    'Imeshindikana kutuma ujumbe. Tafadhali jaribu tena.': 'Could not send the message. Please try again.',
    'Ukaguzi wa link unaendelea...': 'Checking link...',
  },
  'sw': {
    'This link is blocked or could not be verified.': 'Kiungo hiki kimezuiwa au hakijaweza kuthibitishwa.',
    'Imeshindikana kutuma ujumbe. Tafadhali jaribu tena.': 'Ujumbe haukutumwa. Tafadhali jaribu tena.',
    'Ukaguzi wa link unaendelea...': 'Kiungo kinakaguliwa...',
  },
  'fr': {
    'This link is blocked or could not be verified.': 'Ce lien est bloqué ou n’a pas pu être vérifié.',
    'Imeshindikana kutuma ujumbe. Tafadhali jaribu tena.': 'Impossible d’envoyer le message. Veuillez réessayer.',
    'Ukaguzi wa link unaendelea...': 'Vérification du lien...',
  },
  'ar': {
    'This link is blocked or could not be verified.': 'تم حظر هذا الرابط أو تعذّر التحقق منه.',
    'Imeshindikana kutuma ujumbe. Tafadhali jaribu tena.': 'تعذّر إرسال الرسالة. يُرجى المحاولة مرة أخرى.',
    'Ukaguzi wa link unaendelea...': 'جارٍ فحص الرابط...',
  },
};

const Map<String, Map<String, String>> _smashPointTranslations = {
  'en': {

    'SMASH POINT CHAMPIONSHIP': 'SMASH POINT CHAMPIONSHIP',
    'Timu ikifikia target points, inakuwa Match Point Eligible. Bingwa ni timu ya kwanza eligible kushinda Chicken Dinner.': 'When a team reaches the target points, it becomes Match Point Eligible. The champion is the first eligible team to win Chicken Dinner.',
    'Rekodi matokeo ya Smash Point': 'Record Smash Point results',
    'Mechi': 'Match',
    'Timu': 'Team',
    'Kills': 'Kills',
    'Nafasi ya mwisho (1 = mshindi)': 'Final placement (1 = winner)',
    'Chicken Dinner': 'Chicken Dinner',
    'Ghairi': 'Cancel',
    'Hifadhi': 'Save',
    'Weka Target Points na Kill Points sahihi.': 'Enter valid Target Points and Kill Points.',
    'Smash Point Mode imewashwa.': 'Smash Point Mode is enabled.',
    'Smash Point Mode imezimwa.': 'Smash Point Mode is disabled.',
    'HIFADHI SETTINGS': 'SAVE SETTINGS',
    'Washa Smash Point Mode': 'Enable Smash Point Mode',
    'BINGWA WA SMASH POINT': 'SMASH POINT CHAMPION',
    'LIVE SMASH RANKINGS': 'LIVE SMASH RANKINGS',
    'Ongeza timu kwenye group ili kuanza rankings.': 'Add teams to the group to start rankings.',
    'MATCH POINT ELIGIBLE': 'MATCH POINT ELIGIBLE',
    'Inahitaji ': 'Needs ',
    ' pointi kufika target': ' points to reach the target',
    'Matokeo yaliyorekodiwa: ': 'Recorded results: ',
    'Panga mechi kwanza kabla ya kurekodi matokeo.': 'Schedule matches before recording results.',
    'Panga mechi kwanza kabla ya kuongeza matokeo.': 'Schedule a match before adding results.',
    'Ongeza timu kwenye group kwanza kabla ya kurekodi matokeo.': 'Add teams to this group before recording results.',
    'Kagua mechi, timu, kills na placement.': 'Check the match, team, kills and placement.',
    'Matokeo yamehifadhiwa na rankings zimehesabiwa upya.': 'Results saved and rankings recalculated.',
    'Smash Point haijapakia. Hakikisha migration ya Smash Point imetekelezwa: ': 'Smash Point could not load. Ensure the Smash Point migration has been applied: ',
    'Imeshindikana kuhifadhi Smash Point settings: ': 'Could not save Smash Point settings: ',
    'Imeshindikana kuhifadhi matokeo: ': 'Could not save results: ',
    "Washa Smash Point Mode na hakikisha una ruhusa ya Admin.": "Enable Smash Point Mode and make sure you have Admin permission.",
    "Target Points": "Target Points",
    "Pointi kwa kill": "Points per kill",
    "Timu imethibitishwa kuwa bingwa": "The team is confirmed as champion",
    'Ni Admin aliyeandaa mechi hii pekee anayeruhusiwa kufuta matokeo.': 'Only the admin who created this match may delete its results.',
    'Ni Admin aliyeandaa mechi husika pekee anayeweza kuongeza matokeo.': 'Only the admin who created this match may add results.',
    'Huna mechi uliyoandaa ya kurekodi matokeo.': 'You have no matches created by you for recording results.',
    'Thibitisha kufuta': 'Confirm deletion',
    'Una uhakika unataka kufuta matokeo haya pekee?': 'Are you sure you want to delete only this result?',
    'Futa': 'Delete',
    'Matokeo yamefutwa.': 'The result has been deleted.',
    'Imeshindikana kufuta matokeo: ': 'Could not delete result: ',
    'Futa matokeo': 'Delete result',
  },
  'sw': {

    'SMASH POINT CHAMPIONSHIP': 'MASHINDANO YA SMASH POINT',
    'Timu ikifikia target points, inakuwa Match Point Eligible. Bingwa ni timu ya kwanza eligible kushinda Chicken Dinner.': 'Timu ikifikia pointi lengwa, inakuwa na sifa ya kushinda. Bingwa ni timu ya kwanza yenye sifa kushinda Chicken Dinner.',
    'Rekodi matokeo ya Smash Point': 'Rekodi matokeo ya Smash Point',
    'Mechi': 'Mechi', 'Timu': 'Timu', 'Kills': 'Kills',
    'Nafasi ya mwisho (1 = mshindi)': 'Nafasi ya mwisho (1 = mshindi)',
    'Chicken Dinner': 'Chicken Dinner', 'Ghairi': 'Ghairi', 'Hifadhi': 'Hifadhi',
    'Weka Target Points na Kill Points sahihi.': 'Weka pointi lengwa na pointi za kill zilizo sahihi.',
    'Smash Point Mode imewashwa.': 'Mfumo wa Smash Point umewashwa.',
    'Smash Point Mode imezimwa.': 'Mfumo wa Smash Point umezimwa.',
    'HIFADHI SETTINGS': 'HIFADHI MIPANGILIO',
    'Washa Smash Point Mode': 'Washa mfumo wa Smash Point',
    'BINGWA WA SMASH POINT': 'BINGWA WA SMASH POINT',
    'LIVE SMASH RANKINGS': 'MSIMAMO WA SMASH POINT',
    'Ongeza timu kwenye group ili kuanza rankings.': 'Ongeza timu kwenye kundi ili kuanza msimamo.',
    'MATCH POINT ELIGIBLE': 'INA SIFA YA KUSHINDA',
    'Inahitaji ': 'Inahitaji ', ' pointi kufika target': ' pointi kufikia lengo',
    'Matokeo yaliyorekodiwa: ': 'Matokeo yaliyorekodiwa: ',
    'Panga mechi kwanza kabla ya kurekodi matokeo.': 'Panga mechi kwanza kabla ya kurekodi matokeo.',
    'Panga mechi kwanza kabla ya kuongeza matokeo.': 'Panga mechi kwanza kabla ya kuongeza matokeo.',
    'Ongeza timu kwenye group kwanza kabla ya kurekodi matokeo.': 'Ongeza timu kwenye kundi kwanza kabla ya kurekodi matokeo.',
    'Kagua mechi, timu, kills na placement.': 'Kagua mechi, timu, kills na nafasi.',
    'Matokeo yamehifadhiwa na rankings zimehesabiwa upya.': 'Matokeo yamehifadhiwa na msimamo umehesabiwa upya.',
    'Smash Point haijapakia. Hakikisha migration ya Smash Point imetekelezwa: ': 'Smash Point haijapakia. Hakikisha migration imetekelezwa: ',
    'Imeshindikana kuhifadhi Smash Point settings: ': 'Imeshindikana kuhifadhi mipangilio ya Smash Point: ',
    'Imeshindikana kuhifadhi matokeo: ': 'Imeshindikana kuhifadhi matokeo: ',
    "Washa Smash Point Mode na hakikisha una ruhusa ya Admin.": "Washa mfumo wa Smash Point na hakikisha una ruhusa ya Admin.",
    "Target Points": "Pointi lengwa",
    "Pointi kwa kill": "Pointi kwa kill",
    "Timu imethibitishwa kuwa bingwa": "Timu imethibitishwa kuwa bingwa",
    'Ni Admin aliyeandaa mechi hii pekee anayeruhusiwa kufuta matokeo.': 'Admin aliyeandaa mechi hii pekee ndiye anayeruhusiwa kufuta matokeo.',
    'Ni Admin aliyeandaa mechi husika pekee anayeweza kuongeza matokeo.': 'Admin aliyeandaa mechi husika pekee ndiye anayeweza kuongeza matokeo.',
    'Huna mechi uliyoandaa ya kurekodi matokeo.': 'Huna mechi uliyoandaa ya kurekodi matokeo.',
    'Thibitisha kufuta': 'Thibitisha kufuta',
    'Una uhakika unataka kufuta matokeo haya pekee?': 'Una uhakika unataka kufuta matokeo haya pekee?',
    'Futa': 'Futa',
    'Matokeo yamefutwa.': 'Matokeo yamefutwa.',
    'Imeshindikana kufuta matokeo: ': 'Imeshindikana kufuta matokeo: ',
    'Futa matokeo': 'Futa matokeo',
  },
  'fr': {

    'SMASH POINT CHAMPIONSHIP': 'CHAMPIONNAT SMASH POINT',
    'Timu ikifikia target points, inakuwa Match Point Eligible. Bingwa ni timu ya kwanza eligible kushinda Chicken Dinner.': 'Lorsqu’une équipe atteint le seuil de points, elle devient éligible. Le champion est la première équipe éligible à remporter le Chicken Dinner.',
    'Rekodi matokeo ya Smash Point': 'Enregistrer les résultats Smash Point',
    'Mechi': 'Match', 'Timu': 'Équipe', 'Kills': 'Éliminations',
    'Nafasi ya mwisho (1 = mshindi)': 'Classement final (1 = gagnant)',
    'Chicken Dinner': 'Chicken Dinner', 'Ghairi': 'Annuler', 'Hifadhi': 'Enregistrer',
    'Weka Target Points na Kill Points sahihi.': 'Saisissez des points cibles et des points par élimination valides.',
    'Smash Point Mode imewashwa.': 'Le mode Smash Point est activé.',
    'Smash Point Mode imezimwa.': 'Le mode Smash Point est désactivé.',
    'HIFADHI SETTINGS': 'ENREGISTRER LES PARAMÈTRES',
    'Washa Smash Point Mode': 'Activer le mode Smash Point',
    'BINGWA WA SMASH POINT': 'CHAMPION SMASH POINT',
    'LIVE SMASH RANKINGS': 'CLASSEMENT SMASH EN DIRECT',
    'Ongeza timu kwenye group ili kuanza rankings.': 'Ajoutez des équipes au groupe pour commencer le classement.',
    'MATCH POINT ELIGIBLE': 'ÉQUIPE ÉLIGIBLE',
    'Inahitaji ': 'Il faut ', ' pointi kufika target': ' points pour atteindre le seuil',
    'Matokeo yaliyorekodiwa: ': 'Résultats enregistrés : ',
    'Panga mechi kwanza kabla ya kurekodi matokeo.': 'Planifiez un match avant d’enregistrer les résultats.',
    'Panga mechi kwanza kabla ya kuongeza matokeo.': 'Planifiez un match avant d’ajouter des résultats.',
    'Ongeza timu kwenye group kwanza kabla ya kurekodi matokeo.': 'Ajoutez d’abord des équipes au groupe.',
    'Kagua mechi, timu, kills na placement.': 'Vérifiez le match, l’équipe, les éliminations et le classement.',
    'Matokeo yamehifadhiwa na rankings zimehesabiwa upya.': 'Résultats enregistrés et classement recalculé.',
    'Smash Point haijapakia. Hakikisha migration ya Smash Point imetekelezwa: ': 'Impossible de charger Smash Point. Vérifiez que la migration a été appliquée : ',
    'Imeshindikana kuhifadhi Smash Point settings: ': 'Impossible d’enregistrer les paramètres Smash Point : ',
    'Imeshindikana kuhifadhi matokeo: ': 'Impossible d’enregistrer les résultats : ',
    "Washa Smash Point Mode na hakikisha una ruhusa ya Admin.": "Activez Smash Point et vérifiez vos droits administrateur.",
    "Target Points": "Points cibles",
    "Pointi kwa kill": "Points par élimination",
    "Timu imethibitishwa kuwa bingwa": "L’équipe est confirmée championne",
    'Ni Admin aliyeandaa mechi hii pekee anayeruhusiwa kufuta matokeo.': 'Seul l’administrateur ayant créé ce match peut supprimer ses résultats.',
    'Ni Admin aliyeandaa mechi husika pekee anayeweza kuongeza matokeo.': 'Seul l’administrateur ayant créé ce match peut ajouter des résultats.',
    'Huna mechi uliyoandaa ya kurekodi matokeo.': 'Vous n’avez créé aucun match pour enregistrer des résultats.',
    'Thibitisha kufuta': 'Confirmer la suppression',
    'Una uhakika unataka kufuta matokeo haya pekee?': 'Voulez-vous vraiment supprimer uniquement ce résultat ?',
    'Futa': 'Supprimer',
    'Matokeo yamefutwa.': 'Le résultat a été supprimé.',
    'Imeshindikana kufuta matokeo: ': 'Impossible de supprimer le résultat : ',
    'Futa matokeo': 'Supprimer le résultat',
  },
  'ar': {

    'SMASH POINT CHAMPIONSHIP': 'بطولة سماش بوينت',
    'Timu ikifikia target points, inakuwa Match Point Eligible. Bingwa ni timu ya kwanza eligible kushinda Chicken Dinner.': 'عندما يصل الفريق إلى النقاط المستهدفة يصبح مؤهلاً للفوز. البطل هو أول فريق مؤهل يفوز بعشاء الدجاج.',
    'Rekodi matokeo ya Smash Point': 'تسجيل نتائج سماش بوينت',
    'Mechi': 'المباراة', 'Timu': 'الفريق', 'Kills': 'الإقصاءات',
    'Nafasi ya mwisho (1 = mshindi)': 'الترتيب النهائي (1 = الفائز)',
    'Chicken Dinner': 'عشاء الدجاج', 'Ghairi': 'إلغاء', 'Hifadhi': 'حفظ',
    'Weka Target Points na Kill Points sahihi.': 'أدخل نقاط الهدف ونقاط الإقصاء بشكل صحيح.',
    'Smash Point Mode imewashwa.': 'تم تفعيل وضع سماش بوينت.',
    'Smash Point Mode imezimwa.': 'تم إيقاف وضع سماش بوينت.',
    'HIFADHI SETTINGS': 'حفظ الإعدادات',
    'Washa Smash Point Mode': 'تفعيل وضع سماش بوينت',
    'BINGWA WA SMASH POINT': 'بطل سماش بوينت',
    'LIVE SMASH RANKINGS': 'ترتيب سماش بوينت المباشر',
    'Ongeza timu kwenye group ili kuanza rankings.': 'أضف فرقًا إلى المجموعة لبدء الترتيب.',
    'MATCH POINT ELIGIBLE': 'مؤهل للفوز',
    'Inahitaji ': 'يحتاج إلى ', ' pointi kufika target': ' نقطة للوصول إلى الهدف',
    'Matokeo yaliyorekodiwa: ': 'النتائج المسجلة: ',
    'Panga mechi kwanza kabla ya kurekodi matokeo.': 'قم بجدولة مباراة قبل تسجيل النتائج.',
    'Panga mechi kwanza kabla ya kuongeza matokeo.': 'قم بجدولة مباراة قبل إضافة النتائج.',
    'Ongeza timu kwenye group kwanza kabla ya kurekodi matokeo.': 'أضف فرقًا إلى المجموعة أولاً قبل تسجيل النتائج.',
    'Kagua mechi, timu, kills na placement.': 'تحقق من المباراة والفريق والإقصاءات والترتيب.',
    'Matokeo yamehifadhiwa na rankings zimehesabiwa upya.': 'تم حفظ النتائج وإعادة حساب الترتيب.',
    'Smash Point haijapakia. Hakikisha migration ya Smash Point imetekelezwa: ': 'تعذر تحميل سماش بوينت. تأكد من تطبيق ترحيل قاعدة البيانات: ',
    'Imeshindikana kuhifadhi Smash Point settings: ': 'تعذر حفظ إعدادات سماش بوينت: ',
    'Imeshindikana kuhifadhi matokeo: ': 'تعذر حفظ النتائج: ',
    "Washa Smash Point Mode na hakikisha una ruhusa ya Admin.": "فعّل وضع سماش بوينت وتأكد من امتلاك صلاحية المسؤول.",
    "Target Points": "النقاط المستهدفة",
    "Pointi kwa kill": "نقاط لكل إقصاء",
    "Timu imethibitishwa kuwa bingwa": "تم تأكيد الفريق بطلاً",
    'Ni Admin aliyeandaa mechi hii pekee anayeruhusiwa kufuta matokeo.': 'المسؤول الذي أنشأ هذه المباراة فقط يمكنه حذف نتائجها.',
    'Ni Admin aliyeandaa mechi husika pekee anayeweza kuongeza matokeo.': 'المسؤول الذي أنشأ هذه المباراة فقط يمكنه إضافة النتائج.',
    'Huna mechi uliyoandaa ya kurekodi matokeo.': 'ليس لديك مباريات أنشأتها لتسجيل النتائج.',
    'Thibitisha kufuta': 'تأكيد الحذف',
    'Una uhakika unataka kufuta matokeo haya pekee?': 'هل تريد بالتأكيد حذف هذه النتيجة فقط؟',
    'Futa': 'حذف',
    'Matokeo yamefutwa.': 'تم حذف النتيجة.',
    'Imeshindikana kufuta matokeo: ': 'تعذر حذف النتيجة: ',
    'Futa matokeo': 'حذف النتيجة',
  },
};

String tr(String key) {
  final language = appLanguage.value;
  final maps = <Map<String, String>?>[
    _subscriptionUiTranslations[language],
    _tournamentAccessTranslations[language],
    _paymentTranslations[language],
    _remainingUiTranslations[language],
    _runtimeTextTranslations[language],
    _completeUiTranslations[language],
    _appTranslations[language],
    _screenTranslations[language],
    _extraScreenTranslations[language],
    _actionTranslations[language],
    _walletTranslations[language],
    _memberFinanceTranslations[language],
    _voiceChatTranslations[language],
    _gameResourceTranslations[language],
    _accountSecurityTranslations[language],
    _notificationTranslations[language],
    _linkSecurityTranslations[language],
    _smashPointTranslations[language],
  ];
  // A few feature widgets already resolve their own localized labels before
  // passing them to Text. Do not translate those completed values a second time:
  // doing so can replace fragments inside Arabic/Swahili/French output and mix
  // languages in a single label.
  if (maps.any((map) => map?.containsValue(key) ?? false)) return key;

  for (final map in maps) {
    final exact = map?[key];
    if (exact != null) return exact;
  }

  // Translate known fragments too, so labels containing dynamic values
  // (amounts, names, counts and status text) are localized as they rebuild.
  var result = key;
  final fragments = <MapEntry<String, String>>[];
  for (final map in maps) {
    if (map == null) continue;
    fragments.addAll(map.entries.where((entry) => entry.key.trim().length > 1));
  }
  fragments.sort((a, b) => b.key.length.compareTo(a.key.length));
  for (final entry in fragments) {
    if (result.contains(entry.key)) {
      result = result.replaceAll(entry.key, entry.value);
    }
  }
  return result;
}

/// A transparent non-modal dialog: uncovered page areas remain interactive,
/// allowing text selection behind the open dialog.
Future<T?> showPassThroughDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  final overlay = Overlay.of(context, rootOverlay: true);
  final completer = Completer<T?>();
  var removed = false;
  late OverlayEntry entry;

  void finish(Object? value) {
    if (removed) return;
    removed = true;
    if (entry.mounted) entry.remove();
    entry.dispose();
    if (!completer.isCompleted) completer.complete(value as T?);
  }

  final observer = _PassThroughDialogObserver(onDialogClosed: finish);
  entry = OverlayEntry(
    builder: (_) => Positioned.fill(
      child: Navigator(
        observers: [observer],
        onGenerateInitialRoutes: (navigator, initialRoute) => [
          PageRouteBuilder<void>(
            settings: const RouteSettings(name: '__pass_through_base__'),
            opaque: false,
            pageBuilder: (_, __, ___) => const SizedBox.expand(),
          ),
          PageRouteBuilder<T?>(
            settings: const RouteSettings(name: '__pass_through_dialog__'),
            opaque: false,
            pageBuilder: (dialogContext, __, ___) => Builder(builder: builder),
            transitionsBuilder: (_, animation, __, child) =>
                FadeTransition(opacity: animation, child: child),
          ),
        ],
      ),
    ),
  );
  overlay.insert(entry);
  return completer.future;
}

class _PassThroughDialogObserver extends NavigatorObserver {
  _PassThroughDialogObserver({required this.onDialogClosed});

  final void Function(Object? result) onDialogClosed;

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    if (route.settings.name == '__pass_through_dialog__') {
      onDialogClosed(route.currentResult);
    }
  }
}


final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();
final ValueNotifier<bool> _passwordRecoveryActive = ValueNotifier<bool>(false);

void _setPasswordRecoveryActive(bool active) {
  _passwordRecoveryActive.value = active;
}

void _showGlobalAuthMessage(String message) {
  final context = appNavigatorKey.currentContext;
  if (context == null) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: CopyableMessage(message)));
}

class PasswordRecoveryPage extends StatefulWidget {
  const PasswordRecoveryPage({super.key});

  @override
  State<PasswordRecoveryPage> createState() => _PasswordRecoveryPageState();
}

class _PasswordRecoveryPageState extends State<PasswordRecoveryPage> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _hidePassword = true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _savePassword() async {
    final password = _password.text;
    if (password.length < 8) {
      setState(() => _error = tr('Use at least 8 characters for your new password.'));
      return;
    }
    if (password != _confirm.text) {
      setState(() => _error = tr('The passwords do not match.'));
      return;
    }
    setState(() { _saving = true; _error = null; });
    try {
      await Supabase.instance.client.auth.updateUser(UserAttributes(password: password));
      await Supabase.instance.client.auth.signOut();
      _setPasswordRecoveryActive(false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Password updated. Sign in with your new password.'))),
      );
    } on AuthException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = '${tr('Could not update password')}: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(Icons.lock_reset_rounded, size: 54, color: Color(0xFF86EFAC)),
                      const SizedBox(height: 14),
                      Text(tr('Create a new password'), textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 8),
                      Text(tr('Enter your new password below to secure your account.'),
                        textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
                      const SizedBox(height: 22),
                      TextField(
                        controller: _password, obscureText: _hidePassword,
                        decoration: InputDecoration(
                          labelText: tr('New password'),
                          helperText: tr('Use at least 8 characters.'),
                          suffixIcon: IconButton(
                            onPressed: () => setState(() => _hidePassword = !_hidePassword),
                            icon: Icon(_hidePassword ? Icons.visibility : Icons.visibility_off),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _confirm, obscureText: _hidePassword,
                        onSubmitted: (_) => _saving ? null : _savePassword(),
                        decoration: InputDecoration(labelText: tr('Confirm new password')),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(_error!, style: const TextStyle(color: Colors.redAccent)),
                      ],
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        onPressed: _saving ? null : _savePassword,
                        icon: _saving
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.save_rounded),
                        label: Text(_saving ? tr('Saving...') : tr('Save new password')),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class CopyableMessage extends StatelessWidget {
  const CopyableMessage(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: LocalizedSelectableText(
            message,
            style: const TextStyle(color: Colors.white),
          ),
        ),
        TextButton.icon(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: message));
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Ujumbe umenakiliwa.')),
            );
          },
          icon: const Icon(Icons.copy, size: 17),
          label: const Text('NAKILI'),
          style: TextButton.styleFrom(
            foregroundColor: const Color(0xFF86EFAC),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            visualDensity: VisualDensity.compact,
          ),
        ),
      ],
    );
  }
}


class AccountBanGate extends StatefulWidget {
  const AccountBanGate({super.key, required this.child});
  final Widget child;

  @override
  State<AccountBanGate> createState() => _AccountBanGateState();
}

class _AccountBanGateState extends State<AccountBanGate> {
  Timer? _timer;
  StreamSubscription<AuthState>? _authSubscription;
  bool _banned = false;
  bool _checking = false;
  String? _reason;
  String? _banUntil;

  @override
  void initState() {
    super.initState();
    _checkBan();
    _timer = Timer.periodic(const Duration(seconds: 12), (_) => _checkBan());
    if (supabaseReady) {
      _authSubscription = Supabase.instance.client.auth.onAuthStateChange.listen((_) => _checkBan());
    }
  }

  Future<void> _checkBan() async {
    if (!supabaseReady || _checking) return;
    final client = Supabase.instance.client;
    if (client.auth.currentUser == null) {
      if (mounted && _banned) setState(() { _banned = false; _reason = null; _banUntil = null; });
      return;
    }
    _checking = true;
    try {
      final result = await client.rpc('get_my_account_ban_status');
      final status = result is Map ? Map<String, dynamic>.from(result) : <String, dynamic>{};
      final banned = status['is_banned'] == true;
      if (mounted) {
        setState(() {
          _banned = banned;
          _reason = status['ban_reason']?.toString();
          _banUntil = status['ban_until']?.toString();
        });
      }
    } catch (error) {
      debugPrint('Account ban status check failed: $error');
    } finally {
      _checking = false;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _authSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_banned) return widget.child;
    final until = _banUntil == null ? null : DateTime.tryParse(_banUntil!)?.toLocal();
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Card(
              margin: const EdgeInsets.all(20),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(Icons.gpp_bad_rounded, color: Colors.redAccent, size: 54),
                    const SizedBox(height: 14),
                    Text(tr('ACCOUNT BANNED'), textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.redAccent)),
                    const SizedBox(height: 12),
                    Text(tr('Your account has been banned.'), textAlign: TextAlign.center),
                    const SizedBox(height: 14),
                    Text('${tr('Ban reason:')} ${(_reason == null || _reason!.trim().isEmpty) ? tr('No reason provided') : _reason!}',
                      textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)),
                    if (until != null) ...[
                      const SizedBox(height: 8),
                      Text('${tr('Ban until')}: ${until.toString()}', textAlign: TextAlign.center),
                    ],
                    const SizedBox(height: 12),
                    Text(tr('Contact management to appeal.'), textAlign: TextAlign.center),
                    const SizedBox(height: 18),
                    OutlinedButton.icon(
                      onPressed: () => Supabase.instance.client.auth.signOut(),
                      icon: const Icon(Icons.logout),
                      label: Text(tr('Sign out')),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}



Future<List<String>> _loadTournamentParticipantNames(String tournamentId) async {
  final client = Supabase.instance.client;
  final registrations = await client.from('tournament_registrations')
      .select('player_id')
      .eq('tournament_id', tournamentId);
  final ids = registrations.map((row) => row['player_id'].toString()).toSet().toList();
  if (ids.isEmpty) return [];
  final profiles = await client.from('profiles')
      .select('id,display_name')
      .inFilter('id', ids);
  final names = <String, String>{};
  for (final profile in profiles) {
    final id = profile['id']?.toString();
    final name = profile['display_name']?.toString().trim() ?? '';
    if (id != null) names[id] = name.isEmpty ? 'Mchezaji' : name;
  }
  return ids.map((id) => names[id] ?? 'Mchezaji').toList()..sort();
}

class _InAppNotificationGate extends StatefulWidget {
  const _InAppNotificationGate({required this.child});
  final Widget child;
  @override
  State<_InAppNotificationGate> createState() => _InAppNotificationGateState();
}

class _InAppNotificationGateState extends State<_InAppNotificationGate> {
  Timer? _timer;
  StreamSubscription<AuthState>? _authSub;
  DateTime _lastChecked = DateTime.now().toUtc();

  @override
  void initState() {
    super.initState();
    _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((_) {
      _lastChecked = DateTime.now().toUtc();
    });
    _timer = Timer.periodic(const Duration(seconds: 12), (_) => _checkForNotifications());
  }

  Future<void> _checkForNotifications() async {
    if (!supabaseReady) return;
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return;
    final since = _lastChecked;
    _lastChecked = DateTime.now().toUtc();
    try {
      final rows = await client.from('app_notifications')
          .select('id,title,body,created_at')
          .eq('user_id', user.id)
          .gt('created_at', since.toIso8601String())
          .order('created_at', ascending: true)
          .limit(5);
      for (final row in rows) {
        // Play an alert tone and request device vibration for every new
        // in-app notification. Unsupported browser/device feedback is ignored.
        try {
          unawaited(SystemSound.play(SystemSoundType.alert).catchError((Object error) {
            debugPrint('Notification sound unavailable: $error');
          }));
        } catch (error) {
          debugPrint('Notification sound unavailable: $error');
        }
        try {
          unawaited(HapticFeedback.vibrate().catchError((Object error) {
            debugPrint('Notification vibration unavailable: $error');
          }));
        } catch (error) {
          debugPrint('Notification vibration unavailable: $error');
        }

        final context = appNavigatorKey.currentContext;
        if (context == null || !context.mounted) continue;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 6),
          content: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(right: 10, top: 2),
                child: Icon(Icons.notifications_active, color: Color(0xFF86EFAC)),
              ),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(row['title']?.toString() ?? tr('New notification'),
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    Text(row['body']?.toString() ?? ''),
                  ],
                ),
              ),
            ],
          ),
          action: SnackBarAction(
            label: tr('View'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const NotificationsPage()),
            ),
          ),
        ));
      }
    } catch (error) {
      debugPrint('In-app notification polling failed: $error');
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _authSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  late Future<List<Map<String, dynamic>>> _items;
  final Set<String> _selected = <String>{};
  bool _selectionMode = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _items = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return [];
    final rows = await Supabase.instance.client.from('app_notifications')
        .select('id,title,body,kind,created_at,read_at')
        .eq('user_id', user.id)
        .order('created_at', ascending: false)
        .limit(100);
    return List<Map<String, dynamic>>.from(rows);
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _items = _load();
      _selected.clear();
      _selectionMode = false;
    });
  }

  Future<bool> _confirm(String title, String message) async {
    return await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(tr('Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr('Delete')),
          ),
        ],
      ),
    ) ?? false;
  }

  Future<void> _deleteIds(List<String> ids, {bool confirm = true}) async {
    if (ids.isEmpty || _busy) return;
    if (confirm && !await _confirm(
      tr('Delete'),
      ids.length == 1
          ? tr('Are you sure you want to delete this notification?')
          : tr('This only removes notifications from your account.'),
    )) return;
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    setState(() => _busy = true);
    try {
      // Always scope deletion to the signed-in user; never remove another user's alerts.
      await Supabase.instance.client.from('app_notifications')
          .delete()
          .eq('user_id', user.id)
          .inFilter('id', ids);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr(ids.length == 1 ? 'Notification deleted.' : 'Notifications deleted.'))),
      );
      _reload();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('Could not delete notifications. Please try again.'))),
        );
      }
      debugPrint('Notification delete failed: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteAll() async {
    if (!await _confirm(
      tr('Delete all notifications?'),
      tr('This only removes notifications from your account.'),
    )) return;
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null || _busy) return;
    setState(() => _busy = true);
    try {
      await Supabase.instance.client.from('app_notifications')
          .delete()
          .eq('user_id', user.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Notifications deleted.'))),
      );
      _reload();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('Could not delete notifications. Please try again.'))),
        );
      }
      debugPrint('Delete all notifications failed: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _markAllRead(List<Map<String, dynamic>> rows) async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null || _busy) return;
    final unreadIds = rows
        .where((row) => row['read_at'] == null)
        .map((row) => row['id'].toString())
        .toList();
    if (unreadIds.isEmpty) return;
    setState(() => _busy = true);
    try {
      await Supabase.instance.client.from('app_notifications')
          .update({'read_at': DateTime.now().toUtc().toIso8601String()})
          .eq('user_id', user.id)
          .inFilter('id', unreadIds);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('All notifications marked as read.'))),
      );
      _reload();
    } catch (error) {
      debugPrint('Mark all notifications read failed: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _markRead(String id) async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    await Supabase.instance.client.from('app_notifications')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('user_id', user.id)
        .eq('id', id);
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_selectionMode
            ? '${tr('Select notifications')} (${_selected.length})'
            : tr('Notifications')),
        actions: [
          IconButton(
            tooltip: tr('Mark all as read'),
            icon: const Icon(Icons.mark_email_read_outlined),
            onPressed: _busy ? null : () async {
              final rows = await _items;
              await _markAllRead(rows);
            },
          ),
          IconButton(
            tooltip: tr('Select notifications'),
            icon: Icon(_selectionMode ? Icons.close : Icons.checklist),
            onPressed: _busy ? null : () => setState(() {
              _selectionMode = !_selectionMode;
              _selected.clear();
            }),
          ),
          if (_selectionMode)
            IconButton(
              tooltip: tr('Delete selected'),
              icon: const Icon(Icons.delete_outline),
              onPressed: _busy || _selected.isEmpty
                  ? null
                  : () => _deleteIds(_selected.toList()),
            ),
          PopupMenuButton<String>(
            enabled: !_busy,
            onSelected: (value) {
              if (value == 'all') _deleteAll();
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'all', child: Text(tr('Delete all'))),
            ],
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _items,
        builder: (context, snapshot) {
          if (_busy && snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('${tr('Could not load notifications')}: ${snapshot.error}'));
          }
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) return Center(child: Text(tr('No notifications yet.')));
          return Stack(
            children: [
              RefreshIndicator(
                onRefresh: () async => setState(() => _items = _load()),
                child: ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: rows.length,
                  itemBuilder: (context, index) {
                    final row = rows[index];
                    final id = row['id'].toString();
                    final unread = row['read_at'] == null;
                    final selected = _selected.contains(id);
                    return Card(
                      child: ListTile(
                        leading: _selectionMode
                            ? Checkbox(
                                value: selected,
                                onChanged: (value) => setState(() {
                                  if (value == true) {
                                    _selected.add(id);
                                  } else {
                                    _selected.remove(id);
                                  }
                                }),
                              )
                            : Icon(unread ? Icons.notifications_active : Icons.notifications_none,
                                color: unread ? const Color(0xFF86EFAC) : Colors.grey),
                        title: Text(row['title']?.toString() ?? ''),
                        subtitle: Text(row['body']?.toString() ?? ''),
                        trailing: _selectionMode
                            ? null
                            : Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (unread)
                                    const Icon(Icons.circle, size: 9, color: Color(0xFF16A34A)),
                                  IconButton(
                                    tooltip: tr('Delete'),
                                    icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                                    onPressed: _busy ? null : () => _deleteIds([id]),
                                  ),
                                ],
                              ),
                        onTap: _selectionMode
                            ? () => setState(() {
                                if (selected) {
                                  _selected.remove(id);
                                } else {
                                  _selected.add(id);
                                }
                              })
                            : unread ? () => _markRead(id) : null,
                      ),
                    );
                  },
                ),
              ),
              if (_busy)
                const Align(
                  alignment: Alignment.topCenter,
                  child: LinearProgressIndicator(minHeight: 2),
                ),
            ],
          );
        },
      ),
    );
  }
}

class KickOffWinsApp extends StatelessWidget {
  const KickOffWinsApp({super.key});

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF16A34A);
    return ValueListenableBuilder<String>(
      valueListenable: appLanguage,
      builder: (context, language, _) => MaterialApp(
      navigatorKey: appNavigatorKey,
      builder: (context, child) => ValueListenableBuilder<bool>(
        valueListenable: _passwordRecoveryActive,
        builder: (context, recoveryActive, _) {
        // A verified recovery link replaces the normal app screen until a new password is saved.
        if (recoveryActive) {
          return _LanguageScope(
            notifier: appLanguage,
            child: Directionality(
              textDirection: language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
              child: const PasswordRecoveryPage(),
            ),
          );
        }
        // Keep Arabic right-to-left and preserve app-wide text selection.
        return _LanguageScope(
          notifier: appLanguage,
          child: Directionality(
            textDirection: language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
            child: SelectionArea(
            contextMenuBuilder: (context, selectableRegionState) {
              final buttonItems = selectableRegionState.contextMenuButtonItems
                  .where((item) => item.type != ContextMenuButtonType.selectAll)
                  .toList();
              buttonItems.add(
                ContextMenuButtonItem(
                  type: ContextMenuButtonType.selectAll,
                  onPressed: selectableRegionState.selectAll,
                ),
              );
              return AdaptiveTextSelectionToolbar.buttonItems(
                anchors: selectableRegionState.contextMenuAnchors,
                buttonItems: buttonItems,
              );
            },
              child: Stack(
                children: [
                  AccountBanGate(child: _InAppNotificationGate(child: child ?? const SizedBox.shrink())),
                ],
              ),
            ),
          ),
        );
        },
      ),
      title: 'KICK OFF AND WINS',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF101114),
        colorScheme: ColorScheme.fromSeed(
          seedColor: green,
          brightness: Brightness.dark,
          primary: green,
          secondary: const Color(0xFFF97316),
          tertiary: const Color(0xFFD946EF),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF101114),
          foregroundColor: Colors.white,
          centerTitle: false,
        ),
        cardTheme: CardThemeData(
          color: const Color(0xFF1B1D22),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0xFF30333A)),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF202329),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      home: const HomePage(),
    ),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int selectedTab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.emoji_events, color: Color(0xFFF97316)),
            SizedBox(width: 9),
            Text('KICK OFF AND WINS', style: TextStyle(
              fontWeight: FontWeight.w900, fontSize: 17,
            )),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            tooltip: tr('language'),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              margin: const EdgeInsets.symmetric(vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xFF16A34A).withValues(alpha: .18),
                border: Border.all(color: const Color(0xFF16A34A)),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.language, size: 18, color: Color(0xFF86EFAC)),
                  const SizedBox(width: 6),
                  Text(tr('language'), style: const TextStyle(
                    color: Color(0xFF86EFAC), fontWeight: FontWeight.w900, fontSize: 12,
                  )),
                ],
              ),
            ),
            onSelected: (value) => appLanguage.value = value,
            itemBuilder: (context) => [
              ('en', '🇬🇧', 'English'),
              ('sw', '🇹🇿', 'Kiswahili'),
              ('fr', '🇫🇷', 'Français'),
              ('ar', '🇸🇦', 'العربية'),
            ].map((item) => PopupMenuItem<String>(
              value: item.$1,
              child: Row(children: [
                Text(item.$2), const SizedBox(width: 8), Text(item.$3),
                if (appLanguage.value == item.$1) ...[
                  const Spacer(), const Icon(Icons.check, size: 18),
                ],
              ]),
            )).toList(),
          ),
          IconButton(
            tooltip: tr('Notifications'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const NotificationsPage()),
            ),
            icon: const Icon(Icons.notifications_outlined),
          ),
          IconButton(
            tooltip: tr('account'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AccountPage()),
            ),
            icon: const Icon(Icons.account_circle_outlined),
          ),
        ],
      ),
      body: IndexedStack(
        index: selectedTab,
        children: const [
          DiscoverPage(),
          TournamentsPage(),
          RoomsPage(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: const Color(0xFF1B1D22),
        indicatorColor: const Color(0xFF16A34A).withValues(alpha: .22),
        selectedIndex: selectedTab,
        onDestinationSelected: (value) => setState(() => selectedTab = value),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home), label: tr('home')),
          NavigationDestination(icon: const Icon(Icons.emoji_events_outlined), selectedIcon: const Icon(Icons.emoji_events), label: tr('tournaments')),
          NavigationDestination(icon: const Icon(Icons.meeting_room_outlined), selectedIcon: const Icon(Icons.meeting_room), label: tr('match_rooms')),
        ],
      ),
    );
  }
}

class NotificationSubscribePage extends StatefulWidget {
  const NotificationSubscribePage({super.key});

  @override
  State<NotificationSubscribePage> createState() => _NotificationSubscribePageState();
}

class _NotificationSubscribePageState extends State<NotificationSubscribePage> {
  final Map<String, bool> _enabled = {
    'new_matches': true,
    'featured_matches': true,
    'schedule_updates': true,
    'match_results': true,
    'announcements': true,
  };
  bool _loading = true;
  final Map<String, String> _labels = const {
    'new_matches': 'New matches',
    'featured_matches': 'Featured matches',
    'schedule_updates': 'Match schedules and start times',
    'match_results': 'Match results',
    'announcements': 'Announcements',
  };

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final rows = await Supabase.instance.client
          .from('notification_preferences')
          .select('category,enabled')
          .eq('user_id', user.id);
      for (final row in rows) {
        final category = row['category']?.toString();
        if (_enabled.containsKey(category)) {
          _enabled[category!] = row['enabled'] == true;
        }
      }
    } catch (error) {
      debugPrint('Notification preferences could not load: $error');
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _setPreference(String category, bool value) async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Sign in to manage subscriptions.'))),
      );
      return;
    }
    final previous = _enabled[category] ?? true;
    setState(() => _enabled[category] = value);
    try {
      await Supabase.instance.client.from('notification_preferences').upsert({
        'user_id': user.id,
        'category': category,
        'enabled': value,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'user_id,category');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('Your notification preferences have been saved.'))),
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() => _enabled[category] = previous);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('Could not save your preference. Please try again.'))),
        );
      }
      debugPrint('Notification preference save failed: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = Supabase.instance.client.auth.currentUser != null;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Subscribe to updates'))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.notifications_active_outlined,
                            color: Color(0xFF86EFAC), size: 32),
                        const SizedBox(height: 10),
                        Text(tr('Choose the updates you want to receive inside KICK OFF AND WINS.')),
                        if (!signedIn) ...[
                          const SizedBox(height: 10),
                          Text(tr('Sign in to manage subscriptions.'),
                              style: const TextStyle(color: Colors.orangeAccent)),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ..._labels.entries.map((entry) => Card(
                  child: SwitchListTile(
                    value: _enabled[entry.key] ?? true,
                    onChanged: signedIn ? (value) => _setPreference(entry.key, value) : null,
                    title: Text(tr(entry.value),
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    secondary: const Icon(Icons.notifications_none),
                    activeColor: const Color(0xFF16A34A),
                  ),
                )),
              ],
            ),
    );
  }
}

class DiscoverPage extends StatelessWidget {
  const DiscoverPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
              colors: [Color(0xFF14532D), Color(0xFF172554), Color(0xFF3B0764)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('CHEZA. SHINDANA. SHINDA.', style: TextStyle(
                color: Color(0xFFFDE68A), fontWeight: FontWeight.bold,
                letterSpacing: 1.1,
              )),
              SizedBox(height: 12),
              Text('Mashindano yako,\nushindi wako!',
                style: TextStyle(fontSize: 29, height: 1.12, fontWeight: FontWeight.w900)),
              SizedBox(height: 10),
              Text('Jiunge na wachezaji, tengeneza timu na fuatilia matokeo sehemu moja.'),
              SizedBox(height: 18),
              _ConnectionStatus(),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF16A34A),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const NotificationSubscribePage()),
            ),
            icon: const Icon(Icons.notifications_active_outlined),
            label: Text(tr('Subscribe to updates'),
                style: const TextStyle(fontWeight: FontWeight.w900)),
          ),
        ),
        const SizedBox(height: 24),
        const SectionTitle(title: 'choose_game'),
        const SizedBox(height: 12),
        Text(tr('Android games'), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
        const SizedBox(height: 8),
        const Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            GameChip(name: 'PUBG Mobile', icon: Icons.sports_esports, color: Color(0xFFF97316)),
            GameChip(name: 'Free Fire', icon: Icons.local_fire_department, color: Color(0xFFD946EF)),
            GameChip(name: 'Call of Duty Mobile', icon: Icons.military_tech, color: Color(0xFF2563EB)),
            GameChip(name: 'eFootball', icon: Icons.sports_soccer, color: Color(0xFF16A34A)),
            GameChip(name: 'Mobile Legends: Bang Bang', icon: Icons.shield, color: Color(0xFF16A34A)),
            GameChip(name: 'Brawl Stars', icon: Icons.star, color: Color(0xFFD946EF)),
            GameChip(name: 'Clash Royale', icon: Icons.flash_on, color: Color(0xFF2563EB)),
            GameChip(name: 'Arena of Valor', icon: Icons.sports_martial_arts, color: Color(0xFFF97316)),
            GameChip(name: 'Asphalt Legends', icon: Icons.directions_car, color: Color(0xFF16A34A)),
            GameChip(name: 'Honor of Kings', icon: Icons.shield, color: Color(0xFF16A34A)),
            GameChip(name: 'EA SPORTS FC Mobile', icon: Icons.sports_soccer, color: Color(0xFF16A34A)),
            GameChip(name: 'Clash of Clans', icon: Icons.castle, color: Color(0xFF16A34A)),
            GameChip(name: 'Standoff 2', icon: Icons.sports_esports, color: Color(0xFF2563EB)),
            GameChip(name: 'Delta Force Mobile', icon: Icons.military_tech, color: Color(0xFFF97316)),
            GameChip(name: 'Dream League Soccer (DLS)', icon: Icons.sports_soccer, color: Color(0xFF16A34A)),
          ],
        ),
        const SizedBox(height: 18),
        Text(tr('iPhone / iPad games'), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
        const SizedBox(height: 8),
        const Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            GameChip(name: 'DLS (iPhone / iPad)', icon: Icons.phone_iphone, color: Color(0xFF0EA5E9)),
            GameChip(name: 'eFootball (iPhone / iPad)', icon: Icons.phone_iphone, color: Color(0xFF0EA5E9)),
            GameChip(name: 'PUBG Mobile (iPhone / iPad)', icon: Icons.phone_iphone, color: Color(0xFF0EA5E9)),
            GameChip(name: 'Call of Duty Mobile (iPhone / iPad)', icon: Icons.phone_iphone, color: Color(0xFF0EA5E9)),
            GameChip(name: 'Free Fire (iPhone / iPad)', icon: Icons.phone_iphone, color: Color(0xFF0EA5E9)),
            GameChip(name: 'Mobile Legends (iPhone / iPad)', icon: Icons.phone_iphone, color: Color(0xFF0EA5E9)),
            GameChip(name: 'Brawl Stars (iPhone / iPad)', icon: Icons.phone_iphone, color: Color(0xFF0EA5E9)),
            GameChip(name: 'Clash Royale (iPhone / iPad)', icon: Icons.phone_iphone, color: Color(0xFF0EA5E9)),
            GameChip(name: 'Arena of Valor (iPhone / iPad)', icon: Icons.phone_iphone, color: Color(0xFF0EA5E9)),
            GameChip(name: 'Asphalt Legends (iPhone / iPad)', icon: Icons.phone_iphone, color: Color(0xFF0EA5E9)),
            GameChip(name: 'Honor of Kings (iPhone / iPad)', icon: Icons.phone_iphone, color: Color(0xFF0EA5E9)),
            GameChip(name: 'EA SPORTS FC Mobile (iPhone / iPad)', icon: Icons.phone_iphone, color: Color(0xFF0EA5E9)),
            GameChip(name: 'Standoff 2 (iPhone / iPad)', icon: Icons.phone_iphone, color: Color(0xFF0EA5E9)),
          ],
        ),
        const SizedBox(height: 18),
        Text(tr('PC / Laptop games'), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
        const SizedBox(height: 8),
        const Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            GameChip(name: 'eFootball (Windows PC)', icon: Icons.laptop, color: Color(0xFF0EA5E9)),
            GameChip(name: 'PUBG: BATTLEGROUNDS (Windows PC)', icon: Icons.laptop, color: Color(0xFFF97316)),
            GameChip(name: 'Delta Force (Windows PC)', icon: Icons.laptop, color: Color(0xFF0EA5E9)),
            GameChip(name: 'Valorant (PC)', icon: Icons.laptop, color: Color(0xFFEF4444)),
            GameChip(name: 'Counter-Strike 2 (PC)', icon: Icons.laptop, color: Color(0xFF94A3B8)),
            GameChip(name: 'Fortnite (PC/Console)', icon: Icons.laptop, color: Color(0xFF8B5CF6)),
            GameChip(name: 'Rocket League (PC/Console)', icon: Icons.laptop, color: Color(0xFFF59E0B)),
            GameChip(name: 'Grand Theft Auto V (Windows PC)', icon: Icons.laptop, color: Color(0xFF22C55E)),
            GameChip(name: 'Grand Theft Auto VI (PC - TBA)', icon: Icons.laptop, color: Color(0xFF64748B)),
            GameChip(name: 'Apex Legends (Windows PC)', icon: Icons.laptop, color: Color(0xFFEF4444)),
            GameChip(name: 'Dota 2 (Windows PC)', icon: Icons.laptop, color: Color(0xFFB91C1C)),
            GameChip(name: 'League of Legends (Windows PC)', icon: Icons.laptop, color: Color(0xFF0EA5E9)),
            GameChip(name: 'Warframe (Windows PC)', icon: Icons.laptop, color: Color(0xFF8B5CF6)),
            GameChip(name: 'Overwatch 2 (Windows PC)', icon: Icons.laptop, color: Color(0xFFF59E0B)),
            GameChip(name: 'Team Fortress 2 (Windows PC)', icon: Icons.laptop, color: Color(0xFFB45309)),
            GameChip(name: 'BLUR (PC - availability varies)', icon: Icons.laptop, color: Color(0xFF38BDF8)),
          ],
        ),
        const SizedBox(height: 18),
        Text(tr('PC emulator games'), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
        const SizedBox(height: 8),
        const Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            GameChip(name: 'DLS (PC emulator)', icon: Icons.computer, color: Color(0xFF0EA5E9)),
            GameChip(name: 'PUBG Mobile (PC emulator)', icon: Icons.computer, color: Color(0xFF0EA5E9)),
            GameChip(name: 'Call of Duty Mobile (PC emulator)', icon: Icons.computer, color: Color(0xFF0EA5E9)),
            GameChip(name: 'Free Fire (PC emulator)', icon: Icons.computer, color: Color(0xFF0EA5E9)),
            GameChip(name: 'Mobile Legends (PC emulator)', icon: Icons.computer, color: Color(0xFF0EA5E9)),
            GameChip(name: 'Brawl Stars (PC emulator)', icon: Icons.computer, color: Color(0xFF0EA5E9)),
            GameChip(name: 'Clash Royale (PC emulator)', icon: Icons.computer, color: Color(0xFF0EA5E9)),
            GameChip(name: 'Arena of Valor (PC emulator)', icon: Icons.computer, color: Color(0xFF0EA5E9)),
            GameChip(name: 'Asphalt Legends (PC)', icon: Icons.computer, color: Color(0xFF0EA5E9)),
            GameChip(name: 'Honor of Kings (PC emulator)', icon: Icons.computer, color: Color(0xFF0EA5E9)),
            GameChip(name: 'EA SPORTS FC Mobile (PC emulator)', icon: Icons.computer, color: Color(0xFF0EA5E9)),
            GameChip(name: 'Clash of Clans (PC emulator)', icon: Icons.computer, color: Color(0xFF0EA5E9)),
            GameChip(name: 'Standoff 2 (PC emulator)', icon: Icons.computer, color: Color(0xFF0EA5E9)),
          ],
        ),
        Card(
          margin: const EdgeInsets.only(bottom: 4),
          child: ListTile(
            leading: const CircleAvatar(
              backgroundColor: Color(0xFF14532D),
              child: Icon(Icons.query_stats, color: Color(0xFF86EFAC)),
            ),
            title: Text(tr('Game Tracker'), style: const TextStyle(fontWeight: FontWeight.w900)),
            subtitle: Text(tr('Fuatilia mashindano yote yanayoandaliwa na Admin wote.')),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const GameTrackerPage(),
            )),
          ),
        ),
        const SizedBox(height: 24),
        const SectionTitle(title: 'main_features'),
        const SizedBox(height: 10),
        const FeatureTile(icon: Icons.groups_2, title: 'solo_duo_squad', subtitle: 'play_alone_team'),
        const FeatureTile(icon: Icons.meeting_room, title: 'match_rooms_invite', subtitle: 'join_with_code'),
        const FeatureTile(icon: Icons.chat_bubble_outline, title: 'live_chat_voice', subtitle: 'communicate_players'),
        const FeatureTile(icon: Icons.leaderboard, title: 'results_rankings', subtitle: 'track_progress'),
      ],
    );
  }
}

class _ConnectionStatus extends StatelessWidget {
  const _ConnectionStatus();

  @override
  Widget build(BuildContext context) {
    final connected = supabaseReady;
    return Row(
      children: [
        Icon(connected ? Icons.cloud_done : Icons.cloud_off,
          color: connected ? const Color(0xFF86EFAC) : const Color(0xFFFDE68A), size: 18),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            connected ? 'Supabase imeanzishwa' : 'Supabase: inasubiri Publishable Key',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

class GameChip extends StatelessWidget {
  const GameChip({super.key, required this.name, required this.icon, required this.color});
  final String name;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Chip(
    avatar: Icon(icon, color: color, size: 18),
    label: Text(name),
    backgroundColor: const Color(0xFF202329),
    side: BorderSide(color: color.withValues(alpha: .55)),
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 8),
  );
}

String featureSectionText(String key) => tr(key);

class SectionTitle extends StatelessWidget {
  const SectionTitle({super.key, required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    _LanguageScope.of(context);
    return Text(featureSectionText(title), style: const TextStyle(
      fontWeight: FontWeight.w900, letterSpacing: 1.1, fontSize: 14,
    ));
  }
}

class FeatureTile extends StatelessWidget {
  const FeatureTile({super.key, required this.icon, required this.title, required this.subtitle});
  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    _LanguageScope.of(context);
    return Card(
    margin: const EdgeInsets.only(bottom: 9),
    child: ListTile(
      leading: CircleAvatar(
        backgroundColor: const Color(0xFF16A34A).withValues(alpha: .16),
        child: Icon(icon, color: const Color(0xFF86EFAC)),
      ),
      title: Text(featureSectionText(title), style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text(featureSectionText(subtitle)),
    ),
  );
  }
}

class TournamentsPage extends StatefulWidget {
  const TournamentsPage({super.key});

  @override
  State<TournamentsPage> createState() => _TournamentsPageState();
}

class _TournamentsPageState extends State<TournamentsPage> {
  late Future<List<Map<String, dynamic>>> tournaments;
  bool creating = false;
  Set<String> adminGroupIds = {};
  final joinCodeController = TextEditingController();

  @override
  void dispose() {
    joinCodeController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    tournaments = loadTournaments();
  }

  Future<List<Map<String, dynamic>>> loadTournaments() async {
    if (!supabaseReady) return [];
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    adminGroupIds = {};
    if (user != null) {
      final memberships = await client.from('group_members')
          .select('group_id')
          .eq('user_id', user.id)
          .inFilter('role', ['owner', 'admin']);
      adminGroupIds = memberships.map((row) => row['group_id'].toString()).toSet();
    }
    final rows = await client
        .from('tournaments')
        .select('id,title,game,status,format,game_mode,team_size,match_duration_minutes,entry_fee_tzs,entry_fee_amount,currency_code,join_code,created_at,group_id,created_by')
        .order('created_at', ascending: false)
        .limit(50);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> refreshTournaments() async {
    setState(() => tournaments = loadTournaments());
    await tournaments;
  }

  Future<void> createTournament() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      showTournamentMessage('Ingia kwenye akaunti kwanza.');
      return;
    }
    try {
      final adminGroups = await Supabase.instance.client
          .from('group_members')
          .select('group_id,role,groups(name)')
          .eq('user_id', user.id)
          .inFilter('role', ['owner', 'admin']);
      if (adminGroups.isEmpty) {
        showTournamentMessage('Tengeneza group kwanza ili uwe Admin wa mashindano yake.');
        return;
      }
      final created = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: const Color(0xFF1B1D22),
        builder: (_) => CreateTournamentSheet(
          adminGroups: List<Map<String, dynamic>>.from(adminGroups),
        ),
      );
      if (created == true) await refreshTournaments();
    } on PostgrestException catch (error) {
      showTournamentMessage('Imeshindikana kuthibitisha Admin: ${error.message}');
    } catch (error) {
      showTournamentMessage('Hitilafu: $error');
    }
  }

  Future<void> joinByCode() async {
    final code = joinCodeController.text.trim().toUpperCase();
    if (code.isEmpty) {
      showTournamentMessage('Ingiza invite code kwanza.');
      return;
    }
    if (!supabaseReady) return;
    try {
      final row = await Supabase.instance.client
          .from('tournaments')
          .select('id,title,status')
          .eq('join_code', code)
          .maybeSingle();
      if (row == null) {
        showTournamentMessage('Invite code haijapatikana.');
        return;
      }
      if (row['status'] != 'open') {
        showTournamentMessage('Mashindano haya hayapokei washiriki kwa sasa.');
        return;
      }
      await registerForTournament(row['id'].toString());
      joinCodeController.clear();
    } on PostgrestException catch (error) {
      showTournamentMessage('Imeshindikana kutumia code: ${error.message}');
    } catch (error) {
      showTournamentMessage('Hitilafu: $error');
    }
  }

  Future<void> deleteTournament(String tournamentId, String title) async {
    try {
      final item = await Supabase.instance.client.from('tournaments')
          .select('group_id').eq('id', tournamentId).maybeSingle();
      final groupId = item?['group_id']?.toString();
      if (groupId == null || !adminGroupIds.contains(groupId)) {
        showTournamentMessage('Ni Owner/Admin wa group husika pekee anayeruhusiwa kufuta mashindano.');
        return;
      }

      final confirm = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Futa mashindano?'),
          content: Text(tournamentDeleteConfirmation(title)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Ghairi')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('ENDELEA'),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted) return;

      final pinController = TextEditingController();
      final pin = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: const Text('PASSWORD YA ADMIN WA GROUP'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Weka password kamili ya Admin wa group (herufi, namba na alama kama ulivyoiweka).'),
              const SizedBox(height: 12),
              TextField(
                controller: pinController,
                obscureText: true,
                keyboardType: TextInputType.visiblePassword,
                textCapitalization: TextCapitalization.none,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  labelText: tr('Password kamili ya Admin'),
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('GHAIRI'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
              onPressed: () {
                final value = pinController.text.trim();
                if (value.isNotEmpty) Navigator.pop(dialogContext, value);
              },
              child: const Text('THIBITISHA NA FUTA'),
            ),
          ],
        ),
      );
      pinController.dispose();
      if (pin == null || pin.isEmpty || !mounted) return;

      await Supabase.instance.client.rpc('delete_tournament_with_admin_pin', params: {
        'p_tournament_id': tournamentId,
        'p_pin': pin,
      });
      showTournamentMessage('Mashindano yamefutwa baada ya password ya Admin kuthibitishwa.');
      await refreshTournaments();
    } on PostgrestException catch (error) {
      showTournamentMessage('Imeshindikana kufuta mashindano: ${error.message}');
    } catch (error) {
      showTournamentMessage('Hitilafu wakati wa kufuta mashindano: $error');
    }
  }

  void openTournamentMatchRoom(String tournamentId, String tournamentTitle) {
    if (!mounted) return;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => TournamentMatchRoomPage(
        tournamentId: tournamentId,
        tournamentTitle: tournamentTitle,
      ),
    ));
  }

  Future<void> registerForTournament(String tournamentId) async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) {
      showTournamentMessage(tr('Ingia kwenye akaunti ili kujiandikisha.'));
      return;
    }

    try {
      final tournament = await client.from('tournaments')
          .select('title,entry_fee_tzs,entry_fee_amount,currency_code,status')
          .eq('id', tournamentId)
          .single();
      final title = tournament['title']?.toString() ?? 'Match Room';
      final fee = (tournament['entry_fee_amount'] as num?)?.toDouble() ?? (tournament['entry_fee_tzs'] as num?)?.toDouble() ?? 0;

      if (tournament['status'] != 'open') {
        showTournamentMessage(tr('Mashindano haya hayapokei washiriki kwa sasa.'));
        return;
      }

      // A match with a stake requires a manual decision from its own Admin.
      // Never start a payment flow or grant room access from a payment record.
      if (fee > 0) {
        final access = await client.from('tournament_access_requests')
            .select('id,status')
            .eq('tournament_id', tournamentId)
            .eq('player_id', user.id)
            .maybeSingle();

        if (access?['status'] == 'rejected') {
          // The player may submit a fresh request after a previous rejection.
          // The RPC changes rejected -> pending; only this tournament's Admin
          // can approve it, and the player still cannot enter before approval.
          await requestAdminVerification(tournamentId);
          return;
        }
        if (access?['status'] != 'approved') {
          await requestAdminVerification(tournamentId);
          return;
        }
      }

      // Free matches are immediately joinable. Paid/stake matches reach this
      // point only after the tournament Admin has approved the access request.
      final existing = await client.from('tournament_registrations')
          .select('id')
          .eq('tournament_id', tournamentId)
          .eq('player_id', user.id)
          .maybeSingle();
      if (existing == null) {
        await client.from('tournament_registrations').insert({
          'tournament_id': tournamentId,
          'player_id': user.id,
        });
        showTournamentMessage(tr('Umejiunga kikamilifu na mashindano haya.'));
      } else {
        showTournamentMessage(tr('Tayari umejiandikisha kwenye mashindano haya.'));
      }
      openTournamentMatchRoom(tournamentId, title);
    } on PostgrestException catch (error) {
      // A duplicate registration is safe only for a free match or an approved
      // access request. Re-check approval before opening any staked match.
      try {
        final latest = await client.from('tournaments')
            .select('title,entry_fee_tzs,entry_fee_amount,currency_code')
            .eq('id', tournamentId)
            .single();
        final latestFee = (latest['entry_fee_amount'] as num?)?.toDouble() ?? (latest['entry_fee_tzs'] as num?)?.toDouble() ?? 0;
        if (latestFee > 0) {
          final approval = await client.from('tournament_access_requests')
              .select('id')
              .eq('tournament_id', tournamentId)
              .eq('player_id', user.id)
              .eq('status', 'approved')
              .maybeSingle();
          if (approval == null) {
            showTournamentMessage(tr('Unasubiri Admin athibitishe ushiriki wako.'));
            return;
          }
        }
        final duplicate = error.code == '23505' ||
            error.message.toLowerCase().contains('duplicate');
        if (duplicate) {
          openTournamentMatchRoom(tournamentId, latest['title'].toString());
        } else {
          final raw = error.message;
          final message = raw.contains('PLAN_LIMIT_REACHED')
              ? tr('Revenue limit reached. Upgrade to Pro or Business to resume service.')
              : raw.contains('INCOME_REPORT_REQUIRED')
                  ? tr('Enter income for every tournament with paid participants before continuing.')
                  : raw.contains('SUBSCRIPTION_REQUIRED')
                      ? tr('An active monthly organizer subscription is required to create tournaments. Open Account to subscribe.')
                      : '${tr('Usajili umeshindikana')}: $raw';
          showTournamentMessage(message);
        }
      } catch (verificationError) {
        showTournamentMessage('${tr('Imeshindikana kuthibitisha ruhusa')}: $verificationError');
      }
    } catch (error) {
      showTournamentMessage('${tr('Hitilafu ya usajili')}: $error');
    }
  }

  Future<void> requestAdminVerification(String tournamentId) async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      showTournamentMessage('Ingia kwenye akaunti kwanza ili kutuma ombi.');
      return;
    }
    try {
      final result = await Supabase.instance.client.rpc('request_tournament_access', params: {
        'p_tournament_id': tournamentId,
      });
      if (result?.toString() == 'approved') {
        showTournamentMessage(tr('Admin tayari amekuruhusu. Bonyeza Jiunge.'));
      } else {
        showTournamentMessage(tr('Unasubiri Admin athibitishe ushiriki wako.'));
      }
    } on PostgrestException catch (error) {
      showTournamentMessage('Imeshindikana kutuma ombi: ${error.message}');
    } catch (error) {
      showTournamentMessage('Hitilafu: $error');
    }
  }

  void showTournamentMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: CopyableMessage(message)));
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: refreshTournaments,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              const Expanded(child: SectionTitle(title: 'MASHINDANO')),
              FilledButton.icon(
                onPressed: creating ? null : createTournament,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Tengeneza'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: joinCodeController,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    labelText: tr('Invite code'),
                    hintText: tr('KWG-XXXXXXXX'),
                    prefixIcon: Icon(Icons.key),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: joinByCode,
                child: const Text('Jiunge'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (!supabaseReady)
            const EmptyState(message: 'Unganisha Publishable Key ya Supabase ili kuona mashindano yaliyopo.'),
          if (supabaseReady)
            FutureBuilder<List<Map<String, dynamic>>>(
              future: tournaments,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: Padding(
                    padding: EdgeInsets.all(30), child: CircularProgressIndicator(),
                  ));
                }
                if (snapshot.hasError) {
                  return EmptyState(message: 'Imeshindikana kupakia mashindano: ${snapshot.error}');
                }
                final items = snapshot.data ?? [];
                if (items.isEmpty) {
                  return const EmptyState(message: 'Bado hakuna mashindano yaliyochapishwa.');
                }
                return Column(
                  children: items.map((item) => Card(
                    elevation: 2,
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: BorderSide(
                        color: Theme.of(context).colorScheme.outlineVariant.withOpacity(0.45),
                      ),
                    ),
                    margin: const EdgeInsets.only(bottom: 14),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            const Icon(Icons.emoji_events, color: Color(0xFF22C55E)),
                            const SizedBox(width: 9),
                            Expanded(child: Text(
                              item['title']?.toString() ?? 'Mashindano',
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                            )),
                            Chip(label: Text(item['status']?.toString() ?? 'open')),
                          ]),
                          const SizedBox(height: 7),
                          Text('${item['game'] ?? 'Mchezo'} • ${item['game_mode'] ?? 'solo'} • ${item['format'] ?? 'round_robin'}'),
                          if (item['match_duration_minutes'] != null)
                            Text('Muda wa mechi: ${item['match_duration_minutes']} dakika',
                              style: const TextStyle(color: Colors.white70, fontSize: 12)),
                          if ((item['entry_fee_amount'] as num?) != null || (item['entry_fee_tzs'] as num?) != null)
                            Container(
                              margin: const EdgeInsets.only(top: 10),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                              decoration: BoxDecoration(
                                color: ((item['entry_fee_amount'] ?? item['entry_fee_tzs']) as num).toDouble() > 0
                                    ? const Color(0xFFEA580C).withOpacity(0.14)
                                    : const Color(0xFF16A34A).withOpacity(0.14),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: ((item['entry_fee_amount'] ?? item['entry_fee_tzs']) as num).toDouble() > 0
                                      ? const Color(0xFFF97316).withOpacity(0.45)
                                      : const Color(0xFF22C55E).withOpacity(0.45),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    ((item['entry_fee_amount'] ?? item['entry_fee_tzs']) as num).toDouble() > 0
                                        ? Icons.confirmation_number_outlined
                                        : Icons.check_circle_outline,
                                    size: 18,
                                    color: ((item['entry_fee_amount'] ?? item['entry_fee_tzs']) as num).toDouble() > 0
                                        ? const Color(0xFFF97316)
                                        : const Color(0xFF22C55E),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    ((item['entry_fee_amount'] ?? item['entry_fee_tzs']) as num).toDouble() > 0
                                        ? '${tr('Weka Dau')}: ${item['entry_fee_amount'] ?? item['entry_fee_tzs']} ${item['currency_code'] ?? 'TZS'}'
                                        : tr('FREE • Hakuna dau'),
                                    style: const TextStyle(fontWeight: FontWeight.w800),
                                  ),
                                ],
                              ),
                            ),
                          if (item['join_code'] != null)
                            LocalizedSelectableText('Code: ${item['join_code']}',
                              style: const TextStyle(color: Color(0xFF86EFAC), fontWeight: FontWeight.bold)),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 13),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: item['status'] == 'open'
                                  ? () => registerForTournament(item['id'].toString())
                                  : null,
                              icon: const Icon(Icons.sports_esports),
                              label: Text(tr('JIUNGE / TUMA OMBI TENA')),
                            ),
                          ),
                          if (item['created_by']?.toString() == Supabase.instance.client.auth.currentUser?.id ||
                              adminGroupIds.contains(item['group_id']?.toString())) ...[
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                                  builder: (_) => AdminTournamentFinancePage(
                                    tournamentId: item['id'].toString(),
                                    tournamentTitle: item['title']?.toString() ?? 'Mashindano',
                                  ),
                                )),
                                icon: const Icon(Icons.tune),
                                label: Text(tr('USIMAMIZI WA MASHINDANO • ADMIN')),
                              ),
                            ),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(builder: (_) => AdminTournamentVerificationsPage(
                                    tournamentId: item['id'].toString(),
                                    tournamentTitle: item['title']?.toString() ?? 'Mashindano',
                                  )),
                                ),
                                icon: const Icon(Icons.admin_panel_settings),
                                label: const Text('ANGALIA MAOMBI YA VERIFY • ADMIN'),
                              ),
                            ),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(builder: (_) => AdminTournamentPrizesPage(
                                    tournamentId: item['id'].toString(),
                                    tournamentTitle: item['title']?.toString() ?? 'Mashindano',
                                  )),
                                ),
                                icon: const Icon(Icons.emoji_events),
                                label: const Text('USIMAMIZI WA ZAWADI • ADMIN'),
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(builder: (_) => TournamentGameResultsPage(
                                  tournamentId: item['id'].toString(),
                                  tournamentTitle: item['title']?.toString() ?? 'Mashindano',
                                )),
                              ),
                              icon: const Icon(Icons.sports_esports),
                              label: Text(tr('MATOKEO NA MAPATO')),
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(builder: (_) => MemberTournamentFinancePage(
                                  tournamentId: item['id'].toString(),
                                  tournamentTitle: item['title']?.toString() ?? 'Mashindano',
                                )),
                              ),
                              icon: const Icon(Icons.account_balance_wallet_outlined),
                              label: Text(tr('TAARIFA ZA FEDHA • MEMBA')),
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: TextButton.icon(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(builder: (_) => TournamentInsightsPage(
                                  tournamentId: item['id'].toString(),
                                  tournamentTitle: item['title']?.toString() ?? 'Mashindano',
                                )),
                              ),
                              icon: const Icon(Icons.leaderboard),
                              label: const Text('RANKINGS NA REPORTS'),
                            ),
                          ),
                          if (adminGroupIds.contains(item['group_id']?.toString()))
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: () => deleteTournament(
                                  item['id'].toString(),
                                  item['title']?.toString() ?? 'Mashindano',
                                ),
                                icon: const Icon(Icons.delete_outline, color: Color(0xFFEF4444)),
                                label: const Text('FUTA MASHINDANO', style: TextStyle(color: Color(0xFFEF4444))),
                              ),
                            ),
                        ],
                      ),
                    ),
                  )).toList(),
                );
              },
            ),
        ],
      ),
    );
  }
}






class GameTrackerPage extends StatefulWidget {
  const GameTrackerPage({super.key});
  @override
  State<GameTrackerPage> createState() => _GameTrackerPageState();
}

class _GameTrackerPageState extends State<GameTrackerPage> {
  late Future<List<Map<String, dynamic>>> _tracker;
  String _filter = 'all';
  String _feeFilter = 'all';
  String _search = '';

  @override
  void initState() {
    super.initState();
    _tracker = _loadTracker();
  }

  Future<List<Map<String, dynamic>>> _loadTracker() async {
    if (!supabaseReady) return [];
    final client = Supabase.instance.client;
    final rows = await client.from('tournaments')
        .select('id,title,game,status,format,game_mode,entry_fee_tzs,entry_fee_amount,currency_code,created_at,group_id,created_by')
        .order('created_at', ascending: false).limit(1000);
    final items = List<Map<String, dynamic>>.from(rows);
    if (items.isEmpty) return items;
    final ids = items.map((e) => e['id'].toString()).toList();
    final creators = items.map((e) => e['created_by']?.toString() ?? '')
        .where((e) => e.isNotEmpty).toSet().toList();
    final groups = items.map((e) => e['group_id']?.toString() ?? '')
        .where((e) => e.isNotEmpty).toSet().toList();
    final matchesByTournament = <String, List<Map<String, dynamic>>>{};
    try {
      final matchRows = await client.from('tournament_matches')
          .select('id,tournament_id,round_name,match_number,scheduled_at,status,score_a,score_b')
          .inFilter('tournament_id', ids).order('scheduled_at').limit(5000);
      for (final raw in matchRows) {
        final match = Map<String, dynamic>.from(raw);
        final tournamentId = match['tournament_id']?.toString();
        if (tournamentId != null) (matchesByTournament[tournamentId] ??= []).add(match);
      }
    } catch (error) {
      debugPrint('Game Tracker matches unavailable: $error');
    }
    final counts = <String, int>{};
    try {
      final regs = await client.from('tournament_registrations')
          .select('tournament_id').inFilter('tournament_id', ids);
      for (final row in regs) {
        final id = row['tournament_id']?.toString();
        if (id != null) counts[id] = (counts[id] ?? 0) + 1;
      }
    } catch (_) {}
    final adminNames = <String, String>{};
    if (creators.isNotEmpty) {
      try {
        final profiles = await client.from('profiles')
            .select('id,display_name').inFilter('id', creators);
        for (final row in profiles) {
          final id = row['id']?.toString();
          final name = row['display_name']?.toString();
          if (id != null && name != null && name.trim().isNotEmpty) adminNames[id] = name.trim();
        }
      } catch (_) {}
    }
    final groupNames = <String, String>{};
    if (groups.isNotEmpty) {
      try {
        final groupRows = await client.from('groups').select('id,name').inFilter('id', groups);
        for (final row in groupRows) {
          final id = row['id']?.toString();
          if (id != null) groupNames[id] = row['name']?.toString() ?? '';
        }
      } catch (_) {}
    }
    for (final item in items) {
      final id = item['id'].toString();
      final creator = item['created_by']?.toString() ?? '';
      final group = item['group_id']?.toString() ?? '';
      item['tracker_player_count'] = counts[id] ?? 0;
      item['tracker_admin_name'] = adminNames[creator] ?? tr('Admin');
      item['tracker_group_name'] = groupNames[group] ?? '';
      item['tracker_matches'] = matchesByTournament[id] ?? <Map<String, dynamic>>[];
    }
    return items;
  }

  Future<void> _refresh() async {
    final next = _loadTracker();
    setState(() => _tracker = next);
    await next;
  }

  String _matchStatusKey(Map<String, dynamic> match) {
    final s = (match['status'] ?? '').toString().toLowerCase().trim();
    if (['live', 'ongoing', 'in_progress', 'started', 'playing'].contains(s)) return 'ongoing';
    if (['completed', 'complete', 'finished', 'closed', 'ended'].contains(s)) return 'completed';
    if (['cancelled', 'canceled', 'stopped', 'suspended'].contains(s)) return 'cancelled';
    return 'upcoming';
  }

  String _statusKey(String? value, [List<Map<String, dynamic>> matches = const []]) {
    final s = (value ?? '').toLowerCase().trim();
    final matchStatuses = matches.map(_matchStatusKey).toList();
    if (['live', 'ongoing', 'in_progress', 'started'].contains(s) || matchStatuses.contains('ongoing')) return 'ongoing';
    if (['completed', 'complete', 'finished', 'closed'].contains(s) ||
        (matchStatuses.isNotEmpty && matchStatuses.every((v) => v == 'completed'))) return 'completed';
    if (['cancelled', 'canceled', 'stopped', 'suspended'].contains(s)) return 'cancelled';
    return 'upcoming';
  }

  String _statusLabel(String key) {
    if (key == 'ongoing') return tr('Live');
    if (key == 'completed') return tr('Zilizomalizika');
    if (key == 'cancelled') return tr('Yaliyositishwa');
    return tr('Yajayo');
  }

  String _matchDateLabel(Map<String, dynamic> match) {
    final date = DateTime.tryParse(match['scheduled_at']?.toString() ?? '')?.toLocal();
    if (date == null) return tr('Muda haujapangwa');
    return date.day.toString().padLeft(2, '0') + '/' + date.month.toString().padLeft(2, '0') + '/' +
        date.year.toString() + ' • ' + date.hour.toString().padLeft(2, '0') + ':' + date.minute.toString().padLeft(2, '0');
  }

  @override
  Widget build(BuildContext context) => Container(
    color: Colors.black,
    child: RefreshIndicator(
    onRefresh: _refresh,
    child: FutureBuilder<List<Map<String, dynamic>>>(
      future: _tracker,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) return ListView(children: [
          Padding(padding: const EdgeInsets.all(24),
            child: Text(tr('Tracker imeshindwa kupakia') + ': ' + snapshot.error.toString())),
        ]);
        final all = snapshot.data ?? [];
        final totals = <String, int>{'all': all.length, 'upcoming': 0, 'ongoing': 0, 'completed': 0, 'cancelled': 0, 'paid': 0, 'free': 0};
        for (final item in all) {
          final matches = List<Map<String, dynamic>>.from(item['tracker_matches'] ?? []);
          final key = _statusKey(item['status']?.toString(), matches);
          totals[key] = (totals[key] ?? 0) + 1;
          final fee = (item['entry_fee_amount'] as num?)?.toDouble() ?? (item['entry_fee_tzs'] as num?)?.toDouble() ?? 0;
          totals[fee > 0 ? 'paid' : 'free'] = (totals[fee > 0 ? 'paid' : 'free'] ?? 0) + 1;
        }
        final needle = _search.trim().toLowerCase();
        final visible = all.where((item) {
          final matches = List<Map<String, dynamic>>.from(item['tracker_matches'] ?? []);
          final status = _statusKey(item['status']?.toString(), matches);
          final fee = (item['entry_fee_tzs'] as num?)?.toDouble() ?? 0;
          final searchable = [item['title'], item['game'], item['tracker_admin_name'],
            item['tracker_group_name'], item['status'],
            ...matches.map((m) => '${m['round_name'] ?? ''} ${m['match_number'] ?? ''} ${m['status'] ?? ''}')].join(' ').toLowerCase();
          final feeMatches = _feeFilter == 'all' || (_feeFilter == 'paid' && fee > 0) || (_feeFilter == 'free' && fee <= 0);
          return (_filter == 'all' || _filter == status) && feeMatches &&
              (needle.isEmpty || searchable.contains(needle));
        }).toList();
        return DefaultTextStyle.merge(
          style: const TextStyle(color: Colors.white, decoration: TextDecoration.none),
          child: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 28), children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: const LinearGradient(
                begin: Alignment.topLeft, end: Alignment.bottomRight,
                colors: [Color(0xFF111111), Color(0xFF080808), Colors.black]),
              border: Border.all(color: const Color(0xFF22C55E).withOpacity(.35)),
              boxShadow: [BoxShadow(color: const Color(0xFF16A34A).withOpacity(.14), blurRadius: 22, offset: const Offset(0, 8))],
            ),
            child: Row(children: [
              Container(width: 48, height: 48,
                decoration: BoxDecoration(color: const Color(0xFF16A34A).withOpacity(.16), borderRadius: BorderRadius.circular(15)),
                child: const Icon(Icons.query_stats_rounded, color: Color(0xFF22C55E), size: 28)),
              const SizedBox(width: 13),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('GAME TRACKER'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, letterSpacing: .5)),
              ])),
              IconButton(onPressed: _refresh,
                icon: const Icon(Icons.refresh_rounded, color: Colors.white)),
            ]),
          ),
          const SizedBox(height: 16),
          GridView.count(crossAxisCount: 2, shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 9,
            crossAxisSpacing: 9, childAspectRatio: 2.25, children: [
              _summary(tr('Zote'), totals['all']!, Icons.sports_esports),
              _summary(tr('Live'), totals['ongoing']!, Icons.play_circle_outline),
              _summary(tr('Yajayo'), totals['upcoming']!, Icons.event),
              _summary(tr('Zilizomalizika'), totals['completed']!, Icons.task_alt),
            ]),
          const SizedBox(height: 14),
          TextField(onChanged: (v) => setState(() => _search = v),
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              filled: true, fillColor: const Color(0xFF15171D),
              prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF22C55E)),
              hintText: tr('Tafuta mchezo, mashindano, mechi au Admin'),
              hintStyle: const TextStyle(color: Colors.white54),
              contentPadding: const EdgeInsets.symmetric(vertical: 15, horizontal: 14),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15),
                borderSide: BorderSide(color: Colors.white.withOpacity(.10))),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15),
                borderSide: const BorderSide(color: Color(0xFF22C55E), width: 1.4)),
            )),
          const SizedBox(height: 10),
          Wrap(spacing: 7, runSpacing: 7, children: [
            _chip('all', tr('Zote'), totals['all']!),
            _chip('ongoing', tr('Live'), totals['ongoing']!),
            _chip('upcoming', tr('Yajayo'), totals['upcoming']!),
            _chip('completed', tr('Zilizomalizika'), totals['completed']!),
            _chip('cancelled', tr('Yaliyositishwa'), totals['cancelled']!),
          ]),
          const SizedBox(height: 12),
          Wrap(spacing: 7, runSpacing: 7, children: [
            _feeChip('all', tr('Dau zote'), totals['all']!),
            _feeChip('paid', tr('Zenye dau'), totals['paid']!),
            _feeChip('free', tr('Bila dau'), totals['free']!),
          ]),
          const SizedBox(height: 12),
          if (visible.isEmpty) Card(child: Padding(padding: const EdgeInsets.all(22),
            child: Center(child: Text(tr('Hakuna mashindano au mechi zinazolingana na vichujio.'))))),
          ...visible.map((item) {
            final matches = List<Map<String, dynamic>>.from(item['tracker_matches'] ?? []);
            final status = _statusKey(item['status']?.toString(), matches);
            final fee = (item['entry_fee_amount'] as num?)?.toDouble() ?? (item['entry_fee_tzs'] as num?)?.toDouble() ?? 0;
            final date = DateTime.tryParse(item['created_at']?.toString() ?? '')?.toLocal();
            final dateText = date == null ? '' :
              date.day.toString().padLeft(2, '0') + '/' +
              date.month.toString().padLeft(2, '0') + '/' + date.year.toString();
            return Container(
              margin: const EdgeInsets.only(bottom: 13),
              decoration: BoxDecoration(
                color: const Color(0xFF111318),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white.withOpacity(.10)),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(.28), blurRadius: 14, offset: const Offset(0, 6))],
              ),
              child: Padding(padding: const EdgeInsets.all(15),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Icon(Icons.emoji_events, color: Color(0xFFF97316)),
                    const SizedBox(width: 8),
                    Expanded(child: Text(
                      item['title']?.toString() ?? tr('Mashindano'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 16, height: 1.2),
                    )),
                    const SizedBox(width: 6),
                    Chip(
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      backgroundColor: const Color(0xFF15803D),
                      side: BorderSide(color: const Color(0xFF22C55E)),
                      label: Text(_statusLabel(status),
                        style: const TextStyle(color: Colors.white, fontSize: 11, height: 1.1, fontWeight: FontWeight.w700)),
                    ),
                  ]),
                  const SizedBox(height: 7),
                  Text(
                    (item['game']?.toString() ?? tr('Mchezo')) + ' • ' +
                    (item['game_mode']?.toString() ?? tr('Solo')) + ' • ' +
                    (item['format']?.toString() ?? ''),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, height: 1.2, color: Colors.white70),
                  ),
                  const SizedBox(height: 7),
                  Wrap(spacing: 14, runSpacing: 7, children: [
                    _detail(Icons.admin_panel_settings_outlined,
                      tr('Admin') + ': ' + item['tracker_admin_name'].toString()),
                    if ((item['tracker_group_name']?.toString() ?? '').isNotEmpty)
                      _detail(Icons.groups_outlined, tr('Group') + ': ' + item['tracker_group_name'].toString()),
                    _detail(Icons.people_outline, tr('Washiriki') + ': ' + item['tracker_player_count'].toString()),
                    _detail(Icons.calendar_today_outlined, dateText),
                    _detail(Icons.confirmation_number_outlined, fee > 0 ? tr('Dau') + ': ' + fee.toString() + ' ' + (item['currency_code']?.toString() ?? 'TZS') : tr('Bila dau')),
                  ]),
                  if (matches.isNotEmpty) ...[
                    const Divider(height: 22),
                    Text(tr('MECHI ZOTE') + ' (${matches.length})', style: const TextStyle(fontWeight: FontWeight.w900)),
                    const SizedBox(height: 5),
                    ...matches.map((match) {
                      final matchStatus = _matchStatusKey(match);
                      final scoreA = match['score_a']?.toString();
                      final scoreB = match['score_b']?.toString();
                      final score = scoreA == null || scoreB == null ? '' : ' • $scoreA : $scoreB';
                      final round = (match['round_name']?.toString() ?? '').trim();
                      final number = match['match_number']?.toString() ?? '';
                      final matchTitle = (round.isEmpty ? tr('Mechi') : round) + (number.isEmpty ? '' : ' #$number');
                      return Padding(padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Icon(matchStatus == 'ongoing' ? Icons.play_circle_fill : matchStatus == 'completed' ? Icons.check_circle : Icons.sports_esports,
                            size: 18, color: const Color(0xFF22C55E)),
                          const SizedBox(width: 8),
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(matchTitle, style: const TextStyle(fontWeight: FontWeight.w700)),
                            Text(_matchDateLabel(match) + score, style: const TextStyle(fontSize: 12, color: Colors.white70)),
                          ])),
                          const SizedBox(width: 6),
                          Text(_statusLabel(matchStatus), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                        ]));
                    }),
                  ] else
                    Padding(padding: const EdgeInsets.only(top: 8),
                      child: Text(tr('Bado hakuna mechi zilizopangwa.'), style: const TextStyle(color: Colors.white60, fontSize: 12))),
                  const SizedBox(height: 10),
                  SizedBox(width: double.infinity, child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => TournamentMatchRoomPage(
                        tournamentId: item['id'].toString(),
                        tournamentTitle: item['title']?.toString() ?? tr('Mashindano')))),
                    icon: const Icon(Icons.open_in_new), label: Text(tr('Fungua mashindano')))),
                ])));
          }),
          const SizedBox(height: 24),
        ]));
      },
    ),
  ));

  Widget _summary(String label, int count, IconData icon) => Container(
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: const Color(0xFF15171D),
      borderRadius: BorderRadius.circular(17),
      border: Border.all(color: Colors.white.withOpacity(.09)),
      gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
        colors: [Color(0xFF1B1E26), Color(0xFF101115)]),
    ),
    child: Row(children: [
      Container(width: 38, height: 38,
        decoration: BoxDecoration(color: const Color(0xFF22C55E).withOpacity(.14), borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, color: const Color(0xFF22C55E), size: 21)),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(count.toString(), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900, height: 1.1)),
          const SizedBox(height: 3),
          Text(label, maxLines: 1, overflow: material.TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: Colors.white70)),
        ])),
    ]),
  );

  Widget _chip(String value, String label, int count) => ChoiceChip(
    label: Text(label + ' (' + count.toString() + ')',
      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
    selected: _filter == value,
    selectedColor: const Color(0xFF15803D),
    backgroundColor: const Color(0xFF101010),
    side: BorderSide(color: const Color(0xFF22C55E).withOpacity(.45)),
    checkmarkColor: Colors.white,
    onSelected: (_) => setState(() => _filter = value));

  Widget _feeChip(String value, String label, int count) => ChoiceChip(
    label: Text(label + ' (' + count.toString() + ')',
      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
    selected: _feeFilter == value,
    selectedColor: const Color(0xFF15803D),
    backgroundColor: const Color(0xFF101010),
    side: BorderSide(color: const Color(0xFF22C55E).withOpacity(.45)),
    checkmarkColor: Colors.white,
    onSelected: (_) => setState(() => _feeFilter = value));

  Widget _detail(IconData icon, String value) => Row(mainAxisSize: MainAxisSize.min, children: [
    Icon(icon, size: 15, color: Colors.white60), const SizedBox(width: 5),
    Text(value, style: const TextStyle(fontSize: 12, color: Colors.white70)),
  ]);
}

class MemberTournamentFinancePage extends StatefulWidget {
  const MemberTournamentFinancePage({super.key, required this.tournamentId, required this.tournamentTitle});
  final String tournamentId;
  final String tournamentTitle;
  @override
  State<MemberTournamentFinancePage> createState() => _MemberTournamentFinancePageState();
}

class _MemberTournamentFinancePageState extends State<MemberTournamentFinancePage> {
  late Future<Map<String, dynamic>> finance;
  @override
  void initState() { super.initState(); finance = _loadFinance(); }

  Future<Map<String, dynamic>> _loadFinance() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) throw Exception(tr('Ingia kwenye akaunti kwanza.'));
    final registration = await client.from('tournament_registrations').select('id')
      .eq('tournament_id', widget.tournamentId).eq('player_id', user.id).maybeSingle();
    if (registration == null) {
      throw Exception(tr('Taarifa hizi zinaonekana kwa memba aliyejiunga na mashindano haya pekee.'));
    }

    final tournament = await client.from('tournaments').select('created_by,group_id,entry_fee_tzs,entry_fee_amount,currency_code')
      .eq('id', widget.tournamentId).single();
    final prizeRows = await client.from('tournament_prizes')
      .select('id,title,prize_type,amount,amount_tzs,uc_amount,game_player_id,fulfillment_reference,currency_code,winner_name,fulfillment_status')
      .eq('tournament_id', widget.tournamentId).order('created_at');
    final registrations = await client.from('tournament_registrations').select('id')
      .eq('tournament_id', widget.tournamentId);
    final financialRows = registration == null ? <Map<String, dynamic>>[] :
      List<Map<String, dynamic>>.from(await client.from('tournament_financial_entries')
        .select('entry_type,title,description,amount,currency_code,created_at')
        .eq('tournament_id', widget.tournamentId).order('created_at', ascending: false));

    final adminIds = <String>{};
    final creatorId = tournament['created_by']?.toString();
    if (creatorId != null && creatorId.isNotEmpty) adminIds.add(creatorId);
    final groupId = tournament['group_id']?.toString();
    if (groupId != null && groupId.isNotEmpty) {
      try {
        final admins = await client.from('group_members').select('user_id')
          .eq('group_id', groupId).inFilter('role', ['owner', 'admin']);
        for (final row in admins) {
          final id = row['user_id']?.toString();
          if (id != null && id.isNotEmpty) adminIds.add(id);
        }
      } catch (_) {}
    }

    List<Map<String, dynamic>> accounts = [];
    if (adminIds.isNotEmpty) {
      final rows = await client.from('tournament_admin_payment_accounts')
        .select('payment_type,provider_name,account_holder,account_number,phone_number')
        .inFilter('admin_user_id', adminIds.toList()).eq('is_active', true);
      accounts = List<Map<String, dynamic>>.from(rows);
    }
    List<Map<String, dynamic>> payouts = [];
    try {
      final rows = await client.from('tournament_prize_payouts')
        .select('prize_id,winner_name,amount,currency_code,payment_method,transaction_reference,status,paid_at')
        .eq('tournament_id', widget.tournamentId).eq('status', 'paid').order('paid_at', ascending: false);
      payouts = List<Map<String, dynamic>>.from(rows);
    } catch (_) {}

    final fee = (tournament['entry_fee_amount'] as num?)?.toDouble() ?? (tournament['entry_fee_tzs'] as num?)?.toDouble() ?? 0;
    final currencyCode = tournament['currency_code']?.toString() ?? 'TZS';
    final prizeList = List<Map<String, dynamic>>.from(prizeRows);
    final prizeTotal = prizeList.where((row) => (row['currency_code']?.toString() ?? 'TZS') == currencyCode).fold<double>(0, (sum, row) =>
      sum + ((row['amount'] as num?)?.toDouble() ?? (row['amount_tzs'] as num?)?.toDouble() ?? 0));
    return {
      'fee': fee, 'currency_code': currencyCode, 'registration_count': registrations.length,
      'estimated_collection': fee * registrations.length,
      'prizes': prizeList, 'prize_total': prizeTotal,
      'accounts': accounts, 'payouts': payouts,
      'financial_entries': List<Map<String, dynamic>>.from(financialRows),
    };
  }

  String _money(dynamic value, [String code = 'TZS']) {
    final amount = (value as num?)?.toDouble() ?? 0;
    final formatted = amount == amount.roundToDouble()
        ? amount.toStringAsFixed(0)
        : amount.toStringAsFixed(2);
    return '$formatted $code';
  }

  Widget _tile(String label, String value, IconData icon) => Card(
    child: ListTile(leading: Icon(icon), title: Text(label),
      subtitle: Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17))),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr('TAARIFA ZA FEDHA'))),
    body: FutureBuilder<Map<String, dynamic>>(
      future: finance,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return Center(child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(tr('Taarifa hazijapatikana') + ': ' + snapshot.error.toString(), textAlign: TextAlign.center),
        ));
        final data = snapshot.data!;
        final prizes = data['prizes'] as List<Map<String, dynamic>>;
        final accounts = data['accounts'] as List<Map<String, dynamic>>;
        final payouts = data['payouts'] as List<Map<String, dynamic>>;
        return ListView(padding: const EdgeInsets.all(16), children: [
          Text(widget.tournamentTitle, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(tr('TAARIFA ZA KUANGALIA PEKEE'), style: const TextStyle(fontWeight: FontWeight.bold)),
          _tile(tr('Ada ya kuingia'), _money(data['fee'], data['currency_code']?.toString() ?? 'TZS'), Icons.confirmation_number_outlined),
          _tile(tr('Sarafu ya mashindano'), data['currency_code']?.toString() ?? 'TZS', Icons.currency_exchange),
          _tile(tr('Washiriki waliosajiliwa'), data['registration_count'].toString(), Icons.groups_outlined),
          _tile(tr('Makusanyo yanayotarajiwa (kadirio)'), _money(data['estimated_collection'], data['currency_code']?.toString() ?? 'TZS'), Icons.account_balance_wallet_outlined),
          _tile(tr('Jumla ya zawadi zilizotengwa'), _money(data['prize_total'], data['currency_code']?.toString() ?? 'TZS'), Icons.emoji_events_outlined),
          const SizedBox(height: 16),
          Text(tr('BAJETI, MAPATO NA MATUMIZI'), style: Theme.of(context).textTheme.titleMedium),
          if ((data['financial_entries'] as List<Map<String, dynamic>>).isEmpty)
            Text(tr('Admin bado hajaweka taarifa za bajeti au mapato.')),
          ...((data['financial_entries'] as List<Map<String, dynamic>>).map((entry) => Card(
            child: ListTile(
              leading: Icon(entry['entry_type'] == 'income' ? Icons.trending_up :
                entry['entry_type'] == 'expense' ? Icons.trending_down :
                entry['entry_type'] == 'prize' ? Icons.emoji_events : Icons.account_balance_wallet),
              title: Text(entry['title']?.toString() ?? ''),
              subtitle: Text((entry['description']?.toString() ?? '') + '\n' +
                tr(entry['entry_type'] == 'budget' ? 'Bajeti' : entry['entry_type'] == 'income' ? 'Mapato' : entry['entry_type'] == 'expense' ? 'Matumizi' : 'Zawadi') + ' • ' +
                (entry['created_at']?.toString() ?? '')),
              trailing: Text((entry['amount']?.toString() ?? '0') + ' ' + (entry['currency_code']?.toString() ?? 'TZS')),
            ),
          ))),
          const SizedBox(height: 16),
          Text(tr('AKAUNTI YA MALIPO YA ADMIN'), style: Theme.of(context).textTheme.titleMedium),
          if (accounts.isEmpty) Text(tr('Admin bado hajaweka akaunti ya malipo.')),
          ...accounts.map((account) => Card(child: ListTile(
            leading: const Icon(Icons.account_balance),
            title: Text(account['provider_name']?.toString() ?? ''),
            subtitle: Text([
              account['account_holder']?.toString() ?? '',
              account['account_number']?.toString() ?? '',
              account['phone_number']?.toString() ?? '',
              account['payment_type'] == 'bank' ? tr('Benki') : tr('Malipo ya simu'),
            ].where((v) => v.trim().isNotEmpty).join('\n')),
          ))),
          const SizedBox(height: 16),
          Text(tr('ZAWADI ZA MASHINDANO'), style: Theme.of(context).textTheme.titleMedium),
          if (prizes.isEmpty) Text(tr('Hakuna zawadi zilizowekwa bado.')),
          ...prizes.map((prize) => Card(child: ListTile(
            leading: const Icon(Icons.emoji_events),
            title: Text(prize['title']?.toString() ?? ''),
            subtitle: Text([
              if ((prize['winner_name']?.toString() ?? '').isNotEmpty) tr('Mshindi') + ': ' + prize['winner_name'].toString(),
              if (prize['prize_type'] == 'cash') tr('Kiasi') + ': ' + _money(prize['amount'] ?? prize['amount_tzs'], prize['currency_code']?.toString() ?? data['currency_code']?.toString() ?? 'TZS'),
              if (prize['prize_type'] == 'uc') _ucPrizeText('uc_amount') + ': ' + (prize['uc_amount']?.toString() ?? '0') + ' UC',
              if (prize['prize_type'] == 'uc' && (prize['game_player_id']?.toString() ?? '').isNotEmpty) _ucPrizeText('pubg_id') + ': ' + prize['game_player_id'].toString(),
              if (prize['prize_type'] == 'uc' && (prize['fulfillment_reference']?.toString() ?? '').isNotEmpty) _ucPrizeText('uc_delivered') + ': ' + prize['fulfillment_reference'].toString(),
              tr('Hali') + ': ' + (prize['fulfillment_status']?.toString() ?? tr('Inasubiri')),
            ].join('\n')),
          ))),
          const SizedBox(height: 16),
          Text(tr('HISTORIA YA ZAWADI ZILIZOLIPWA'), style: Theme.of(context).textTheme.titleMedium),
          if (payouts.isEmpty) Text(tr('Hakuna malipo ya zawadi yaliyorekodiwa bado.')),
          ...payouts.map((payout) => Card(child: ListTile(
            leading: const Icon(Icons.verified_outlined),
            title: Text(payout['winner_name'].toString() + ' • ' + payout['amount'].toString() + ' ' + payout['currency_code'].toString()),
            subtitle: Text(tr('Njia') + ': ' + payout['payment_method'].toString() + '\n' + tr('Rejea') + ': ' + payout['transaction_reference'].toString()),
          ))),
          const SizedBox(height: 20),
          Text(tr('Huu ni ukurasa wa kuangalia tu. Memba hawezi kuongeza, kubadilisha, kufuta au kurekodi taarifa za fedha.'),
            textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).colorScheme.secondary)),
        ]);
      },
    ),
  );
}


class AdminWalletPage extends StatefulWidget {
  const AdminWalletPage({super.key});
  @override
  State<AdminWalletPage> createState() => _AdminWalletPageState();
}

class _AdminWalletPageState extends State<AdminWalletPage> {
  late Future<Map<String, dynamic>> walletData;
  int _selectedCommission = 0;
  bool _savingCommission = false;

  @override
  void initState() {
    super.initState();
    walletData = _loadWallet();
  }

  Future<Map<String, dynamic>> _loadWallet() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) throw Exception(tr('Ingia kwanza.'));
    final accounts = await client.from('wallet_accounts')
        .select('id,account_type,currency_code')
        .eq('user_id', user.id)
        .order('created_at');
    final accountRows = List<Map<String, dynamic>>.from(accounts);
    final settings = await client.from('platform_wallet_settings')
        .select('owner_user_id,commission_bps').eq('id', true).maybeSingle();
    final isOwner = settings != null && settings['owner_user_id']?.toString() == user.id;
    final configuredRate = (settings?['commission_bps'] as num?)?.toInt();
    if (configuredRate != null) _selectedCommission = configuredRate ~/ 100;
    if (accountRows.isEmpty) {
      return {'accounts': <Map<String, dynamic>>[], 'ledger': <Map<String, dynamic>>[], 'balance': 0,
        'is_owner': isOwner, 'commission_bps': configuredRate};
    }
    final ids = accountRows.map((a) => a['id'].toString()).toList();
    final ledger = await client.from('wallet_ledger')
        .select('id,wallet_account_id,entry_type,source_type,amount_minor,currency_code,description,created_at')
        .inFilter('wallet_account_id', ids)
        .order('created_at', ascending: false)
        .limit(100);
    var balance = 0;
    for (final row in ledger) {
      final amount = (row['amount_minor'] as num?)?.toInt() ?? 0;
      balance += row['entry_type'] == 'credit' ? amount : -amount;
    }
    return {
      'accounts': accountRows,
      'ledger': List<Map<String, dynamic>>.from(ledger),
      'balance': balance,
      'is_owner': isOwner,
      'commission_bps': configuredRate,
    };
  }

  String _money(dynamic amount) {
    final value = (amount as num?)?.toInt() ?? 0;
    return 'TZS ' + value.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (m) => ',',
    );
  }

  Future<void> _saveCommission() async {
    setState(() => _savingCommission = true);
    try {
      await Supabase.instance.client.rpc('set_platform_commission_bps', params: {
        'p_commission_bps': _selectedCommission * 100,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('commission_updated'))),
      );
      setState(() => walletData = _loadWallet());
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${tr('wallet_load_error')}: $error')),
      );
    } finally {
      if (mounted) setState(() => _savingCommission = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('wallet_dashboard')),
        actions: [
          IconButton(
            tooltip: tr('wallet_refresh'),
            onPressed: () => setState(() => walletData = _loadWallet()),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: walletData,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(tr('wallet_load_error') + ': ${snapshot.error}'),
            ));
          }
          final data = snapshot.data ?? {};
          final balance = (data['balance'] as num?)?.toInt() ?? 0;
          final accounts = List<Map<String, dynamic>>.from(data['accounts'] ?? []);
          final ledger = List<Map<String, dynamic>>.from(data['ledger'] ?? []);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(accounts.any((a) => a['account_type'] == 'owner') ? tr('owner_wallet') : tr('admin_wallet'), style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 12),
                    Text(_money(balance), style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: const Color(0xFF16A34A), fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Text(tr('available_balance')),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              if (data['is_owner'] == true) ...[
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr('owner_commission_title'), style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 8),
                      if (data['commission_bps'] == null)
                        Text(tr('commission_not_set')),
                      Text('${tr('commission_percent')}: $_selectedCommission%'),
                      Slider(
                        value: _selectedCommission.toDouble().clamp(0, 30).toDouble(),
                        min: 0, max: 30, divisions: 30,
                        label: '$_selectedCommission%',
                        onChanged: _savingCommission ? null : (value) =>
                          setState(() => _selectedCommission = value.round()),
                      ),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _savingCommission ? null : _saveCommission,
                          child: _savingCommission
                              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                              : Text(tr('save_commission')),
                        ),
                      ),
                    ]),
                  ),
                ),
              ],
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AdminPayBillAccountsPage()),
                  ),
                  icon: const Icon(Icons.account_balance),
                  label: Text(tr('paybill_accounts')),
                ),
              ),
              const SizedBox(height: 12),
              Text(tr('wallet_security_note'), style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 16),
              Text(tr('transaction_history'), style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              if (accounts.isEmpty || ledger.isEmpty)
                Card(child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Center(child: Text(tr('no_wallet_yet'))),
                ))
              else
                ...ledger.map((row) {
                  final credit = row['entry_type'] == 'credit';
                  final amount = (row['amount_minor'] as num?)?.toInt() ?? 0;
                  final date = DateTime.tryParse(row['created_at']?.toString() ?? '')?.toLocal();
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        child: Icon(credit ? Icons.arrow_downward : Icons.arrow_upward,
                          color: credit ? const Color(0xFF16A34A) : const Color(0xFFDC2626)),
                      ),
                      title: Text(row['description']?.toString() ?? (credit ? tr('ledger_credit') : tr('ledger_debit'))),
                      subtitle: Text(date == null ? '' : date.toString()),
                      trailing: Text((credit ? '+' : '-') + _money(amount),
                        style: TextStyle(fontWeight: FontWeight.bold,
                          color: credit ? const Color(0xFF16A34A) : const Color(0xFFDC2626))),
                    ),
                  );
                }),
            ],
          );
        },
      ),
    );
  }
}


class AdminPayBillAccountsPage extends StatefulWidget {
  const AdminPayBillAccountsPage({super.key});
  @override
  State<AdminPayBillAccountsPage> createState() => _AdminPayBillAccountsPageState();
}

class _AdminPayBillAccountsPageState extends State<AdminPayBillAccountsPage> {
  final _formKey = GlobalKey<FormState>();
  final _business = TextEditingController();
  final _number = TextEditingController();
  final _reference = TextEditingController();
  final _label = TextEditingController();
  String _provider = 'vodacom_mpesa';
  bool _saving = false;
  late Future<List<Map<String, dynamic>>> _accounts;

  @override
  void initState() {
    super.initState();
    _accounts = _loadAccounts();
  }

  @override
  void dispose() {
    _business.dispose();
    _number.dispose();
    _reference.dispose();
    _label.dispose();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _loadAccounts() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) throw Exception(tr('Ingia kwanza.'));
    final rows = await Supabase.instance.client
        .from('admin_paybill_accounts')
        .select('id,provider,business_name,paybill_number,account_reference,display_label,verification_status,created_at')
        .eq('admin_user_id', user.id)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  String _providerName(String provider) {
    switch (provider) {
      case 'vodacom_mpesa': return tr('provider_vodacom');
      case 'airtel_money': return tr('provider_airtel');
      case 'mixx_yas': return tr('provider_mixx');
      case 'halopesa': return tr('provider_halo');
      default: return tr('provider_other');
    }
  }

  String _statusName(String status) {
    switch (status) {
      case 'verified': return tr('paybill_verified');
      case 'rejected': return tr('paybill_rejected');
      case 'suspended': return tr('paybill_suspended');
      default: return tr('paybill_pending');
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    setState(() => _saving = true);
    try {
      await Supabase.instance.client.from('admin_paybill_accounts').insert({
        'admin_user_id': user.id,
        'provider': _provider,
        'business_name': _business.text.trim(),
        'paybill_number': _number.text.trim(),
        'account_reference': _reference.text.trim().isEmpty ? null : _reference.text.trim(),
        'display_label': _label.text.trim().isEmpty ? null : _label.text.trim(),
        'verification_status': 'pending',
      });
      _business.clear();
      _number.clear();
      _reference.clear();
      _label.clear();
      if (!mounted) return;
      setState(() => _accounts = _loadAccounts());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('paybill_saved'))),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${tr('wallet_load_error')}: $error')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('paybill_accounts'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(child: Padding(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(tr('add_paybill'), style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                Text(tr('paybill_notice'), style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _provider,
                  decoration: InputDecoration(labelText: tr('paybill_provider'), border: const OutlineInputBorder()),
                  items: [
                    DropdownMenuItem(value: 'vodacom_mpesa', child: Text(tr('provider_vodacom'))),
                    DropdownMenuItem(value: 'airtel_money', child: Text(tr('provider_airtel'))),
                    DropdownMenuItem(value: 'mixx_yas', child: Text(tr('provider_mixx'))),
                    DropdownMenuItem(value: 'halopesa', child: Text(tr('provider_halo'))),
                    DropdownMenuItem(value: 'other', child: Text(tr('provider_other'))),
                  ],
                  onChanged: _saving ? null : (value) { if (value != null) setState(() => _provider = value); },
                ),
                const SizedBox(height: 12),
                TextFormField(controller: _business, decoration: InputDecoration(labelText: tr('paybill_business'), border: const OutlineInputBorder()), validator: (v) => (v == null || v.trim().isEmpty) ? tr('Weka jina la biashara') : null),
                const SizedBox(height: 12),
                TextFormField(controller: _number, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('paybill_number'), border: const OutlineInputBorder()), validator: (v) => (v == null || v.trim().isEmpty) ? tr('Weka namba ya PayBill') : null),
                const SizedBox(height: 12),
                TextFormField(controller: _reference, decoration: InputDecoration(labelText: tr('paybill_reference'), border: const OutlineInputBorder())),
                const SizedBox(height: 12),
                TextFormField(controller: _label, decoration: InputDecoration(labelText: tr('paybill_label'), border: const OutlineInputBorder())),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _saving ? null : _submit,
                  icon: _saving ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.save),
                  label: Text(tr('save_paybill')),
                ),
              ]),
            ),
          )),
          const SizedBox(height: 18),
          Text(tr('paybill_accounts'), style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _accounts,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
              if (snapshot.hasError) return Text('${tr('wallet_load_error')}: ${snapshot.error}');
              final rows = snapshot.data ?? [];
              if (rows.isEmpty) return Card(child: Padding(
                padding: const EdgeInsets.all(18),
                child: Text(tr('no_paybill')),
              ));
              return Column(
                children: rows.map((row) {
                  final status = row['verification_status']?.toString() ?? 'pending';
                  final provider = _providerName(row['provider']?.toString() ?? '');
                  final businessName = row['business_name']?.toString() ?? '';
                  final paybillNumber = row['paybill_number']?.toString() ?? '';
                  final displayLabel = row['display_label']?.toString().trim() ?? '';
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const CircleAvatar(
                                child: Icon(Icons.account_balance_wallet),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  businessName.isEmpty ? provider : businessName,
                                  style: Theme.of(context).textTheme.titleMedium,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Chip(label: Text(_statusName(status))),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(provider, maxLines: 1, overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 4),
                          SelectableText(
                            paybillNumber,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          if (displayLabel.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(displayLabel, maxLines: 2, overflow: TextOverflow.ellipsis),
                          ],
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

class AdminTournamentPaymentsPage extends StatefulWidget {
  const AdminTournamentPaymentsPage({
    super.key,
    required this.tournamentId,
    required this.tournamentTitle,
    required this.entryFeeTzs,
  });

  final String tournamentId;
  final String tournamentTitle;
  final int entryFeeTzs;

  @override
  State<AdminTournamentPaymentsPage> createState() => _AdminTournamentPaymentsPageState();
}

class _AdminTournamentPaymentsPageState extends State<AdminTournamentPaymentsPage> {
  late Future<List<Map<String, dynamic>>> paymentRows;
  final Set<String> approving = {};
  int registeredCount = 0;

  @override
  void initState() {
    super.initState();
    paymentRows = loadPayments();
  }

  Future<List<Map<String, dynamic>>> loadPayments() async {
    final rows = await Supabase.instance.client
        .from('payment_intents')
        .select('id,user_id,status,provider,amount_minor,paid_amount,provider_status,customer_phone,created_at')
        .eq('tournament_id', widget.tournamentId)
        .order('created_at', ascending: false);
    final payments = List<Map<String, dynamic>>.from(rows);
    final registrations = await Supabase.instance.client
        .from('tournament_registrations')
        .select('id')
        .eq('tournament_id', widget.tournamentId);
    if (mounted) setState(() => registeredCount = (registrations as List).length);
    final userIds = payments.map((row) => row['user_id'].toString()).toSet().toList();
    if (userIds.isNotEmpty) {
      final profiles = await Supabase.instance.client
          .from('profiles')
          .select('id,display_name')
          .inFilter('id', userIds);
      final names = <String, String>{
        for (final profile in profiles)
          profile['id'].toString(): (profile['display_name']?.toString().trim().isNotEmpty ?? false)
              ? profile['display_name'].toString()
              : 'Mchezaji',
      };
      for (final payment in payments) {
        payment['player_name'] = names[payment['user_id'].toString()] ?? 'Mchezaji';
      }
    }
    return payments;
  }

  Future<void> refreshPayments() async {
    setState(() => paymentRows = loadPayments());
    await paymentRows;
  }

  Future<void> approvePayment(Map<String, dynamic> payment) async {
    final id = payment['id'].toString();
    final status = payment['status']?.toString();
    if (status != 'pending' && status != 'processing') {
      showMessage('Malipo hayawezi kuthibitishwa katika hali hii.');
      return;
    }
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('THIBITISHA MALIPO'),
        content: Text(
          'Je, umepokea na kuthibitisha TSh ' + widget.entryFeeTzs.toString() +
          ' kutoka kwa mchezaji ' + payment['user_id'].toString().substring(0, 8) +
          '...? Thibitisha tu baada ya kuona muamala halisi.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('GHAIRI')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('NDIYO, THIBITISHA')),
        ],
      ),
    );
    if (confirm != true) return;
    setState(() => approving.add(id));
    try {
      final updated = await Supabase.instance.client.from('payment_intents').update({
        'status': 'paid',
        'provider_status': 'admin_verified',
        'paid_amount': (payment['amount_minor'] as num?)?.toInt() ?? 0,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', id).inFilter('status', ['pending', 'processing']).select('id').maybeSingle();
      if (updated == null) {
        showMessage('Hakuna kilichobadilika. Huenda malipo yameshathibitishwa au huna ruhusa.');
        await refreshPayments();
        return;
      }
      await refreshPayments();
      showMessage('Malipo yamethibitishwa. Mchezaji anaweza kubonyeza Jiunge tena kuingia Match Room.');
    } on PostgrestException catch (error) {
      showMessage('Imeshindikana kuthibitisha. Hakikisha migration ya Admin payments imetekelezwa: ' + error.message);
    } catch (error) {
      showMessage('Hitilafu: ' + error.toString());
    } finally {
      if (mounted) setState(() => approving.remove(id));
    }
  }

  void showMessage(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: CopyableMessage(value)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('USIMAMIZI WA MALIPO'),
        actions: [
          IconButton(onPressed: refreshPayments, icon: const Icon(Icons.refresh), tooltip: 'Refresh'),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: paymentRows,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text('Imeshindikana kupakia washiriki: ' + snapshot.error.toString()),
            ));
          }
          final rows = snapshot.data ?? [];
          // Count each player once, using their latest payment attempt.
          final latestByPlayer = <String, Map<String, dynamic>>{};
          for (final row in rows) {
            latestByPlayer.putIfAbsent(row['user_id'].toString(), () => row);
          }
          final players = latestByPlayer.values.toList();
          final paidCount = players.where((r) => r['status'] == 'paid').length;
          final unpaidCount = players.length - paidCount;
          return RefreshIndicator(
            onRefresh: refreshPayments,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => AdminTournamentVerificationsPage(
                        tournamentId: widget.tournamentId,
                        tournamentTitle: widget.tournamentTitle,
                      ),
                    )),
                    icon: const Icon(Icons.verified_user),
                    label: const Text('MAOMBI YA VERIFY YA WACHEZAJI'),
                  ),
                ),
                const SizedBox(height: 8),
                Card(child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(widget.tournamentTitle, style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 6),
                    Text('Ada ya kushiriki: TSh ' + widget.entryFeeTzs.toString()),
                    const SizedBox(height: 14),
                    Row(children: [
                      Expanded(child: _PaymentCountTile(label: 'WASHIRIKI', count: registeredCount, icon: Icons.groups)),
                      const SizedBox(width: 8),
                      Expanded(child: _PaymentCountTile(label: 'WAMELIPA', count: paidCount, icon: Icons.verified, color: const Color(0xFF16A34A))),
                      const SizedBox(width: 8),
                      Expanded(child: _PaymentCountTile(label: 'HAWJALIPA', count: unpaidCount, icon: Icons.pending_actions, color: const Color(0xFFF97316))),
                    ]),
                  ]),
                )),
                const SizedBox(height: 12),
                Text('Maombi ya malipo: ' + players.length.toString(),
                  style: const TextStyle(color: Colors.white70, fontSize: 12)),
                const SizedBox(height: 4),
                const Text('ORODHA YA WASHIRIKI NA MALIPO', style: TextStyle(fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                if (rows.isEmpty)
                  const Card(child: Padding(
                    padding: EdgeInsets.all(18),
                    child: Text('Bado hakuna mchezaji aliyeanzisha ombi la malipo.'),
                  )),
                ...players.map((payment) {
                  final isPaid = payment['status'] == 'paid';
                  final userId = payment['user_id'].toString();
                  final status = payment['status']?.toString() ?? 'pending';
                  final phone = payment['customer_phone']?.toString();
                  return Card(
                    margin: const EdgeInsets.only(bottom: 9),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Icon(isPaid ? Icons.verified : Icons.account_circle, color: isPaid ? const Color(0xFF86EFAC) : const Color(0xFFFDE68A)),
                          const SizedBox(width: 8),
                          Expanded(child: Text(payment['player_name']?.toString() ?? ('Mchezaji ' + userId.substring(0, 8) + '…'), style: const TextStyle(fontWeight: FontWeight.bold))),
                          Chip(label: Text(isPaid ? 'AMELIPA' : status.toUpperCase())),
                        ]),
                        Text('Njia: ' + (payment['provider']?.toString() ?? 'Haijulikani') + ' • Ada: TSh ' + widget.entryFeeTzs.toString()),
                        if (phone != null && phone.isNotEmpty) Text('Simu: ' + phone),
                        if (payment['provider_status'] == 'admin_verified')
                          const Text('Imethibitishwa na Admin', style: TextStyle(color: Color(0xFF86EFAC))),
                        if (!isPaid && (status == 'pending' || status == 'processing'))
                          Align(
                            alignment: Alignment.centerRight,
                            child: FilledButton.icon(
                              onPressed: approving.contains(payment['id'].toString()) ? null : () => approvePayment(payment),
                              icon: approving.contains(payment['id'].toString())
                                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                  : const Icon(Icons.verified),
                              label: const Text('THIBITISHA MALIPO'),
                            ),
                          ),
                      ]),
                    ),
                  );
                }),
                const SizedBox(height: 12),
                const Text(
                  'Muhimu: Admin athibitishe tu baada ya kuona muamala halisi. Usithibitishe kwa kutegemea picha au ujumbe usiothibitishwa.',
                  style: TextStyle(fontSize: 12, color: Colors.white70),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}


Future<bool> _confirmCurrentAdminPassword(
  BuildContext context, {
  required String title,
  required String description,
}) async {
  final client = Supabase.instance.client;
  final user = client.auth.currentUser;
  if (user == null || user.email == null || user.email!.isEmpty) {
    throw Exception('Akaunti ya Admin haijathibitishwa. Ingia tena kwa barua pepe.');
  }
  final controller = TextEditingController();
  var checking = false;
  String? error;
  try {
    final accepted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, updateDialog) => AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(description),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                autofocus: true,
                obscureText: true,
                enabled: !checking,
                onChanged: (_) => updateDialog(() {}),
                decoration: InputDecoration(
                  labelText: tr('Password ya akaunti yako ya Admin'),
                  errorText: error,
                ),
                onSubmitted: (_) async {
                  if (checking || controller.text.isEmpty) return;
                  updateDialog(() { checking = true; error = null; });
                  try {
                    final response = await client.auth.signInWithPassword(
                      email: user.email!,
                      password: controller.text,
                    );
                    if (!dialogContext.mounted) return;
                    if (response.user?.id == user.id) {
                      Navigator.of(dialogContext).pop(true);
                    } else {
                      updateDialog(() { checking = false; error = 'Password haijathibitishwa.'; });
                    }
                  } catch (_) {
                    if (dialogContext.mounted) {
                      updateDialog(() { checking = false; error = 'Password si sahihi. Jaribu tena.'; });
                    }
                  }
                },
              ),
              if (checking) const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Center(child: CircularProgressIndicator()),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: checking ? null : () => Navigator.of(dialogContext).pop(false),
              child: const Text('GHAIRI'),
            ),
            FilledButton(
              onPressed: checking || controller.text.isEmpty ? null : () async {
                updateDialog(() { checking = true; error = null; });
                try {
                  final response = await client.auth.signInWithPassword(
                    email: user.email!,
                    password: controller.text,
                  );
                  if (!dialogContext.mounted) return;
                  if (response.user?.id == user.id) {
                    Navigator.of(dialogContext).pop(true);
                  } else {
                    updateDialog(() { checking = false; error = 'Password haijathibitishwa.'; });
                  }
                } catch (_) {
                  if (dialogContext.mounted) {
                    updateDialog(() { checking = false; error = 'Password si sahihi. Jaribu tena.'; });
                  }
                }
              },
              child: Text(checking ? 'INATHIBITISHA...' : 'THIBITISHA PASSWORD'),
            ),
          ],
        ),
      ),
    );
    return accepted == true;
  } finally {
    controller.dispose();
  }
}

class AdminTournamentVerificationsPage extends StatefulWidget {
  const AdminTournamentVerificationsPage({super.key, required this.tournamentId, required this.tournamentTitle});
  final String tournamentId;
  final String tournamentTitle;
  @override
  State<AdminTournamentVerificationsPage> createState() => _AdminTournamentVerificationsPageState();
}

class _AdminTournamentVerificationsPageState extends State<AdminTournamentVerificationsPage> {
  late Future<List<Map<String, dynamic>>> requests;
  final Set<String> busyIds = {};

  @override
  void initState() {
    super.initState();
    requests = loadRequests();
  }

  Future<List<Map<String, dynamic>>> loadRequests() async {
    // Route-level protection: a normal player must not open the Admin
    // verification page, even by navigating to it directly.
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) throw Exception('Ingia kwanza. Ukurasa huu ni wa Admin pekee.');

    final tournament = await client.from('tournaments')
      .select('created_by,group_id')
      .eq('id', widget.tournamentId)
      .maybeSingle();
    if (tournament == null) throw Exception('Mashindano hayajapatikana.');

    final isTournamentCreator = tournament['created_by']?.toString() == user.id;
    final isGroupAdmin = await client.rpc(
      'is_group_admin_for_tournament',
      params: {'p_tournament_id': widget.tournamentId},
    ) as bool;
    if (!isTournamentCreator && !isGroupAdmin) {
      throw Exception('HUNA RUHUSA: Ni Admin wa mashindano haya au Owner/Admin wa group husika pekee anayeruhusiwa kuona na kuhakiki maombi.');
    }

    // Keep the shared group-password check for group tournaments.
    // A standalone tournament creator manages their own requests directly.
    final groupId = tournament['group_id']?.toString();
    if (groupId != null && groupId.isNotEmpty) {
      final hasGroupPassword = await client.rpc('has_group_admin_pin', params: {
        'p_group_id': groupId,
      }) as bool;
      if (!hasGroupPassword) {
        throw Exception('Password ya Admin wa group haijawekwa. Owner aweke password kwenye Usalama wa Admin.');
      }
    final groupPassword = TextEditingController();
    var checkingGroupPassword = false;
    String? groupPasswordError;
    try {
      final accepted = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, updateDialog) => AlertDialog(
            title: const Text('THIBITISHA PASSWORD YA GROUP'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Ingiza password ya Admin iliyowekwa kwa group hili. Admin wa group ndiye mwenye ruhusa ya kuhakiki maombi ya washiriki.'),
                const SizedBox(height: 12),
                TextField(
                  controller: groupPassword,
                  autofocus: true,
                  obscureText: true,
                  keyboardType: TextInputType.visiblePassword,
                  enableSuggestions: false,
                  autocorrect: false,
                  enabled: !checkingGroupPassword,
                  onChanged: (_) => updateDialog(() {}),
                  decoration: InputDecoration(
                    labelText: tr('Password ya group'),
                    errorText: groupPasswordError,
                  ),
                  onSubmitted: (_) async {
                    if (checkingGroupPassword || groupPassword.text.isEmpty) return;
                    updateDialog(() { checkingGroupPassword = true; groupPasswordError = null; });
                    try {
                      final valid = await client.rpc('verify_group_admin_pin', params: {
                        'p_group_id': groupId,
                        'p_pin': groupPassword.text,
                      }) as bool;
                      if (!dialogContext.mounted) return;
                      if (valid) {
                        Navigator.of(dialogContext).pop(true);
                      } else {
                        updateDialog(() { checkingGroupPassword = false; groupPasswordError = 'Password ya group si sahihi.'; });
                      }
                    } catch (_) {
                      if (dialogContext.mounted) {
                        updateDialog(() { checkingGroupPassword = false; groupPasswordError = 'Imeshindikana kuthibitisha password ya group.'; });
                      }
                    }
                  },
                ),
                if (checkingGroupPassword) const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: checkingGroupPassword ? null : () => Navigator.of(dialogContext).pop(false),
                child: const Text('GHAIRI'),
              ),
              FilledButton(
                // Keep the action tappable after typing on Flutter Web/mobile;
                // validate the field inside the callback instead of disabling it
                // based on a controller value during a dialog rebuild.
                onPressed: checkingGroupPassword ? null : () async {
                  if (groupPassword.text.trim().isEmpty) {
                    updateDialog(() { groupPasswordError = 'Weka password ya Admin wa group kwanza.'; });
                    return;
                  }
                  updateDialog(() { checkingGroupPassword = true; groupPasswordError = null; });
                  try {
                    final valid = await client.rpc('verify_group_admin_pin', params: {
                      'p_group_id': groupId,
                      'p_pin': groupPassword.text,
                    }) as bool;
                    if (!dialogContext.mounted) return;
                    if (valid) {
                      Navigator.of(dialogContext).pop(true);
                    } else {
                      updateDialog(() { checkingGroupPassword = false; groupPasswordError = 'Password ya group si sahihi.'; });
                    }
                  } catch (_) {
                    if (dialogContext.mounted) {
                      updateDialog(() { checkingGroupPassword = false; groupPasswordError = 'Imeshindikana kuthibitisha password ya group.'; });
                    }
                  }
                },
                child: Text(checkingGroupPassword ? 'INATHIBITISHA...' : 'THIBITISHA'),
              ),
            ],
          ),
        ),
      );
      if (accepted != true) throw Exception('Umeghairi uthibitisho wa password ya group.');
      } finally {
        groupPassword.dispose();
      }
    }

    final data = await client.from('tournament_access_requests')
      .select('id,player_id,status,requested_at')
      .eq('tournament_id', widget.tournamentId)
      .order('requested_at', ascending: false);
    final rows = List<Map<String, dynamic>>.from(data);
    final ids = rows.map((r) => r['player_id'].toString()).toSet().toList();
    if (ids.isNotEmpty) {
      final profiles = await Supabase.instance.client.from('profiles')
        .select('id,display_name').inFilter('id', ids);
      final names = <String, String>{
        for (final p in profiles)
          p['id'].toString(): (p['display_name']?.toString().trim().isNotEmpty ?? false)
            ? p['display_name'].toString() : 'Mchezaji',
      };
      for (final row in rows) {
        row['player_name'] = names[row['player_id'].toString()] ?? 'Mchezaji';
      }
    }
    return rows;
  }

  Future<void> refreshRequests() async {
    setState(() => requests = loadRequests());
    await requests;
  }

  Future<void> removeVerifiedPlayer(Map<String, dynamic> request) async {
    final id = request['id'].toString();
    final playerName = request['player_name']?.toString() ?? 'Mchezaji';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('MWONDOE MSHIRIKI?'),
        content: Text('Unataka kumwondoa $playerName kwenye mashindano haya? Hatakuwa na ruhusa ya kuingia Match Room mpaka Admin amthibitishe tena.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('GHAIRI')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('NDIYO, MWONDOE'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => busyIds.add(id));
    try {
      await Supabase.instance.client.rpc('admin_remove_verified_tournament_player', params: {
        'p_request_id': id,
      });
      await refreshRequests();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$playerName ameondolewa kwenye mashindano.')),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: CopyableMessage('Imeshindikana kumwondoa mshiriki: $error')),
      );
    } finally {
      if (mounted) setState(() => busyIds.remove(id));
    }
  }

  Future<void> reviewRequest(Map<String, dynamic> request, String decision) async {
    final id = request['id'].toString();
    setState(() => busyIds.add(id));
    try {
      await Supabase.instance.client.rpc('admin_review_tournament_access', params: {
        'p_request_id': id, 'p_decision': decision,
      });
      await refreshRequests();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(decision == 'approved'
          ? 'Mchezaji ameverifyiwa na kuruhusiwa kuingia Match Room hata kama hajalipa.'
          : 'Ombi limekataliwa.'),
      ));
    } catch (error) {
      if (mounted) {
        final raw = error.toString();
        final message = raw.contains('PLAN_LIMIT_REACHED')
            ? tr('Revenue limit reached. Upgrade to Pro or Business to resume service.')
            : raw.contains('INCOME_REPORT_REQUIRED')
                ? tr('Enter income for every tournament with paid participants before continuing.')
                : raw.contains('SUBSCRIPTION_REQUIRED')
                    ? tr('An active monthly organizer subscription is required to create tournaments. Open Account to subscribe.')
                    : 'Imeshindikana kushughulikia ombi: $error';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: CopyableMessage(message)),
        );
      }
    } finally {
      if (mounted) setState(() => busyIds.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('MAOMBI YA VERIFY'),
      actions: [IconButton(onPressed: refreshRequests, icon: const Icon(Icons.refresh))],
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: requests,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) return Center(child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text('Imeshindikana kupakia maombi: ${snapshot.error}'),
        ));
        final rows = snapshot.data ?? [];
        final pending = rows.where((r) => r['status'] == 'pending').toList();
        return RefreshIndicator(
          onRefresh: refreshRequests,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(widget.tournamentTitle, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 6),
              Text('Maombi mapya: ${pending.length} • Yote: ${rows.length}'),
              const SizedBox(height: 12),
              if (rows.isEmpty) const Card(child: Padding(
                padding: EdgeInsets.all(18), child: Text('Bado hakuna maombi ya verify.'),
              )),
              ...rows.map((request) {
                final id = request['id'].toString();
                final playerId = request['player_id'].toString();
                final status = request['status'].toString();
                final busy = busyIds.contains(id);
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        const Icon(Icons.person, color: Color(0xFF86EFAC)),
                        const SizedBox(width: 8),
                        Expanded(child: Text(request['player_name']?.toString() ?? 'Mchezaji',
                          style: const TextStyle(fontWeight: FontWeight.bold))),
                        Chip(label: Text(status.toUpperCase())),
                      ]),
                      Text('ID: ${playerId.substring(0, 8)}…'),
                      if (status == 'pending') Row(children: [
                        Expanded(child: OutlinedButton(
                          onPressed: busy ? null : () => reviewRequest(request, 'rejected'),
                          child: const Text('KATAA'),
                        )),
                        const SizedBox(width: 8),
                        Expanded(child: FilledButton.icon(
                          onPressed: busy ? null : () => reviewRequest(request, 'approved'),
                          icon: busy
                            ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.verified),
                          label: const Text('VERIFY / RUHUSU'),
                        )),
                      ]),
                      if (status == 'approved')
                        const Text(
                          'Admin amemruhusu kuingia Match Room bila kujali malipo.',
                          style: TextStyle(color: Color(0xFF86EFAC)),
                        ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFFCA5A5),
                            side: const BorderSide(color: Color(0xFFDC2626)),
                          ),
                          onPressed: busy ? null : () => removeVerifiedPlayer(request),
                          icon: busy
                            ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.person_remove_alt_1),
                          label: Text(status == 'approved' ? 'MWONDOE MSHIRIKI' : 'ONDOA OMBI / MSHIRIKI'),
                        ),
                      ),
                    ]),
                  ),
                );
              }),
            ],
          ),
        );
      },
    ),
  );
}

class _PaymentCountTile extends StatelessWidget {
  const _PaymentCountTile({
    required this.label,
    required this.count,
    required this.icon,
    this.color,
  });

  final String label;
  final int count;
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(children: [
      Icon(icon, color: color ?? Colors.white70),
      const SizedBox(height: 6),
      Text(count.toString(), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
      Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
    ]),
  );
}


class TournamentPaymentPage extends StatefulWidget {
  const TournamentPaymentPage({
    super.key,
    required this.tournamentId,
    required this.tournamentTitle,
    required this.amountTzs,
  });

  final String tournamentId;
  final String tournamentTitle;
  final int amountTzs;

  @override
  State<TournamentPaymentPage> createState() => _TournamentPaymentPageState();
}

class _TournamentPaymentPageState extends State<TournamentPaymentPage> {
  String method = 'mpesa';
  final phoneController = TextEditingController();
  String? paymentId;
  String statusMessage = 'Chagua njia ya malipo ili kuendelea.';
  bool submitting = false;
  bool checking = false;
  bool paid = false;
  Timer? statusTimer;

  @override
  void dispose() {
    statusTimer?.cancel();
    phoneController.dispose();
    super.dispose();
  }

  String _paymentErrorMessage(Object error) {
    final value = error.toString();
    if (value.contains('INCOME_REPORT_REQUIRED') || value.contains('income_report_required')) {
      return tr('Enter income for every tournament with paid participants before continuing.');
    }
    if (value.contains('SUBSCRIPTION_REQUIRED') || value.contains('subscription_required')) {
      return tr('An active monthly organizer subscription is required to create tournaments. Open Account to subscribe.');
    }
    if (value.contains('PLAN_LIMIT_REACHED') || value.contains('plan_limit_reached')) {
      return tr('Revenue limit reached. Upgrade to Pro or Business to resume service.');
    }
    if (value.contains('REVENUE_CHECK_FAILED')) return tr('Could not verify the revenue limit. Please try again.');
    if (value.contains('PAYMENT_CREATE_FAILED')) return tr('Could not start payment. Please try again.');
    return value;
  }

  Future<void> startPayment() async {
    if (method == 'mpesa' && !RegExp(r'^255[0-9]{9}$').hasMatch(phoneController.text.trim())) {
      setState(() => statusMessage = 'Weka namba sahihi ya Tanzania, mfano 255712345678.');
      return;
    }
    setState(() {
      submitting = true;
      statusMessage = 'Tunaandaa ombi la malipo...';
    });
    try {
      final response = await Supabase.instance.client.functions.invoke(
        'create-payment',
        body: {
          'tournament_id': widget.tournamentId,
          'method': method,
          'phone': phoneController.text.trim(),
        },
      );
      final data = response.data;
      if (data is! Map || data['success'] != true) {
        throw Exception(data is Map
          ? (data['error_code'] ?? data['error'] ?? 'PAYMENT_CREATE_FAILED')
          : 'PAYMENT_CREATE_FAILED');
      }
      paymentId = data['payment_id']?.toString();
      final checkout = data['checkout_url']?.toString();
      if (paymentId == null || paymentId!.isEmpty) {
        throw Exception('Mfumo haukurudisha namba ya ombi la malipo. Jaribu tena.');
      }

      if (method == 'card') {
        final uri = checkout == null ? null : Uri.tryParse(checkout);
        if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
          if (!mounted) return;
          setState(() {
            statusMessage = 'Ombi limehifadhiwa lakini kiungo salama cha Visa/Mastercard hakijarudishwa. Bonyeza ENDELEA KULIPA tena kujaribu kufungua ombi hilo hilo.';
          });
          return;
        }
        final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
        if (!opened) {
          if (!mounted) return;
          setState(() {
            statusMessage = 'Kiungo cha malipo kipo, lakini simu haikuweza kukifungua. Bonyeza ENDELEA KULIPA tena.';
          });
          return;
        }
      }

      if (!mounted) return;
      setState(() {
        statusMessage = method == 'mpesa'
            ? 'Ombi la M-Pesa limeanzishwa. Angalia simu yako na thibitisha malipo; bonyeza ANGALIA HALI YA MALIPO kama uthibitisho haujaja.'
            : 'Ukurasa salama wa Visa/Mastercard umefunguliwa. Kamilisha malipo kisha urudi hapa.';
      });
      if (paymentId != null && paymentId!.isNotEmpty) {
        statusTimer?.cancel();
        statusTimer = Timer.periodic(const Duration(seconds: 5), (_) => refreshPaymentStatus());
        await refreshPaymentStatus();
      }
    } on FunctionException catch (e) {
      if (mounted) setState(() => statusMessage = tr('Payment failed: ') + _paymentErrorMessage(e.details ?? e));
    } catch (e) {
      if (mounted) setState(() => statusMessage = tr('Payment failed: ') + _paymentErrorMessage(e));
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  Future<void> refreshPaymentStatus() async {
    final id = paymentId;
    if (id == null || id.isEmpty || checking || paid) return;
    checking = true;
    try {
      final row = await Supabase.instance.client
          .from('payment_intents')
          .select('status')
          .eq('id', id)
          .maybeSingle();
      final currentStatus = row?['status']?.toString() ?? 'pending';
      if (!mounted) return;
      if (currentStatus == 'paid') {
        statusTimer?.cancel();
        setState(() {
          paid = true;
          statusMessage = 'Malipo yamethibitishwa kikamilifu. Tunakupeleka kwenye Match Room...';
        });
        await Future<void>.delayed(const Duration(milliseconds: 700));
        if (mounted) Navigator.of(context).pop(true);
      } else if (currentStatus == 'failed' || currentStatus == 'cancelled') {
        statusTimer?.cancel();
        setState(() {
          statusMessage = 'Malipo hayajakamilika (' + currentStatus + '). Unaweza kuanzisha malipo mapya.';
          paymentId = null;
        });
      } else {
        setState(() => statusMessage = 'Bado tunasubiri uthibitisho wa malipo (' + currentStatus + ').');
      }
    } catch (e) {
      if (mounted) setState(() => statusMessage = 'Imeshindikana kukagua malipo: ' + e.toString());
    } finally {
      checking = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('KAMILISHA MALIPO'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.sports_esports, size: 34),
                    const SizedBox(height: 12),
                    Text(widget.tournamentTitle, style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 8),
                    const Text('Ada ya kujiunga'),
                    Text(
                      'TSh ' + widget.amountTzs.toString(),
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text('CHAGUA NJIA YA MALIPO', style: TextStyle(fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: method,
              decoration: InputDecoration(labelText: tr('Njia ya malipo'), border: OutlineInputBorder()),
              items: const [
                DropdownMenuItem(value: 'mpesa', child: Text('M-Pesa / Mobile Money')),
                DropdownMenuItem(value: 'card', child: Text('Visa / Mastercard')),
              ],
              onChanged: paymentId == null ? (value) => setState(() => method = value ?? 'mpesa') : null,
            ),
            if (method == 'mpesa') ...[
              const SizedBox(height: 12),
              TextField(
                controller: phoneController,
                enabled: paymentId == null,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: tr('Namba ya simu ya kulipia'),
                  hintText: tr('255712345678'),
                  border: OutlineInputBorder(),
                ),
              ),
            ],
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: submitting || paid ? null : startPayment,
              icon: submitting
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.payment),
              label: Text(submitting
                  ? 'INAANDAA...'
                  : paymentId == null ? 'ENDELEA KULIPA' : 'ENDELEA NA OMBI HILI'),
            ),
            if (paymentId != null) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: checking || paid ? null : refreshPaymentStatus,
                icon: checking
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.refresh),
                label: const Text('ANGALIA HALI YA MALIPO'),
              ),
            ],
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(paid ? Icons.verified : Icons.info_outline),
                  const SizedBox(width: 10),
                  Expanded(child: Text(statusMessage)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Utaingia Match Room baada tu ya mfumo kuthibitisha malipo. Usitume PIN au nenosiri lako kwa mtu yeyote.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class TournamentMatchRoomPage extends StatefulWidget {
  const TournamentMatchRoomPage({super.key, required this.tournamentId, required this.tournamentTitle});
  final String tournamentId;
  final String tournamentTitle;
  @override
  State<TournamentMatchRoomPage> createState() => _TournamentMatchRoomPageState();
}

class _TournamentMatchRoomPageState extends State<TournamentMatchRoomPage> {
  late Future<List<Map<String, dynamic>>> matchRows;
  late Future<int> playerCount;
  late Future<List<Map<String, dynamic>>> teams;
  bool isAdmin = false;
  bool checkingAdmin = true;
  late Future<bool> accessCheck;

  @override
  void initState() {
    super.initState();
    accessCheck = verifyRoomPayment();
    matchRows = loadMatches();
    playerCount = loadPlayerCount();
    teams = loadTeams();
    checkAdmin();
  }

  Future<bool> verifyRoomPayment() async {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) return false;
      final tournament = await Supabase.instance.client.from('tournaments')
          .select('entry_fee_tzs,entry_fee_amount')
          .eq('id', widget.tournamentId)
          .single();
      final fee = (tournament['entry_fee_amount'] as num?)?.toDouble() ?? (tournament['entry_fee_tzs'] as num?)?.toDouble() ?? 0;

      // A zero-stake match is free. A match with a stake requires an explicit
      // approval by the Admin of this tournament; payment records are ignored.
      if (fee <= 0) return true;
      final approval = await Supabase.instance.client
          .from('tournament_access_requests')
          .select('id')
          .eq('tournament_id', widget.tournamentId)
          .eq('player_id', user.id)
          .eq('status', 'approved')
          .maybeSingle();
      return approval != null;
    } catch (error) {
      debugPrint('Match Room Admin approval check denied: $error');
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> loadMatches() async {
    final rows = await Supabase.instance.client.from('tournament_matches')
      .select('id,round_name,match_number,scheduled_at,status,score_a,score_b,notes,team_a_id,team_b_id,team_a:teams!tournament_matches_team_a_id_fkey(name),team_b:teams!tournament_matches_team_b_id_fkey(name)')
      .eq('tournament_id', widget.tournamentId).order('scheduled_at');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<int> loadPlayerCount() async {
    final rows = await Supabase.instance.client.from('tournament_registrations')
      .select('id').eq('tournament_id', widget.tournamentId);
    return (rows as List).length;
  }

  Future<List<Map<String, dynamic>>> loadTeams() async {
    final t = await Supabase.instance.client.from('tournaments')
      .select('group_id').eq('id', widget.tournamentId).single();
    if (t['group_id'] == null) return [];
    final rows = await Supabase.instance.client.from('teams')
      .select('id,name').eq('group_id', t['group_id']).order('name');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> checkAdmin() async {
    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;
      final t = await client.from('tournaments')
        .select('created_by,group_id').eq('id', widget.tournamentId).single();
      isAdmin = user != null && t['created_by']?.toString() == user.id;
      // A group owner/admin may manage every tournament belonging to that group.
      final groupId = t['group_id']?.toString();
      if (!isAdmin && user != null && groupId != null) {
        final membership = await client.from('group_members')
          .select('id').eq('group_id', groupId).eq('user_id', user.id)
          .inFilter('role', ['owner', 'admin']).maybeSingle();
        isAdmin = membership != null;
      }
    } catch (error) {
      isAdmin = false;
      debugPrint('Match Room creator check failed: $error');
    } finally {
      if (mounted) setState(() => checkingAdmin = false);
    }
  }

  Future<void> refreshRoom() async {
    setState(() {
      matchRows = loadMatches();
      playerCount = loadPlayerCount();
      teams = loadTeams();
    });
    await Future.wait([matchRows, playerCount, teams]);
  }

  void showMessage(String value) {
    if (mounted) ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: CopyableMessage(value)));
  }

  String _matchPasswordHash(String salt, String password) =>
      sha256.convert(utf8.encode('$salt:$password')).toString();

  Future<bool> _verifyMatchPassword(String matchId, String password) async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return false;
    final row = await Supabase.instance.client
        .from('tournament_match_passwords')
        .select('salt,password_hash')
        .eq('match_id', matchId)
        .maybeSingle();
    if (row == null) return false;
    return _matchPasswordHash(row['salt'].toString(), password) ==
        row['password_hash'].toString();
  }

  Future<String?> _askMatchPassword({required bool creating}) async {
    final controller = TextEditingController();
    String? errorText;
    final result = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: Text(creating ? 'WEKA PASSWORD YA MECHI HII' : 'THIBITISHA PASSWORD YA MECHI'),
          content: TextField(
            controller: controller,
            obscureText: true,
            autofocus: true,
            decoration: InputDecoration(
              labelText: creating ? 'Password mpya ya mechi' : 'Password ya mechi',
              helperText: creating
                  ? 'Password hii itatumika kwa mechi hii pekee (angalau herufi 6).'
                  : 'Ingiza password uliyoweka wakati wa kutengeneza mechi.',
              errorText: errorText,
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('GHAIRI')),
            FilledButton(
              onPressed: () {
                if (controller.text.trim().length < 6) {
                  setDialog(() => errorText = 'Password iwe na angalau herufi 6.');
                  return;
                }
                Navigator.pop(ctx, controller.text);
              },
              child: const Text('ENDELEA'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> setMatchPassword(String matchId) async {
    if (!isAdmin) {
      showMessage('Ni Admin wa mashindano haya pekee anayeruhusiwa.');
      return;
    }
    final password = await _askMatchPassword(creating: true);
    if (password == null) return;
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) throw Exception('Ingia kwanza.');
      final salt = DateTime.now().microsecondsSinceEpoch.toString() +
          user.id.substring(0, 8);
      await Supabase.instance.client.from('tournament_match_passwords').upsert({
        'match_id': matchId,
        'created_by': user.id,
        'salt': salt,
        'password_hash': _matchPasswordHash(salt, password),
      }, onConflict: 'match_id');
      showMessage('Password ya mechi hii imehifadhiwa. Itatumika kwenye Hariri na Futa.');
    } catch (e) {
      showMessage('Imeshindikana kuhifadhi password: $e');
    }
  }

  Future<void> manageMatch({Map<String, dynamic>? match}) async {
    if (!isAdmin) {
      showMessage('Ni Admin wa mashindano haya pekee anayeruhusiwa.');
      return;
    }
    final password = await _askMatchPassword(creating: match == null);
    if (password == null) return;
    if (match != null) {
      try {
        if (!await _verifyMatchPassword(match['id'].toString(), password)) {
          showMessage('Password ya mechi si sahihi.');
          return;
        }
      } catch (e) {
        showMessage('Imeshindikana kuthibitisha password: $e');
        return;
      }
    }

    final teamRows = await teams;
    if (!mounted) return;
    // Choose the first unused match number for this tournament. Previously every
    // new match defaulted to 1, which violated the unique tournament/number key.
    var nextMatchNumber = 1;
    if (match == null) {
      final existing = await Supabase.instance.client
          .from('tournament_matches').select('match_number')
          .eq('tournament_id', widget.tournamentId);
      final usedNumbers = (existing as List)
          .map((row) => (row['match_number'] as num?)?.toInt())
          .whereType<int>().toSet();
      while (usedNumbers.contains(nextMatchNumber)) {
        nextMatchNumber++;
      }
    }
    final round = TextEditingController(text: match?['round_name']?.toString() ?? 'Round 1');
    final number = TextEditingController(text: match?['match_number']?.toString() ?? nextMatchNumber.toString());
    final scoreA = TextEditingController(text: match?['score_a']?.toString() ?? '');
    final scoreB = TextEditingController(text: match?['score_b']?.toString() ?? '');
    final notes = TextEditingController(text: match?['notes']?.toString() ?? '');
    String status = match?['status']?.toString() ?? 'scheduled';
    String? teamA = match?['team_a_id']?.toString();
    String? teamB = match?['team_b_id']?.toString();
    DateTime? when = DateTime.tryParse(match?['scheduled_at']?.toString() ?? '');
    bool saving = false;
    final saved = await showDialog<bool>(context: context, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
        title: Text(match == null ? 'PANGA MECHI' : 'HARIRI MECHI'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: round, decoration: InputDecoration(labelText: tr('Round / Hatua'))),
          const SizedBox(height: 8),
          TextField(controller: number, keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: tr('Namba ya mechi'))),
          const SizedBox(height: 8),
          DropdownButtonFormField<String?>(
            value: teamA, decoration: InputDecoration(labelText: tr('Timu A')),
            items: [const DropdownMenuItem<String?>(value: null, child: Text('Haijachaguliwa')),
              ...teamRows.map((t) => DropdownMenuItem<String?>(value: t['id'].toString(), child: Text(t['name'].toString())))],
            onChanged: (v) => setDialog(() => teamA = v)),
          const SizedBox(height: 8),
          DropdownButtonFormField<String?>(
            value: teamB, decoration: InputDecoration(labelText: tr('Timu B')),
            items: [const DropdownMenuItem<String?>(value: null, child: Text('Haijachaguliwa')),
              ...teamRows.map((t) => DropdownMenuItem<String?>(value: t['id'].toString(), child: Text(t['name'].toString())))],
            onChanged: (v) => setDialog(() => teamB = v)),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.calendar_month),
            label: Text(when == null ? 'Chagua tarehe na muda' :
              when!.toLocal().toString().substring(0, 16)),
            onPressed: () async {
              final d = await showDatePicker(context: ctx,
                initialDate: when ?? DateTime.now(),
                firstDate: DateTime(2020), lastDate: DateTime(2100));
              if (d == null || !ctx.mounted) return;
              final tm = await showTimePicker(context: ctx,
                initialTime: when == null ? TimeOfDay.now() : TimeOfDay.fromDateTime(when!));
              if (tm != null) setDialog(() => when = DateTime(d.year, d.month, d.day, tm.hour, tm.minute));
            }),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: status, decoration: InputDecoration(labelText: tr('Hali')),
            items: const [
              DropdownMenuItem(value: 'scheduled', child: Text('Imepangwa')),
              DropdownMenuItem(value: 'live', child: Text('LIVE')),
              DropdownMenuItem(value: 'completed', child: Text('Imekamilika')),
              DropdownMenuItem(value: 'postponed', child: Text('Imeahirishwa')),
              DropdownMenuItem(value: 'cancelled', child: Text('Imefutwa')),
            ], onChanged: (v) => setDialog(() => status = v ?? status)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(controller: scoreA, keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: tr('Score A')))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: scoreB, keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: tr('Score B')))),
          ]),
          const SizedBox(height: 8),
          TextField(controller: notes, maxLength: 1000, minLines: 2, maxLines: 3,
            decoration: InputDecoration(labelText: tr('Maelezo (hiari)'))),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Ghairi')),
          FilledButton(
            onPressed: saving ? null : () async {
              final n = int.tryParse(number.text.trim());
              final aText = scoreA.text.trim(), bText = scoreB.text.trim();
              final a = aText.isEmpty ? null : int.tryParse(aText);
              final b = bText.isEmpty ? null : int.tryParse(bText);
              if (round.text.trim().isEmpty || n == null || n < 1 ||
                  (aText.isNotEmpty && (a == null || a < 0)) ||
                  (bText.isNotEmpty && (b == null || b < 0)) ||
                  ((a == null) != (b == null)) || (teamA != null && teamA == teamB)) {
                showMessage('Kagua taarifa. Scores zote ziwekwe pamoja na timu zisiwe sawa.');
                return;
              }
              setDialog(() => saving = true);
              try {
                final client = Supabase.instance.client;
                final user = client.auth.currentUser;
                if (user == null) throw Exception('Ingia kwanza.');
                final data = <String, dynamic>{
                  'round_name': round.text.trim(),
                  'match_number': n,
                  'team_a_id': teamA,
                  'team_b_id': teamB,
                  'scheduled_at': when?.toUtc().toIso8601String(),
                  'status': status,
                  'score_a': a,
                  'score_b': b,
                  'notes': notes.text.trim(),
                  'updated_at': DateTime.now().toUtc().toIso8601String(),
                };
                if (match == null) {
                  data['tournament_id'] = widget.tournamentId;
                  data['created_by'] = user.id;
                  final duplicate = await client.from('tournament_matches')
                      .select('id')
                      .eq('tournament_id', widget.tournamentId)
                      .eq('match_number', n)
                      .maybeSingle();
                  if (duplicate != null) {
                    showMessage('Namba ya mechi $n tayari imetumika. Tumia namba nyingine.');
                    return;
                  }
                  final inserted = await client.from('tournament_matches')
                      .insert(data).select('id').single();
                  final matchId = inserted['id'].toString();
                  final salt = DateTime.now().microsecondsSinceEpoch.toString() +
                      user.id.substring(0, 8);
                  try {
                    await client.from('tournament_match_passwords').upsert({
                      'match_id': matchId,
                      'created_by': user.id,
                      'salt': salt,
                      'password_hash': _matchPasswordHash(salt, password),
                    }, onConflict: 'match_id');
                  } catch (passwordError) {
                    try {
                      await client.from('tournament_matches')
                          .delete().eq('id', matchId);
                    } catch (cleanupError) {
                      debugPrint('New match cleanup failed: $cleanupError');
                    }
                    rethrow;
                  }
                } else {
                  await client.from('tournament_matches')
                      .update(data)
                      .eq('id', match['id'].toString())
                      .select('id')
                      .single();
                }
                if (ctx.mounted) Navigator.pop(ctx, true);
              } on PostgrestException catch (e) {
                if (e.code == '23505' &&
                    e.message.contains('tournament_matches_tournament_id_match_number_key')) {
                  showMessage('Namba hiyo ya mechi imetumika tayari. Badili namba kisha hifadhi tena.');
                } else {
                  showMessage('Imeshindikana kuhifadhi: ' + e.message);
                }
              } catch (e) {
                showMessage('Imeshindikana kuhifadhi: ' + e.toString());
              } finally {
                if (ctx.mounted) setDialog(() => saving = false);
              }
            },
            child: saving
                ? const SizedBox(width: 18, height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('HIFADHI'),
          )
        ],
      )));
    if (saved == true) {
      await refreshRoom();
      showMessage('Mechi na ratiba vimehifadhiwa.');
    }
    round.dispose(); number.dispose(); scoreA.dispose(); scoreB.dispose(); notes.dispose();
  }

  Future<void> deleteMatch(String id) async {
    if (!isAdmin) {
      showMessage('Ni Admin wa mashindano haya pekee anayeruhusiwa.');
      return;
    }
    final password = await _askMatchPassword(creating: false);
    if (password == null) return;
    try {
      if (!await _verifyMatchPassword(id, password)) {
        showMessage('Password ya mechi si sahihi. Mechi haijafutwa.');
        return;
      }
    } catch (e) {
      showMessage('Imeshindikana kuthibitisha password: $e');
      return;
    }
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Futa mechi?'),
      content: const Text('Mechi hii itaondolewa kwenye ratiba.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Ghairi')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Futa')),
      ],
    ));
    if (ok != true) return;
    try {
      final participantNames = await _loadTournamentParticipantNames(widget.tournamentId);
      await Supabase.instance.client.from('tournament_matches').delete().eq('id', id);
      await refreshRoom();
      final namesText = participantNames.isEmpty
          ? 'Hakuna mshiriki aliyejiandikisha'
          : participantNames.join(', ');
      showMessage('Mechi imefutwa. Washiriki: $namesText');
    } catch (e) { showMessage('Imeshindikana kufuta: ' + e.toString()); }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: accessCheck,
    builder: (context, access) {
      if (access.connectionState != ConnectionState.done) {
        return Scaffold(appBar: AppBar(title: const Text('MATCH ROOM')),
          body: const Center(child: CircularProgressIndicator()));
      }
      if (access.data != true) {
        return Scaffold(
          appBar: AppBar(title: Text(tr('UNASUBIRI UTHIBITISHO WA ADMIN'))),
          body: Center(child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.lock, size: 56),
              const SizedBox(height: 12),
              Text(tr('Match hii ina dau. Unasubiri Admin athibitishe ushiriki wako.'),
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              FilledButton(onPressed: () => Navigator.of(context).pop(),
                child: Text(tr('RUDI KWENYE MATCH'))),
            ]),
          )),
        );
      }
      return Scaffold(
    appBar: AppBar(title: const Text('MATCH ROOM')),
    body: RefreshIndicator(onRefresh: refreshRoom, child: ListView(
      padding: const EdgeInsets.all(16), children: [
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('UMEINGIA MATCH ROOM', style: TextStyle(fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            Text(widget.tournamentTitle, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            FutureBuilder<int>(future: playerCount, builder: (c, s) =>
              Text('Washiriki: ' + (s.data?.toString() ?? '...'))),
            const Text('Ratiba na matokeo ya mashindano yataonekana hapa.',
              style: TextStyle(color: Colors.white70)),
          ]))),
        const SizedBox(height: 14),
        SmashPointChampionshipCard(tournamentId: widget.tournamentId, isAdmin: !checkingAdmin && isAdmin, translate: tr),
        const SizedBox(height: 14),
        MatchRoomGameResources(tournamentId: widget.tournamentId, isAdmin: !checkingAdmin && isAdmin),
        const SizedBox(height: 12),
        TournamentVoiceChat(tournamentId: widget.tournamentId),
        const SizedBox(height: 12),
        TournamentLiveChat(tournamentId: widget.tournamentId, isAdmin: !checkingAdmin && isAdmin),
        const SizedBox(height: 18),
        Row(children: [
          const Expanded(child: SectionTitle(title: 'MECHI NA RATIBA')),
          if (!checkingAdmin && isAdmin)
            FilledButton.icon(onPressed: () => manageMatch(),
              icon: const Icon(Icons.add), label: const Text('Panga mechi')),
        ]),
        const SizedBox(height: 8),
        FutureBuilder<List<Map<String, dynamic>>>(future: matchRows, builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError) return EmptyState(message: 'Imeshindikana kupakia mechi: ' + snapshot.error.toString());
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) return const EmptyState(message: 'Bado Admin hajaweka mechi. Admin anaweza kubonyeza Panga mechi kuweka ratiba.');
          return Column(children: rows.map((m) {
            final dt = DateTime.tryParse(m['scheduled_at']?.toString() ?? '')?.toLocal();
            final date = dt == null ? 'Muda haujapangwa' :
              dt.day.toString() + '/' + dt.month.toString() + '/' + dt.year.toString() +
              ' • ' + dt.hour.toString().padLeft(2, '0') + ':' + dt.minute.toString().padLeft(2, '0');
            final a = m['team_a'] is Map ? m['team_a']['name']?.toString() : null;
            final b = m['team_b'] is Map ? m['team_b']['name']?.toString() : null;
            return Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text((m['round_name'] ?? 'Mechi').toString() + ' • #' + m['match_number'].toString(),
                    style: const TextStyle(fontWeight: FontWeight.w900))),
                  Chip(label: Text((m['status'] ?? 'scheduled').toString().toUpperCase())),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: Text(a ?? 'Timu A / Mchezaji A', style: const TextStyle(fontWeight: FontWeight.bold))),
                  Text((m['score_a']?.toString() ?? '-') + ' : ' + (m['score_b']?.toString() ?? '-'),
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFFFDE68A))),
                  Expanded(child: Text(b ?? 'Timu B / Mchezaji B', textAlign: TextAlign.end,
                    style: const TextStyle(fontWeight: FontWeight.bold))),
                ]),
                const SizedBox(height: 8),
                Text(date, style: const TextStyle(color: Colors.white70)),
                if ((m['notes'] ?? '').toString().isNotEmpty) Text(m['notes'].toString()),
                if (!checkingAdmin && isAdmin) Align(alignment: Alignment.centerRight, child: Wrap(
                  alignment: WrapAlignment.end, children: [
                    TextButton.icon(
                      onPressed: () => setMatchPassword(m['id'].toString()),
                      icon: const Icon(Icons.lock_reset), label: const Text('Weka password')),
                    TextButton.icon(onPressed: () => manageMatch(match: m),
                      icon: const Icon(Icons.edit_outlined), label: const Text('Hariri')),
                    TextButton.icon(onPressed: () => deleteMatch(m['id'].toString()),
                      icon: const Icon(Icons.delete_outline), label: const Text('Futa')),
                  ])),
              ])));
          }).toList());
        }),
      ],
    )),
      );
    },
  );
}




class MatchRoomGameResources extends StatefulWidget {
  const MatchRoomGameResources({super.key, required this.tournamentId, required this.isAdmin});
  final String tournamentId;
  final bool isAdmin;
  @override
  State<MatchRoomGameResources> createState() => _MatchRoomGameResourcesState();
}

class _MatchRoomGameResourcesState extends State<MatchRoomGameResources> {
  static const _bucket = 'match-room-games';
  static const List<Map<String, String>> _games = [
    {'name':'Dream League Soccer (DLS)','package':'com.firsttouchgames.dls7','store':'https://play.google.com/store/apps/details?id=com.firsttouchgames.dls7','website':'https://apps.apple.com/tz/app/dream-league-soccer-2027/id1462911602','help':'https://firsttouchgames.com/','ios':'https://apps.apple.com/tz/app/dream-league-soccer-2027/id1462911602'},
    {'name':'Dream League Soccer (DLS) (PC/Laptop - emulator)','platform':'PC/Laptop emulator','website':'https://firsttouchgames.com/','help':'https://firsttouchgames.com/'},
    {'name':'eFootball','package':'jp.konami.pesam','store':'https://play.google.com/store/apps/details?id=jp.konami.pesam','website':'https://www.konami.com/efootball/','help':'https://www.konami.com/efootball/mobile_support/en/transfer/input','ios':'https://apps.apple.com/tz/search?term=eFootball'},
    {'name':'eFootball (PC/Laptop)','platform':'Windows PC','website':'https://www.konami.com/efootball/','help':'https://www.konami.com/efootball/mobile_support/en/transfer/input'},
    {'name':'PUBG Mobile','package':'com.tencent.ig','store':'https://play.google.com/store/apps/details?id=com.tencent.ig','website':'https://www.pubgmobile.com/','help':'https://esports.pubgmobile.com/third_platform/web/login-alter-guide','ios':'https://apps.apple.com/tz/search?term=PUBG%20MOBILE'},
    {'name':'PUBG Mobile (PC/Laptop - emulator)','platform':'PC/Laptop emulator','website':'https://www.pubgmobile.com/','help':'https://esports.pubgmobile.com/third_platform/web/login-alter-guide'},
    {'name':'Call of Duty Mobile','package':'com.activision.callofduty.shooter','store':'https://play.google.com/store/apps/details?id=com.activision.callofduty.shooter','website':'https://www.callofduty.com/mobile','help':'https://activision.helpshift.com/hc/en/3-cod-mobile/faq/164-can-i-restore-an-account/','ios':'https://apps.apple.com/tz/search?term=Call%20of%20Duty%20Mobile'},
    {'name':'Call of Duty Mobile (PC/Laptop - emulator)','platform':'PC/Laptop emulator','website':'https://www.callofduty.com/mobile','help':'https://activision.helpshift.com/hc/en/3-cod-mobile/faq/164-can-i-restore-an-account/'},
    {'name':'Garena Free Fire','package':'com.dts.freefireth','store':'https://play.google.com/store/apps/details?id=com.dts.freefireth','website':'https://ff.garena.com/','help':'https://ffsupport.garena.com/hc/en-us/articles/4412920946458-Announcement-How-to-Submit-a-Request','ios':'https://apps.apple.com/tz/search?term=Free%20Fire'},
    {'name':'Garena Free Fire (PC/Laptop - emulator)','platform':'PC/Laptop emulator','website':'https://ff.garena.com/','help':'https://ffsupport.garena.com/hc/en-us/articles/4412920946458-Announcement-How-to-Submit-a-Request'},
    {'name':'Mobile Legends: Bang Bang','package':'com.mobile.legends','store':'https://play.google.com/store/apps/details?id=com.mobile.legends','website':'https://www.mobilelegends.com/','help':'https://www.mobilelegends.com/','ios':'https://apps.apple.com/tz/search?term=Mobile%20Legends%20Bang%20Bang'},
    {'name':'Mobile Legends: Bang Bang (PC/Laptop - emulator)','platform':'PC/Laptop emulator','website':'https://www.mobilelegends.com/','help':'https://www.mobilelegends.com/'},
    {'name':'Brawl Stars','package':'com.supercell.brawlstars','store':'https://play.google.com/store/apps/details?id=com.supercell.brawlstars','website':'https://supercell.com/en/games/brawlstars/','help':'https://support.supercell.com/brawl-stars/en/','ios':'https://apps.apple.com/tz/search?term=Brawl%20Stars'},
    {'name':'Brawl Stars (PC/Laptop - emulator)','platform':'PC/Laptop emulator','website':'https://supercell.com/en/games/brawlstars/','help':'https://support.supercell.com/brawl-stars/en/'},
    {'name':'Clash Royale','package':'com.supercell.clashroyale','store':'https://play.google.com/store/apps/details?id=com.supercell.clashroyale','website':'https://supercell.com/en/games/clashroyale/','help':'https://support.supercell.com/clash-royale/en/','ios':'https://apps.apple.com/tz/search?term=Clash%20Royale'},
    {'name':'Clash Royale (PC/Laptop - emulator)','platform':'PC/Laptop emulator','website':'https://supercell.com/en/games/clashroyale/','help':'https://support.supercell.com/clash-royale/en/'},
    {'name':'Arena of Valor','package':'com.ngame.allstar.eu','store':'https://play.google.com/store/apps/details?id=com.ngame.allstar.eu','website':'https://www.arenaofvalor.com/','help':'https://www.arenaofvalor.com/','ios':'https://apps.apple.com/tz/search?term=Arena%20of%20Valor'},
    {'name':'Arena of Valor (PC/Laptop - emulator)','platform':'PC/Laptop emulator','website':'https://www.arenaofvalor.com/','help':'https://www.arenaofvalor.com/'},
    {'name':'Asphalt Legends','package':'com.gameloft.android.ANMP.GloftA9HM','store':'https://play.google.com/store/apps/details?id=com.gameloft.android.ANMP.GloftA9HM','website':'https://asphaltlegends.com/','help':'https://gameloft.helpshift.com/hc/en/15-asphalt-legends/faq/4065-how-do-i-log-in/?lang=en','ios':'https://apps.apple.com/tz/search?term=Asphalt%20Legends'},
    {'name':'Asphalt Legends (PC/Laptop)','platform':'Windows PC','website':'https://asphaltlegends.com/','help':'https://gameloft.helpshift.com/hc/en/15-asphalt-legends/faq/4065-how-do-i-log-in/?lang=en'},
    {'name':'BLUR (PC)','platform':'PC','website':'https://store.steampowered.com/search/?term=Blur','help':'https://support.microsoft.com/windows'},
    {'name':'Valorant (PC)','platform':'PC','website':'https://playvalorant.com/','help':'https://support-valorant.riotgames.com/'},
    {'name':'Counter-Strike 2 (PC)','platform':'PC','website':'https://store.steampowered.com/app/730/CounterStrike_2/','help':'https://help.steampowered.com/','desktopLaunch':'steam://run/730'},
    {'name':'Fortnite (PC/Console)','platform':'PC/Console','website':'https://www.fortnite.com/','help':'https://www.epicgames.com/help/'},
    {'name':'Rocket League (PC/Console)','platform':'PC/Console','website':'https://www.rocketleague.com/','help':'https://www.epicgames.com/help/'},
    {'name':'Grand Theft Auto V (Windows PC)','platform':'Windows PC','website':'https://www.rockstargames.com/gta-v','help':'https://support.rockstargames.com/'},
    {'name':'Grand Theft Auto VI (PC - TBA)','platform':'PC - not officially announced','website':'https://www.rockstargames.com/VI','help':'https://support.rockstargames.com/'},
    {'name':'PUBG: BATTLEGROUNDS (Windows PC)','platform':'Windows PC','website':'https://store.steampowered.com/app/578080/PUBG_BATTLEGROUNDS/','help':'https://support.pubg.com/','desktopLaunch':'steam://run/578080'},
    {'name':'Apex Legends (Windows PC)','platform':'Windows PC','website':'https://store.steampowered.com/app/1172470/Apex_Legends/','help':'https://help.ea.com/en/games/apex-legends/apex-legends/','desktopLaunch':'steam://run/1172470'},
    {'name':'Dota 2 (Windows PC)','platform':'Windows PC','website':'https://store.steampowered.com/app/570/Dota_2/','help':'https://www.dota2.com/','desktopLaunch':'steam://run/570'},
    {'name':'League of Legends (Windows PC)','platform':'Windows PC','website':'https://www.leagueoflegends.com/','help':'https://support-leagueoflegends.riotgames.com/'},
    {'name':'Warframe (Windows PC)','platform':'Windows PC','website':'https://store.steampowered.com/app/230410/Warframe/','help':'https://support.warframe.com/','desktopLaunch':'steam://run/230410'},
    {'name':'Overwatch 2 (Windows PC)','platform':'Windows PC','website':'https://store.steampowered.com/app/2357570/Overwatch_2/','help':'https://us.battle.net/support/en/games/overwatch','desktopLaunch':'steam://run/2357570'},
    {'name':'Team Fortress 2 (Windows PC)','platform':'Windows PC','website':'https://store.steampowered.com/app/440/Team_Fortress_2/','help':'https://help.steampowered.com/','desktopLaunch':'steam://run/440'},
    {'name':'Honor of Kings','package':'com.levelinfinite.sgameGlobal','store':'https://play.google.com/store/apps/details?id=com.levelinfinite.sgameGlobal','website':'https://www.honorofkings.com/','help':'https://www.honorofkings.com/','ios':'https://apps.apple.com/tz/search?term=Honor%20of%20Kings'},
    {'name':'Honor of Kings (PC/Laptop - emulator)','platform':'PC/Laptop emulator','website':'https://www.honorofkings.com/','help':'https://www.honorofkings.com/'},
    {'name':'EA SPORTS FC Mobile','package':'com.ea.gp.fifamobile','store':'https://play.google.com/store/apps/details?id=com.ea.gp.fifamobile','website':'https://www.ea.com/games/ea-sports-fc/fc-mobile','help':'https://help.ea.com/en/games/ea-sports-fc/fc-mobile/','ios':'https://apps.apple.com/tz/search?term=EA%20SPORTS%20FC%20Mobile'},
    {'name':'EA SPORTS FC Mobile (PC/Laptop - emulator)','platform':'PC/Laptop emulator','website':'https://www.ea.com/games/ea-sports-fc/fc-mobile','help':'https://help.ea.com/en/games/ea-sports-fc/fc-mobile/'},
    {'name':'Delta Force','package':'com.proxima.dfm','store':'https://play.google.com/store/apps/details?id=com.proxima.dfm','website':'https://www.playdeltaforce.com/','help':'https://www.playdeltaforce.com/','ios':'https://apps.apple.com/tz/search?term=Delta%20Force'},
    {'name':'Delta Force (Windows PC)','platform':'Windows PC','website':'https://www.playdeltaforce.com/','help':'https://www.playdeltaforce.com/'},
    {'name':'Clash of Clans','package':'com.supercell.clashofclans','store':'https://play.google.com/store/apps/details?id=com.supercell.clashofclans','website':'https://supercell.com/en/games/clashofclans/','help':'https://support.supercell.com/clash-of-clans/en/','ios':'https://apps.apple.com/tz/search?term=Clash%20of%20Clans'},
    {'name':'Clash of Clans (PC/Laptop - emulator)','platform':'PC/Laptop emulator','website':'https://supercell.com/en/games/clashofclans/','help':'https://support.supercell.com/clash-of-clans/en/'},
    {'name':'Standoff 2','package':'com.axlebolt.standoff2','store':'https://play.google.com/store/apps/details?id=com.axlebolt.standoff2','website':'https://standoff2.com/','help':'https://help.standoff2.com/en/','ios':'https://apps.apple.com/tz/search?term=Standoff%202'},
    {'name':'Standoff 2 (PC/Laptop - emulator)','platform':'PC/Laptop emulator','website':'https://standoff2.com/','help':'https://help.standoff2.com/en/'},
  ];
  List<Map<String, dynamic>> _resources = [];
  bool _loading = true;
  bool _busy = false;

  // Compact platform markers shown beside each official game link.
  // Show only platforms with a real destination URL or installed-app route.
  // iPhone is displayed only when an App Store destination is configured.
  Widget _platformIcons(Map<String, String> game) {
    final hasAndroid = (game['package'] ?? '').trim().isNotEmpty;
    final hasIphone = (game['ios'] ?? '').trim().isNotEmpty;
    final platform = (game['platform'] ?? '').toLowerCase();
    final hasLaptop = platform.contains('pc') ||
        platform.contains('windows') ||
        platform.contains('emulator') ||
        (game['desktopLaunch'] ?? '').trim().isNotEmpty;
    final icons = <Widget>[
      if (hasAndroid) const Icon(Icons.android, size: 18, color: Color(0xFF4ADE80)),
      if (hasIphone) const Icon(Icons.phone_iphone, size: 18, color: Color(0xFFCBD5E1)),
      if (hasLaptop) const Icon(Icons.laptop, size: 18, color: Color(0xFF60A5FA)),
    ];
    return Row(mainAxisSize: MainAxisSize.min, children: icons);
  }

  @override
  void initState() { super.initState(); _loadResources(); }

  Future<void> _loadResources() async {
    try {
      final rows = await Supabase.instance.client.from('match_room_game_resources')
        .select('id,game_name,title,resource_type,url,storage_path,file_name,file_size,scan_status,scanned_at')
        .eq('tournament_id', widget.tournamentId).order('created_at', ascending: false);
      if (!mounted) return;
      setState(() { _resources = List<Map<String, dynamic>>.from(rows); _loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _message('${tr('Could not load game resources.')} $e');
    }
  }

  void _message(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: CopyableMessage(value)));
  }

  Future<void> _openUrl(String value, {String? gameName, String? linkTitle}) async {
    final uri = Uri.tryParse(value.trim());
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      _message(tr('Enter a valid https link.'));
      return;
    }
    final openPage = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.open_in_browser_rounded, size: 40),
        title: Text(gameName?.trim().isNotEmpty == true
            ? gameName!.trim() + ' • ' + tr('Available')
            : tr('Open game page')),
        content: Text(
          (linkTitle?.trim().isNotEmpty == true ? linkTitle!.trim() + '\n' : '') +
          tr('You are opening an external website. Continue only if you trust this link.'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(tr('Cancel')),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.open_in_new),
            label: Text(tr('Open page')),
          ),
        ],
      ),
    );
    if (openPage == true &&
        !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      _message(tr('Could not open resource.'));
    }
  }

  Future<void> _openTrustedStorageUrl(String value) async {
    final uri = Uri.tryParse(value);
    if (uri == null || uri.scheme != 'https' ||
        uri.host != 'mljecunjrfgicasyhwac.supabase.co') {
      _message(tr('Could not open resource.'));
      return;
    }
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      _message(tr('Could not open resource.'));
    }
  }

  Future<void> _openOfficialLogin(Map<String, String> game) async {
    final accountUrl = game['account'];
    if (accountUrl != null && accountUrl.trim().isNotEmpty) {
      // Only open a verified publisher account/sign-in portal. Never send
      // the Login action to a store, download page, help article or homepage.
      await _openUrl(accountUrl, gameName: game['name']);
      return;
    }
    // PC/console games do not have Android package IDs. Open the official
    // publisher/game page instead of forcing an Android launch.
    final packageName = game['package'];
    if (packageName == null || packageName.trim().isEmpty) {
      await _openUrl(game['website']!, gameName: game['name']);
      return;
    }
    // Most publishers provide sign-in only inside their official game.
    final androidPackage = packageName;
    try {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        await AndroidIntent(
          action: 'android.intent.action.MAIN',
          category: 'android.intent.category.LAUNCHER',
          package: androidPackage,
        ).launch();
        return;
      }
      if (kIsWeb) {
        final intent = Uri.parse(
          'intent://launch/#Intent;scheme=android-app;package=$androidPackage;end',
        );
        if (await launchUrl(intent, mode: LaunchMode.externalApplication)) return;
      }
    } catch (_) {
      // Do not fall through to a Play Store/download URL.
    }
    _message(tr('This game has no verified web login page. Open the installed official game and sign in there. KICK will not redirect you to a download page.'));
  }

  Future<void> _launchGame(Map<String, String> game) async {
    await _launchGameForDevice(game);
  }

  Future<void> _addLink() async {
    if (!widget.isAdmin || _busy) return;
    final title = TextEditingController();
    final url = TextEditingController();
    String game = _games.first['name']!;
    final saved = await showDialog<bool>(context: context, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
        title: Text(tr('Add game link')),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(
            value: game, decoration: InputDecoration(labelText: tr('Game')),
            items: _games.map((g) => DropdownMenuItem<String>(value: g['name'], child: Text(g['name']!))).toList(),
            onChanged: (v) { if (v != null) setDialog(() => game = v); }),
          const SizedBox(height: 10),
          TextField(controller: title, decoration: InputDecoration(labelText: tr('Link title'))),
          const SizedBox(height: 10),
          TextField(controller: url, keyboardType: TextInputType.url,
            decoration: InputDecoration(labelText: tr('Paste game URL'))),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('Save link'))),
        ],
      )));
    if (saved == true) {
      final uri = Uri.tryParse(url.text.trim());
      if (title.text.trim().isEmpty || uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
        _message(tr('Enter a valid https link.'));
      } else {
        setState(() => _busy = true);
        try {
          final user = Supabase.instance.client.auth.currentUser;
          if (user == null) throw Exception('Sign in first.');
          await Supabase.instance.client.from('match_room_game_resources').insert({
            'tournament_id': widget.tournamentId,
            'game_name': game,
            'title': title.text.trim(),
            'resource_type': 'link',
            'url': uri.toString(),
            'created_by': user.id,
          });
          _message(tr('Resource saved.'));
          await _loadResources();
        } catch (_) {
          _message(tr('Could not save resource.'));
        } finally { if (mounted) setState(() => _busy = false); }
      }
    }
    title.dispose(); url.dispose();
  }

  Future<String?> _chooseGame() async {
    String game = _games.first['name']!;
    return showDialog<String>(context: context, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
        title: Text(tr('Choose game')),
        content: DropdownButtonFormField<String>(
          value: game,
          items: _games.map((g) => DropdownMenuItem<String>(value:g['name'], child:Text(g['name']!))).toList(),
          onChanged: (v) { if (v != null) setDialog(() => game = v); }),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, game), child: Text(tr('Continue'))),
        ],
      )));
  }

  String _mime(String ext) {
    switch (ext) {
      case 'apk': return 'application/vnd.android.package-archive';
      case 'zip': case 'xapk': case 'obb': return 'application/zip';
      case 'pdf': return 'application/pdf';
      case 'mp4': return 'video/mp4';
      default: return 'application/octet-stream';
    }
  }

  Future<void> _uploadFile() async {
    if (!widget.isAdmin || _busy) return;
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom, allowedExtensions: ['apk','xapk','obb','zip','pdf','mp4'],
        allowMultiple: false, withData: true,
      );
      if (picked == null || picked.files.isEmpty) return;
      final file = picked.files.single;
      if (file.size > 200 * 1024 * 1024) {
        _message(tr('This file is too large. Maximum size is 200 MB.')); return;
      }
      final bytes = file.bytes;
      if (bytes == null || bytes.isEmpty) { _message(tr('Select a file to upload.')); return; }
      final game = await _chooseGame();
      if (game == null) return;
      final ext = file.name.contains('.') ? file.name.split('.').last.toLowerCase() : '';
      if (!['apk','xapk','obb','zip','pdf','mp4'].contains(ext)) {
        throw FormatException(tr('Unsupported file type. Use APK, XAPK, OBB, ZIP, PDF or MP4.'));
      }
      setState(() => _busy = true);
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;
      if (user == null) throw Exception('Sign in first.');
      final safeName = file.name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
      final path = '${widget.tournamentId}/${DateTime.now().microsecondsSinceEpoch}_$safeName';
      await client.storage.from(_bucket).uploadBinary(path, bytes,
        fileOptions: FileOptions(contentType:_mime(ext), cacheControl:'3600', upsert:false));
      try {
        await client.from('match_room_game_resources').insert({
          'tournament_id':widget.tournamentId,'game_name':game,'title':file.name,
          'resource_type':'file','storage_path':path,'file_name':file.name,
          'mime_type':_mime(ext),'file_size':file.size,'created_by':user.id,
        });
      } catch (e) {
        try { await client.storage.from(_bucket).remove([path]); } catch (_) {}
        rethrow;
      }
      _message(tr('Resource saved.'));
      await _loadResources();
    } catch (e) { _message('${tr('Could not upload file:')} $e'); }
    finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _openFile(Map<String, dynamic> item) async {
    try {
      final path = item['storage_path']?.toString() ?? '';
      if (path.isEmpty) throw Exception('Missing file path.');
      final signed = await Supabase.instance.client.storage.from(_bucket).createSignedUrl(path, 3600);
      await _openTrustedStorageUrl(signed);
    } catch (e) { _message('${tr('Could not open resource.')} $e'); }
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    if (!widget.isAdmin || _busy) return;
    final yes = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(tr('Delete resource?')),
      content: Text(tr('Remove this resource from this Match Room?')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Cancel'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('Delete'))),
      ],
    ));
    if (yes != true) return;
    setState(() => _busy = true);
    try {
      final client = Supabase.instance.client;
      final path = item['storage_path']?.toString();
      if (path != null && path.isNotEmpty) await client.storage.from(_bucket).remove([path]);
      await client.from('match_room_game_resources').delete().eq('id', item['id'].toString());
      _message(tr('Resource removed.'));
      await _loadResources();
    } catch (e) { _message('${tr('Could not delete resource:')} $e'); }
    finally { if (mounted) setState(() => _busy = false); }
  }

  String _size(dynamic value) {
    final n = (value as num?)?.toInt() ?? 0;
    if (n >= 1024 * 1024) return '${(n / (1024 * 1024)).toStringAsFixed(1)} MB';
    if (n >= 1024) return '${(n / 1024).toStringAsFixed(0)} KB';
    return '$n B';
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(padding: const EdgeInsets.all(14), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.sports_esports, color: Color(0xFF4ADE80), size: 25),
          const SizedBox(width: 9),
          Expanded(child: Text(tr('GAME DOWNLOADS & LINKS'),
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
          if (_busy) const SizedBox(width: 19, height: 19, child: CircularProgressIndicator(strokeWidth:2)),
        ]),
        const SizedBox(height: 12),
        Text(tr('Official game links'), style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        ..._games.map((g) => Card(margin: const EdgeInsets.only(bottom:4), child: ListTile(
          dense: true, visualDensity: const VisualDensity(vertical: -2),
          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
          leading: _platformIcons(g),
          title: Text(g['name']!, style: const TextStyle(fontWeight: FontWeight.w700)),
          trailing: Wrap(spacing:0, children:[
            IconButton(tooltip:tr('Login to game'), icon:const Icon(Icons.login_rounded),
              onPressed:_busy ? null : () => _openOfficialLogin(g)),
            IconButton(tooltip:tr('Account help / recovery'), icon:const Icon(Icons.help_outline),
              onPressed:_busy ? null : () => _openUrl(g['help']!)),
          ]),
          // Platform icons identify Android, iPhone/iPad and PC without extra category cards.
          onTap:_busy ? null : () => _openUrl(g['website']!, gameName:g['name']),
        ))),
        const Divider(height: 22),
        Text(tr('Files shared by tournament Admin'), style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        if (_loading) const Center(child:CircularProgressIndicator())
        else if (_resources.isEmpty) Text(tr('No shared game files yet.'),
          style: const TextStyle(color:Colors.white70))
        else ..._resources.map((item) {
          final isFile = item['resource_type'] == 'file';
          return Card(margin:const EdgeInsets.only(bottom:6), child:ListTile(
            leading:Icon(isFile ? Icons.insert_drive_file : Icons.link, color:const Color(0xFF4ADE80)),
            title:Text(item['title']?.toString() ?? ''),
            subtitle:Text(isFile
              ? '${item['game_name'] ?? ''} • ${_size(item['file_size'])}'
              : '${item['game_name'] ?? ''} • ${tr('External game link')}'),
            trailing:Row(mainAxisSize:MainAxisSize.min, children:[
              IconButton(tooltip:tr('Download'), icon:Icon(isFile ? Icons.download : Icons.open_in_new),
                onPressed:_busy ? null : () => isFile ? _openFile(item) : _openUrl(item['url']?.toString() ?? '', gameName:item['game_name']?.toString(), linkTitle:item['title']?.toString())),
              if (widget.isAdmin) IconButton(tooltip:tr('Delete'), icon:const Icon(Icons.delete_outline),
                onPressed:_busy ? null : () => _delete(item)),
            ]),
          ));
        }),
        if (widget.isAdmin) ...[
          const SizedBox(height:8),
          Wrap(spacing:8, runSpacing:8, children:[
            OutlinedButton.icon(onPressed:_busy ? null : _addLink,
              icon:const Icon(Icons.add_link), label:Text(tr('Add game link'))),
            FilledButton.icon(onPressed:_busy ? null : _uploadFile,
              icon:const Icon(Icons.upload_file), label:Text(tr('Upload game file'))),
          ]),
        ] else Text(tr('Only the tournament Admin can add or remove resources.'),
          style:const TextStyle(fontSize:11, color:Colors.white60)),
        const SizedBox(height:6),
        Text(tr('Use official store links. Only download files you trust.'),
          style:const TextStyle(fontSize:11, color:Colors.white60)),
      ],
    )),
  );
}


class TournamentVoiceChat extends StatefulWidget {
  const TournamentVoiceChat({super.key, required this.tournamentId});
  final String tournamentId;

  @override
  State<TournamentVoiceChat> createState() => _TournamentVoiceChatState();
}

class _TournamentVoiceChatState extends State<TournamentVoiceChat> {
  livekit.Room? _room;
  Timer? _presenceTimer;
  bool _connecting = false;
  bool _connected = false;
  bool _micEnabled = false;
  String _voiceScope = 'group';
  int _remoteCount = 0;
  String? _error;

  Future<void> _joinVoice() async {
    if (_connecting || _connected) return;
    setState(() { _connecting = true; _error = null; });
    livekit.Room? room;
    try {
      final response = await Supabase.instance.client.functions.invoke(
        'livekit-token',
        body: {'tournament_id': widget.tournamentId, 'voice_scope': _voiceScope},
      );
      if (response.status != 200 || response.data is! Map) {
        final data = response.data;
        final message = data is Map ? data['error']?.toString() : null;
        throw Exception(message ?? tr('Imeshindikana kuunganisha sauti'));
      }
      final credentials = Map<String, dynamic>.from(response.data as Map);
      final serverUrl = credentials['server_url']?.toString() ?? '';
      final token = credentials['participant_token']?.toString() ?? '';
      if (serverUrl.isEmpty || token.isEmpty) {
        throw Exception(tr('Huduma ya sauti haijawekwa bado. Admin anahitaji kuweka LiveKit URL, API Key na API Secret kwenye Supabase Secrets.'));
      }
      room = livekit.Room();
      await room.connect(
        serverUrl,
        token,
        roomOptions: const livekit.RoomOptions(adaptiveStream: true, dynacast: true),
      );
      final localParticipant = room.localParticipant;
      if (localParticipant == null) {
        throw Exception(tr('Imeshindikana kupata kipaza sauti'));
      }
      await localParticipant.setMicrophoneEnabled(false);
      if (!mounted) {
        await room.disconnect();
        return;
      }
      _room = room;
      setState(() {
        _connected = true;
        _micEnabled = false;
        _remoteCount = room!.remoteParticipants.length;
      });
      _presenceTimer?.cancel();
      _presenceTimer = Timer.periodic(const Duration(seconds: 2), (_) {
        if (!mounted || _room == null) return;
        final count = _room!.remoteParticipants.length;
        if (count != _remoteCount) setState(() => _remoteCount = count);
      });
    } catch (error) {
      if (room != null) {
        try { await room.disconnect(); } catch (_) {}
      }
      if (mounted) setState(() => _error = error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _connecting = false);
    }
  }

  Future<void> _setMicrophone(bool enabled) async {
    final room = _room;
    if (room == null || !_connected) return;
    try {
      final localParticipant = room.localParticipant;
      if (localParticipant == null) {
        throw Exception(tr('Imeshindikana kupata kipaza sauti'));
      }
      await localParticipant.setMicrophoneEnabled(enabled);
      if (mounted) setState(() => _micEnabled = enabled);
    } catch (error) {
      if (mounted) {
        setState(() => _error = '${tr('Ruhusu matumizi ya kipaza sauti')}: $error');
      }
    }
  }

  Future<void> _leaveVoice() async {
    _presenceTimer?.cancel();
    final room = _room;
    _room = null;
    if (room != null) {
      try { await room.disconnect(); } catch (_) {}
    }
    if (mounted) {
      setState(() {
        _connected = false;
        _connecting = false;
        _micEnabled = false;
        _remoteCount = 0;
      });
    }
  }

  @override
  void dispose() {
    _presenceTimer?.cancel();
    final room = _room;
    if (room != null) {
      room.disconnect();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.graphic_eq, color: Color(0xFF86EFAC)),
              const SizedBox(width: 8),
              Expanded(child: Text(tr('VOICE CHAT'),
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
              if (_connected) const Icon(Icons.circle, color: Colors.greenAccent, size: 9),
            ]),
            const SizedBox(height: 10),
            if (!_connected) ...[
              Wrap(spacing: 8, children: [
                ChoiceChip(
                  selected: _voiceScope == 'group',
                  label: Text(tr('Sauti ya kikundi')),
                  onSelected: (_) => setState(() => _voiceScope = 'group'),
                ),
                ChoiceChip(
                  selected: _voiceScope == 'everyone',
                  label: Text(tr('Watumiaji wote')),
                  onSelected: (_) => setState(() => _voiceScope = 'everyone'),
                ),
              ]),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _connecting ? null : _joinVoice,
                  icon: _connecting
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.mic, size: 22),
                  label: Text(_connecting ? tr('Unaunganisha...') : tr('Washa kipaza sauti')),
                ),
              ),
            ] else ...[
              Row(children: [
                Expanded(child: Text(tr(_voiceScope == 'everyone' ? 'Watumiaji wote' : 'Sauti ya kikundi'), style: const TextStyle(fontWeight: FontWeight.bold))),
              ]),
              Row(children: [
                const Icon(Icons.people_alt_outlined, size: 19),
                const SizedBox(width: 7),
                Expanded(child: Text('${tr('Wachezaji mtandaoni')}: ${_remoteCount + 1}')),
                IconButton(
                  tooltip: _micEnabled ? tr('Zima kipaza sauti') : tr('Washa kipaza sauti'),
                  onPressed: () => _setMicrophone(!_micEnabled),
                  icon: Icon(_micEnabled ? Icons.mic : Icons.mic_off,
                    color: _micEnabled ? Colors.greenAccent : Colors.orangeAccent),
                ),
              ]),
              const SizedBox(height: 8),
              Center(child: GestureDetector(
                onTap: () => _setMicrophone(!_micEnabled),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 17, horizontal: 12),
                  decoration: BoxDecoration(
                    color: _micEnabled ? const Color(0xFF166534) : const Color(0xFF374151),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _micEnabled
                          ? Colors.greenAccent.withValues(alpha: .75)
                          : Colors.orangeAccent.withValues(alpha: .65),
                    ),
                  ),
                  child: Column(children: [
                    Icon(_micEnabled ? Icons.mic : Icons.mic_off,
                      size: 28, color: Colors.white),
                    const SizedBox(height: 5),
                    Text(tr(_micEnabled ? 'Zima kipaza sauti' : 'Washa kipaza sauti'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ]),
                ),
              )),
              const SizedBox(height: 10),
              SizedBox(width: double.infinity, child: OutlinedButton.icon(
                onPressed: _leaveVoice,
                icon: const Icon(Icons.call_end, color: Colors.redAccent),
                label: Text(tr('Ondoka kwenye sauti')),
              )),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: const TextStyle(color: Colors.orangeAccent, fontSize: 12)),
            ],
          ],
        ),
      ),
    );
  }
}

class TournamentLiveChat extends StatefulWidget {
  const TournamentLiveChat({super.key, required this.tournamentId, required this.isAdmin});
  final String tournamentId;
  final bool isAdmin;
  @override
  State<TournamentLiveChat> createState() => _TournamentLiveChatState();
}

class _TournamentLiveChatState extends State<TournamentLiveChat> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<Map<String, dynamic>> _messages = [];
  RealtimeChannel? _channel;
  Timer? _expiryTimer;
  bool _loading = true;
  bool _sending = false;
  bool _savingRetention = false;
  String? _loadError;
  int _retentionMinutes = 1440;

  @override
  void initState() {
    super.initState();
    _channel = Supabase.instance.client
        .channel('tournament-chat-${widget.tournamentId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'tournament_chat_messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'tournament_id',
            value: widget.tournamentId,
          ),
          callback: (payload) {
            final row = Map<String, dynamic>.from(payload.newRecord);
            if (!mounted) return;
            setState(() {
              if (!_messages.any((item) => item['id'] == row['id']) &&
                  _isUnexpired(row)) {
                _messages.add(row);
                _messages.sort((a, b) => (a['created_at'] ?? '')
                    .toString().compareTo((b['created_at'] ?? '').toString()));
              }
            });
            _scrollToLatest();
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.delete,
          schema: 'public',
          table: 'tournament_chat_messages',
          callback: (payload) {
            final deletedId = payload.oldRecord['id']?.toString();
            if (!mounted || deletedId == null) return;
            setState(() => _messages.removeWhere(
              (item) => item['id']?.toString() == deletedId,
            ));
          },
        )
        .subscribe();
    _loadRetention();
    _loadMessages();
    // Re-check expiry while the Match Room is open so messages disappear
    // for everyone even when no new chat message arrives.
    _expiryTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) _loadMessages();
    });
  }

  bool _isUnexpired(Map<String, dynamic> row) {
    final expires = DateTime.tryParse(row['expires_at']?.toString() ?? '');
    return expires == null || expires.isAfter(DateTime.now().toUtc());
  }

  Future<void> _loadRetention() async {
    try {
      final row = await Supabase.instance.client
          .from('tournaments')
          .select('chat_message_retention_minutes')
          .eq('id', widget.tournamentId)
          .single();
      final value = (row['chat_message_retention_minutes'] as num?)?.toInt() ?? 1440;
      if (mounted) setState(() => _retentionMinutes = value);
    } catch (error) {
      debugPrint('Live Chat retention load failed: $error');
    }
  }

  Future<void> _saveRetention() async {
    if (!widget.isAdmin || _savingRetention) return;
    setState(() => _savingRetention = true);
    try {
      // The database trigger recalculates expires_at for every existing message
      // in this tournament whenever the retention window changes.
      await Supabase.instance.client.from('tournaments').update({
        'chat_message_retention_minutes': _retentionMinutes,
      }).eq('id', widget.tournamentId).select('id').single();
      await _loadMessages();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('Muda wa ujumbe umehifadhiwa.'))),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${tr('Imeshindikana kuhifadhi muda')}: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _savingRetention = false);
    }
  }

  Future<void> _loadMessages() async {
    try {
      final rows = await Supabase.instance.client
          .from('tournament_chat_messages')
          .select('id,sender_id,message,created_at,expires_at')
          .eq('tournament_id', widget.tournamentId)
          .gt('expires_at', DateTime.now().toUtc().toIso8601String())
          .order('created_at', ascending: false)
          .limit(100);
      if (!mounted) return;
      final loaded = (rows as List)
          .map((row) => Map<String, dynamic>.from(row))
          .where(_isUnexpired)
          .toList()
          .reversed
          .toList();
      setState(() {
        _messages..clear()..addAll(loaded);
        _loading = false;
        _loadError = null;
      });
      _scrollToLatest();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = error.toString();
      });
    }
  }

  Future<void> _deleteMessage(Map<String, dynamic> message) async {
    final user = Supabase.instance.client.auth.currentUser;
    final id = message['id']?.toString();
    final mine = message['sender_id']?.toString() == user?.id;
    if (id == null || (!mine && !widget.isAdmin)) return;
    try {
      final deleted = await Supabase.instance.client
          .from('tournament_chat_messages')
          .delete()
          .eq('id', id)
          .select('id');
      if (deleted.isEmpty) {
        throw Exception(tr('Huna ruhusa ya kufuta ujumbe huu.'));
      }
      if (mounted) {
        setState(() => _messages.removeWhere(
          (item) => item['id']?.toString() == id,
        ));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('Ujumbe umefutwa kwa washiriki wote.'))),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${tr('Imeshindikana kufuta ujumbe')}: $error')),
        );
      }
    }
  }

  void _scrollToLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    final user = Supabase.instance.client.auth.currentUser;
    if (text.isEmpty || _sending || user == null) return;
    if (text.length > 2000) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Ujumbe usizidi herufi 2,000.'))),
      );
      return;
    }
    setState(() => _sending = true);
    try {
      await Supabase.instance.client.from('tournament_chat_messages').insert({
        'tournament_id': widget.tournamentId,
        'sender_id': user.id,
        'message': text,
      });
      _messageController.clear();
    } catch (error) {
      debugPrint('Tournament chat send failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${tr('Imeshindikana kutuma ujumbe. Tafadhali jaribu tena.')} $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  String _timeLabel(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return '';
    return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  String _retentionLabel(int minutes) {
    if (minutes < 60) return '$minutes ${tr('dakika')}';
    if (minutes == 60) return '1 ${tr('saa')}';
    return '${minutes ~/ 60} ${tr('saa')}';
  }

  @override
  void dispose() {
    _expiryTimer?.cancel();
    _messageController.dispose();
    _scrollController.dispose();
    final channel = _channel;
    if (channel != null) {
      Supabase.instance.client.removeChannel(channel);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = Supabase.instance.client.auth.currentUser?.id;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.forum_outlined, color: Color(0xFF86EFAC)),
              const SizedBox(width: 8),
              Expanded(child: Text(tr('MAZUNGUMZO YA PAPO HAPO'),
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
              const Icon(Icons.circle, size: 9, color: Colors.greenAccent),
              const SizedBox(width: 5),
              Text(tr('LIVE'), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
            ]),
            if (widget.isAdmin) ...[
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: Text(tr('Ujumbe ufutike baada ya'),
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
                DropdownButton<int>(
                  value: [5, 10, 30, 60, 1440].contains(_retentionMinutes)
                      ? _retentionMinutes : 1440,
                  items: [5, 10, 30, 60, 1440].map((minutes) =>
                    DropdownMenuItem<int>(
                      value: minutes,
                      child: Text(minutes == 1440 ? '24 ${tr('saa')}' : _retentionLabel(minutes)),
                    )).toList(),
                  onChanged: _savingRetention ? null : (value) {
                    if (value != null) setState(() => _retentionMinutes = value);
                  },
                ),
                const SizedBox(width: 6),
                IconButton(
                  tooltip: tr('Hifadhi muda'),
                  onPressed: _savingRetention ? null : _saveRetention,
                  icon: _savingRetention
                    ? const SizedBox(width: 18, height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.save_outlined),
                ),
              ]),
            ],
            const SizedBox(height: 12),
            Container(
              height: 280,
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: .18),
                borderRadius: BorderRadius.circular(12),
              ),
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _loadError != null
                      ? Center(child: Text('${tr('Imeshindikana kupakia chat')}: $_loadError'))
                      : _messages.isEmpty
                          ? Center(child: Text(tr('Bado hakuna ujumbe. Anza mazungumzo!'),
                              textAlign: TextAlign.center))
                          : ListView.builder(
                              controller: _scrollController,
                              itemCount: _messages.length,
                              itemBuilder: (context, index) {
                                final message = _messages[index];
                                final senderId = message['sender_id']?.toString() ?? '';
                                final mine = senderId == currentUserId;
                                final canDelete = mine || widget.isAdmin;
                                final sender = mine ? tr('Wewe') :
                                  '${tr('Mshiriki')} ${senderId.length >= 6 ? senderId.substring(0, 6) : senderId}';
                                return Align(
                                  alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                                  child: Container(
                                    constraints: const BoxConstraints(maxWidth: 300),
                                    margin: const EdgeInsets.symmetric(vertical: 4),
                                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: mine ? const Color(0xFF166534) : const Color(0xFF263449),
                                      borderRadius: BorderRadius.circular(13),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Flexible(child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(sender, style: const TextStyle(fontSize: 10,
                                              fontWeight: FontWeight.bold, color: Color(0xFFBBF7D0))),
                                            const SizedBox(height: 3),
                                            SelectableText(message['message']?.toString() ?? '',
                                              style: const TextStyle(color: Colors.white)),
                                            Align(alignment: Alignment.bottomRight,
                                              child: Text(_timeLabel(message['created_at']),
                                                style: const TextStyle(fontSize: 9, color: Colors.white60))),
                                          ],
                                        )),
                                        if (canDelete) ...[
                                          const SizedBox(width: 3),
                                          IconButton(
                                            tooltip: tr('Futa ujumbe'),
                                            visualDensity: VisualDensity.compact,
                                            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                                            padding: EdgeInsets.zero,
                                            onPressed: () => _deleteMessage(message),
                                            icon: const Icon(Icons.delete_outline,
                                              size: 17, color: Colors.white70),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
            ),
            const SizedBox(height: 10),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(child: TextField(
                controller: _messageController,
                minLines: 1,
                maxLines: 4,
                maxLength: 2000,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: tr('Andika ujumbe hapa...'),
                  counterText: '',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                onSubmitted: (_) => _sendMessage(),
              )),
              const SizedBox(width: 8),
              SizedBox(height: 48, child: FilledButton(
                onPressed: _sending ? null : _sendMessage,
                child: _sending
                    ? const SizedBox(width: 18, height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.send, size: 17),
                        const SizedBox(width: 5),
                        Text(tr('Tuma')),
                      ]),
              )),
            ]),
          ],
        ),
      ),
    );
  }
}


class TournamentInsightsPage extends StatefulWidget {
  const TournamentInsightsPage({
    super.key,
    required this.tournamentId,
    required this.tournamentTitle,
  });
  final String tournamentId;
  final String tournamentTitle;

  @override
  State<TournamentInsightsPage> createState() => _TournamentInsightsPageState();
}

class _TournamentInsightsPageState extends State<TournamentInsightsPage> {
  late Future<List<Map<String, dynamic>>> rankings;
  late Future<List<Map<String, dynamic>>> reports;
  late Future<List<Map<String, dynamic>>> matches;
  bool isGroupAdmin = false;
  bool checkingRole = true;
  int matchDurationMinutes = 15;
  DateTime currentTime = DateTime.now();
  Timer? clockTimer;

  @override
  void initState() {
    super.initState();
    rankings = loadRankings();
    reports = loadReports();
    matches = loadMatches();
    clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => currentTime = DateTime.now());
    });
    checkAdminRole();
  }

  Future<List<Map<String, dynamic>>> loadRankings() async {
    final rows = await Supabase.instance.client
      .from('tournament_leaderboard')
      .select('team_name,wins,draws,losses,scored,conceded,goal_difference,points')
      .eq('tournament_id', widget.tournamentId)
      .order('points', ascending: false)
      .order('goal_difference', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> loadReports() async {
    final rows = await Supabase.instance.client
      .from('player_reports')
      .select('id,reporter_id,reported_user_id,category,description,status,admin_note,created_at')
      .eq('tournament_id', widget.tournamentId)
      .order('created_at', ascending: false)
      .limit(50);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> loadMatches() async {
    final tournament = await Supabase.instance.client.from('tournaments')
      .select('match_duration_minutes').eq('id', widget.tournamentId).single();
    matchDurationMinutes = (tournament['match_duration_minutes'] as num?)?.toInt() ?? 15;
    final rows = await Supabase.instance.client.from('tournament_matches')
      .select('id,round_name,match_number,scheduled_at,status,score_a,score_b')
      .eq('tournament_id', widget.tournamentId)
      .order('scheduled_at');
    return List<Map<String, dynamic>>.from(rows);
  }

  String formatMatchTime(Map<String, dynamic> match) {
    final scheduled = DateTime.tryParse(match['scheduled_at']?.toString() ?? '');
    if (scheduled == null) return 'Muda haijapangwa';
    final status = match['status']?.toString().toLowerCase() ?? 'scheduled';
    final live = status == 'live' || status == 'in_progress';
    final target = live
      ? scheduled.add(Duration(minutes: matchDurationMinutes))
      : currentTime.isBefore(scheduled)
        ? scheduled
        : scheduled.add(Duration(minutes: matchDurationMinutes));
    final remaining = target.difference(currentTime);
    if (remaining.isNegative) return 'Muda wa mechi umeisha';
    final hours = remaining.inHours;
    final minutes = remaining.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = remaining.inSeconds.remainder(60).toString().padLeft(2, '0');
    return live
      ? 'Muda uliobaki: ${hours.toString().padLeft(2, '0')}:$minutes:$seconds'
      : currentTime.isBefore(scheduled)
        ? 'Inaanza baada ya: ${hours.toString().padLeft(2, '0')}:$minutes:$seconds'
        : 'Muda wa mechi umeisha';
  }

  @override
  void dispose() {
    clockTimer?.cancel();
    super.dispose();
  }

  Future<void> checkAdminRole() async {
    try {
      final tournament = await Supabase.instance.client.from('tournaments')
        .select('created_by').eq('id', widget.tournamentId).single();
      final user = Supabase.instance.client.auth.currentUser;
      // Reports administration is also restricted to the tournament creator.
      isGroupAdmin = user != null && tournament['created_by']?.toString() == user.id;
    } catch (error) {
      isGroupAdmin = false;
      debugPrint('Tournament creator check failed: $error');
    } finally {
      if (mounted) setState(() => checkingRole = false);
    }
  }

  Future<void> sendReport() async {
    final descriptionController = TextEditingController();
    final reportedUserController = TextEditingController();
    String category = 'cheating';
    final sent = await showPassThroughDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, updateDialog) => AlertDialog(
          title: const Text('Ripoti mchezaji'),
          content: SingleChildScrollView(child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: category,
                decoration: InputDecoration(labelText: tr('Aina ya tatizo')),
                items: const [
                  DropdownMenuItem(value: 'cheating', child: Text('Udanganyifu / Cheat')),
                  DropdownMenuItem(value: 'abuse', child: Text('Matusi')),
                  DropdownMenuItem(value: 'harassment', child: Text('Unyanyasaji')),
                  DropdownMenuItem(value: 'spam', child: Text('Spam')),
                  DropdownMenuItem(value: 'other', child: Text('Nyingine')),
                ],
                onChanged: (value) { if (value != null) updateDialog(() => category = value); },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: reportedUserController,
                decoration: InputDecoration(labelText: tr('Player ID (si lazima)')),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descriptionController,
                minLines: 3,
                maxLines: 5,
                decoration: InputDecoration(labelText: tr('Eleza kilichotokea (herufi 10+)')),
              ),
            ],
          )),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Ghairi')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Tuma ripoti')),
          ],
        ),
      ),
    );
    if (sent != true) {
      descriptionController.dispose();
      reportedUserController.dispose();
      return;
    }
    final user = Supabase.instance.client.auth.currentUser;
    final description = descriptionController.text.trim();
    final reportedId = reportedUserController.text.trim();
    descriptionController.dispose();
    reportedUserController.dispose();
    final uuidPattern = RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');
    if (user == null || description.length < 10) {
      showMessage('Ingia na eleza tatizo kwa angalau herufi 10.');
      return;
    }
    if (reportedId.isNotEmpty && !uuidPattern.hasMatch(reportedId)) {
      showMessage('Player ID lazima iwe UUID sahihi, au acha sehemu hiyo wazi.');
      return;
    }
    try {
      await Supabase.instance.client.from('player_reports').insert({
        'tournament_id': widget.tournamentId,
        'reporter_id': user.id,
        'reported_user_id': reportedId.isEmpty ? null : reportedId,
        'category': category,
        'description': description,
      });
      showMessage('Ripoti imetumwa kwa Admin wa group.');
      setState(() => reports = loadReports());
    } catch (e) {
      showMessage('Ripoti haijatumwa: $e');
    }
  }

  Future<void> updateReport(String reportId, String status) async {
    final noteController = TextEditingController();
    final note = await showPassThroughDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Maelezo ya Admin'),
        content: TextField(
          controller: noteController,
          minLines: 2,
          maxLines: 4,
          maxLength: 1000,
          decoration: InputDecoration(
            labelText: tr('Andika hatua au maelezo (si lazima)'),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Ghairi')),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, noteController.text.trim()),
            child: const Text('Hifadhi'),
          ),
        ],
      ),
    );
    noteController.dispose();
    if (note == null) return;
    try {
      await Supabase.instance.client.from('player_reports').update({
        'status': status,
        'admin_note': note.isEmpty ? null : note,
        'resolved_at': status == 'resolved' || status == 'dismissed'
          ? DateTime.now().toUtc().toIso8601String() : null,
      }).eq('id', reportId);
      showMessage('Hali na maelezo ya ripoti yamesasishwa.');
      setState(() => reports = loadReports());
    } catch (e) {
      showMessage('Imeshindikana kusasisha ripoti: $e');
    }
  }

  void showMessage(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: CopyableMessage(value)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.tournamentTitle, maxLines: 1, overflow: TextOverflow.ellipsis)),
    body: RefreshIndicator(
      onRefresh: () async {
        setState(() { rankings = loadRankings(); reports = loadReports(); matches = loadMatches(); });
        await Future.wait([rankings, reports, matches]);
      },
      child: ListView(padding: const EdgeInsets.all(16), children: [
        const SectionTitle(title: 'leaderboard_title'),
        const SizedBox(height: 8),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: rankings,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
            if (snapshot.hasError) return EmptyState(message: 'Rankings hazijapatikana: ${snapshot.error}');
            final rows = snapshot.data ?? [];
            if (rows.isEmpty) return const EmptyState(message: 'no_results_yet');
            return Card(child: Column(children: [
              ListTile(title: Text(tr('team_label'), style: const TextStyle(fontWeight: FontWeight.bold)),
                trailing: Text(tr('points_label'), style: const TextStyle(fontWeight: FontWeight.bold))),
              ...rows.asMap().entries.map((entry) {
                final row = entry.value;
                return ListTile(
                  leading: CircleAvatar(child: Text('${entry.key + 1}')),
                  title: Text(row['team_name']?.toString() ?? 'Timu'),
                  subtitle: Text('${tr('wins_label')}: ${row['wins']} • ${tr('draws_label')}: ${row['draws']} • ${tr('losses_label')}: ${row['losses']} • ${tr('goal_difference_label')}: ${row['goal_difference']}'),
                  trailing: Text('${row['points']}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
                );
              }),
            ]));
          },
        ),
        const SizedBox(height: 22),
        const SectionTitle(title: 'match_timer_title'),
        const SizedBox(height: 8),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: matches,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
            if (snapshot.hasError) return EmptyState(message: 'Ratiba haijapatikana: ${snapshot.error}');
            final rows = snapshot.data ?? [];
            if (rows.isEmpty) return const EmptyState(message: 'Bado hakuna mechi zilizopangwa.');
            return Column(children: rows.map((match) => Card(child: ListTile(
              leading: const Icon(Icons.timer_outlined, color: Color(0xFFF97316)),
              title: Text('${match['round_name'] ?? 'Mechi'} • #${match['match_number'] ?? ''}'),
              subtitle: Text('Hali: ${match['status'] ?? 'scheduled'} • ${match['score_a'] ?? 0} - ${match['score_b'] ?? 0}'),
              trailing: Text(formatMatchTime(match), textAlign: TextAlign.end,
                style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF86EFAC))),
            ))).toList());
          },
        ),
        const SizedBox(height: 22),
        Row(children: [
          const Expanded(child: SectionTitle(title: 'reports_title')),
          FilledButton.tonalIcon(onPressed: sendReport, icon: const Icon(Icons.flag_outlined), label: const Text('Ripoti')),
        ]),
        const SizedBox(height: 8),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: reports,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
            if (snapshot.hasError) return EmptyState(message: 'Reports hazijapatikana: ${snapshot.error}');
            final rows = snapshot.data ?? [];
            if (rows.isEmpty) return const EmptyState(message: 'Hakuna ripoti zilizotumwa.');
            return Column(children: rows.map((row) => Card(child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(row['category'].toString().toUpperCase(), style: const TextStyle(fontWeight: FontWeight.bold))),
                  Chip(label: Text(row['status'].toString())),
                ]),
                Text(row['description'].toString()),
                if (row['admin_note'] != null) Text('Admin: ${row['admin_note']}'),
                if (!checkingRole && isGroupAdmin && !['resolved', 'dismissed'].contains(row['status']))
                  Wrap(spacing: 8, children: [
                    TextButton(onPressed: () => updateReport(row['id'].toString(), 'reviewing'), child: const Text('Inachunguzwa')),
                    TextButton(onPressed: () => updateReport(row['id'].toString(), 'resolved'), child: const Text('Tatua')),
                    TextButton(onPressed: () => updateReport(row['id'].toString(), 'dismissed'), child: const Text('Funga')),
                  ]),
              ]),
            ))).toList());
          },
        ),
      ]),
    ),
  );
}


String _ucPrizeText(String key) {
  const labels = {
    'en': {'uc_type':'PUBG Mobile UC','uc_amount':'UC amount','pubg_id':'PUBG Player ID','uc_help':'Enter the winner’s PUBG Player ID. UC delivery is confirmed manually by the tournament admin.','uc_saved':'UC prize saved successfully.','uc_validation':'Enter a valid UC amount and PUBG Player ID.','uc_delivered':'UC delivery reference (optional)'},
    'sw': {'uc_type':'UC za PUBG Mobile','uc_amount':'Kiasi cha UC','pubg_id':'PUBG Player ID','uc_help':'Weka PUBG Player ID ya mshindi. Admin atathibitisha kutuma UC mwenyewe.','uc_saved':'Zawadi ya UC imehifadhiwa.','uc_validation':'Weka kiasi sahihi cha UC na PUBG Player ID.','uc_delivered':'Namba ya uthibitisho wa UC (si lazima)'},
    'fr': {'uc_type':'UC PUBG Mobile','uc_amount':'Quantité d’UC','pubg_id':'ID joueur PUBG','uc_help':'Saisissez l’ID PUBG du gagnant. L’administrateur confirme manuellement la livraison.','uc_saved':'Récompense UC enregistrée.','uc_validation':'Saisissez une quantité UC et un ID PUBG valides.','uc_delivered':'Référence de livraison UC (facultatif)'},
    'ar': {'uc_type':'شدات PUBG Mobile','uc_amount':'كمية UC','pubg_id':'معرّف لاعب PUBG','uc_help':'أدخل معرّف PUBG للفائز. يؤكد المسؤول تسليم UC يدويًا.','uc_saved':'تم حفظ جائزة UC.','uc_validation':'أدخل كمية UC ومعرّف PUBG صحيحين.','uc_delivered':'مرجع تسليم UC (اختياري)'}
  };
  return labels[appLanguage.value]?[key] ?? labels['en']![key] ?? key;
}

class AdminTournamentPrizesPage extends StatefulWidget {
  const AdminTournamentPrizesPage({super.key, required this.tournamentId, required this.tournamentTitle});
  final String tournamentId;
  final String tournamentTitle;
  @override
  State<AdminTournamentPrizesPage> createState() => _AdminTournamentPrizesPageState();
}

class _AdminTournamentPrizesPageState extends State<AdminTournamentPrizesPage> {
  late Future<List<Map<String, dynamic>>> prizes;
  bool saving = false;
  @override
  bool _dashboardUnlocked = false;
  void initState() {
    super.initState();
    prizes = Future.value([]);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final ok = await _verifyPrizeAdminPassword();
      if (!mounted) return;
      setState(() => _dashboardUnlocked = ok);
      if (ok) await refresh();
    });
  }

  Future<List<Map<String, dynamic>>> loadPrizes() async {
    final rows = await Supabase.instance.client.from('tournament_prizes').select()
      .eq('tournament_id', widget.tournamentId).order('created_at');
    return List<Map<String, dynamic>>.from(rows);
  }
  Future<void> refresh() async { setState(() => prizes = loadPrizes()); await prizes; }

  Future<bool> _verifyPrizeAdminPassword() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ingia kwenye akaunti ya Group Admin kwanza.')),
        );
      }
      return false;
    }

    final controller = TextEditingController();
    String? errorText;
    bool checking = false;
    try {
      final tournament = await client
          .from('tournaments')
          .select('group_id')
          .eq('id', widget.tournamentId)
          .maybeSingle();
      final groupId = tournament?['group_id']?.toString();
      if (groupId == null || groupId.isEmpty) {
        throw Exception('Mashindano haya hayajaunganishwa na Group.');
      }

      final verified = await showDialog<bool>(
        context: context,
        useRootNavigator: true,
        barrierDismissible: false,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: const Text('THIBITISHA PASSWORD YA ADMIN WA GROUP'),
            content: TextField(
              controller: controller,
              obscureText: true,
              autofocus: true,
              textInputAction: TextInputAction.done,
              keyboardType: TextInputType.visiblePassword,
              enableSuggestions: false,
              autocorrect: false,
              onChanged: (_) => setDialogState(() {}),
              onSubmitted: (_) {
                if (!checking && controller.text.trim().isNotEmpty) {
                  FocusScope.of(dialogContext).unfocus();
                }
              },
              decoration: InputDecoration(
                labelText: tr('Password / PIN ya Admin'),
                errorText: errorText,
                border: const OutlineInputBorder(),
              ),
            ),
            actions: [
              TextButton(
                onPressed: checking
                    ? null
                    : () => Navigator.of(dialogContext, rootNavigator: true).pop(false),
                child: const Text('Ghairi'),
              ),
              FilledButton(
                onPressed: checking || controller.text.trim().isEmpty
                    ? null
                    : () async {
                        setDialogState(() {
                          checking = true;
                          errorText = null;
                        });
                        try {
                          final response = await client.rpc(
                            'verify_group_admin_pin',
                            params: {
                              'p_group_id': groupId,
                              'p_pin': controller.text.trim(),
                            },
                          );
                          final valid = response == true;
                          if (!dialogContext.mounted) return;
                          if (valid) {
                            Navigator.of(dialogContext, rootNavigator: true).pop(true);
                          } else {
                            setDialogState(() {
                              checking = false;
                              errorText = 'Password/PIN si sahihi au huna ruhusa ya Admin.';
                            });
                          }
                        } catch (error) {
                          if (!dialogContext.mounted) return;
                          setDialogState(() {
                            checking = false;
                            errorText = 'Imeshindikana kuthibitisha: $error';
                          });
                        }
                      },
                child: checking
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('THIBITISHA'),
              ),
            ],
          ),
        ),
      );
      return verified == true;
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Imeshindikana kufungua uthibitisho wa Admin: $error')),
        );
      }
      return false;
    } finally {
      controller.dispose();
    }
  }

  Future<void> addPrize() async {
    final authorized = await _verifyPrizeAdminPassword();
    if (!authorized || !mounted) return;

    final title = TextEditingController();
    final description = TextEditingController();
    final amount = TextEditingController();
    final winner = TextEditingController();
    final ucAmount = TextEditingController();
    final pubgPlayerId = TextEditingController();
    String type = 'cash';
    String prizeCurrency = 'TZS';
    try {
      final tournamentCurrency = await Supabase.instance.client.from('tournaments')
        .select('currency_code').eq('id', widget.tournamentId).single();
      prizeCurrency = tournamentCurrency['currency_code']?.toString() ?? 'TZS';
      final form = await showDialog<Map<String, String>>(
        context: context,
        useRootNavigator: true,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: const Text('ONGEZA ZAWADI'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    value: type,
                    decoration: InputDecoration(labelText: tr('Aina ya zawadi')),
                    items: [
                      const DropdownMenuItem(value: 'cash', child: Text('Fedha taslimu')),
                      const DropdownMenuItem(value: 'item', child: Text('Zawadi ya kitu')),
                      DropdownMenuItem(value: 'uc', child: Text(_ucPrizeText('uc_type'))),
                    ],
                    onChanged: (value) => setDialogState(() => type = value ?? 'cash'),
                  ),
                  TextField(
                    controller: title,
                    decoration: InputDecoration(labelText: tr('Jina la zawadi')),
                  ),
                  TextField(
                    controller: description,
                    decoration: InputDecoration(labelText: tr('Maelezo (hiari)')),
                  ),
                  if (type == 'cash') ...[
                    TextField(
                      controller: amount,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: tr('Kiasi') + ' (' + prizeCurrency + ')'),
                    ),
                    InputDecorator(decoration: InputDecoration(labelText: tr('Sarafu ya zawadi')), child: Text(prizeCurrency)),
                  ],
                  if (type == 'uc') ...[
                    TextField(controller: ucAmount, keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: _ucPrizeText('uc_amount'))),
                    TextField(controller: pubgPlayerId,
                      decoration: InputDecoration(labelText: _ucPrizeText('pubg_id'))),
                    Padding(padding: const EdgeInsets.only(top: 8), child: Text(_ucPrizeText('uc_help'))),
                  ],
                  TextField(
                    controller: winner,
                    decoration: InputDecoration(labelText: tr('Jina la mshindi (hiari)')),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext, rootNavigator: true).pop(),
                child: const Text('Ghairi'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext, rootNavigator: true).pop({
                  'type': type,
                  'title': title.text.trim(),
                  'description': description.text.trim(),
                  'amount': amount.text.trim(),
                  'winner': winner.text.trim(),
                  'currency': type == 'uc' ? 'UC' : prizeCurrency,
                  'uc_amount': ucAmount.text.trim(),
                  'pubg_player_id': pubgPlayerId.text.trim(),
                }),
                child: const Text('Hifadhi'),
              ),
            ],
          ),
        ),
      );

      if (form == null) return;
      final prizeTitle = form['title'] ?? '';
      final prizeAmount = double.tryParse(form['amount'] ?? '');
      final ucValue = int.tryParse(form['uc_amount'] ?? '');
      if (prizeTitle.length < 2 ||
          (form['type'] == 'cash' && (prizeAmount == null || prizeAmount < 1)) ||
          (form['type'] == 'uc' && ((ucValue == null || ucValue < 1) || (form['pubg_player_id'] ?? '').trim().length < 3))) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(form['type'] == 'uc' ? _ucPrizeText('uc_validation') : 'Weka jina la zawadi na kiasi sahihi cha fedha.')),
          );
        }
        return;
      }

      setState(() => saving = true);
      await Supabase.instance.client.from('tournament_prizes').insert({
        'tournament_id': widget.tournamentId,
        'prize_type': form['type'],
        'title': prizeTitle,
        'description': form['description'] ?? '',
        'amount': form['type'] == 'cash' ? prizeAmount : null,
        'amount_tzs': form['type'] == 'cash' && form['currency'] == 'TZS' ? prizeAmount!.round() : null,
        'uc_amount': form['type'] == 'uc' ? ucValue : null,
        'game_player_id': form['type'] == 'uc' ? form['pubg_player_id'] : null,
        'currency_code': form['type'] == 'uc' ? 'UC' : (form['currency'] ?? 'TZS'),
        'winner_name': (form['winner'] ?? '').isEmpty ? null : form['winner'],
        'fulfillment_status': 'pending',
      });
      await refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(form['type'] == 'uc' ? _ucPrizeText('uc_saved') : 'Zawadi imehifadhiwa kikamilifu.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Imeshindikana kuhifadhi zawadi: $error')),
        );
      }
    } finally {
      title.dispose();
      description.dispose();
      amount.dispose();
      winner.dispose();
      ucAmount.dispose();
      pubgPlayerId.dispose();
      if (mounted && saving) setState(() => saving = false);
    }
  }

  Future<void> updatePrize(String id, String status, {bool isUc = false}) async {
    final authorized = await _verifyPrizeAdminPassword();
    if (!authorized || !mounted) return;
    try {
      final update = <String, dynamic>{'fulfillment_status': status};
      if (isUc && status == 'delivered') {
        final reference = TextEditingController();
        final value = await showDialog<String>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(_ucPrizeText('uc_delivered')),
            content: TextField(
              controller: reference,
              decoration: InputDecoration(labelText: _ucPrizeText('uc_delivered')),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Ruka')),
              FilledButton(onPressed: () => Navigator.pop(dialogContext, reference.text.trim()), child: const Text('Hifadhi')),
            ],
          ),
        );
        reference.dispose();
        if (value == null) return;
        if (value.isNotEmpty) update['fulfillment_reference'] = value;
      }
      await Supabase.instance.client
          .from('tournament_prizes')
          .update(update)
          .eq('id', id)
          .eq('tournament_id', widget.tournamentId);
      await refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Hali ya zawadi imebadilishwa.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Imeshindikana kubadili hali ya zawadi: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_dashboardUnlocked) {
      return Scaffold(
        appBar: AppBar(title: const Text('ADMIN DASHBOARD')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.lock, size: 48),
              const SizedBox(height: 12),
              const Text('Dashboard imefungwa. Thibitisha password ya Admin ili kuendelea.'),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () async {
                  final ok = await _verifyPrizeAdminPassword();
                  if (!mounted) return;
                  setState(() => _dashboardUnlocked = ok);
                  if (ok) await refresh();
                },
                icon: const Icon(Icons.lock_open),
                label: const Text('Fungua Dashboard'),
              ),
            ]),
          ),
        ),
      );
    }
    return Scaffold(
    appBar: AppBar(title: const Text('USIMAMIZI WA ZAWADI')),
    floatingActionButton: FloatingActionButton.extended(onPressed: saving ? null : addPrize,
      icon: const Icon(Icons.add), label: const Text('Ongeza zawadi')),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      Text(widget.tournamentTitle, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      const Text('Admin wa mashindano haya anaweza kuweka zawadi za fedha au vitu na kusasisha utoaji wake.'),
      const SizedBox(height: 12),
      FutureBuilder<List<Map<String, dynamic>>>(future: prizes, builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return Text('Imeshindikana kupakia zawadi: ${snapshot.error}');
        final rows = snapshot.data ?? [];
        if (rows.isEmpty) return const EmptyState(message: 'Bado hakuna zawadi zilizowekwa.');
        return Column(children: rows.map((p) {
          final cash = p['prize_type'] == 'cash';
          final uc = p['prize_type'] == 'uc';
          final status = p['fulfillment_status']?.toString() ?? 'pending';
          return Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Icon(uc ? Icons.stars : cash ? Icons.payments : Icons.card_giftcard, color: const Color(0xFFF97316)),
                const SizedBox(width: 8), Expanded(child: Text(p['title']?.toString() ?? 'Zawadi',
                  style: const TextStyle(fontWeight: FontWeight.bold))),
                Chip(label: Text(status == 'delivered' ? 'Imetolewa' : status == 'awarded' ? 'Imekabidhiwa' : 'Inasubiri'))]),
              if (cash) Text('${p['amount'] ?? p['amount_tzs'] ?? 0} ${p['currency_code'] ?? 'TZS'}', style: const TextStyle(fontWeight: FontWeight.bold)),
              if (uc) Text('${p['uc_amount'] ?? 0} UC', style: const TextStyle(fontWeight: FontWeight.bold)),
              if (uc && (p['game_player_id'] ?? '').toString().isNotEmpty) Text('PUBG ID: ${p['game_player_id']}'),
              if (uc && (p['fulfillment_reference'] ?? '').toString().isNotEmpty) Text('${_ucPrizeText('uc_delivered')}: ${p['fulfillment_reference']}'),
              if ((p['description'] ?? '').toString().isNotEmpty) Text(p['description'].toString()),
              if ((p['winner_name'] ?? '').toString().isNotEmpty) Text('Mshindi: ${p['winner_name']}'),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                OutlinedButton(onPressed: status == 'awarded' ? null : () => updatePrize(p['id'].toString(), 'awarded'),
                  child: const Text('Thibitisha mshindi')),
                FilledButton.tonal(onPressed: status == 'delivered' ? null : () => updatePrize(p['id'].toString(), 'delivered', isUc: uc),
                  child: const Text('Weka imetolewa')),
              ]),
            ])));
        }).toList());
      }),
    ]),
  );
  }
}



class AdminTournamentFinancePage extends StatefulWidget {
  const AdminTournamentFinancePage({super.key, required this.tournamentId, required this.tournamentTitle});
  final String tournamentId;
  final String tournamentTitle;
  @override
  State<AdminTournamentFinancePage> createState() => _AdminTournamentFinancePageState();
}

class _AdminTournamentFinancePageState extends State<AdminTournamentFinancePage> {
  bool loading = true, allowed = false, saving = false;
  String? groupId;
  final fee = TextEditingController();
  final provider = TextEditingController();
  final holder = TextEditingController();
  final account = TextEditingController();
  final phone = TextEditingController();
  final title = TextEditingController();
  final description = TextEditingController();
  final amount = TextEditingController();
  String accountType = 'mobile_money';
  String entryType = 'budget';
  String currency = 'TZS';
  String tournamentCurrency = 'TZS';
  String? editingFinanceEntryId;
  List<Map<String, dynamic>> financeEntries = [];
  Map<String, dynamic>? revenueStatus;

  @override
  void initState() { super.initState(); _load(); }

  @override
  void dispose() {
    fee.dispose(); provider.dispose(); holder.dispose(); account.dispose(); phone.dispose();
    title.dispose(); description.dispose(); amount.dispose(); super.dispose();
  }

  Future<void> _load() async {
    try {
      final c = Supabase.instance.client;
      final u = c.auth.currentUser;
      final t = await c.from('tournaments').select('created_by,group_id,entry_fee_tzs,entry_fee_amount,currency_code')
        .eq('id', widget.tournamentId).single();
      groupId = t['group_id']?.toString();
      final creator = t['created_by']?.toString() == u?.id;
      var admin = creator;
      if (!admin && groupId != null && u != null) {
        final row = await c.from('group_members').select('id').eq('group_id', groupId!)
          .eq('user_id', u.id).inFilter('role', ['owner','admin']).maybeSingle();
        admin = row != null;
      }
      if (admin && groupId != null && groupId!.isNotEmpty) {
        final pin = TextEditingController();
        final ok = await showDialog<bool>(context: context, barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            title: const Text('THIBITISHA PASSWORD YA ADMIN'),
            content: TextField(controller: pin, obscureText: true,
              decoration: InputDecoration(labelText: tr('Password / PIN ya Admin'))),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Ghairi')),
              FilledButton(onPressed: () async {
                try {
                  final v = await c.rpc('verify_group_admin_pin',
                    params: {'p_group_id': groupId, 'p_pin': pin.text.trim()});
                  if (ctx.mounted) Navigator.pop(ctx, v == true);
                } catch (_) { if (ctx.mounted) Navigator.pop(ctx, false); }
              }, child: const Text('THIBITISHA')),
            ]));
        pin.dispose();
        allowed = ok == true;
      } else { allowed = admin; }
      tournamentCurrency = t['currency_code']?.toString() ?? 'TZS';
      currency = tournamentCurrency;
      fee.text = (t['entry_fee_amount'] ?? t['entry_fee_tzs'] ?? 0).toString();
      if (allowed) {
        try {
          final status = await c.rpc('get_tournament_revenue_status',
            params: {'p_tournament_id': widget.tournamentId});
          if (status is Map) revenueStatus = Map<String, dynamic>.from(status);
        } catch (revenueError) {
          debugPrint('Revenue limit status load failed: $revenueError');
        }
        await _loadFinanceEntries();
        final existing = await c.from('tournament_admin_payment_accounts')
          .select('payment_type,provider_name,account_holder,account_number,phone_number')
          .eq('admin_user_id', u!.id).eq('is_active', true).limit(1).maybeSingle();
        if (existing != null) {
          accountType = existing['payment_type']?.toString() ?? 'mobile_money';
          provider.text = existing['provider_name']?.toString() ?? '';
          holder.text = existing['account_holder']?.toString() ?? '';
          account.text = existing['account_number']?.toString() ?? '';
          phone.text = existing['phone_number']?.toString() ?? '';
        }
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Imeshindikana: $e')));
    } finally { if (mounted) setState(() => loading = false); }
  }

  Future<void> _saveFee() async {
    final n = double.tryParse(fee.text.trim());
    if (n == null || n < 0 || n > 1000000000000) { _message('Weka bei sahihi.'); return; }
    await _run(() async {
      await Supabase.instance.client.from('tournaments')
        .update({'entry_fee_amount': n, 'entry_fee_tzs': tournamentCurrency == 'TZS' ? n.round() : 0, 'currency_code': tournamentCurrency}).eq('id', widget.tournamentId);
      _message('Bei ya kuingia imehifadhiwa.');
    });
  }

  Future<void> _saveAccount() async {
    if (provider.text.trim().length < 2 || holder.text.trim().length < 2 ||
        account.text.trim().length < 4) { _message('Jaza jina la mtoa huduma, jina la mmiliki na namba sahihi.'); return; }
    await _run(() async {
      final c = Supabase.instance.client;
      final u = c.auth.currentUser!;
      await c.from('tournament_admin_payment_accounts').upsert({
        'admin_user_id': u.id, 'payment_type': accountType,
        'provider_name': provider.text.trim(), 'account_holder': holder.text.trim(),
        'account_number': account.text.trim(), 'phone_number': phone.text.trim(),
        'is_active': true,
      }, onConflict: 'admin_user_id,payment_type,provider_name,account_number');
      _message('Namba ya malipo imehifadhiwa.');
    });
  }

  String _revenueMoney(dynamic value) {
    final n = (value as num?)?.toInt() ?? 0;
    return 'TZS ' + n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');
  }

  Widget _revenueLimitCard() {
    final s = revenueStatus;
    if (s == null) return const SizedBox.shrink();
    final unlimited = s['is_unlimited'] == true;
    final reportRequired = s['report_required'] == true;
    final limitReached = s['limit_reached'] == true || s['subscription_status'] == 'suspended';
    return Card(
      color: limitReached || reportRequired
          ? Theme.of(context).colorScheme.errorContainer
          : Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr('Organizer revenue limit'), style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text('${tr('Plan')}: ${s['plan_code'] ?? '-'}'),
          Text('${tr('Verified entry-fee revenue')}: ${_revenueMoney(s['paid_revenue_tzs'])}'),
          Text('${tr('Income you reported')}: ${_revenueMoney(s['reported_income_tzs'])}'),
          Text('${tr('Participants who paid')}: ${s['participant_count'] ?? 0}'),
          Text('${tr('Monthly revenue limit')}: ${unlimited ? tr('Unlimited') : _revenueMoney(s['limit_tzs'])}'),
          if (!unlimited) Text('${tr('Remaining limit')}: ${_revenueMoney(s['remaining_tzs'])}'),
          if (reportRequired) ...[
            const SizedBox(height: 8),
            Text(tr('Enter income for every tournament with paid participants before continuing.'),
              style: const TextStyle(fontWeight: FontWeight.w800)),
          ],
          if (limitReached) ...[
            const SizedBox(height: 8),
            Text(tr('Revenue limit reached. Upgrade to Pro or Business to resume service.'),
              style: const TextStyle(fontWeight: FontWeight.w900)),
          ],
        ]),
      ),
    );
  }

  Future<void> _loadFinanceEntries() async {
    final rows = await Supabase.instance.client
      .from('tournament_financial_entries')
      .select('id,entry_type,title,description,amount,currency_code,created_at')
      .eq('tournament_id', widget.tournamentId)
      .order('created_at', ascending: false);
    financeEntries = List<Map<String, dynamic>>.from(rows);
  }

  void _editFinanceEntry(Map<String, dynamic> row) {
    setState(() {
      editingFinanceEntryId = row['id'].toString();
      entryType = row['entry_type']?.toString() ?? 'income';
      title.text = row['title']?.toString() ?? '';
      description.text = row['description']?.toString() ?? '';
      amount.text = row['amount']?.toString() ?? '';
      currency = tournamentCurrency;
    });
    _message('Badilisha taarifa kisha bonyeza kitufe cha kuhifadhi.');
  }

  Future<void> _addFinanceEntry({String? forcedEntryType}) async {
    final n = double.tryParse(amount.text.trim());
    if (title.text.trim().length < 2 || n == null || n < 0) {
      _message('Weka jina na kiasi sahihi.'); return;
    }
    if ((forcedEntryType ?? entryType) == 'income' && (n <= 0 || currency != tournamentCurrency)) {
      _message(tr('Income report must use the tournament currency and be positive.'));
      return;
    }
    await _run(() async {
      final c = Supabase.instance.client;
      final values = {
        'entry_type': forcedEntryType ?? entryType,
        'title': title.text.trim(),
        'description': description.text.trim(),
        'amount': n,
        'currency_code': currency,
      };
      if (editingFinanceEntryId != null) {
        await c.from('tournament_financial_entries').update(values)
          .eq('id', editingFinanceEntryId!)
          .eq('tournament_id', widget.tournamentId);
      } else {
        await c.from('tournament_financial_entries').insert({
          ...values,
          'tournament_id': widget.tournamentId,
          'created_by': c.auth.currentUser!.id,
        });
      }
      await _loadFinanceEntries();
      if ((forcedEntryType ?? entryType) == 'income') {
        final status = await c.rpc('get_tournament_revenue_status',
          params: {'p_tournament_id': widget.tournamentId});
        if (status is Map) revenueStatus = Map<String, dynamic>.from(status);
      }
      title.clear(); description.clear(); amount.clear();
      setState(() => editingFinanceEntryId = null);
      _message((forcedEntryType ?? entryType) == 'income'
        ? 'Mapato yamehifadhiwa na kuonyeshwa kwa wanachama.'
        : 'Taarifa ya fedha imehifadhiwa na kuonyeshwa kwa wanachama.');
    });
  }

  Future<void> _deleteFinanceEntry(String id) async {
    final confirm = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(tr('FUTA TAARIFA YA FEDHA')),
      content: Text(tr('Una uhakika unataka kufuta taarifa hii?')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Ghairi'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('Futa'))),
      ],
    ));
    if (confirm != true) return;
    await _run(() async {
      await Supabase.instance.client.from('tournament_financial_entries')
        .delete().eq('id', id).eq('tournament_id', widget.tournamentId);
      await _loadFinanceEntries();
      final status = await Supabase.instance.client.rpc('get_tournament_revenue_status',
        params: {'p_tournament_id': widget.tournamentId});
      if (status is Map) revenueStatus = Map<String, dynamic>.from(status);
      if (editingFinanceEntryId == id) {
        title.clear(); description.clear(); amount.clear();
        editingFinanceEntryId = null;
      }
      setState(() {});
      _message('Taarifa imefutwa.');
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    if (!allowed || saving) return;
    setState(() => saving = true);
    try { await action(); }
    catch (e) {
      final raw = e.toString();
      final message = raw.contains('INCOME_REPORT_TZS_REQUIRED') || raw.contains('INCOME_REPORT_CURRENCY_MISMATCH')
          ? tr('Income report must use the tournament currency and be positive.')
          : 'Imeshindikana kuhifadhi: $e';
      _message(message);
    }
    finally { if (mounted) setState(() => saving = false); }
  }

  void _message(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  Widget _field(TextEditingController c, String label, {bool numeric = false}) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextField(controller: c, keyboardType: numeric ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
      decoration: InputDecoration(labelText: tr(label), border: const OutlineInputBorder())),
  );

  @override
  Widget build(BuildContext context) {
    if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (!allowed) return Scaffold(appBar: AppBar(title: const Text('ADMIN DASHBOARD')),
      body: Center(child: Text(tr('Huna ruhusa ya kusimamia mashindano haya.'))));
    return Scaffold(appBar: AppBar(title: Text(tr('USIMAMIZI WA MASHINDANO • ADMIN'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(widget.tournamentTitle, style: Theme.of(context).textTheme.titleLarge),
        _revenueLimitCard(),
        Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr('BEI YA KUINGIA'), style: Theme.of(context).textTheme.titleMedium),
          InputDecorator(decoration: InputDecoration(labelText: tr('Sarafu ya mashindano')), child: Text(tournamentCurrency)),
          const SizedBox(height: 10),
          _field(fee, 'Ada ya kuingia', numeric: true),
          FilledButton(onPressed: saving ? null : _saveFee, child: Text(tr('HIFADHI BEI'))),
        ]))),
        Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr('NAMBA YA MALIPO YA ADMIN'), style: Theme.of(context).textTheme.titleMedium),
          DropdownButtonFormField<String>(value: accountType, decoration: InputDecoration(labelText: tr('Aina ya akaunti')),
            items: [DropdownMenuItem(value: 'mobile_money', child: Text(tr('Malipo ya simu'))),
              DropdownMenuItem(value: 'bank', child: Text(tr('Benki')))],
            onChanged: (v) => setState(() => accountType = v ?? 'mobile_money')),
          const SizedBox(height: 10),
          _field(provider, 'Mtoa huduma (M-Pesa/Airtel Money/Tigo Pesa/Benki)'),
          _field(holder, 'Jina la mmiliki wa akaunti'),
          _field(account, 'Namba ya malipo / akaunti'),
          _field(phone, 'Namba ya simu (hiari)', numeric: true),
          FilledButton(onPressed: saving ? null : _saveAccount, child: Text(tr('HIFADHI NAMBA YA MALIPO'))),
        ]))),
        Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr('BAJETI, MAPATO NA MATUMIZI'), style: Theme.of(context).textTheme.titleMedium),
          Text(tr('Income and expenses are recorded in the selected tournament currency; currencies are never converted automatically.'),
            style: Theme.of(context).textTheme.bodySmall),
          DropdownButtonFormField<String>(value: entryType, decoration: InputDecoration(labelText: tr('Aina ya taarifa')),
            items: [
              DropdownMenuItem(value: 'budget', child: Text(tr('Bajeti'))),
              DropdownMenuItem(value: 'income', child: Text(tr('Mapato'))),
              DropdownMenuItem(value: 'expense', child: Text(tr('Matumizi'))),
              DropdownMenuItem(value: 'prize', child: Text(tr('Zawadi'))),
            ], onChanged: (v) => setState(() => entryType = v ?? 'budget')),
          const SizedBox(height: 10),
          _field(title, 'Jina / kichwa cha taarifa'),
          _field(description, 'Maelezo ya ziada (hiari)'),
          _field(amount, 'Kiasi', numeric: true),
          InputDecorator(decoration: InputDecoration(labelText: tr('Sarafu')), child: Text(tournamentCurrency)),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: saving ? null : () => _addFinanceEntry(forcedEntryType: 'income'),
            icon: Icon(editingFinanceEntryId != null && entryType == 'income'
              ? Icons.save_as : Icons.add_card),
            label: Text(tr(editingFinanceEntryId != null && entryType == 'income'
              ? 'BADILISHA MAPATO' : 'WEKA MAPATO')),
          ),
          if (entryType != 'income')
            OutlinedButton.icon(
              onPressed: saving ? null : _addFinanceEntry,
              icon: const Icon(Icons.publish),
              label: Text(tr(editingFinanceEntryId != null
                ? 'HIFADHI MABADILIKO' : 'HIFADHI NA ONYESHA KWA MEMBA')),
            ),
          if (editingFinanceEntryId != null)
            TextButton(onPressed: () => setState(() {
              editingFinanceEntryId = null; title.clear(); description.clear(); amount.clear();
            }), child: Text(tr('GHAIRI MABADILIKO'))),
        ]))),
        Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(tr('TAARIFA ZA FEDHA ZILIZOWEKWA'), style: Theme.of(context).textTheme.titleMedium),
            if (financeEntries.isEmpty) Text(tr('Bado hakuna taarifa za fedha.')),
            ...financeEntries.map((row) => Card(
              child: ListTile(
                title: Text(row['title']?.toString() ?? ''),
                subtitle: Text(tr(row['entry_type'] == 'income' ? 'Mapato' :
                  row['entry_type'] == 'budget' ? 'Bajeti' :
                  row['entry_type'] == 'expense' ? 'Matumizi' : 'Zawadi') +
                  ' • ' + (row['created_at']?.toString() ?? '')),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(tooltip: tr(row['entry_type'] == 'income' ? 'BADILISHA MAPATO' : 'BADILISHA'),
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: saving ? null : () => _editFinanceEntry(row)),
                  IconButton(tooltip: tr('FUTA'),
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    onPressed: saving ? null : () => _deleteFinanceEntry(row['id'].toString())),
                ]),
                isThreeLine: true,
              ),
            )),
          ],
        ))),

        OutlinedButton.icon(onPressed: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => AdminTournamentPrizesPage(tournamentId: widget.tournamentId, tournamentTitle: widget.tournamentTitle)),
          ), icon: const Icon(Icons.emoji_events), label: Text(tr('USIMAMIZI WA ZAWADI • ADMIN'))),
        OutlinedButton.icon(onPressed: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => AdminTournamentVerificationsPage(tournamentId: widget.tournamentId, tournamentTitle: widget.tournamentTitle)),
          ), icon: const Icon(Icons.verified_user), label: Text(tr('APPROVE / ONDOA WASHIRIKI • ADMIN'))),
      ]));
  }
}

class TournamentGameResultsPage extends StatefulWidget {
  const TournamentGameResultsPage({super.key, required this.tournamentId, required this.tournamentTitle});
  final String tournamentId;
  final String tournamentTitle;
  @override
  State<TournamentGameResultsPage> createState() => _TournamentGameResultsPageState();
}
class _TournamentGameResultsPageState extends State<TournamentGameResultsPage> {
  List<Map<String, dynamic>> rows = [];
  String game = '';
  String? groupId;
  bool isAdmin = false, unlocked = false, loading = true;
  double income = 0;
  String incomeCurrency = 'TZS';
  bool get football => game.toLowerCase().contains('efootball') || game.toLowerCase().contains('football');

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    try {
      final c = Supabase.instance.client;
      final u = c.auth.currentUser;
      final t = await c.from('tournaments').select('game,created_by,group_id,currency_code').eq('id', widget.tournamentId).single();
      incomeCurrency = t['currency_code']?.toString() ?? 'TZS';
      game = t['game']?.toString() ?? '';
      groupId = t['group_id']?.toString();
      isAdmin = u != null && t['created_by']?.toString() == u.id;
      if (!isAdmin && u != null && groupId != null) {
        final m = await c.from('group_members').select('id').eq('group_id', groupId!).eq('user_id', u.id)
          .inFilter('role', ['owner','admin']).maybeSingle();
        isAdmin = m != null;
      }
      if (isAdmin && groupId != null && groupId!.isNotEmpty) {
        final pin = TextEditingController();
        final ok = await showDialog<bool>(context: context, barrierDismissible: false,
          builder: (ctx) => AlertDialog(title: const Text('THIBITISHA PASSWORD YA ADMIN'),
            content: TextField(controller: pin, obscureText: true, decoration: InputDecoration(labelText: tr('Password / PIN ya Admin'))),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Ghairi')),
              FilledButton(onPressed: () async {
                try {
                  final valid = await c.rpc('verify_group_admin_pin', params: {'p_group_id': groupId, 'p_pin': pin.text.trim()});
                  if (ctx.mounted) Navigator.pop(ctx, valid == true);
                } catch (_) { if (ctx.mounted) Navigator.pop(ctx, false); }
              }, child: const Text('THIBITISHA')),
            ]));
        pin.dispose();
        unlocked = ok == true;
      } else { unlocked = isAdmin; }
      await refreshRows();
      try {
        final ps = await c.from('tournament_payments').select('amount,currency_code,status').eq('tournament_id', widget.tournamentId);
        income = (ps as List).where((p) => ['paid','success','completed','verified'].contains(p['status']?.toString().toLowerCase()) && (p['currency_code']?.toString() ?? 'TZS') == incomeCurrency)
          .fold<double>(0, (v,p) => v + ((p['amount'] as num?)?.toDouble() ?? 0));
      } catch (_) { income = 0; }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Imeshindikana kupakia: $e')));
    } finally { if (mounted) setState(() => loading = false); }
  }

  Future<void> refreshRows() async {
    final data = await Supabase.instance.client.from('tournament_game_results').select()
      .eq('tournament_id', widget.tournamentId).order('points', ascending: false).order('placement');
    rows = List<Map<String,dynamic>>.from(data);
  }

  Future<void> addResult() async {
    final name = TextEditingController(), a = TextEditingController(), b = TextEditingController();
    final kills = TextEditingController(text: '0'), place = TextEditingController(), pts = TextEditingController(text: '0');
    try {
      final v = await showDialog<Map<String,String>>(context: context, builder: (ctx) => AlertDialog(
        title: Text(football ? 'MATOKEO YA eFOOTBALL' : 'MATOKEO YA BATTLE ROYALE'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: InputDecoration(labelText: tr('Jina la mchezaji / timu'))),
          if (football) ...[
            TextField(controller: a, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('Magoli yaliyofungwa'))),
            TextField(controller: b, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('Magoli ya mpinzani'))),
          ] else ...[
            TextField(controller: kills, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('Kills'))),
            TextField(controller: place, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('Nafasi ya mwisho'))),
            TextField(controller: pts, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('Pointi za jumla'))),
          ],
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Ghairi')),
          FilledButton(onPressed: () => Navigator.pop(ctx, {'name':name.text.trim(),'a':a.text,'b':b.text,'kills':kills.text,'place':place.text,'pts':pts.text}), child: const Text('HIFADHI')),
        ]));
      if (v == null) return;
      if ((v['name'] ?? '').length < 2) throw Exception('Weka jina la mchezaji/timu.');
      final x = int.tryParse(v['a'] ?? ''), y = int.tryParse(v['b'] ?? '');
      if (football && (x == null || y == null || x < 0 || y < 0)) throw Exception('Weka magoli sahihi.');
      final user = Supabase.instance.client.auth.currentUser!;
      await Supabase.instance.client.from('tournament_game_results').insert({
        'tournament_id':widget.tournamentId, 'participant_name':v['name'],
        'result_type':football ? 'football' : 'battle',
        'score_for':football ? x : null, 'score_against':football ? y : null,
        'kills':football ? 0 : (int.tryParse(v['kills'] ?? '0') ?? 0),
        'placement':football ? null : int.tryParse(v['place'] ?? ''),
        'points':football ? (x! > y! ? 3 : x == y ? 1 : 0) : (double.tryParse(v['pts'] ?? '0') ?? 0),
        'created_by':user.id,
      });
      await refreshRows();
      if (mounted) setState(() {});
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Hitilafu: $e'))); }
    finally { name.dispose(); a.dispose(); b.dispose(); kills.dispose(); place.dispose(); pts.dispose(); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr('MATOKEO NA MAPATO'))),
    floatingActionButton: isAdmin && unlocked ? FloatingActionButton.extended(onPressed: addResult,
      icon: const Icon(Icons.add), label: Text(tr('WEKA MATOKEO'))) : null,
    body: loading ? const Center(child: CircularProgressIndicator()) : ListView(padding: const EdgeInsets.all(16), children: [
      Text(widget.tournamentTitle, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
      Text(tr('Mchezo') + ': ' + game),
      Card(child: ListTile(leading: const Icon(Icons.account_balance_wallet),
        title: Text(tr('MAPATO HALISI YALIYOTHIBITISHWA')), subtitle: Text(income.toStringAsFixed(income == income.roundToDouble() ? 0 : 2) + ' ' + incomeCurrency))),
      Text(football ? tr('MATOKEO YA eFOOTBALL') : tr('MATOKEO YA BATTLE ROYALE'),
        style: const TextStyle(fontWeight: FontWeight.bold)),
      if (rows.isEmpty) const EmptyState(message: 'Bado hakuna matokeo yaliyowekwa.'),
      ...rows.map((r) => Card(child: ListTile(
        title: Text(r['participant_name']?.toString() ?? ''),
        subtitle: Text(r['result_type'] == 'football'
          ? (r['score_for'].toString() + ' - ' + r['score_against'].toString())
          : ('Kills: ' + r['kills'].toString() + ' • ' + tr('Pointi') + ': ' + r['points'].toString())),
        trailing: isAdmin && unlocked ? IconButton(
          tooltip: tr('FUTA POINTI / MATOKEO'),
          icon: const Icon(Icons.delete_outline, color: Colors.red),
          onPressed: () async {
            final confirm = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
              title: Text(tr('FUTA POINTI / MATOKEO')),
              content: Text(tr('Una uhakika unataka kufuta matokeo haya?')),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Ghairi'))),
                FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('Futa'))),
              ],
            ));
            if (confirm == true) {
              try {
                await Supabase.instance.client.from('tournament_game_results')
                  .delete().eq('id', r['id']).eq('tournament_id', widget.tournamentId);
                await refreshRows();
                if (mounted) setState(() {});
              } catch (e) {
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Imeshindikana kufuta: $e')));
              }
            }
          },
        ) : Text(r['points'].toString() + ' PTS')))),
      if (isAdmin && unlocked) ...[
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => AdminTournamentFinancePage(
              tournamentId: widget.tournamentId,
              tournamentTitle: widget.tournamentTitle,
            ),
          )),
          icon: const Icon(Icons.account_balance_wallet),
          label: Text(tr('SIMAMIA MAPATO NA UJUMBE • ADMIN')),
        ),
      ],
      if (!isAdmin) Text(tr('Taarifa hizi ni za kuangalia tu; wanachama hawawezi kuzibadilisha.')),
    ]),
  );
}

class CreateTournamentSheet extends StatefulWidget {
  const CreateTournamentSheet({super.key, required this.adminGroups});
  final List<Map<String, dynamic>> adminGroups;

  @override
  State<CreateTournamentSheet> createState() => _CreateTournamentSheetState();
}

class _CreateTournamentSheetState extends State<CreateTournamentSheet> {
  final titleController = TextEditingController();
  final durationController = TextEditingController(text: '15');
  final entryFeeController = TextEditingController(text: '0');
  String game = 'PUBG Mobile';
  String currencyCode = 'TZS';
  String mode = 'squad';
  String format = 'knockout';
  DateTime? tournamentDate;
  TimeOfDay? tournamentTime;
  String? selectedGroupId;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    if (widget.adminGroups.isNotEmpty) {
      selectedGroupId = widget.adminGroups.first['group_id']?.toString();
    }
  }

  @override
  void dispose() {
    titleController.dispose();
    durationController.dispose();
    entryFeeController.dispose();
    super.dispose();
  }

  Future<void> save() async {
    final title = titleController.text.trim();
    final duration = int.tryParse(durationController.text.trim());
    final entryFee = double.tryParse(entryFeeController.text.trim());
    if (title.length < 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: CopyableMessage('Weka jina la mashindano lenye angalau herufi 3.')),
      );
      return;
    }
    if (duration == null || duration < 1 || duration > 240) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: CopyableMessage('Muda uwe kati ya dakika 1 hadi 240.')),
      );
      return;
    }
    if (tournamentDate == null || tournamentTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: CopyableMessage(tr('Choose tournament date and start time.'))),
      );
      return;
    }
    if (entryFee == null || entryFee < 0 || entryFee > 1000000000000) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: CopyableMessage('Ada iwe 0 au zaidi kwa sarafu uliyochagua.')),
      );
      return;
    }
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    final scheduledAt = DateTime(
      tournamentDate!.year, tournamentDate!.month, tournamentDate!.day,
      tournamentTime!.hour, tournamentTime!.minute,
    );
    if (scheduledAt.isBefore(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: CopyableMessage(tr('Tournament start time must be in the future.'))),
      );
      return;
    }
    setState(() => saving = true);
    try {
      // Admin Mkuu is exempt from organizer subscription checks.
      // Keep this ID in sync with private.has_active_organizer_access().
      const masterAdminId = 'f6f7be77-40e0-4d56-a4cd-074516a26d53';
      final isMasterAdmin = user.id == masterAdminId;
      if (!isMasterAdmin) {
        final currentSubscription = await Supabase.instance.client
            .from('platform_subscriptions')
            .select('status,expires_at')
            .eq('organizer_id', user.id)
            .maybeSingle();
        final subscriptionExpiry = currentSubscription?['expires_at'] == null
            ? null
            : DateTime.tryParse(currentSubscription!['expires_at'].toString());
        final subscriptionActive = currentSubscription?['status'] == 'active' &&
            subscriptionExpiry != null &&
            subscriptionExpiry.isAfter(DateTime.now().toUtc());
        if (!subscriptionActive) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: CopyableMessage(
                tr('An active monthly organizer subscription is required to create tournaments. Open Account to subscribe.'),
              )),
            );
          }
          return;
        }
      }
      await Supabase.instance.client.from('tournaments').insert({
        'title': title,
        'game': game,
        'status': 'open',
        'format': format,
        'game_mode': mode,
        'team_size': mode == 'solo' ? 1 : (mode == 'duo' ? 2 : (mode == 'squad' ? 4 : 5)),
        'match_duration_minutes': duration,
        'scheduled_at': scheduledAt.toUtc().toIso8601String(),
        'entry_fee_tzs': currencyCode == 'TZS' ? entryFee.round() : 0,
        'entry_fee_amount': entryFee,
        'currency_code': currencyCode,
        'created_by': user.id,
        'group_id': selectedGroupId,
      });
      if (mounted) Navigator.of(context).pop(true);
    } on PostgrestException catch (error) {
      if (mounted) {
        final message = error.message.contains('PLAN_LIMIT_REACHED')
            ? tr('Revenue limit reached. Upgrade to Pro or Business to resume service.')
            : error.message.contains('INCOME_REPORT_REQUIRED')
                ? tr('Enter income for every tournament with paid participants before continuing.')
                : error.message.contains('SUBSCRIPTION_REQUIRED')
                    ? tr('An active monthly organizer subscription is required to create tournaments. Open Account to subscribe.')
                    : 'Imeshindikana kuhifadhi: ${error.message}';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: CopyableMessage(message)),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: CopyableMessage('Hitilafu: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(18, 18, 18, MediaQuery.of(context).viewInsets.bottom + 22),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('TENGENEZA MASHINDANO',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: selectedGroupId,
              decoration: InputDecoration(labelText: tr('Group unayosimamia')),
              items: widget.adminGroups.map((g) => DropdownMenuItem<String>(
                value: g['group_id'].toString(),
                child: Text((g['groups'] as Map?)?['name']?.toString() ?? 'Group'),
              )).toList(),
              onChanged: saving ? null : (v) => setState(() => selectedGroupId = v),
            ),
            const SizedBox(height: 12),
            TextField(controller: titleController,
              decoration: InputDecoration(labelText: tr('Jina la mashindano'))),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: game,
              decoration: InputDecoration(labelText: tr('Mchezo')),
              items: const [
                'PUBG Mobile',
                'Free Fire',
                'Call of Duty',
                'eFootball',
                'Mobile Legends: Bang Bang',
                'Brawl Stars',
                'Clash Royale',
                'Arena of Valor',
                'Asphalt Legends',
                'Dream League Soccer (DLS) (PC/Laptop - emulator)',
                'eFootball (PC/Laptop)',
                'PUBG Mobile (PC/Laptop - emulator)',
                'Call of Duty Mobile (PC/Laptop - emulator)',
                'Garena Free Fire (PC/Laptop - emulator)',
                'Mobile Legends: Bang Bang (PC/Laptop - emulator)',
                'Brawl Stars (PC/Laptop - emulator)',
                'Clash Royale (PC/Laptop - emulator)',
                'Arena of Valor (PC/Laptop - emulator)',
                'Asphalt Legends (PC/Laptop)',
                'Honor of Kings (PC/Laptop - emulator)',
                'EA SPORTS FC Mobile (PC/Laptop - emulator)',
                'Delta Force (Windows PC)',
                'Clash of Clans (PC/Laptop - emulator)',
                'Standoff 2 (PC/Laptop - emulator)',
                'BLUR (PC)',
                'Valorant (PC)',
                'Counter-Strike 2 (PC)',
                'Fortnite (PC/Console)',
                'Rocket League (PC/Console)',
                'Grand Theft Auto V (Windows PC)',
                'Grand Theft Auto VI (PC - TBA)',
                'PUBG: BATTLEGROUNDS (Windows PC)',
                'Apex Legends (Windows PC)',
                'Dota 2 (Windows PC)',
                'League of Legends (Windows PC)',
                'Warframe (Windows PC)',
                'Overwatch 2 (Windows PC)',
                'Team Fortress 2 (Windows PC)',
              ].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
              onChanged: saving ? null : (v) => setState(() => game = v ?? game),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: mode,
              decoration: InputDecoration(labelText: tr('Aina ya mchezo')),
              items: const [
                DropdownMenuItem(value: 'solo', child: Text('Solo')),
                DropdownMenuItem(value: 'duo', child: Text('Duo')),
                DropdownMenuItem(value: 'squad', child: Text('Squad')),
                DropdownMenuItem(value: 'custom', child: Text('Custom')),
              ],
              onChanged: saving ? null : (v) => setState(() => mode = v ?? mode),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: format,
              decoration: InputDecoration(labelText: tr('Mpangilio wa mashindano')),
              items: const [
                DropdownMenuItem(value: 'knockout', child: Text('Knockout')),
                DropdownMenuItem(value: 'round_robin', child: Text('Round Robin')),
                DropdownMenuItem(value: 'league', child: Text('League')),
              ],
              onChanged: saving ? null : (v) => setState(() => format = v ?? format),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: durationController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: tr('Muda wa mechi (dakika 1–240)')),
            ),
            const SizedBox(height: 12),
            Text(tr('Tournament schedule'), style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: OutlinedButton.icon(
                onPressed: saving ? null : () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: tournamentDate ?? DateTime.now().add(const Duration(days: 1)),
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 3650)),
                  );
                  if (picked != null && mounted) setState(() => tournamentDate = picked);
                },
                icon: const Icon(Icons.calendar_today),
                label: Text(tournamentDate == null ? tr('Choose date') : '${tournamentDate!.year.toString().padLeft(4, '0')}-${tournamentDate!.month.toString().padLeft(2, '0')}-${tournamentDate!.day.toString().padLeft(2, '0')}'),
              )),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton.icon(
                onPressed: saving ? null : () async {
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: tournamentTime ?? TimeOfDay.now(),
                  );
                  if (picked != null && mounted) setState(() => tournamentTime = picked);
                },
                icon: const Icon(Icons.access_time),
                label: Text(tournamentTime == null ? tr('Choose start time') : tournamentTime!.format(context)),
              )),
            ]),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: currencyCode,
              decoration: InputDecoration(labelText: tr('Sarafu ya mashindano')),
              items: const ['TZS','KES','USD','UGX','RWF','NGN','ZAR'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
              onChanged: saving ? null : (v) => setState(() => currencyCode = v ?? 'TZS'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: entryFeeController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: tr('Ada ya kuingia (0 = bure)'),
                prefixIcon: const Icon(Icons.confirmation_number_outlined),
                helperText: tr('Weka 0 kama mashindano ni bure.'),
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: saving ? null : save,
                icon: saving
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.cloud_upload_outlined),
                label: Text(saving ? 'Inahifadhi...' : 'Hifadhi mashindano'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class RoomsPage extends StatefulWidget {
  const RoomsPage({super.key});

  @override
  State<RoomsPage> createState() => _RoomsPageState();
}

class _RoomsPageState extends State<RoomsPage> {
  dynamic presenceChannel;
  int onlineCount = 0;
  bool presenceConnected = false;

  @override
  void initState() {
    super.initState();
    startPresence();
  }

  Future<void> startPresence() async {
    if (!supabaseReady) return;
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return;

    final channel = client.channel(
      'kickoff-global-presence',
      opts: RealtimeChannelConfig(key: user.id),
    );
    presenceChannel = channel;
    channel.onPresenceSync((_) {
      if (!mounted) return;
      setState(() => onlineCount = channel.presenceState().length);
    }).subscribe((status, error) async {
      if (status == RealtimeSubscribeStatus.subscribed) {
        await channel.track({
          'user_id': user.id,
          'online_at': DateTime.now().toIso8601String(),
        });
        if (mounted) setState(() => presenceConnected = true);
      } else if (mounted) {
        setState(() => presenceConnected = false);
      }
    });
  }

  @override
  void dispose() {
    final channel = presenceChannel;
    if (channel != null) {
      channel.untrack();
      Supabase.instance.client.removeChannel(channel);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      const SectionTitle(title: 'MATCH ROOMS'),
      const SizedBox(height: 12),
      Card(
        child: ListTile(
          leading: Icon(Icons.circle, color: presenceConnected ? const Color(0xFF16A34A) : Colors.grey, size: 14),
          title: const Text('Wachezaji waliopo online'),
          subtitle: Text(presenceConnected
            ? '$onlineCount wameunganishwa sasa hivi'
            : 'Ingia kwenye akaunti ili kuona hali ya online'),
          trailing: Icon(presenceConnected ? Icons.wifi : Icons.wifi_off),
        ),
      ),
      const EmptyState(message: 'Match Rooms zitaonekana hapa baada ya kuunganisha akaunti na kuingia kwenye mashindano.'),
      const FeatureTile(icon: Icons.key, title: 'Jiunge kwa Invite Code', subtitle: 'Sehemu ya kuingiza code itaongezwa kwenye hatua ya Match Rooms.'),
      const FeatureTile(icon: Icons.mic, title: 'Voice Chat', subtitle: 'Sauti ya moja kwa moja bado inahitaji huduma ya WebRTC.'),
    ],
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Text(message, style: const TextStyle(color: Colors.white70)),
    ),
  );
}

class BackupReportPage extends StatelessWidget {
  const BackupReportPage({super.key, required this.groupName, required this.reportData});
  final String groupName;
  final Map<String, dynamic> reportData;

  String labelFor(String key) {
    const labels = {
      'name': 'Jina', 'description': 'Maelezo', 'invite_code': 'Invite Code',
      'role': 'Cheo', 'joined_at': 'Tarehe ya kujiunga', 'title': 'Jina la mashindano',
      'game': 'Mchezo', 'status': 'Hali', 'format': 'Muundo',
      'game_mode': 'Aina ya mchezo', 'team_size': 'Ukubwa wa timu',
      'match_duration_minutes': 'Muda wa mechi (dakika)', 'entry_fee_tzs': 'Ada (TSh)',
      'join_code': 'Code ya kujiunga', 'created_at': 'Tarehe ya kuundwa',
      'points_win': 'Pointi ushindi', 'points_draw': 'Pointi sare',
      'points_loss': 'Pointi kushindwa',
    };
    return labels[key] ?? key.replaceAll('_', ' ');
  }

  String displayValue(dynamic value) {
    if (value == null || value == '') return 'Haijawekwa';
    if (value is bool) return value ? 'Ndiyo' : 'Hapana';
    if (value is Map || value is List) return value.toString();
    return value.toString();
  }

  @override
  Widget build(BuildContext context) {
    final tables = Map<String, dynamic>.from(reportData['tables'] as Map? ?? {});
    final group = (tables['groups'] as List? ?? const []).isNotEmpty
        ? Map<String, dynamic>.from((tables['groups'] as List).first as Map)
        : <String, dynamic>{};
    final members = tables['group_members'] as List? ?? const [];
    final tournaments = tables['tournaments'] as List? ?? const [];
    return Scaffold(
      appBar: AppBar(
        title: const Text('TAARIFA ZA GROUP'),
        actions: [
          IconButton(
            tooltip: 'Shiriki / Nakili taarifa',
            icon: const Icon(Icons.copy_all),
            onPressed: () {
              final summary = 'GROUP: ${group['name'] ?? groupName}\\nWANACHAMA: ${members.length}\\nMASHINDANO: ${tournaments.length}';
              Clipboard.setData(ClipboardData(text: summary));
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Muhtasari umenakiliwa.')));
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Card(child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('KICK OFF AND WINS 🏆', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
              const SizedBox(height: 6),
              Text('Muhtasari wa Group: ${group['name'] ?? groupName}'),
              const SizedBox(height: 14),
              Wrap(spacing: 10, runSpacing: 10, children: [
                _ReportCount(label: 'Wanachama waliojiunga', count: members.length, icon: Icons.groups),
                _ReportCount(label: 'Mashindano', count: tournaments.length, icon: Icons.emoji_events),
                _ReportCount(label: 'Timu', count: (tables['teams'] as List? ?? const []).length, icon: Icons.shield),
                _ReportCount(label: 'Mechi', count: (tables['tournament_matches'] as List? ?? const []).length, icon: Icons.sports),
                _ReportCount(label: 'Waliojisajili mashindano', count: (tables['tournament_registrations'] as List? ?? const []).length, icon: Icons.person_add),
              ]),
            ]),
          )),
          ...tables.entries.map((entry) {
            final rows = entry.value is List ? List<dynamic>.from(entry.value as List) : <dynamic>[];
            return Card(
              child: ExpansionTile(
                initiallyExpanded: entry.key == 'groups' || entry.key == 'group_members' || entry.key == 'tournaments',
                title: Text(entry.key.replaceAll('_', ' ').toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w800)),
                trailing: CircleAvatar(radius: 15, child: Text('${rows.length}', style: const TextStyle(fontSize: 12))),
                children: rows.isEmpty
                  ? [const Padding(padding: EdgeInsets.all(14), child: Text('Hakuna taarifa zilizohifadhiwa.'))]
                  : rows.asMap().entries.map((rowEntry) {
                      final row = Map<String, dynamic>.from(rowEntry.value as Map);
                      final visible = row.entries.where((field) =>
                        !field.key.endsWith('_hash') &&
                        !['owner_id', 'user_id', 'generated_for', 'id'].contains(field.key)).toList();
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Text('Taarifa ${rowEntry.key + 1}', style: const TextStyle(color: Color(0xFF86EFAC), fontWeight: FontWeight.bold)),
                          ...visible.map((field) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Expanded(flex: 4, child: Text(labelFor(field.key), style: const TextStyle(color: Colors.white60, fontSize: 12))),
                              Expanded(flex: 6, child: SelectableText(displayValue(field.value), textAlign: TextAlign.end)),
                            ]),
                          )),
                          const Divider(),
                        ]),
                      );
                    }).toList(),
              ),
            );
          }),
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('Taarifa hizi ni muonekano wa kusomeka wa backup. Faili ya JSON ya kurejesha data imehifadhiwa tofauti.',
              textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

class _ReportCount extends StatelessWidget {
  const _ReportCount({required this.label, required this.count, required this.icon});
  final String label;
  final int count;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Container(
    width: 145,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: const Color(0xFF202329), borderRadius: BorderRadius.circular(12)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: const Color(0xFF86EFAC)),
      const SizedBox(height: 8),
      Text('$count', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
      Text(label, style: const TextStyle(fontSize: 11, color: Colors.white70)),
    ]),
  );
}


class AdminSecurityPage extends StatefulWidget {
  const AdminSecurityPage({super.key});

  @override
  State<AdminSecurityPage> createState() => _AdminSecurityPageState();
}

class _AdminSecurityPageState extends State<AdminSecurityPage> {
  final oldPassword = TextEditingController();
  final newPassword = TextEditingController();
  final confirmPassword = TextEditingController();
  bool saving = false;
  bool hideFields = true;

  @override
  void dispose() {
    oldPassword.dispose();
    newPassword.dispose();
    confirmPassword.dispose();
    super.dispose();
  }

  Future<void> changePassword() async {
    final auth = Supabase.instance.client.auth;
    final user = auth.currentUser;
    if (user == null || (user.email ?? '').isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ingia tena kwenye akaunti yako kwanza.')),
      );
      return;
    }
    if (oldPassword.text.isEmpty || newPassword.text.length < 6 ||
        newPassword.text != confirmPassword.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Weka password ya zamani, password mpya ya angalau herufi/namba 6, na zirudie zifanane.')),
      );
      return;
    }
    if (oldPassword.text == newPassword.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password mpya lazima iwe tofauti na ya zamani.')),
      );
      return;
    }
    setState(() => saving = true);
    try {
      // Re-authenticate first: a wrong old password must never change the account password.
      await auth.signInWithPassword(
        email: user.email!,
        password: oldPassword.text,
      );
      await auth.updateUser(UserAttributes(password: newPassword.text));
      if (!mounted) return;
      oldPassword.clear();
      newPassword.clear();
      confirmPassword.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password ya akaunti imebadilishwa kikamilifu.')),
      );
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Imeshindikana: ${e.message}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Imeshindikana kubadilisha password: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    return Scaffold(
      appBar: AppBar(title: const Text('USALAMA WA AKAUNTI YA ADMIN')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Card(child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.lock_outline, size: 34, color: Color(0xFF86EFAC)),
              const SizedBox(height: 8),
              const Text('BADILISHA PASSWORD', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
              const SizedBox(height: 6),
              Text('Akaunti: ${user?.email ?? 'Haijaingia'}', style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 14),
              TextField(controller: oldPassword, obscureText: hideFields,
                decoration: InputDecoration(labelText: tr('Password ya zamani'))),
              const SizedBox(height: 10),
              TextField(controller: newPassword, obscureText: hideFields,
                decoration: InputDecoration(labelText: tr('Password mpya (angalau herufi/namba 6)'))),
              const SizedBox(height: 10),
              TextField(controller: confirmPassword, obscureText: hideFields,
                decoration: InputDecoration(labelText: tr('Rudia password mpya'))),
              Align(alignment: Alignment.centerRight, child: TextButton.icon(
                onPressed: () => setState(() => hideFields = !hideFields),
                icon: Icon(hideFields ? Icons.visibility : Icons.visibility_off),
                label: Text(hideFields ? 'ONYESHA' : 'FICHA'),
              )),
              SizedBox(width: double.infinity, child: FilledButton.icon(
                onPressed: saving ? null : changePassword,
                icon: saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.save),
                label: Text(saving ? 'INABADILISHA...' : 'BADILISHA PASSWORD'),
              )),
            ]),
          )),
          const SizedBox(height: 14),
          const Padding(
            padding: EdgeInsets.all(10),
            child: Text('Kumbuka: Password hii ni ya akaunti yako ya kuingia. PIN ya Admin ya Group ni tofauti na itaendelea kusimamiwa kwenye Usalama wa Group.',
              style: TextStyle(color: Colors.white70, fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

class GroupAdminDashboardPage extends StatefulWidget {
  const GroupAdminDashboardPage({super.key, required this.groupId, required this.groupName});
  final String groupId;
  final String groupName;

  @override
  State<GroupAdminDashboardPage> createState() => _GroupAdminDashboardPageState();
}

class _GroupAdminDashboardPageState extends State<GroupAdminDashboardPage> {
  late Future<Map<String, dynamic>> dashboardFuture;

  @override
  void initState() {
    super.initState();
    dashboardFuture = loadDashboard();
  }

  Future<Map<String, dynamic>> loadDashboard() async {
    final client = Supabase.instance.client;
    final members = await client.from('group_members')
        .select('id,role,joined_at')
        .eq('group_id', widget.groupId)
        .order('joined_at', ascending: false);
    final tournaments = await client.from('tournaments')
        .select('id,title,game,status,created_at,join_code')
        .eq('group_id', widget.groupId)
        .order('created_at', ascending: false);
    List<Map<String, dynamic>> matches = [];
    if (tournaments.isNotEmpty) {
      final ids = tournaments.map((item) => item['id'].toString()).toList();
      final rows = await client.from('tournament_matches')
          .select('id,tournament_id,round_name,match_number,scheduled_at,status,score_a,score_b')
          .inFilter('tournament_id', ids)
          .order('scheduled_at', ascending: true)
          .limit(30);
      matches = List<Map<String, dynamic>>.from(rows);
    }
    return {
      'members': List<Map<String, dynamic>>.from(members),
      'tournaments': List<Map<String, dynamic>>.from(tournaments),
      'matches': matches,
    };
  }

  Future<void> removeDashboardMember(String userId, String memberLabel) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Ondoa mwanachama?'),
        content: Text('Una uhakika unataka kumwondoa $memberLabel kwenye group hili?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Ghairi')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('ONDOA MWANACHAMA'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    try {
      await Supabase.instance.client.rpc('remove_group_member', params: {
        'p_group_id': widget.groupId,
        'p_user_id': userId,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$memberLabel ameondolewa kwenye group.')),
      );
      await refreshDashboard();
    } on PostgrestException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: CopyableMessage('Imeshindikana kuondoa mwanachama: ${error.message}')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: CopyableMessage('Hitilafu wakati wa kuondoa mwanachama: $error')),
      );
    }
  }

  Future<void> refreshDashboard() async {
    setState(() => dashboardFuture = loadDashboard());
    await dashboardFuture;
  }

  Future<void> deleteMatch(String matchId, String matchLabel) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Futa mechi/tukio?'),
        content: Text('Una uhakika unataka kufuta "$matchLabel"? Hatua hii haiwezi kurudishwa.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Ghairi')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('FUTA'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      final matchRow = await Supabase.instance.client.from('tournament_matches')
          .select('tournament_id').eq('id', matchId).single();
      final participantNames = await _loadTournamentParticipantNames(
          matchRow['tournament_id'].toString());
      await Supabase.instance.client.from('tournament_matches').delete().eq('id', matchId);
      if (!mounted) return;
      final namesText = participantNames.isEmpty
          ? 'Hakuna mshiriki aliyejiandikisha'
          : participantNames.join(', ');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: CopyableMessage('Mechi imefutwa. Washiriki: $namesText')),
      );
      await refreshDashboard();
    } on PostgrestException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: CopyableMessage('Imeshindikana kufuta mechi: ${error.message}')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: CopyableMessage('Hitilafu wakati wa kufuta mechi: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ADMIN DASHBOARD'),
        actions: [
          IconButton(
            tooltip: 'Usalama wa akaunti / Badilisha password',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AdminSecurityPage()),
            ),
            icon: const Icon(Icons.security),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: refreshDashboard,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: dashboardFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline, size: 42, color: Colors.orange),
                    const SizedBox(height: 10),
                    Text('Imeshindikana kupakia taarifa za Admin: ${snapshot.error}'),
                    const SizedBox(height: 12),
                    FilledButton.icon(onPressed: refreshDashboard, icon: const Icon(Icons.refresh), label: const Text('JARIBU TENA')),
                  ],
                ),
              ),
            );
          }
          final data = snapshot.data ?? {};
          final members = data['members'] as List<Map<String, dynamic>>? ?? [];
          final tournaments = data['tournaments'] as List<Map<String, dynamic>>? ?? [];
          final matches = data['matches'] as List<Map<String, dynamic>>? ?? [];
          final admins = members.where((m) => ['owner', 'admin'].contains(m['role'])).length;
          final active = tournaments.where((t) => (t['status']?.toString() ?? '').toLowerCase() == 'active').length;
          String tournamentName(dynamic id) {
            final found = tournaments.where((t) => t['id'].toString() == id.toString());
            return found.isEmpty ? 'Mashindano' : found.first['title']?.toString() ?? 'Mashindano';
          }
          return RefreshIndicator(
            onRefresh: refreshDashboard,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('KARIBU KWENYE PANELI YA ADMIN', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                        const SizedBox(height: 6),
                        Text('Group: ${widget.groupName}', style: const TextStyle(color: Colors.white70)),
                        const SizedBox(height: 12),
                        Wrap(spacing: 10, runSpacing: 10, children: [
                          _ReportCount(label: 'Wanachama', count: members.length, icon: Icons.groups),
                          _ReportCount(label: 'Admins', count: admins, icon: Icons.admin_panel_settings),
                          _ReportCount(label: 'Mashindano', count: tournaments.length, icon: Icons.emoji_events),
                          _ReportCount(label: 'Yanayoendelea', count: active, icon: Icons.play_circle),
                          _ReportCount(label: 'Mechi', count: matches.length, icon: Icons.sports_esports),
                        ]),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TournamentsPage())),
                  icon: const Icon(Icons.add),
                  label: const Text('SIMAMIA / UNDA MASHINDANO'),
                ),
                const SizedBox(height: 18),
                const Text('MATUKIO YA MASHINDANO', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                if (tournaments.isEmpty)
                  const Card(child: ListTile(leading: Icon(Icons.event_busy), title: Text('Hakuna mashindano bado'), subtitle: Text('Tumia kitufe hapo juu kuunda mashindano ya group hili.')))
                else
                  ...tournaments.map((t) => Card(
                    child: ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.emoji_events)),
                      title: Text(t['title']?.toString() ?? 'Mashindano'),
                      subtitle: Text('${t['game'] ?? 'Mchezo'} • Hali: ${t['status'] ?? 'Haijatajwa'} • Code: ${t['join_code'] ?? '-'}'),
                      isThreeLine: true,
                    ),
                  )),
                const SizedBox(height: 18),
                const Text('MECHI ZINAZOFUATA / MATUKIO', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                if (matches.isEmpty)
                  const Card(child: ListTile(leading: Icon(Icons.event_note), title: Text('Hakuna mechi zilizopangwa'), subtitle: Text('Mechi zitaonekana hapa zikishapangwa kwenye mashindano.')))
                else
                  ...matches.map((m) => Card(
                    child: ListTile(
                      leading: const Icon(Icons.sports_esports),
                      title: Text('${tournamentName(m['tournament_id'])} • ${m['round_name'] ?? 'Mechi'} #${m['match_number'] ?? ''}'),
                      subtitle: Text('Muda: ${m['scheduled_at'] ?? 'Bado haujapangwa'}\nHali: ${m['status'] ?? 'Inasubiri'} • Matokeo: ${m['score_a'] ?? '-'} : ${m['score_b'] ?? '-'}'),
                      isThreeLine: true,
                      trailing: IconButton(
                        tooltip: 'Futa mechi/tukio',
                        icon: const Icon(Icons.delete_outline, color: Color(0xFFEF4444)),
                        onPressed: () => deleteMatch(
                          m['id'].toString(),
                          '${tournamentName(m['tournament_id'])} • Mechi #${m['match_number'] ?? ''}',
                        ),
                      ),
                    ),
                  )),
                const SizedBox(height: 18),
                const Text('WANACHAMA WA GROUP', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                ...members.map((m) {
                  final memberId = m['user_id']?.toString() ?? '';
                  final memberRole = m['role']?.toString() ?? 'player';
                  final memberLabel = 'Mwanachama • ${memberId.length > 8 ? memberId.substring(0, 8) : memberId}';
                  return Card(
                    child: ListTile(
                      leading: Icon(memberRole == 'owner' ? Icons.verified_user : memberRole == 'admin' ? Icons.admin_panel_settings : Icons.person),
                      title: Text(memberLabel),
                      subtitle: Text('Nafasi: $memberRole • Alijiunga: ${m['joined_at'] ?? '-'}'),
                      trailing: memberRole == 'owner' ? const Chip(label: Text('OWNER')) : IconButton(
                        tooltip: 'Ondoa mwanachama',
                        icon: const Icon(Icons.person_remove_alt_1, color: Color(0xFFEF4444)),
                        onPressed: memberId.isEmpty ? null : () => removeDashboardMember(memberId, memberLabel),
                      ),
                    ),
                  );
                }),
              ],
            ),
          );
        },
      ),
    );
  }
}

class GroupsPage extends StatefulWidget {
  const GroupsPage({super.key});
  @override
  State<GroupsPage> createState() => _GroupsPageState();
}

class _GroupsPageState extends State<GroupsPage> {
  final nameController = TextEditingController();
  final descriptionController = TextEditingController();
  final codeController = TextEditingController();
  final accessCodeController = TextEditingController();
  bool loading = false;
  bool showAccessCodeStep = false;
  bool accessCodeVerified = false;
  bool trialGroupAccess = false;
  bool trialGroupIsTrial = false;
  bool trialStatusLoaded = false;
  String verifiedAccessPlan = '';
  List<Map<String, dynamic>> groups = [];
  final Set<String> backingUpGroups = {};
  final Set<String> unlockedAdminGroups = {};
  final Set<String> backupActionsInProgress = <String>{};
  late Future<List<Map<String, dynamic>>> backupHistoryFuture;

  Future<List<Map<String, dynamic>>> _fetchBackupHistory() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return <Map<String, dynamic>>[];
    final rows = await Supabase.instance.client.from('backup_export_requests')
      .select('id,created_at,restored_at,restore_count')
      .eq('requested_by', user.id)
      .eq('scope', 'group')
      .eq('status', 'ready')
      .order('created_at', ascending: false)
      .limit(10);
    return List<Map<String, dynamic>>.from(rows);
  }

  void _refreshBackupHistory() {
    if (!mounted) return;
    setState(() => backupHistoryFuture = _fetchBackupHistory());
  }

  @override
  void initState() {
    super.initState();
    backupHistoryFuture = _fetchBackupHistory();
    loadTrialGroupAccess();
    loadGroups();
  }
  @override
  void dispose() {
    nameController.dispose(); descriptionController.dispose(); codeController.dispose(); accessCodeController.dispose(); super.dispose();
  }
  void message(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: CopyableMessage(value)));
  }
  Future<void> loadTrialGroupAccess() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null || !supabaseReady) {
      if (mounted) setState(() => trialStatusLoaded = true);
      return;
    }
    try {
      final row = await Supabase.instance.client.from('platform_subscriptions')
          .select('status,is_trial,expires_at')
          .eq('organizer_id', user.id).maybeSingle();
      final expiry = DateTime.tryParse(row?['expires_at']?.toString() ?? '');
      final active = row?['status']?.toString() == 'active' &&
          expiry != null && expiry.isAfter(DateTime.now().toUtc());
      if (mounted) setState(() {
        trialGroupAccess = active;
        trialGroupIsTrial = active && row?['is_trial'] == true;
        trialStatusLoaded = true;
      });
    } catch (e) {
      debugPrint('Trial group access check failed: $e');
      if (mounted) setState(() {
        trialGroupAccess = false;
        trialGroupIsTrial = false;
        trialStatusLoaded = true;
      });
    }
  }
  Future<void> loadGroups() async {
    if (!supabaseReady || Supabase.instance.client.auth.currentUser == null) return;
    setState(() => loading = true);
    try {
      final rows = await Supabase.instance.client.from('group_members')
        .select('group_id,role,groups(name,description,invite_code,owner_id)')
        .eq('user_id', Supabase.instance.client.auth.currentUser!.id)
        .order('joined_at', ascending: false);
      if (mounted) setState(() => groups = List<Map<String, dynamic>>.from(rows));
    } catch (e) { message('Imeshindikana kupakia groups: $e'); }
    finally { if (mounted) setState(() => loading = false); }
  }
  Future<void> verifyGroupAccessCode() async {
    final code = accessCodeController.text.trim().toUpperCase();
    if (code.isEmpty) { message(tr('Enter your verified access code.')); return; }
    setState(() => loading = true);
    try {
      final result = await Supabase.instance.client.rpc(
        'validate_platform_access_code',
        params: {'p_code': code},
      );
      final plan = result?.toString().trim() ?? '';
      if (plan.isEmpty) throw Exception(tr('Access code is invalid, expired, or already used.'));
      if (mounted) setState(() {
        accessCodeVerified = true;
        verifiedAccessPlan = plan.toUpperCase();
      });
      message('${tr('Access code verified.')}: ${plan.toUpperCase()}');
    } catch (e) {
      if (mounted) setState(() => accessCodeVerified = false);
      message(tr('Access code is invalid, expired, or already used.'));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> createGroup() async {
    final name = nameController.text.trim();
    if (!trialGroupAccess && (!accessCodeVerified || accessCodeController.text.trim().isEmpty)) {
      message(tr('Enter your verified access code.'));
      return;
    }
    if (name.length < 3) { message(tr('Group name must be at least 3 characters.')); return; }
    setState(() => loading = true);
    try {
      await Supabase.instance.client.rpc('create_group', params: {
        'p_name': name,
        'p_description': descriptionController.text.trim(),
        'p_access_code': trialGroupAccess ? '' : accessCodeController.text.trim().toUpperCase(),
      });
      nameController.clear(); descriptionController.clear(); accessCodeController.clear();
      if (mounted) setState(() {
        showAccessCodeStep = false;
        accessCodeVerified = false;
        verifiedAccessPlan = '';
      });
      message(tr('Group created successfully. You are the Admin/Owner.'));
      await loadGroups();
    } on PostgrestException catch (e) { message('${tr('Could not create group:')} ${e.message}'); }
    catch (e) { message('${tr('Unexpected error:')} $e'); }
    finally { if (mounted) setState(() => loading = false); }
  }
  Future<void> joinGroup() async {
    final code = codeController.text.trim().toUpperCase();
    if (code.isEmpty) { message('Weka Invite Code.'); return; }
    setState(() => loading = true);
    try {
      await Supabase.instance.client.rpc('join_group', params: {'p_invite_code': code});
      codeController.clear(); message('Umejiunga na group kikamilifu.');
      await loadGroups();
    } on PostgrestException catch (e) { message('Imeshindikana kujiunga: ${e.message}'); }
    catch (e) { message('Hitilafu: $e'); }
    finally { if (mounted) setState(() => loading = false); }
  }
  Future<void> removeMember(String groupId, String userId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ondoa mwanachama?'),
        content: const Text('Mwanachama huyu ataondolewa kwenye group hili.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Ghairi')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Ondoa'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await Supabase.instance.client.rpc('remove_group_member', params: {
        'p_group_id': groupId, 'p_user_id': userId,
      });
      message('Mwanachama ameondolewa.');
      await loadGroups();
    } catch (e) { message('Imeshindikana kuondoa mwanachama: $e'); }
  }

  Future<void> leaveGroup(String groupId, String groupName) async {
    final confirm = await showPassThroughDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ondoka kwenye group?'),
        content: LocalizedSelectableText('Utaondolewa kwenye "$groupName" na hutakuwa tena mwanachama. Unaweza kujiunga tena kwa Invite Code ikiwa group lipo wazi.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Ghairi')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFF97316)),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Ondoka'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await Supabase.instance.client.rpc('leave_group', params: {'p_group_id': groupId});
      message('Umeondoka kwenye group.');
      await loadGroups();
    } catch (e) { message('Imeshindikana kuondoka: $e'); }
  }

  Future<void> deleteGroup(String groupId, String groupName) async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) {
      message('Ingia kwenye akaunti kwanza.');
      return;
    }

    // Require the PIN belonging to this exact group before showing the
    // irreversible group-deletion confirmation.
    final pinController = TextEditingController();
    var checkingPin = false;
    String? pinError;
    bool? authorized;
    String? verifiedPin;
    try {
      final hasPin = await client.rpc('has_group_admin_pin', params: {
        'p_group_id': groupId,
      }) as bool;
      if (!hasPin) {
        message('PIN/Password ya Admin haijawekwa kwenye group hili. Owner aiweke kwanza.');
        return;
      }

      authorized = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, updateDialog) => AlertDialog(
            title: const Text('ULINZI: PIN YA ADMIN WA GROUP'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Ingiza PIN/Password ya Admin wa "$groupName". PIN ya group nyingine haitaruhusu kufuta group hili.'),
                const SizedBox(height: 12),
                TextField(
                  controller: pinController,
                  autofocus: true,
                  obscureText: true,
                  keyboardType: TextInputType.visiblePassword,
                  enableSuggestions: false,
                  autocorrect: false,
                  enabled: !checkingPin,
                  decoration: InputDecoration(
                    labelText: 'PIN/Password ya Admin wa group',
                    errorText: pinError,
                  ),
                ),
                if (checkingPin) const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: checkingPin ? null : () => Navigator.of(dialogContext).pop(false),
                child: const Text('GHAIRI'),
              ),
              FilledButton(
                onPressed: checkingPin ? null : () async {
                  if (pinController.text.isEmpty) {
                    updateDialog(() { pinError = 'Weka PIN/Password kwanza.'; });
                    return;
                  }
                  updateDialog(() { checkingPin = true; pinError = null; });
                  try {
                    final valid = await client.rpc('verify_group_admin_pin', params: {
                      'p_group_id': groupId,
                      'p_pin': pinController.text,
                    }) as bool;
                    if (!dialogContext.mounted) return;
                    if (valid) {
                      verifiedPin = pinController.text;
                      Navigator.of(dialogContext).pop(true);
                    } else {
                      updateDialog(() {
                        checkingPin = false;
                        pinError = 'PIN si sahihi au huna ruhusa ya Admin wa group hili.';
                      });
                    }
                  } catch (_) {
                    if (!dialogContext.mounted) return;
                    updateDialog(() {
                      checkingPin = false;
                      pinError = 'Imeshindikana kuthibitisha PIN. Hakuna kilichofutwa.';
                    });
                  }
                },
                child: Text(checkingPin ? 'INATHIBITISHA...' : 'THIBITISHA PIN'),
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      message('Imeshindikana kuthibitisha PIN ya group: $e');
      return;
    } finally {
      pinController.dispose();
    }
    if (authorized != true || !mounted) return;

    try {
      final confirm = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: const Text('FUTA GROUP LOTE KABISA?'),
          content: LocalizedSelectableText(
            'PIN imethibitishwa. Una uhakika unataka kufuta "$groupName"? Mashindano na taarifa zake zinazohusiana na group hili pia zinaweza kufutwa. HATUA HII HAIWEZI KURUDISHWA.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('GHAIRI'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('NDIYO, FUTA GROUP KABISA'),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted) return;

      if (verifiedPin == null || verifiedPin!.isEmpty) {
        message('PIN haijathibitishwa. Hakuna kilichofutwa.');
        return;
      }
      await client.rpc('delete_group', params: {
        'p_group_id': groupId,
        'p_pin': verifiedPin,
      });

      if (!mounted) return;
      message('Group "$groupName" limefutwa kikamilifu.');
      await loadGroups();
    } on PostgrestException catch (e) {
      message('Imeshindikana kufuta group: ${e.message}');
    } catch (e) {
      message('Imeshindikana kufuta group: $e');
    }
  }

  Future<void> createGroupBackup(String groupId, String groupName) async {
    if (backingUpGroups.contains(groupId)) return;
    setState(() => backingUpGroups.add(groupId));
    try {
      final response = await Supabase.instance.client.functions.invoke(
        'create-backup',
        body: {'scope': 'group', 'group_id': groupId},
      );
      final data = response.data;
      if (data is! Map || data['success'] != true || data['download_url'] == null) {
        throw Exception(data is Map ? (data['error'] ?? 'Backup imeshindwa.') : 'Majibu ya backup si sahihi.');
      }
      // Open the human-readable report instead of showing raw JSON.
      // The original JSON backup remains stored for the restore process.
      final viewLink = data['view_url']?.toString();
      final reportData = data['report_data'];
      if (reportData is! Map) {
        throw Exception('Taarifa za jedwali hazijarudishwa na server. Tafadhali jaribu tena.');
      }
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => BackupReportPage(
          groupName: groupName,
          reportData: Map<String, dynamic>.from(reportData),
        ),
      ));
    } on FunctionException catch (e) {
      message('Backup imeshindwa: ${e.details ?? e.reasonPhrase ?? e.toString()}');
    } catch (e) {
      message('Backup imeshindwa: $e');
    } finally {
      if (mounted) setState(() => backingUpGroups.remove(groupId));
    }
  }

  Future<void> setGroupAdmin(String groupId, String userId, bool makeAdmin) async {
    try {
      await Supabase.instance.client.rpc('set_group_admin', params: {
        'p_group_id': groupId,
        'p_user_id': userId,
        'p_make_admin': makeAdmin,
      });
      message(makeAdmin ? 'Mwanachama amekuwa Admin wa group hili.' : 'Ruhusa za Admin zimeondolewa.');
      await loadGroups();
    } catch (e) {
      message('Imeshindikana kubadilisha role: $e');
    }
  }

  Future<void> transferOwnership(String groupId, String userId, String groupName) async {
    final confirm = await showPassThroughDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hamisha umiliki wa group?'),
        content: LocalizedSelectableText('Unahamisha umiliki wa "$groupName" kwa mwanachama huyu. Wewe utakuwa Admin badala ya Owner.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Ghairi')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hamisha umiliki')),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await Supabase.instance.client.rpc('transfer_group_ownership', params: {
        'p_group_id': groupId,
        'p_new_owner_id': userId,
      });
      message('Umiliki wa group umehamishwa kikamilifu.');
      await loadGroups();
    } catch (e) {
      message('Imeshindikana kuhamisha umiliki: $e');
    }
  }

  Future<void> unlockGroupAdmin(String groupId, String groupName) async {
    final client = Supabase.instance.client;
    final controller = TextEditingController();
    var checking = false;
    String? errorText;
    try {
      // The group dashboard must use the shared Group Admin password,
      // not the member's separate Supabase account password.
      final hasPassword = await client.rpc('has_group_admin_pin', params: {
        'p_group_id': groupId,
      }) as bool;
      if (!hasPassword) {
        message('Password ya Admin haijawekwa. Owner afungue Usalama wa Admin na kuiweka kwanza.');
        return;
      }

      final verified = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, updateDialog) => AlertDialog(
            title: Text('INGIA ADMIN • $groupName'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Ingiza password ya Group iliyowekwa kwenye Usalama wa Admin.'),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  autofocus: true,
                  obscureText: true,
                  keyboardType: TextInputType.visiblePassword,
                  textCapitalization: TextCapitalization.none,
                  enableSuggestions: false,
                  autocorrect: false,
                  enabled: !checking,
                  onChanged: (_) => updateDialog(() {}),
                  onSubmitted: (_) async {
                    if (checking || controller.text.isEmpty) return;
                    updateDialog(() { checking = true; errorText = null; });
                    try {
                      final valid = await client.rpc('verify_group_admin_pin', params: {
                        'p_group_id': groupId,
                        'p_pin': controller.text,
                      }) as bool;
                      if (!dialogContext.mounted) return;
                      if (valid) {
                        Navigator.of(dialogContext).pop(true);
                      } else {
                        updateDialog(() {
                          checking = false;
                          errorText = 'Password ya Group si sahihi.';
                        });
                      }
                    } catch (e) {
                      if (!dialogContext.mounted) return;
                      updateDialog(() {
                        checking = false;
                        errorText = 'Imeshindikana kuthibitisha: $e';
                      });
                    }
                  },
                  decoration: InputDecoration(
                    labelText: tr('Password ya Group'),
                    errorText: errorText,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: checking ? null : () => Navigator.of(dialogContext).pop(false),
                child: const Text('GHAIRI'),
              ),
              FilledButton(
                onPressed: checking || controller.text.isEmpty ? null : () async {
                  updateDialog(() { checking = true; errorText = null; });
                  try {
                    final valid = await client.rpc('verify_group_admin_pin', params: {
                      'p_group_id': groupId,
                      'p_pin': controller.text,
                    }) as bool;
                    if (!dialogContext.mounted) return;
                    if (valid) {
                      Navigator.of(dialogContext).pop(true);
                    } else {
                      updateDialog(() {
                        checking = false;
                        errorText = 'Password ya Group si sahihi.';
                      });
                    }
                  } catch (e) {
                    if (!dialogContext.mounted) return;
                    updateDialog(() {
                      checking = false;
                      errorText = 'Imeshindikana kuthibitisha: $e';
                    });
                  }
                },
                child: Text(checking ? 'INATHIBITISHA...' : 'FUNGUA ADMIN'),
              ),
            ],
          ),
        ),
      );

      if (verified == true && mounted) {
        message('Password ya Group imekubaliwa. Unafungua dashboard...');
        await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => GroupAdminDashboardPage(
            groupId: groupId,
            groupName: groupName,
          ),
        ));
      }
    } catch (e) {
      message('Imeshindikana kuthibitisha password ya Group: $e');
    } finally {
      controller.dispose();
    }
  }

  Future<void> manageGroupAdminPin(String groupId, String groupName) async {
    final client = Supabase.instance.client;
    final oldPin = TextEditingController();
    final newPin = TextEditingController();
    final confirmPin = TextEditingController();
    var saving = false;

    try {
      final hasPin = await client.rpc('has_group_admin_pin', params: {
        'p_group_id': groupId,
      }) as bool;

      await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, updateDialog) => AlertDialog(
            title: Text('Usalama wa Admin • $groupName'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasPin) ...[
                    const Text('Tumia keyboard ya kawaida: unaweza kuweka herufi kubwa/ndogo, namba na alama. Angalau vibambo 6.'),
                    const SizedBox(height: 10),
                    TextField(
                      controller: oldPin,
                      obscureText: true,
                      keyboardType: TextInputType.visiblePassword,
                      enableSuggestions: false,
                      autocorrect: false,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(labelText: tr('PIN/Password ya sasa')),
                    ),
                    const SizedBox(height: 10),
                  ] else
                    const Text('Weka PIN au password ya kwanza ya Admin wa group hili.'),
                  TextField(
                    controller: newPin,
                    obscureText: true,
                    keyboardType: TextInputType.visiblePassword,
                    enableSuggestions: false,
                    autocorrect: false,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(labelText: tr('PIN/Password mpya (herufi, namba au alama 6+)')),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: confirmPin,
                    obscureText: true,
                    keyboardType: TextInputType.visiblePassword,
                    enableSuggestions: false,
                    autocorrect: false,
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(labelText: tr('Rudia PIN/Password mpya')),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.of(dialogContext).pop(false),
                child: const Text('Ghairi'),
              ),
              FilledButton(
                onPressed: saving ? null : () async {
                  if (newPin.text.trim().length < 6 ||
                      newPin.text != confirmPin.text ||
                      (hasPin && oldPin.text.isEmpty)) {
                    ScaffoldMessenger.of(dialogContext).showSnackBar(
                      const SnackBar(content: Text('PIN mpya lazima iwe na angalau herufi/namba 6 na zote mbili zifanane.')),
                    );
                    return;
                  }

                  updateDialog(() => saving = true);
                  try {
                    if (hasPin) {
                      final valid = await client.rpc('verify_group_admin_pin', params: {
                        'p_group_id': groupId,
                        'p_pin': oldPin.text,
                      }) as bool;
                      if (!valid) {
                        throw Exception('PIN/Password ya sasa si sahihi.');
                      }
                    }

                    await client.rpc('set_group_admin_pin', params: {
                      'p_group_id': groupId,
                      'p_pin': newPin.text,
                    });

                    if (!dialogContext.mounted) return;
                    Navigator.of(dialogContext).pop(true);
                    message('PIN ya Admin wa "$groupName" imehifadhiwa kikamilifu.');
                  } catch (e) {
                    if (dialogContext.mounted) {
                      updateDialog(() => saving = false);
                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                        SnackBar(content: CopyableMessage('Imeshindikana kuhifadhi PIN: $e')),
                      );
                    }
                  }
                },
                child: Text(saving ? 'INAHIFADHI...' : 'HIFADHI'),
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      message('Imeshindikana kufungua mipangilio ya PIN: $e');
    } finally {
      oldPin.dispose();
      newPin.dispose();
      confirmPin.dispose();
    }
  }

  Future<void> restoreGroupBackup(String backupId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rejesha backup ya Group?'),
        content: const Text('Taarifa za backup zitaunganishwa kwenye database. Kama Group lilifutwa, litaundwa tena na wewe utakuwa Owner; roles za zamani za Admin hazitarejeshwa moja kwa moja.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Ghairi')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Rejesha sasa')),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    if (backupActionsInProgress.contains(backupId)) return;
    setState(() => backupActionsInProgress.add(backupId));
    try {
      final response = await Supabase.instance.client.functions.invoke(
        'restore-backup',
        body: {'backup_id': backupId},
      );
      final data = response.data;
      if (data is! Map || data['success'] != true) {
        throw Exception(data is Map ? (data['error'] ?? 'Restore imeshindwa.') : 'Majibu ya restore si sahihi.');
      }
      message(data['message']?.toString() ?? 'Backup imerejeshwa.');
      _refreshBackupHistory();
      await loadGroups();
    } on FunctionException catch (e) {
      message('Restore imeshindwa: ${e.details ?? e.reasonPhrase ?? e.toString()}');
    } catch (e) {
      message('Restore imeshindwa: $e');
    } finally {
      if (mounted) setState(() => backupActionsInProgress.remove(backupId));
    }
  }

  Future<void> deleteGroupBackup(String backupId) async {
    if (backupActionsInProgress.contains(backupId)) return;
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) {
      message('Ingia kwenye akaunti kwanza.');
      return;
    }

    final pinController = TextEditingController();
    var checkingPin = false;
    String? pinError;
    bool? authorized;
    String? verifiedPin;
    String? verifiedGroupId;
    try {
      // Resolve the exact group attached to this user's backup. Never trust a
      // group ID supplied by the UI or allow a backup belonging to another user.
      final backup = await client.from('backup_export_requests')
        .select('group_id')
        .eq('id', backupId)
        .eq('requested_by', user.id)
        .eq('scope', 'group')
        .eq('status', 'ready')
        .maybeSingle();
      final groupId = backup?['group_id']?.toString();
      if (groupId == null || groupId.isEmpty) {
        message('Backup haijapatikana au si yako. Hakuna kilichofutwa.');
        return;
      }
      verifiedGroupId = groupId;

      final hasPin = await client.rpc('has_group_admin_pin', params: {
        'p_group_id': groupId,
      }) as bool;
      if (!hasPin) {
        message('PIN/Password ya Admin haijawekwa kwenye group hili. Owner aiweke kwanza.');
        return;
      }

      authorized = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, updateDialog) => AlertDialog(
            title: const Text('ULINZI: PIN YA ADMIN WA GROUP'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Ingiza PIN/Password ya Admin ya group hili. PIN ya group nyingine haitaruhusu kufuta backup hii.'),
                const SizedBox(height: 12),
                TextField(
                  controller: pinController,
                  autofocus: true,
                  obscureText: true,
                  keyboardType: TextInputType.visiblePassword,
                  textCapitalization: TextCapitalization.none,
                  enableSuggestions: false,
                  autocorrect: false,
                  enabled: !checkingPin,
                  decoration: InputDecoration(
                    labelText: 'PIN/Password ya Admin wa group',
                    errorText: pinError,
                  ),
                ),
                if (checkingPin) const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: checkingPin ? null : () => Navigator.of(dialogContext).pop(false),
                child: const Text('GHAIRI'),
              ),
              FilledButton(
                onPressed: checkingPin ? null : () async {
                  if (pinController.text.isEmpty) {
                    updateDialog(() { pinError = 'Weka PIN/Password kwanza.'; });
                    return;
                  }
                  updateDialog(() { checkingPin = true; pinError = null; });
                  try {
                    final valid = await client.rpc('verify_group_admin_pin', params: {
                      'p_group_id': groupId,
                      'p_pin': pinController.text,
                    }) as bool;
                    if (!dialogContext.mounted) return;
                    if (valid) {
                      verifiedPin = pinController.text;
                      Navigator.of(dialogContext).pop(true);
                    } else {
                      updateDialog(() {
                        checkingPin = false;
                        pinError = 'PIN si sahihi au huna ruhusa ya Admin wa group hili.';
                      });
                    }
                  } catch (_) {
                    if (!dialogContext.mounted) return;
                    updateDialog(() {
                      checkingPin = false;
                      pinError = 'Imeshindikana kuthibitisha PIN. Hakuna kilichofutwa.';
                    });
                  }
                },
                child: Text(checkingPin ? 'INATHIBITISHA...' : 'THIBITISHA PIN'),
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      message('Imeshindikana kuthibitisha PIN ya group: $e');
      return;
    } finally {
      pinController.dispose();
    }
    if (authorized != true || !mounted) return;
    if (verifiedPin == null || verifiedPin!.isEmpty || verifiedGroupId == null) {
      message('PIN haijathibitishwa. Hakuna kilichofutwa.');
      return;
    }

    final finalConfirm = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('FUTA BACKUP KABISA?'),
        content: const Text('PIN ya Admin wa group imethibitishwa. Backup hii na faili lake zitafutwa kabisa. Group lenyewe na data zake hazitafutwa. HATUA HII HAIWEZI KURUDISHWA.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('GHAIRI')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('NDIYO, FUTA KABISA'),
          ),
        ],
      ),
    );
    if (finalConfirm != true || !mounted) return;

    setState(() => backupActionsInProgress.add(backupId));
    try {
      final response = await client.functions.invoke(
        'delete-backup',
        body: {'backup_id': backupId, 'p_pin': verifiedPin},
      );
      final data = response.data;
      if (data is! Map || data['success'] != true) {
        throw Exception(data is Map ? (data['error'] ?? 'Kufuta backup kumeshindikana.') : 'Majibu ya server si sahihi.');
      }
      message(data['message']?.toString() ?? 'Backup imefutwa kabisa.');
      _refreshBackupHistory();
    } on FunctionException catch (e) {
      message('Imeshindikana kufuta backup: ${e.details ?? e.reasonPhrase ?? e.toString()}');
    } catch (e) {
      message('Imeshindikana kufuta backup: $e');
    } finally {
      if (mounted) setState(() => backupActionsInProgress.remove(backupId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = supabaseReady && Supabase.instance.client.auth.currentUser != null;
    return Scaffold(
      appBar: AppBar(title: const Text('GROUPS ZANGU')),
      body: !signedIn
        ? const Padding(padding: EdgeInsets.all(18),
            child: EmptyState(message: 'Ingia kwenye akaunti kwanza ili kuunda au kujiunga na group.'))
        : ListView(padding: const EdgeInsets.all(16), children: [
          const Text('CREATE GROUP', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
          const SizedBox(height: 10),
          if (!trialStatusLoaded)
            const Center(child: CircularProgressIndicator())
          else if (trialGroupAccess) ...[
            Text(tr(trialGroupIsTrial
                ? '7-DAY FREE TRIAL: Create your group without an access code.'
                : 'ACTIVE SUBSCRIPTION: Create your group without an access code.'),
              style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.green)),
            const SizedBox(height: 10),
            TextField(controller: nameController,
              decoration: InputDecoration(labelText: tr('Jina la group'))),
            const SizedBox(height: 10),
            TextField(controller: descriptionController, maxLines: 2,
              decoration: InputDecoration(labelText: tr('Maelezo (si lazima)'))),
            const SizedBox(height: 10),
            FilledButton.icon(onPressed: loading ? null : createGroup,
              icon: const Icon(Icons.add_circle_outline),
              label: Text(tr('Create Group — kuwa Admin'))),
          ] else if (!showAccessCodeStep)
            FilledButton.icon(
              onPressed: loading ? null : () => setState(() => showAccessCodeStep = true),
              icon: const Icon(Icons.add_circle_outline),
              label: Text(tr('CREATE MY GROUP')),
            )
          else ...[
            Text(tr('PAYMENT BEFORE REGISTRATION'), style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(tr('Enter the one-time code the administrator gave you after verifying payment.')),
            const SizedBox(height: 10),
            TextField(
              controller: accessCodeController,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: tr('Verified access code'),
                hintText: 'KICK-XXXXXXXX-XXXXXXXX-XXXXXXXX',
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) {
                if (accessCodeVerified) setState(() => accessCodeVerified = false);
              },
            ),
            const SizedBox(height: 10),
            if (!accessCodeVerified)
              FilledButton.icon(
                onPressed: loading ? null : verifyGroupAccessCode,
                icon: const Icon(Icons.verified_user_outlined),
                label: Text(loading ? tr('Checking...') : tr('Verify code')),
              ),
            if (accessCodeVerified) ...[
              Text('${tr('Access code verified.')}: $verifiedAccessPlan',
                style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.green)),
              const SizedBox(height: 10),
              TextField(controller: nameController,
                decoration: InputDecoration(labelText: tr('Jina la group'))),
              const SizedBox(height: 10),
              TextField(controller: descriptionController, maxLines: 2,
                decoration: InputDecoration(labelText: tr('Maelezo (si lazima)'))),
              const SizedBox(height: 10),
              FilledButton.icon(onPressed: loading ? null : createGroup,
                icon: const Icon(Icons.add_circle_outline),
                label: Text(tr('Create Group — kuwa Admin'))),
            ],
            TextButton(
              onPressed: loading ? null : () => setState(() {
                showAccessCodeStep = false;
                accessCodeVerified = false;
                accessCodeController.clear();
              }),
              child: Text(tr('Cancel')),
            ),
          ],
          const Divider(height: 30),
          const Text('JOIN GROUP', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
          const SizedBox(height: 10),
          TextField(controller: codeController, textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(labelText: tr('Group Invite Code'), hintText: tr('GRP-XXXXXXXX'))),
          const SizedBox(height: 10),
          OutlinedButton.icon(onPressed: loading ? null : joinGroup,
            icon: const Icon(Icons.login), label: const Text('Join Group')),
          const Divider(height: 30),
          const SectionTitle(title: 'BACKUP ZILIZOHIFADHIWA'),
          const SizedBox(height: 8),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: backupHistoryFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator());
              }
              if (snapshot.hasError) {
                return Text('Backup history haijapatikana: ${snapshot.error}');
              }
              final backups = snapshot.data ?? [];
              if (backups.isEmpty) {
                return const Text('Hakuna backup za Group zilizohifadhiwa bado.',
                  style: TextStyle(color: Colors.white60));
              }
              return Column(children: backups.map((backup) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.backup, color: Color(0xFF86EFAC)),
                        title: Text('Backup • ${backup['created_at']?.toString().substring(0, 10) ?? ''}'),
                        subtitle: Text('Marejesho: ${backup['restore_count'] ?? 0}'),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: backupActionsInProgress.contains(backup['id'].toString())
                                  ? null
                                  : () => restoreGroupBackup(backup['id'].toString()),
                              icon: backupActionsInProgress.contains(backup['id'].toString())
                                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                  : const Icon(Icons.restore),
                              label: const Text('REJESHA'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFEF4444)),
                              onPressed: backupActionsInProgress.contains(backup['id'].toString())
                                  ? null
                                  : () => deleteGroupBackup(backup['id'].toString()),
                              icon: const Icon(Icons.delete_forever),
                              label: const Text('FUTA KABISA'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              )).toList());
            },
          ),
          const Divider(height: 28),
          const SectionTitle(title: 'GROUPS ULIZOJIUNGA'),
          const SizedBox(height: 10),
          if (loading) const Center(child: CircularProgressIndicator()),
          if (!loading && groups.isEmpty) const EmptyState(message: 'Bado hujaunda au kujiunga na group.'),
          ...groups.map((entry) {
            final group = entry['groups'] as Map<String, dynamic>? ?? {};
            final groupId = entry['group_id'].toString();
            final role = entry['role']?.toString() ?? 'player';
            final isAdmin = role == 'owner' || role == 'admin';
            final isOwner = role == 'owner';
            return Card(
              child: ExpansionTile(
                leading: CircleAvatar(
                  backgroundColor: const Color(0xFF16A34A).withValues(alpha: .18),
                  child: Icon(isAdmin ? Icons.admin_panel_settings : Icons.groups,
                    color: const Color(0xFF86EFAC))),
                title: Text(group['name']?.toString() ?? 'Group'),
                subtitle: Text(isAdmin ? 'OWNER / ADMIN' : role.toUpperCase()),
                children: [
                  if (isAdmin)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: LocalizedSelectableText('Invite Code: ${group['invite_code'] ?? ''}'),
                    ),
                  if (isOwner)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => manageGroupAdminPin(
                            groupId, group['name']?.toString() ?? 'Group'),
                          icon: const Icon(Icons.lock_outline),
                          label: const Text('WEKA / BADILI PIN YA ADMIN (OWNER)'),
                        ),
                      ),
                    ),
                  if (isAdmin && !unlockedAdminGroups.contains(groupId))
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      child: SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () => unlockGroupAdmin(
                            groupId, group['name']?.toString() ?? 'Group'),
                          icon: const Icon(Icons.lock_open),
                          label: const Text('INGIA ADMIN • WEKA PIN'),
                        ),
                      ),
                    ),
                  if (isAdmin && unlockedAdminGroups.contains(groupId))
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: OutlinedButton.icon(
                        onPressed: () => setState(() => unlockedAdminGroups.remove(groupId)),
                        icon: const Icon(Icons.lock),
                        label: const Text('FUNGA ADMIN'),
                      ),
                    ),
                  if (isAdmin && unlockedAdminGroups.contains(groupId))
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                      child: SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: backingUpGroups.contains(groupId)
                              ? null
                              : () => createGroupBackup(groupId, group['name']?.toString() ?? 'Group'),
                          icon: backingUpGroups.contains(groupId)
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.cloud_download_outlined),
                          label: Text(backingUpGroups.contains(groupId) ? 'INATENGENEZA BACKUP...' : 'ANGALIA TAARIFA ZA BACKUP'),
                        ),
                      ),
                    ),
                  if (isAdmin && unlockedAdminGroups.contains(groupId))
                    FutureBuilder<List<Map<String, dynamic>>>(
                      future: Supabase.instance.client.from('group_members')
                        .select('user_id,role')
                        .eq('group_id', groupId)
                        .order('joined_at'),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Padding(
                            padding: EdgeInsets.all(12),
                            child: CircularProgressIndicator(),
                          );
                        }
                        if (snapshot.hasError) {
                          return Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text('Imeshindikana kupakia wanachama: ${snapshot.error}'),
                          );
                        }
                        final members = snapshot.data ?? [];
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Card(
                              margin: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                              child: ListTile(
                                leading: const CircleAvatar(
                                  child: Icon(Icons.groups_2, color: Color(0xFF86EFAC)),
                                ),
                                title: const Text('Wachezaji waliojisajili kwenye group'),
                                subtitle: Text('${members.length} wanachama'),
                                trailing: Text('${members.length}',
                                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                              ),
                            ),
                            const Padding(
                              padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                              child: Text('ORODHA YA WANACHAMA',
                                style: TextStyle(fontWeight: FontWeight.w900)),
                            ),
                            ...members.map((member) {
                            final memberId = member['user_id'].toString();
                            final memberRole = member['role'].toString();
                            final canRemove = memberId != Supabase.instance.client.auth.currentUser?.id &&
                              memberRole != 'owner' &&
                              (isOwner || memberRole == 'player');
                            return ListTile(
                              dense: true,
                              leading: const Icon(Icons.person_outline),
                              title: Text('Mchezaji ${memberId.substring(0, 8)}…'),
                              subtitle: Text(memberRole.toUpperCase()),
                              trailing: isOwner && memberId != Supabase.instance.client.auth.currentUser?.id
                                ? PopupMenuButton<String>(
                                    tooltip: 'Simamia mwanachama',
                                    onSelected: (action) {
                                      if (action == 'promote') setGroupAdmin(groupId, memberId, true);
                                      if (action == 'demote') setGroupAdmin(groupId, memberId, false);
                                      if (action == 'transfer') transferOwnership(
                                        groupId, memberId, group['name']?.toString() ?? 'Group');
                                      if (action == 'remove') removeMember(groupId, memberId);
                                    },
                                    itemBuilder: (_) => [
                                      if (memberRole == 'player')
                                        const PopupMenuItem(value: 'promote', child: Text('Mteue Admin')),
                                      if (memberRole == 'admin')
                                        const PopupMenuItem(value: 'demote', child: Text('Mshushe kuwa Player')),
                                      const PopupMenuItem(value: 'transfer', child: Text('Hamisha umiliki hapa')),
                                      if (memberRole != 'owner')
                                        const PopupMenuItem(value: 'remove', child: Text('Ondoa kwenye group')),
                                    ],
                                  )
                                : canRemove ? IconButton(
                                    tooltip: 'Ondoa mwanachama',
                                    icon: const Icon(Icons.person_remove_alt_1, color: Color(0xFFF97316)),
                                    onPressed: () => removeMember(groupId, memberId),
                                  ) : null,
                            );
                          }),
                          ],
                        );
                      },
                    ),
                  if (!isOwner)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      child: SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => leaveGroup(groupId, group['name']?.toString() ?? 'Group'),
                          icon: const Icon(Icons.logout, color: Color(0xFFF97316)),
                          label: const Text('LEAVE GROUP', style: TextStyle(color: Color(0xFFF97316))),
                        ),
                      ),
                    ),
                  if (isOwner)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      child: SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => deleteGroup(groupId, group['name']?.toString() ?? 'Group'),
                          icon: const Icon(Icons.delete_forever, color: Color(0xFFEF4444)),
                          label: const Text('FUTA GROUP ZIMA', style: TextStyle(color: Color(0xFFEF4444))),
                        ),
                      ),
                    ),
                ],
              ),
            );
          }),
        ]),
    );
  }
}
const Map<String, Map<String, String>> _accountSecurityTranslations = {
  'en': {
    'ACCOUNT BAN & SECURITY':'ACCOUNT BAN & SECURITY',
    'ACCOUNT BANNED':'ACCOUNT BANNED','Your account has been banned.':'Your account has been banned.','Ban reason:':'Ban reason:','Ban until':'Ban until','Contact management to appeal.':'Contact management to appeal.','View Generated Code':'View Generated Code','Sign out':'Sign out','Manage account restrictions':'Manage account restrictions',
    'BAN HISTORY & SECURITY LOGS':'BAN HISTORY & SECURITY LOGS','Changed by':'Changed by',
    'ABUSE REPORT REVIEW QUEUE':'ABUSE REPORT REVIEW QUEUE','Accounts with reports from at least 3 different people in the last 30 days are flagged for Admin Mkuu review. Reports do not automatically ban an account.':'Accounts reported by at least 3 different people in the last 30 days are flagged for Admin Mkuu review. Reports do not automatically ban an account.','No accounts currently meet the review threshold.':'No accounts currently meet the review threshold.','Different reporters':'Different reporters','Total reports':'Total reports','Tournaments':'Tournaments','HIGH':'HIGH','REVIEW':'REVIEW',
    'Ban account':'Ban account','Unban account':'Unban account','Ban reason':'Ban reason',
    'Enter a clear reason for this restriction.':'Enter a clear reason for this restriction.',
    'Permanent ban':'Permanent ban','Ban for 1 day':'Ban for 1 day','Ban for 7 days':'Ban for 7 days',
    'Ban for 30 days':'Ban for 30 days','Confirm ban':'Confirm ban','Account banned':'Account banned',
    'Account unbanned':'Account unbanned','No accounts found':'No accounts found',
    'Banned':'Banned','Active':'Active','Account restricted':'Account restricted',
    'Your account is restricted. Reason:':'Your account is restricted. Reason:',
    'Contact support to appeal this decision.':'Contact support to appeal this decision.',
    'Only the system administrator can manage account bans.':'Only the system administrator can manage account bans.',
    'Ban status could not be verified. Refresh and try again.':'Ban status could not be verified. Refresh and try again.',
  },
  'sw': {
    'ACCOUNT BAN & SECURITY':'KUFUNGA AKAUNTI NA USALAMA',
    'ACCOUNT BANNED':'AKAUNTI IMEFUNGIWA','Your account has been banned.':'Akaunti yako imefungiwa.','Ban reason:':'Sababu ya Ban:','Ban until':'Ban inaisha','Contact management to appeal.':'Wasiliana na usimamizi kuomba mapitio.','View Generated Code':'Angalia Code Iliyotengenezwa','Sign out':'Toka','Manage account restrictions':'Simamia vizuizi vya akaunti',
    'BAN HISTORY & SECURITY LOGS':'HISTORIA YA BAN NA REKODI ZA USALAMA','Changed by':'Aliyebadilisha',
    'ABUSE REPORT REVIEW QUEUE':'ORODHA YA UKAGUZI WA RIPOTI ZA MATUMIZI MABAYA','Accounts with reports from at least 3 different people in the last 30 days are flagged for Admin Mkuu review. Reports do not automatically ban an account.':'Akaunti zilizoripotiwa na watu wasiopungua 3 tofauti ndani ya siku 30 hupelekwa kwa Admin Mkuu kukagua. Ripoti hazifungi akaunti moja kwa moja.','No accounts currently meet the review threshold.':'Hakuna akaunti iliyofikia kiwango cha ukaguzi kwa sasa.','Different reporters':'Watu tofauti walioripoti','Total reports':'Jumla ya ripoti','Tournaments':'Mashindano','HIGH':'HATARI KUBWA','REVIEW':'KAGUA',
    'Ban account':'Fungia akaunti','Unban account':'Ruhusu akaunti','Ban reason':'Sababu ya kufungia',
    'Enter a clear reason for this restriction.':'Andika sababu iliyo wazi ya kizuizi hiki.',
    'Permanent ban':'Kufungia moja kwa moja','Ban for 1 day':'Fungia siku 1','Ban for 7 days':'Fungia siku 7',
    'Ban for 30 days':'Fungia siku 30','Confirm ban':'Thibitisha kufungia','Account banned':'Akaunti imefungiwa',
    'Account unbanned':'Akaunti imeruhusiwa','No accounts found':'Hakuna akaunti zilizopatikana',
    'Banned':'Imefungiwa','Active':'Hai','Account restricted':'Akaunti imewekewa kizuizi',
    'Your account is restricted. Reason:':'Akaunti yako imewekewa kizuizi. Sababu:',
    'Contact support to appeal this decision.':'Wasiliana na msaada kuwasilisha rufaa.',
    'Only the system administrator can manage account bans.':'Msimamizi mkuu pekee ndiye anayeruhusiwa kusimamia vifungio vya akaunti.',
    'Ban status could not be verified. Refresh and try again.':'Hali ya Ban haikuweza kuthibitishwa. Onyesha upya kisha ujaribu tena.',
  },
  'fr': {
    'ACCOUNT BAN & SECURITY':'BLOCAGE DE COMPTE ET SÉCURITÉ',
    'ACCOUNT BANNED':'COMPTE BLOQUÉ','Your account has been banned.':'Votre compte a été bloqué.','Ban reason:':'Motif du blocage :','Ban until':'Blocage jusqu’au','Contact management to appeal.':'Contactez la direction pour faire appel.','View Generated Code':'Voir le code généré','Sign out':'Se déconnecter','Manage account restrictions':'Gérer les restrictions de compte',
    'BAN HISTORY & SECURITY LOGS':'HISTORIQUE DES BLOCAGES ET JOURNAL DE SÉCURITÉ','Changed by':'Modifié par',
    'ABUSE REPORT REVIEW QUEUE':'FILE DE VÉRIFICATION DES SIGNALEMENTS','Accounts with reports from at least 3 different people in the last 30 days are flagged for Admin Mkuu review. Reports do not automatically ban an account.':'Les comptes signalés par au moins 3 personnes différentes en 30 jours sont soumis à Admin Mkuu. Les signalements ne bloquent pas automatiquement un compte.','No accounts currently meet the review threshold.':'Aucun compte ne remplit actuellement le seuil de vérification.','Different reporters':'Signaleurs différents','Total reports':'Total des signalements','Tournaments':'Tournois','HIGH':'ÉLEVÉ','REVIEW':'À VÉRIFIER',
    'Ban account':'Bloquer le compte','Unban account':'Débloquer le compte','Ban reason':'Motif du blocage',
    'Enter a clear reason for this restriction.':'Saisissez un motif clair pour cette restriction.',
    'Permanent ban':'Blocage permanent','Ban for 1 day':'Bloquer 1 jour','Ban for 7 days':'Bloquer 7 jours',
    'Ban for 30 days':'Bloquer 30 jours','Confirm ban':'Confirmer le blocage','Account banned':'Compte bloqué',
    'Account unbanned':'Compte débloqué','No accounts found':'Aucun compte trouvé',
    'Banned':'Bloqué','Active':'Actif','Account restricted':'Compte restreint',
    'Your account is restricted. Reason:':'Votre compte est restreint. Motif :',
    'Contact support to appeal this decision.':'Contactez le support pour faire appel.',
    'Only the system administrator can manage account bans.':'Seul l’administrateur système peut gérer les blocages.',
    'Ban status could not be verified. Refresh and try again.':'Le statut du blocage n’a pas pu être vérifié. Actualisez et réessayez.',
  },
  'ar': {
    'ACCOUNT BAN & SECURITY':'حظر الحساب والأمان',
    'ACCOUNT BANNED':'الحساب محظور','Your account has been banned.':'تم حظر حسابك.','Ban reason:':'سبب الحظر:','Ban until':'ينتهي الحظر في','Contact management to appeal.':'تواصل مع الإدارة لتقديم استئناف.','View Generated Code':'عرض الرمز الذي تم إنشاؤه','Sign out':'تسجيل الخروج','Manage account restrictions':'إدارة قيود الحساب',
    'BAN HISTORY & SECURITY LOGS':'سجل الحظر وسجلات الأمان','Changed by':'تم التغيير بواسطة',
    'ABUSE REPORT REVIEW QUEUE':'قائمة مراجعة بلاغات إساءة الاستخدام','Accounts with reports from at least 3 different people in the last 30 days are flagged for Admin Mkuu review. Reports do not automatically ban an account.':'تُحال الحسابات التي أبلغ عنها 3 أشخاص مختلفين على الأقل خلال 30 يومًا إلى المسؤول الرئيسي للمراجعة. لا تؤدي البلاغات إلى الحظر تلقائيًا.','No accounts currently meet the review threshold.':'لا توجد حسابات بلغت حد المراجعة حاليًا.','Different reporters':'المبلّغون المختلفون','Total reports':'إجمالي البلاغات','Tournaments':'البطولات','HIGH':'مرتفع','REVIEW':'مراجعة',
    'Ban account':'حظر الحساب','Unban account':'إلغاء حظر الحساب','Ban reason':'سبب الحظر',
    'Enter a clear reason for this restriction.':'أدخل سببًا واضحًا لهذا التقييد.',
    'Permanent ban':'حظر دائم','Ban for 1 day':'حظر لمدة يوم','Ban for 7 days':'حظر لمدة 7 أيام',
    'Ban for 30 days':'حظر لمدة 30 يومًا','Confirm ban':'تأكيد الحظر','Account banned':'تم حظر الحساب',
    'Account unbanned':'تم إلغاء حظر الحساب','No accounts found':'لم يتم العثور على حسابات',
    'Banned':'محظور','Active':'نشط','Account restricted':'الحساب مقيّد',
    'Your account is restricted. Reason:':'حسابك مقيّد. السبب:',
    'Contact support to appeal this decision.':'تواصل مع الدعم لتقديم استئناف.',
    'Only the system administrator can manage account bans.':'يمكن لمسؤول النظام فقط إدارة حظر الحسابات.',
    'Ban status could not be verified. Refresh and try again.':'تعذر التحقق من حالة الحظر. حدّث الصفحة وحاول مرة أخرى.',
  },
};

class AccountSecurityAdminPanel extends StatefulWidget {
  const AccountSecurityAdminPanel({super.key});
  @override
  State<AccountSecurityAdminPanel> createState() => _AccountSecurityAdminPanelState();
}

class _AccountSecurityAdminPanelState extends State<AccountSecurityAdminPanel> {
  bool loading = true;
  String? error;
  List<Map<String, dynamic>> accounts = [];
  List<Map<String, dynamic>> audit = [];
  List<Map<String, dynamic>> abuseQueue = [];

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final client = Supabase.instance.client;
      final rows = await client.from('profiles').select('id,display_name,role').order('created_at', ascending: false).limit(300);
      final security = await client.from('account_security').select('user_id,is_banned,ban_reason,ban_until');
      final auditRows = await client.from('account_security_audit')
          .select('user_id,action,reason,ban_until,changed_by,changed_at')
          .order('changed_at', ascending: false).limit(50);
      audit = List<Map<String, dynamic>>.from(auditRows);
      // Abuse-review data is supplementary. If this optional RPC is unavailable,
      // the core Ban/Unban account list must still load and remain usable.
      try {
        final queueRows = await client.rpc('get_abuse_review_queue');
        abuseQueue = List<Map<String, dynamic>>.from(queueRows);
      } catch (queueError) {
        abuseQueue = [];
        debugPrint('Abuse review queue unavailable: $queueError');
      }
      final byId = <String, Map<String, dynamic>>{};
      for (final item in security) { byId[item['user_id'].toString()] = Map<String, dynamic>.from(item); }
      accounts = List<Map<String, dynamic>>.from(rows).map((row) {
        final item = Map<String, dynamic>.from(row);
        item['security'] = byId[item['id'].toString()];
        return item;
      }).toList();
    } catch (e) { error = e.toString(); }
    if (mounted) setState(() => loading = false);
  }

  Future<void> changeBan(Map<String, dynamic> account, bool ban) async {
    final userId = account['id'].toString();
    final reasonController = TextEditingController();
    int days = 0;
    if (ban) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => AlertDialog(
          title: Text(tr('Ban account')),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: reasonController, maxLines: 3,
              decoration: InputDecoration(labelText: tr('Ban reason'), hintText: tr('Enter a clear reason for this restriction.'))),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              value: 0,
              decoration: InputDecoration(labelText: tr('Ban duration')),
              items: [0,1,7,30].map((d) => DropdownMenuItem(value:d, child: Text(tr(d==0?'Permanent ban':d==1?'Ban for 1 day':d==7?'Ban for 7 days':'Ban for 30 days')))).toList(),
              onChanged: (v) => refresh(() => days = v ?? 0),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx,false), child: Text(tr('Cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx,true), child: Text(tr('Confirm ban'))),
          ],
        )),
      );
      if (confirmed != true) { reasonController.dispose(); return; }
      if (reasonController.text.trim().length < 5) {
        reasonController.dispose();
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Enter a clear reason for this restriction.'))));
        return;
      }
    }
    try {
      final current = Supabase.instance.client.auth.currentUser;
      if (current == null || current.id == userId) {
        throw Exception('You cannot ban your own signed-in account.');
      }
      await Supabase.instance.client.rpc(
        'admin_set_account_ban',
        params: {
          'p_user_id': userId,
          'p_ban': ban,
          'p_reason': ban ? reasonController.text.trim() : null,
          'p_days': ban ? days : 0,
        },
      );
      // Confirm the database state changed before reporting success in the UI.
      final verified = await Supabase.instance.client
          .from('account_security')
          .select('is_banned')
          .eq('user_id', userId)
          .maybeSingle();
      if ((verified?['is_banned'] == true) != ban) {
        throw Exception(tr('Ban status could not be verified. Refresh and try again.'));
      }
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr(ban ? 'Account banned' : 'Account unbanned'))));
      await load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally { reasonController.dispose(); }
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(padding: const EdgeInsets.all(14), child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(Icons.security, color: Color(0xFF4ADE80)),
          const SizedBox(width: 8),
          Expanded(child: Text(tr('ACCOUNT BAN & SECURITY'), style: const TextStyle(fontWeight: FontWeight.w900))),
          IconButton(onPressed: loading ? null : load, icon: const Icon(Icons.refresh)),
        ]),
        Text(tr('Manage account restrictions'), style: const TextStyle(color: Colors.white70, fontSize: 12)),
        if (loading) const Padding(padding: EdgeInsets.all(14), child: Center(child: CircularProgressIndicator()))
        else if (error != null) Text(error!)
        else if (accounts.isEmpty) Text(tr('No accounts found'))
        else ...accounts.map((account) {
          final status = account['security'] as Map<String,dynamic>?;
          final banned = status?['is_banned'] == true &&
            (status?['ban_until'] == null || DateTime.tryParse(status!['ban_until'].toString())?.isAfter(DateTime.now().toUtc()) == true);
          final name = (account['display_name'] ?? account['id']).toString();
          return ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(banned ? Icons.lock : Icons.person, color: banned ? Colors.redAccent : Colors.greenAccent),
            title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text('${account['role']} • ${tr(banned ? 'Banned' : 'Active')}${banned && status?['ban_reason'] != null ? ' • ${status?['ban_reason']}' : ''}', maxLines: 2, overflow: TextOverflow.ellipsis),
            trailing: TextButton(
              onPressed: () => changeBan(account, !banned),
              child: Text(tr(banned ? 'Unban account' : 'Ban account'),
                style: TextStyle(color: banned ? Colors.greenAccent : Colors.redAccent)),
            ),
          );
        }),
        const Divider(height: 24),
        Text(tr('ABUSE REPORT REVIEW QUEUE'),
          style: const TextStyle(fontWeight: FontWeight.w900)),
        Text(tr('Accounts with reports from at least 3 different people in the last 30 days are flagged for Admin Mkuu review. Reports do not automatically ban an account.'),
          style: const TextStyle(color: Colors.white70, fontSize: 12)),
        if (abuseQueue.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(tr('No accounts currently meet the review threshold.')))
        else
          ...abuseQueue.map((entry) => ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              entry['risk_level'] == 'high' ? Icons.warning_amber_rounded : Icons.flag_outlined,
              color: entry['risk_level'] == 'high' ? Colors.redAccent : Colors.orangeAccent,
            ),
            title: Text('${entry['reported_user_id']}',
              maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text('${tr('Different reporters')}: ${entry['unique_reporters']} • ${tr('Total reports')}: ${entry['total_reports']}\n${tr('Tournaments')}: ${entry['tournament_count']} • ${(entry['categories'] as List?)?.join(', ') ?? ''}',
              maxLines: 3, overflow: TextOverflow.ellipsis),
            trailing: Text(tr(entry['risk_level'] == 'high' ? 'HIGH' : 'REVIEW'),
              style: TextStyle(fontWeight: FontWeight.w900,
                color: entry['risk_level'] == 'high' ? Colors.redAccent : Colors.orangeAccent)),
          )),
        if (audit.isNotEmpty) ...[
          const Divider(height: 24),
          Text(tr('BAN HISTORY & SECURITY LOGS'),
            style: const TextStyle(fontWeight: FontWeight.w900)),
          ...audit.map((entry) => ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              entry['action'] == 'banned' ? Icons.gpp_bad_outlined : Icons.verified_user_outlined,
              color: entry['action'] == 'banned' ? Colors.redAccent : Colors.greenAccent,
            ),
            title: Text('${entry['action']} • ${entry['user_id']}',
              maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text('${entry['reason'] ?? ''}\n${tr('Changed by')}: ${entry['changed_by'] ?? ''} • ${entry['changed_at'] ?? ''}',
              maxLines: 3, overflow: TextOverflow.ellipsis),
          )),
        ],
      ],
    )),
  );
}


class PlatformSubscriptionPanel extends StatefulWidget {
  const PlatformSubscriptionPanel({super.key});
  @override
  State<PlatformSubscriptionPanel> createState() => _PlatformSubscriptionPanelState();
}

class _PlatformSubscriptionPanelState extends State<PlatformSubscriptionPanel> {
  final referenceController = TextEditingController();
  String selectedPlan = 'starter';
  bool generatingAccessCode = false;
  String? generatedAccessCode;
  String? generatedCodePaymentId;
  bool loading = true;
  bool sending = false;
  bool isSystemAdmin = false;
  Map<String, dynamic>? subscription;
  List<Map<String, dynamic>> payments = const [];
  List<Map<String, dynamic>> paymentMethods = const [];
  List<Map<String, dynamic>> monitoredSubscriptions = const [];
  Timer? _subscriptionMonitorTimer;
  Map<String, dynamic> paymentSettings = {
    'paybill_number': '326391897',
    'mobile_number': '0725110652',
    'account_name': 'MESHACK ASERI MBISE',
  };

  static const String adminMkuuId = 'f6f7be77-40e0-4d56-a4cd-074516a26d53';
  Map<String, int> prices = {
    'starter': 10000, 'pro': 25000, 'business': 50000,
  };

  @override
  void initState() {
    super.initState();
    loadSubscription();
  }

  @override
  void dispose() {
    _subscriptionMonitorTimer?.cancel();
    referenceController.dispose();
    super.dispose();
  }

  Future<void> loadSubscription() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null || !supabaseReady) {
      if (mounted) setState(() => loading = false);
      return;
    }
    try {
      // Load the subscription independently of group/tournament RLS.
      // Trial status belongs to the account and must be visible even before
      // the user has created or joined a group or tournament.
      final adminMkuu = user.id == adminMkuuId;
      Map<String, int> loadedPrices = Map<String, int>.from(prices);
      final ownSubscription = await client.from('platform_subscriptions')
          .select('plan_code,status,starts_at,expires_at,is_trial')
          .eq('organizer_id', user.id).maybeSingle();
      try {
        final settings = await client.from('platform_payment_settings')
            .select('paybill_number,mobile_number,account_name,starter_price_tzs,pro_price_tzs,business_price_tzs')
            .eq('id', true).single();
        paymentSettings = Map<String, dynamic>.from(settings);
        loadedPrices = {
          'starter': (settings['starter_price_tzs'] as num?)?.toInt() ?? 10000,
          'pro': (settings['pro_price_tzs'] as num?)?.toInt() ?? 25000,
          'business': (settings['business_price_tzs'] as num?)?.toInt() ?? 50000,
        };
      } catch (settingsError) {
        debugPrint('Platform payment settings load failed: $settingsError');
      }
      List<Map<String, dynamic>> methodRows = [];
      try {
        final methods = await client.from('platform_payment_methods')
            .select('id,category,provider_name,account_holder,account_number,phone_number,is_active,sort_order')
            .eq('is_active', true).order('category').order('sort_order').order('provider_name');
        methodRows = List<Map<String, dynamic>>.from(methods);
      } catch (methodsError) {
        debugPrint('Platform payment methods load failed: $methodsError');
      }
      List<Map<String, dynamic>> adminSubscriptionRows = [];
      if (adminMkuu) {
        final monitoredRows = await client.from('platform_subscriptions')
            .select('id,organizer_id,plan_code,status,starts_at,expires_at,is_trial')
            .order('expires_at');
        adminSubscriptionRows = List<Map<String, dynamic>>.from(monitoredRows);
      }
      List<Map<String, dynamic>> paymentRows = [];
      if (adminMkuu) {
        final rows = await client.from('platform_subscription_payments')
            .select('id,organizer_id,plan_code,amount_tzs,payer_reference,status,submitted_at')
            .eq('status', 'pending').order('submitted_at');
        paymentRows = List<Map<String, dynamic>>.from(rows);
      } else {
        final rows = await client.from('platform_subscription_payments')
            .select('id,plan_code,amount_tzs,payer_reference,status,submitted_at,period_ends_at,access_code_generated_at')
            .eq('organizer_id', user.id).order('submitted_at', ascending: false).limit(10);
        paymentRows = List<Map<String, dynamic>>.from(rows);
      }
      if (!mounted) return;
      setState(() {
        isSystemAdmin = adminMkuu;
        subscription = ownSubscription;
        payments = paymentRows;
        paymentMethods = methodRows;
        monitoredSubscriptions = adminSubscriptionRows;
        prices = loadedPrices;
        loading = false;
      });
      if (adminMkuu && _subscriptionMonitorTimer == null) {
        _subscriptionMonitorTimer = Timer.periodic(
          const Duration(minutes: 15),
          (_) => refreshAdminSubscriptionMonitor(),
        );
      }
    } catch (error) {
      if (mounted) setState(() => loading = false);
      debugPrint('Subscription load failed: $error');
    }
  }

  Future<void> refreshAdminSubscriptionMonitor() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null || user.id != adminMkuuId || !mounted) return;
    try {
      final rows = await Supabase.instance.client.from('platform_subscriptions')
          .select('id,organizer_id,plan_code,status,starts_at,expires_at,is_trial')
          .order('expires_at');
      if (!mounted || Supabase.instance.client.auth.currentUser?.id != adminMkuuId) return;
      setState(() {
        monitoredSubscriptions = List<Map<String, dynamic>>.from(rows);
      });
    } catch (error) {
      debugPrint('Admin subscription monitor refresh failed: $error');
    }
  }

  Future<void> submitPayment() async {
    final user = Supabase.instance.client.auth.currentUser;
    final reference = referenceController.text.trim();
    if (user == null || reference.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Enter a valid payment transaction reference.'))),
      );
      return;
    }
    setState(() => sending = true);
    try {
      await Supabase.instance.client.from('platform_subscription_payments').insert({
        'organizer_id': user.id,
        'plan_code': selectedPlan,
        'amount_tzs': prices[selectedPlan] ?? 0,
        'payment_method': 'mobile_money',
        'payer_reference': reference,
      });
      referenceController.clear();
      await loadSubscription();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('Payment submitted for admin verification.'))),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${tr('Could not submit payment')}: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> generateMyCode(String paymentId) async {
    setState(() {
      generatingAccessCode = true;
      generatedAccessCode = null;
      generatedCodePaymentId = null;
    });
    try {
      final value = await Supabase.instance.client.rpc(
        'generate_my_platform_access_code',
        params: {'p_payment_id': paymentId},
      );
      final code = value?.toString().trim() ?? '';
      if (code.isEmpty) throw Exception('Server did not return an access code.');
      if (mounted) setState(() {
        generatedAccessCode = code;
        generatedCodePaymentId = paymentId;
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${tr('Could not generate access code')}: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => generatingAccessCode = false);
    }
  }

  Future<void> reviewPayment(String paymentId, bool approve) async {
    try {
      await Supabase.instance.client.rpc(
        'approve_platform_subscription_payment',
        params: {
          'p_payment_id': paymentId,
          'p_approve': approve,
          'p_admin_note': approve ? 'Approved by Admin Mkuu' : 'Rejected by Admin Mkuu',
        },
      );
      await loadSubscription();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${tr('Review failed')}: $error')),
        );
      }
    }
  }

  Future<void> editPlatformPaymentMethod({Map<String, dynamic>? existing}) async {
    if (!isSystemAdmin) return;
    final name = TextEditingController(text: existing?['provider_name']?.toString() ?? '');
    final holder = TextEditingController(text: existing?['account_holder']?.toString() ?? '');
    final number = TextEditingController(text: existing?['account_number']?.toString() ?? '');
    final phone = TextEditingController(text: existing?['phone_number']?.toString() ?? '');
    String category = existing?['category']?.toString() ?? 'mobile_money';
    try {
      final saved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(builder: (context, setDialogState) => AlertDialog(
          title: Text(tr(existing == null ? 'Add payment method' : 'Edit payment method')),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<String>(
              value: category,
              decoration: InputDecoration(labelText: tr('Payment category')),
              items: [
                DropdownMenuItem(value: 'mobile_money', child: Text(tr('Mobile money networks'))),
                DropdownMenuItem(value: 'bank', child: Text(tr('Banks'))),
              ],
              onChanged: (v) { if (v != null) setDialogState(() => category = v); },
            ),
            const SizedBox(height: 10),
            TextField(controller: name, decoration: InputDecoration(
              labelText: tr(category == 'bank' ? 'Bank name' : 'Network name'))),
            const SizedBox(height: 10),
            TextField(controller: holder, decoration: InputDecoration(labelText: tr('Account holder name'))),
            const SizedBox(height: 10),
            TextField(controller: number, keyboardType: TextInputType.text,
              decoration: InputDecoration(labelText: tr(category == 'bank' ? 'Bank account number' : 'Payment number'))),
            if (category == 'mobile_money') ...[
              const SizedBox(height: 10),
              TextField(controller: phone, keyboardType: TextInputType.phone,
                decoration: InputDecoration(labelText: tr('Phone number (optional)'))),
            ],
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(tr('Cancel'))),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(tr('Save changes'))),
          ],
        )),
      );
      if (saved != true) return;
      if (name.text.trim().length < 2 || holder.text.trim().length < 2 || number.text.trim().length < 3) {
        throw Exception(tr('Complete all required payment details.'));
      }
      final payload = {
        'category': category,
        'provider_name': name.text.trim(),
        'account_holder': holder.text.trim(),
        'account_number': number.text.trim(),
        'phone_number': phone.text.trim().isEmpty ? null : phone.text.trim(),
        'is_active': true,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
        'updated_by': Supabase.instance.client.auth.currentUser!.id,
      };
      final db = Supabase.instance.client.from('platform_payment_methods');
      if (existing == null) {
        await db.insert(payload);
      } else {
        await db.update(payload).eq('id', existing['id']);
      }
      await loadSubscription();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${tr('Could not save payment details')}: $error')),
      );
    } finally {
      name.dispose(); holder.dispose(); number.dispose(); phone.dispose();
    }
  }

  Future<void> deletePlatformPaymentMethod(Map<String, dynamic> method) async {
    if (!isSystemAdmin) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('Delete payment method')),
        content: Text(tr('Are you sure you want to delete this payment method?')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr('Delete'))),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await Supabase.instance.client.from('platform_payment_methods')
          .delete().eq('id', method['id']);
      await loadSubscription();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${tr('Could not save payment details')}: $error')),
      );
    }
  }

  Widget _platformPaymentMethods({required bool adminView}) {
    final mobile = paymentMethods.where((m) => m['category'] == 'mobile_money').toList();
    final banks = paymentMethods.where((m) => m['category'] == 'bank').toList();
    Widget methodTile(Map<String, dynamic> method) {
      final isBank = method['category'] == 'bank';
      final label = isBank ? tr('Bank account number') : tr('Payment number');
      return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(isBank ? Icons.account_balance : Icons.phone_android),
        title: Text(method['provider_name']?.toString() ?? ''),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${tr('Account holder name')}: ${method['account_holder'] ?? ''}'),
          SelectableText('$label: ${method['account_number'] ?? ''}'),
          if ((method['phone_number'] ?? '').toString().isNotEmpty)
            SelectableText('${tr('Phone number')}: ${method['phone_number']}'),
        ]),
        trailing: adminView ? Wrap(children: [
          IconButton(onPressed: () => editPlatformPaymentMethod(existing: method),
            icon: const Icon(Icons.edit, size: 19)),
          IconButton(onPressed: () => deletePlatformPaymentMethod(method),
            icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 19)),
        ]) : IconButton(
          tooltip: tr('Copy number'),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: method['account_number'].toString()));
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(tr('Payment number copied.'))),
            );
          },
          icon: const Icon(Icons.copy, size: 19),
        ),
      );
    }
    Widget group(String title, List<Map<String, dynamic>> items) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        if (items.isEmpty) Text(tr('No payment methods added yet.'))
        else ...items.map(methodTile),
      ],
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      group(tr('Mobile money networks'), mobile),
      const SizedBox(height: 12),
      group(tr('Banks'), banks),
      if (adminView) ...[
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => editPlatformPaymentMethod(),
          icon: const Icon(Icons.add),
          label: Text(tr('Add payment method')),
        ),
      ],
    ]);
  }

  Future<void> editPlatformPlanPrices() async {
    if (!isSystemAdmin) return;
    final starter = TextEditingController(text: prices['starter']!.toString());
    final pro = TextEditingController(text: prices['pro']!.toString());
    final business = TextEditingController(text: prices['business']!.toString());
    try {
      final saved = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: Text(tr('Edit plan prices')),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(tr('New prices apply to future payment submissions only.')),
              const SizedBox(height: 12),
              TextField(
                controller: starter,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: tr('Starter monthly price (TZS)')),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: pro,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: tr('Pro monthly price (TZS)')),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: business,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: tr('Business monthly price (TZS)')),
              ),
            ]),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(tr('Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(tr('Save plan prices')),
            ),
          ],
        ),
      );
      if (saved != true) return;
      final starterValue = int.tryParse(starter.text.trim());
      final proValue = int.tryParse(pro.text.trim());
      final businessValue = int.tryParse(business.text.trim());
      const maxPrice = 100000000;
      if (starterValue == null || proValue == null || businessValue == null ||
          starterValue < 0 || proValue < 0 || businessValue < 0 ||
          starterValue > maxPrice || proValue > maxPrice || businessValue > maxPrice) {
        throw Exception('Weka bei sahihi kuanzia TZS 0 hadi TZS 100,000,000.');
      }
      final updated = await Supabase.instance.client
          .from('platform_payment_settings')
          .update({
            'starter_price_tzs': starterValue,
            'pro_price_tzs': proValue,
            'business_price_tzs': businessValue,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
            'updated_by': Supabase.instance.client.auth.currentUser!.id,
          })
          .eq('id', true)
          .select('starter_price_tzs,pro_price_tzs,business_price_tzs')
          .maybeSingle();
      if (updated == null) {
        throw Exception('Hakuna rekodi iliyosasishwa. Hakikisha ruhusa za Admin Mkuu.');
      }
      if (!mounted) return;
      setState(() {
        prices = {
          'starter': (updated['starter_price_tzs'] as num).toInt(),
          'pro': (updated['pro_price_tzs'] as num).toInt(),
          'business': (updated['business_price_tzs'] as num).toInt(),
        };
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Payment details updated successfully.'))),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${tr('Could not save payment details')}: $error')),
        );
      }
    } finally {
      starter.dispose();
      pro.dispose();
      business.dispose();
    }
  }

  Future<void> editPlatformPaymentDetails() async {
    if (!isSystemAdmin) return;
    final paybill = TextEditingController(text: paymentSettings['paybill_number']?.toString() ?? '');
    final mobile = TextEditingController(text: paymentSettings['mobile_number']?.toString() ?? '');
    final account = TextEditingController(text: paymentSettings['account_name']?.toString() ?? '');
    try {
      final saved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(tr('Edit platform payment details')),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: paybill, keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: tr('PayBill number'))),
            const SizedBox(height: 10),
            TextField(controller: mobile, keyboardType: TextInputType.phone,
              decoration: InputDecoration(labelText: tr('Mobile payment number'))),
            const SizedBox(height: 10),
            TextField(controller: account,
              decoration: InputDecoration(labelText: tr('Account name'))),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(tr('Cancel'))),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(tr('Save changes'))),
          ],
        ),
      );
      if (saved != true) return;
      final paybillValue = paybill.text.trim();
      final mobileValue = mobile.text.trim();
      final accountValue = account.text.trim();
      if (paybillValue.isEmpty && mobileValue.isEmpty) {
        throw Exception(tr('At least one payment number is required.'));
      }
      if (accountValue.isEmpty) throw Exception(tr('Enter the account holder name.'));
      await Supabase.instance.client.from('platform_payment_settings')
          .update({
            'paybill_number': paybillValue,
            'mobile_number': mobileValue,
            'account_name': accountValue,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
            'updated_by': Supabase.instance.client.auth.currentUser!.id,
          }).eq('id', true);
      final refreshed = await Supabase.instance.client.from('platform_payment_settings')
          .select('paybill_number,mobile_number,account_name').eq('id', true).single();
      if (!mounted) return;
      setState(() => paymentSettings = Map<String, dynamic>.from(refreshed));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Payment details updated successfully.'))),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${tr('Could not save payment details')}: $error')),
      );
    } finally {
      paybill.dispose();
      mobile.dispose();
      account.dispose();
    }
  }

  Widget _paymentNumberRow(String label, String value) {
    if (value.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(children: [
        Expanded(child: SelectableText('$label: $value',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
        IconButton(
          tooltip: tr('Copy number'),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: value));
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(tr('Payment number copied.'))),
            );
          },
          icon: const Icon(Icons.copy, size: 19),
        ),
      ]),
    );
  }

  String planName(String code) => switch (code) {
    'starter' => 'Starter',
    'pro' => 'Pro',
    'business' => 'Business',
    _ => code,
  };

  Widget _healthLegend(Color color, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(Icons.circle, size: 11, color: color),
      const SizedBox(width: 5),
      Text(label, style: const TextStyle(fontSize: 12)),
    ],
  );

  Widget _buildAdminSubscriptionMonitor() {
    final now = DateTime.now().toUtc();
    final rows = monitoredSubscriptions.where((row) =>
      row['plan_code'] == 'starter' || row['plan_code'] == 'pro' || row['plan_code'] == 'business'
    ).toList()
      ..sort((a, b) => (DateTime.tryParse(a['expires_at']?.toString() ?? '') ?? DateTime(2100))
          .compareTo(DateTime.tryParse(b['expires_at']?.toString() ?? '') ?? DateTime(2100)));
    int remainingDays(Map<String, dynamic> row) {
      final end = DateTime.tryParse(row['expires_at']?.toString() ?? '');
      if (end == null) return -9999;
      final difference = end.difference(now);
      if (difference.isNegative) return -((difference.inHours.abs() + 23) ~/ 24);
      return difference.inHours ~/ 24;
    }
    final expired = rows.where((row) => remainingDays(row) < 0).length;
    final expiring = rows.where((row) =>
      remainingDays(row) >= 0 && remainingDays(row) <= 7 &&
      row['status'] == 'active'
    ).length;
    final active = rows.where((row) =>
      row['status'] == 'active' && remainingDays(row) > 7
    ).length;
    return Card(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(tr('SUBSCRIPTION EXPIRY MONITOR'),
              style: const TextStyle(fontWeight: FontWeight.w900))),
            IconButton(
              tooltip: tr('Refresh'),
              onPressed: refreshAdminSubscriptionMonitor,
              icon: const Icon(Icons.refresh),
            ),
          ]),
          Text(tr('ACCOUNT HEALTH'), style: const TextStyle(fontWeight: FontWeight.w900)),
          Wrap(spacing: 12, runSpacing: 6, children: [
            _healthLegend(Colors.green, tr('Healthy / Active')),
            _healthLegend(Colors.amber, tr('Expiring soon')),
            _healthLegend(Colors.red, tr('Expired')),
          ]),
          const SizedBox(height: 8),
          Text('${tr('Active')}: $active  •  ${tr('Expiring within 7 days')}: $expiring  •  ${tr('Expired')}: $expired'),
          const SizedBox(height: 8),
          if (expiring > 0 || expired > 0)
            Text(tr('ADMIN ALERT: Some subscriptions need attention.'),
              style: const TextStyle(color: Colors.orangeAccent, fontWeight: FontWeight.w900)),
          if (rows.isEmpty) Text(tr('No subscription records found.')),
          ...rows.map((row) {
            final days = remainingDays(row);
            final isExpired = days < 0;
            final isActive = row['status'] == 'active' && !isExpired;
            final warning = isActive && days <= 7;
            final healthColor = isExpired
                ? Colors.red
                : warning ? Colors.amber : isActive ? Colors.green : Colors.grey;
            final expiry = DateTime.tryParse(row['expires_at']?.toString() ?? '')?.toLocal();
            final remaining = days < 0
                ? '${tr('Expired')}: ${days.abs()} ${tr('days ago')}'
                : '${days == 0 ? tr('Less than one day') : '$days ${tr('days left')}'}';
            return ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.circle,
                size: 17,
                color: healthColor,
              ),
              title: Text('${row['is_trial'] == true ? '${tr('Free trial')} • ' : ''}${planName(row['plan_code']?.toString() ?? '')} • ${row['organizer_id']}',
                maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text('${tr(isExpired ? 'Expired' : warning ? 'Expiring soon' : isActive ? 'Healthy / Active' : 'Inactive')} • $remaining • ${expiry?.toString().split(' ').first ?? '—'}',
                maxLines: 2, overflow: TextOverflow.ellipsis),
            );
          }),
          const SizedBox(height: 4),
          Text(tr('Only Admin Mkuu can view these subscription monitoring alerts.'),
            style: const TextStyle(fontSize: 11, color: Colors.white70)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    final expiry = subscription?['expires_at'] == null
        ? null : DateTime.tryParse(subscription!['expires_at'].toString())?.toLocal();
    final active = subscription?['status'] == 'active' &&
        expiry != null && expiry.isAfter(DateTime.now());
    final isTrial = subscription?['is_trial'] == true;
    final trialDaysRemaining = expiry == null
        ? 0
        : ((expiry.difference(DateTime.now()).inSeconds + 86399) ~/ 86400).clamp(0, 7);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(tr('PLATFORM MONTHLY SUBSCRIPTION'),
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
            IconButton(
              tooltip: tr('Refresh statistics'),
              onPressed: loading ? null : loadSubscription,
              icon: const Icon(Icons.refresh),
            ),
          ]),
          const SizedBox(height: 8),
          if (!isSystemAdmin) ...[
            Text(active && isTrial
                ? '${tr('FREE TRIAL ACTIVE')} • $trialDaysRemaining ${tr('days remaining')}'
                : active
                    ? '${tr('Active plan')}: ${planName(subscription?['plan_code']?.toString() ?? '')} • ${tr('Expires')}: ${expiry!.toString().split(' ').first}'
                    : tr('No active subscription. Submit payment for monthly verification.')),
            if (active && isTrial) ...[
              const SizedBox(height: 6),
              Text(tr('Your free 7-day trial is active. You can use organizer features without paying.')),
            ],
            if (!(active && isTrial)) ...[
            const SizedBox(height: 10),
            Card(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('PLATFORM PAYMENT DETAILS'),
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  _platformPaymentMethods(adminView: false),
                ]),
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: selectedPlan,
              decoration: InputDecoration(labelText: tr('Choose monthly plan')),
              items: prices.entries.map((entry) => DropdownMenuItem(
                value: entry.key,
                child: Text('${planName(entry.key)} — TZS ${entry.value} ${tr('per month')}'),
              )).toList(),
              onChanged: sending ? null : (value) {
                if (value != null) setState(() => selectedPlan = value);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: referenceController,
              decoration: InputDecoration(
                labelText: tr('Mobile money transaction reference'),
                helperText: tr('Pay using the platform payment details provided by the owner, then enter the transaction code.'),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: sending ? null : submitPayment,
              icon: const Icon(Icons.receipt_long),
              label: Text(sending ? tr('Submitting...') : tr('Submit payment for verification')),
            ),
            ],
            if (payments.isNotEmpty) ...[
              const Divider(height: 24),
              Text(tr('PAYMENT HISTORY'), style: const TextStyle(fontWeight: FontWeight.w800)),
              ...payments.map((payment) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${planName(payment['plan_code'].toString())} • TZS ${payment['amount_tzs']}'),
                    subtitle: Text('${payment['payer_reference']} • ${payment['status']}'),
                  ),
                  if (payment['status'] == 'approved' &&
                      payment['access_code_generated_at'] != null &&
                      payment['period_ends_at'] != null &&
                      DateTime.tryParse(payment['period_ends_at'].toString())?.isAfter(DateTime.now().toUtc()) == true)
                    FilledButton.icon(
                      onPressed: generatingAccessCode ? null : () => generateMyCode(payment['id'].toString()),
                      icon: generatingAccessCode
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.vpn_key),
                      label: Text(tr('View Generated Code')),
                    ),
                  if (generatedAccessCode != null && generatedCodePaymentId == payment['id'].toString()) ...[
                    SelectableText(generatedAccessCode!,
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, letterSpacing: 1.1)),
                    OutlinedButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: generatedAccessCode!));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(tr('Code copied.'))),
                        );
                      },
                      icon: const Icon(Icons.copy),
                      label: Text(tr('Copy code')),
                    ),
                  ],
                ],
              )),
            ],
          ],
          if (isSystemAdmin) ...[
            Text(tr('YOUR SUBSCRIPTION STATUS'),
              style: const TextStyle(fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            Text(active && isTrial
                ? '${tr('FREE TRIAL ACTIVE')} • $trialDaysRemaining ${tr('days remaining')}'
                : active
                    ? '${tr('Active plan')}: ${planName(subscription?['plan_code']?.toString() ?? '')} • ${tr('Expires')}: ${expiry!.toString().split(' ').first}'
                    : tr('No active subscription. Submit payment for monthly verification.')),
            if (active && isTrial)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(tr('Your free 7-day trial is active. You can use organizer features without paying.')),
              ),
            const SizedBox(height: 12),
            _buildAdminSubscriptionMonitor(),
            Card(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(tr('MONTHLY PLAN PRICES'),
                    style: const TextStyle(fontWeight: FontWeight.w900)),
                  const SizedBox(height: 6),
                  Text('Starter • TZS ${prices['starter']} / ${tr('per month')}'),
                  Text('Pro • TZS ${prices['pro']} / ${tr('per month')}'),
                  Text('Business • TZS ${prices['business']} / ${tr('per month')}'),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: editPlatformPlanPrices,
                    icon: const Icon(Icons.price_change_outlined),
                    label: Text(tr('Edit plan prices')),
                  ),
                ]),
              ),
            ),
            Card(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(tr('Platform payment destination'),
                    style: const TextStyle(fontWeight: FontWeight.w900)),
                  _platformPaymentMethods(adminView: true),
                ]),
              ),
            ),
            Text(tr('ADMIN MKUU • PENDING SUBSCRIPTION PAYMENTS'),
                style: const TextStyle(fontWeight: FontWeight.w900)),
            if (payments.isEmpty) Text(tr('No pending subscription payments.')),
            ...payments.map((payment) => ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('${payment['plan_code']} • TZS ${payment['amount_tzs']}'),
              subtitle: Text('User: ${payment['organizer_id']}\nRef: ${payment['payer_reference']}'),
              isThreeLine: true,
              trailing: Wrap(spacing: 2, children: [
                IconButton(
                  tooltip: tr('Approve'),
                  onPressed: () => reviewPayment(payment['id'].toString(), true),
                  icon: const Icon(Icons.check_circle, color: Colors.green),
                ),
                IconButton(
                  tooltip: tr('Reject'),
                  onPressed: () => reviewPayment(payment['id'].toString(), false),
                  icon: const Icon(Icons.cancel, color: Colors.redAccent),
                ),
              ]),
            )),
          ],
        ]),
      ),
    );
  }
}

class AccountPage extends StatefulWidget {
  const AccountPage({super.key});

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final nameController = TextEditingController();
  bool isSignUp = true;
  bool loading = false;
  bool hidePassword = true;
  bool uploadingAvatar = false;
  String? avatarUrl;
  String? _avatarLoadedForUserId;
  bool isSystemAdmin = false;
  bool loadingSystemStats = false;
  String? systemStatsError;
  int systemAdminCount = 0;
  int systemUserCount = 0;
  int systemMemberCount = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      loadAvatar();
      loadSystemStats();
    });
  }

  Future<void> loadSystemStats() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null || !supabaseReady) return;
    if (mounted) setState(() { loadingSystemStats = true; systemStatsError = null; });
    try {
      final ownProfile = await client.from('profiles')
          .select('role').eq('id', user.id).maybeSingle();
      final isAdmin = user.id == 'f6f7be77-40e0-4d56-a4cd-074516a26d53';
      if (!mounted) return;
      setState(() => isSystemAdmin = isAdmin);
      if (!isAdmin) {
        setState(() => loadingSystemStats = false);
        return;
      }
      final profileRows = await client.from('profiles').select('id,role');
      final memberRows = await client.from('group_members').select('user_id,role');
      final adminIds = <String>{};
      for (final row in profileRows) {
        if (row['role']?.toString() == 'admin') adminIds.add(row['id'].toString());
      }
      final memberIds = <String>{};
      for (final row in memberRows) {
        final memberId = row['user_id']?.toString();
        if (memberId != null && memberId.isNotEmpty) {
          memberIds.add(memberId);
          if (row['role'] == 'owner' || row['role'] == 'admin') adminIds.add(memberId);
        }
      }
      if (!mounted) return;
      setState(() {
        systemAdminCount = adminIds.length;
        systemUserCount = profileRows.where((row) => row['role'] == 'player').length;
        systemMemberCount = memberIds.length;
        loadingSystemStats = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        loadingSystemStats = false;
        systemStatsError = error.toString();
      });
    }
  }

  Future<void> loadAvatar() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      if (mounted) {
        setState(() {
          avatarUrl = null;
          _avatarLoadedForUserId = null;
        });
      }
      return;
    }
    if (_avatarLoadedForUserId == user.id && avatarUrl != null) return;
    try {
      final row = await Supabase.instance.client
          .from('profiles')
          .select('avatar_path')
          .eq('id', user.id)
          .maybeSingle();
      final path = row?['avatar_path']?.toString();
      final url = (path == null || path.isEmpty)
          ? null
          : '${Supabase.instance.client.storage.from('game-assets').getPublicUrl(path)}?v=${DateTime.now().millisecondsSinceEpoch}';
      if (!mounted || Supabase.instance.client.auth.currentUser?.id != user.id) return;
      setState(() {
        avatarUrl = url;
        _avatarLoadedForUserId = user.id;
      });
    } catch (error) {
      // Keep the account usable even if an older profile has no saved avatar.
      debugPrint('Failed to load profile avatar: $error');
    }
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    nameController.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    final email = emailController.text.trim();
    final password = passwordController.text;
    final playerName = nameController.text.trim();

    if (!supabaseReady) {
      showMessage('Muunganisho wa Supabase haujawa tayari. Tafadhali jaribu tena baadaye.');
      return;
    }
    if (!email.contains('@') || !email.contains('.')) {
      showMessage('Weka email sahihi.');
      return;
    }
    if (password.length < 6) {
      showMessage('Password iwe na angalau herufi/namba 6.');
      return;
    }
    if (isSignUp && playerName.length < 2) {
      showMessage('Weka jina la mchezaji lenye angalau herufi 2.');
      return;
    }

    setState(() => loading = true);
    try {
      final auth = Supabase.instance.client.auth;
      if (isSignUp) {
        final response = await auth.signUp(
          email: email,
          password: password,
          data: {'display_name': playerName},
        );
        if (response.session != null) {
          showMessage('Akaunti imefunguliwa na umeingia. Karibu KICK OFF AND WINS!');
          if (mounted) setState(() => isSignUp = false);
        } else {
          showMessage('Usajili umepokelewa. Fungua email yako uthibitishe akaunti, kisha ingia.');
        }
      } else {
        await auth.signInWithPassword(email: email, password: password);
        final signedInUser = auth.currentUser;
        if (signedInUser != null) {
          final security = await Supabase.instance.client.rpc('get_my_account_ban_status');
          final status = security is Map ? Map<String, dynamic>.from(security) : <String, dynamic>{};
          if (status['is_banned'] == true) {
            final reason = (status['ban_reason'] ?? tr('No reason provided')).toString();
            await auth.signOut();
            showMessage('${tr('ACCOUNT BANNED')} • ${tr('Ban reason:')} $reason ${tr('Contact management to appeal.')}');
            return;
          }
        }
        await loadAvatar();
        showMessage('Umeingia kikamilifu.');
      }
    } on AuthException catch (error) {
      showMessage(error.message);
    } catch (error) {
      showMessage('Imeshindikana kuwasiliana na server: $error');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> signInWithGoogle() async {
    if (!supabaseReady) {
      showMessage('Muunganisho wa Supabase haujawa tayari. Tafadhali jaribu tena baadaye.');
      return;
    }
    setState(() => loading = true);
    try {
      final currentUri = Uri.base;
      final isWebOrigin = currentUri.scheme == 'http' || currentUri.scheme == 'https';
      final redirect = isWebOrigin ? currentUri.origin + currentUri.path : null;
      await Supabase.instance.client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: redirect,
      );
      // On web, Supabase redirects to Google; the app resumes after OAuth callback.
    } on AuthException catch (error) {
      showMessage(error.message);
      if (mounted) setState(() => loading = false);
    } catch (error) {
      showMessage('Imeshindikana kuanza kuingia kwa Google: $error');
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> signInWithPhone() async {
    if (!supabaseReady) {
      showMessage('Muunganisho wa Supabase haujawa tayari. Tafadhali jaribu tena baadaye.');
      return;
    }
    final phoneController = TextEditingController();
    final phone = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('Sign in with phone')),
        content: TextField(
          controller: phoneController,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(
            labelText: tr('Phone number'),
            hintText: '+2557XXXXXXXX',
            helperText: tr('Include country code, for example +255'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(tr('Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, phoneController.text.trim()),
            child: Text(tr('Send code')),
          ),
        ],
      ),
    );
    phoneController.dispose();
    if (phone == null || phone.isEmpty) return;
    final normalizedPhone = phone.replaceAll(RegExp(r'[\s()-]'), '');
    if (!RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(normalizedPhone)) {
      showMessage(tr('Enter a valid phone number with country code.'));
      return;
    }

    setState(() => loading = true);
    try {
      await Supabase.instance.client.auth.signInWithOtp(
        phone: normalizedPhone,
        shouldCreateUser: true,
      );
      if (!mounted) return;
      final codeController = TextEditingController();
      final code = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: Text(tr('Verify phone number')),
          content: TextField(
            controller: codeController,
            keyboardType: TextInputType.number,
            maxLength: 8,
            decoration: InputDecoration(labelText: tr('SMS verification code')),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(tr('Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, codeController.text.trim()),
              child: Text(tr('Verify and sign in')),
            ),
          ],
        ),
      );
      codeController.dispose();
      if (code == null || code.isEmpty) return;
      await Supabase.instance.client.auth.verifyOTP(
        phone: normalizedPhone,
        token: code,
        type: OtpType.sms,
      );
      final auth = Supabase.instance.client.auth;
      final signedInUser = auth.currentUser;
      if (signedInUser != null) {
        final security = await Supabase.instance.client.rpc('get_my_account_ban_status');
        final status = security is Map
            ? Map<String, dynamic>.from(security)
            : <String, dynamic>{};
        if (status['is_banned'] == true) {
          final reason = (status['ban_reason'] ?? tr('No reason provided')).toString();
          await auth.signOut();
          showMessage('${tr('ACCOUNT BANNED')} • ${tr('Ban reason:')} $reason ${tr('Contact management to appeal.')}');
          return;
        }
      }
      await loadAvatar();
      if (mounted) showMessage(tr('Phone number verified. You are signed in.'));
    } on AuthException catch (error) {
      showMessage(error.message);
    } catch (error) {
      showMessage('Imeshindikana kuingia kwa namba ya simu: $error');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> sendPasswordReset() async {
    final email = emailController.text.trim();
    if (!email.contains('@') || !email.contains('.')) {
      showMessage('Weka email yako kwanza ili tutume link ya kubadilisha password.');
      return;
    }
    setState(() => loading = true);
    try {
      // Uri.origin is only valid for http/https. When the app is opened
      // from a local file (file:///), omit redirectTo and let Supabase use
      // its configured Site URL instead of throwing before sending the email.
      final currentUri = Uri.base;
      final isWebOrigin = currentUri.scheme == 'http' || currentUri.scheme == 'https';
      await Supabase.instance.client.auth.resetPasswordForEmail(
        email,
        // Use the clean, allow-listed app URL. Supabase appends its
        // one-time PKCE code; an extra custom query can make an exact
        // Redirect URL entry fail and fall back to the Site URL.
        redirectTo: isWebOrigin ? currentUri.origin + currentUri.path : null,
      );
      showMessage('Ombi limetumwa. Angalia Inbox na Spam kwenye email yako.');
    } on AuthException catch (error) {
      showMessage(error.message);
    } catch (error) {
      showMessage('Imeshindikana kutuma link: $error');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> showPasswordUpdateDialog() async {
    final controller = TextEditingController();
    String? errorText;
    await showPassThroughDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, updateDialog) => AlertDialog(
          title: const Text('Weka password mpya'),
          content: TextField(
            controller: controller,
            obscureText: true,
            decoration: InputDecoration(
              labelText: tr('Password mpya'),
              helperText: 'Tumia angalau herufi/namba 6.',
              errorText: errorText,
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () async {
                if (controller.text.length < 6) {
                  updateDialog(() => errorText = 'Password iwe na angalau 6.');
                  return;
                }
                try {
                  await Supabase.instance.client.auth.updateUser(
                    UserAttributes(password: controller.text),
                  );
                  if (dialogContext.mounted) Navigator.of(dialogContext).pop();
                  showMessage('Password imebadilishwa kikamilifu. Sasa unaweza kuingia.');
                } on AuthException catch (error) {
                  updateDialog(() => errorText = error.message);
                } catch (error) {
                  updateDialog(() => errorText = 'Imeshindikana: $error');
                }
              },
              child: const Text('Hifadhi password'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
  }

  Future<void> uploadAvatar() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1200,
      );
      if (picked == null) return;
      setState(() => uploadingAvatar = true);
      final extension = picked.path.split('.').last.toLowerCase();
      final mimeType = switch (extension) {
        'png' => 'image/png',
        'webp' => 'image/webp',
        _ => 'image/jpeg',
      };
      final safeExtension = ['png', 'webp'].contains(extension) ? extension : 'jpg';
      final path = '${user.id}/avatar.$safeExtension';
      await Supabase.instance.client.storage.from('game-assets').uploadBinary(
        path,
        await picked.readAsBytes(),
        fileOptions: FileOptions(
          upsert: true,
          contentType: mimeType,
          cacheControl: '3600',
        ),
      );
      // Persist the Storage object path in the signed-in user's profile.
      // Upsert creates the profile row when it does not exist. A plain
      // update can silently affect zero rows, leaving the image unlinked.
      final savedProfile = await Supabase.instance.client
          .from('profiles')
          .upsert({
            'id': user.id,
            'avatar_path': path,
          }, onConflict: 'id')
          .select('id, avatar_path')
          .single();
      if (savedProfile['avatar_path']?.toString() != path) {
        throw Exception('Picha imepakiwa lakini haikuunganishwa na profile. Jaribu tena.');
      }
      final url = '${Supabase.instance.client.storage.from('game-assets').getPublicUrl(path)}?v=${DateTime.now().millisecondsSinceEpoch}';
      if (mounted) {
        setState(() {
          avatarUrl = url;
          _avatarLoadedForUserId = user.id;
        });
      }
      showMessage('Picha imehifadhiwa kwenye cloud na profile yako.');
    } on StorageException catch (error) {
      showMessage('Storage: ${error.message}');
    } catch (error) {
      showMessage('Imeshindikana kupakia picha: $error');
    } finally {
      if (mounted) setState(() => uploadingAvatar = false);
    }
  }

  void showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: CopyableMessage(message)));
  }

  Widget _systemCountTile(IconData icon, String label, int count, Color color) {
    return SizedBox(
      width: 102,
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          child: Column(children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 6),
            Text('$count', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
            Text(label, textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = supabaseReady ? Supabase.instance.client.auth.currentUser : null;
    return Scaffold(
      appBar: AppBar(title: const Text('Akaunti')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          if (user != null) ...[
            Center(
              child: CircleAvatar(
                radius: 42,
                backgroundColor: const Color(0xFF16A34A),
                backgroundImage: avatarUrl == null ? null : NetworkImage(avatarUrl!),
                child: avatarUrl == null
                    ? const Icon(Icons.person, size: 44, color: Colors.white)
                    : null,
              ),
            ),
            const SizedBox(height: 12),
            Center(child: Text(user.email ?? 'Mchezaji')),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: uploadingAvatar ? null : uploadAvatar,
              icon: uploadingAvatar
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.cloud_upload_outlined),
              label: Text(uploadingAvatar ? 'Inapakia picha...' : 'Pakia picha ya profile'),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const GroupsPage()),
              ),
              icon: const Icon(Icons.groups_2),
              label: const Text('Groups zangu / Create Group'),
            ),
            const SizedBox(height: 16),
            const PlatformSubscriptionPanel(),
            if (isSystemAdmin) ...[
              const SizedBox(height: 18),
              const AccountSecurityAdminPanel(),
              const SizedBox(height: 18),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [
                        Expanded(child: Text(tr('SYSTEM USER STATISTICS'),
                          style: TextStyle(fontWeight: FontWeight.w900))),
                        IconButton(
                          tooltip: tr('Refresh statistics'),
                          onPressed: loadingSystemStats ? null : loadSystemStats,
                          icon: const Icon(Icons.refresh),
                        ),
                      ]),
                      if (loadingSystemStats)
                        const Padding(
                          padding: EdgeInsets.all(12),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (systemStatsError != null)
                        Text('${tr('Could not load statistics')}: $systemStatsError')
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _systemCountTile(Icons.admin_panel_settings, tr('Admins'), systemAdminCount, const Color(0xFFF97316)),
                            _systemCountTile(Icons.people_alt, tr('Users'), systemUserCount, const Color(0xFF38BDF8)),
                            _systemCountTile(Icons.groups_2, tr('Members'), systemMemberCount, const Color(0xFF4ADE80)),
                          ],
                        ),
                      const SizedBox(height: 6),
                      Text(tr('Admins include system and group admins; Users are player accounts; Members are unique users in groups.'),
                        style: TextStyle(fontSize: 11, color: Colors.white70)),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            FilledButton(
              onPressed: () async {
                await Supabase.instance.client.auth.signOut();
                if (mounted) {
                  setState(() {
                    avatarUrl = null;
                    _avatarLoadedForUserId = null;
                  });
                }
              },
              child: const Text('Toka kwenye akaunti'),
            ),
          ] else ...[
            Text(isSignUp ? 'Fungua akaunti' : 'Ingia kwenye akaunti',
              style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            const Text('Akaunti moja kwa mashindano, timu na Match Rooms.'),
            const SizedBox(height: 20),
            if (isSignUp) ...[
              TextField(controller: nameController, decoration: InputDecoration(labelText: tr('Jina la mchezaji'))),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(labelText: tr('Email')),
            ),
            const SizedBox(height: 12),
            const SizedBox(height: 12),
            TextField(
              controller: passwordController,
              obscureText: hidePassword,
              decoration: InputDecoration(
                labelText: tr('Password'),
                suffixIcon: IconButton(
                  onPressed: () => setState(() => hidePassword = !hidePassword),
                  icon: Icon(hidePassword ? Icons.visibility : Icons.visibility_off),
                ),
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: loading ? null : submit,
              child: Text(loading ? 'Subiri...' : (isSignUp ? 'Jisajili' : 'Ingia')),
            ),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: loading ? null : signInWithGoogle,
              icon: const Icon(Icons.g_mobiledata, size: 28),
              label: Text(loading ? tr('Please wait...') : tr('Continue with Google')),
            ),
            if (!isSignUp) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: loading ? null : signInWithPhone,
                icon: const Icon(Icons.phone_android),
                label: Text(loading ? tr('Please wait...') : tr('Continue with phone number')),
              ),
            ],
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => setState(() => isSignUp = !isSignUp),
              child: Text(isSignUp ? 'Tayari una akaunti? Ingia' : 'Huna akaunti? Jisajili'),
            ),
            if (!isSignUp)
              TextButton(
                onPressed: loading ? null : sendPasswordReset,
                child: const Text('Umesahau password? / Forgot Password'),
              ),
            if (!supabaseReady)
              const Text('Muunganisho wa Supabase utawashwa baada ya kuweka Publishable Key salama wakati wa build.',
                style: TextStyle(color: Color(0xFFFDE68A), fontSize: 12)),
          ],
        ],
      ),
    );
  }
}
