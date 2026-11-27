import 'dart:convert';
import 'dart:math';

import 'package:fx_quiz_legends/core/models/fx_uid.dart';

/// Local profile + stats + ledger. All data lives on-device in this
/// build (SharedPreferences JSON). Balances are derived from the
/// append-only ledger, never written directly by gameplay code.
class CategoryStat {
  CategoryStat({this.answered = 0, this.correct = 0});
  factory CategoryStat.fromJson(Map<String, dynamic> j) => CategoryStat(
        answered: (j['answered'] as num?)?.toInt() ?? 0,
        correct: (j['correct'] as num?)?.toInt() ?? 0,
      );
  int answered;
  int correct;
  double get accuracy => answered == 0 ? 0 : correct / answered;
  Map<String, dynamic> toJson() => {'answered': answered, 'correct': correct};
}

class LedgerEntry {
  LedgerEntry({
    required this.id,
    required this.at,
    required this.source,
    required this.xpDelta,
    required this.coinsDelta,
    required this.balanceAfterXp,
    required this.balanceAfterCoins,
  });
  factory LedgerEntry.fromJson(Map<String, dynamic> j) => LedgerEntry(
        id: j['id'].toString(),
        at: DateTime.parse(j['at'].toString()),
        source: j['source'].toString(),
        xpDelta: (j['xpDelta'] as num).toInt(),
        coinsDelta: (j['coinsDelta'] as num).toInt(),
        balanceAfterXp: (j['balanceAfterXp'] as num).toInt(),
        balanceAfterCoins: (j['balanceAfterCoins'] as num).toInt(),
      );
  final String id;
  final DateTime at;
  final String source;
  final int xpDelta;
  final int coinsDelta;
  final int balanceAfterXp;
  final int balanceAfterCoins;
  Map<String, dynamic> toJson() => {
        'id': id,
        'at': at.toIso8601String(),
        'source': source,
        'xpDelta': xpDelta,
        'coinsDelta': coinsDelta,
        'balanceAfterXp': balanceAfterXp,
        'balanceAfterCoins': balanceAfterCoins,
      };
}

class FriendEntry {
  FriendEntry({required this.fxUid, required this.addedAt, this.nickname});
  factory FriendEntry.fromJson(Map<String, dynamic> j) => FriendEntry(
        fxUid: j['fxUid'].toString(),
        addedAt: DateTime.parse(j['addedAt'].toString()),
        nickname: j['nickname'] as String?,
      );
  final String fxUid;
  final DateTime addedAt;
  final String? nickname;
  Map<String, dynamic> toJson() => {
        'fxUid': fxUid,
        'addedAt': addedAt.toIso8601String(),
        'nickname': nickname,
      };
}

class MatchRecord {
  MatchRecord({
    required this.id,
    required this.at,
    required this.mode,
    required this.category,
    required this.score,
    required this.correct,
    required this.total,
    required this.xpEarned,
    required this.coinsEarned,
    required this.won,
  });
  factory MatchRecord.fromJson(Map<String, dynamic> j) => MatchRecord(
        id: j['id'].toString(),
        at: DateTime.parse(j['at'].toString()),
        mode: j['mode'].toString(),
        category: j['category'].toString(),
        score: (j['score'] as num).toInt(),
        correct: (j['correct'] as num).toInt(),
        total: (j['total'] as num).toInt(),
        xpEarned: (j['xpEarned'] as num).toInt(),
        coinsEarned: (j['coinsEarned'] as num).toInt(),
        won: j['won'] as bool? ?? false,
      );
  final String id;
  final DateTime at;
  final String mode;
  final String category;
  final int score;
  final int correct;
  final int total;
  final int xpEarned;
  final int coinsEarned;
  final bool won;
  Map<String, dynamic> toJson() => {
        'id': id,
        'at': at.toIso8601String(),
        'mode': mode,
        'category': category,
        'score': score,
        'correct': correct,
        'total': total,
        'xpEarned': xpEarned,
        'coinsEarned': coinsEarned,
        'won': won,
      };
}

class AppSettings {
  AppSettings({
    this.notifications = true,
    this.dailyReminder = true,
    this.sound = true,
    this.textScale = 1.0,
    this.reducedMotion = false,
    this.showOnLeaderboard = true,
    this.allowFriendRequests = true,
  });
  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
        notifications: j['notifications'] as bool? ?? true,
        dailyReminder: j['dailyReminder'] as bool? ?? true,
        sound: j['sound'] as bool? ?? true,
        textScale: (j['textScale'] as num?)?.toDouble() ?? 1.0,
        reducedMotion: j['reducedMotion'] as bool? ?? false,
        showOnLeaderboard: j['showOnLeaderboard'] as bool? ?? true,
        allowFriendRequests: j['allowFriendRequests'] as bool? ?? true,
      );
  bool notifications;
  bool dailyReminder;
  bool sound;
  double textScale;
  bool reducedMotion;
  bool showOnLeaderboard;
  bool allowFriendRequests;
  Map<String, dynamic> toJson() => {
        'notifications': notifications,
        'dailyReminder': dailyReminder,
        'sound': sound,
        'textScale': textScale,
        'reducedMotion': reducedMotion,
        'showOnLeaderboard': showOnLeaderboard,
        'allowFriendRequests': allowFriendRequests,
      };
}

class Profile {
  Profile({
    required this.fxUid,
    required this.displayName,
    required this.createdAt,
    this.xp = 0,
    this.coins = 0,
    this.rating = 1000,
    this.matchesPlayed = 0,
    this.wins = 0,
    this.correctAnswers = 0,
    this.totalAnswers = 0,
    this.bestStreak = 0,
    this.perfectScores = 0,
    this.dailyStreak = 0,
    this.lastDailyDate,
    this.lastLoginDate,
    Map<String, CategoryStat>? categoryStats,
    List<String>? bookmarks,
    List<String>? missedQuestionIds,
    List<String>? ownedItems,
    this.equippedAvatar = 'avatar_crimson',
    this.equippedFrame = 'frame_none',
    this.equippedTitle = 'title_rookie',
    List<String>? unlockedAchievements,
    List<FriendEntry>? friends,
    List<LedgerEntry>? ledger,
    List<MatchRecord>? history,
    AppSettings? settings,
  })  : categoryStats = categoryStats ?? {},
        bookmarks = bookmarks ?? [],
        missedQuestionIds = missedQuestionIds ?? [],
        ownedItems =
            ownedItems ?? ['avatar_crimson', 'frame_none', 'title_rookie'],
        unlockedAchievements = unlockedAchievements ?? [],
        friends = friends ?? [],
        ledger = ledger ?? [],
        history = history ?? [],
        settings = settings ?? AppSettings();

  /// Generates a local FX UID for the local-first build. In the full
  /// product this is issued server-side only (DECISIONS.md §1); here
  /// there is no server, so the device generates it once with the
  /// same format rules and it is never regenerated afterwards.
  static String generateLocalFxUid([Random? random]) {
    const chars = '23456789ABCDEFGHJKMNPQRSTUVWXYZ';
    final r = random ?? Random.secure();
    final body = List.generate(8, (_) => chars[r.nextInt(chars.length)]).join();
    return 'FX-$body';
  }

  factory Profile.fresh({required String displayName}) => Profile(
        fxUid: generateLocalFxUid(),
        displayName: displayName,
        createdAt: DateTime.now(),
      );

  factory Profile.fromJson(Map<String, dynamic> j) {
    final cats = <String, CategoryStat>{};
    final rawCats = j['categoryStats'] as Map<String, dynamic>? ?? {};
    for (final e in rawCats.entries) {
      cats[e.key] = CategoryStat.fromJson(e.value as Map<String, dynamic>);
    }
    return Profile(
      fxUid: j['fxUid'].toString(),
      displayName: j['displayName'].toString(),
      createdAt: DateTime.parse(j['createdAt'].toString()),
      xp: (j['xp'] as num?)?.toInt() ?? 0,
      coins: (j['coins'] as num?)?.toInt() ?? 0,
      rating: (j['rating'] as num?)?.toInt() ?? 1000,
      matchesPlayed: (j['matchesPlayed'] as num?)?.toInt() ?? 0,
      wins: (j['wins'] as num?)?.toInt() ?? 0,
      correctAnswers: (j['correctAnswers'] as num?)?.toInt() ?? 0,
      totalAnswers: (j['totalAnswers'] as num?)?.toInt() ?? 0,
      bestStreak: (j['bestStreak'] as num?)?.toInt() ?? 0,
      perfectScores: (j['perfectScores'] as num?)?.toInt() ?? 0,
      dailyStreak: (j['dailyStreak'] as num?)?.toInt() ?? 0,
      lastDailyDate: j['lastDailyDate'] == null
          ? null
          : DateTime.parse(j['lastDailyDate'].toString()),
      lastLoginDate: j['lastLoginDate'] == null
          ? null
          : DateTime.parse(j['lastLoginDate'].toString()),
      categoryStats: cats,
      bookmarks: (j['bookmarks'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      missedQuestionIds: (j['missedQuestionIds'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      ownedItems: (j['ownedItems'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      equippedAvatar: j['equippedAvatar']?.toString() ?? 'avatar_crimson',
      equippedFrame: j['equippedFrame']?.toString() ?? 'frame_none',
      equippedTitle: j['equippedTitle']?.toString() ?? 'title_rookie',
      unlockedAchievements: (j['unlockedAchievements'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      friends: (j['friends'] as List<dynamic>? ?? [])
          .map((e) => FriendEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
      ledger: (j['ledger'] as List<dynamic>? ?? [])
          .map((e) => LedgerEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
      history: (j['history'] as List<dynamic>? ?? [])
          .map((e) => MatchRecord.fromJson(e as Map<String, dynamic>))
          .toList(),
      settings: j['settings'] == null
          ? AppSettings()
          : AppSettings.fromJson(j['settings'] as Map<String, dynamic>),
    );
  }

  final String fxUid;
  String displayName;

  /// Returns a copy of this profile with a different FX UID (used when
  /// Google sign-in claims a fresh UID because the local one was taken).
  /// All stats, ledger, history and settings are carried over unchanged.
  Profile withFxUid(String fxUid) {
    final json = toJson()..['fxUid'] = fxUid;
    return Profile.fromJson(json);
  }
  final DateTime createdAt;
  int xp;
  int coins;
  int rating;
  int matchesPlayed;
  int wins;
  int correctAnswers;
  int totalAnswers;
  int bestStreak;
  int perfectScores;
  int dailyStreak;
  DateTime? lastDailyDate;
  DateTime? lastLoginDate;
  Map<String, CategoryStat> categoryStats;
  List<String> bookmarks;
  List<String> missedQuestionIds;
  List<String> ownedItems;
  String equippedAvatar;
  String equippedFrame;
  String equippedTitle;
  List<String> unlockedAchievements;
  List<FriendEntry> friends;
  List<LedgerEntry> ledger;
  List<MatchRecord> history;
  AppSettings settings;

  double get accuracy => totalAnswers == 0 ? 0 : correctAnswers / totalAnswers;

  bool get isValidUid => FxUid.isValid(fxUid);

  Map<String, dynamic> toJson() => {
        'fxUid': fxUid,
        'displayName': displayName,
        'createdAt': createdAt.toIso8601String(),
        'xp': xp,
        'coins': coins,
        'rating': rating,
        'matchesPlayed': matchesPlayed,
        'wins': wins,
        'correctAnswers': correctAnswers,
        'totalAnswers': totalAnswers,
        'bestStreak': bestStreak,
        'perfectScores': perfectScores,
        'dailyStreak': dailyStreak,
        'lastDailyDate': lastDailyDate?.toIso8601String(),
        'lastLoginDate': lastLoginDate?.toIso8601String(),
        'categoryStats': categoryStats.map((k, v) => MapEntry(k, v.toJson())),
        'bookmarks': bookmarks,
        'missedQuestionIds': missedQuestionIds,
        'ownedItems': ownedItems,
        'equippedAvatar': equippedAvatar,
        'equippedFrame': equippedFrame,
        'equippedTitle': equippedTitle,
        'unlockedAchievements': unlockedAchievements,
        'friends': friends.map((f) => f.toJson()).toList(),
        'ledger': ledger.map((e) => e.toJson()).toList(),
        'history': history.map((e) => e.toJson()).toList(),
        'settings': settings.toJson(),
      };

  String toJsonString() => jsonEncode(toJson());
}

/// A cosmetic shop item. Bought with earned coins only — no real money
/// in this build.
class ShopItem {
  const ShopItem({
    required this.id,
    required this.name,
    required this.kind,
    required this.priceCoins,
    required this.description,
  });
  final String id;
  final String name;
  final String kind; // avatar | frame | title
  final int priceCoins;
  final String description;
}

const List<ShopItem> kShopItems = [
  ShopItem(
      id: 'avatar_crimson',
      name: 'Crimson Legend',
      kind: 'avatar',
      priceCoins: 0,
      description: 'Default crimson avatar. Owned from the start.'),
  ShopItem(
      id: 'avatar_gold',
      name: 'Golden Scholar',
      kind: 'avatar',
      priceCoins: 150,
      description: 'Gold avatar for steady players.'),
  ShopItem(
      id: 'avatar_shadow',
      name: 'Shadow Seeker',
      kind: 'avatar',
      priceCoins: 300,
      description: 'Dark avatar for Horror & Mystery fans.'),
  ShopItem(
      id: 'avatar_brain',
      name: 'Brain Master',
      kind: 'avatar',
      priceCoins: 500,
      description: 'For players with 60%+ accuracy.'),
  ShopItem(
      id: 'frame_none',
      name: 'No Frame',
      kind: 'frame',
      priceCoins: 0,
      description: 'Plain ID card frame.'),
  ShopItem(
      id: 'frame_gold',
      name: 'Gold Frame',
      kind: 'frame',
      priceCoins: 200,
      description: 'A gold border for your FX ID Card.'),
  ShopItem(
      id: 'frame_crimson',
      name: 'Crimson Flame Frame',
      kind: 'frame',
      priceCoins: 400,
      description: 'Burning crimson frame.'),
  ShopItem(
      id: 'title_rookie',
      name: 'Rookie',
      kind: 'title',
      priceCoins: 0,
      description: 'Every legend starts here.'),
  ShopItem(
      id: 'title_scholar',
      name: 'Scholar',
      kind: 'title',
      priceCoins: 120,
      description: 'Title for keen learners.'),
  ShopItem(
      id: 'title_mastermind',
      name: 'Mastermind',
      kind: 'title',
      priceCoins: 350,
      description: 'Title for top scorers.'),
  ShopItem(
      id: 'title_legend',
      name: 'Legend',
      kind: 'title',
      priceCoins: 800,
      description: 'The highest title in the shop.'),
];

ShopItem shopItemById(String id) => kShopItems.firstWhere(
      (i) => i.id == id,
      orElse: () => kShopItems.first,
    );

/// Achievements with real, checkable conditions on local stats.
class AchievementDef {
  const AchievementDef({
    required this.id,
    required this.name,
    required this.description,
    required this.coinReward,
  });
  final String id;
  final String name;
  final String description;
  final int coinReward;
}

const List<AchievementDef> kAchievements = [
  AchievementDef(
      id: 'first_match',
      name: 'First Steps',
      description: 'Finish your first match.',
      coinReward: 20),
  AchievementDef(
      id: 'ten_matches',
      name: 'Regular',
      description: 'Finish 10 matches.',
      coinReward: 50),
  AchievementDef(
      id: 'fifty_correct',
      name: 'Sharp Mind',
      description: 'Answer 50 questions correctly.',
      coinReward: 50),
  AchievementDef(
      id: 'hundred_correct',
      name: 'Century',
      description: 'Answer 100 questions correctly.',
      coinReward: 100),
  AchievementDef(
      id: 'perfect',
      name: 'Flawless',
      description: 'Score a perfect match (all correct).',
      coinReward: 100),
  AchievementDef(
      id: 'streak_5',
      name: 'On Fire',
      description: 'Reach a 5-answer streak in one match.',
      coinReward: 50),
  AchievementDef(
      id: 'daily_3',
      name: 'Daily Habit',
      description: 'Complete the Daily Challenge 3 days in a row.',
      coinReward: 80),
  AchievementDef(
      id: 'first_win',
      name: 'First Victory',
      description: 'Win a ranked, private or team match.',
      coinReward: 50),
  AchievementDef(
      id: 'boss_slayer',
      name: 'Boss Slayer',
      description: 'Defeat a Boss Battle boss.',
      coinReward: 100),
  AchievementDef(
      id: 'bookworm',
      name: 'Bookworm',
      description: 'Bookmark 10 questions.',
      coinReward: 30),
  AchievementDef(
      id: 'level_5',
      name: 'Rising Legend',
      description: 'Reach level 5.',
      coinReward: 100),
  AchievementDef(
      id: 'gold_rank',
      name: 'Gold Standard',
      description: 'Reach Gold rank (rating 1250+) in Ranked Arena.',
      coinReward: 150),
];

/// Local simulated opponents. Clearly labelled as bots everywhere
/// they appear — never presented as real players.
class LocalBot {
  const LocalBot(
      {required this.name, required this.rating, required this.fxUid});
  final String name;
  final int rating;
  final String fxUid;
}

const List<LocalBot> kLocalBots = [
  LocalBot(name: 'QuizBot Nova', rating: 1420, fxUid: 'FX-BOTN0VA1'),
  LocalBot(name: 'QuizBot Vega', rating: 1280, fxUid: 'FX-BOTVEGA2'),
  LocalBot(name: 'QuizBot Orion', rating: 1150, fxUid: 'FX-BOT0R10N'),
  LocalBot(name: 'QuizBot Lyra', rating: 1040, fxUid: 'FX-BOTLYRA3'),
  LocalBot(name: 'QuizBot Rex', rating: 980, fxUid: 'FX-BOTREX44'),
  LocalBot(name: 'QuizBot Mira', rating: 890, fxUid: 'FX-BOTM1RA5'),
];
