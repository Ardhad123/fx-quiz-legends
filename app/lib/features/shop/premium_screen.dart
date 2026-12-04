import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fx_quiz_legends/core/state/app_state.dart';
import 'package:fx_quiz_legends/core/widgets/common.dart';

/// Coins + Premium. Premium is honestly NOT available: no store
/// billing is configured in this local-first build, so there is no
/// purchase button that pretends to buy anything.
class PremiumScreen extends ConsumerWidget {
  const PremiumScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appStateProvider);
    final p = state.profile;
    final entries = p.ledger.reversed.take(20).toList();
    return FxScaffold(
      title: 'Coins & Premium',
      showBack: true,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Text('Coin balance',
                        style: TextStyle(color: Colors.grey)),
                    Text('${p.coins}',
                        style: const TextStyle(
                            fontSize: 40, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text('${p.xp} lifetime XP · Level ${state.level}',
                        style: const TextStyle(color: Colors.grey)),
                    const SizedBox(height: 8),
                    const Text(
                      'Coins are earned by playing only. They cannot be bought, transferred, or cashed out.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
            const SectionHeader(title: 'FX Legends Premium'),
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Premium is not yet available',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                    SizedBox(height: 8),
                    Text(
                      'FX Legends Premium will offer an ad-free experience plus cosmetics and convenience only — never a competitive advantage, and XP can never be purchased.',
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Store billing (Play Billing / App Store / Stripe) is not configured in this local-first build, so Premium cannot be bought here yet. There is no purchase button because there is nothing to buy yet.',
                      style: TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ),
            const SectionHeader(title: 'Ledger (append-only)'),
            if (entries.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                      'No ledger entries yet. Play a match to earn XP and coins.'),
                ),
              )
            else
              for (final e in entries)
                Card(
                  child: ListTile(
                    title: Text(e.source),
                    subtitle: Text(
                        '${e.at.day}/${e.at.month}/${e.at.year} ${e.at.hour}:${e.at.minute.toString().padLeft(2, '0')}'),
                    trailing: Text(
                      '${e.xpDelta >= 0 ? '+' : ''}${e.xpDelta} XP\n'
                      '${e.coinsDelta >= 0 ? '+' : ''}${e.coinsDelta} coins',
                      textAlign: TextAlign.right,
                    ),
                  ),
                ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
