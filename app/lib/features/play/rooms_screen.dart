import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import 'package:fx_quiz_legends/core/game/game_config.dart';
import 'package:fx_quiz_legends/core/models/profile.dart';
import 'package:fx_quiz_legends/core/state/app_state.dart';
import 'package:fx_quiz_legends/core/widgets/common.dart';

/// Private rooms (local-first): create a 6-character room code, share
/// it as text or QR, join by code. No server: the lobby offers
/// pass-and-play on this device or a clearly-labelled local bot.
/// The room code is validated locally against the code shown.
class RoomsScreen extends ConsumerStatefulWidget {
  const RoomsScreen({super.key});

  @override
  ConsumerState<RoomsScreen> createState() => _RoomsScreenState();
}

class _RoomsScreenState extends ConsumerState<RoomsScreen> {
  String? _roomCode;
  final _joinController = TextEditingController();

  @override
  void dispose() {
    _joinController.dispose();
    super.dispose();
  }

  String _newCode() {
    const chars = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
    final r = Random.secure();
    return List.generate(6, (_) => chars[r.nextInt(chars.length)]).join();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appStateProvider);
    return FxScaffold(
      title: 'Private Rooms',
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Private rooms run locally in this build — there is no online lobby yet. Create a code, share it, and play pass-and-play with a friend on this device or against a clearly-labelled local bot.',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            ),
            const SectionHeader(title: 'Create a room'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    if (_roomCode == null)
                      ElevatedButton(
                        onPressed: () => setState(() => _roomCode = _newCode()),
                        child: const Text('Create room code'),
                      )
                    else ...[
                      Text(_roomCode!,
                          style: const TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 6)),
                      const SizedBox(height: 12),
                      QrImageView(
                        data: 'FXQUIZ-ROOM-$_roomCode',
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
                                  'Join my FX Quiz - Legends private room! Room code: $_roomCode. Host: ${state.profile.displayName} (${state.profile.fxUid})',
                                );
                              },
                              icon: const Icon(Icons.share),
                              label: const Text('Share code'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => setState(() => _roomCode = null),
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
                              roomCode: _roomCode,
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
                                roomCode: _roomCode,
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
            const SectionHeader(title: 'Join a room'),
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
                        if (_roomCode != null && code == _roomCode) {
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
