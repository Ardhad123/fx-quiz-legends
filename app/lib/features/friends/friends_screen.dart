import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fx_quiz_legends/core/models/fx_uid.dart';
import 'package:fx_quiz_legends/core/services/friends_service.dart';
import 'package:fx_quiz_legends/core/state/app_state.dart';
import 'package:fx_quiz_legends/core/widgets/animated.dart';
import 'package:fx_quiz_legends/core/widgets/common.dart';

/// Online friends over Firestore, with the local add kept as a labelled
/// offline fallback. Request flow follows the deployed firestore.rules:
/// send writes into the recipient's friendRequests + a mirror in your
/// own; accept writes into your OWN friends subcollection and creates a
/// reciprocal `accepted` doc in the sender's subcollection.
class FriendsScreen extends ConsumerStatefulWidget {
  const FriendsScreen({super.key});

  @override
  ConsumerState<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends ConsumerState<FriendsScreen> {
  final _controller = TextEditingController();
  final _offlineController = TextEditingController();
  final _nickController = TextEditingController();
  final _offlineNickController = TextEditingController();
  final _service = FriendsService.instance;

  StreamSubscription<List<FriendRequest>>? _reciprocalSub;
  final _syncedReciprocals = <String>{};

  OnlinePlayer? _foundPlayer;
  String? _searchError;
  bool _searching = false;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    if (_service.isSignedIn) {
      final myFxUid = ref.read(appStateProvider).profile.fxUid;
      _reciprocalSub = _service.watchReciprocals(myFxUid).listen(
        (reciprocals) {
          for (final r in reciprocals) {
            final key = '${r.fromFxUid}:${r.status}';
            if (_syncedReciprocals.contains(key)) continue;
            _syncedReciprocals.add(key);
            _service.syncReciprocal(myFxUid: myFxUid, reciprocal: r);
          }
        },
      );
    }
  }

  @override
  void dispose() {
    _reciprocalSub?.cancel();
    _controller.dispose();
    _offlineController.dispose();
    _nickController.dispose();
    _offlineNickController.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final uid = _controller.text.trim().toUpperCase();
    if (!FxUid.isValid(uid)) {
      setState(() {
        _foundPlayer = null;
        _searchError =
            'That is not a valid FX UID. Use the format FX-XXXXXXXX without 0, O, 1, I or L.';
      });
      return;
    }
    setState(() {
      _searching = true;
      _searchError = null;
      _foundPlayer = null;
    });
    final result = await _service.searchByFxUid(uid);
    if (!mounted) return;
    setState(() {
      _searching = false;
      _foundPlayer = result.player;
      _searchError = result.error;
    });
  }

  Future<void> _sendRequest() async {
    final found = _foundPlayer;
    if (found == null) return;
    final state = ref.read(appStateProvider);
    setState(() => _sending = true);
    final err = await _service.sendRequest(
      myFxUid: state.profile.fxUid,
      myName: state.profile.displayName,
      toFxUid: found.fxUid,
    );
    if (!mounted) return;
    setState(() => _sending = false);
    if (err != null) {
      showFxSnack(context, err);
    } else {
      setState(() {
        _foundPlayer = null;
        _controller.clear();
      });
      showFxSnack(context, 'Friend request sent to ${found.displayName}.');
    }
  }

  Future<void> _respond(FriendRequest request, bool accept) async {
    final state = ref.read(appStateProvider);
    final err = accept
        ? await _service.acceptRequest(
            myFxUid: state.profile.fxUid,
            myName: state.profile.displayName,
            request: request,
          )
        : await _service.declineRequest(
            myFxUid: state.profile.fxUid,
            myName: state.profile.displayName,
            request: request,
          );
    if (!mounted) return;
    showFxSnack(
      context,
      err ?? (accept ? 'Friend added.' : 'Request declined.'),
    );
  }

  Future<void> _removeOnlineFriend(OnlineFriend friend) async {
    final state = ref.read(appStateProvider);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove friend?'),
        content: Text('Remove ${friend.displayName} from your friends?'),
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
    if (confirm != true) return;
    final err = await _service.removeFriend(
      myFxUid: state.profile.fxUid,
      friendFxUid: friend.fxUid,
    );
    // Keep the local list in sync too (no-op when not stored locally).
    await state.removeFriend(friend.fxUid);
    if (!mounted) return;
    showFxSnack(context, err ?? 'Friend removed.');
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appStateProvider);
    final profile = state.profile;
    final signedIn = _service.isSignedIn;
    final localFriends = profile.friends;
    return FxScaffold(
      title: 'Friends',
      bottomNavIndex: 3,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!signedIn)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Sign in with Google to use online friends',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      SizedBox(height: 4),
                      Text(
                        'Online friend requests, real names, levels and online status need a signed-in account. Until then you can still save friends on this device below.',
                        style: TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              _buildAddCard(),
              const SectionHeader(title: 'Incoming requests'),
              StreamBuilder<List<FriendRequest>>(
                stream: _service.watchIncomingRequests(profile.fxUid),
                builder: (context, snap) {
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: CircularProgressIndicator(),
                      ),
                    );
                  }
                  final requests = snap.data ?? const [];
                  if (requests.isEmpty) {
                    return const EmptyState(
                      icon: Icons.mail_outline,
                      title: 'No incoming requests',
                      message:
                          'When someone sends you a friend request, it will show up here.',
                    );
                  }
                  return Column(
                    children: [
                      for (final r in requests)
                        JoinPop(
                          key: ValueKey('incoming:${r.fromFxUid}'),
                          child: Card(
                            child: ListTile(
                              leading: CircleAvatar(
                                child: Text(r.fromName.characters.first
                                    .toUpperCase()),
                              ),
                              title: Text(r.fromName),
                              subtitle: Text(
                                  '${r.fromFxUid} · wants to be your friend'),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.check,
                                        color: Colors.green),
                                    tooltip: 'Accept',
                                    onPressed: () => _respond(r, true),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.close,
                                        color: Colors.red),
                                    tooltip: 'Decline',
                                    onPressed: () => _respond(r, false),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SectionHeader(title: 'Outgoing requests'),
              StreamBuilder<List<FriendRequest>>(
                stream: _service.watchOutgoingRequests(profile.fxUid),
                builder: (context, snap) {
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: CircularProgressIndicator(),
                      ),
                    );
                  }
                  final requests = snap.data ?? const [];
                  if (requests.isEmpty) {
                    return const Text(
                      'No outgoing requests.',
                      style: TextStyle(color: Colors.grey),
                      textAlign: TextAlign.center,
                    );
                  }
                  return Column(
                    children: [
                      for (final r in requests)
                        Card(
                          child: ListTile(
                            leading: CircleAvatar(
                              child: Text(r.toFxUid.characters.last),
                            ),
                            title: Text(r.toFxUid),
                            trailing: Text(
                              switch (r.status) {
                                'accepted' => 'Accepted',
                                'declined' => 'Declined',
                                _ => 'Pending',
                              },
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: switch (r.status) {
                                  'accepted' => Colors.green,
                                  'declined' => Colors.red,
                                  _ => Colors.grey,
                                },
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SectionHeader(title: 'Your friends'),
              StreamBuilder<List<OnlineFriend>>(
                stream: _service.watchFriends(profile.fxUid),
                builder: (context, snap) {
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: CircularProgressIndicator(),
                      ),
                    );
                  }
                  final friends = snap.data ?? const [];
                  if (friends.isEmpty) {
                    return const EmptyState(
                      icon: Icons.people_outline,
                      title: 'No online friends yet',
                      message:
                          'Search for a player by their FX UID above and send them a friend request.',
                    );
                  }
                  return Column(
                    children: [
                      for (final f in friends)
                        JoinPop(
                          key: ValueKey('friend:${f.fxUid}'),
                          child: Card(
                            child: ListTile(
                              leading: Stack(
                                children: [
                                  CircleAvatar(
                                    child: Text(f.displayName.characters.first
                                        .toUpperCase()),
                                  ),
                                  if (f.isOnlineNow)
                                    Positioned(
                                      right: 0,
                                      bottom: 0,
                                      child: Container(
                                        width: 12,
                                        height: 12,
                                        decoration: BoxDecoration(
                                          color: Colors.green,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                              color: Colors.black, width: 2),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              title: Text(f.displayName),
                              subtitle: Text(
                                '${f.fxUid} · Level ${f.level} · Rating ${f.rating}\n${f.presenceLabel}',
                              ),
                              isThreeLine: true,
                              trailing: IconButton(
                                icon: const Icon(Icons.delete),
                                tooltip: 'Remove friend',
                                onPressed: () => _removeOnlineFriend(f),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
            const SectionHeader(title: 'Saved on this device only'),
            const Text(
              'Offline fallback — friends saved here are stored on this device only, with no online status or requests.',
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Add a friend by FX UID (offline)',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _offlineController,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'FX UID, e.g. FX-7K3M9Q2A',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _offlineNickController,
                      decoration: const InputDecoration(
                        labelText: 'Nickname (optional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () async {
                        final uid =
                            _offlineController.text.trim().toUpperCase();
                        if (!FxUid.isValid(uid)) {
                          showFxSnack(context,
                              'That is not a valid FX UID. Use the format FX-XXXXXXXX without 0, O, 1, I or L.');
                          return;
                        }
                        final err = await state.addFriend(uid,
                            nickname: _offlineNickController.text);
                        if (!context.mounted) return;
                        if (err != null) {
                          showFxSnack(context, err);
                        } else {
                          _offlineController.clear();
                          _offlineNickController.clear();
                          showFxSnack(context, 'Friend saved on this device.');
                        }
                      },
                      child: const Text('Save friend on this device'),
                    ),
                  ],
                ),
              ),
            ),
            if (localFriends.isEmpty)
              const EmptyState(
                icon: Icons.people_outline,
                title: 'No friends saved on this device',
                message:
                    'Friends saved here are only on this device — use the online search above for real friend requests.',
              )
            else
              for (final f in localFriends)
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
                                Text('Remove ${f.fxUid} from this device?'),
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
              'Your FX UID: ${profile.fxUid} — share it from your Profile to let friends add you.',
              style: const TextStyle(color: Colors.grey, fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAddCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Add a friend by FX UID',
                style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            const Text(
              'Ask your friend for their FX UID (format FX-XXXXXXXX, no 0/O/1/I/L). They will get a friend request to accept.',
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
              onSubmitted: (_) => _search(),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _searching ? null : _search,
              child: Text(_searching ? 'Searching…' : 'Search'),
            ),
            if (_searchError != null) ...[
              const SizedBox(height: 12),
              Text(_searchError!, style: const TextStyle(color: Colors.red)),
            ],
            if (_foundPlayer != null) ...[
              const SizedBox(height: 12),
              Card(
                color: Colors.red.shade900,
                child: ListTile(
                  leading: CircleAvatar(
                    child: Text(_foundPlayer!.displayName.characters.first
                        .toUpperCase()),
                  ),
                  title: Text(_foundPlayer!.displayName),
                  subtitle: Text(
                    '${_foundPlayer!.fxUid} · Level ${_foundPlayer!.level} · Rating ${_foundPlayer!.rating}',
                  ),
                  trailing: ElevatedButton(
                    onPressed: _sending ? null : _sendRequest,
                    child: Text(_sending ? 'Sending…' : 'Send request'),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
