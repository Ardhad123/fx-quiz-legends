import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fx_quiz_legends/core/models/fx_uid.dart';
import 'package:fx_quiz_legends/core/state/app_state.dart';
import 'package:fx_quiz_legends/core/widgets/common.dart';

/// Friends, stored locally. Add by exact FX UID only.
/// No server in this build, so there are no friend requests or online
/// status — added friends are local contacts for private rooms.
class FriendsScreen extends ConsumerStatefulWidget {
  const FriendsScreen({super.key});

  @override
  ConsumerState<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends ConsumerState<FriendsScreen> {
  final _controller = TextEditingController();
  final _nickController = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    _nickController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appStateProvider);
    final friends = state.profile.friends;
    return FxScaffold(
      title: 'Friends',
      bottomNavIndex: 3,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Add a friend by FX UID',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    const Text(
                      'Ask your friend for their FX UID (format FX-XXXXXXXX, no 0/O/1/I/L). Friends are stored on this device only in this local build.',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _controller,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'FX UID, e.g. FX-7K3M9Q2A',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _nickController,
                      decoration: const InputDecoration(
                        labelText: 'Nickname (optional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () async {
                        final uid = _controller.text.trim().toUpperCase();
                        if (!FxUid.isValid(uid)) {
                          showFxSnack(context,
                              'That is not a valid FX UID. Use the format FX-XXXXXXXX without 0, O, 1, I or L.');
                          return;
                        }
                        final err = await state.addFriend(uid,
                            nickname: _nickController.text);
                        if (!context.mounted) return;
                        if (err != null) {
                          showFxSnack(context, err);
                        } else {
                          _controller.clear();
                          _nickController.clear();
                          showFxSnack(context, 'Friend added.');
                        }
                      },
                      child: const Text('Add friend'),
                    ),
                  ],
                ),
              ),
            ),
            const SectionHeader(title: 'Your friends'),
            if (friends.isEmpty)
              const EmptyState(
                icon: Icons.people_outline,
                title: 'No friends yet',
                message:
                    'Add a friend by their FX UID above. There are no friend requests in this local build — added friends are saved on this device.',
              )
            else
              for (final f in friends)
                Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      child: Text((f.nickname ?? f.fxUid)
                          .characters
                          .first
                          .toUpperCase()),
                    ),
                    title: Text(f.nickname ?? f.fxUid),
                    subtitle: Text(
                        '${f.fxUid} · added ${f.addedAt.day}/${f.addedAt.month}/${f.addedAt.year}'),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete),
                      onPressed: () async {
                        final confirm = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Remove friend?'),
                            content:
                                Text('Remove ${f.fxUid} from your friends?'),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.of(ctx).pop(false),
                                child: const Text('Cancel'),
                              ),
                              TextButton(
                                onPressed: () => Navigator.of(ctx).pop(true),
                                child: const Text('Remove'),
                              ),
                            ],
                          ),
                        );
                        if (confirm == true) {
                          await state.removeFriend(f.fxUid);
                        }
                      },
                    ),
                  ),
                ),
            const SizedBox(height: 8),
            Text(
              'Your FX UID: ${state.profile.fxUid} — share it from your Profile to let friends add you.',
              style: const TextStyle(color: Colors.grey, fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
