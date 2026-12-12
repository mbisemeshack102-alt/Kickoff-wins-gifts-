import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Optional Smash Point mode. Existing tournaments remain unchanged unless
/// their administrator explicitly enables this mode.
class SmashPointChampionshipCard extends StatefulWidget {
  const SmashPointChampionshipCard({
    super.key,
    required this.tournamentId,
    required this.isAdmin,
    required this.translate,
  });

  final String tournamentId;
  final bool isAdmin;
  final String Function(String) translate;

  @override
  State<SmashPointChampionshipCard> createState() =>
      _SmashPointChampionshipCardState();
}

class _SmashPointChampionshipCardState
    extends State<SmashPointChampionshipCard> {
  final _target = TextEditingController(text: '135');
  final _killPoints = TextEditingController(text: '1');
  bool _enabled = false;
  bool _loading = true;
  bool _saving = false;
  String? _championId;
  String? _championName;
  List<Map<String, dynamic>> _teams = [];
  List<Map<String, dynamic>> _matches = [];
  List<Map<String, dynamic>> _results = [];
  Map<String, int> _totals = {};

  SupabaseClient get _db => Supabase.instance.client;
  String _t(String key) => widget.translate(key);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _target.dispose();
    _killPoints.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final tournament = await _db.from('tournaments')
          .select('group_id').eq('id', widget.tournamentId).single();
      final groupId = tournament['group_id']?.toString();
      final settings = await _db.from('smash_point_settings')
          .select('enabled,target_points,kill_points,champion_team_id')
          .eq('tournament_id', widget.tournamentId).maybeSingle();
      if (settings != null) {
        _enabled = settings['enabled'] == true;
        _target.text = (settings['target_points'] ?? 135).toString();
        _killPoints.text = (settings['kill_points'] ?? 1).toString();
        _championId = settings['champion_team_id']?.toString();
      }
      final matchRows = await _db.from('tournament_matches')
          .select('id,round_name,match_number,team_a_id,team_b_id,created_by')
          .eq('tournament_id', widget.tournamentId)
          .order('match_number');
      _matches = List<Map<String, dynamic>>.from(matchRows);
      if (groupId != null) {
        final teamRows = await _db.from('teams')
            .select('id,name').eq('group_id', groupId).order('name');
        _teams = List<Map<String, dynamic>>.from(teamRows);
      }
      // If the tournament has no group_id, resolve teams from its scheduled matches.
      if (_teams.isEmpty) {
        final teamIds = _matches.expand((m) => [m['team_a_id'], m['team_b_id']])
            .where((id) => id != null).map((id) => id.toString()).toSet().toList();
        if (teamIds.isNotEmpty) {
          final teamRows = await _db.from('teams').select('id,name').inFilter('id', teamIds).order('name');
          _teams = List<Map<String, dynamic>>.from(teamRows);
        }
      }
      await _loadResults();
      if (_championId != null) {
        for (final team in _teams) {
          if (team['id'].toString() == _championId) {
            _championName = team['name']?.toString();
          }
        }
      }
    } catch (error) {
      _message('${_t('Smash Point haijapakia. Hakikisha migration ya Smash Point imetekelezwa: ')}$error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadResults() async {
    final rows = await _db.from('smash_point_results')
        .select('id,team_id,points,kills,placement,chicken_dinner,match_id')
        .eq('tournament_id', widget.tournamentId);
    _results = List<Map<String, dynamic>>.from(rows);
    _totals = {};
    for (final row in _results) {
      final id = row['team_id'].toString();
      _totals[id] = (_totals[id] ?? 0) + (row['points'] as num).toInt();
    }
  }

  void _message(String value) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(value)),
      );
    }
  }

  Future<void> _saveSettings() async {
    final target = int.tryParse(_target.text.trim());
    final killPoints = int.tryParse(_killPoints.text.trim());
    if (target == null || target < 1 || target > 100000 ||
        killPoints == null || killPoints < 0 || killPoints > 100) {
      _message('${_t('Weka Target Points na Kill Points sahihi.')}');
      return;
    }
    setState(() => _saving = true);
    try {
      await _db.from('smash_point_settings').upsert({
        'tournament_id': widget.tournamentId,
        'enabled': _enabled,
        'target_points': target,
        'kill_points': killPoints,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'tournament_id');
      _message(_enabled ? '${_t('Smash Point Mode imewashwa.')}' : '${_t('Smash Point Mode imezimwa.')}');
    } catch (error) {
      _message('${_t('Imeshindikana kuhifadhi Smash Point settings: ')}$error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  bool _canManageMatch(Map<String, dynamic> match) {
    final userId = _db.auth.currentUser?.id;
    return userId != null && match['created_by']?.toString() == userId;
  }

  Map<String, dynamic>? _findMatch(String? matchId) {
    for (final match in _matches) {
      if (match['id'].toString() == matchId) return match;
    }
    return null;
  }

  Map<String, dynamic>? _findTeam(String? teamId) {
    for (final team in _teams) {
      if (team['id'].toString() == teamId) return team;
    }
    return null;
  }

  String _matchLabel(String? matchId) {
    final match = _findMatch(matchId);
    if (match == null) return _t('Mechi');
    return '${match['round_name']} • #${match['match_number']}';
  }

  Future<void> _deleteResult(Map<String, dynamic> result) async {
    final match = _findMatch(result['match_id']?.toString());
    if (match == null || !_canManageMatch(match)) {
      _message(_t('Ni Admin aliyeandaa mechi hii pekee anayeruhusiwa kufuta matokeo.'));
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_t('Thibitisha kufuta')),
        content: Text(_t('Una uhakika unataka kufuta matokeo haya pekee?')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(_t('Ghairi'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(_t('Futa'))),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _saving = true);
    try {
      await _db.rpc('delete_smash_point_result', params: {
        'p_result_id': result['id'].toString(),
      });
      await _loadResults();
      if (mounted) setState(() {});
      _message(_t('Matokeo yamefutwa.'));
    } catch (error) {
      _message('${_t('Imeshindikana kufuta matokeo: ')}$error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _addResult() async {
    final myMatches = _matches.where(_canManageMatch).toList();
    if (!_enabled || myMatches.isEmpty) {
      _message(_t('Ni Admin aliyeandaa mechi husika pekee anayeweza kuongeza matokeo.'));
      return;
    }
    if (myMatches.isEmpty) {
      _message(_t('Huna mechi uliyoandaa ya kurekodi matokeo.'));
      return;
    }
    if (_teams.isEmpty) {
      _message(_t('Ongeza timu kwenye group kwanza kabla ya kurekodi matokeo.'));
      return;
    }
    String? matchId = myMatches.first['id'].toString();
    String? teamId = _teams.first['id'].toString();
    final kills = TextEditingController(text: '0');
    final placement = TextEditingController(text: '1');
    bool chickenDinner = false;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: Text(_t('Rekodi matokeo ya Smash Point')),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<String>(
                value: matchId,
                decoration: InputDecoration(labelText: _t('Mechi')),
                items: myMatches.map((m) => DropdownMenuItem(
                  value: m['id'].toString(),
                  child: Text('${m['round_name']} • #${m['match_number']}'),
                )).toList(),
                onChanged: (v) => setDialog(() => matchId = v),
              ),
              DropdownButtonFormField<String>(
                value: teamId,
                decoration: InputDecoration(labelText: _t('Timu')),
                items: _teams.map((t) => DropdownMenuItem(
                  value: t['id'].toString(),
                  child: Text(t['name'].toString()),
                )).toList(),
                onChanged: (v) => setDialog(() => teamId = v),
              ),
              TextField(controller: kills, keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: _t('Kills'))),
              TextField(controller: placement, keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: _t('Nafasi ya mwisho (1 = mshindi)'))),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: chickenDinner,
                title: Text(_t('Chicken Dinner')),
                onChanged: (v) => setDialog(() => chickenDinner = v ?? false),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(_t('Ghairi'))),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(_t('Hifadhi'))),
          ],
        ),
      ),
    );
    final k = int.tryParse(kills.text.trim());
    final p = int.tryParse(placement.text.trim());
    kills.dispose();
    placement.dispose();
    if (saved != true) return;
    if (matchId == null || teamId == null || k == null || k < 0 ||
        p == null || p < 1 || p > 100) {
      _message('${_t('Kagua mechi, timu, kills na placement.')}');
      return;
    }
    setState(() => _saving = true);
    try {
      await _db.rpc('save_smash_point_result', params: {
        'p_tournament_id': widget.tournamentId,
        'p_match_id': matchId,
        'p_team_id': teamId,
        'p_kills': k,
        'p_placement': p,
        'p_chicken_dinner': chickenDinner,
      });
      await _loadResults();
      _message('${_t('Matokeo yamehifadhiwa na rankings zimehesabiwa upya.')}');
    } catch (error) {
      _message('${_t('Imeshindikana kuhifadhi matokeo: ')}$error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Card(child: Padding(
        padding: EdgeInsets.all(18),
        child: Center(child: CircularProgressIndicator()),
      ));
    }
    final sorted = _teams.toList()
      ..sort((a, b) => (_totals[b['id'].toString()] ?? 0)
          .compareTo(_totals[a['id'].toString()] ?? 0));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Icon(Icons.emoji_events, color: Color(0xFFFFB020)),
            const SizedBox(width: 8),
            Expanded(child: Text(_t('SMASH POINT CHAMPIONSHIP'),
              style: TextStyle(fontWeight: FontWeight.w900))),
            Chip(label: Text(_enabled ? 'ON' : 'OFF')),
          ]),
          Text(_t('Timu ikifikia target points, inakuwa Match Point Eligible. Bingwa ni timu ya kwanza eligible kushinda Chicken Dinner.')),
          if (widget.isAdmin) ...[
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Washa Smash Point Mode')),
              value: _enabled,
              onChanged: _saving ? null : (v) => setState(() => _enabled = v),
            ),
            Row(children: [
              Expanded(child: TextField(controller: _target,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: _t('Target Points')))),
              const SizedBox(width: 12),
              Expanded(child: TextField(controller: _killPoints,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: _t('Pointi kwa kill')))),
            ]),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: _saving ? null : _saveSettings,
              child: Text(_t('HIFADHI SETTINGS'))),
          ],
          if (_championId != null)
            ListTile(
              leading: const Icon(Icons.emoji_events, color: Color(0xFFFFB020), size: 30),
              title: Text(_t('BINGWA WA SMASH POINT')),
              subtitle: Text(_championName ?? '${_t('Timu')} imethibitishwa kuwa bingwa'),
            ),
          if (_enabled) ...[
            const Divider(),
            Row(children: [
              Expanded(child: Text(_t('LIVE SMASH RANKINGS'),
                style: TextStyle(fontWeight: FontWeight.bold))),
              if (_matches.any(_canManageMatch))
                IconButton(onPressed: _saving ? null : _addResult,
                  icon: const Icon(Icons.add_circle)),
            ]),
            if (sorted.isEmpty)
              Text(_t('Ongeza timu kwenye group ili kuanza rankings.'))
            else
              ...sorted.asMap().entries.map((entry) {
                final team = entry.value;
                final id = team['id'].toString();
                final points = _totals[id] ?? 0;
                final eligible = points >= (int.tryParse(_target.text) ?? 135);
                return ListTile(
                  dense: true,
                  leading: CircleAvatar(child: Text('${entry.key + 1}')),
                  title: Text(team['name'].toString()),
                  subtitle: Text(eligible ? _t('MATCH POINT ELIGIBLE') : '${_t('Inahitaji ')}${((int.tryParse(_target.text) ?? 135) - points).clamp(0, 100000)}${_t(' pointi kufika target')}'),
                  trailing: Text('$points pts',
                    style: const TextStyle(fontWeight: FontWeight.w900)),
                );
              }),
            if (_results.isNotEmpty) ...[
              Text('${_t('Matokeo yaliyorekodiwa: ')}${_results.length}',
                style: const TextStyle(color: Colors.white70, fontSize: 12)),
              ..._results.map((result) {
                final match = _findMatch(result['match_id']?.toString());
                final canDelete = match != null && _canManageMatch(match);
                final team = _findTeam(result['team_id']?.toString());
                return ListTile(
                  dense: true,
                  title: Text(team?['name']?.toString() ?? _t('Timu')),
                  subtitle: Text('${_matchLabel(result['match_id']?.toString())} • ${result['points']} pts'),
                  trailing: canDelete
                    ? IconButton(
                        tooltip: _t('Futa matokeo'),
                        onPressed: _saving ? null : () => _deleteResult(result),
                        icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                      )
                    : null,
                );
              }),
            ],
            if (widget.isAdmin && _matches.isEmpty)
              Text(_t('Panga mechi kwanza kabla ya kurekodi matokeo.'),
                style: TextStyle(color: Colors.orangeAccent)),
          ],
        ]),
      ),
    );
  }
}
