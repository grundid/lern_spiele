import 'package:shared_preferences/shared_preferences.dart';

import '../bewegung/move_progress.dart';
import 'puck_game.dart';

/// Stufe und Sterne beim Puck-Duell. Eine Runde geht bis zu so vielen
/// Punkten; die eigenen Punkte bestimmen die Sterne.
class PuckProgress extends MoveProgress<PuckTier> {
  /// Für Tests: ohne Speicherung.
  PuckProgress.inMemory() : super(null, _key, PuckTier.values);

  PuckProgress._(SharedPreferences prefs, String prefix)
      : super(prefs, '$prefix$_key', PuckTier.values);

  static const _key = 'puck_v1';
  static const goals = [3, 5, 10];

  @override
  List<int> roundsFor(PuckTier tier) => goals;

  static Future<PuckProgress> load({String prefix = ''}) async =>
      PuckProgress._(await SharedPreferences.getInstance(), prefix);
}
