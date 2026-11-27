import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fx_quiz_legends/core/models/profile.dart';
import 'package:fx_quiz_legends/core/state/app_state.dart';
import 'package:fx_quiz_legends/core/widgets/common.dart';

/// Shop: cosmetics bought with earned coins only. No real money,
/// no loot boxes, no wagering. Inventory shows what you own.
///
/// NOTE (crash bisect, 27 Nov 2026): the "Watch an ad, get 20 coins"
/// button was removed with google_mobile_ads entirely — the ads SDK is
/// the prime suspect for the v0.3.0 instant launch crash. See ADMOB.md.
class ShopScreen extends ConsumerWidget {
  const ShopScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appStateProvider);
    final p = state.profile;
    return FxScaffold(
      title: 'Shop',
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
