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
  /// reaches the bottom and furniture always has a way down. Holes at the
  /// top make a stage easier, so every 2 hole cells (at least 1) add a box
  /// to make up for it. 2-hit boxes only from stage 16.
  static const maps = <List<String>>[
    _plain, // 1
    _plain, // 2
    [ // 3: 1 boxes (2 holes, +1)
      'x.....x', '.......', '.......', '...1...', '.......',
      '.......', '.......', '.......', '.......',
    ],
    [ // 4: 2 boxes (4 holes, +2)
      'xx....x', 'x......', '.......', '...1...', '..1....',
      '.......', '.......', '.......', '.......',
    ],
    [ // 5: 2 boxes (4 holes, +2)
      'x....xx', '......x', '.......', '...1...', '..1....',
      '.......', '.......', '.......', '.......',
    ],
    [ // 6: 2 boxes (4 holes, +2)
      'x.....x', 'x.....x', '.......', '...1...', '..1....',
      '.......', '.......', '.......', '.......',
    ],
    [ // 7: 5 boxes (2 holes, +1)
      'x.....x', '.......', '.......', '.1.1.1.', '.......',
      '..1.1..', '.......', '.......', '.......',
    ],
    [ // 8: 6 boxes (3 holes, +1)
      'xx.....', 'x......', '.1.....', '...1...', '.1...1.',
      '.......', '..1.1..', '.......', '.......',
    ],
    [ // 9: 7 boxes (3 holes, +1)
      '.....xx', '......x', '.......', '.1.1.1.', '..1....',
      '.1.1.1.', '.......', '.......', '.......',
    ],
    [ // 10: 6 boxes (4 holes, +2)
      'x.....x', 'x.....x', '..1.1..', '...1...', '.1...1.',
      '...1...', '.......', '.......', '.......',
    ],
    [ // 11: 7 boxes (4 holes, +2)
      'xx....x', 'x......', '.1...1.', '..111..', '.......',
      '.1...1.', '.......', '.......', '.......',
    ],
    [ // 12: 7 boxes (2 holes, +1)
      'x.....x', '.......', '1.....1', '...1...', '..1.1..',
      '.......', '.1...1.', '.......', '.......',
    ],
    [ // 13: 7 boxes (4 holes, +2)
      'xx.....', 'xx.....', '.1...1.', '...1...', '.1...1.',
      '.......', '..1.1..', '.......', '.......',
    ],
    [ // 14: 8 boxes (4 holes, +2)
      '.....xx', '.....xx', '.1.1.1.', '.......', '...1...',
      '.1...1.', '1..1...', '.......', '.......',
    ],
    [ // 15: 9 boxes (4 holes, +2)
      'x.....x', 'x.....x', '.......', '1..1..1', '..1.1..',
      '.1...1.', '..1.1..', '.......', '.......',
    ],
    [ // 16: 7 boxes, 2 of them 2-hit (4 holes, +2)
      'xx...x.', 'x......', '.2...1.', '...2...', '.1...1.',
      '.......', '..1.1..', '.......', '.......',
    ],
    [ // 17: 9 boxes, 3 of them 2-hit (6 holes, +3)
      'x.....x', 'x.....x', 'x..2..x', '.2...2.', '...1...',
      '.1...1.', '1..1..1', '.......', '.......',
    ],
    [ // 18: 8 boxes, 3 of them 2-hit (2 holes, +1)
      '.x...x.', '.......', '.......', '2..2..2', '..1....',
      '.1...1.', '..1.1..', '.......', '.......',
    ],
    [ // 19: 7 boxes, 3 of them 2-hit (3 holes, +1)
      'xx.....', 'x......', '.......', '.2.2.2.', '..1....',
      '.1...1.', '...1...', '.......', '.......',
    ],
    [ // 20: 8 boxes, 4 of them 2-hit (3 holes, +1)
      '.....xx', '......x', '...1...', '.2...2.', '...1...',
      '.2...2.', '.1...1.', '.......', '.......',
    ],
    [ // 21: 10 boxes, 6 of them 2-hit (4 holes, +2)
      'x.....x', 'x.....x', '.2...2.', '...2...', '.1...1.',
      '2..2..1', '.2...1.', '.......', '.......',
    ],
    [ // 22: 7 boxes, 4 of them 2-hit (3 holes, +1)
      'xx.....', 'x......', '.......', '.2.2.2.', '..1....',
      '.1...2.', '...1...', '.......', '.......',
    ],
    [ // 23: 8 boxes, 6 of them 2-hit (2 holes, +1)
      'x.....x', '.......', '..2.2..', '.......', '.2.2.2.',
      '2......', '.1...1.', '.......', '.......',
    ],
    [ // 24: 11 boxes, 8 of them 2-hit (6 holes, +3)
      'x.....x', 'x.....x', 'x.....x', '.2.2.2.', '1.2.2..',
      '.2...2.', '.1.2.1.', '.......', '.......',
    ],
  ];
}
