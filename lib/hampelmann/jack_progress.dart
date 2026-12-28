import 'package:shared_preferences/shared_preferences.dart';

import '../bewegung/move_progress.dart';
import 'jack_counter.dart';

/// Stufe und Sterne beim Hampelmann.
class JackProgress extends MoveProgress<JackTier> {
  /// Für Tests: ohne Speicherung.
  JackProgress.inMemory() : super(null, _key, JackTier.values);

  JackProgress._(SharedPreferences prefs, String prefix)
      : super(prefs, '$prefix$_key', JackTier.values);

  static const _key = 'hampelmann_v1';

  static Future<JackProgress> load({String prefix = ''}) async =>
      JackProgress._(await SharedPreferences.getInstance(), prefix);
}
