// Erzeugt von tool/generate_tierdoku.dart – nicht von Hand ändern.
//
// Jede Zeile eines Felds: ein Buchstabe pro Zelle = Farbbereich.
// solution[row] = Spalte des Tiers.

import 'tierdoku_puzzle.dart';

final List<TierDokuPuzzle> tierDokuPuzzles = [
  TierDokuPuzzle.parse(
      ['CAAAA', 'CBBAA', 'CBBAA', 'CCBDA', 'CEEDA'], [4, 2, 0, 3, 1]),
  TierDokuPuzzle.parse(
      ['BCCAC', 'BCCAC', 'BCCCC', 'EEDDD', 'EEDDD'], [3, 0, 2, 4, 1]),
  TierDokuPuzzle.parse(
      ['ABBBC', 'BBBCC', 'DBBCC', 'DDBEC', 'EEEEE'], [0, 2, 4, 1, 3]),
  TierDokuPuzzle.parse(
      ['AAEBBF', 'ACEBBF', 'ACEBBF', 'EEEBDF', 'EEEDDF', 'EEEFFF'],
      [0, 3, 1, 4, 2, 5]),
  TierDokuPuzzle.parse(
      ['AAAAAA', 'AABBCC', 'AABCCC', 'EEEDFC', 'EEEFFF', 'EEFFFF'],
      [0, 2, 5, 3, 1, 4]),
  TierDokuPuzzle.parse(
      ['BAAAAA', 'BAAAAA', 'BBACCC', 'BCCCDD', 'EEDDDD', 'EEFFFF'],
      [2, 0, 3, 5, 1, 4]),
  TierDokuPuzzle.parse(
      ['BBBBAA', 'BBBBCA', 'BBBBCA', 'DDDDCA', 'EEDCCC', 'EEEFFF'],
      [5, 1, 4, 2, 0, 3]),
  TierDokuPuzzle.parse([
    'GGBDAFF',
    'GGBDDDF',
    'GGBDDCF',
    'GEDDDCF',
    'GEEFFFF',
    'GEEEFFF',
    'GGGGFFF'
  ], [
    4,
    2,
    5,
    3,
    1,
    6,
    0
  ]),
  TierDokuPuzzle.parse([
    'EAAAAAB',
    'EAACCCB',
    'EEAACFF',
    'EEDGCFF',
    'EGGGGFF',
    'EGGFFFF',
    'EGGFFFF'
  ], [
    3,
    6,
    4,
    2,
    0,
    5,
    1
  ]),
  TierDokuPuzzle.parse([
    'AAAAAAA',
    'AABBAAD',
    'ACCBBAD',
    'CCCCDDD',
    'CCECGGG',
    'CEECGFF',
    'CCCCGGG'
  ], [
    0,
    3,
    1,
    5,
    2,
    6,
    4
  ]),
  TierDokuPuzzle.parse([
    'AAAACCE',
    'AABACEE',
    'DDDACEG',
    'DDFFCEG',
    'FFFEEEG',
    'FFFFEGG',
    'FFFFFGG'
  ], [
    0,
    2,
    4,
    1,
    5,
    3,
    6
  ]),
  TierDokuPuzzle.parse([
    'AAAAABBB',
    'AABBBBDD',
    'ACCCCDDD',
    'AAEECDDD',
    'AAEFCDDD',
    'AAEFFFDD',
    'AAEEFFDG',
    'EEEEEHDG'
  ], [
    0,
    3,
    1,
    6,
    2,
    4,
    7,
    5
  ]),
  TierDokuPuzzle.parse([
    'AAAAAAAA',
    'CCAAABBB',
    'DCCCCBBB',
    'DFFEBBBB',
    'FFFEBBGG',
    'FFFEGGGG',
    'FHHGGGGG',
    'FHHGGGGG'
  ], [
    5,
    7,
    4,
    0,
    3,
    1,
    6,
    2
  ]),
  TierDokuPuzzle.parse([
    'AAAAABBB',
    'CCCCBBBB',
    'CCCCBBBB',
    'CCCDDDEE',
    'FCCDDEEE',
    'FFGGDEEE',
    'HGGGDDDE',
    'HGGGGDDE'
  ], [
    4,
    6,
    2,
    5,
    7,
    1,
    3,
    0
  ]),
  TierDokuPuzzle.parse([
    'CCCCCCCA',
    'CBDDDCCA',
    'EEEDDDCC',
    'EEEDDDDC',
    'EEEDDDDC',
    'EEEFFDGC',
    'EEEFFGGC',
    'HHHFFGGC'
  ], [
    7,
    1,
    6,
    4,
    0,
    3,
    5,
    2
  ]),
];
