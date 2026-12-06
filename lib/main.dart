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
            title: const Text('Weka password mpya'),
            content: TextField(
              controller: controller,
              obscureText: true,
              decoration: InputDecoration(
                labelText: 'Password mpya',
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
                    _showGlobalAuthMessage('Password imebadilishwa kikamilifu. Sasa unaweza kuingia.');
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

class KickOffWinsApp extends StatelessWidget {
  const KickOffWinsApp({super.key});

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF16A34A);
    return MaterialApp(
      navigatorKey: appNavigatorKey,
      builder: (context, child) {
        if (_pendingPasswordRecovery) _openPasswordRecoveryDialog();
        // Allow users to select and copy text throughout the app.
        // TextField keeps Flutter's native cut/copy/paste controls enabled.
        return SelectionArea(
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
          IconButton(
            tooltip: 'Akaunti',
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
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Nyumbani'),
          NavigationDestination(icon: Icon(Icons.emoji_events_outlined), selectedIcon: Icon(Icons.emoji_events), label: 'Mashindano'),
          NavigationDestination(icon: Icon(Icons.meeting_room_outlined), selectedIcon: Icon(Icons.meeting_room), label: 'Match Rooms'),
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
        const SizedBox(height: 24),
        const SectionTitle(title: 'CHAGUA MCHEZO'),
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
        const SectionTitle(title: 'VIPENGELE VIKUU'),
        const SizedBox(height: 10),
        const FeatureTile(icon: Icons.groups_2, title: 'Solo, Duo na Squad', subtitle: 'Cheza mwenyewe au kwa timu.'),
        const FeatureTile(icon: Icons.meeting_room, title: 'Match Rooms na Invite Codes', subtitle: 'Jiunge kwenye chumba kwa kutumia code.'),
        const FeatureTile(icon: Icons.chat_bubble_outline, title: 'Live Chat na Voice Rooms', subtitle: 'Wasiliana na washiriki wa chumba chako.'),
        const FeatureTile(icon: Icons.leaderboard, title: 'Matokeo na Rankings', subtitle: 'Fuatilia nafasi na maendeleo ya mashindano.'),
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
        .select('id,title,game,status,format,game_mode,team_size,match_duration_minutes,entry_fee_tzs,join_code,created_at,group_id')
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
    final item = await Supabase.instance.client.from('tournaments')
        .select('group_id').eq('id', tournamentId).maybeSingle();
    final groupId = item?['group_id']?.toString();
    if (groupId == null || !adminGroupIds.contains(groupId)) {
      showTournamentMessage('Ni Owner/Admin wa group husika pekee anayeruhusiwa kufuta mashindano.');
      return;
    }
    try {
      // Keep the financial audit trail: tournaments with payment records cannot be deleted.
      final paymentRows = await Supabase.instance.client.from('tournament_payments')
          .select('id').eq('tournament_id', tournamentId).limit(1);
      if (paymentRows.isNotEmpty) {
        showTournamentMessage('Mashindano haya yana rekodi za malipo. Hatuwezi kuyafuta ili kulinda historia ya malipo.');
        return;
      }
      final confirm = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Futa mashindano?'),
          content: Text('Una uhakika unataka kufuta "$title"? Mechi, usajili na taarifa zinazohusiana nazo zitafutwa.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Ghairi')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('FUTA MASHINDANO'),
            ),
          ],
        ),
      );
      if (confirm != true) return;
      await Supabase.instance.client.from('tournaments').delete().eq('id', tournamentId);
      showTournamentMessage('Mashindano yamefutwa.');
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

      // Check existing registration first. Returning players must enter Match Room
      // without attempting another insert or being blocked by a closed tournament.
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
      final fee = (tournament['entry_fee_tzs'] as num?)?.toInt() ?? 0;
      // The tournament creator can register without paying their own entry fee.
      final isCreator = tournament['created_by']?.toString() == user.id;
      if (fee > 0 && !isCreator) {
        final paid = await Supabase.instance.client.from('payment_intents')
          .select('id').eq('tournament_id', tournamentId)
          .eq('user_id', user.id).eq('status', 'paid').limit(1).maybeSingle();
        if (paid == null) {
          final paymentCompleted = await startTournamentPayment(tournamentId, tournamentTitle, fee);
          if (!paymentCompleted) return;
          final confirmed = await Supabase.instance.client.from('payment_intents')
            .select('id').eq('tournament_id', tournamentId)
            .eq('user_id', user.id).eq('status', 'paid').limit(1).maybeSingle();
          if (confirmed == null) {
            showTournamentMessage('Malipo bado hayajathibitishwa. Jaribu kukagua hali ya malipo tena.');
            return;
          }
        }
      }
      await Supabase.instance.client.from('tournament_registrations').insert({
        'tournament_id': tournamentId,
        'player_id': user.id,
      });
      openTournamentMatchRoom(tournamentId, tournamentTitle);
    } on PostgrestException catch (error) {
      // A duplicate insert can happen if two requests arrive together.
      final message = error.message.toLowerCase();
      if (error.code == '23505' ||
          message.contains('tayari umejiandikisha') ||
          message.contains('already registered') ||
          message.contains('umejiandikisha')) {
        openTournamentMatchRoom(tournamentId, tournamentTitle);
      } else {
        showTournamentMessage('Usajili umeshindikana: ${error.message}');
      }
    } catch (error) {
      showTournamentMessage('Hitilafu ya usajili: ${error}');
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
                  decoration: const InputDecoration(
                    labelText: 'Invite code',
                    hintText: 'KWG-XXXXXXXX',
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
                              label: const Text('JIUNGE / FUNGUA MATCH ROOM'),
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
    if (method == 'mpesa' && !RegExp(r'^255\\d{9}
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

  @override
  void initState() {
    super.initState();
    matchRows = loadMatches();
    playerCount = loadPlayerCount();
    teams = loadTeams();
    checkAdmin();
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
      final t = await Supabase.instance.client.from('tournaments')
        .select('created_by').eq('id', widget.tournamentId).single();
      final user = Supabase.instance.client.auth.currentUser;
      // Only the account that created this tournament can manage its fixtures/results.
      isAdmin = user != null && t['created_by']?.toString() == user.id;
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
        .eq('created_by', user.id)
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
      showMessage('Ni aliyeunda mashindano pekee anayeruhusiwa.');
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
      showMessage('Ni aliyeunda mashindano pekee anayeruhusiwa.');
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
          TextField(controller: round, decoration: const InputDecoration(labelText: 'Round / Hatua')),
          const SizedBox(height: 8),
          TextField(controller: number, keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Namba ya mechi')),
          const SizedBox(height: 8),
          DropdownButtonFormField<String?>(
            value: teamA, decoration: const InputDecoration(labelText: 'Timu A'),
            items: [const DropdownMenuItem<String?>(value: null, child: Text('Haijachaguliwa')),
              ...teamRows.map((t) => DropdownMenuItem<String?>(value: t['id'].toString(), child: Text(t['name'].toString())))],
            onChanged: (v) => setDialog(() => teamA = v)),
          const SizedBox(height: 8),
          DropdownButtonFormField<String?>(
            value: teamB, decoration: const InputDecoration(labelText: 'Timu B'),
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
            value: status, decoration: const InputDecoration(labelText: 'Hali'),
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
              decoration: const InputDecoration(labelText: 'Score A'))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: scoreB, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Score B'))),
          ]),
          const SizedBox(height: 8),
          TextField(controller: notes, maxLength: 1000, minLines: 2, maxLines: 3,
            decoration: const InputDecoration(labelText: 'Maelezo (hiari)')),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Ghairi')),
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
          }, child: const Text('HIFADHI')),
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
      showMessage('Ni aliyeunda mashindano pekee anayeruhusiwa.');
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
      await Supabase.instance.client.from('tournament_matches').delete().eq('id', id);
      await refreshRoom();
      showMessage('Mechi imefutwa.');
    } catch (e) { showMessage('Imeshindikana kufuta: ' + e.toString()); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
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
                decoration: const InputDecoration(labelText: 'Aina ya tatizo'),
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
                decoration: const InputDecoration(labelText: 'Player ID (si lazima)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descriptionController,
                minLines: 3,
                maxLines: 5,
                decoration: const InputDecoration(labelText: 'Eleza kilichotokea (herufi 10+)'),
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
          decoration: const InputDecoration(
            labelText: 'Andika hatua au maelezo (si lazima)',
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
        const SectionTitle(title: 'LEADERBOARD / RANKINGS'),
        const SizedBox(height: 8),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: rankings,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
            if (snapshot.hasError) return EmptyState(message: 'Rankings hazijapatikana: ${snapshot.error}');
            final rows = snapshot.data ?? [];
            if (rows.isEmpty) return const EmptyState(message: 'Bado hakuna matokeo yaliyowekwa.');
            return Card(child: Column(children: [
              const ListTile(title: Text('Timu', style: TextStyle(fontWeight: FontWeight.bold)),
                trailing: Text('PTS', style: TextStyle(fontWeight: FontWeight.bold))),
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
        const SectionTitle(title: 'MATCH TIMER'),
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
          const Expanded(child: SectionTitle(title: 'PLAYER REPORTS')),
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
            const Text('TENGENEZA MASHINDANO',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: selectedGroupId,
              decoration: const InputDecoration(labelText: 'Group unayosimamia'),
              items: widget.adminGroups.map((g) => DropdownMenuItem<String>(
                value: g['group_id'].toString(),
                child: Text((g['groups'] as Map?)?['name']?.toString() ?? 'Group'),
              )).toList(),
              onChanged: saving ? null : (v) => setState(() => selectedGroupId = v),
            ),
            const SizedBox(height: 12),
            TextField(controller: titleController,
              decoration: const InputDecoration(labelText: 'Jina la mashindano')),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: game,
              decoration: const InputDecoration(labelText: 'Mchezo'),
              items: const ['PUBG Mobile', 'Free Fire', 'Call of Duty', 'eFootball']
                  .map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
              onChanged: saving ? null : (v) => setState(() => game = v ?? game),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: mode,
              decoration: const InputDecoration(labelText: 'Aina ya mchezo'),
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
              decoration: const InputDecoration(labelText: 'Mpangilio wa mashindano'),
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
              decoration: const InputDecoration(labelText: 'Muda wa mechi (dakika 1–240)'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: entryFeeController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Ada ya kujiunga (TSh 0 = bure)'),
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
      await Supabase.instance.client.from('tournament_matches').delete().eq('id', matchId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mechi/tukio limefutwa.')),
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
        content: SelectableText('Utaondolewa kwenye "$groupName" na hutakuwa tena mwanachama. Unaweza kujiunga tena kwa Invite Code ikiwa group lipo wazi.'),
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
    // Keep the entire flow inside try/catch so a failed network/database
    // request always produces a visible message instead of a silent button.
    try {
      final confirm = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Futa group lote?'),
          content: SelectableText(
            'Una uhakika unataka kufuta "$groupName"? Mashindano na taarifa zake zinazohusiana na group hili pia zinaweza kufutwa. Hatua hii haiwezi kurudishwa.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Ghairi'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Futa kabisa'),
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
        title: const Text('Hamisha umiliki wa group?'),
        content: SelectableText('Unahamisha umiliki wa "$groupName" kwa mwanachama huyu. Wewe utakuwa Admin badala ya Owner.'),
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
    final pinController = TextEditingController();
    var checking = false;
    String? dialogError;
    try {
      final hasPin = await client.rpc('has_group_admin_pin', params: {
        'p_group_id': groupId,
      }) as bool;
      if (!hasPin) {
        message('Owner bado hajaweka PIN ya Admin. Mwambie Owner aweke PIN kwanza.');
        return;
      }

      final verified = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, updateDialog) => AlertDialog(
            title: Text('Admin salama • $groupName'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: pinController,
                  autofocus: true,
                  obscureText: true,
                  enabled: !checking,
                  onChanged: (_) => updateDialog(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Ingiza PIN/Password ya Admin',
                  ),
                  onSubmitted: (_) async {
                    if (checking || pinController.text.isEmpty) return;
                    updateDialog(() { checking = true; dialogError = null; });
                    try {
                      final valid = await client.rpc('verify_group_admin_pin', params: {
                        'p_group_id': groupId,
                        'p_pin': pinController.text,
                      }) as bool;
                      if (!dialogContext.mounted) return;
                      if (valid) {
                        Navigator.of(dialogContext).pop(true);
                      } else {
                        updateDialog(() { checking = false; dialogError = 'PIN/Password si sahihi.'; });
                      }
                    } catch (e) {
                      if (dialogContext.mounted) {
                        updateDialog(() { checking = false; dialogError = 'Kosa la uthibitisho: $e'; });
                      }
                    }
                  },
                ),
                if (dialogError != null) ...[
                  const SizedBox(height: 10),
                  Text(dialogError!, style: const TextStyle(color: Colors.red)),
                ],
                if (checking) ...[
                  const SizedBox(height: 12),
                  const Center(child: CircularProgressIndicator()),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: checking ? null : () => Navigator.of(dialogContext).pop(false),
                child: const Text('GHAIRI'),
              ),
              FilledButton(
                onPressed: checking || pinController.text.isEmpty ? null : () async {
                  updateDialog(() { checking = true; dialogError = null; });
                  try {
                    final valid = await client.rpc('verify_group_admin_pin', params: {
                      'p_group_id': groupId,
                      'p_pin': pinController.text,
                    }) as bool;
                    if (!dialogContext.mounted) return;
                    if (valid) {
                      Navigator.of(dialogContext).pop(true);
                    } else {
                      updateDialog(() { checking = false; dialogError = 'PIN/Password si sahihi.'; });
                    }
                  } catch (e) {
                    if (dialogContext.mounted) {
                      updateDialog(() { checking = false; dialogError = 'Kosa la uthibitisho: $e'; });
                    }
                  }
                },
                child: Text(checking ? 'INATHIBITISHA...' : 'FUNGUA ADMIN'),
              ),
            ],
          ),
        ),
      );

      if (verified == true && mounted) {
        message('PIN imekubaliwa. Unafungua ukurasa wa Admin...');
        await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => GroupAdminDashboardPage(
            groupId: groupId,
            groupName: groupName,
          ),
        ));
      }
    } catch (e) {
      message('Imeshindikana kuthibitisha PIN: $e');
    } finally {
      pinController.dispose();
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
                    const Text('Thibitisha PIN/Password ya sasa kabla ya kubadilisha.'),
                    const SizedBox(height: 10),
                    TextField(
                      controller: oldPin,
                      obscureText: true,
                      decoration: const InputDecoration(labelText: 'PIN/Password ya sasa'),
                    ),
                    const SizedBox(height: 10),
                  ] else
                    const Text('Weka PIN au password ya kwanza ya Admin wa group hili.'),
                  TextField(
                    controller: newPin,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'PIN/Password mpya (angalau 6)'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: confirmPin,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Rudia PIN/Password mpya'),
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
    final confirm = await showPassThroughDialog<bool>(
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
      appBar: AppBar(title: const Text('GROUPS ZANGU')),
      body: !signedIn
        ? const Padding(padding: EdgeInsets.all(18),
            child: EmptyState(message: 'Ingia kwenye akaunti kwanza ili kuunda au kujiunga na group.'))
        : ListView(padding: const EdgeInsets.all(16), children: [
          const Text('CREATE GROUP', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
          const SizedBox(height: 10),
          TextField(controller: nameController, decoration: const InputDecoration(labelText: 'Jina la group')),
          const SizedBox(height: 10),
          TextField(controller: descriptionController, maxLines: 2,
            decoration: const InputDecoration(labelText: 'Maelezo (si lazima)')),
          const SizedBox(height: 10),
          FilledButton.icon(onPressed: loading ? null : createGroup,
            icon: const Icon(Icons.add_circle_outline), label: const Text('Create Group — kuwa Admin')),
          const Divider(height: 30),
          const Text('JOIN GROUP', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
          const SizedBox(height: 10),
          TextField(controller: codeController, textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'Group Invite Code', hintText: 'GRP-XXXXXXXX')),
          const SizedBox(height: 10),
          OutlinedButton.icon(onPressed: loading ? null : joinGroup,
            icon: const Icon(Icons.login), label: const Text('Join Group')),
          const Divider(height: 30),
          const SectionTitle(title: 'BACKUP ZILIZOHIFADHIWA'),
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
                child: ListTile(
                  leading: const Icon(Icons.backup, color: Color(0xFF86EFAC)),
                  title: Text('Backup • ${backup['created_at']?.toString().substring(0, 10) ?? ''}'),
                  subtitle: Text('Marejesho: ${backup['restore_count'] ?? 0}'),
                  trailing: FilledButton.tonal(
                    onPressed: () => restoreGroupBackup(backup['id'].toString()),
                    child: const Text('REJESHA'),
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
          title: const Text('Weka password mpya'),
          content: TextField(
            controller: controller,
            obscureText: true,
            decoration: InputDecoration(
              labelText: 'Password mpya',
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
            const SizedBox(height: 10),
            FilledButton(
              onPressed: () async {
                await Supabase.instance.client.auth.signOut();
                if (mounted) setState(() {});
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
              TextField(controller: nameController, decoration: const InputDecoration(labelText: 'Jina la mchezaji')),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: passwordController,
              obscureText: hidePassword,
              decoration: InputDecoration(
                labelText: 'Password',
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
}).hasMatch(phoneController.text.trim())) {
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
      if (checkout != null && checkout.isNotEmpty) {
        final uri = Uri.tryParse(checkout);
        if (uri != null) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      }
      if (!mounted) return;
      setState(() => statusMessage = method == 'mpesa'
          ? 'Ombi limetumwa kwenye simu yako. Thibitisha malipo kwenye simu, kisha mfumo utakagua hali yake.'
          : 'Ukurasa wa malipo umefunguliwa. Kamilisha malipo kisha urudi hapa.');
      if (paymentId != null && paymentId!.isNotEmpty) {
        statusTimer?.cancel();
        statusTimer = Timer.periodic(const Duration(seconds: 5), (_) => refreshPaymentStatus());
        await refreshPaymentStatus();
      }
    } on FunctionException catch (e) {
      if (mounted) setState(() => statusMessage = 'Malipo yameshindwa: ${e.details ?? e.reasonPhrase ?? e.toString()}');
    } catch (e) {
      if (mounted) setState(() => statusMessage = 'Malipo yameshindwa: $e');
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
        setState(() => statusMessage = 'Malipo hayajakamilika ($currentStatus). Unaweza kujaribu tena.');
      } else {
        setState(() => statusMessage = 'Bado tunasubiri uthibitisho wa malipo ($currentStatus).');
      }
    } catch (e) {
      if (mounted) setState(() => statusMessage = 'Imeshindikana kukagua malipo: $e');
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
                      'TSh ${widget.amountTzs}',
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
              decoration: const InputDecoration(labelText: 'Njia ya malipo', border: OutlineInputBorder()),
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
                decoration: const InputDecoration(
                  labelText: 'Namba ya simu ya kulipia',
                  hintText: '255712345678',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: submitting || paid || paymentId != null ? null : startPayment,
              icon: submitting
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.lock),
              label: Text(submitting ? 'INAANDAA...' : 'ENDELEA KULIPA'),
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

  @override
  void initState() {
    super.initState();
    matchRows = loadMatches();
    playerCount = loadPlayerCount();
    teams = loadTeams();
    checkAdmin();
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
      final t = await Supabase.instance.client.from('tournaments')
        .select('created_by').eq('id', widget.tournamentId).single();
      final user = Supabase.instance.client.auth.currentUser;
      // Only the account that created this tournament can manage its fixtures/results.
      isAdmin = user != null && t['created_by']?.toString() == user.id;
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
        .eq('created_by', user.id)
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
      showMessage('Ni aliyeunda mashindano pekee anayeruhusiwa.');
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
      showMessage('Ni aliyeunda mashindano pekee anayeruhusiwa.');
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
          TextField(controller: round, decoration: const InputDecoration(labelText: 'Round / Hatua')),
          const SizedBox(height: 8),
          TextField(controller: number, keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Namba ya mechi')),
          const SizedBox(height: 8),
          DropdownButtonFormField<String?>(
            value: teamA, decoration: const InputDecoration(labelText: 'Timu A'),
            items: [const DropdownMenuItem<String?>(value: null, child: Text('Haijachaguliwa')),
              ...teamRows.map((t) => DropdownMenuItem<String?>(value: t['id'].toString(), child: Text(t['name'].toString())))],
            onChanged: (v) => setDialog(() => teamA = v)),
          const SizedBox(height: 8),
          DropdownButtonFormField<String?>(
            value: teamB, decoration: const InputDecoration(labelText: 'Timu B'),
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
            value: status, decoration: const InputDecoration(labelText: 'Hali'),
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
              decoration: const InputDecoration(labelText: 'Score A'))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: scoreB, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Score B'))),
          ]),
          const SizedBox(height: 8),
          TextField(controller: notes, maxLength: 1000, minLines: 2, maxLines: 3,
            decoration: const InputDecoration(labelText: 'Maelezo (hiari)')),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Ghairi')),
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
          }, child: const Text('HIFADHI')),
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
      showMessage('Ni aliyeunda mashindano pekee anayeruhusiwa.');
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
      await Supabase.instance.client.from('tournament_matches').delete().eq('id', id);
      await refreshRoom();
      showMessage('Mechi imefutwa.');
    } catch (e) { showMessage('Imeshindikana kufuta: ' + e.toString()); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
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
                decoration: const InputDecoration(labelText: 'Aina ya tatizo'),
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
                decoration: const InputDecoration(labelText: 'Player ID (si lazima)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descriptionController,
                minLines: 3,
                maxLines: 5,
                decoration: const InputDecoration(labelText: 'Eleza kilichotokea (herufi 10+)'),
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
          decoration: const InputDecoration(
            labelText: 'Andika hatua au maelezo (si lazima)',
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
        const SectionTitle(title: 'LEADERBOARD / RANKINGS'),
        const SizedBox(height: 8),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: rankings,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
            if (snapshot.hasError) return EmptyState(message: 'Rankings hazijapatikana: ${snapshot.error}');
            final rows = snapshot.data ?? [];
            if (rows.isEmpty) return const EmptyState(message: 'Bado hakuna matokeo yaliyowekwa.');
            return Card(child: Column(children: [
              const ListTile(title: Text('Timu', style: TextStyle(fontWeight: FontWeight.bold)),
                trailing: Text('PTS', style: TextStyle(fontWeight: FontWeight.bold))),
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
        const SectionTitle(title: 'MATCH TIMER'),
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
          const Expanded(child: SectionTitle(title: 'PLAYER REPORTS')),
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
            const Text('TENGENEZA MASHINDANO',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: selectedGroupId,
              decoration: const InputDecoration(labelText: 'Group unayosimamia'),
              items: widget.adminGroups.map((g) => DropdownMenuItem<String>(
                value: g['group_id'].toString(),
                child: Text((g['groups'] as Map?)?['name']?.toString() ?? 'Group'),
              )).toList(),
              onChanged: saving ? null : (v) => setState(() => selectedGroupId = v),
            ),
            const SizedBox(height: 12),
            TextField(controller: titleController,
              decoration: const InputDecoration(labelText: 'Jina la mashindano')),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: game,
              decoration: const InputDecoration(labelText: 'Mchezo'),
              items: const ['PUBG Mobile', 'Free Fire', 'Call of Duty', 'eFootball']
                  .map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
              onChanged: saving ? null : (v) => setState(() => game = v ?? game),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: mode,
              decoration: const InputDecoration(labelText: 'Aina ya mchezo'),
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
              decoration: const InputDecoration(labelText: 'Mpangilio wa mashindano'),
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
              decoration: const InputDecoration(labelText: 'Muda wa mechi (dakika 1–240)'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: entryFeeController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Ada ya kujiunga (TSh 0 = bure)'),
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
      await Supabase.instance.client.from('tournament_matches').delete().eq('id', matchId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mechi/tukio limefutwa.')),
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
        content: SelectableText('Utaondolewa kwenye "$groupName" na hutakuwa tena mwanachama. Unaweza kujiunga tena kwa Invite Code ikiwa group lipo wazi.'),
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
    // Keep the entire flow inside try/catch so a failed network/database
    // request always produces a visible message instead of a silent button.
    try {
      final confirm = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Futa group lote?'),
          content: SelectableText(
            'Una uhakika unataka kufuta "$groupName"? Mashindano na taarifa zake zinazohusiana na group hili pia zinaweza kufutwa. Hatua hii haiwezi kurudishwa.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Ghairi'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Futa kabisa'),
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
        title: const Text('Hamisha umiliki wa group?'),
        content: SelectableText('Unahamisha umiliki wa "$groupName" kwa mwanachama huyu. Wewe utakuwa Admin badala ya Owner.'),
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
    final pinController = TextEditingController();
    var checking = false;
    String? dialogError;
    try {
      final hasPin = await client.rpc('has_group_admin_pin', params: {
        'p_group_id': groupId,
      }) as bool;
      if (!hasPin) {
        message('Owner bado hajaweka PIN ya Admin. Mwambie Owner aweke PIN kwanza.');
        return;
      }

      final verified = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, updateDialog) => AlertDialog(
            title: Text('Admin salama • $groupName'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: pinController,
                  autofocus: true,
                  obscureText: true,
                  enabled: !checking,
                  onChanged: (_) => updateDialog(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Ingiza PIN/Password ya Admin',
                  ),
                  onSubmitted: (_) async {
                    if (checking || pinController.text.isEmpty) return;
                    updateDialog(() { checking = true; dialogError = null; });
                    try {
                      final valid = await client.rpc('verify_group_admin_pin', params: {
                        'p_group_id': groupId,
                        'p_pin': pinController.text,
                      }) as bool;
                      if (!dialogContext.mounted) return;
                      if (valid) {
                        Navigator.of(dialogContext).pop(true);
                      } else {
                        updateDialog(() { checking = false; dialogError = 'PIN/Password si sahihi.'; });
                      }
                    } catch (e) {
                      if (dialogContext.mounted) {
                        updateDialog(() { checking = false; dialogError = 'Kosa la uthibitisho: $e'; });
                      }
                    }
                  },
                ),
                if (dialogError != null) ...[
                  const SizedBox(height: 10),
                  Text(dialogError!, style: const TextStyle(color: Colors.red)),
                ],
                if (checking) ...[
                  const SizedBox(height: 12),
                  const Center(child: CircularProgressIndicator()),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: checking ? null : () => Navigator.of(dialogContext).pop(false),
                child: const Text('GHAIRI'),
              ),
              FilledButton(
                onPressed: checking || pinController.text.isEmpty ? null : () async {
                  updateDialog(() { checking = true; dialogError = null; });
                  try {
                    final valid = await client.rpc('verify_group_admin_pin', params: {
                      'p_group_id': groupId,
                      'p_pin': pinController.text,
                    }) as bool;
                    if (!dialogContext.mounted) return;
                    if (valid) {
                      Navigator.of(dialogContext).pop(true);
                    } else {
                      updateDialog(() { checking = false; dialogError = 'PIN/Password si sahihi.'; });
                    }
                  } catch (e) {
                    if (dialogContext.mounted) {
                      updateDialog(() { checking = false; dialogError = 'Kosa la uthibitisho: $e'; });
                    }
                  }
                },
                child: Text(checking ? 'INATHIBITISHA...' : 'FUNGUA ADMIN'),
              ),
            ],
          ),
        ),
      );

      if (verified == true && mounted) {
        message('PIN imekubaliwa. Unafungua ukurasa wa Admin...');
        await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => GroupAdminDashboardPage(
            groupId: groupId,
            groupName: groupName,
          ),
        ));
      }
    } catch (e) {
      message('Imeshindikana kuthibitisha PIN: $e');
    } finally {
      pinController.dispose();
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
                    const Text('Thibitisha PIN/Password ya sasa kabla ya kubadilisha.'),
                    const SizedBox(height: 10),
                    TextField(
                      controller: oldPin,
                      obscureText: true,
                      decoration: const InputDecoration(labelText: 'PIN/Password ya sasa'),
                    ),
                    const SizedBox(height: 10),
                  ] else
                    const Text('Weka PIN au password ya kwanza ya Admin wa group hili.'),
                  TextField(
                    controller: newPin,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'PIN/Password mpya (angalau 6)'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: confirmPin,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Rudia PIN/Password mpya'),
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
    final confirm = await showPassThroughDialog<bool>(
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
      appBar: AppBar(title: const Text('GROUPS ZANGU')),
      body: !signedIn
        ? const Padding(padding: EdgeInsets.all(18),
            child: EmptyState(message: 'Ingia kwenye akaunti kwanza ili kuunda au kujiunga na group.'))
        : ListView(padding: const EdgeInsets.all(16), children: [
          const Text('CREATE GROUP', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
          const SizedBox(height: 10),
          TextField(controller: nameController, decoration: const InputDecoration(labelText: 'Jina la group')),
          const SizedBox(height: 10),
          TextField(controller: descriptionController, maxLines: 2,
            decoration: const InputDecoration(labelText: 'Maelezo (si lazima)')),
          const SizedBox(height: 10),
          FilledButton.icon(onPressed: loading ? null : createGroup,
            icon: const Icon(Icons.add_circle_outline), label: const Text('Create Group — kuwa Admin')),
          const Divider(height: 30),
          const Text('JOIN GROUP', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
          const SizedBox(height: 10),
          TextField(controller: codeController, textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'Group Invite Code', hintText: 'GRP-XXXXXXXX')),
          const SizedBox(height: 10),
          OutlinedButton.icon(onPressed: loading ? null : joinGroup,
            icon: const Icon(Icons.login), label: const Text('Join Group')),
          const Divider(height: 30),
          const SectionTitle(title: 'BACKUP ZILIZOHIFADHIWA'),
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
                child: ListTile(
                  leading: const Icon(Icons.backup, color: Color(0xFF86EFAC)),
                  title: Text('Backup • ${backup['created_at']?.toString().substring(0, 10) ?? ''}'),
                  subtitle: Text('Marejesho: ${backup['restore_count'] ?? 0}'),
                  trailing: FilledButton.tonal(
                    onPressed: () => restoreGroupBackup(backup['id'].toString()),
                    child: const Text('REJESHA'),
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
          title: const Text('Weka password mpya'),
          content: TextField(
            controller: controller,
            obscureText: true,
            decoration: InputDecoration(
              labelText: 'Password mpya',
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
            const SizedBox(height: 10),
            FilledButton(
              onPressed: () async {
                await Supabase.instance.client.auth.signOut();
                if (mounted) setState(() {});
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
              TextField(controller: nameController, decoration: const InputDecoration(labelText: 'Jina la mchezaji')),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: passwordController,
              obscureText: hidePassword,
              decoration: InputDecoration(
                labelText: 'Password',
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