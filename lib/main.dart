import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const String supabaseUrl = 'https://mljecunjrfgicasyhwac.supabase.co';
const String supabasePublishableKey = String.fromEnvironment(
  'SUPABASE_PUBLISHABLE_KEY',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (supabasePublishableKey.isNotEmpty) {
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabasePublishableKey,
    );
  }

  runApp(const KickOffWinsApp());
}

bool get supabaseReady => supabasePublishableKey.isNotEmpty;

class KickOffWinsApp extends StatelessWidget {
  const KickOffWinsApp({super.key});

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF16A34A);
    return MaterialApp(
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

  @override
  void initState() {
    super.initState();
    tournaments = loadTournaments();
  }

  Future<List<Map<String, dynamic>>> loadTournaments() async {
    if (!supabaseReady) return [];
    final rows = await Supabase.instance.client
        .from('tournaments')
        .select('id,title,game,status,format,game_mode,team_size,created_at')
        .order('created_at', ascending: false)
        .limit(30);
    return List<Map<String, dynamic>>.from(rows);
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async => setState(() => tournaments = loadTournaments()),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SectionTitle(title: 'MASHINDANO'),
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
                if (items.isEmpty) return const EmptyState(message: 'Bado hakuna mashindano yaliyochapishwa.');
                return Column(children: items.map((item) => Card(
                  child: ListTile(
                    leading: const Icon(Icons.emoji_events, color: Color(0xFFF97316)),
                    title: Text(item['title']?.toString() ?? 'Mashindano'),
                    subtitle: Text('${item['game'] ?? 'Mchezo'} • ${item['game_mode'] ?? 'solo'} • ${item['status'] ?? 'open'}'),
                  ),
                )).toList());
              },
            ),
        ],
      ),
    );
  }
}

class RoomsPage extends StatelessWidget {
  const RoomsPage({super.key});

  @override
  Widget build(BuildContext context) => const ListView(
    padding: EdgeInsets.all(16),
    children: [
      SectionTitle(title: 'MATCH ROOMS'),
      SizedBox(height: 12),
      EmptyState(message: 'Match Rooms zitaonekana hapa baada ya kuunganisha akaunti na kuingia kwenye mashindano.'),
      FeatureTile(icon: Icons.key, title: 'Jiunge kwa Invite Code', subtitle: 'Sehemu ya kuingiza code itaongezwa kwenye hatua ya Match Rooms.'),
      FeatureTile(icon: Icons.mic, title: 'Voice Chat', subtitle: 'Muundo wa vyumba umeandaliwa kwenye database; sauti ya moja kwa moja bado inahitaji huduma ya WebRTC.'),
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

class AccountPage extends StatefulWidget {
  const AccountPage({super.key});

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final nameController = TextEditingController();
  bool isSignUp = false;
  bool loading = false;
  bool hidePassword = true;
  bool uploadingAvatar = false;
  String? avatarUrl;

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    nameController.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (!supabaseReady) {
      showMessage('Supabase Publishable Key bado haijawekwa.');
      return;
    }
    setState(() => loading = true);
    try {
      final auth = Supabase.instance.client.auth;
      if (isSignUp) {
        await auth.signUp(
          email: emailController.text.trim(),
          password: passwordController.text,
          data: {'display_name': nameController.text.trim()},
        );
        showMessage('Ombi la usajili limetumwa. Kagua email ikiwa uthibitisho umewezeshwa.');
      } else {
        await auth.signInWithPassword(
          email: emailController.text.trim(),
          password: passwordController.text,
        );
        showMessage('Umeingia kikamilifu.');
      }
    } on AuthException catch (error) {
      showMessage(error.message);
    } catch (error) {
      showMessage('Hitilafu: $error');
    } finally {
      if (mounted) setState(() => loading = false);
    }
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
      await Supabase.instance.client.storage.from('game-assets').upload(
        path,
        File(picked.path),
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
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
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
            if (!supabaseReady)
              const Text('Muunganisho wa Supabase utawashwa baada ya kuweka Publishable Key salama wakati wa build.',
                style: TextStyle(color: Color(0xFFFDE68A), fontSize: 12)),
          ],
        ],
      ),
    );
  }
}
