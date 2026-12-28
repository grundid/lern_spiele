import 'package:shared_preferences/shared_preferences.dart';

import '../bewegung/move_progress.dart';
import 'beam_game.dart';

/// Stufe und Sterne beim Balkenhüpfen.
class BeamProgress extends MoveProgress<BeamTier> {
  /// Für Tests: ohne Speicherung.
  BeamProgress.inMemory() : super(null, _key, BeamTier.values);

  BeamProgress._(SharedPreferences prefs, String prefix)
      : super(prefs, '$prefix$_key', BeamTier.values);

  static const _key = 'balken_v1';

  @override
  List<int> roundsFor(BeamTier tier) =>
      tier == BeamTier.pro ? const [10, 20, 30] : super.roundsFor(tier);

  static Future<BeamProgress> load({String prefix = ''}) async =>
      BeamProgress._(await SharedPreferences.getInstance(), prefix);
}
