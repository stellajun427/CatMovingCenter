/// The fixed board of a stage: holes cut off the top of some columns and
/// where the boxes sit. The same every time the stage is played; only the
/// block colours are random.
class StageLayout {
  StageLayout._(this.cut, this.cages);

  /// Reads a map of 9 rows x 7 columns: 'x' is a hole, '1' a box that
  /// breaks in one hit, '2' a box that needs two hits, '.' a normal cell.
  factory StageLayout.parse(List<String> map) {
    final cut = List.filled(map.first.length, 0);
    final cages = <(int, int, int)>[];
    for (var r = 0; r < map.length; r++) {
      for (var c = 0; c < map[r].length; c++) {
        switch (map[r][c]) {
          case 'x':
            cut[c] = r + 1;
          case '1':
            cages.add((r, c, 1));
          case '2':
            cages.add((r, c, 2));
        }
      }
    }
    return StageLayout._(List.unmodifiable(cut), List.unmodifiable(cages));
  }

  /// Hole cells cut off the top of each column.
  final List<int> cut;

  /// Boxes as (row, col, hits).
  final List<(int, int, int)> cages;

  int get boxes => cages.length;
  int get toughBoxes => cages.where((x) => x.$3 >= 2).length;

  static final List<StageLayout> all = [for (final m in maps) StageLayout.parse(m)];

  static const _plain = [
    '.......', '.......', '.......', '.......', '.......',
    '.......', '.......', '.......', '.......',
  ];

  /// Stage 1 first. Holes only at the top of edge columns, so every column
  /// reaches the bottom and furniture always has a way down. Boxes from
  /// stage 7, 2-hit boxes only from stage 16.
  static const maps = <List<String>>[
    _plain, // 1
    _plain, // 2
    [ // 3
      'x.....x', '.......', '.......', '.......', '.......',
      '.......', '.......', '.......', '.......',
    ],
    [ // 4
      'xx....x', 'x......', '.......', '.......', '.......',
      '.......', '.......', '.......', '.......',
    ],
    [ // 5
      'x....xx', '......x', '.......', '.......', '.......',
      '.......', '.......', '.......', '.......',
    ],
    [ // 6
      'x.....x', 'x.....x', '.......', '.......', '.......',
      '.......', '.......', '.......', '.......',
    ],
    [ // 7: 4 boxes
      'x.....x', '.......', '.......', '.1...1.', '.......',
      '..1.1..', '.......', '.......', '.......',
    ],
    [ // 8: 5 boxes
      'xx.....', 'x......', '.......', '...1...', '.1...1.',
      '.......', '..1.1..', '.......', '.......',
    ],
    [ // 9: 6 boxes
      '.....xx', '......x', '.......', '.1.1.1.', '.......',
      '.1.1.1.', '.......', '.......', '.......',
    ],
    [ // 10: 4 boxes
      'x.....x', 'x.....x', '..1.1..', '.......', '.1...1.',
      '.......', '.......', '.......', '.......',
    ],
    [ // 11: 5 boxes
      'xx....x', 'x......', '.......', '..111..', '.......',
      '.1...1.', '.......', '.......', '.......',
    ],
    [ // 12: 6 boxes
      'x.....x', '.......', '1.....1', '.......', '..1.1..',
      '.......', '.1...1.', '.......', '.......',
    ],
    [ // 13: 5 boxes
      'xx.....', 'xx.....', '.......', '...1...', '.1...1.',
      '.......', '..1.1..', '.......', '.......',
    ],
    [ // 14: 6 boxes
      '.....xx', '.....xx', '.1...1.', '.......', '...1...',
      '.1...1.', '...1...', '.......', '.......',
    ],
    [ // 15: 7 boxes
      'x.....x', 'x.....x', '.......', '1..1..1', '.......',
      '.1...1.', '..1.1..', '.......', '.......',
    ],
    [ // 16: 5 boxes, 1 of them 2-hit
      'xx...x.', 'x......', '.......', '...2...', '.1...1.',
      '.......', '..1.1..', '.......', '.......',
    ],
    [ // 17: 6 boxes, 2 of them 2-hit
      'x.....x', 'x.....x', 'x.....x', '.2...2.', '...1...',
      '.1...1.', '...1...', '.......', '.......',
    ],
    [ // 18: 7 boxes, 3 of them 2-hit
      '.x...x.', '.......', '.......', '2..2..2', '.......',
      '.1...1.', '..1.1..', '.......', '.......',
    ],
    [ // 19: 6 boxes, 3 of them 2-hit
      'xx.....', 'x......', '.......', '.2.2.2.', '.......',
      '.1...1.', '...1...', '.......', '.......',
    ],
    [ // 20: 7 boxes, 4 of them 2-hit
      '.....xx', '......x', '.......', '.2...2.', '...1...',
      '.2...2.', '.1...1.', '.......', '.......',
    ],
    [ // 21: 8 boxes, 5 of them 2-hit
      'x.....x', 'x.....x', '.2...2.', '...2...', '.1...1.',
      '...2...', '.2...1.', '.......', '.......',
    ],
    [ // 22: 6 boxes, 4 of them 2-hit
      'xx.....', 'x......', '.......', '.2.2.2.', '.......',
      '.1...2.', '...1...', '.......', '.......',
    ],
    [ // 23: 7 boxes, 5 of them 2-hit
      'x.....x', '.......', '..2.2..', '.......', '.2.2.2.',
      '.......', '.1...1.', '.......', '.......',
    ],
    [ // 24: 8 boxes, 6 of them 2-hit
      'x.....x', 'x.....x', 'x.....x', '.2.2.2.', '.......',
      '.2...2.', '.1.2.1.', '.......', '.......',
    ],
  ];
}
