import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

const String supabaseUrl = 'https://mljecunjrfgicasyhwac.supabase.co';
const String supabasePublishableKey = String.fromEnvironment(
  'SUPABASE_PUBLISHABLE_KEY',
  defaultValue: 'sb_publishable_wEsKbJU1SvggtGJGPNeVew_uNquBwOI',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (supabasePublishableKey.isNotEmpty) {
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabasePublishableKey,
    );
  }

  Supabase.instance.client.auth.onAuthStateChange.listen((data) {
    if (data.event == AuthChangeEvent.passwordRecovery) {
      _pendingPasswordRecovery = true;
      _openPasswordRecoveryDialog();
    }
  }, onError: (error, stackTrace) {
    _showGlobalAuthMessage('Tatizo la uthibitisho wa akaunti: $error');
  });

  runApp(const KickOffWinsApp());
}

bool get supabaseReady => supabasePublishableKey.isNotEmpty;
/// App-wide language preference. Swahili is the default; English can be selected
/// from the language menu in the main app bar.
final ValueNotifier<String> appLanguage = ValueNotifier<String>('sw');

const Map<String, Map<String, String>> _appTranslations = {
  'sw': {
    'account': 'Akaunti',
    'home': 'Nyumbani',
    'tournaments': 'Mashindano',
    'match_rooms': 'Match Rooms',
    'language': 'Lugha',
    'swahili': 'Kiswahili',
    'english': 'English',
    'choose_language': 'Chagua lugha',
    'play_compete_win': 'CHEZA. SHINDANA. SHINDA.',
    'your_tournaments': 'Mashindano yako,\nushindi wako!',
    'join_players': 'Jiunge na wachezaji, tengeneza timu na fuatilia matokeo sehemu moja.',
    'choose_game': 'CHAGUA MCHEZO',
    'main_features': 'VIPENGELE VIKUU',
    'solo_duo_squad': 'Solo, Duo na Squad',
    'play_alone_team': 'Cheza mwenyewe au kwa timu.',
    'match_rooms_invite': 'Match Rooms na Invite Codes',
    'join_with_code': 'Jiunge kwenye chumba kwa kutumia code.',
    'live_chat_voice': 'Live Chat na Voice Rooms',
    'communicate_players': 'Wasiliana na washiriki wa chumba chako.',
    'results_rankings': 'Matokeo na Rankings',
    'track_progress': 'Fuatilia nafasi na maendeleo ya mashindano.',
    'supabase_ready': 'Supabase imeanzishwa',
    'supabase_waiting': 'Supabase: inasubiri Publishable Key',
  },
  'en': {
    'account': 'Account',
    'home': 'Home',
    'tournaments': 'Tournaments',
    'match_rooms': 'Match Rooms',
    'language': 'Language',
    'swahili': 'Swahili',
    'english': 'English',
    'choose_language': 'Choose language',
    'play_compete_win': 'PLAY. COMPETE. WIN.',
    'your_tournaments': 'Your tournaments,\nyour victory!',
    'join_players': 'Join players, create teams and track results in one place.',
    'choose_game': 'CHOOSE A GAME',
    'main_features': 'KEY FEATURES',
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
  },
  'fr': {
    'account': 'Compte', 'home': 'Accueil', 'tournaments': 'Tournois',
    'match_rooms': 'Salons de match', 'language': 'Langue',
    'swahili': 'Swahili', 'english': 'Anglais', 'choose_language': 'Choisir la langue',
    'play_compete_win': 'JOUER. CONCOURIR. GAGNER.',
    'your_tournaments': 'Vos tournois,\nvotre victoire !',
    'join_players': 'Rejoignez des joueurs, créez des équipes et suivez les résultats au même endroit.',
    'choose_game': 'CHOISIR UN JEU', 'main_features': 'FONCTIONNALITÉS PRINCIPALES',
    'solo_duo_squad': 'Solo, Duo et Escouade', 'play_alone_team': 'Jouez seul ou en équipe.',
    'match_rooms_invite': 'Salons de match et codes d’invitation',
    'join_with_code': 'Rejoignez un salon avec un code.',
    'live_chat_voice': 'Chat en direct et salons vocaux',
    'communicate_players': 'Communiquez avec les joueurs de votre salon.',
    'results_rankings': 'Résultats et classements',
    'track_progress': 'Suivez le classement et la progression du tournoi.',
    'supabase_ready': 'Supabase connecté',
    'supabase_waiting': 'Supabase : clé publique en attente',
  },
  'ar': {
    'account': 'الحساب', 'home': 'الرئيسية', 'tournaments': 'البطولات',
    'match_rooms': 'غرف المباريات', 'language': 'اللغة',
    'swahili': 'السواحيلية', 'english': 'الإنجليزية', 'choose_language': 'اختر اللغة',
    'play_compete_win': 'العب. نافس. اربح.',
    'your_tournaments': 'بطولاتك،\nانتصارك!',
    'join_players': 'انضم إلى اللاعبين وأنشئ الفرق وتابع النتائج في مكان واحد.',
    'choose_game': 'اختر لعبة', 'main_features': 'الميزات الرئيسية',
    'solo_duo_squad': 'فردي وثنائي وفريق', 'play_alone_team': 'العب بمفردك أو ضمن فريق.',
    'match_rooms_invite': 'غرف المباريات ورموز الدعوة',
    'join_with_code': 'انضم إلى الغرفة باستخدام رمز الدعوة.',
    'live_chat_voice': 'دردشة مباشرة وغرف صوتية',
    'communicate_players': 'تواصل مع لاعبي غرفتك.',
    'results_rankings': 'النتائج والترتيب',
    'track_progress': 'تابع ترتيب البطولة والتقدم.',
    'supabase_ready': 'Supabase متصل',
    'supabase_waiting': 'Supabase: بانتظار المفتاح العام',
  },
  'ha': {
    'account': 'Asusu', 'home': 'Gida', 'tournaments': 'Gasa-gasa',
    'match_rooms': 'Dakunan wasa', 'language': 'Harshe',
    'swahili': 'Swahili', 'english': 'Turanci', 'choose_language': 'Zaɓi harshe',
    'play_compete_win': 'KA YI WASA. KA YI GASA. KA CI NASARA.',
    'your_tournaments': 'Gasar ka,\nasarar ka!',
    'join_players': 'Shiga tare da ’yan wasa, ƙirƙiri ƙungiyoyi kuma bibiyi sakamako a wuri guda.',
    'choose_game': 'ZAƁI WASA', 'main_features': 'MUHIMMAN ABUBUWA',
    'solo_duo_squad': 'Kai kaɗai, biyu ko ƙungiya', 'play_alone_team': 'Yi wasa kai kaɗai ko cikin ƙungiya.',
    'match_rooms_invite': 'Dakunan wasa da lambobin gayyata',
    'join_with_code': 'Shiga ɗaki ta amfani da lambar gayyata.',
    'live_chat_voice': 'Hirar kai tsaye da ɗakunan murya',
    'communicate_players': 'Yi magana da ’yan wasan ɗakinka.',
    'results_rankings': 'Sakamako da matsayi',
    'track_progress': 'Bibiyi matsayi da ci gaban gasar.',
    'supabase_ready': 'An haɗa Supabase',
    'supabase_waiting': 'Supabase: ana jiran maɓallin jama’a',
  },
  'zh': {
    'account': '账户', 'home': '首页', 'tournaments': '锦标赛',
    'match_rooms': '比赛房间', 'language': '语言',
    'swahili': '斯瓦希里语', 'english': '英语', 'choose_language': '选择语言',
    'play_compete_win': '开始游戏。参与竞技。赢得胜利。',
    'your_tournaments': '你的锦标赛，\n你的胜利！',
    'join_players': '与玩家一起加入、创建队伍并在一个地方查看比赛结果。',
    'choose_game': '选择游戏', 'main_features': '主要功能',
    'solo_duo_squad': '单人、双人和小队', 'play_alone_team': '单人或组队比赛。',
    'match_rooms_invite': '比赛房间和邀请码',
    'join_with_code': '使用邀请码加入房间。',
    'live_chat_voice': '实时聊天和语音房间',
    'communicate_players': '与房间内的玩家交流。',
    'results_rankings': '结果和排名',
    'track_progress': '查看锦标赛排名和进度。',
    'supabase_ready': 'Supabase 已连接',
    'supabase_waiting': 'Supabase：等待公共密钥',
  },
  'pt': {
    'account': 'Conta', 'home': 'Início', 'tournaments': 'Torneios',
    'match_rooms': 'Salas de partida', 'language': 'Idioma',
    'swahili': 'Suaíli', 'english': 'Inglês', 'choose_language': 'Escolher idioma',
    'play_compete_win': 'JOGUE. COMPITA. VENÇA.',
    'your_tournaments': 'Seus torneios,\nsua vitória!',
    'join_players': 'Junte-se aos jogadores, crie equipes e acompanhe resultados em um só lugar.',
    'choose_game': 'ESCOLHA UM JOGO', 'main_features': 'RECURSOS PRINCIPAIS',
    'solo_duo_squad': 'Solo, Duo e Equipe', 'play_alone_team': 'Jogue sozinho ou em equipe.',
    'match_rooms_invite': 'Salas de partida e códigos de convite',
    'join_with_code': 'Entre em uma sala usando um código.',
    'live_chat_voice': 'Chat ao vivo e salas de voz',
    'communicate_players': 'Comunique-se com os jogadores da sua sala.',
    'results_rankings': 'Resultados e classificações',
    'track_progress': 'Acompanhe a classificação e o progresso do torneio.',
    'supabase_ready': 'Supabase conectado',
    'supabase_waiting': 'Supabase: aguardando chave pública',
  },

  'es': {
    'account':'Cuenta','home':'Inicio','tournaments':'Torneos','match_rooms':'Salas de partida','language':'Idioma','swahili':'Suajili','english':'Inglés','choose_language':'Elegir idioma','play_compete_win':'JUEGA. COMPITE. GANA.','your_tournaments':'Tus torneos,\n¡tu victoria!','join_players':'Únete a jugadores, crea equipos y sigue los resultados en un solo lugar.','choose_game':'ELIGE UN JUEGO','main_features':'FUNCIONES PRINCIPALES','solo_duo_squad':'Solo, Dúo y Escuadrón','play_alone_team':'Juega solo o en equipo.','match_rooms_invite':'Salas de partida y códigos de invitación','join_with_code':'Únete a una sala con un código.','live_chat_voice':'Chat en vivo y salas de voz','communicate_players':'Comunícate con los jugadores de tu sala.','results_rankings':'Resultados y clasificaciones','track_progress':'Sigue la clasificación y el progreso del torneo.','supabase_ready':'Supabase conectado','supabase_waiting':'Supabase: esperando la clave pública',
  },
  'de': {
    'account':'Konto','home':'Startseite','tournaments':'Turniere','match_rooms':'Spielräume','language':'Sprache','swahili':'Suaheli','english':'Englisch','choose_language':'Sprache auswählen','play_compete_win':'SPIELEN. MESSEN. GEWINNEN.','your_tournaments':'Deine Turniere,\ndein Sieg!','join_players':'Tritt Spielern bei, bilde Teams und verfolge Ergebnisse an einem Ort.','choose_game':'SPIEL AUSWÄHLEN','main_features':'HAUPTFUNKTIONEN','solo_duo_squad':'Solo, Duo und Squad','play_alone_team':'Spiele allein oder im Team.','match_rooms_invite':'Spielräume und Einladungscodes','join_with_code':'Mit einem Einladungscode einem Raum beitreten.','live_chat_voice':'Live-Chat und Sprachräume','communicate_players':'Kommuniziere mit Spielern in deinem Raum.','results_rankings':'Ergebnisse und Ranglisten','track_progress':'Verfolge Turnierstände und Fortschritt.','supabase_ready':'Supabase verbunden','supabase_waiting':'Supabase: öffentlicher Schlüssel wird erwartet',
  },
  'ru': {
    'account':'Аккаунт','home':'Главная','tournaments':'Турниры','match_rooms':'Игровые комнаты','language':'Язык','swahili':'Суахили','english':'Английский','choose_language':'Выберите язык','play_compete_win':'ИГРАЙ. СОРЕВНУЙСЯ. ПОБЕЖДАЙ.','your_tournaments':'Твои турниры,\nтвои победы!','join_players':'Присоединяйся к игрокам, создавай команды и следи за результатами в одном месте.','choose_game':'ВЫБЕРИТЕ ИГРУ','main_features':'ОСНОВНЫЕ ФУНКЦИИ','solo_duo_squad':'Соло, дуо и отряд','play_alone_team':'Играй один или в команде.','match_rooms_invite':'Игровые комнаты и коды приглашения','join_with_code':'Войди в комнату по коду приглашения.','live_chat_voice':'Живой чат и голосовые комнаты','communicate_players':'Общайся с игроками в своей комнате.','results_rankings':'Результаты и рейтинги','track_progress':'Следи за турнирной таблицей и прогрессом.','supabase_ready':'Supabase подключён','supabase_waiting':'Supabase: ожидание публичного ключа',
  },
  'hi': {
    'account':'खाता','home':'होम','tournaments':'टूर्नामेंट','match_rooms':'मैच रूम','language':'भाषा','swahili':'स्वाहिली','english':'अंग्रेज़ी','choose_language':'भाषा चुनें','play_compete_win':'खेलें। मुकाबला करें। जीतें।','your_tournaments':'आपके टूर्नामेंट,\nआपकी जीत!','join_players':'खिलाड़ियों से जुड़ें, टीमें बनाएँ और एक ही जगह परिणाम देखें।','choose_game':'गेम चुनें','main_features':'मुख्य सुविधाएँ','solo_duo_squad':'सोलो, डुओ और स्क्वाड','play_alone_team':'अकेले या टीम में खेलें।','match_rooms_invite':'मैच रूम और आमंत्रण कोड','join_with_code':'कोड का उपयोग करके कमरे में शामिल हों।','live_chat_voice':'लाइव चैट और वॉइस रूम','communicate_players':'अपने कमरे के खिलाड़ियों से बात करें।','results_rankings':'परिणाम और रैंकिंग','track_progress':'टूर्नामेंट की स्थिति और प्रगति देखें।','supabase_ready':'Supabase जुड़ा हुआ है','supabase_waiting':'Supabase: सार्वजनिक कुंजी की प्रतीक्षा',
  },
  'ja': {
    'account':'アカウント','home':'ホーム','tournaments':'トーナメント','match_rooms':'マッチルーム','language':'言語','swahili':'スワヒリ語','english':'英語','choose_language':'言語を選択','play_compete_win':'プレイ。競争。勝利。','your_tournaments':'あなたの大会、\nあなたの勝利！','join_players':'プレイヤーと参加し、チームを作り、結果を一か所で確認できます。','choose_game':'ゲームを選択','main_features':'主な機能','solo_duo_squad':'ソロ、デュオ、スクワッド','play_alone_team':'一人またはチームでプレイ。','match_rooms_invite':'マッチルームと招待コード','join_with_code':'招待コードでルームに参加。','live_chat_voice':'ライブチャットとボイスルーム','communicate_players':'ルームのプレイヤーと交流できます。','results_rankings':'結果とランキング','track_progress':'大会の順位と進行状況を確認。','supabase_ready':'Supabaseに接続しました','supabase_waiting':'Supabase：公開キーを待っています',
  },
  'ko': {
    'account':'계정','home':'홈','tournaments':'토너먼트','match_rooms':'매치 룸','language':'언어','swahili':'스와힐리어','english':'영어','choose_language':'언어 선택','play_compete_win':'플레이. 경쟁. 승리.','your_tournaments':'나의 토너먼트,\n나의 승리!','join_players':'플레이어와 함께하고 팀을 만들며 결과를 한곳에서 확인하세요.','choose_game':'게임 선택','main_features':'주요 기능','solo_duo_squad':'솔로, 듀오, 스쿼드','play_alone_team':'혼자 또는 팀으로 플레이하세요.','match_rooms_invite':'매치 룸 및 초대 코드','join_with_code':'초대 코드로 방에 참여하세요.','live_chat_voice':'실시간 채팅 및 음성 룸','communicate_players':'방에 있는 플레이어와 소통하세요.','results_rankings':'결과 및 순위','track_progress':'토너먼트 순위와 진행 상황을 확인하세요.','supabase_ready':'Supabase 연결됨','supabase_waiting':'Supabase: 공개 키 대기 중',
  },
  'tr': {
    'account':'Hesap','home':'Ana Sayfa','tournaments':'Turnuvalar','match_rooms':'Maç Odaları','language':'Dil','swahili':'Svahili','english':'İngilizce','choose_language':'Dil seçin','play_compete_win':'OYNA. YARIŞ. KAZAN.','your_tournaments':'Turnuvaların,\nzaferin!','join_players':'Oyunculara katıl, takımlar kur ve sonuçları tek bir yerden takip et.','choose_game':'OYUN SEÇ','main_features':'TEMEL ÖZELLİKLER','solo_duo_squad':'Solo, Duo ve Takım','play_alone_team':'Tek başına veya takım olarak oyna.','match_rooms_invite':'Maç Odaları ve Davet Kodları','join_with_code':'Davet koduyla odaya katıl.','live_chat_voice':'Canlı Sohbet ve Sesli Odalar','communicate_players':'Odanızdaki oyuncularla iletişim kurun.','results_rankings':'Sonuçlar ve Sıralamalar','track_progress':'Turnuva sıralamasını ve ilerlemeyi takip et.','supabase_ready':'Supabase bağlandı','supabase_waiting':'Supabase: herkese açık anahtar bekleniyor',
  },
  'id': {
    'account':'Akun','home':'Beranda','tournaments':'Turnamen','match_rooms':'Ruang Pertandingan','language':'Bahasa','swahili':'Swahili','english':'Inggris','choose_language':'Pilih bahasa','play_compete_win':'BERMAIN. BERTANDING. MENANG.','your_tournaments':'Turnamenmu,\nkemenanganmu!','join_players':'Bergabung dengan pemain, buat tim, dan pantau hasil di satu tempat.','choose_game':'PILIH GAME','main_features':'FITUR UTAMA','solo_duo_squad':'Solo, Duo, dan Squad','play_alone_team':'Bermain sendiri atau dalam tim.','match_rooms_invite':'Ruang pertandingan dan kode undangan','join_with_code':'Gabung ke ruangan menggunakan kode.','live_chat_voice':'Obrolan langsung dan ruang suara','communicate_players':'Berkomunikasi dengan pemain di ruanganmu.','results_rankings':'Hasil dan Peringkat','track_progress':'Pantau peringkat dan kemajuan turnamen.','supabase_ready':'Supabase terhubung','supabase_waiting':'Supabase: menunggu kunci publik',
  },
};


// Screen-wide UI translations. Keys are the original Swahili labels so existing
// screens can be localized without changing their business logic.
const Map<String, Map<String, String>> _screenTranslations = {
  'en': {
    "Weka password mpya": "Enter new password",
    "Hifadhi password": "Save password",
    "Ujumbe umenakiliwa.": "Message copied.",
    "NAKILI": "COPY",
    "LUGHA": "LANGUAGE",
    "Mashindano yako,\nushindi wako!": "Your tournaments,\nyour victory!",
    "Futa mashindano?": "Delete tournament?",
    "Ghairi": "Cancel",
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
    "Nafasi ya mshindi": "Winner position", "Sarafu": "Currency", "Nafasi": "Place", "Kiasi": "Amount", "Hali": "Status", "Vitendo": "Actions", "Mshindi": "Winner", "Imetolewa": "Delivered", "Imekabidhiwa": "Awarded", "Inasubiri": "Pending", "Bado hakuna zawadi zilizowekwa.": "No prizes have been added yet.", "Imeshindikana kupakia zawadi": "Could not load prizes",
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
    "Maelezo (si lazima)": "Description (optional)",
    "Group Invite Code": "Group Invite Code",
    "Jina la mchezaji": "Player name",
    "Email": "Email",
    "Password": "Password",
  },
  'fr': {
    "Weka password mpya": "Saisissez un nouveau mot de passe",
    "Hifadhi password": "Enregistrer le mot de passe",
    "Ujumbe umenakiliwa.": "Message copié.",
    "NAKILI": "COPIER",
    "LUGHA": "LANGUE",
    "Mashindano yako,\nushindi wako!": "Vos tournois,\nvotre victoire !",
    "Futa mashindano?": "Supprimer le tournoi ?",
    "Ghairi": "Annuler",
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
    "Nafasi ya mshindi": "Place du gagnant", "Sarafu": "Devise", "Nafasi": "Place", "Kiasi": "Montant", "Hali": "Statut", "Vitendo": "Actions", "Mshindi": "Gagnant", "Imetolewa": "Livré", "Imekabidhiwa": "Attribué", "Inasubiri": "En attente", "Bado hakuna zawadi zilizowekwa.": "Aucun prix n’a encore été ajouté.", "Imeshindikana kupakia zawadi": "Impossible de charger les prix",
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
    "Maelezo (si lazima)": "Description (facultatif)",
    "Group Invite Code": "Code d’invitation du groupe",
    "Jina la mchezaji": "Nom du joueur",
    "Email": "E-mail",
    "Password": "Mot de passe",
  },
  'ar': {
    "Weka password mpya": "أدخل كلمة مرور جديدة",
    "Hifadhi password": "احفظ كلمة المرور",
    "Ujumbe umenakiliwa.": "تم نسخ الرسالة.",
    "NAKILI": "نسخ",
    "LUGHA": "اللغة",
    "Mashindano yako,\nushindi wako!": "بطولاتك،\nانتصارك!",
    "Futa mashindano?": "حذف البطولة؟",
    "Ghairi": "إلغاء",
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
    "Nafasi ya mshindi": "مركز الفائز", "Sarafu": "العملة", "Nafasi": "المركز", "Kiasi": "المبلغ", "Hali": "الحالة", "Vitendo": "الإجراءات", "Mshindi": "الفائز", "Imetolewa": "تم التسليم", "Imekabidhiwa": "تم منحه", "Inasubiri": "قيد الانتظار", "Bado hakuna zawadi zilizowekwa.": "لم تتم إضافة جوائز بعد.", "Imeshindikana kupakia zawadi": "تعذر تحميل الجوائز",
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
    "Maelezo (si lazima)": "الوصف (اختياري)",
    "Group Invite Code": "رمز دعوة المجموعة",
    "Jina la mchezaji": "اسم اللاعب",
    "Email": "البريد الإلكتروني",
    "Password": "كلمة المرور",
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
  'sw': {},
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

String tr(String key) =>
    _completeUiTranslations[appLanguage.value]?[key] ??
    _appTranslations[appLanguage.value]?[key] ??
    _screenTranslations[appLanguage.value]?[key] ??
    _extraScreenTranslations[appLanguage.value]?[key] ??
    _actionTranslations[appLanguage.value]?[key] ??
    _appTranslations['sw']?[key] ??
    key;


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
bool _pendingPasswordRecovery = false;
bool _recoveryDialogOpen = false;
bool _recoveryDialogScheduled = false;

void _showGlobalAuthMessage(String message) {
  final context = appNavigatorKey.currentContext;
  if (context == null) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: CopyableMessage(message)));
}

void _openPasswordRecoveryDialog() {
  if (_recoveryDialogScheduled || _recoveryDialogOpen || !_pendingPasswordRecovery) return;
  _recoveryDialogScheduled = true;
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    _recoveryDialogScheduled = false;
    final context = appNavigatorKey.currentContext;
    if (context == null || !_pendingPasswordRecovery || _recoveryDialogOpen) return;
    _pendingPasswordRecovery = false;
    _recoveryDialogOpen = true;
    final controller = TextEditingController();
    String? errorText;
    try {
      await showPassThroughDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, updateDialog) => AlertDialog(
            title: Text(tr("Weka password mpya")),
            content: TextField(
              controller: controller,
              obscureText: true,
              decoration: InputDecoration(
                labelText: tr("Password mpya"),
                helperText: tr('Tumia angalau herufi/namba 6.'),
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
                    _showGlobalAuthMessage('Password imebadilishwa kikamilifu. Sasa unaweza kuingia.');
                  } on AuthException catch (error) {
                    updateDialog(() => errorText = error.message);
                  } catch (error) {
                    updateDialog(() => errorText = 'Imeshindikana: $error');
                  }
                },
                child: Text(tr("Hifadhi password")),
              ),
            ],
          ),
        ),
      );
    } finally {
      controller.dispose();
      _recoveryDialogOpen = false;
    }
  });
}

class CopyableMessage extends StatelessWidget {
  const CopyableMessage(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: SelectableText(
            message,
            style: const TextStyle(color: Colors.white),
          ),
        ),
        TextButton.icon(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: message));
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(tr("Ujumbe umenakiliwa."))),
            );
          },
          icon: const Icon(Icons.copy, size: 17),
          label: Text(tr("NAKILI")),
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

class KickOffWinsApp extends StatelessWidget {
  const KickOffWinsApp({super.key});

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF16A34A);
    return ValueListenableBuilder<String>(
      valueListenable: appLanguage,
      builder: (context, language, _) => MaterialApp(
      navigatorKey: appNavigatorKey,
      builder: (context, child) {
        if (_pendingPasswordRecovery) _openPasswordRecoveryDialog();
        // Allow users to select and copy text throughout the app.
        // TextField keeps Flutter's native cut/copy/paste controls enabled.
        return Directionality(
          textDirection: language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          child: SelectionArea(
          // Show an explicit "Select all" action in the text-selection menu,
          // including on mobile browsers where the default menu can omit it.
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
          child: child ?? const SizedBox.shrink(),
          ),
        );
      },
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
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF16A34A).withValues(alpha: .18),
                border: Border.all(color: const Color(0xFF16A34A)),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.language, size: 18, color: Color(0xFF86EFAC)),
                  SizedBox(width: 6),
                  Text(tr("LUGHA"), style: TextStyle(
                    color: Color(0xFF86EFAC), fontWeight: FontWeight.w900,
                    fontSize: 12,
                  )),
                ],
              ),
            ),
            onSelected: (value) => appLanguage.value = value,
            itemBuilder: (context) => [
              PopupMenuItem(value: 'sw', child: Row(children: [
                const Text('🇹🇿  '), Text(tr('swahili')),
                if (appLanguage.value == 'sw') const Spacer(),
                if (appLanguage.value == 'sw') const Icon(Icons.check, size: 18),
              ])),
              PopupMenuItem(value: 'en', child: Row(children: [
                const Text('🇬🇧  '), Text(tr('english')),
                if (appLanguage.value == 'en') const Spacer(),
                if (appLanguage.value == 'en') const Icon(Icons.check, size: 18),
              ])),
              PopupMenuItem(value: 'fr', child: Row(children: [
                const Text('🇫🇷  '), Text(tr("Français")),
                if (appLanguage.value == 'fr') const Spacer(),
                if (appLanguage.value == 'fr') const Icon(Icons.check, size: 18),
              ])),
              PopupMenuItem(value: 'ar', child: Row(children: [
                const Text('🇸🇦  '), Text(tr("العربية")),
                if (appLanguage.value == 'ar') const Spacer(),
                if (appLanguage.value == 'ar') const Icon(Icons.check, size: 18),
              ])),
            ],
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
        children: [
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
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: tr('home')),
          NavigationDestination(icon: Icon(Icons.emoji_events_outlined), selectedIcon: Icon(Icons.emoji_events), label: tr('tournaments')),
          NavigationDestination(icon: Icon(Icons.meeting_room_outlined), selectedIcon: Icon(Icons.meeting_room), label: tr('match_rooms')),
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('play_compete_win'), style: TextStyle(
                color: Color(0xFFFDE68A), fontWeight: FontWeight.bold,
                letterSpacing: 1.1,
              )),
              SizedBox(height: 12),
              Text(tr("Mashindano yako,\nushindi wako!"),
                style: TextStyle(fontSize: 29, height: 1.12, fontWeight: FontWeight.w900)),
              SizedBox(height: 10),
              Text(tr('join_players')),
              SizedBox(height: 18),
              _ConnectionStatus(),
            ],
          ),
        ),
        const SizedBox(height: 24),
        SectionTitle(title: tr('choose_game')),
        const SizedBox(height: 12),
        const Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            GameChip(name: 'PUBG Mobile', icon: Icons.sports_esports, color: Color(0xFFF97316)),
            GameChip(name: 'Free Fire', icon: Icons.local_fire_department, color: Color(0xFFD946EF)),
            GameChip(name: 'Call of Duty', icon: Icons.military_tech, color: Color(0xFF2563EB)),
            GameChip(name: 'eFootball', icon: Icons.sports_soccer, color: Color(0xFF16A34A)),
          ],
        ),
        const SizedBox(height: 24),
        SectionTitle(title: tr('main_features')),
        const SizedBox(height: 10),
        FeatureTile(icon: Icons.groups_2, title: tr('solo_duo_squad'), subtitle: tr('play_alone_team')),
        FeatureTile(icon: Icons.meeting_room, title: tr('match_rooms_invite'), subtitle: tr('join_with_code')),
        FeatureTile(icon: Icons.chat_bubble_outline, title: tr('live_chat_voice'), subtitle: tr('communicate_players')),
        FeatureTile(icon: Icons.leaderboard, title: tr('results_rankings'), subtitle: tr('track_progress')),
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
            connected ? tr('supabase_ready') : tr('supabase_waiting'),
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

class SectionTitle extends StatelessWidget {
  const SectionTitle({super.key, required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => Text(title, style: const TextStyle(
    fontWeight: FontWeight.w900, letterSpacing: 1.1, fontSize: 14,
  ));
}

class FeatureTile extends StatelessWidget {
  const FeatureTile({super.key, required this.icon, required this.title, required this.subtitle});
  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 9),
    child: ListTile(
      leading: CircleAvatar(
        backgroundColor: const Color(0xFF16A34A).withValues(alpha: .16),
        child: Icon(icon, color: const Color(0xFF86EFAC)),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text(subtitle),
    ),
  );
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
        .select('id,title,game,status,format,game_mode,team_size,match_duration_minutes,entry_fee_tzs,join_code,created_at,group_id,created_by')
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
          title: Text(tr("Futa mashindano?")),
          content: Text(tr("Una uhakika unataka kufuta \"$title\"? Mechi, usajili na taarifa zinazohusiana nazo zitafutwa.")),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(tr("Ghairi"))),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(tr("ENDELEA")),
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
          title: Text(tr("PASSWORD YA ADMIN WA GROUP")),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr("Weka password kamili ya Admin wa group (herufi, namba na alama kama ulivyoiweka).")),
              const SizedBox(height: 12),
              TextField(
                controller: pinController,
                obscureText: true,
                keyboardType: TextInputType.visiblePassword,
                textCapitalization: TextCapitalization.none,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  labelText: tr("Password kamili ya Admin"),
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(tr("GHAIRI")),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
              onPressed: () {
                final value = pinController.text.trim();
                if (value.isNotEmpty) Navigator.pop(dialogContext, value);
              },
              child: Text(tr("THIBITISHA NA FUTA")),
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
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      showTournamentMessage('Ingia kwenye akaunti ili kujiandikisha.');
      return;
    }
    String tournamentTitle = 'Match Room';
    try {
      final tournament = await Supabase.instance.client.from('tournaments')
        .select('title,entry_fee_tzs,status,created_by').eq('id', tournamentId).single();
      tournamentTitle = tournament['title'].toString();

      final fee = (tournament['entry_fee_tzs'] as num?)?.toInt() ?? 0;

      // A rejected/revoked Admin decision blocks entry even if an older payment exists.
      final rejectedAccess = await Supabase.instance.client.from('tournament_access_requests')
        .select('id').eq('tournament_id', tournamentId)
        .eq('player_id', user.id).eq('status', 'rejected').maybeSingle();
      if (rejectedAccess != null) {
        showTournamentMessage('Admin amekuondoa/amekataa ruhusa yako ya kushiriki mashindano haya.');
        return;
      }

      // Enforce payment BEFORE opening the room, including for returning players
      // and the tournament creator. No unpaid account gets a Match Room bypass.
      if (fee > 0) {
        final approval = await Supabase.instance.client.from('tournament_access_requests')
          .select('id').eq('tournament_id', tournamentId)
          .eq('player_id', user.id).eq('status', 'approved').maybeSingle();
        if (approval == null) {
          final paid = await Supabase.instance.client.from('payment_intents')
            .select('id').eq('tournament_id', tournamentId)
            .eq('user_id', user.id).eq('status', 'paid').limit(1).maybeSingle();
          if (paid == null) {
            final paymentCompleted = await startTournamentPayment(tournamentId, tournamentTitle, fee);
            if (!paymentCompleted) {
              showTournamentMessage('Unaweza pia kutuma ombi kwa Admin akuruhusu kushiriki bila malipo.');
              return;
            }
            final confirmed = await Supabase.instance.client.from('payment_intents')
              .select('id').eq('tournament_id', tournamentId)
              .eq('user_id', user.id).eq('status', 'paid').limit(1).maybeSingle();
            if (confirmed == null) {
              showTournamentMessage('Malipo hayajathibitishwa. Tuma ombi kwa Admin kama unahitaji ruhusa maalumu.');
              return;
            }
          }
        }
      }

      // Existing registrations may reopen the room only after payment validation.
      final existing = await Supabase.instance.client.from('tournament_registrations')
        .select('id').eq('tournament_id', tournamentId)
        .eq('player_id', user.id).maybeSingle();
      if (existing != null) {
        openTournamentMatchRoom(tournamentId, tournamentTitle);
        return;
      }

      if (tournament['status'] != 'open') {
        showTournamentMessage('Mashindano haya hayapokei washiriki kwa sasa.');
        return;
      }
      await Supabase.instance.client.from('tournament_registrations').insert({
        'tournament_id': tournamentId,
        'player_id': user.id,
      });
      openTournamentMatchRoom(tournamentId, tournamentTitle);
    } on PostgrestException catch (error) {
      // A duplicate insert is not proof of payment or permission.
      // Re-check the tournament fee and the current user's paid record
      // before allowing an already-registered player into the room.
      final message = error.message.toLowerCase();
      final looksLikeDuplicate = error.code == '23505' ||
          message.contains('tayari umejiandikisha') ||
          message.contains('already registered') ||
          message.contains('umejiandikisha');
      if (!looksLikeDuplicate) {
        showTournamentMessage('Usajili umeshindikana: ${error.message}');
        return;
      }

      try {
        final latestTournament = await Supabase.instance.client
            .from('tournaments')
            .select('entry_fee_tzs,title')
            .eq('id', tournamentId)
            .single();
        final latestFee = (latestTournament['entry_fee_tzs'] as num?)?.toInt() ?? 0;
        if (latestFee > 0) {
          final latestPaid = await Supabase.instance.client
              .from('payment_intents')
              .select('id')
              .eq('tournament_id', tournamentId)
              .eq('user_id', user.id)
              .eq('status', 'paid')
              .limit(1)
              .maybeSingle();
          final approval = await Supabase.instance.client.from('tournament_access_requests')
            .select('id').eq('tournament_id', tournamentId)
            .eq('player_id', user.id).eq('status', 'approved').maybeSingle();
          if (latestPaid == null && approval == null) {
            showTournamentMessage('Usajili upo lakini malipo hayajathibitishwa na Admin hajakuruhusu kuingia.');
            return;
          }
        }
        openTournamentMatchRoom(tournamentId, latestTournament['title'].toString());
      } catch (verificationError) {
        showTournamentMessage('Imeshindikana kuthibitisha malipo. Umezuiwa kuingia Match Room: $verificationError');
      }
    } catch (error) {
      showTournamentMessage('Hitilafu ya usajili: ${error}');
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
      showTournamentMessage(result?.toString() == 'approved'
          ? 'Admin tayari amekuruhusu. Bonyeza Jiunge / Fungua Match Room.'
          : 'Ombi lako limetumwa kwa Admin. Subiri uthibitisho.');
    } on PostgrestException catch (error) {
      showTournamentMessage('Imeshindikana kutuma ombi: ${error.message}');
    } catch (error) {
      showTournamentMessage('Hitilafu: $error');
    }
  }

  Future<bool> startTournamentPayment(String tournamentId, String title, int fee) async {
    final completed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => TournamentPaymentPage(
          tournamentId: tournamentId,
          tournamentTitle: title,
          amountTzs: fee,
        ),
      ),
    );
    return completed == true;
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
              Expanded(child: SectionTitle(title: tr('MASHINDANO'))),
              FilledButton.icon(
                onPressed: creating ? null : createTournament,
                icon: const Icon(Icons.add, size: 18),
                label: Text(tr("Tengeneza")),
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
                    labelText: tr("Invite code"),
                    hintText: 'KWG-XXXXXXXX',
                    prefixIcon: Icon(Icons.key),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: joinByCode,
                child: Text(tr("Jiunge")),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (!supabaseReady)
            EmptyState(message: tr('Unganisha Publishable Key ya Supabase ili kuona mashindano yaliyopo.')),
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
                  return EmptyState(message: tr('Bado hakuna mashindano yaliyochapishwa.'));
                }
                return Column(
                  children: items.map((item) => Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            const Icon(Icons.emoji_events, color: Color(0xFFF97316)),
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
                          if ((item['entry_fee_tzs'] as num?)?.toInt() != null && (item['entry_fee_tzs'] as num).toInt() > 0)
                            Text('Ada ya kujiunga: TSh ${item['entry_fee_tzs']}',
                              style: const TextStyle(color: Color(0xFFFDE68A), fontWeight: FontWeight.bold)),
                          if (item['join_code'] != null)
                            SelectableText('Code: ${item['join_code']}',
                              style: const TextStyle(color: Color(0xFF86EFAC), fontWeight: FontWeight.bold)),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: item['status'] == 'open'
                                  ? () => registerForTournament(item['id'].toString())
                                  : null,
                              icon: const Icon(Icons.how_to_reg),
                              label: Text(tr("JIUNGE / FUNGUA MATCH ROOM")),
                            ),
                          ),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () => requestAdminVerification(item['id'].toString()),
                              icon: const Icon(Icons.verified_user_outlined),
                              label: Text(tr("OMBA VERIFICATION KWA ADMIN")),
                            ),
                          ),
                          if (item['created_by']?.toString() == Supabase.instance.client.auth.currentUser?.id ||
                              adminGroupIds.contains(item['group_id']?.toString())) ...[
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
                                label: Text(tr("ANGALIA MAOMBI YA VERIFY • ADMIN")),
                              ),
                            ),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(builder: (_) => AdminTournamentPaymentsPage(
                                    tournamentId: item['id'].toString(),
                                    tournamentTitle: item['title']?.toString() ?? 'Mashindano',
                                    entryFeeTzs: (item['entry_fee_tzs'] as num?)?.toInt() ?? 0,
                                  )),
                                ),
                                icon: const Icon(Icons.verified_user),
                                label: Text(tr("USIMAMIZI WA MALIPO • ADMIN")),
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
                                label: Text(tr("USIMAMIZI WA ZAWADI • ADMIN")),
                              ),
                            ),
                          ],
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
                              label: Text(tr("RANKINGS NA REPORTS")),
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
                                label: Text(tr("FUTA MASHINDANO"), style: TextStyle(color: Color(0xFFEF4444))),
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
        title: Text(tr("THIBITISHA MALIPO")),
        content: Text(tr("Je, umepokea na kuthibitisha TSh ") + widget.entryFeeTzs.toString() +
          ' kutoka kwa mchezaji ' + payment['user_id'].toString().substring(0, 8) +
          '...? Thibitisha tu baada ya kuona muamala halisi.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr("GHAIRI"))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr("NDIYO, THIBITISHA"))),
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
        title: Text(tr("USIMAMIZI WA MALIPO")),
        actions: [
          IconButton(onPressed: refreshPayments, icon: const Icon(Icons.refresh), tooltip: tr("Refresh")),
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
              child: Text(tr("Imeshindikana kupakia washiriki: ") + snapshot.error.toString()),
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
                    label: Text(tr("MAOMBI YA VERIFY YA WACHEZAJI")),
                  ),
                ),
                const SizedBox(height: 8),
                Card(child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(widget.tournamentTitle, style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 6),
                    Text(tr("Ada ya kushiriki: TSh ") + widget.entryFeeTzs.toString()),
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
                Text(tr("Maombi ya malipo: ") + players.length.toString(),
                  style: const TextStyle(color: Colors.white70, fontSize: 12)),
                const SizedBox(height: 4),
                Text(tr("ORODHA YA WASHIRIKI NA MALIPO"), style: TextStyle(fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                if (rows.isEmpty)
                  Card(child: Padding(
                    padding: EdgeInsets.all(18),
                    child: Text(tr("Bado hakuna mchezaji aliyeanzisha ombi la malipo.")),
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
                        Text(tr("Njia: ") + (payment['provider']?.toString() ?? 'Haijulikani') + ' • Ada: TSh ' + widget.entryFeeTzs.toString()),
                        if (phone != null && phone.isNotEmpty) Text(tr("Simu: ") + phone),
                        if (payment['provider_status'] == 'admin_verified')
                          Text(tr("Imethibitishwa na Admin"), style: TextStyle(color: Color(0xFF86EFAC))),
                        if (!isPaid && (status == 'pending' || status == 'processing'))
                          Align(
                            alignment: Alignment.centerRight,
                            child: FilledButton.icon(
                              onPressed: approving.contains(payment['id'].toString()) ? null : () => approvePayment(payment),
                              icon: approving.contains(payment['id'].toString())
                                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                  : const Icon(Icons.verified),
                              label: Text(tr("THIBITISHA MALIPO")),
                            ),
                          ),
                      ]),
                    ),
                  );
                }),
                const SizedBox(height: 12),
                Text(tr("Muhimu: Admin athibitishe tu baada ya kuona muamala halisi. Usithibitishe kwa kutegemea picha au ujumbe usiothibitishwa."),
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
                  labelText: tr("Password ya akaunti yako ya Admin"),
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
              if (checking) Padding(
                padding: EdgeInsets.only(top: 12),
                child: Center(child: CircularProgressIndicator()),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: checking ? null : () => Navigator.of(dialogContext).pop(false),
              child: Text(tr("GHAIRI")),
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

    final isGroupAdmin = await client.rpc(
      'is_group_admin_for_tournament',
      params: {'p_tournament_id': widget.tournamentId},
    ) as bool;
    if (!isGroupAdmin) {
      throw Exception('HUNA RUHUSA: Ni Owner/Admin wa group hili pekee anayeruhusiwa kuona na kuhakiki maombi.');
    }

    // Verification applications are protected by this group's shared Admin password.
    final groupId = tournament['group_id']?.toString();
    if (groupId == null || groupId.isEmpty) {
      throw Exception('Mashindano haya hayajaunganishwa na group. Password ya group haiwezi kuthibitishwa.');
    }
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
            title: Text(tr("THIBITISHA PASSWORD YA GROUP")),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(tr("Ingiza password ya Admin iliyowekwa kwa group hili. Admin wa group ndiye mwenye ruhusa ya kuhakiki maombi ya washiriki.")),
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
                    labelText: tr("Password ya group"),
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
                if (checkingGroupPassword) Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: checkingGroupPassword ? null : () => Navigator.of(dialogContext).pop(false),
                child: Text(tr("GHAIRI")),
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
        title: Text(tr("MWONDOE MSHIRIKI?")),
        content: Text(tr("Unataka kumwondoa $playerName kwenye mashindano haya? Hatakuwa na ruhusa ya kuingia Match Room mpaka Admin amthibitishe tena.")),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(tr("GHAIRI"))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr("NDIYO, MWONDOE")),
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
        SnackBar(content: Text(tr("$playerName ameondolewa kwenye mashindano."))),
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
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: CopyableMessage('Imeshindikana kushughulikia ombi: $error')),
      );
    } finally {
      if (mounted) setState(() => busyIds.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(tr("MAOMBI YA VERIFY")),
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
              if (rows.isEmpty) Card(child: Padding(
                padding: EdgeInsets.all(18), child: Text(tr("Bado hakuna maombi ya verify.")),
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
                          child: Text(tr("KATAA")),
                        )),
                        const SizedBox(width: 8),
                        Expanded(child: FilledButton.icon(
                          onPressed: busy ? null : () => reviewRequest(request, 'approved'),
                          icon: busy
                            ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.verified),
                          label: Text(tr("VERIFY / RUHUSU")),
                        )),
                      ]),
                      if (status == 'approved')
                        Text(tr("Admin amemruhusu kuingia Match Room bila kujali malipo."),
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
        throw Exception(data is Map ? (data['error'] ?? 'Malipo hayajaanzishwa.') : 'Majibu ya malipo si sahihi.');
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
      if (mounted) setState(() => statusMessage = 'Malipo yameshindwa: ' + (e.details?.toString() ?? e.reasonPhrase ?? e.toString()));
    } catch (e) {
      if (mounted) setState(() => statusMessage = 'Malipo yameshindwa: ' + e.toString());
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
        title: Text(tr("KAMILISHA MALIPO")),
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
                    Text(tr("Ada ya kujiunga")),
                    Text(tr("TSh ") + widget.amountTzs.toString(),
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(tr("CHAGUA NJIA YA MALIPO"), style: TextStyle(fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: method,
              decoration: InputDecoration(labelText: tr("Njia ya malipo"), border: OutlineInputBorder()),
              items: [
                DropdownMenuItem(value: 'mpesa', child: Text(tr("M-Pesa / Mobile Money"))),
                DropdownMenuItem(value: 'card', child: Text(tr("Visa / Mastercard"))),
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
                  labelText: tr("Namba ya simu ya kulipia"),
                  hintText: '255712345678',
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
                label: Text(tr("ANGALIA HALI YA MALIPO")),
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
            Text(tr("Utaingia Match Room baada tu ya mfumo kuthibitisha malipo. Usitume PIN au nenosiri lako kwa mtu yeyote."),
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
        .select('entry_fee_tzs').eq('id', widget.tournamentId).single();
      final fee = (tournament['entry_fee_tzs'] as num?)?.toInt() ?? 0;
      if (fee <= 0) return true;
      // An explicit Admin approval grants access without changing payment status.
      final approval = await Supabase.instance.client.from('tournament_access_requests')
        .select('id').eq('tournament_id', widget.tournamentId)
        .eq('player_id', user.id).eq('status', 'approved').maybeSingle();
      if (approval != null) return true;

      final paid = await Supabase.instance.client.from('payment_intents')
        .select('id').eq('tournament_id', widget.tournamentId)
        .eq('user_id', user.id).eq('status', 'paid').limit(1).maybeSingle();
      return paid != null;
    } catch (error) {
      debugPrint('Match Room payment verification denied: $error');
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
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr("GHAIRI"))),
            FilledButton(
              onPressed: () {
                if (controller.text.trim().length < 6) {
                  setDialog(() => errorText = 'Password iwe na angalau herufi 6.');
                  return;
                }
                Navigator.pop(ctx, controller.text);
              },
              child: Text(tr("ENDELEA")),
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
    final round = TextEditingController(text: match?['round_name']?.toString() ?? 'Round 1');
    final number = TextEditingController(text: match?['match_number']?.toString() ?? '1');
    final scoreA = TextEditingController(text: match?['score_a']?.toString() ?? '');
    final scoreB = TextEditingController(text: match?['score_b']?.toString() ?? '');
    final notes = TextEditingController(text: match?['notes']?.toString() ?? '');
    String status = match?['status']?.toString() ?? 'scheduled';
    String? teamA = match?['team_a_id']?.toString();
    String? teamB = match?['team_b_id']?.toString();
    DateTime? when = DateTime.tryParse(match?['scheduled_at']?.toString() ?? '');
    final saved = await showDialog<bool>(context: context, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
        title: Text(match == null ? 'PANGA MECHI' : 'HARIRI MECHI'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: round, decoration: InputDecoration(labelText: tr("Round / Hatua"))),
          const SizedBox(height: 8),
          TextField(controller: number, keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: tr("Namba ya mechi"))),
          const SizedBox(height: 8),
          DropdownButtonFormField<String?>(
            value: teamA, decoration: InputDecoration(labelText: tr("Timu A")),
            items: [DropdownMenuItem<String?>(value: null, child: Text(tr("Haijachaguliwa"))),
              ...teamRows.map((t) => DropdownMenuItem<String?>(value: t['id'].toString(), child: Text(t['name'].toString())))],
            onChanged: (v) => setDialog(() => teamA = v)),
          const SizedBox(height: 8),
          DropdownButtonFormField<String?>(
            value: teamB, decoration: InputDecoration(labelText: tr("Timu B")),
            items: [DropdownMenuItem<String?>(value: null, child: Text(tr("Haijachaguliwa"))),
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
            value: status, decoration: InputDecoration(labelText: tr("Hali")),
            items: [
              DropdownMenuItem(value: 'scheduled', child: Text(tr("Imepangwa"))),
              DropdownMenuItem(value: 'live', child: Text(tr("LIVE"))),
              DropdownMenuItem(value: 'completed', child: Text(tr("Imekamilika"))),
              DropdownMenuItem(value: 'postponed', child: Text(tr("Imeahirishwa"))),
              DropdownMenuItem(value: 'cancelled', child: Text(tr("Imefutwa"))),
            ], onChanged: (v) => setDialog(() => status = v ?? status)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(controller: scoreA, keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: tr("Score A")))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: scoreB, keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: tr("Score B")))),
          ]),
          const SizedBox(height: 8),
          TextField(controller: notes, maxLength: 1000, minLines: 2, maxLines: 3,
            decoration: InputDecoration(labelText: tr("Maelezo (hiari)"))),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr("Ghairi"))),
          FilledButton(onPressed: () async {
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
            try {
              final user = Supabase.instance.client.auth.currentUser;
              if (user == null) throw Exception('Ingia kwanza.');
              final data = <String, dynamic>{
                'round_name': round.text.trim(), 'match_number': n,
                'team_a_id': teamA, 'team_b_id': teamB,
                'scheduled_at': when?.toUtc().toIso8601String(),
                'status': status, 'score_a': a, 'score_b': b,
                'notes': notes.text.trim(), 'updated_at': DateTime.now().toUtc().toIso8601String(),
              };
              if (match == null) {
                data['tournament_id'] = widget.tournamentId;
                data['created_by'] = user.id;
                final inserted = await Supabase.instance.client
                    .from('tournament_matches').insert(data).select('id').single();
                final salt = DateTime.now().microsecondsSinceEpoch.toString() +
                    user.id.substring(0, 8);
                try {
                  await Supabase.instance.client.from('tournament_match_passwords').insert({
                    'match_id': inserted['id'],
                    'created_by': user.id,
                    'salt': salt,
                    'password_hash': _matchPasswordHash(salt, password),
                  });
                } catch (e) {
                  await Supabase.instance.client.from('tournament_matches')
                      .delete().eq('id', inserted['id'].toString());
                  rethrow;
                }
              } else {
                await Supabase.instance.client.from('tournament_matches')
                  .update(data).eq('id', match['id'].toString());
              }
              if (ctx.mounted) Navigator.pop(ctx, true);
            } catch (e) {
              showMessage('Imeshindikana kuhifadhi: ' + e.toString());
            }
          }, child: Text(tr("HIFADHI"))),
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
      title: Text(tr("Futa mechi?")),
      content: Text(tr("Mechi hii itaondolewa kwenye ratiba.")),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr("Ghairi"))),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr("Futa"))),
      ],
    ));
    if (ok != true) return;
    try {
      await Supabase.instance.client.from('tournament_matches').delete().eq('id', id);
      await refreshRoom();
      showMessage('Mechi imefutwa.');
    } catch (e) { showMessage('Imeshindikana kufuta: ' + e.toString()); }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: accessCheck,
    builder: (context, access) {
      if (access.connectionState != ConnectionState.done) {
        return Scaffold(appBar: AppBar(title: Text(tr("MATCH ROOM"))),
          body: const Center(child: CircularProgressIndicator()));
      }
      if (access.data != true) {
        return Scaffold(
          appBar: AppBar(title: Text(tr("MALIPO YANAHITAJIKA"))),
          body: Center(child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.lock, size: 56),
              const SizedBox(height: 12),
              Text(tr("Huwezi kuingia Match Room. Malipo ya dau hayajathibitishwa."),
                textAlign: TextAlign.center, style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              FilledButton(onPressed: () => Navigator.of(context).pop(),
                child: Text(tr("RUDI NA LIPA"))),
            ]),
          )),
        );
      }
      return Scaffold(
    appBar: AppBar(title: Text(tr("MATCH ROOM"))),
    body: RefreshIndicator(onRefresh: refreshRoom, child: ListView(
      padding: const EdgeInsets.all(16), children: [
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr("UMEINGIA MATCH ROOM"), style: TextStyle(fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            Text(widget.tournamentTitle, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            FutureBuilder<int>(future: playerCount, builder: (c, s) =>
              Text(tr("Washiriki: ") + (s.data?.toString() ?? '...'))),
            Text(tr("Ratiba na matokeo ya mashindano yataonekana hapa."),
              style: TextStyle(color: Colors.white70)),
          ]))),
        const SizedBox(height: 18),
        Row(children: [
          Expanded(child: SectionTitle(title: tr('MECHI NA RATIBA'))),
          if (!checkingAdmin && isAdmin)
            FilledButton.icon(onPressed: () => manageMatch(),
              icon: const Icon(Icons.add), label: Text(tr("Panga mechi"))),
        ]),
        const SizedBox(height: 8),
        FutureBuilder<List<Map<String, dynamic>>>(future: matchRows, builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError) return EmptyState(message: 'Imeshindikana kupakia mechi: ' + snapshot.error.toString());
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) return EmptyState(message: tr('Bado Admin hajaweka mechi. Admin anaweza kubonyeza Panga mechi kuweka ratiba.'));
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
                      icon: const Icon(Icons.lock_reset), label: Text(tr("Weka password"))),
                    TextButton.icon(onPressed: () => manageMatch(match: m),
                      icon: const Icon(Icons.edit_outlined), label: Text(tr("Hariri"))),
                    TextButton.icon(onPressed: () => deleteMatch(m['id'].toString()),
                      icon: const Icon(Icons.delete_outline), label: Text(tr("Futa"))),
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
          title: Text(tr("Ripoti mchezaji")),
          content: SingleChildScrollView(child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: category,
                decoration: InputDecoration(labelText: tr("Aina ya tatizo")),
                items: [
                  DropdownMenuItem(value: 'cheating', child: Text(tr("Udanganyifu / Cheat"))),
                  DropdownMenuItem(value: 'abuse', child: Text(tr("Matusi"))),
                  DropdownMenuItem(value: 'harassment', child: Text(tr("Unyanyasaji"))),
                  DropdownMenuItem(value: 'spam', child: Text(tr("Spam"))),
                  DropdownMenuItem(value: 'other', child: Text(tr("Nyingine"))),
                ],
                onChanged: (value) { if (value != null) updateDialog(() => category = value); },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: reportedUserController,
                decoration: InputDecoration(labelText: tr("Player ID (si lazima)")),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descriptionController,
                minLines: 3,
                maxLines: 5,
                decoration: InputDecoration(labelText: tr("Eleza kilichotokea (herufi 10+)")),
              ),
            ],
          )),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(tr("Ghairi"))),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(tr("Tuma ripoti"))),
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
        title: Text(tr("Maelezo ya Admin")),
        content: TextField(
          controller: noteController,
          minLines: 2,
          maxLines: 4,
          maxLength: 1000,
          decoration: InputDecoration(
            labelText: tr("Andika hatua au maelezo (si lazima)"),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr("Ghairi"))),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, noteController.text.trim()),
            child: Text(tr("Hifadhi")),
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
        SectionTitle(title: tr('LEADERBOARD / RANKINGS')),
        const SizedBox(height: 8),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: rankings,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
            if (snapshot.hasError) return EmptyState(message: 'Rankings hazijapatikana: ${snapshot.error}');
            final rows = snapshot.data ?? [];
            if (rows.isEmpty) return EmptyState(message: tr('Bado hakuna matokeo yaliyowekwa.'));
            return Card(child: Column(children: [
              ListTile(title: Text(tr("Timu"), style: TextStyle(fontWeight: FontWeight.bold)),
                trailing: Text(tr("PTS"), style: TextStyle(fontWeight: FontWeight.bold))),
              ...rows.asMap().entries.map((entry) {
                final row = entry.value;
                return ListTile(
                  leading: CircleAvatar(child: Text('${entry.key + 1}')),
                  title: Text(row['team_name']?.toString() ?? 'Timu'),
                  subtitle: Text('W ${row['wins']} • D ${row['draws']} • L ${row['losses']} • GD ${row['goal_difference']}'),
                  trailing: Text('${row['points']}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
                );
              }),
            ]));
          },
        ),
        const SizedBox(height: 22),
        SectionTitle(title: tr('MATCH TIMER')),
        const SizedBox(height: 8),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: matches,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
            if (snapshot.hasError) return EmptyState(message: 'Ratiba haijapatikana: ${snapshot.error}');
            final rows = snapshot.data ?? [];
            if (rows.isEmpty) return EmptyState(message: tr('Bado hakuna mechi zilizopangwa.'));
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
          Expanded(child: SectionTitle(title: tr('PLAYER REPORTS'))),
          FilledButton.tonalIcon(onPressed: sendReport, icon: const Icon(Icons.flag_outlined), label: Text(tr("Ripoti"))),
        ]),
        const SizedBox(height: 8),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: reports,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
            if (snapshot.hasError) return EmptyState(message: 'Reports hazijapatikana: ${snapshot.error}');
            final rows = snapshot.data ?? [];
            if (rows.isEmpty) return EmptyState(message: tr('Hakuna ripoti zilizotumwa.'));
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
                    TextButton(onPressed: () => updateReport(row['id'].toString(), 'reviewing'), child: Text(tr("Inachunguzwa"))),
                    TextButton(onPressed: () => updateReport(row['id'].toString(), 'resolved'), child: Text(tr("Tatua"))),
                    TextButton(onPressed: () => updateReport(row['id'].toString(), 'dismissed'), child: Text(tr("Funga"))),
                  ]),
              ]),
            ))).toList());
          },
        ),
      ]),
    ),
  );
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
  void initState() { super.initState(); prizes = loadPrizes(); }

  Future<List<Map<String, dynamic>>> loadPrizes() async {
    final rows = await Supabase.instance.client.from('tournament_prizes').select()
      .eq('tournament_id', widget.tournamentId).order('created_at');
    return List<Map<String, dynamic>>.from(rows);
  }
  Future<void> refresh() async { setState(() => prizes = loadPrizes()); await prizes; }

  Future<bool> _verifyPrizeAdminPassword() async {
    final client = Supabase.instance.client;
    final password = TextEditingController();
    String? errorText;
    bool checking = false;
    try {
      final tournament = await client.from('tournaments')
          .select('group_id')
          .eq('id', widget.tournamentId)
          .maybeSingle();
      final groupId = tournament?['group_id']?.toString();
      if (groupId == null || groupId.isEmpty) {
        throw Exception('Mashindano haya hayajaunganishwa na Group lenye password ya Admin.');
      }

      final verified = await showPassThroughDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, updateDialog) => AlertDialog(
            title: Text(tr("PASSWORD YA ADMIN WA GROUP")),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(tr("Weka password kamili ya Admin wa group (herufi, namba na alama kama ulivyoiweka).")),
                const SizedBox(height: 12),
                TextField(
                  controller: password,
                  obscureText: true,
                  keyboardType: TextInputType.visiblePassword,
                  enableSuggestions: false,
                  autocorrect: false,
                  autofocus: true,
                  onChanged: (_) => updateDialog(() {}),
                  onSubmitted: (_) async {
                    if (checking || password.text.isEmpty) return;
                    updateDialog(() { checking = true; errorText = null; });
                    try {
                      final valid = await client.rpc('verify_group_admin_pin', params: {
                        'p_group_id': groupId,
                        'p_pin': password.text,
                      }) as bool;
                      if (dialogContext.mounted) {
                        if (valid) {
                          Navigator.of(dialogContext).pop(true);
                        } else {
                          updateDialog(() { checking = false; errorText = 'Password ya Admin si sahihi.'; });
                        }
                      }
                    } catch (e) {
                      if (dialogContext.mounted) {
                        updateDialog(() { checking = false; errorText = 'Imeshindikana kuthibitisha: $e'; });
                      }
                    }
                  },
                  decoration: InputDecoration(
                    labelText: tr("Password ya Admin"),
                    errorText: errorText,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: checking ? null : () => Navigator.of(dialogContext).pop(false),
                child: Text(tr("Ghairi")),
              ),
              FilledButton(
                onPressed: checking || password.text.isEmpty ? null : () async {
                  updateDialog(() { checking = true; errorText = null; });
                  try {
                    final valid = await client.rpc('verify_group_admin_pin', params: {
                      'p_group_id': groupId,
                      'p_pin': password.text,
                    }) as bool;
                    if (!dialogContext.mounted) return;
                    if (valid) {
                      Navigator.of(dialogContext).pop(true);
                    } else {
                      updateDialog(() { checking = false; errorText = 'Password ya Admin si sahihi.'; });
                    }
                  } catch (e) {
                    if (dialogContext.mounted) {
                      updateDialog(() { checking = false; errorText = 'Imeshindikana kuthibitisha: $e'; });
                    }
                  }
                },
                child: Text(checking ? tr("Inathibitisha...") : tr("THIBITISHA")),
              ),
            ],
          ),
        ),
      );
      return verified == true;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Imeshindikana kuthibitisha Admin: $e')),
        );
      }
      return false;
    } finally {
      password.dispose();
    }
  }

  Future<void> addPrize() async {
    final authorized = await _verifyPrizeAdminPassword();
    if (!authorized || !mounted) return;
    final title = TextEditingController();
    final description = TextEditingController();
    final amount = TextEditingController();
    final winner = TextEditingController();
    String type = 'cash';
    int placement = 1;
    String currency = 'TZS';
    final form = await showDialog<Map<String, String>>(context: context,
      builder: (dialogContext) => StatefulBuilder(builder: (context, setDialogState) => AlertDialog(
        title: Text(tr("ONGEZA ZAWADI")),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<int>(value: placement, decoration: InputDecoration(labelText: tr("Nafasi ya mshindi")),
            items: [1, 2, 3].map((v) => DropdownMenuItem(value: v, child: Text(v == 1 ? '🥇 1' : v == 2 ? '🥈 2' : '🥉 3'))).toList(),
            onChanged: (v) => setDialogState(() => placement = v ?? 1)),
          DropdownButtonFormField<String>(value: type, decoration: InputDecoration(labelText: tr("Aina ya zawadi")),
            items: [DropdownMenuItem(value: 'cash', child: Text(tr("Fedha taslimu"))),
              DropdownMenuItem(value: 'item', child: Text(tr("Zawadi ya kitu")))],
            onChanged: (v) => setDialogState(() => type = v ?? 'cash')),
          if (type == 'cash') DropdownButtonFormField<String>(value: currency,
            decoration: InputDecoration(labelText: tr("Sarafu")),
            items: const [
              DropdownMenuItem(value: 'TZS', child: Text('TZS — TSh')),
              DropdownMenuItem(value: 'USD', child: Text('USD')),
              DropdownMenuItem(value: 'KSH', child: Text('KSH — KSh')),
            ],
            onChanged: (v) => setDialogState(() => currency = v ?? 'TZS')),
          TextField(controller: title, decoration: InputDecoration(labelText: tr("Jina la zawadi"))),
          TextField(controller: description, decoration: InputDecoration(labelText: tr("Maelezo (hiari)"))),
          if (type == 'cash') TextField(controller: amount, keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: tr("Kiasi") + " (" + currency + ")")),
          TextField(controller: winner, decoration: InputDecoration(labelText: tr("Jina la mshindi (hiari)"))),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr("Ghairi"))),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, {'type': type, 'placement': placement.toString(),
            'currency': currency, 'title': title.text.trim(), 'description': description.text.trim(),
            'amount': amount.text.trim(), 'winner': winner.text.trim()}),
            child: Text(tr("Hifadhi"))),
        ],
      )));
    if (form == null) return;
    final prizeTitle = form['title'] ?? '';
    final prizeAmount = int.tryParse(form['amount'] ?? '');
    if (prizeTitle.length < 2 || (form['type'] == 'cash' && (prizeAmount == null || prizeAmount < 1))) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Weka jina la zawadi na kiasi sahihi cha fedha."))));
      return;
    }
    setState(() => saving = true);
    try {
      await Supabase.instance.client.from('tournament_prizes').insert({
        'tournament_id': widget.tournamentId, 'prize_type': form['type'], 'title': prizeTitle,
        'placement': int.parse(form['placement'] ?? '1'),
        'currency_code': form['currency'] ?? 'TZS',
        'description': form['description'], 'amount_tzs': form['type'] == 'cash' ? prizeAmount : null,
        'winner_name': (form['winner'] ?? '').isEmpty ? null : form['winner'],
        'fulfillment_status': 'pending',
      });
      await refresh();
    } on PostgrestException catch (err) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Imeshindikana kuhifadhi: ${err.message}')));
    } finally { if (mounted) setState(() => saving = false); }
  }

  Future<void> updatePrize(String id, String status) async {
    try {
      await Supabase.instance.client.from('tournament_prizes').update({'fulfillment_status': status}).eq('id', id);
      await refresh();
    } on PostgrestException catch (err) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Imeshindikana kubadili hali: ${err.message}')));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr("USIMAMIZI WA ZAWADI"))),
    floatingActionButton: FloatingActionButton.extended(onPressed: saving ? null : addPrize,
      icon: const Icon(Icons.add), label: Text(tr("Ongeza zawadi"))),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      Text(widget.tournamentTitle, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      Text(tr("Admin wa mashindano haya anaweza kuweka zawadi za fedha au vitu na kusasisha utoaji wake.")),
      const SizedBox(height: 12),
      FutureBuilder<List<Map<String, dynamic>>>(future: prizes, builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return Text('${tr("Imeshindikana kupakia zawadi")}: ${snapshot.error}');
        final rows = snapshot.data ?? [];
        if (rows.isEmpty) return EmptyState(message: tr('Bado hakuna zawadi zilizowekwa.'));
        rows.sort((a, b) => (a['placement'] as int? ?? 1).compareTo(b['placement'] as int? ?? 1));
        return SingleChildScrollView(scrollDirection: Axis.horizontal, child: DataTable(
          columns: [DataColumn(label: Text(tr("Nafasi"))), DataColumn(label: Text(tr("Zawadi"))),
            DataColumn(label: Text(tr("Kiasi"))), DataColumn(label: Text(tr("Hali"))), DataColumn(label: Text(tr("Vitendo")))],
          rows: rows.map((p) {
            final cash = p['prize_type'] == 'cash';
            final status = p['fulfillment_status']?.toString() ?? 'pending';
            final place = p['placement'] as int? ?? 1;
            final code = (p['currency_code'] ?? 'TZS').toString();
            final symbol = code == 'USD' ? r'$' : code == 'KSH' ? 'KSh ' : 'TSh ';
            return DataRow(cells: [
              DataCell(Text(place == 1 ? '🥇 1' : place == 2 ? '🥈 2' : '🥉 3')),
              DataCell(ConstrainedBox(constraints: const BoxConstraints(maxWidth: 170),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(p['title']?.toString() ?? tr('Zawadi'), style: const TextStyle(fontWeight: FontWeight.bold)),
                  if ((p['winner_name'] ?? '').toString().isNotEmpty) Text('${tr("Mshindi")}: ${p['winner_name']}'),
                  if ((p['description'] ?? '').toString().isNotEmpty) Text(p['description'].toString()),
                ]))),
              DataCell(Text(cash ? '$symbol${p['amount_tzs'] ?? 0} $code' : tr('Zawadi ya kitu'))),
              DataCell(Text(status == 'delivered' ? tr('Imetolewa') : status == 'awarded' ? tr('Imekabidhiwa') : tr('Inasubiri'))),
              DataCell(Wrap(spacing: 4, children: [
                IconButton(tooltip: tr("Thibitisha mshindi"), onPressed: status == 'awarded' ? null : () => updatePrize(p['id'].toString(), 'awarded'), icon: const Icon(Icons.verified_outlined)),
                IconButton(tooltip: tr("Weka imetolewa"), onPressed: status == 'delivered' ? null : () => updatePrize(p['id'].toString(), 'delivered'), icon: const Icon(Icons.card_giftcard)),
              ])),
            ]);
          }).toList(),
        ));
      }),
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
  String mode = 'squad';
  String format = 'knockout';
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
    final entryFee = int.tryParse(entryFeeController.text.trim());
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
    if (entryFee == null || entryFee < 0 || entryFee > 100000000) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: CopyableMessage('Ada iwe TSh 0 au zaidi, bila desimali.')),
      );
      return;
    }
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    setState(() => saving = true);
    try {
      await Supabase.instance.client.from('tournaments').insert({
        'title': title,
        'game': game,
        'status': 'open',
        'format': format,
        'game_mode': mode,
        'team_size': mode == 'solo' ? 1 : (mode == 'duo' ? 2 : (mode == 'squad' ? 4 : 5)),
        'match_duration_minutes': duration,
        'entry_fee_tzs': entryFee,
        'created_by': user.id,
        'group_id': selectedGroupId,
      });
      if (mounted) Navigator.of(context).pop(true);
    } on PostgrestException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: CopyableMessage('Imeshindikana kuhifadhi: ${error.message}')),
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
            Text(tr("TENGENEZA MASHINDANO"),
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: selectedGroupId,
              decoration: InputDecoration(labelText: tr("Group unayosimamia")),
              items: widget.adminGroups.map((g) => DropdownMenuItem<String>(
                value: g['group_id'].toString(),
                child: Text((g['groups'] as Map?)?['name']?.toString() ?? 'Group'),
              )).toList(),
              onChanged: saving ? null : (v) => setState(() => selectedGroupId = v),
            ),
            const SizedBox(height: 12),
            TextField(controller: titleController,
              decoration: InputDecoration(labelText: tr("Jina la mashindano"))),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: game,
              decoration: InputDecoration(labelText: tr("Mchezo")),
              items: ['PUBG Mobile', 'Free Fire', 'Call of Duty', 'eFootball']
                  .map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
              onChanged: saving ? null : (v) => setState(() => game = v ?? game),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: mode,
              decoration: InputDecoration(labelText: tr("Aina ya mchezo")),
              items: [
                DropdownMenuItem(value: 'solo', child: Text(tr("Solo"))),
                DropdownMenuItem(value: 'duo', child: Text(tr("Duo"))),
                DropdownMenuItem(value: 'squad', child: Text(tr("Squad"))),
                DropdownMenuItem(value: 'custom', child: Text(tr("Custom"))),
              ],
              onChanged: saving ? null : (v) => setState(() => mode = v ?? mode),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: format,
              decoration: InputDecoration(labelText: tr("Mpangilio wa mashindano")),
              items: [
                DropdownMenuItem(value: 'knockout', child: Text(tr("Knockout"))),
                DropdownMenuItem(value: 'round_robin', child: Text(tr("Round Robin"))),
                DropdownMenuItem(value: 'league', child: Text(tr("League"))),
              ],
              onChanged: saving ? null : (v) => setState(() => format = v ?? format),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: durationController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: tr("Muda wa mechi (dakika 1–240)")),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: entryFeeController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: tr("Ada ya kujiunga (TSh 0 = bure)")),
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
      SectionTitle(title: tr('MATCH ROOMS')),
      const SizedBox(height: 12),
      Card(
        child: ListTile(
          leading: Icon(Icons.circle, color: presenceConnected ? const Color(0xFF16A34A) : Colors.grey, size: 14),
          title: Text(tr("Wachezaji waliopo online")),
          subtitle: Text(presenceConnected
            ? '$onlineCount wameunganishwa sasa hivi'
            : 'Ingia kwenye akaunti ili kuona hali ya online'),
          trailing: Icon(presenceConnected ? Icons.wifi : Icons.wifi_off),
        ),
      ),
      EmptyState(message: tr('Match Rooms zitaonekana hapa baada ya kuunganisha akaunti na kuingia kwenye mashindano.')),
      FeatureTile(icon: Icons.key, title: tr('Jiunge kwa Invite Code'), subtitle: tr('Sehemu ya kuingiza code itaongezwa kwenye hatua ya Match Rooms.')),
      FeatureTile(icon: Icons.mic, title: tr('Voice Chat'), subtitle: tr('Sauti ya moja kwa moja bado inahitaji huduma ya WebRTC.')),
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
        title: Text(tr("TAARIFA ZA GROUP")),
        actions: [
          IconButton(
            tooltip: tr("Shiriki / Nakili taarifa"),
            icon: const Icon(Icons.copy_all),
            onPressed: () {
              final summary = 'GROUP: ${group['name'] ?? groupName}\nWANACHAMA: ${members.length}\nMASHINDANO: ${tournaments.length}';
              Clipboard.setData(ClipboardData(text: summary));
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr("Muhtasari umenakiliwa."))));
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
                  ? [Padding(padding: EdgeInsets.all(14), child: Text(tr("Hakuna taarifa zilizohifadhiwa.")))]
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
          Padding(
            padding: EdgeInsets.all(12),
            child: Text(tr("Taarifa hizi ni muonekano wa kusomeka wa backup. Faili ya JSON ya kurejesha data imehifadhiwa tofauti."),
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
      Text(tr("$count"), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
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
  bool oldPasswordVerified = false;
  bool verifyingOldPassword = false;

  @override
  void dispose() {
    oldPassword.dispose();
    newPassword.dispose();
    confirmPassword.dispose();
    super.dispose();
  }

  Future<void> verifyOldPassword() async {
    final auth = Supabase.instance.client.auth;
    final user = auth.currentUser;
    if (user == null || (user.email ?? '').isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Ingia tena kwenye akaunti yako kwanza."))),
      );
      return;
    }
    if (oldPassword.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Weka password yako ya zamani kwanza."))),
      );
      return;
    }
    setState(() => verifyingOldPassword = true);
    try {
      await auth.signInWithPassword(email: user.email!, password: oldPassword.text);
      if (!mounted) return;
      setState(() => oldPasswordVerified = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Password ya zamani imethibitishwa. Sasa weka password mpya."))),
      );
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => oldPasswordVerified = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Password ya zamani si sahihi: ${e.message}')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Imeshindikana kuthibitisha password ya zamani: $e"))),
      );
    } finally {
      if (mounted) setState(() => verifyingOldPassword = false);
    }
  }

  Future<void> changePassword() async {
    final auth = Supabase.instance.client.auth;
    final user = auth.currentUser;
    if (user == null || (user.email ?? '').isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Ingia tena kwenye akaunti yako kwanza."))),
      );
      return;
    }
    if (!oldPasswordVerified) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Thibitisha password ya zamani kwanza."))),
      );
      return;
    }
    if (newPassword.text.length < 6 ||
        newPassword.text != confirmPassword.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Weka password mpya ya angalau herufi/namba 6 na zirudie zifanane."))),
      );
      return;
    }
    if (oldPassword.text == newPassword.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Password mpya lazima iwe tofauti na ya zamani."))),
      );
      return;
    }
    setState(() => saving = true);
    try {
      // The old password was verified in the first step before showing the new-password fields.
      await auth.updateUser(UserAttributes(password: newPassword.text));
      if (!mounted) return;
      oldPassword.clear();
      newPassword.clear();
      confirmPassword.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Password ya akaunti imebadilishwa kikamilifu."))),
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
          SnackBar(content: Text(tr("Imeshindikana kubadilisha password: $e"))),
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
      appBar: AppBar(title: Text(tr("USALAMA WA AKAUNTI YA ADMIN"))),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Card(child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.lock_outline, size: 34, color: Color(0xFF86EFAC)),
              const SizedBox(height: 8),
              Text(tr("BADILISHA PASSWORD"), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
              const SizedBox(height: 6),
              Text('Akaunti: ${user?.email ?? 'Haijaingia'}', style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 14),
              TextField(
                controller: oldPassword,
                obscureText: hideFields,
                onChanged: (_) => setState(() {
                  oldPasswordVerified = false;
                  newPassword.clear();
                  confirmPassword.clear();
                }),
                decoration: InputDecoration(labelText: tr("Hatua ya 1: Password ya zamani")),
              ),
              const SizedBox(height: 10),
              SizedBox(width: double.infinity, child: OutlinedButton.icon(
                onPressed: (saving || verifyingOldPassword || oldPasswordVerified) ? null : verifyOldPassword,
                icon: verifyingOldPassword
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.verified_user),
                label: Text(verifyingOldPassword ? 'INATHIBITISHA...' : oldPasswordVerified ? 'PASSWORD YA ZAMANI IMETHIBITISHWA' : 'THIBITISHA PASSWORD YA ZAMANI'),
              )),
              if (oldPasswordVerified) ...[
                const SizedBox(height: 14),
                const Divider(),
                Text(tr("Hatua ya 2: Weka password mpya"), style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF86EFAC))),
                const SizedBox(height: 10),
                TextField(controller: newPassword, obscureText: hideFields,
                  decoration: InputDecoration(labelText: tr("Password mpya (angalau herufi/namba 6)"))),
                const SizedBox(height: 10),
                TextField(controller: confirmPassword, obscureText: hideFields,
                  decoration: InputDecoration(labelText: tr("Rudia password mpya"))),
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
              ],
            ]),
          )),
          const SizedBox(height: 14),
          Padding(
            padding: EdgeInsets.all(10),
            child: Text(tr("Kumbuka: Password hii ni ya akaunti yako ya kuingia. PIN ya Admin ya Group ni tofauti na itaendelea kusimamiwa kwenye Usalama wa Group."),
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
        title: Text(tr("Ondoa mwanachama?")),
        content: Text(tr("Una uhakika unataka kumwondoa $memberLabel kwenye group hili?")),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(tr("Ghairi"))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr("ONDOA MWANACHAMA")),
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
        SnackBar(content: Text(tr("$memberLabel ameondolewa kwenye group."))),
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
        title: Text(tr("Futa mechi/tukio?")),
        content: Text(tr("Una uhakika unataka kufuta \"$matchLabel\"? Hatua hii haiwezi kurudishwa.")),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(tr("Ghairi"))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr("FUTA")),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await Supabase.instance.client.from('tournament_matches').delete().eq('id', matchId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Mechi/tukio limefutwa."))),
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
        title: Text(tr("ADMIN DASHBOARD")),
        actions: [
          IconButton(
            tooltip: tr("Usalama wa akaunti / Badilisha password"),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AdminSecurityPage()),
            ),
            icon: const Icon(Icons.security),
          ),
          IconButton(
            tooltip: tr("Refresh"),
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
                    FilledButton.icon(onPressed: refreshDashboard, icon: const Icon(Icons.refresh), label: Text(tr("JARIBU TENA"))),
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
                        Text(tr("KARIBU KWENYE PANELI YA ADMIN"), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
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
                  label: Text(tr("SIMAMIA / UNDA MASHINDANO")),
                ),
                const SizedBox(height: 18),
                Text(tr("MATUKIO YA MASHINDANO"), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                if (tournaments.isEmpty)
                  Card(child: ListTile(leading: Icon(Icons.event_busy), title: Text(tr("Hakuna mashindano bado")), subtitle: Text(tr("Tumia kitufe hapo juu kuunda mashindano ya group hili."))))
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
                Text(tr("MECHI ZINAZOFUATA / MATUKIO"), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                if (matches.isEmpty)
                  Card(child: ListTile(leading: Icon(Icons.event_note), title: Text(tr("Hakuna mechi zilizopangwa")), subtitle: Text(tr("Mechi zitaonekana hapa zikishapangwa kwenye mashindano."))))
                else
                  ...matches.map((m) => Card(
                    child: ListTile(
                      leading: const Icon(Icons.sports_esports),
                      title: Text('${tournamentName(m['tournament_id'])} • ${m['round_name'] ?? 'Mechi'} #${m['match_number'] ?? ''}'),
                      subtitle: Text('Muda: ${m['scheduled_at'] ?? 'Bado haujapangwa'}\nHali: ${m['status'] ?? 'Inasubiri'} • Matokeo: ${m['score_a'] ?? '-'} : ${m['score_b'] ?? '-'}'),
                      isThreeLine: true,
                      trailing: IconButton(
                        tooltip: tr("Futa mechi/tukio"),
                        icon: const Icon(Icons.delete_outline, color: Color(0xFFEF4444)),
                        onPressed: () => deleteMatch(
                          m['id'].toString(),
                          '${tournamentName(m['tournament_id'])} • Mechi #${m['match_number'] ?? ''}',
                        ),
                      ),
                    ),
                  )),
                const SizedBox(height: 18),
                Text(tr("WANACHAMA WA GROUP"), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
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
                      trailing: memberRole == 'owner' ? Chip(label: Text(tr("OWNER"))) : IconButton(
                        tooltip: tr("Ondoa mwanachama"),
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
  bool loading = false;
  List<Map<String, dynamic>> groups = [];
  final Set<String> backingUpGroups = {};
  final Set<String> unlockedAdminGroups = {};

  @override
  void initState() { super.initState(); loadGroups(); }
  @override
  void dispose() {
    nameController.dispose(); descriptionController.dispose(); codeController.dispose(); super.dispose();
  }
  void message(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: CopyableMessage(value)));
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
  Future<void> createGroup() async {
    final name = nameController.text.trim();
    if (name.length < 3) { message('Jina la group liwe na herufi angalau 3.'); return; }
    setState(() => loading = true);
    try {
      await Supabase.instance.client.rpc('create_group', params: {
        'p_name': name, 'p_description': descriptionController.text.trim(),
      });
      nameController.clear(); descriptionController.clear();
      message('Group limeundwa! Wewe ni Admin/Owner.');
      await loadGroups();
    } on PostgrestException catch (e) { message('Imeshindikana kuunda group: ${e.message}'); }
    catch (e) { message('Hitilafu: $e'); }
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
        title: Text(tr("Ondoa mwanachama?")),
        content: Text(tr("Mwanachama huyu ataondolewa kwenye group hili.")),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr("Ghairi"))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr("Ondoa")),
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
        title: Text(tr("Ondoka kwenye group?")),
        content: SelectableText(tr("Utaondolewa kwenye \"$groupName\" na hutakuwa tena mwanachama. Unaweza kujiunga tena kwa Invite Code ikiwa group lipo wazi.")),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr("Ghairi"))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFF97316)),
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr("Ondoka")),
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
    // Keep the entire flow inside try/catch so a failed network/database
    // request always produces a visible message instead of a silent button.
    try {
      final confirm = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: Text(tr("Futa group lote?")),
          content: SelectableText(tr("Una uhakika unataka kufuta \"$groupName\"? Mashindano na taarifa zake zinazohusiana na group hili pia zinaweza kufutwa. Hatua hii haiwezi kurudishwa."),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(tr("Ghairi")),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(tr("Futa kabisa")),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted) return;

      await Supabase.instance.client.rpc(
        'delete_group',
        params: {'p_group_id': groupId},
      );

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
        title: Text(tr("Hamisha umiliki wa group?")),
        content: SelectableText(tr("Unahamisha umiliki wa \"$groupName\" kwa mwanachama huyu. Wewe utakuwa Admin badala ya Owner.")),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr("Ghairi"))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr("Hamisha umiliki"))),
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
    try {
      final verified = await _confirmCurrentAdminPassword(
        context,
        title: 'ADMIN SALAMA • $groupName',
        description: 'Ingiza password ya akaunti yako ya Admin ili kufungua dashboard ya group hili.',
      );
      if (verified == true && mounted) {
        message('Password imekubaliwa. Unafungua ukurasa wa Admin...');
        await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => GroupAdminDashboardPage(
            groupId: groupId,
            groupName: groupName,
          ),
        ));
      }
    } catch (e) {
      message('Imeshindikana kuthibitisha password: $e');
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
            title: Text(tr("Usalama wa Admin • $groupName")),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasPin) ...[
                    Text(tr("Tumia keyboard ya kawaida: unaweza kuweka herufi kubwa/ndogo, namba na alama. Angalau vibambo 6.")),
                    const SizedBox(height: 10),
                    TextField(
                      controller: oldPin,
                      obscureText: true,
                      keyboardType: TextInputType.visiblePassword,
                      enableSuggestions: false,
                      autocorrect: false,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(labelText: tr("PIN/Password ya sasa")),
                    ),
                    const SizedBox(height: 10),
                  ] else
                    Text(tr("Weka PIN au password ya kwanza ya Admin wa group hili.")),
                  TextField(
                    controller: newPin,
                    obscureText: true,
                    keyboardType: TextInputType.visiblePassword,
                    enableSuggestions: false,
                    autocorrect: false,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(labelText: tr("PIN/Password mpya (herufi, namba au alama 6+)")),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: confirmPin,
                    obscureText: true,
                    keyboardType: TextInputType.visiblePassword,
                    enableSuggestions: false,
                    autocorrect: false,
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(labelText: tr("Rudia PIN/Password mpya")),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.of(dialogContext).pop(false),
                child: Text(tr("Ghairi")),
              ),
              FilledButton(
                onPressed: saving ? null : () async {
                  if (newPin.text.trim().length < 6 ||
                      newPin.text != confirmPin.text ||
                      (hasPin && oldPin.text.isEmpty)) {
                    ScaffoldMessenger.of(dialogContext).showSnackBar(
                      SnackBar(content: Text(tr("PIN mpya lazima iwe na angalau herufi/namba 6 na zote mbili zifanane."))),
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
    final confirm = await showPassThroughDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr("Rejesha backup ya Group?")),
        content: Text(tr("Taarifa za backup zitaunganishwa kwenye database. Kama Group lilifutwa, litaundwa tena na wewe utakuwa Owner; roles za zamani za Admin hazitarejeshwa moja kwa moja.")),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr("Ghairi"))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr("Rejesha sasa"))),
        ],
      ),
    );
    if (confirm != true) return;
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
      await loadGroups();
    } on FunctionException catch (e) {
      message('Restore imeshindwa: ${e.details ?? e.reasonPhrase ?? e.toString()}');
    } catch (e) {
      message('Restore imeshindwa: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = supabaseReady && Supabase.instance.client.auth.currentUser != null;
    return Scaffold(
      appBar: AppBar(title: Text(tr("GROUPS ZANGU"))),
      body: !signedIn
        ? Padding(padding: EdgeInsets.all(18),
            child: EmptyState(message: 'Ingia kwenye akaunti kwanza ili kuunda au kujiunga na group.'))
        : ListView(padding: const EdgeInsets.all(16), children: [
          Text(tr("CREATE GROUP"), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
          const SizedBox(height: 10),
          TextField(controller: nameController, decoration: InputDecoration(labelText: tr("Jina la group"))),
          const SizedBox(height: 10),
          TextField(controller: descriptionController, maxLines: 2,
            decoration: InputDecoration(labelText: tr("Maelezo (si lazima)"))),
          const SizedBox(height: 10),
          FilledButton.icon(onPressed: loading ? null : createGroup,
            icon: const Icon(Icons.add_circle_outline), label: Text(tr("Create Group — kuwa Admin"))),
          const Divider(height: 30),
          Text(tr("JOIN GROUP"), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
          const SizedBox(height: 10),
          TextField(controller: codeController, textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(labelText: tr("Group Invite Code"), hintText: 'GRP-XXXXXXXX')),
          const SizedBox(height: 10),
          OutlinedButton.icon(onPressed: loading ? null : joinGroup,
            icon: const Icon(Icons.login), label: Text(tr("Join Group"))),
          const Divider(height: 30),
          SectionTitle(title: tr('BACKUP ZILIZOHIFADHIWA')),
          const SizedBox(height: 8),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: Supabase.instance.client.from('backup_export_requests')
              .select('id,created_at,restored_at,restore_count')
              .eq('requested_by', Supabase.instance.client.auth.currentUser!.id)
              .eq('scope', 'group')
              .eq('status', 'ready')
              .order('created_at', ascending: false)
              .limit(10),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator());
              }
              if (snapshot.hasError) {
                return Text('Backup history haijapatikana: ${snapshot.error}');
              }
              final backups = snapshot.data ?? [];
              if (backups.isEmpty) {
                return Text(tr("Hakuna backup za Group zilizohifadhiwa bado."),
                  style: TextStyle(color: Colors.white60));
              }
              return Column(children: backups.map((backup) => Card(
                child: ListTile(
                  leading: const Icon(Icons.backup, color: Color(0xFF86EFAC)),
                  title: Text('Backup • ${backup['created_at']?.toString().substring(0, 10) ?? ''}'),
                  subtitle: Text('Marejesho: ${backup['restore_count'] ?? 0}'),
                  trailing: FilledButton.tonal(
                    onPressed: () => restoreGroupBackup(backup['id'].toString()),
                    child: Text(tr("REJESHA")),
                  ),
                ),
              )).toList());
            },
          ),
          const Divider(height: 28),
          SectionTitle(title: tr('GROUPS ULIZOJIUNGA')),
          const SizedBox(height: 10),
          if (loading) const Center(child: CircularProgressIndicator()),
          if (!loading && groups.isEmpty) EmptyState(message: tr('Bado hujaunda au kujiunga na group.')),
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
                      child: SelectableText('Invite Code: ${group['invite_code'] ?? ''}'),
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
                          label: Text(tr("WEKA / BADILI PIN YA ADMIN (OWNER)")),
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
                          label: Text(tr("INGIA ADMIN • WEKA PIN")),
                        ),
                      ),
                    ),
                  if (isAdmin && unlockedAdminGroups.contains(groupId))
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: OutlinedButton.icon(
                        onPressed: () => setState(() => unlockedAdminGroups.remove(groupId)),
                        icon: const Icon(Icons.lock),
                        label: Text(tr("FUNGA ADMIN")),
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
                          return Padding(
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
                                title: Text(tr("Wachezaji waliojisajili kwenye group")),
                                subtitle: Text('${members.length} wanachama'),
                                trailing: Text('${members.length}',
                                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                              ),
                            ),
                            Padding(
                              padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                              child: Text(tr("ORODHA YA WANACHAMA"),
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
                                    tooltip: tr("Simamia mwanachama"),
                                    onSelected: (action) {
                                      if (action == 'promote') setGroupAdmin(groupId, memberId, true);
                                      if (action == 'demote') setGroupAdmin(groupId, memberId, false);
                                      if (action == 'transfer') transferOwnership(
                                        groupId, memberId, group['name']?.toString() ?? 'Group');
                                      if (action == 'remove') removeMember(groupId, memberId);
                                    },
                                    itemBuilder: (_) => [
                                      if (memberRole == 'player')
                                        PopupMenuItem(value: 'promote', child: Text(tr("Mteue Admin"))),
                                      if (memberRole == 'admin')
                                        PopupMenuItem(value: 'demote', child: Text(tr("Mshushe kuwa Player"))),
                                      PopupMenuItem(value: 'transfer', child: Text(tr("Hamisha umiliki hapa"))),
                                      if (memberRole != 'owner')
                                        PopupMenuItem(value: 'remove', child: Text(tr("Ondoa kwenye group"))),
                                    ],
                                  )
                                : canRemove ? IconButton(
                                    tooltip: tr("Ondoa mwanachama"),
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
                          label: Text(tr("LEAVE GROUP"), style: TextStyle(color: Color(0xFFF97316))),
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
                          label: Text(tr("FUTA GROUP ZIMA"), style: TextStyle(color: Color(0xFFEF4444))),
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
  @override
  void initState() {
    super.initState();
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

  Future<void> sendPasswordReset() async {
    final email = emailController.text.trim();
    if (!email.contains('@') || !email.contains('.')) {
      showMessage('Weka email yako kwanza ili tutume link ya kubadilisha password.');
      return;
    }
    setState(() => loading = true);
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(
        email,
        redirectTo: Uri.base.origin + Uri.base.path,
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
          title: Text(tr("Weka password mpya")),
          content: TextField(
            controller: controller,
            obscureText: true,
            decoration: InputDecoration(
              labelText: tr("Password mpya"),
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
              child: Text(tr("Hifadhi password")),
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
      final url = Supabase.instance.client.storage.from('game-assets').getPublicUrl(path);
      if (mounted) setState(() => avatarUrl = url);
      showMessage('Picha imehifadhiwa kwenye cloud.');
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

  @override
  Widget build(BuildContext context) {
    final user = supabaseReady ? Supabase.instance.client.auth.currentUser : null;
    return Scaffold(
      appBar: AppBar(title: Text(tr("Akaunti"))),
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
              label: Text(tr("Groups zangu / Create Group")),
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: () async {
                await Supabase.instance.client.auth.signOut();
                if (mounted) setState(() {});
              },
              child: Text(tr("Toka kwenye akaunti")),
            ),
          ] else ...[
            Text(isSignUp ? 'Fungua akaunti' : 'Ingia kwenye akaunti',
              style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            Text(tr("Akaunti moja kwa mashindano, timu na Match Rooms.")),
            const SizedBox(height: 20),
            if (isSignUp) ...[
              TextField(controller: nameController, decoration: InputDecoration(labelText: tr("Jina la mchezaji"))),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(labelText: tr("Email")),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: passwordController,
              obscureText: hidePassword,
              decoration: InputDecoration(
                labelText: tr("Password"),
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
            TextButton(
              onPressed: () => setState(() => isSignUp = !isSignUp),
              child: Text(isSignUp ? 'Tayari una akaunti? Ingia' : 'Huna akaunti? Jisajili'),
            ),
            if (!isSignUp)
              TextButton(
                onPressed: loading ? null : sendPasswordReset,
                child: Text(tr("Umesahau password? / Forgot Password")),
              ),
            if (!supabaseReady)
              Text(tr("Muunganisho wa Supabase utawashwa baada ya kuweka Publishable Key salama wakati wa build."),
                style: TextStyle(color: Color(0xFFFDE68A), fontSize: 12)),
          ],
        ],
      ),
    );
  }
})),
              DropdownMenuItem(value: 'KSH', child: Text('KSH — KSh'))],
            onChanged: (v) => setDialogState(() => currency = v ?? 'TZS')),
          TextField(controller: title, decoration: InputDecoration(labelText: tr("Jina la zawadi"))),
          TextField(controller: description, decoration: InputDecoration(labelText: tr("Maelezo (hiari)"))),
          if (type == 'cash') TextField(controller: amount, keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: tr("Kiasi (TZS)"))),
          TextField(controller: winner, decoration: InputDecoration(labelText: tr("Jina la mshindi (hiari)"))),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr("Ghairi"))),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, {'type': type, 'title': title.text.trim(),
            'description': description.text.trim(), 'amount': amount.text.trim(), 'winner': winner.text.trim()}),
            child: Text(tr("Hifadhi"))),
        ],
      )));
    if (form == null) return;
    final prizeTitle = form['title'] ?? '';
    final prizeAmount = int.tryParse(form['amount'] ?? '');
    if (prizeTitle.length < 2 || (form['type'] == 'cash' && (prizeAmount == null || prizeAmount < 1))) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Weka jina la zawadi na kiasi sahihi cha fedha."))));
      return;
    }
    setState(() => saving = true);
    try {
      await Supabase.instance.client.from('tournament_prizes').insert({
        'tournament_id': widget.tournamentId, 'prize_type': form['type'], 'title': prizeTitle,
        'description': form['description'], 'amount_tzs': form['type'] == 'cash' ? prizeAmount : null,
        'winner_name': (form['winner'] ?? '').isEmpty ? null : form['winner'],
        'fulfillment_status': 'pending',
      });
      await refresh();
    } on PostgrestException catch (err) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Imeshindikana kuhifadhi: ${err.message}')));
    } finally { if (mounted) setState(() => saving = false); }
  }

  Future<void> updatePrize(String id, String status) async {
    try {
      await Supabase.instance.client.from('tournament_prizes').update({'fulfillment_status': status}).eq('id', id);
      await refresh();
    } on PostgrestException catch (err) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Imeshindikana kubadili hali: ${err.message}')));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr("USIMAMIZI WA ZAWADI"))),
    floatingActionButton: FloatingActionButton.extended(onPressed: saving ? null : addPrize,
      icon: const Icon(Icons.add), label: Text(tr("Ongeza zawadi"))),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      Text(widget.tournamentTitle, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      Text(tr("Admin wa mashindano haya anaweza kuweka zawadi za fedha au vitu na kusasisha utoaji wake.")),
      const SizedBox(height: 12),
      FutureBuilder<List<Map<String, dynamic>>>(future: prizes, builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return Text('Imeshindikana kupakia zawadi: ${snapshot.error}');
        final rows = snapshot.data ?? [];
        if (rows.isEmpty) return const EmptyState(message: 'Bado hakuna zawadi zilizowekwa.');
        return Column(children: rows.map((p) {
          final cash = p['prize_type'] == 'cash';
          final status = p['fulfillment_status']?.toString() ?? 'pending';
          return Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Icon(cash ? Icons.payments : Icons.card_giftcard, color: const Color(0xFFF97316)),
                const SizedBox(width: 8), Expanded(child: Text(p['title']?.toString() ?? 'Zawadi',
                  style: const TextStyle(fontWeight: FontWeight.bold))),
                Chip(label: Text(status == 'delivered' ? 'Imetolewa' : status == 'awarded' ? 'Imekabidhiwa' : 'Inasubiri'))]),
              if (cash) Text('TSh ${p['amount_tzs'] ?? 0}', style: const TextStyle(fontWeight: FontWeight.bold)),
              if ((p['description'] ?? '').toString().isNotEmpty) Text(p['description'].toString()),
              if ((p['winner_name'] ?? '').toString().isNotEmpty) Text('Mshindi: ${p['winner_name']}'),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                OutlinedButton(onPressed: status == 'awarded' ? null : () => updatePrize(p['id'].toString(), 'awarded'),
                  child: Text(tr("Thibitisha mshindi"))),
                FilledButton.tonal(onPressed: status == 'delivered' ? null : () => updatePrize(p['id'].toString(), 'delivered'),
                  child: Text(tr("Weka imetolewa"))),
              ]),
            ])));
        }).toList());
      }),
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
  String mode = 'squad';
  String format = 'knockout';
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
    final entryFee = int.tryParse(entryFeeController.text.trim());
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
    if (entryFee == null || entryFee < 0 || entryFee > 100000000) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: CopyableMessage('Ada iwe TSh 0 au zaidi, bila desimali.')),
      );
      return;
    }
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    setState(() => saving = true);
    try {
      await Supabase.instance.client.from('tournaments').insert({
        'title': title,
        'game': game,
        'status': 'open',
        'format': format,
        'game_mode': mode,
        'team_size': mode == 'solo' ? 1 : (mode == 'duo' ? 2 : (mode == 'squad' ? 4 : 5)),
        'match_duration_minutes': duration,
        'entry_fee_tzs': entryFee,
        'created_by': user.id,
        'group_id': selectedGroupId,
      });
      if (mounted) Navigator.of(context).pop(true);
    } on PostgrestException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: CopyableMessage('Imeshindikana kuhifadhi: ${error.message}')),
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
            Text(tr("TENGENEZA MASHINDANO"),
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: selectedGroupId,
              decoration: InputDecoration(labelText: tr("Group unayosimamia")),
              items: widget.adminGroups.map((g) => DropdownMenuItem<String>(
                value: g['group_id'].toString(),
                child: Text((g['groups'] as Map?)?['name']?.toString() ?? 'Group'),
              )).toList(),
              onChanged: saving ? null : (v) => setState(() => selectedGroupId = v),
            ),
            const SizedBox(height: 12),
            TextField(controller: titleController,
              decoration: InputDecoration(labelText: tr("Jina la mashindano"))),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: game,
              decoration: InputDecoration(labelText: tr("Mchezo")),
              items: ['PUBG Mobile', 'Free Fire', 'Call of Duty', 'eFootball']
                  .map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
              onChanged: saving ? null : (v) => setState(() => game = v ?? game),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: mode,
              decoration: InputDecoration(labelText: tr("Aina ya mchezo")),
              items: [
                DropdownMenuItem(value: 'solo', child: Text(tr("Solo"))),
                DropdownMenuItem(value: 'duo', child: Text(tr("Duo"))),
                DropdownMenuItem(value: 'squad', child: Text(tr("Squad"))),
                DropdownMenuItem(value: 'custom', child: Text(tr("Custom"))),
              ],
              onChanged: saving ? null : (v) => setState(() => mode = v ?? mode),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: format,
              decoration: InputDecoration(labelText: tr("Mpangilio wa mashindano")),
              items: [
                DropdownMenuItem(value: 'knockout', child: Text(tr("Knockout"))),
                DropdownMenuItem(value: 'round_robin', child: Text(tr("Round Robin"))),
                DropdownMenuItem(value: 'league', child: Text(tr("League"))),
              ],
              onChanged: saving ? null : (v) => setState(() => format = v ?? format),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: durationController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: tr("Muda wa mechi (dakika 1–240)")),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: entryFeeController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: tr("Ada ya kujiunga (TSh 0 = bure)")),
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
      SectionTitle(title: tr('MATCH ROOMS')),
      const SizedBox(height: 12),
      Card(
        child: ListTile(
          leading: Icon(Icons.circle, color: presenceConnected ? const Color(0xFF16A34A) : Colors.grey, size: 14),
          title: Text(tr("Wachezaji waliopo online")),
          subtitle: Text(presenceConnected
            ? '$onlineCount wameunganishwa sasa hivi'
            : 'Ingia kwenye akaunti ili kuona hali ya online'),
          trailing: Icon(presenceConnected ? Icons.wifi : Icons.wifi_off),
        ),
      ),
      EmptyState(message: tr('Match Rooms zitaonekana hapa baada ya kuunganisha akaunti na kuingia kwenye mashindano.')),
      FeatureTile(icon: Icons.key, title: tr('Jiunge kwa Invite Code'), subtitle: tr('Sehemu ya kuingiza code itaongezwa kwenye hatua ya Match Rooms.')),
      FeatureTile(icon: Icons.mic, title: tr('Voice Chat'), subtitle: tr('Sauti ya moja kwa moja bado inahitaji huduma ya WebRTC.')),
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
        title: Text(tr("TAARIFA ZA GROUP")),
        actions: [
          IconButton(
            tooltip: tr("Shiriki / Nakili taarifa"),
            icon: const Icon(Icons.copy_all),
            onPressed: () {
              final summary = 'GROUP: ${group['name'] ?? groupName}\nWANACHAMA: ${members.length}\nMASHINDANO: ${tournaments.length}';
              Clipboard.setData(ClipboardData(text: summary));
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr("Muhtasari umenakiliwa."))));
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
                  ? [Padding(padding: EdgeInsets.all(14), child: Text(tr("Hakuna taarifa zilizohifadhiwa.")))]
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
          Padding(
            padding: EdgeInsets.all(12),
            child: Text(tr("Taarifa hizi ni muonekano wa kusomeka wa backup. Faili ya JSON ya kurejesha data imehifadhiwa tofauti."),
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
      Text(tr("$count"), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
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
  bool oldPasswordVerified = false;
  bool verifyingOldPassword = false;

  @override
  void dispose() {
    oldPassword.dispose();
    newPassword.dispose();
    confirmPassword.dispose();
    super.dispose();
  }

  Future<void> verifyOldPassword() async {
    final auth = Supabase.instance.client.auth;
    final user = auth.currentUser;
    if (user == null || (user.email ?? '').isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Ingia tena kwenye akaunti yako kwanza."))),
      );
      return;
    }
    if (oldPassword.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Weka password yako ya zamani kwanza."))),
      );
      return;
    }
    setState(() => verifyingOldPassword = true);
    try {
      await auth.signInWithPassword(email: user.email!, password: oldPassword.text);
      if (!mounted) return;
      setState(() => oldPasswordVerified = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Password ya zamani imethibitishwa. Sasa weka password mpya."))),
      );
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => oldPasswordVerified = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Password ya zamani si sahihi: ${e.message}')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Imeshindikana kuthibitisha password ya zamani: $e"))),
      );
    } finally {
      if (mounted) setState(() => verifyingOldPassword = false);
    }
  }

  Future<void> changePassword() async {
    final auth = Supabase.instance.client.auth;
    final user = auth.currentUser;
    if (user == null || (user.email ?? '').isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Ingia tena kwenye akaunti yako kwanza."))),
      );
      return;
    }
    if (!oldPasswordVerified) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Thibitisha password ya zamani kwanza."))),
      );
      return;
    }
    if (newPassword.text.length < 6 ||
        newPassword.text != confirmPassword.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Weka password mpya ya angalau herufi/namba 6 na zirudie zifanane."))),
      );
      return;
    }
    if (oldPassword.text == newPassword.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Password mpya lazima iwe tofauti na ya zamani."))),
      );
      return;
    }
    setState(() => saving = true);
    try {
      // The old password was verified in the first step before showing the new-password fields.
      await auth.updateUser(UserAttributes(password: newPassword.text));
      if (!mounted) return;
      oldPassword.clear();
      newPassword.clear();
      confirmPassword.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Password ya akaunti imebadilishwa kikamilifu."))),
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
          SnackBar(content: Text(tr("Imeshindikana kubadilisha password: $e"))),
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
      appBar: AppBar(title: Text(tr("USALAMA WA AKAUNTI YA ADMIN"))),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Card(child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.lock_outline, size: 34, color: Color(0xFF86EFAC)),
              const SizedBox(height: 8),
              Text(tr("BADILISHA PASSWORD"), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
              const SizedBox(height: 6),
              Text('Akaunti: ${user?.email ?? 'Haijaingia'}', style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 14),
              TextField(
                controller: oldPassword,
                obscureText: hideFields,
                onChanged: (_) => setState(() {
                  oldPasswordVerified = false;
                  newPassword.clear();
                  confirmPassword.clear();
                }),
                decoration: InputDecoration(labelText: tr("Hatua ya 1: Password ya zamani")),
              ),
              const SizedBox(height: 10),
              SizedBox(width: double.infinity, child: OutlinedButton.icon(
                onPressed: (saving || verifyingOldPassword || oldPasswordVerified) ? null : verifyOldPassword,
                icon: verifyingOldPassword
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.verified_user),
                label: Text(verifyingOldPassword ? 'INATHIBITISHA...' : oldPasswordVerified ? 'PASSWORD YA ZAMANI IMETHIBITISHWA' : 'THIBITISHA PASSWORD YA ZAMANI'),
              )),
              if (oldPasswordVerified) ...[
                const SizedBox(height: 14),
                const Divider(),
                Text(tr("Hatua ya 2: Weka password mpya"), style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF86EFAC))),
                const SizedBox(height: 10),
                TextField(controller: newPassword, obscureText: hideFields,
                  decoration: InputDecoration(labelText: tr("Password mpya (angalau herufi/namba 6)"))),
                const SizedBox(height: 10),
                TextField(controller: confirmPassword, obscureText: hideFields,
                  decoration: InputDecoration(labelText: tr("Rudia password mpya"))),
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
              ],
            ]),
          )),
          const SizedBox(height: 14),
          Padding(
            padding: EdgeInsets.all(10),
            child: Text(tr("Kumbuka: Password hii ni ya akaunti yako ya kuingia. PIN ya Admin ya Group ni tofauti na itaendelea kusimamiwa kwenye Usalama wa Group."),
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
        title: Text(tr("Ondoa mwanachama?")),
        content: Text(tr("Una uhakika unataka kumwondoa $memberLabel kwenye group hili?")),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(tr("Ghairi"))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr("ONDOA MWANACHAMA")),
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
        SnackBar(content: Text(tr("$memberLabel ameondolewa kwenye group."))),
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
        title: Text(tr("Futa mechi/tukio?")),
        content: Text(tr("Una uhakika unataka kufuta \"$matchLabel\"? Hatua hii haiwezi kurudishwa.")),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(tr("Ghairi"))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr("FUTA")),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await Supabase.instance.client.from('tournament_matches').delete().eq('id', matchId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Mechi/tukio limefutwa."))),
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
        title: Text(tr("ADMIN DASHBOARD")),
        actions: [
          IconButton(
            tooltip: tr("Usalama wa akaunti / Badilisha password"),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AdminSecurityPage()),
            ),
            icon: const Icon(Icons.security),
          ),
          IconButton(
            tooltip: tr("Refresh"),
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
                    FilledButton.icon(onPressed: refreshDashboard, icon: const Icon(Icons.refresh), label: Text(tr("JARIBU TENA"))),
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
                        Text(tr("KARIBU KWENYE PANELI YA ADMIN"), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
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
                  label: Text(tr("SIMAMIA / UNDA MASHINDANO")),
                ),
                const SizedBox(height: 18),
                Text(tr("MATUKIO YA MASHINDANO"), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                if (tournaments.isEmpty)
                  Card(child: ListTile(leading: Icon(Icons.event_busy), title: Text(tr("Hakuna mashindano bado")), subtitle: Text(tr("Tumia kitufe hapo juu kuunda mashindano ya group hili."))))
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
                Text(tr("MECHI ZINAZOFUATA / MATUKIO"), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                if (matches.isEmpty)
                  Card(child: ListTile(leading: Icon(Icons.event_note), title: Text(tr("Hakuna mechi zilizopangwa")), subtitle: Text(tr("Mechi zitaonekana hapa zikishapangwa kwenye mashindano."))))
                else
                  ...matches.map((m) => Card(
                    child: ListTile(
                      leading: const Icon(Icons.sports_esports),
                      title: Text('${tournamentName(m['tournament_id'])} • ${m['round_name'] ?? 'Mechi'} #${m['match_number'] ?? ''}'),
                      subtitle: Text('Muda: ${m['scheduled_at'] ?? 'Bado haujapangwa'}\nHali: ${m['status'] ?? 'Inasubiri'} • Matokeo: ${m['score_a'] ?? '-'} : ${m['score_b'] ?? '-'}'),
                      isThreeLine: true,
                      trailing: IconButton(
                        tooltip: tr("Futa mechi/tukio"),
                        icon: const Icon(Icons.delete_outline, color: Color(0xFFEF4444)),
                        onPressed: () => deleteMatch(
                          m['id'].toString(),
                          '${tournamentName(m['tournament_id'])} • Mechi #${m['match_number'] ?? ''}',
                        ),
                      ),
                    ),
                  )),
                const SizedBox(height: 18),
                Text(tr("WANACHAMA WA GROUP"), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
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
                      trailing: memberRole == 'owner' ? Chip(label: Text(tr("OWNER"))) : IconButton(
                        tooltip: tr("Ondoa mwanachama"),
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
  bool loading = false;
  List<Map<String, dynamic>> groups = [];
  final Set<String> backingUpGroups = {};
  final Set<String> unlockedAdminGroups = {};

  @override
  void initState() { super.initState(); loadGroups(); }
  @override
  void dispose() {
    nameController.dispose(); descriptionController.dispose(); codeController.dispose(); super.dispose();
  }
  void message(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: CopyableMessage(value)));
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
  Future<void> createGroup() async {
    final name = nameController.text.trim();
    if (name.length < 3) { message('Jina la group liwe na herufi angalau 3.'); return; }
    setState(() => loading = true);
    try {
      await Supabase.instance.client.rpc('create_group', params: {
        'p_name': name, 'p_description': descriptionController.text.trim(),
      });
      nameController.clear(); descriptionController.clear();
      message('Group limeundwa! Wewe ni Admin/Owner.');
      await loadGroups();
    } on PostgrestException catch (e) { message('Imeshindikana kuunda group: ${e.message}'); }
    catch (e) { message('Hitilafu: $e'); }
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
        title: Text(tr("Ondoa mwanachama?")),
        content: Text(tr("Mwanachama huyu ataondolewa kwenye group hili.")),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr("Ghairi"))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr("Ondoa")),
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
        title: Text(tr("Ondoka kwenye group?")),
        content: SelectableText(tr("Utaondolewa kwenye \"$groupName\" na hutakuwa tena mwanachama. Unaweza kujiunga tena kwa Invite Code ikiwa group lipo wazi.")),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr("Ghairi"))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFF97316)),
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr("Ondoka")),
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
    // Keep the entire flow inside try/catch so a failed network/database
    // request always produces a visible message instead of a silent button.
    try {
      final confirm = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: Text(tr("Futa group lote?")),
          content: SelectableText(tr("Una uhakika unataka kufuta \"$groupName\"? Mashindano na taarifa zake zinazohusiana na group hili pia zinaweza kufutwa. Hatua hii haiwezi kurudishwa."),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(tr("Ghairi")),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(tr("Futa kabisa")),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted) return;

      await Supabase.instance.client.rpc(
        'delete_group',
        params: {'p_group_id': groupId},
      );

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
        title: Text(tr("Hamisha umiliki wa group?")),
        content: SelectableText(tr("Unahamisha umiliki wa \"$groupName\" kwa mwanachama huyu. Wewe utakuwa Admin badala ya Owner.")),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr("Ghairi"))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr("Hamisha umiliki"))),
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
    try {
      final verified = await _confirmCurrentAdminPassword(
        context,
        title: 'ADMIN SALAMA • $groupName',
        description: 'Ingiza password ya akaunti yako ya Admin ili kufungua dashboard ya group hili.',
      );
      if (verified == true && mounted) {
        message('Password imekubaliwa. Unafungua ukurasa wa Admin...');
        await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => GroupAdminDashboardPage(
            groupId: groupId,
            groupName: groupName,
          ),
        ));
      }
    } catch (e) {
      message('Imeshindikana kuthibitisha password: $e');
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
            title: Text(tr("Usalama wa Admin • $groupName")),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasPin) ...[
                    Text(tr("Tumia keyboard ya kawaida: unaweza kuweka herufi kubwa/ndogo, namba na alama. Angalau vibambo 6.")),
                    const SizedBox(height: 10),
                    TextField(
                      controller: oldPin,
                      obscureText: true,
                      keyboardType: TextInputType.visiblePassword,
                      enableSuggestions: false,
                      autocorrect: false,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(labelText: tr("PIN/Password ya sasa")),
                    ),
                    const SizedBox(height: 10),
                  ] else
                    Text(tr("Weka PIN au password ya kwanza ya Admin wa group hili.")),
                  TextField(
                    controller: newPin,
                    obscureText: true,
                    keyboardType: TextInputType.visiblePassword,
                    enableSuggestions: false,
                    autocorrect: false,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(labelText: tr("PIN/Password mpya (herufi, namba au alama 6+)")),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: confirmPin,
                    obscureText: true,
                    keyboardType: TextInputType.visiblePassword,
                    enableSuggestions: false,
                    autocorrect: false,
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(labelText: tr("Rudia PIN/Password mpya")),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.of(dialogContext).pop(false),
                child: Text(tr("Ghairi")),
              ),
              FilledButton(
                onPressed: saving ? null : () async {
                  if (newPin.text.trim().length < 6 ||
                      newPin.text != confirmPin.text ||
                      (hasPin && oldPin.text.isEmpty)) {
                    ScaffoldMessenger.of(dialogContext).showSnackBar(
                      SnackBar(content: Text(tr("PIN mpya lazima iwe na angalau herufi/namba 6 na zote mbili zifanane."))),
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
    final confirm = await showPassThroughDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr("Rejesha backup ya Group?")),
        content: Text(tr("Taarifa za backup zitaunganishwa kwenye database. Kama Group lilifutwa, litaundwa tena na wewe utakuwa Owner; roles za zamani za Admin hazitarejeshwa moja kwa moja.")),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr("Ghairi"))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr("Rejesha sasa"))),
        ],
      ),
    );
    if (confirm != true) return;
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
      await loadGroups();
    } on FunctionException catch (e) {
      message('Restore imeshindwa: ${e.details ?? e.reasonPhrase ?? e.toString()}');
    } catch (e) {
      message('Restore imeshindwa: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = supabaseReady && Supabase.instance.client.auth.currentUser != null;
    return Scaffold(
      appBar: AppBar(title: Text(tr("GROUPS ZANGU"))),
      body: !signedIn
        ? Padding(padding: EdgeInsets.all(18),
            child: EmptyState(message: 'Ingia kwenye akaunti kwanza ili kuunda au kujiunga na group.'))
        : ListView(padding: const EdgeInsets.all(16), children: [
          Text(tr("CREATE GROUP"), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
          const SizedBox(height: 10),
          TextField(controller: nameController, decoration: InputDecoration(labelText: tr("Jina la group"))),
          const SizedBox(height: 10),
          TextField(controller: descriptionController, maxLines: 2,
            decoration: InputDecoration(labelText: tr("Maelezo (si lazima)"))),
          const SizedBox(height: 10),
          FilledButton.icon(onPressed: loading ? null : createGroup,
            icon: const Icon(Icons.add_circle_outline), label: Text(tr("Create Group — kuwa Admin"))),
          const Divider(height: 30),
          Text(tr("JOIN GROUP"), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
          const SizedBox(height: 10),
          TextField(controller: codeController, textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(labelText: tr("Group Invite Code"), hintText: 'GRP-XXXXXXXX')),
          const SizedBox(height: 10),
          OutlinedButton.icon(onPressed: loading ? null : joinGroup,
            icon: const Icon(Icons.login), label: Text(tr("Join Group"))),
          const Divider(height: 30),
          SectionTitle(title: tr('BACKUP ZILIZOHIFADHIWA')),
          const SizedBox(height: 8),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: Supabase.instance.client.from('backup_export_requests')
              .select('id,created_at,restored_at,restore_count')
              .eq('requested_by', Supabase.instance.client.auth.currentUser!.id)
              .eq('scope', 'group')
              .eq('status', 'ready')
              .order('created_at', ascending: false)
              .limit(10),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator());
              }
              if (snapshot.hasError) {
                return Text('Backup history haijapatikana: ${snapshot.error}');
              }
              final backups = snapshot.data ?? [];
              if (backups.isEmpty) {
                return Text(tr("Hakuna backup za Group zilizohifadhiwa bado."),
                  style: TextStyle(color: Colors.white60));
              }
              return Column(children: backups.map((backup) => Card(
                child: ListTile(
                  leading: const Icon(Icons.backup, color: Color(0xFF86EFAC)),
                  title: Text('Backup • ${backup['created_at']?.toString().substring(0, 10) ?? ''}'),
                  subtitle: Text('Marejesho: ${backup['restore_count'] ?? 0}'),
                  trailing: FilledButton.tonal(
                    onPressed: () => restoreGroupBackup(backup['id'].toString()),
                    child: Text(tr("REJESHA")),
                  ),
                ),
              )).toList());
            },
          ),
          const Divider(height: 28),
          SectionTitle(title: tr('GROUPS ULIZOJIUNGA')),
          const SizedBox(height: 10),
          if (loading) const Center(child: CircularProgressIndicator()),
          if (!loading && groups.isEmpty) EmptyState(message: tr('Bado hujaunda au kujiunga na group.')),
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
                      child: SelectableText('Invite Code: ${group['invite_code'] ?? ''}'),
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
                          label: Text(tr("WEKA / BADILI PIN YA ADMIN (OWNER)")),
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
                          label: Text(tr("INGIA ADMIN • WEKA PIN")),
                        ),
                      ),
                    ),
                  if (isAdmin && unlockedAdminGroups.contains(groupId))
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: OutlinedButton.icon(
                        onPressed: () => setState(() => unlockedAdminGroups.remove(groupId)),
                        icon: const Icon(Icons.lock),
                        label: Text(tr("FUNGA ADMIN")),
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
                          return Padding(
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
                                title: Text(tr("Wachezaji waliojisajili kwenye group")),
                                subtitle: Text('${members.length} wanachama'),
                                trailing: Text('${members.length}',
                                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                              ),
                            ),
                            Padding(
                              padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                              child: Text(tr("ORODHA YA WANACHAMA"),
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
                                    tooltip: tr("Simamia mwanachama"),
                                    onSelected: (action) {
                                      if (action == 'promote') setGroupAdmin(groupId, memberId, true);
                                      if (action == 'demote') setGroupAdmin(groupId, memberId, false);
                                      if (action == 'transfer') transferOwnership(
                                        groupId, memberId, group['name']?.toString() ?? 'Group');
                                      if (action == 'remove') removeMember(groupId, memberId);
                                    },
                                    itemBuilder: (_) => [
                                      if (memberRole == 'player')
                                        PopupMenuItem(value: 'promote', child: Text(tr("Mteue Admin"))),
                                      if (memberRole == 'admin')
                                        PopupMenuItem(value: 'demote', child: Text(tr("Mshushe kuwa Player"))),
                                      PopupMenuItem(value: 'transfer', child: Text(tr("Hamisha umiliki hapa"))),
                                      if (memberRole != 'owner')
                                        PopupMenuItem(value: 'remove', child: Text(tr("Ondoa kwenye group"))),
                                    ],
                                  )
                                : canRemove ? IconButton(
                                    tooltip: tr("Ondoa mwanachama"),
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
                          label: Text(tr("LEAVE GROUP"), style: TextStyle(color: Color(0xFFF97316))),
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
                          label: Text(tr("FUTA GROUP ZIMA"), style: TextStyle(color: Color(0xFFEF4444))),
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
  @override
  void initState() {
    super.initState();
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

  Future<void> sendPasswordReset() async {
    final email = emailController.text.trim();
    if (!email.contains('@') || !email.contains('.')) {
      showMessage('Weka email yako kwanza ili tutume link ya kubadilisha password.');
      return;
    }
    setState(() => loading = true);
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(
        email,
        redirectTo: Uri.base.origin + Uri.base.path,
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
          title: Text(tr("Weka password mpya")),
          content: TextField(
            controller: controller,
            obscureText: true,
            decoration: InputDecoration(
              labelText: tr("Password mpya"),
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
              child: Text(tr("Hifadhi password")),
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
      final url = Supabase.instance.client.storage.from('game-assets').getPublicUrl(path);
      if (mounted) setState(() => avatarUrl = url);
      showMessage('Picha imehifadhiwa kwenye cloud.');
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

  @override
  Widget build(BuildContext context) {
    final user = supabaseReady ? Supabase.instance.client.auth.currentUser : null;
    return Scaffold(
      appBar: AppBar(title: Text(tr("Akaunti"))),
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
              label: Text(tr("Groups zangu / Create Group")),
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: () async {
                await Supabase.instance.client.auth.signOut();
                if (mounted) setState(() {});
              },
              child: Text(tr("Toka kwenye akaunti")),
            ),
          ] else ...[
            Text(isSignUp ? 'Fungua akaunti' : 'Ingia kwenye akaunti',
              style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            Text(tr("Akaunti moja kwa mashindano, timu na Match Rooms.")),
            const SizedBox(height: 20),
            if (isSignUp) ...[
              TextField(controller: nameController, decoration: InputDecoration(labelText: tr("Jina la mchezaji"))),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(labelText: tr("Email")),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: passwordController,
              obscureText: hidePassword,
              decoration: InputDecoration(
                labelText: tr("Password"),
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
            TextButton(
              onPressed: () => setState(() => isSignUp = !isSignUp),
              child: Text(isSignUp ? 'Tayari una akaunti? Ingia' : 'Huna akaunti? Jisajili'),
            ),
            if (!isSignUp)
              TextButton(
                onPressed: loading ? null : sendPasswordReset,
                child: Text(tr("Umesahau password? / Forgot Password")),
              ),
            if (!supabaseReady)
              Text(tr("Muunganisho wa Supabase utawashwa baada ya kuweka Publishable Key salama wakati wa build."),
                style: TextStyle(color: Color(0xFFFDE68A), fontSize: 12)),
          ],
        ],
      ),
    );
  }
})),
              DropdownMenuItem(value: 'KSH', child: Text('KSH — KSh')),
            ],
            onChanged: (v) => setDialogState(() => currency = v ?? 'TZS')),
          TextField(controller: title, decoration: InputDecoration(labelText: tr("Jina la zawadi"))),
          TextField(controller: description, decoration: InputDecoration(labelText: tr("Maelezo (hiari)"))),
          if (type == 'cash') TextField(controller: amount, keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: tr("Kiasi") + " ($currency)")),
          TextField(controller: winner, decoration: InputDecoration(labelText: tr("Jina la mshindi (hiari)"))),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr("Ghairi"))),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, {'type': type, 'placement': placement.toString(),
            'currency': currency, 'title': title.text.trim(), 'description': description.text.trim(),
            'amount': amount.text.trim(), 'winner': winner.text.trim()}),
            child: Text(tr("Hifadhi"))),
        ],
      )));
    if (form == null) return;
    final prizeTitle = form['title'] ?? '';
    final prizeAmount = int.tryParse(form['amount'] ?? '');
    if (prizeTitle.length < 2 || (form['type'] == 'cash' && (prizeAmount == null || prizeAmount < 1))) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Weka jina la zawadi na kiasi sahihi cha fedha."))));
      return;
    }
    setState(() => saving = true);
    try {
      await Supabase.instance.client.from('tournament_prizes').insert({
        'tournament_id': widget.tournamentId, 'prize_type': form['type'], 'title': prizeTitle,
        'placement': int.parse(form['placement'] ?? '1'),
        'currency_code': form['currency'] ?? 'TZS',
        'description': form['description'], 'amount_tzs': form['type'] == 'cash' ? prizeAmount : null,
        'winner_name': (form['winner'] ?? '').isEmpty ? null : form['winner'],
        'fulfillment_status': 'pending',
      });
      await refresh();
    } on PostgrestException catch (err) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Imeshindikana kuhifadhi: ${err.message}')));
    } finally { if (mounted) setState(() => saving = false); }
  }

  Future<void> updatePrize(String id, String status) async {
    try {
      await Supabase.instance.client.from('tournament_prizes').update({'fulfillment_status': status}).eq('id', id);
      await refresh();
    } on PostgrestException catch (err) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Imeshindikana kubadili hali: ${err.message}')));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr("USIMAMIZI WA ZAWADI"))),
    floatingActionButton: FloatingActionButton.extended(onPressed: saving ? null : addPrize,
      icon: const Icon(Icons.add), label: Text(tr("Ongeza zawadi"))),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      Text(widget.tournamentTitle, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      Text(tr("Admin wa mashindano haya anaweza kuweka zawadi za fedha au vitu na kusasisha utoaji wake.")),
      const SizedBox(height: 12),
      FutureBuilder<List<Map<String, dynamic>>>(future: prizes, builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return Text('${tr("Imeshindikana kupakia zawadi")}: ${snapshot.error}');
        final rows = snapshot.data ?? [];
        if (rows.isEmpty) return EmptyState(message: tr('Bado hakuna zawadi zilizowekwa.'));
        rows.sort((a, b) => (a['placement'] as int? ?? 1).compareTo(b['placement'] as int? ?? 1));
        return SingleChildScrollView(scrollDirection: Axis.horizontal, child: DataTable(
          columns: [DataColumn(label: Text(tr("Nafasi"))), DataColumn(label: Text(tr("Zawadi"))),
            DataColumn(label: Text(tr("Kiasi"))), DataColumn(label: Text(tr("Hali"))), DataColumn(label: Text(tr("Vitendo")))],
          rows: rows.map((p) {
            final cash = p['prize_type'] == 'cash';
            final status = p['fulfillment_status']?.toString() ?? 'pending';
            final place = p['placement'] as int? ?? 1;
            final code = (p['currency_code'] ?? 'TZS').toString();
            final symbol = code == 'USD' ? r'$' : code == 'KSH' ? 'KSh ' : 'TSh ';
            return DataRow(cells: [
              DataCell(Text(place == 1 ? '🥇 1' : place == 2 ? '🥈 2' : '🥉 3')),
              DataCell(ConstrainedBox(constraints: const BoxConstraints(maxWidth: 170),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(p['title']?.toString() ?? tr('Zawadi'), style: const TextStyle(fontWeight: FontWeight.bold)),
                  if ((p['winner_name'] ?? '').toString().isNotEmpty) Text('${tr("Mshindi")}: ${p['winner_name']}'),
                  if ((p['description'] ?? '').toString().isNotEmpty) Text(p['description'].toString()),
                ]))),
              DataCell(Text(cash ? '$symbol${p['amount_tzs'] ?? 0} $code' : tr('Zawadi ya kitu'))),
              DataCell(Text(status == 'delivered' ? tr('Imetolewa') : status == 'awarded' ? tr('Imekabidhiwa') : tr('Inasubiri'))),
              DataCell(Wrap(spacing: 4, children: [
                IconButton(tooltip: tr("Thibitisha mshindi"), onPressed: status == 'awarded' ? null : () => updatePrize(p['id'].toString(), 'awarded'), icon: const Icon(Icons.verified_outlined)),
                IconButton(tooltip: tr("Weka imetolewa"), onPressed: status == 'delivered' ? null : () => updatePrize(p['id'].toString(), 'delivered'), icon: const Icon(Icons.card_giftcard)),
              ])),
            ]);
          }).toList(),
        ));
      }),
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
  String mode = 'squad';
  String format = 'knockout';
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
    final entryFee = int.tryParse(entryFeeController.text.trim());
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
    if (entryFee == null || entryFee < 0 || entryFee > 100000000) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: CopyableMessage('Ada iwe TSh 0 au zaidi, bila desimali.')),
      );
      return;
    }
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    setState(() => saving = true);
    try {
      await Supabase.instance.client.from('tournaments').insert({
        'title': title,
        'game': game,
        'status': 'open',
        'format': format,
        'game_mode': mode,
        'team_size': mode == 'solo' ? 1 : (mode == 'duo' ? 2 : (mode == 'squad' ? 4 : 5)),
        'match_duration_minutes': duration,
        'entry_fee_tzs': entryFee,
        'created_by': user.id,
        'group_id': selectedGroupId,
      });
      if (mounted) Navigator.of(context).pop(true);
    } on PostgrestException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: CopyableMessage('Imeshindikana kuhifadhi: ${error.message}')),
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
            Text(tr("TENGENEZA MASHINDANO"),
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: selectedGroupId,
              decoration: InputDecoration(labelText: tr("Group unayosimamia")),
              items: widget.adminGroups.map((g) => DropdownMenuItem<String>(
                value: g['group_id'].toString(),
                child: Text((g['groups'] as Map?)?['name']?.toString() ?? 'Group'),
              )).toList(),
              onChanged: saving ? null : (v) => setState(() => selectedGroupId = v),
            ),
            const SizedBox(height: 12),
            TextField(controller: titleController,
              decoration: InputDecoration(labelText: tr("Jina la mashindano"))),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: game,
              decoration: InputDecoration(labelText: tr("Mchezo")),
              items: ['PUBG Mobile', 'Free Fire', 'Call of Duty', 'eFootball']
                  .map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
              onChanged: saving ? null : (v) => setState(() => game = v ?? game),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: mode,
              decoration: InputDecoration(labelText: tr("Aina ya mchezo")),
              items: [
                DropdownMenuItem(value: 'solo', child: Text(tr("Solo"))),
                DropdownMenuItem(value: 'duo', child: Text(tr("Duo"))),
                DropdownMenuItem(value: 'squad', child: Text(tr("Squad"))),
                DropdownMenuItem(value: 'custom', child: Text(tr("Custom"))),
              ],
              onChanged: saving ? null : (v) => setState(() => mode = v ?? mode),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: format,
              decoration: InputDecoration(labelText: tr("Mpangilio wa mashindano")),
              items: [
                DropdownMenuItem(value: 'knockout', child: Text(tr("Knockout"))),
                DropdownMenuItem(value: 'round_robin', child: Text(tr("Round Robin"))),
                DropdownMenuItem(value: 'league', child: Text(tr("League"))),
              ],
              onChanged: saving ? null : (v) => setState(() => format = v ?? format),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: durationController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: tr("Muda wa mechi (dakika 1–240)")),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: entryFeeController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: tr("Ada ya kujiunga (TSh 0 = bure)")),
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
      SectionTitle(title: tr('MATCH ROOMS')),
      const SizedBox(height: 12),
      Card(
        child: ListTile(
          leading: Icon(Icons.circle, color: presenceConnected ? const Color(0xFF16A34A) : Colors.grey, size: 14),
          title: Text(tr("Wachezaji waliopo online")),
          subtitle: Text(presenceConnected
            ? '$onlineCount wameunganishwa sasa hivi'
            : 'Ingia kwenye akaunti ili kuona hali ya online'),
          trailing: Icon(presenceConnected ? Icons.wifi : Icons.wifi_off),
        ),
      ),
      EmptyState(message: tr('Match Rooms zitaonekana hapa baada ya kuunganisha akaunti na kuingia kwenye mashindano.')),
      FeatureTile(icon: Icons.key, title: tr('Jiunge kwa Invite Code'), subtitle: tr('Sehemu ya kuingiza code itaongezwa kwenye hatua ya Match Rooms.')),
      FeatureTile(icon: Icons.mic, title: tr('Voice Chat'), subtitle: tr('Sauti ya moja kwa moja bado inahitaji huduma ya WebRTC.')),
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
        title: Text(tr("TAARIFA ZA GROUP")),
        actions: [
          IconButton(
            tooltip: tr("Shiriki / Nakili taarifa"),
            icon: const Icon(Icons.copy_all),
            onPressed: () {
              final summary = 'GROUP: ${group['name'] ?? groupName}\nWANACHAMA: ${members.length}\nMASHINDANO: ${tournaments.length}';
              Clipboard.setData(ClipboardData(text: summary));
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr("Muhtasari umenakiliwa."))));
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
                  ? [Padding(padding: EdgeInsets.all(14), child: Text(tr("Hakuna taarifa zilizohifadhiwa.")))]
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
          Padding(
            padding: EdgeInsets.all(12),
            child: Text(tr("Taarifa hizi ni muonekano wa kusomeka wa backup. Faili ya JSON ya kurejesha data imehifadhiwa tofauti."),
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
      Text(tr("$count"), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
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
  bool oldPasswordVerified = false;
  bool verifyingOldPassword = false;

  @override
  void dispose() {
    oldPassword.dispose();
    newPassword.dispose();
    confirmPassword.dispose();
    super.dispose();
  }

  Future<void> verifyOldPassword() async {
    final auth = Supabase.instance.client.auth;
    final user = auth.currentUser;
    if (user == null || (user.email ?? '').isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Ingia tena kwenye akaunti yako kwanza."))),
      );
      return;
    }
    if (oldPassword.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Weka password yako ya zamani kwanza."))),
      );
      return;
    }
    setState(() => verifyingOldPassword = true);
    try {
      await auth.signInWithPassword(email: user.email!, password: oldPassword.text);
      if (!mounted) return;
      setState(() => oldPasswordVerified = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Password ya zamani imethibitishwa. Sasa weka password mpya."))),
      );
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => oldPasswordVerified = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Password ya zamani si sahihi: ${e.message}')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Imeshindikana kuthibitisha password ya zamani: $e"))),
      );
    } finally {
      if (mounted) setState(() => verifyingOldPassword = false);
    }
  }

  Future<void> changePassword() async {
    final auth = Supabase.instance.client.auth;
    final user = auth.currentUser;
    if (user == null || (user.email ?? '').isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Ingia tena kwenye akaunti yako kwanza."))),
      );
      return;
    }
    if (!oldPasswordVerified) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Thibitisha password ya zamani kwanza."))),
      );
      return;
    }
    if (newPassword.text.length < 6 ||
        newPassword.text != confirmPassword.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Weka password mpya ya angalau herufi/namba 6 na zirudie zifanane."))),
      );
      return;
    }
    if (oldPassword.text == newPassword.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Password mpya lazima iwe tofauti na ya zamani."))),
      );
      return;
    }
    setState(() => saving = true);
    try {
      // The old password was verified in the first step before showing the new-password fields.
      await auth.updateUser(UserAttributes(password: newPassword.text));
      if (!mounted) return;
      oldPassword.clear();
      newPassword.clear();
      confirmPassword.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Password ya akaunti imebadilishwa kikamilifu."))),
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
          SnackBar(content: Text(tr("Imeshindikana kubadilisha password: $e"))),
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
      appBar: AppBar(title: Text(tr("USALAMA WA AKAUNTI YA ADMIN"))),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Card(child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.lock_outline, size: 34, color: Color(0xFF86EFAC)),
              const SizedBox(height: 8),
              Text(tr("BADILISHA PASSWORD"), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
              const SizedBox(height: 6),
              Text('Akaunti: ${user?.email ?? 'Haijaingia'}', style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 14),
              TextField(
                controller: oldPassword,
                obscureText: hideFields,
                onChanged: (_) => setState(() {
                  oldPasswordVerified = false;
                  newPassword.clear();
                  confirmPassword.clear();
                }),
                decoration: InputDecoration(labelText: tr("Hatua ya 1: Password ya zamani")),
              ),
              const SizedBox(height: 10),
              SizedBox(width: double.infinity, child: OutlinedButton.icon(
                onPressed: (saving || verifyingOldPassword || oldPasswordVerified) ? null : verifyOldPassword,
                icon: verifyingOldPassword
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.verified_user),
                label: Text(verifyingOldPassword ? 'INATHIBITISHA...' : oldPasswordVerified ? 'PASSWORD YA ZAMANI IMETHIBITISHWA' : 'THIBITISHA PASSWORD YA ZAMANI'),
              )),
              if (oldPasswordVerified) ...[
                const SizedBox(height: 14),
                const Divider(),
                Text(tr("Hatua ya 2: Weka password mpya"), style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF86EFAC))),
                const SizedBox(height: 10),
                TextField(controller: newPassword, obscureText: hideFields,
                  decoration: InputDecoration(labelText: tr("Password mpya (angalau herufi/namba 6)"))),
                const SizedBox(height: 10),
                TextField(controller: confirmPassword, obscureText: hideFields,
                  decoration: InputDecoration(labelText: tr("Rudia password mpya"))),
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
              ],
            ]),
          )),
          const SizedBox(height: 14),
          Padding(
            padding: EdgeInsets.all(10),
            child: Text(tr("Kumbuka: Password hii ni ya akaunti yako ya kuingia. PIN ya Admin ya Group ni tofauti na itaendelea kusimamiwa kwenye Usalama wa Group."),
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
        title: Text(tr("Ondoa mwanachama?")),
        content: Text(tr("Una uhakika unataka kumwondoa $memberLabel kwenye group hili?")),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(tr("Ghairi"))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr("ONDOA MWANACHAMA")),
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
        SnackBar(content: Text(tr("$memberLabel ameondolewa kwenye group."))),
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
        title: Text(tr("Futa mechi/tukio?")),
        content: Text(tr("Una uhakika unataka kufuta \"$matchLabel\"? Hatua hii haiwezi kurudishwa.")),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(tr("Ghairi"))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr("FUTA")),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await Supabase.instance.client.from('tournament_matches').delete().eq('id', matchId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Mechi/tukio limefutwa."))),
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
        title: Text(tr("ADMIN DASHBOARD")),
        actions: [
          IconButton(
            tooltip: tr("Usalama wa akaunti / Badilisha password"),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AdminSecurityPage()),
            ),
            icon: const Icon(Icons.security),
          ),
          IconButton(
            tooltip: tr("Refresh"),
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
                    FilledButton.icon(onPressed: refreshDashboard, icon: const Icon(Icons.refresh), label: Text(tr("JARIBU TENA"))),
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
                        Text(tr("KARIBU KWENYE PANELI YA ADMIN"), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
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
                  label: Text(tr("SIMAMIA / UNDA MASHINDANO")),
                ),
                const SizedBox(height: 18),
                Text(tr("MATUKIO YA MASHINDANO"), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                if (tournaments.isEmpty)
                  Card(child: ListTile(leading: Icon(Icons.event_busy), title: Text(tr("Hakuna mashindano bado")), subtitle: Text(tr("Tumia kitufe hapo juu kuunda mashindano ya group hili."))))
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
                Text(tr("MECHI ZINAZOFUATA / MATUKIO"), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                if (matches.isEmpty)
                  Card(child: ListTile(leading: Icon(Icons.event_note), title: Text(tr("Hakuna mechi zilizopangwa")), subtitle: Text(tr("Mechi zitaonekana hapa zikishapangwa kwenye mashindano."))))
                else
                  ...matches.map((m) => Card(
                    child: ListTile(
                      leading: const Icon(Icons.sports_esports),
                      title: Text('${tournamentName(m['tournament_id'])} • ${m['round_name'] ?? 'Mechi'} #${m['match_number'] ?? ''}'),
                      subtitle: Text('Muda: ${m['scheduled_at'] ?? 'Bado haujapangwa'}\nHali: ${m['status'] ?? 'Inasubiri'} • Matokeo: ${m['score_a'] ?? '-'} : ${m['score_b'] ?? '-'}'),
                      isThreeLine: true,
                      trailing: IconButton(
                        tooltip: tr("Futa mechi/tukio"),
                        icon: const Icon(Icons.delete_outline, color: Color(0xFFEF4444)),
                        onPressed: () => deleteMatch(
                          m['id'].toString(),
                          '${tournamentName(m['tournament_id'])} • Mechi #${m['match_number'] ?? ''}',
                        ),
                      ),
                    ),
                  )),
                const SizedBox(height: 18),
                Text(tr("WANACHAMA WA GROUP"), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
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
                      trailing: memberRole == 'owner' ? Chip(label: Text(tr("OWNER"))) : IconButton(
                        tooltip: tr("Ondoa mwanachama"),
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
  bool loading = false;
  List<Map<String, dynamic>> groups = [];
  final Set<String> backingUpGroups = {};
  final Set<String> unlockedAdminGroups = {};

  @override
  void initState() { super.initState(); loadGroups(); }
  @override
  void dispose() {
    nameController.dispose(); descriptionController.dispose(); codeController.dispose(); super.dispose();
  }
  void message(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: CopyableMessage(value)));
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
  Future<void> createGroup() async {
    final name = nameController.text.trim();
    if (name.length < 3) { message('Jina la group liwe na herufi angalau 3.'); return; }
    setState(() => loading = true);
    try {
      await Supabase.instance.client.rpc('create_group', params: {
        'p_name': name, 'p_description': descriptionController.text.trim(),
      });
      nameController.clear(); descriptionController.clear();
      message('Group limeundwa! Wewe ni Admin/Owner.');
      await loadGroups();
    } on PostgrestException catch (e) { message('Imeshindikana kuunda group: ${e.message}'); }
    catch (e) { message('Hitilafu: $e'); }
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
        title: Text(tr("Ondoa mwanachama?")),
        content: Text(tr("Mwanachama huyu ataondolewa kwenye group hili.")),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr("Ghairi"))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr("Ondoa")),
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
        title: Text(tr("Ondoka kwenye group?")),
        content: SelectableText(tr("Utaondolewa kwenye \"$groupName\" na hutakuwa tena mwanachama. Unaweza kujiunga tena kwa Invite Code ikiwa group lipo wazi.")),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr("Ghairi"))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFF97316)),
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr("Ondoka")),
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
    // Keep the entire flow inside try/catch so a failed network/database
    // request always produces a visible message instead of a silent button.
    try {
      final confirm = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: Text(tr("Futa group lote?")),
          content: SelectableText(tr("Una uhakika unataka kufuta \"$groupName\"? Mashindano na taarifa zake zinazohusiana na group hili pia zinaweza kufutwa. Hatua hii haiwezi kurudishwa."),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(tr("Ghairi")),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(tr("Futa kabisa")),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted) return;

      await Supabase.instance.client.rpc(
        'delete_group',
        params: {'p_group_id': groupId},
      );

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
        title: Text(tr("Hamisha umiliki wa group?")),
        content: SelectableText(tr("Unahamisha umiliki wa \"$groupName\" kwa mwanachama huyu. Wewe utakuwa Admin badala ya Owner.")),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr("Ghairi"))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr("Hamisha umiliki"))),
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
    try {
      final verified = await _confirmCurrentAdminPassword(
        context,
        title: 'ADMIN SALAMA • $groupName',
        description: 'Ingiza password ya akaunti yako ya Admin ili kufungua dashboard ya group hili.',
      );
      if (verified == true && mounted) {
        message('Password imekubaliwa. Unafungua ukurasa wa Admin...');
        await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => GroupAdminDashboardPage(
            groupId: groupId,
            groupName: groupName,
          ),
        ));
      }
    } catch (e) {
      message('Imeshindikana kuthibitisha password: $e');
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
            title: Text(tr("Usalama wa Admin • $groupName")),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasPin) ...[
                    Text(tr("Tumia keyboard ya kawaida: unaweza kuweka herufi kubwa/ndogo, namba na alama. Angalau vibambo 6.")),
                    const SizedBox(height: 10),
                    TextField(
                      controller: oldPin,
                      obscureText: true,
                      keyboardType: TextInputType.visiblePassword,
                      enableSuggestions: false,
                      autocorrect: false,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(labelText: tr("PIN/Password ya sasa")),
                    ),
                    const SizedBox(height: 10),
                  ] else
                    Text(tr("Weka PIN au password ya kwanza ya Admin wa group hili.")),
                  TextField(
                    controller: newPin,
                    obscureText: true,
                    keyboardType: TextInputType.visiblePassword,
                    enableSuggestions: false,
                    autocorrect: false,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(labelText: tr("PIN/Password mpya (herufi, namba au alama 6+)")),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: confirmPin,
                    obscureText: true,
                    keyboardType: TextInputType.visiblePassword,
                    enableSuggestions: false,
                    autocorrect: false,
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(labelText: tr("Rudia PIN/Password mpya")),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.of(dialogContext).pop(false),
                child: Text(tr("Ghairi")),
              ),
              FilledButton(
                onPressed: saving ? null : () async {
                  if (newPin.text.trim().length < 6 ||
                      newPin.text != confirmPin.text ||
                      (hasPin && oldPin.text.isEmpty)) {
                    ScaffoldMessenger.of(dialogContext).showSnackBar(
                      SnackBar(content: Text(tr("PIN mpya lazima iwe na angalau herufi/namba 6 na zote mbili zifanane."))),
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
    final confirm = await showPassThroughDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr("Rejesha backup ya Group?")),
        content: Text(tr("Taarifa za backup zitaunganishwa kwenye database. Kama Group lilifutwa, litaundwa tena na wewe utakuwa Owner; roles za zamani za Admin hazitarejeshwa moja kwa moja.")),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr("Ghairi"))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr("Rejesha sasa"))),
        ],
      ),
    );
    if (confirm != true) return;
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
      await loadGroups();
    } on FunctionException catch (e) {
      message('Restore imeshindwa: ${e.details ?? e.reasonPhrase ?? e.toString()}');
    } catch (e) {
      message('Restore imeshindwa: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = supabaseReady && Supabase.instance.client.auth.currentUser != null;
    return Scaffold(
      appBar: AppBar(title: Text(tr("GROUPS ZANGU"))),
      body: !signedIn
        ? Padding(padding: EdgeInsets.all(18),
            child: EmptyState(message: 'Ingia kwenye akaunti kwanza ili kuunda au kujiunga na group.'))
        : ListView(padding: const EdgeInsets.all(16), children: [
          Text(tr("CREATE GROUP"), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
          const SizedBox(height: 10),
          TextField(controller: nameController, decoration: InputDecoration(labelText: tr("Jina la group"))),
          const SizedBox(height: 10),
          TextField(controller: descriptionController, maxLines: 2,
            decoration: InputDecoration(labelText: tr("Maelezo (si lazima)"))),
          const SizedBox(height: 10),
          FilledButton.icon(onPressed: loading ? null : createGroup,
            icon: const Icon(Icons.add_circle_outline), label: Text(tr("Create Group — kuwa Admin"))),
          const Divider(height: 30),
          Text(tr("JOIN GROUP"), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
          const SizedBox(height: 10),
          TextField(controller: codeController, textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(labelText: tr("Group Invite Code"), hintText: 'GRP-XXXXXXXX')),
          const SizedBox(height: 10),
          OutlinedButton.icon(onPressed: loading ? null : joinGroup,
            icon: const Icon(Icons.login), label: Text(tr("Join Group"))),
          const Divider(height: 30),
          SectionTitle(title: tr('BACKUP ZILIZOHIFADHIWA')),
          const SizedBox(height: 8),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: Supabase.instance.client.from('backup_export_requests')
              .select('id,created_at,restored_at,restore_count')
              .eq('requested_by', Supabase.instance.client.auth.currentUser!.id)
              .eq('scope', 'group')
              .eq('status', 'ready')
              .order('created_at', ascending: false)
              .limit(10),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator());
              }
              if (snapshot.hasError) {
                return Text('Backup history haijapatikana: ${snapshot.error}');
              }
              final backups = snapshot.data ?? [];
              if (backups.isEmpty) {
                return Text(tr("Hakuna backup za Group zilizohifadhiwa bado."),
                  style: TextStyle(color: Colors.white60));
              }
              return Column(children: backups.map((backup) => Card(
                child: ListTile(
                  leading: const Icon(Icons.backup, color: Color(0xFF86EFAC)),
                  title: Text('Backup • ${backup['created_at']?.toString().substring(0, 10) ?? ''}'),
                  subtitle: Text('Marejesho: ${backup['restore_count'] ?? 0}'),
                  trailing: FilledButton.tonal(
                    onPressed: () => restoreGroupBackup(backup['id'].toString()),
                    child: Text(tr("REJESHA")),
                  ),
                ),
              )).toList());
            },
          ),
          const Divider(height: 28),
          SectionTitle(title: tr('GROUPS ULIZOJIUNGA')),
          const SizedBox(height: 10),
          if (loading) const Center(child: CircularProgressIndicator()),
          if (!loading && groups.isEmpty) EmptyState(message: tr('Bado hujaunda au kujiunga na group.')),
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
                      child: SelectableText('Invite Code: ${group['invite_code'] ?? ''}'),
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
                          label: Text(tr("WEKA / BADILI PIN YA ADMIN (OWNER)")),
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
                          label: Text(tr("INGIA ADMIN • WEKA PIN")),
                        ),
                      ),
                    ),
                  if (isAdmin && unlockedAdminGroups.contains(groupId))
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: OutlinedButton.icon(
                        onPressed: () => setState(() => unlockedAdminGroups.remove(groupId)),
                        icon: const Icon(Icons.lock),
                        label: Text(tr("FUNGA ADMIN")),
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
                          return Padding(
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
                                title: Text(tr("Wachezaji waliojisajili kwenye group")),
                                subtitle: Text('${members.length} wanachama'),
                                trailing: Text('${members.length}',
                                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                              ),
                            ),
                            Padding(
                              padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                              child: Text(tr("ORODHA YA WANACHAMA"),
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
                                    tooltip: tr("Simamia mwanachama"),
                                    onSelected: (action) {
                                      if (action == 'promote') setGroupAdmin(groupId, memberId, true);
                                      if (action == 'demote') setGroupAdmin(groupId, memberId, false);
                                      if (action == 'transfer') transferOwnership(
                                        groupId, memberId, group['name']?.toString() ?? 'Group');
                                      if (action == 'remove') removeMember(groupId, memberId);
                                    },
                                    itemBuilder: (_) => [
                                      if (memberRole == 'player')
                                        PopupMenuItem(value: 'promote', child: Text(tr("Mteue Admin"))),
                                      if (memberRole == 'admin')
                                        PopupMenuItem(value: 'demote', child: Text(tr("Mshushe kuwa Player"))),
                                      PopupMenuItem(value: 'transfer', child: Text(tr("Hamisha umiliki hapa"))),
                                      if (memberRole != 'owner')
                                        PopupMenuItem(value: 'remove', child: Text(tr("Ondoa kwenye group"))),
                                    ],
                                  )
                                : canRemove ? IconButton(
                                    tooltip: tr("Ondoa mwanachama"),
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
                          label: Text(tr("LEAVE GROUP"), style: TextStyle(color: Color(0xFFF97316))),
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
                          label: Text(tr("FUTA GROUP ZIMA"), style: TextStyle(color: Color(0xFFEF4444))),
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
  @override
  void initState() {
    super.initState();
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

  Future<void> sendPasswordReset() async {
    final email = emailController.text.trim();
    if (!email.contains('@') || !email.contains('.')) {
      showMessage('Weka email yako kwanza ili tutume link ya kubadilisha password.');
      return;
    }
    setState(() => loading = true);
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(
        email,
        redirectTo: Uri.base.origin + Uri.base.path,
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
          title: Text(tr("Weka password mpya")),
          content: TextField(
            controller: controller,
            obscureText: true,
            decoration: InputDecoration(
              labelText: tr("Password mpya"),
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
              child: Text(tr("Hifadhi password")),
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
      final url = Supabase.instance.client.storage.from('game-assets').getPublicUrl(path);
      if (mounted) setState(() => avatarUrl = url);
      showMessage('Picha imehifadhiwa kwenye cloud.');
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

  @override
  Widget build(BuildContext context) {
    final user = supabaseReady ? Supabase.instance.client.auth.currentUser : null;
    return Scaffold(
      appBar: AppBar(title: Text(tr("Akaunti"))),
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
              label: Text(tr("Groups zangu / Create Group")),
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: () async {
                await Supabase.instance.client.auth.signOut();
                if (mounted) setState(() {});
              },
              child: Text(tr("Toka kwenye akaunti")),
            ),
          ] else ...[
            Text(isSignUp ? 'Fungua akaunti' : 'Ingia kwenye akaunti',
              style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            Text(tr("Akaunti moja kwa mashindano, timu na Match Rooms.")),
            const SizedBox(height: 20),
            if (isSignUp) ...[
              TextField(controller: nameController, decoration: InputDecoration(labelText: tr("Jina la mchezaji"))),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(labelText: tr("Email")),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: passwordController,
              obscureText: hidePassword,
              decoration: InputDecoration(
                labelText: tr("Password"),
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
            TextButton(
              onPressed: () => setState(() => isSignUp = !isSignUp),
              child: Text(isSignUp ? 'Tayari una akaunti? Ingia' : 'Huna akaunti? Jisajili'),
            ),
            if (!isSignUp)
              TextButton(
                onPressed: loading ? null : sendPasswordReset,
                child: Text(tr("Umesahau password? / Forgot Password")),
              ),
            if (!supabaseReady)
              Text(tr("Muunganisho wa Supabase utawashwa baada ya kuweka Publishable Key salama wakati wa build."),
                style: TextStyle(color: Color(0xFFFDE68A), fontSize: 12)),
          ],
        ],
      ),
    );
  }
})),
              DropdownMenuItem(value: 'KSH', child: Text('KSH — KSh'))],
            onChanged: (v) => setDialogState(() => currency = v ?? 'TZS')),
          TextField(controller: title, decoration: InputDecoration(labelText: tr("Jina la zawadi"))),
          TextField(controller: description, decoration: InputDecoration(labelText: tr("Maelezo (hiari)"))),
          if (type == 'cash') TextField(controller: amount, keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: tr("Kiasi (TZS)"))),
          TextField(controller: winner, decoration: InputDecoration(labelText: tr("Jina la mshindi (hiari)"))),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr("Ghairi"))),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, {'type': type, 'title': title.text.trim(),
            'description': description.text.trim(), 'amount': amount.text.trim(), 'winner': winner.text.trim()}),
            child: Text(tr("Hifadhi"))),
        ],
      )));
    if (form == null) return;
    final prizeTitle = form['title'] ?? '';
    final prizeAmount = int.tryParse(form['amount'] ?? '');
    if (prizeTitle.length < 2 || (form['type'] == 'cash' && (prizeAmount == null || prizeAmount < 1))) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Weka jina la zawadi na kiasi sahihi cha fedha."))));
      return;
    }
    setState(() => saving = true);
    try {
      await Supabase.instance.client.from('tournament_prizes').insert({
        'tournament_id': widget.tournamentId, 'prize_type': form['type'], 'title': prizeTitle,
        'description': form['description'], 'amount_tzs': form['type'] == 'cash' ? prizeAmount : null,
        'winner_name': (form['winner'] ?? '').isEmpty ? null : form['winner'],
        'fulfillment_status': 'pending',
      });
      await refresh();
    } on PostgrestException catch (err) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Imeshindikana kuhifadhi: ${err.message}')));
    } finally { if (mounted) setState(() => saving = false); }
  }

  Future<void> updatePrize(String id, String status) async {
    try {
      await Supabase.instance.client.from('tournament_prizes').update({'fulfillment_status': status}).eq('id', id);
      await refresh();
    } on PostgrestException catch (err) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Imeshindikana kubadili hali: ${err.message}')));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr("USIMAMIZI WA ZAWADI"))),
    floatingActionButton: FloatingActionButton.extended(onPressed: saving ? null : addPrize,
      icon: const Icon(Icons.add), label: Text(tr("Ongeza zawadi"))),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      Text(widget.tournamentTitle, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      Text(tr("Admin wa mashindano haya anaweza kuweka zawadi za fedha au vitu na kusasisha utoaji wake.")),
      const SizedBox(height: 12),
      FutureBuilder<List<Map<String, dynamic>>>(future: prizes, builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return Text('Imeshindikana kupakia zawadi: ${snapshot.error}');
        final rows = snapshot.data ?? [];
        if (rows.isEmpty) return const EmptyState(message: 'Bado hakuna zawadi zilizowekwa.');
        return Column(children: rows.map((p) {
          final cash = p['prize_type'] == 'cash';
          final status = p['fulfillment_status']?.toString() ?? 'pending';
          return Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Icon(cash ? Icons.payments : Icons.card_giftcard, color: const Color(0xFFF97316)),
                const SizedBox(width: 8), Expanded(child: Text(p['title']?.toString() ?? 'Zawadi',
                  style: const TextStyle(fontWeight: FontWeight.bold))),
                Chip(label: Text(status == 'delivered' ? 'Imetolewa' : status == 'awarded' ? 'Imekabidhiwa' : 'Inasubiri'))]),
              if (cash) Text('TSh ${p['amount_tzs'] ?? 0}', style: const TextStyle(fontWeight: FontWeight.bold)),
              if ((p['description'] ?? '').toString().isNotEmpty) Text(p['description'].toString()),
              if ((p['winner_name'] ?? '').toString().isNotEmpty) Text('Mshindi: ${p['winner_name']}'),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                OutlinedButton(onPressed: status == 'awarded' ? null : () => updatePrize(p['id'].toString(), 'awarded'),
                  child: Text(tr("Thibitisha mshindi"))),
                FilledButton.tonal(onPressed: status == 'delivered' ? null : () => updatePrize(p['id'].toString(), 'delivered'),
                  child: Text(tr("Weka imetolewa"))),
              ]),
            ])));
        }).toList());
      }),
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
  String mode = 'squad';
  String format = 'knockout';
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
    final entryFee = int.tryParse(entryFeeController.text.trim());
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
    if (entryFee == null || entryFee < 0 || entryFee > 100000000) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: CopyableMessage('Ada iwe TSh 0 au zaidi, bila desimali.')),
      );
      return;
    }
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    setState(() => saving = true);
    try {
      await Supabase.instance.client.from('tournaments').insert({
        'title': title,
        'game': game,
        'status': 'open',
        'format': format,
        'game_mode': mode,
        'team_size': mode == 'solo' ? 1 : (mode == 'duo' ? 2 : (mode == 'squad' ? 4 : 5)),
        'match_duration_minutes': duration,
        'entry_fee_tzs': entryFee,
        'created_by': user.id,
        'group_id': selectedGroupId,
      });
      if (mounted) Navigator.of(context).pop(true);
    } on PostgrestException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: CopyableMessage('Imeshindikana kuhifadhi: ${error.message}')),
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
            Text(tr("TENGENEZA MASHINDANO"),
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: selectedGroupId,
              decoration: InputDecoration(labelText: tr("Group unayosimamia")),
              items: widget.adminGroups.map((g) => DropdownMenuItem<String>(
                value: g['group_id'].toString(),
                child: Text((g['groups'] as Map?)?['name']?.toString() ?? 'Group'),
              )).toList(),
              onChanged: saving ? null : (v) => setState(() => selectedGroupId = v),
            ),
            const SizedBox(height: 12),
            TextField(controller: titleController,
              decoration: InputDecoration(labelText: tr("Jina la mashindano"))),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: game,
              decoration: InputDecoration(labelText: tr("Mchezo")),
              items: ['PUBG Mobile', 'Free Fire', 'Call of Duty', 'eFootball']
                  .map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
              onChanged: saving ? null : (v) => setState(() => game = v ?? game),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: mode,
              decoration: InputDecoration(labelText: tr("Aina ya mchezo")),
              items: [
                DropdownMenuItem(value: 'solo', child: Text(tr("Solo"))),
                DropdownMenuItem(value: 'duo', child: Text(tr("Duo"))),
                DropdownMenuItem(value: 'squad', child: Text(tr("Squad"))),
                DropdownMenuItem(value: 'custom', child: Text(tr("Custom"))),
              ],
              onChanged: saving ? null : (v) => setState(() => mode = v ?? mode),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: format,
              decoration: InputDecoration(labelText: tr("Mpangilio wa mashindano")),
              items: [
                DropdownMenuItem(value: 'knockout', child: Text(tr("Knockout"))),
                DropdownMenuItem(value: 'round_robin', child: Text(tr("Round Robin"))),
                DropdownMenuItem(value: 'league', child: Text(tr("League"))),
              ],
              onChanged: saving ? null : (v) => setState(() => format = v ?? format),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: durationController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: tr("Muda wa mechi (dakika 1–240)")),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: entryFeeController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: tr("Ada ya kujiunga (TSh 0 = bure)")),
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
      SectionTitle(title: tr('MATCH ROOMS')),
      const SizedBox(height: 12),
      Card(
        child: ListTile(
          leading: Icon(Icons.circle, color: presenceConnected ? const Color(0xFF16A34A) : Colors.grey, size: 14),
          title: Text(tr("Wachezaji waliopo online")),
          subtitle: Text(presenceConnected
            ? '$onlineCount wameunganishwa sasa hivi'
            : 'Ingia kwenye akaunti ili kuona hali ya online'),
          trailing: Icon(presenceConnected ? Icons.wifi : Icons.wifi_off),
        ),
      ),
      EmptyState(message: tr('Match Rooms zitaonekana hapa baada ya kuunganisha akaunti na kuingia kwenye mashindano.')),
      FeatureTile(icon: Icons.key, title: tr('Jiunge kwa Invite Code'), subtitle: tr('Sehemu ya kuingiza code itaongezwa kwenye hatua ya Match Rooms.')),
      FeatureTile(icon: Icons.mic, title: tr('Voice Chat'), subtitle: tr('Sauti ya moja kwa moja bado inahitaji huduma ya WebRTC.')),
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
        title: Text(tr("TAARIFA ZA GROUP")),
        actions: [
          IconButton(
            tooltip: tr("Shiriki / Nakili taarifa"),
            icon: const Icon(Icons.copy_all),
            onPressed: () {
              final summary = 'GROUP: ${group['name'] ?? groupName}\nWANACHAMA: ${members.length}\nMASHINDANO: ${tournaments.length}';
              Clipboard.setData(ClipboardData(text: summary));
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr("Muhtasari umenakiliwa."))));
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
                  ? [Padding(padding: EdgeInsets.all(14), child: Text(tr("Hakuna taarifa zilizohifadhiwa.")))]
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
          Padding(
            padding: EdgeInsets.all(12),
            child: Text(tr("Taarifa hizi ni muonekano wa kusomeka wa backup. Faili ya JSON ya kurejesha data imehifadhiwa tofauti."),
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
      Text(tr("$count"), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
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
  bool oldPasswordVerified = false;
  bool verifyingOldPassword = false;

  @override
  void dispose() {
    oldPassword.dispose();
    newPassword.dispose();
    confirmPassword.dispose();
    super.dispose();
  }

  Future<void> verifyOldPassword() async {
    final auth = Supabase.instance.client.auth;
    final user = auth.currentUser;
    if (user == null || (user.email ?? '').isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Ingia tena kwenye akaunti yako kwanza."))),
      );
      return;
    }
    if (oldPassword.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Weka password yako ya zamani kwanza."))),
      );
      return;
    }
    setState(() => verifyingOldPassword = true);
    try {
      await auth.signInWithPassword(email: user.email!, password: oldPassword.text);
      if (!mounted) return;
      setState(() => oldPasswordVerified = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Password ya zamani imethibitishwa. Sasa weka password mpya."))),
      );
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => oldPasswordVerified = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Password ya zamani si sahihi: ${e.message}')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Imeshindikana kuthibitisha password ya zamani: $e"))),
      );
    } finally {
      if (mounted) setState(() => verifyingOldPassword = false);
    }
  }

  Future<void> changePassword() async {
    final auth = Supabase.instance.client.auth;
    final user = auth.currentUser;
    if (user == null || (user.email ?? '').isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Ingia tena kwenye akaunti yako kwanza."))),
      );
      return;
    }
    if (!oldPasswordVerified) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Thibitisha password ya zamani kwanza."))),
      );
      return;
    }
    if (newPassword.text.length < 6 ||
        newPassword.text != confirmPassword.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Weka password mpya ya angalau herufi/namba 6 na zirudie zifanane."))),
      );
      return;
    }
    if (oldPassword.text == newPassword.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Password mpya lazima iwe tofauti na ya zamani."))),
      );
      return;
    }
    setState(() => saving = true);
    try {
      // The old password was verified in the first step before showing the new-password fields.
      await auth.updateUser(UserAttributes(password: newPassword.text));
      if (!mounted) return;
      oldPassword.clear();
      newPassword.clear();
      confirmPassword.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Password ya akaunti imebadilishwa kikamilifu."))),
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
          SnackBar(content: Text(tr("Imeshindikana kubadilisha password: $e"))),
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
      appBar: AppBar(title: Text(tr("USALAMA WA AKAUNTI YA ADMIN"))),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Card(child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.lock_outline, size: 34, color: Color(0xFF86EFAC)),
              const SizedBox(height: 8),
              Text(tr("BADILISHA PASSWORD"), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
              const SizedBox(height: 6),
              Text('Akaunti: ${user?.email ?? 'Haijaingia'}', style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 14),
              TextField(
                controller: oldPassword,
                obscureText: hideFields,
                onChanged: (_) => setState(() {
                  oldPasswordVerified = false;
                  newPassword.clear();
                  confirmPassword.clear();
                }),
                decoration: InputDecoration(labelText: tr("Hatua ya 1: Password ya zamani")),
              ),
              const SizedBox(height: 10),
              SizedBox(width: double.infinity, child: OutlinedButton.icon(
                onPressed: (saving || verifyingOldPassword || oldPasswordVerified) ? null : verifyOldPassword,
                icon: verifyingOldPassword
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.verified_user),
                label: Text(verifyingOldPassword ? 'INATHIBITISHA...' : oldPasswordVerified ? 'PASSWORD YA ZAMANI IMETHIBITISHWA' : 'THIBITISHA PASSWORD YA ZAMANI'),
              )),
              if (oldPasswordVerified) ...[
                const SizedBox(height: 14),
                const Divider(),
                Text(tr("Hatua ya 2: Weka password mpya"), style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF86EFAC))),
                const SizedBox(height: 10),
                TextField(controller: newPassword, obscureText: hideFields,
                  decoration: InputDecoration(labelText: tr("Password mpya (angalau herufi/namba 6)"))),
                const SizedBox(height: 10),
                TextField(controller: confirmPassword, obscureText: hideFields,
                  decoration: InputDecoration(labelText: tr("Rudia password mpya"))),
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
              ],
            ]),
          )),
          const SizedBox(height: 14),
          Padding(
            padding: EdgeInsets.all(10),
            child: Text(tr("Kumbuka: Password hii ni ya akaunti yako ya kuingia. PIN ya Admin ya Group ni tofauti na itaendelea kusimamiwa kwenye Usalama wa Group."),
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
        title: Text(tr("Ondoa mwanachama?")),
        content: Text(tr("Una uhakika unataka kumwondoa $memberLabel kwenye group hili?")),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(tr("Ghairi"))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr("ONDOA MWANACHAMA")),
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
        SnackBar(content: Text(tr("$memberLabel ameondolewa kwenye group."))),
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
        title: Text(tr("Futa mechi/tukio?")),
        content: Text(tr("Una uhakika unataka kufuta \"$matchLabel\"? Hatua hii haiwezi kurudishwa.")),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(tr("Ghairi"))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr("FUTA")),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await Supabase.instance.client.from('tournament_matches').delete().eq('id', matchId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("Mechi/tukio limefutwa."))),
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
        title: Text(tr("ADMIN DASHBOARD")),
        actions: [
          IconButton(
            tooltip: tr("Usalama wa akaunti / Badilisha password"),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AdminSecurityPage()),
            ),
            icon: const Icon(Icons.security),
          ),
          IconButton(
            tooltip: tr("Refresh"),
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
                    FilledButton.icon(onPressed: refreshDashboard, icon: const Icon(Icons.refresh), label: Text(tr("JARIBU TENA"))),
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
                        Text(tr("KARIBU KWENYE PANELI YA ADMIN"), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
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
                  label: Text(tr("SIMAMIA / UNDA MASHINDANO")),
                ),
                const SizedBox(height: 18),
                Text(tr("MATUKIO YA MASHINDANO"), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                if (tournaments.isEmpty)
                  Card(child: ListTile(leading: Icon(Icons.event_busy), title: Text(tr("Hakuna mashindano bado")), subtitle: Text(tr("Tumia kitufe hapo juu kuunda mashindano ya group hili."))))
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
                Text(tr("MECHI ZINAZOFUATA / MATUKIO"), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                if (matches.isEmpty)
                  Card(child: ListTile(leading: Icon(Icons.event_note), title: Text(tr("Hakuna mechi zilizopangwa")), subtitle: Text(tr("Mechi zitaonekana hapa zikishapangwa kwenye mashindano."))))
                else
                  ...matches.map((m) => Card(
                    child: ListTile(
                      leading: const Icon(Icons.sports_esports),
                      title: Text('${tournamentName(m['tournament_id'])} • ${m['round_name'] ?? 'Mechi'} #${m['match_number'] ?? ''}'),
                      subtitle: Text('Muda: ${m['scheduled_at'] ?? 'Bado haujapangwa'}\nHali: ${m['status'] ?? 'Inasubiri'} • Matokeo: ${m['score_a'] ?? '-'} : ${m['score_b'] ?? '-'}'),
                      isThreeLine: true,
                      trailing: IconButton(
                        tooltip: tr("Futa mechi/tukio"),
                        icon: const Icon(Icons.delete_outline, color: Color(0xFFEF4444)),
                        onPressed: () => deleteMatch(
                          m['id'].toString(),
                          '${tournamentName(m['tournament_id'])} • Mechi #${m['match_number'] ?? ''}',
                        ),
                      ),
                    ),
                  )),
                const SizedBox(height: 18),
                Text(tr("WANACHAMA WA GROUP"), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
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
                      trailing: memberRole == 'owner' ? Chip(label: Text(tr("OWNER"))) : IconButton(
                        tooltip: tr("Ondoa mwanachama"),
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
  bool loading = false;
  List<Map<String, dynamic>> groups = [];
  final Set<String> backingUpGroups = {};
  final Set<String> unlockedAdminGroups = {};

  @override
  void initState() { super.initState(); loadGroups(); }
  @override
  void dispose() {
    nameController.dispose(); descriptionController.dispose(); codeController.dispose(); super.dispose();
  }
  void message(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: CopyableMessage(value)));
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
  Future<void> createGroup() async {
    final name = nameController.text.trim();
    if (name.length < 3) { message('Jina la group liwe na herufi angalau 3.'); return; }
    setState(() => loading = true);
    try {
      await Supabase.instance.client.rpc('create_group', params: {
        'p_name': name, 'p_description': descriptionController.text.trim(),
      });
      nameController.clear(); descriptionController.clear();
      message('Group limeundwa! Wewe ni Admin/Owner.');
      await loadGroups();
    } on PostgrestException catch (e) { message('Imeshindikana kuunda group: ${e.message}'); }
    catch (e) { message('Hitilafu: $e'); }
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
        title: Text(tr("Ondoa mwanachama?")),
        content: Text(tr("Mwanachama huyu ataondolewa kwenye group hili.")),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr("Ghairi"))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr("Ondoa")),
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
        title: Text(tr("Ondoka kwenye group?")),
        content: SelectableText(tr("Utaondolewa kwenye \"$groupName\" na hutakuwa tena mwanachama. Unaweza kujiunga tena kwa Invite Code ikiwa group lipo wazi.")),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr("Ghairi"))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFF97316)),
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr("Ondoka")),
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
    // Keep the entire flow inside try/catch so a failed network/database
    // request always produces a visible message instead of a silent button.
    try {
      final confirm = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: Text(tr("Futa group lote?")),
          content: SelectableText(tr("Una uhakika unataka kufuta \"$groupName\"? Mashindano na taarifa zake zinazohusiana na group hili pia zinaweza kufutwa. Hatua hii haiwezi kurudishwa."),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(tr("Ghairi")),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(tr("Futa kabisa")),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted) return;

      await Supabase.instance.client.rpc(
        'delete_group',
        params: {'p_group_id': groupId},
      );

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
        title: Text(tr("Hamisha umiliki wa group?")),
        content: SelectableText(tr("Unahamisha umiliki wa \"$groupName\" kwa mwanachama huyu. Wewe utakuwa Admin badala ya Owner.")),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr("Ghairi"))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr("Hamisha umiliki"))),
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
    try {
      final verified = await _confirmCurrentAdminPassword(
        context,
        title: 'ADMIN SALAMA • $groupName',
        description: 'Ingiza password ya akaunti yako ya Admin ili kufungua dashboard ya group hili.',
      );
      if (verified == true && mounted) {
        message('Password imekubaliwa. Unafungua ukurasa wa Admin...');
        await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => GroupAdminDashboardPage(
            groupId: groupId,
            groupName: groupName,
          ),
        ));
      }
    } catch (e) {
      message('Imeshindikana kuthibitisha password: $e');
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
            title: Text(tr("Usalama wa Admin • $groupName")),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasPin) ...[
                    Text(tr("Tumia keyboard ya kawaida: unaweza kuweka herufi kubwa/ndogo, namba na alama. Angalau vibambo 6.")),
                    const SizedBox(height: 10),
                    TextField(
                      controller: oldPin,
                      obscureText: true,
                      keyboardType: TextInputType.visiblePassword,
                      enableSuggestions: false,
                      autocorrect: false,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(labelText: tr("PIN/Password ya sasa")),
                    ),
                    const SizedBox(height: 10),
                  ] else
                    Text(tr("Weka PIN au password ya kwanza ya Admin wa group hili.")),
                  TextField(
                    controller: newPin,
                    obscureText: true,
                    keyboardType: TextInputType.visiblePassword,
                    enableSuggestions: false,
                    autocorrect: false,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(labelText: tr("PIN/Password mpya (herufi, namba au alama 6+)")),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: confirmPin,
                    obscureText: true,
                    keyboardType: TextInputType.visiblePassword,
                    enableSuggestions: false,
                    autocorrect: false,
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(labelText: tr("Rudia PIN/Password mpya")),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.of(dialogContext).pop(false),
                child: Text(tr("Ghairi")),
              ),
              FilledButton(
                onPressed: saving ? null : () async {
                  if (newPin.text.trim().length < 6 ||
                      newPin.text != confirmPin.text ||
                      (hasPin && oldPin.text.isEmpty)) {
                    ScaffoldMessenger.of(dialogContext).showSnackBar(
                      SnackBar(content: Text(tr("PIN mpya lazima iwe na angalau herufi/namba 6 na zote mbili zifanane."))),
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
    final confirm = await showPassThroughDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr("Rejesha backup ya Group?")),
        content: Text(tr("Taarifa za backup zitaunganishwa kwenye database. Kama Group lilifutwa, litaundwa tena na wewe utakuwa Owner; roles za zamani za Admin hazitarejeshwa moja kwa moja.")),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr("Ghairi"))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr("Rejesha sasa"))),
        ],
      ),
    );
    if (confirm != true) return;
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
      await loadGroups();
    } on FunctionException catch (e) {
      message('Restore imeshindwa: ${e.details ?? e.reasonPhrase ?? e.toString()}');
    } catch (e) {
      message('Restore imeshindwa: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = supabaseReady && Supabase.instance.client.auth.currentUser != null;
    return Scaffold(
      appBar: AppBar(title: Text(tr("GROUPS ZANGU"))),
      body: !signedIn
        ? Padding(padding: EdgeInsets.all(18),
            child: EmptyState(message: 'Ingia kwenye akaunti kwanza ili kuunda au kujiunga na group.'))
        : ListView(padding: const EdgeInsets.all(16), children: [
          Text(tr("CREATE GROUP"), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
          const SizedBox(height: 10),
          TextField(controller: nameController, decoration: InputDecoration(labelText: tr("Jina la group"))),
          const SizedBox(height: 10),
          TextField(controller: descriptionController, maxLines: 2,
            decoration: InputDecoration(labelText: tr("Maelezo (si lazima)"))),
          const SizedBox(height: 10),
          FilledButton.icon(onPressed: loading ? null : createGroup,
            icon: const Icon(Icons.add_circle_outline), label: Text(tr("Create Group — kuwa Admin"))),
          const Divider(height: 30),
          Text(tr("JOIN GROUP"), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
          const SizedBox(height: 10),
          TextField(controller: codeController, textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(labelText: tr("Group Invite Code"), hintText: 'GRP-XXXXXXXX')),
          const SizedBox(height: 10),
          OutlinedButton.icon(onPressed: loading ? null : joinGroup,
            icon: const Icon(Icons.login), label: Text(tr("Join Group"))),
          const Divider(height: 30),
          SectionTitle(title: tr('BACKUP ZILIZOHIFADHIWA')),
          const SizedBox(height: 8),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: Supabase.instance.client.from('backup_export_requests')
              .select('id,created_at,restored_at,restore_count')
              .eq('requested_by', Supabase.instance.client.auth.currentUser!.id)
              .eq('scope', 'group')
              .eq('status', 'ready')
              .order('created_at', ascending: false)
              .limit(10),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator());
              }
              if (snapshot.hasError) {
                return Text('Backup history haijapatikana: ${snapshot.error}');
              }
              final backups = snapshot.data ?? [];
              if (backups.isEmpty) {
                return Text(tr("Hakuna backup za Group zilizohifadhiwa bado."),
                  style: TextStyle(color: Colors.white60));
              }
              return Column(children: backups.map((backup) => Card(
                child: ListTile(
                  leading: const Icon(Icons.backup, color: Color(0xFF86EFAC)),
                  title: Text('Backup • ${backup['created_at']?.toString().substring(0, 10) ?? ''}'),
                  subtitle: Text('Marejesho: ${backup['restore_count'] ?? 0}'),
                  trailing: FilledButton.tonal(
                    onPressed: () => restoreGroupBackup(backup['id'].toString()),
                    child: Text(tr("REJESHA")),
                  ),
                ),
              )).toList());
            },
          ),
          const Divider(height: 28),
          SectionTitle(title: tr('GROUPS ULIZOJIUNGA')),
          const SizedBox(height: 10),
          if (loading) const Center(child: CircularProgressIndicator()),
          if (!loading && groups.isEmpty) EmptyState(message: tr('Bado hujaunda au kujiunga na group.')),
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
                      child: SelectableText('Invite Code: ${group['invite_code'] ?? ''}'),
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
                          label: Text(tr("WEKA / BADILI PIN YA ADMIN (OWNER)")),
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
                          label: Text(tr("INGIA ADMIN • WEKA PIN")),
                        ),
                      ),
                    ),
                  if (isAdmin && unlockedAdminGroups.contains(groupId))
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: OutlinedButton.icon(
                        onPressed: () => setState(() => unlockedAdminGroups.remove(groupId)),
                        icon: const Icon(Icons.lock),
                        label: Text(tr("FUNGA ADMIN")),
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
                          return Padding(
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
                                title: Text(tr("Wachezaji waliojisajili kwenye group")),
                                subtitle: Text('${members.length} wanachama'),
                                trailing: Text('${members.length}',
                                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                              ),
                            ),
                            Padding(
                              padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                              child: Text(tr("ORODHA YA WANACHAMA"),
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
                                    tooltip: tr("Simamia mwanachama"),
                                    onSelected: (action) {
                                      if (action == 'promote') setGroupAdmin(groupId, memberId, true);
                                      if (action == 'demote') setGroupAdmin(groupId, memberId, false);
                                      if (action == 'transfer') transferOwnership(
                                        groupId, memberId, group['name']?.toString() ?? 'Group');
                                      if (action == 'remove') removeMember(groupId, memberId);
                                    },
                                    itemBuilder: (_) => [
                                      if (memberRole == 'player')
                                        PopupMenuItem(value: 'promote', child: Text(tr("Mteue Admin"))),
                                      if (memberRole == 'admin')
                                        PopupMenuItem(value: 'demote', child: Text(tr("Mshushe kuwa Player"))),
                                      PopupMenuItem(value: 'transfer', child: Text(tr("Hamisha umiliki hapa"))),
                                      if (memberRole != 'owner')
                                        PopupMenuItem(value: 'remove', child: Text(tr("Ondoa kwenye group"))),
                                    ],
                                  )
                                : canRemove ? IconButton(
                                    tooltip: tr("Ondoa mwanachama"),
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
                          label: Text(tr("LEAVE GROUP"), style: TextStyle(color: Color(0xFFF97316))),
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
                          label: Text(tr("FUTA GROUP ZIMA"), style: TextStyle(color: Color(0xFFEF4444))),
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
  @override
  void initState() {
    super.initState();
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

  Future<void> sendPasswordReset() async {
    final email = emailController.text.trim();
    if (!email.contains('@') || !email.contains('.')) {
      showMessage('Weka email yako kwanza ili tutume link ya kubadilisha password.');
      return;
    }
    setState(() => loading = true);
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(
        email,
        redirectTo: Uri.base.origin + Uri.base.path,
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
          title: Text(tr("Weka password mpya")),
          content: TextField(
            controller: controller,
            obscureText: true,
            decoration: InputDecoration(
              labelText: tr("Password mpya"),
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
              child: Text(tr("Hifadhi password")),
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
      final url = Supabase.instance.client.storage.from('game-assets').getPublicUrl(path);
      if (mounted) setState(() => avatarUrl = url);
      showMessage('Picha imehifadhiwa kwenye cloud.');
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

  @override
  Widget build(BuildContext context) {
    final user = supabaseReady ? Supabase.instance.client.auth.currentUser : null;
    return Scaffold(
      appBar: AppBar(title: Text(tr("Akaunti"))),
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
              label: Text(tr("Groups zangu / Create Group")),
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: () async {
                await Supabase.instance.client.auth.signOut();
                if (mounted) setState(() {});
              },
              child: Text(tr("Toka kwenye akaunti")),
            ),
          ] else ...[
            Text(isSignUp ? 'Fungua akaunti' : 'Ingia kwenye akaunti',
              style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            Text(tr("Akaunti moja kwa mashindano, timu na Match Rooms.")),
            const SizedBox(height: 20),
            if (isSignUp) ...[
              TextField(controller: nameController, decoration: InputDecoration(labelText: tr("Jina la mchezaji"))),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(labelText: tr("Email")),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: passwordController,
              obscureText: hidePassword,
              decoration: InputDecoration(
                labelText: tr("Password"),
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
            TextButton(
              onPressed: () => setState(() => isSignUp = !isSignUp),
              child: Text(isSignUp ? 'Tayari una akaunti? Ingia' : 'Huna akaunti? Jisajili'),
            ),
            if (!isSignUp)
              TextButton(
                onPressed: loading ? null : sendPasswordReset,
                child: Text(tr("Umesahau password? / Forgot Password")),
              ),
            if (!supabaseReady)
              Text(tr("Muunganisho wa Supabase utawashwa baada ya kuweka Publishable Key salama wakati wa build."),
                style: TextStyle(color: Color(0xFFFDE68A), fontSize: 12)),
          ],
        ],
      ),
    );
  }
}