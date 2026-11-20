import 'lab_levels_data.dart';
import 'lab_state.dart';

/// Ein Level im Farbenlabor.
class LabLevel {
  const LabLevel(this.number, this.data);

  final int number;
  final String data;

  LabState get start => LabState.parse(data);
  int get colors => start.colorCount;
  int get tubes => start.tubes.length;
}

/// 20 Level von 3 bis 10 Farben (erzeugt mit tool/generate_farbenlabor.dart).
final List<LabLevel> labLevels = [
  for (var i = 0; i < labLevelData.length; i++)
    LabLevel(i + 1, labLevelData[i]),
];
