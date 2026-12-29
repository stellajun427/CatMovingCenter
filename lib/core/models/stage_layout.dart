/// The fixed board of a stage: which cells are holes and where the boxes
/// sit. The same every time the stage is played; only the
/// block colours are random.
class StageLayout {
  StageLayout._(this.holes, this.cages, this.cols, this.rows);

  /// Reads a map, one string per row: 'x' is a hole, '1' a box that breaks
  /// in one hit, '2' a box that needs two hits, '.' a normal cell. The map's
  /// size is the board's size, so stages can be wider or taller.
  factory StageLayout.parse(List<String> map) {
    final holes = <(int, int)>{};
    final cages = <(int, int, int)>[];
    for (var r = 0; r < map.length; r++) {
      for (var c = 0; c < map[r].length; c++) {
        switch (map[r][c]) {
          case 'x':
            holes.add((r, c));
          case '1':
            cages.add((r, c, 1));
          case '2':
            cages.add((r, c, 2));
        }
      }
    }
    return StageLayout._(Set.unmodifiable(holes), List.unmodifiable(cages), map.first.length, map.length);
  }

  /// Cells cut out of the board, as (row, col).
  final Set<(int, int)> holes;

  /// Board size: columns across and rows down.
  final int cols;
  final int rows;

  /// A column with no hole in it: furniture comes down only through these.
  bool clearColumn(int c) => !holes.any((h) => h.$2 == c);

  /// Boxes as (row, col, hits).
  final List<(int, int, int)> cages;

  int get boxes => cages.length;
  int get toughBoxes => cages.where((x) => x.$3 >= 2).length;

  static final List<StageLayout> all = [for (final m in maps) StageLayout.parse(m)];

  /// Stage 1 first. Boards grow with the stages: 7x8 for 1-4 (furniture
  /// has less far to fall), 7x9 for 5-12, 8x9 for 13-18 and 8x10 for 19-24
  /// (a longer way down). Holes sit at the top in stages 1-12, in the
  /// middle of the board in 13-18 and lower down in 19-24, where they get
  /// in the way more. The bottom two rows never have holes, and at least 3
  /// columns side by side have none, so the biggest furniture has a way
  /// down. Every 2 hole cells (at least 1) add a box. 2-hit boxes only from
  /// stage 16.
  static const maps = <List<String>>[
    [ // 1: 7 wide x 8 tall, no boxes
      '.......', '.......', '.......', '.......', '.......',
      '.......', '.......', '.......',
    ],
    [ // 2: 7 wide x 8 tall, no boxes
      '.......', '.......', '.......', '.......', '.......',
      '.......', '.......', '.......',
    ],
    [ // 3: 7 wide x 8 tall, 1 boxes (2 holes, +1)
      'x.....x', '.......', '.......', '...1...', '.......',
      '.......', '.......', '.......',
    ],
    [ // 4: 7 wide x 8 tall, 2 boxes (4 holes, +2)
      'xx....x', 'x......', '.......', '...1...', '..1....',
      '.......', '.......', '.......',
    ],
    [ // 5: 7 wide x 9 tall, 2 boxes (4 holes, +2)
      'x....xx', '......x', '.......', '...1...', '..1....',
      '.......', '.......', '.......', '.......',
    ],
    [ // 6: 7 wide x 9 tall, 2 boxes (4 holes, +2)
      'x.....x', 'x.....x', '.......', '...1...', '..1....',
      '.......', '.......', '.......', '.......',
    ],
    [ // 7: 7 wide x 9 tall, 5 boxes (2 holes, +1)
      'x.....x', '.......', '.......', '.1.1.1.', '.......',
      '..1.1..', '.......', '.......', '.......',
    ],
    [ // 8: 7 wide x 9 tall, 6 boxes (3 holes, +1)
      'xx.....', 'x......', '.1.....', '...1...', '.1...1.',
      '.......', '..1.1..', '.......', '.......',
    ],
    [ // 9: 7 wide x 9 tall, 7 boxes (3 holes, +1)
      '.....xx', '......x', '.......', '.1.1.1.', '..1....',
      '.1.1.1.', '.......', '.......', '.......',
    ],
    [ // 10: 7 wide x 9 tall, 6 boxes (4 holes, +2)
      'x.....x', 'x.....x', '..1.1..', '...1...', '.1...1.',
      '...1...', '.......', '.......', '.......',
    ],
    [ // 11: 7 wide x 9 tall, 7 boxes (4 holes, +2)
      'xx....x', 'x......', '.1...1.', '..111..', '.......',
      '.1...1.', '.......', '.......', '.......',
    ],
    [ // 12: 7 wide x 9 tall, 7 boxes (2 holes, +1)
      'x.....x', '.......', '1.....1', '...1...', '..1.1..',
      '.......', '.1...1.', '.......', '.......',
    ],
    [ // 13: 8 wide x 9 tall, 7 boxes (4 holes middle, +2)
      '........', '........', '.1....1.', 'x..1...x', 'x1....1x',
      '........', '..1..1..', '........', '........',
    ],
    [ // 14: 8 wide x 9 tall, 8 boxes (4 holes middle, +2)
      '........', '........', '.1.1..1.', '.xx.....', '.xx1....',
      '.1....1.', '1..1....', '........', '........',
    ],
    [ // 15: 8 wide x 9 tall, 9 boxes (4 holes middle, +2)
      '........', '........', '........', '1..1...1', 'x.1..1.x',
      'x1....1x', '..1..1..', '........', '........',
    ],
    [ // 16: 8 wide x 9 tall, 7 boxes, 2 of them 2-hit (4 holes middle, +2)
      '........', '........', '.2....1.', '...2.xx.', '.1....1.',
      '.....xx.', '..1..1..', '........', '........',
    ],
    [ // 17: 8 wide x 9 tall, 9 boxes, 3 of them 2-hit (6 holes middle, +3)
      '........', '........', '...2....', 'x2....2x', 'x..1...x',
      'x1....1x', '1..1...1', '........', '........',
    ],
    [ // 18: 8 wide x 9 tall, 8 boxes, 3 of them 2-hit (2 holes middle, +1)
      '........', '........', '........', '2..2...2', '..1xx...',
      '.1....1.', '..1..1..', '........', '........',
    ],
    [ // 19: 8 wide x 10 tall, 7 boxes, 3 of them 2-hit (3 holes lower down, +1)
      '........', '........', '........', '.2.2..2.', '..1.....',
      '.1....1.', 'x..1....', 'xx......', '........', '........',
    ],
    [ // 20: 8 wide x 10 tall, 8 boxes, 4 of them 2-hit (3 holes lower down, +1)
      '........', '........', '...1....', '.2....2.', '...1....',
      '.2....2.', '.1....1x', '......xx', '........', '........',
    ],
    [ // 21: 8 wide x 10 tall, 10 boxes, 6 of them 2-hit (4 holes lower down, +2)
      '........', '........', '.2....2.', '...2....', '.1....1.',
      '2..2...1', 'x2....1x', 'x......x', '........', '........',
    ],
    [ // 22: 8 wide x 10 tall, 7 boxes, 4 of them 2-hit (3 holes lower down, +1)
      '........', '........', '........', '.2.2..2.', '..1.....',
      '.1....2.', '..x1....', '..xx....', '........', '........',
    ],
    [ // 23: 8 wide x 10 tall, 8 boxes, 6 of them 2-hit (2 holes lower down, +1)
      '........', '........', '..2..2..', '........', '.2.2..2.',
      '2.......', '.1....1.', '...xx...', '........', '........',
    ],
    [ // 24: 8 wide x 10 tall, 11 boxes, 8 of them 2-hit (6 holes lower down, +3)
      '........', '........', '........', '.2.2..2.', '1.2..2..',
      'x2....2x', 'x1.2..1x', 'x......x', '........', '........',
    ],
  ];
}
