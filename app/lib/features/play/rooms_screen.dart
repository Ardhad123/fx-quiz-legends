import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import 'package:fx_quiz_legends/core/game/game_config.dart';
import 'package:fx_quiz_legends/core/models/profile.dart';
import 'package:fx_quiz_legends/core/models/question.dart';
import 'package:fx_quiz_legends/core/services/firestore_match_sync_service.dart';
import 'package:fx_quiz_legends/core/services/match_sync_service.dart';
import 'package:fx_quiz_legends/core/services/question_repository.dart';
import 'package:fx_quiz_legends/core/state/app_state.dart';
import 'package:fx_quiz_legends/core/widgets/animated.dart';
import 'package:fx_quiz_legends/core/widgets/common.dart';

/// Private rooms: online rooms via Firestore, plus the original
/// local-only rooms (pass-and-play / local bot) below.
///
/// Online flow (fits the deployed firestore.rules — room docs are
/// host-only for writes): the host creates a 6-character room doc
/// and a lobby. A joiner writes a join-marker doc in the room's
/// answers subcollection; the host's join listener adopts them into
/// the room's players array. The host starts the match when at
/// least 2 players are in the lobby; everyone then plays the same
/// synced question set and sees live scores.
class RoomsScreen extends ConsumerStatefulWidget {
  const RoomsScreen({super.key});

  @override
  ConsumerState<RoomsScreen> createState() => _RoomsScreenState();
}

class _RoomsScreenState extends ConsumerState<RoomsScreen> {
  final _sync = FirestoreMatchSyncService.instance;
  final _joinController = TextEditingController();
  final _onlineJoinController = TextEditingController();

  // Local-only room (unchanged behaviour).
  String? _localCode;

  // Online room state.
  String _category = 'All';
  String? _onlineCode;
  bool _isHost = false;
  bool _inLobby = false;
  bool _busy = false;
  bool _navigatedToGame = false;
  StreamSubscription<List<RoomAnswer>>? _joinsSub;
  final Set<String> _adoptedJoins = {};

  @override
  void dispose() {
    _joinsSub?.cancel();
    _joinController.dispose();
    _onlineJoinController.dispose();
    super.dispose();
  }

  String _newCode() {
    const chars = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
    final r = Random.secure();
    return List.generate(6, (_) => chars[r.nextInt(chars.length)]).join();
  }

  void _showError(Object e) {
    final message = e is RoomException
        ? e.message
        : 'Something went wrong. Check your connection and try again.';
    showFxSnack(context, message);
  }

  /// Creates an online room as host. [team] creates a Team Battle
  /// 5v5 room (mode 'Team Battle 5v5', maxPlayers 10, host on Team A);
  /// otherwise a Private Room (no teams).
  Future<void> _createOnlineRoom({bool team = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final profile = ref.read(appStateProvider).profile;
      final code = await _sync.createRoom(
        hostFxUid: profile.fxUid,
        displayName: profile.displayName,
        category: _category,
        mode: team ? 'Team Battle 5v5' : 'Private Room',
        maxPlayers: 10,
      );
      if (!mounted) return;
      _adoptedJoins
        ..clear()
        ..add(profile.fxUid);
      setState(() {
        _onlineCode = code;
        _isHost = true;
        _inLobby = true;
        _navigatedToGame = false;
        _busy = false;
      });
      _startJoinListener(code);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _showError(e);
    }
  }

  Future<void> _joinOnlineRoom() async {
    if (_busy) return;
    final code = _onlineJoinController.text.trim().toUpperCase();
    if (code.length != 6) {
      showFxSnack(context, 'Room codes are 6 characters long.');
      return;
    }
    setState(() => _busy = true);
    try {
      final profile = ref.read(appStateProvider).profile;
      await _sync.joinRoom(
        code,
        fxUid: profile.fxUid,
        displayName: profile.displayName,
      );
      if (!mounted) return;
      _adoptedJoins.clear();
      setState(() {
        _onlineCode = code;
        _isHost = false;
        _inLobby = true;
        _navigatedToGame = false;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _showError(e);
    }
  }

  /// Host only: watches join markers, adopts new joiners into the
  /// room's players array, and prunes players whose join marker is
  /// gone (they left the lobby). In a team room the host assigns the
  /// joiner to the team with fewer players (tie -> Team A) via
  /// [nextTeamForJoin] — a host-only room-doc write, so no rules
  /// change is needed.
  void _startJoinListener(String code) {
    _joinsSub?.cancel();
    _joinsSub = _sync.watchJoins(code).listen((joins) async {
      final seenFxUids = joins.map((j) => j.fxUid).toSet();
      for (final join in joins) {
        if (join.fxUid.isEmpty || _adoptedJoins.contains(join.fxUid)) {
          continue;
        }
        _adoptedJoins.add(join.fxUid);
        try {
          final room = await _sync.getRoom(code);
          final team = room != null && room.isTeamRoom
              ? nextTeamForJoin(room.players)
              : '';
          await _sync.addPlayerToRoom(
            code,
            RoomPlayer(
              fxUid: join.fxUid,
              name: join.displayName,
              ready: true,
              team: team,
            ),
          );
        } catch (_) {
          // Adoption is retried on the next join snapshot.
          _adoptedJoins.remove(join.fxUid);
        }
      }
      try {
        final room = await _sync.getRoom(code);
        if (room == null) return;
        for (final player in room.players) {
          if (player.fxUid == room.hostFxUid) continue;
          if (_adoptedJoins.contains(player.fxUid) &&
              !seenFxUids.contains(player.fxUid)) {
            await _sync.removePlayerFromRoom(code, player);
          }
        }
      } catch (_) {
        // Pruning is best effort.
      }
    }, onError: (_) {});
  }

  /// Host only: picks the synced question set and starts the match.
  /// The room stream flips to 'playing' and the lobby navigates
  /// everyone (including the host) into the game.
  Future<void> _startOnlineMatch(MatchState room) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final repo = await QuestionRepository.load();
      await _sync.startMatch(
        code: room.matchId,
        repo: repo,
        category: room.category,
        count: 10,
      );
      if (mounted) setState(() => _busy = false);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _showError(e);
    }
  }

  void _enterGame(MatchState room) {
    context.push(
      '/game',
      extra: GameConfig(
        mode: room.isTeamRoom ? GameMode.team : GameMode.private,
        category: room.category,
        roomCode: room.matchId,
        matchId: room.matchId,
        isOnline: true,
      ),
    );
  }

  /// Cleans up the lobby without touching widget state (for the
  /// system-back path, where the widget may already be gone).
  Future<void> _cleanupLobbySilently() async {
    await _joinsSub?.cancel();
    _joinsSub = null;
    final code = _onlineCode;
    if (code == null) return;
    try {
      if (_isHost) {
        await _sync.deleteRoom(code);
      } else {
        await _sync.leaveRoom(code);
      }
    } catch (_) {
      // Leaving must never crash.
    }
  }

  Future<void> _exitLobby() async {
    await _cleanupLobbySilently();
    if (!mounted) return;
    setState(() {
      _onlineCode = null;
      _isHost = false;
      _inLobby = false;
      _navigatedToGame = false;
      _adoptedJoins.clear();
    });
  }

  /// A private room needs at least 2 players. A team room needs at
  /// least 2 players AND at least one player on each team (otherwise
  /// there is nobody to play against).
  bool _canStartTeamOrPrivate(MatchState room) {
    if (room.players.length < 2) return false;
    if (!room.isTeamRoom) return true;
    return room.playersInTeam('A').isNotEmpty &&
        room.playersInTeam('B').isNotEmpty;
  }

  String _startButtonLabel(MatchState room) {
    if (room.isTeamRoom) {
      if (!_canStartTeamOrPrivate(room)) {
        return 'Waiting for players (need at least 1 per team)';
      }
      return 'Start Team Battle '
          '(${room.playersInTeam('A').length}v${room.playersInTeam('B').length})';
    }
    return room.players.length >= 2
        ? 'Start match (${room.players.length} players)'
        : 'Waiting for players (need at least 2)';
  }

  /// Two team columns (5 slots each) for a Team Battle 5v5 lobby.
  /// Empty slots are shown as placeholders so the 5v5 shape is
  /// visible before the room fills.
  Widget _teamLobbyColumns(MatchState room, String myFxUid) {
    Widget column(String team, Color color) {
      final members = room.playersInTeam(team);
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Team $team (${members.length}/5)',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: color,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < 5; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: i < members.length
                    ? JoinPop(
                        key: ValueKey('team$team:${members[i].fxUid}'),
                        child: Card(
                          child: ListTile(
                            leading: Icon(
                              members[i].fxUid == room.hostFxUid
                                  ? Icons.star
                                  : Icons.person,
                              color: members[i].fxUid == room.hostFxUid
                                  ? Colors.amber
                                  : null,
                            ),
                            title: Text(
                              members[i].name +
                                  (members[i].fxUid == myFxUid ? ' (you)' : ''),
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(members[i].fxUid),
                          ),
                        ),
                      )
                    : const Card(
                        child: ListTile(
                          leading: Icon(Icons.person_outline),
                          title: Text(
                            'Empty slot',
                            style: TextStyle(color: Colors.grey),
                          ),
                        ),
                      ),
              ),
          ],
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        column('A', Colors.redAccent),
        const SizedBox(width: 12),
        column('B', Colors.lightBlueAccent),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appStateProvider);
    if (_inLobby && _onlineCode != null) {
      return _buildLobby(state.profile.fxUid);
    }
    return FxScaffold(
      title: 'Private Rooms',
      showBack: true,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(title: 'Online rooms'),
            _onlineSection(state),
            const SectionHeader(title: 'Local rooms (this device only)'),
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Local rooms run on this device only — no sign-in, no other players online. Create a code, share it, and play pass-and-play with a friend on this device or against a clearly-labelled local bot.',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            ),
            const SectionHeader(title: 'Create a local room'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    if (_localCode == null)
                      ElevatedButton(
                        onPressed: () =>
                            setState(() => _localCode = _newCode()),
                        child: const Text('Create room code'),
                      )
                    else ...[
                      Text(_localCode!,
                          style: const TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 6)),
                      const SizedBox(height: 12),
                      QrImageView(
                        data: 'FXQUIZ-ROOM-$_localCode',
                        size: 160,
                        backgroundColor: Colors.white,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                Share.share(
                                  'Join my FX Quiz - Legends private room! Room code: $_localCode. Host: ${state.profile.displayName} (${state.profile.fxUid})',
                                );
                              },
                              icon: const Icon(Icons.share),
                              label: const Text('Share code'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () =>
                                  setState(() => _localCode = null),
                              child: const Text('Close room'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: () => context.push('/game',
                            extra: GameConfig(
                              mode: GameMode.private,
                              roomCode: _localCode,
                              passAndPlay: true,
                            )),
                        child: const Text('Start pass-and-play match'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton(
                        onPressed: () {
                          final bot =
                              kLocalBots[Random().nextInt(kLocalBots.length)];
                          context.push('/game',
                              extra: GameConfig(
                                mode: GameMode.private,
                                roomCode: _localCode,
                                vsBotName: bot.name,
                              ));
                        },
                        child: const Text('Play vs local bot instead'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SectionHeader(title: 'Join a local room'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    TextField(
                      controller: _joinController,
                      textCapitalization: TextCapitalization.characters,
                      maxLength: 6,
                      decoration: const InputDecoration(
                        labelText: '6-character room code',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () {
                        final code = _joinController.text.trim().toUpperCase();
                        if (code.length != 6) {
                          showFxSnack(
                              context, 'Room codes are 6 characters long.');
                          return;
                        }
                        if (_localCode != null && code == _localCode) {
                          context.push('/game',
                              extra: GameConfig(
                                mode: GameMode.private,
                                roomCode: code,
                                passAndPlay: true,
                              ));
                        } else {
                          showFxSnack(context,
                              'No local room with that code is open on this device. Create a room above, or check the code.');
                        }
                      },
                      child: const Text('Join room'),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'To join an online room, use the online section at the top of this screen.',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
            const SectionHeader(title: 'Your private match history'),
            _history(state),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _onlineSection(AppState state) {
    if (!_sync.isSignedIn) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Sign in with Google to play online rooms.',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              const Text(
                'Online rooms need a signed-in account so other players can see who you are. Local rooms below still work without signing in.',
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => setState(() {}),
                child: const Text('I signed in — refresh'),
              ),
            ],
          ),
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Text('Category',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButton<String>(
                    value: _category,
                    isExpanded: true,
                    items: [
                      const DropdownMenuItem(
                          value: 'All', child: Text('All categories')),
                      for (final c in kCategories)
                        DropdownMenuItem(value: c, child: Text(c)),
                    ],
                    onChanged: _busy
                        ? null
                        : (v) {
                            if (v != null) setState(() => _category = v);
                          },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _busy ? null : _createOnlineRoom,
              child: const Text('Create online room'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _createOnlineRoom(team: true),
              icon: const Icon(Icons.groups),
              label: const Text('Create Team Battle 5v5 room'),
            ),
            const SizedBox(height: 8),
            const Text(
              'Team Battle 5v5: up to 10 players, 5 per team. The host assigns each joiner to the team with fewer players. Your answers count for your team.',
              style: TextStyle(color: Colors.grey, fontSize: 12),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            const Text(
              'Share the 6-character code with friends — they join from this screen. The room closes 2 hours after it is created.',
              style: TextStyle(color: Colors.grey, fontSize: 12),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 4),
            const Text('Join an online room',
                style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _onlineJoinController,
                    textCapitalization: TextCapitalization.characters,
                    maxLength: 6,
                    decoration: const InputDecoration(
                      labelText: '6-character room code',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: _busy ? null : _joinOnlineRoom,
                  child: const Text('Join'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLobby(String myFxUid) {
    final code = _onlineCode!;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        unawaited(_exitLobby());
      },
      child: FxScaffold(
        title: 'Room $code',
        showBack: true,
        onBack: () => unawaited(_exitLobby()),
        body: StreamBuilder<MatchState>(
          stream: _sync.watchRoom(code),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _lobbyMessage(
                'Could not load the room. Check your connection and try again.',
                actionLabel: 'Back to rooms',
                onAction: _exitLobby,
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final room = snapshot.data!;
            if (!room.exists) {
              return _lobbyMessage(
                'The host left — the room was closed.',
                actionLabel: 'Back to rooms',
                onAction: _exitLobby,
              );
            }
            if (room.isPlaying && !_navigatedToGame) {
              _navigatedToGame = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) _enterGame(room);
              });
              return _lobbyMessage('The host started the match…');
            }
            if (room.isFinished) {
              return _lobbyMessage(
                'This match has finished.',
                actionLabel: 'Back to rooms',
                onAction: _exitLobby,
              );
            }
            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Text(code,
                              style: const TextStyle(
                                  fontSize: 32,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 6)),
                          const SizedBox(height: 4),
                          Text(
                            '${room.category} · ${room.players.length}/${room.maxPlayers} players · ${_isHost ? 'You are the host' : 'Host: ${room.hostFxUid}'}',
                            style: const TextStyle(color: Colors.grey),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (room.isTeamRoom)
                    _teamLobbyColumns(room, myFxUid)
                  else ...[
                    const SectionHeader(title: 'Players'),
                    for (final player in room.players)
                      JoinPop(
                        key: ValueKey(player.fxUid),
                        child: Card(
                          child: ListTile(
                            leading: Icon(
                              player.fxUid == room.hostFxUid
                                  ? Icons.star
                                  : Icons.person,
                              color: player.fxUid == room.hostFxUid
                                  ? Colors.amber
                                  : null,
                            ),
                            title: Text(
                              player.name +
                                  (player.fxUid == myFxUid ? ' (you)' : ''),
                            ),
                            subtitle: Text(player.fxUid),
                            trailing: player.fxUid == room.hostFxUid
                                ? const Text('Host')
                                : null,
                          ),
                        ),
                      ),
                  ],
                  const SizedBox(height: 16),
                  if (_isHost) ...[
                    ElevatedButton(
                      onPressed: _canStartTeamOrPrivate(room) && !_busy
                          ? () => _startOnlineMatch(room)
                          : null,
                      child: Text(_startButtonLabel(room)),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: _busy ? null : _exitLobby,
                      child: const Text('Close room'),
                    ),
                  ] else ...[
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'Waiting for the host to start the match…',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: _busy ? null : _exitLobby,
                      child: const Text('Leave room'),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _lobbyMessage(
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 16),
              ElevatedButton(onPressed: onAction, child: Text(actionLabel)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _history(AppState state) {
    final matches =
        state.profile.history.where((m) => m.mode == 'Private Room').toList();
    if (matches.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('No private room matches yet.'),
        ),
      );
    }
    return Column(
      children: [
        for (final m in matches)
          Card(
            child: ListTile(
              title: Text('${m.correct}/${m.total} correct · ${m.score} pts'),
              subtitle: Text(
                  '${m.at.day}/${m.at.month}/${m.at.year} · ${m.category}'),
              trailing: Text(m.won ? 'Won' : 'Lost'),
            ),
          ),
      ],
    );
  }
}
