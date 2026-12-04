import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fx_quiz_legends/core/models/profile.dart';
import 'package:fx_quiz_legends/core/services/rewarded_ad_service.dart';
import 'package:fx_quiz_legends/core/state/app_state.dart';
import 'package:fx_quiz_legends/core/widgets/common.dart';

/// Shop: cosmetics bought with earned coins only. No real money,
/// no loot boxes, no wagering. Inventory shows what you own.
/// Watching a rewarded ad grants +20 coins, only on the AdMob SDK's
/// verified reward callback (see RewardedAdService).
class ShopScreen extends ConsumerStatefulWidget {
  const ShopScreen({super.key});

  @override
  ConsumerState<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends ConsumerState<ShopScreen> {
  final RewardedAdService _rewardedAds = RewardedAdService();
  bool _adBusy = false;

  @override
  void initState() {
    super.initState();
    _rewardedAds.initialize();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appStateProvider);
    final p = state.profile;
    return FxScaffold(
      title: 'Shop',
      showBack: true,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: ListTile(
                leading: const Icon(Icons.monetization_on),
                title: Text('Your coins: ${p.coins}'),
                subtitle: const Text(
                    'Earn coins by playing — 5 per correct answer, +20 per win. Coins can never be bought with real money in this build.'),
              ),
            ),
            Card(
              child: ListTile(
                leading: const Icon(Icons.play_circle_outline),
                title: const Text('Watch an ad, get 20 coins'),
                subtitle: const Text(
                    'Coins are added only after you finish watching the ad.'),
                trailing: ElevatedButton(
                  onPressed: _adBusy
                      ? null
                      : () async {
                          setState(() => _adBusy = true);
                          final shown = await _rewardedAds.show(
                            onReward: () async {
                              await state.grantRewardedAdCoins();
                              if (context.mounted) {
                                showFxSnack(
                                    context, '+20 coins! Thanks for watching.');
                              }
                            },
                          );
                          if (context.mounted) {
                            if (!shown) {
                              showFxSnack(context,
                                  'No ad is ready right now — try again in a moment.');
                            }
                            setState(() => _adBusy = false);
                          }
                        },
                  child: const Text('Watch ad'),
                ),
              ),
            ),
            const SectionHeader(title: 'Avatars'),
            ..._items(context, ref, 'avatar'),
            const SectionHeader(title: 'Frames'),
            ..._items(context, ref, 'frame'),
            const SectionHeader(title: 'Titles'),
            ..._items(context, ref, 'title'),
            const SectionHeader(title: 'Your inventory'),
            if (p.ownedItems.isEmpty)
              const Text('You own nothing yet.')
            else
              for (final id in p.ownedItems)
                Card(
                  child: ListTile(
                    leading:
                        const Icon(Icons.check_circle, color: Colors.green),
                    title: Text(shopItemById(id).name),
                    subtitle: Text(shopItemById(id).kind),
                    trailing: _equippedLabel(p, id),
                  ),
                ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  List<Widget> _items(BuildContext context, WidgetRef ref, String kind) {
    final state = ref.read(appStateProvider);
    final p = state.profile;
    return kShopItems.where((i) => i.kind == kind).map((item) {
      final owned = p.ownedItems.contains(item.id);
      final equipped = switch (kind) {
        'avatar' => p.equippedAvatar == item.id,
        'frame' => p.equippedFrame == item.id,
        _ => p.equippedTitle == item.id,
      };
      return Card(
        child: ListTile(
          title: Text(item.name),
          subtitle: Text(item.description),
          trailing: owned
              ? ElevatedButton(
                  onPressed: equipped
                      ? null
                      : () async {
                          await state.equipItem(item);
                          if (context.mounted) {
                            showFxSnack(context, '${item.name} equipped.');
                          }
                        },
                  child: Text(equipped ? 'Equipped' : 'Equip'),
                )
              : ElevatedButton(
                  onPressed: () async {
                    final err = await state.buyItem(item);
                    if (context.mounted) {
                      showFxSnack(
                          context,
                          err ??
                              'Bought ${item.name} for ${item.priceCoins} coins.');
                    }
                  },
                  child: Text(item.priceCoins == 0
                      ? 'Free'
                      : '${item.priceCoins} coins'),
                ),
        ),
      );
    }).toList();
  }

  Widget? _equippedLabel(Profile p, String id) {
    if (p.equippedAvatar == id ||
        p.equippedFrame == id ||
        p.equippedTitle == id) {
      return const Text('Equipped', style: TextStyle(color: Colors.green));
    }
    return null;
  }
}
