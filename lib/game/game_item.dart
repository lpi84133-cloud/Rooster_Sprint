import '../core/app_assets.dart';

/// Outcome category of a choosable item.
enum ItemOutcome { good, bonus, bad }

/// A single item the rooster can choose during a round.
class GameItem {
  const GameItem({
    required this.id,
    required this.asset,
    required this.name,
    required this.outcome,
    required this.scoreDelta,
    required this.lifeDelta,
    required this.resultMessage,
  });

  final String id;
  final String asset;
  final String name;
  final ItemOutcome outcome;
  final int scoreDelta;
  final int lifeDelta;
  final String resultMessage;

  bool get isSafe => outcome != ItemOutcome.bad;
}

/// The full pool of items used to build each round.
class ItemCatalog {
  ItemCatalog._();

  static const GameItem coin = GameItem(
    id: 'coin',
    asset: AppAssets.coin,
    name: 'Golden Coin',
    outcome: ItemOutcome.good,
    scoreDelta: 10,
    lifeDelta: 0,
    resultMessage: '+10 points! Fortune smiles.',
  );

  static const GameItem gong = GameItem(
    id: 'gong',
    asset: AppAssets.gong,
    name: 'Lucky Gong',
    outcome: ItemOutcome.bonus,
    scoreDelta: 50,
    lifeDelta: 0,
    resultMessage: 'BONUS! +50 points!',
  );

  static const GameItem feather = GameItem(
    id: 'feather',
    asset: AppAssets.feather,
    name: 'Phoenix Feather',
    outcome: ItemOutcome.bonus,
    scoreDelta: 20,
    lifeDelta: 1,
    resultMessage: 'Reborn! +20 points and +1 life!',
  );

  static const GameItem crow = GameItem(
    id: 'crow',
    asset: AppAssets.crow,
    name: 'Shadow Crow',
    outcome: ItemOutcome.bad,
    scoreDelta: 0,
    lifeDelta: -1,
    resultMessage: 'The crow strikes! -1 life.',
  );

  static const GameItem trap = GameItem(
    id: 'trap',
    asset: AppAssets.trap,
    name: 'Spike Trap',
    outcome: ItemOutcome.bad,
    scoreDelta: 0,
    lifeDelta: -1,
    resultMessage: 'Trap sprung! -1 life.',
  );

  static const GameItem guardian = GameItem(
    id: 'guardian',
    asset: AppAssets.guardian,
    name: 'Stone Guardian',
    outcome: ItemOutcome.bad,
    scoreDelta: 0,
    lifeDelta: -1,
    resultMessage: 'The guardian wakes! -1 life.',
  );

  static const GameItem column = GameItem(
    id: 'column',
    asset: AppAssets.column,
    name: 'Falling Column',
    outcome: ItemOutcome.bad,
    scoreDelta: 0,
    lifeDelta: -1,
    resultMessage: 'Crushed! -1 life.',
  );

  static const List<GameItem> good = [coin, gong, feather];
  static const List<GameItem> bad = [crow, trap, guardian, column];
  static const List<GameItem> all = [...good, ...bad];
}
