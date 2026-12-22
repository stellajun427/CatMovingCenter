/// The fixed board of a stage: holes cut off the top of some columns and
/// where the boxes sit. The same every time the stage is played; only the
/// block colours are random.
class StageLayout {
  StageLayout._(this.cut, this.cages, this.rows);

  /// Reads a map, one string per row: 'x' is a hole, '1' a box that breaks
  /// in one hit, '2' a box that needs two hits, '.' a normal cell. The map's
  /// size is the board's size, so stages can be wider or taller.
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
    return StageLayout._(List.unmodifiable(cut), List.unmodifiable(cages), map.length);
  }

  /// Hole cells cut off the top of each column.
  final List<int> cut;

  /// Board size: columns across and rows down.
  int get cols => cut.length;
  final int rows;

  /// Boxes as (row, col, hits).
  final List<(int, int, int)> cages;

  int get boxes => cages.length;
  int get toughBoxes => cages.where((x) => x.$3 >= 2).length;

  static final List<StageLayout> all = [for (final m in maps) StageLayout.parse(m)];

  /// Stage 1 first. Boards grow with the stages: 7x8 for 1-4 (furniture
  /// has less far to fall), 7x9 for 5-12, 8x9 for 13-18 and 8x10 for 19-24
  /// (a longer way down). Holes only at the top of edge columns, so every column
  /// reaches the bottom and furniture always has a way down. Holes at the
  /// top make a stage easier, so every 2 hole cells (at least 1) add a box
  /// to make up for it. 2-hit boxes only from stage 16.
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
    [ // 13: 8 wide x 9 tall, 7 boxes (4 holes, +2)
      'xx......', 'xx......', '.1....1.', '...1....', '.1....1.',
      '........', '..1..1..', '........', '........',
    ],
    [ // 14: 8 wide x 9 tall, 8 boxes (4 holes, +2)
      '......xx', '......xx', '.1.1..1.', '........', '...1....',
      '.1....1.', '1..1....', '........', '........',
    ],
    [ // 15: 8 wide x 9 tall, 9 boxes (4 holes, +2)
      'x......x', 'x......x', '........', '1..1...1', '..1..1..',
      '.1....1.', '..1..1..', '........', '........',
    ],
    [ // 16: 8 wide x 9 tall, 7 boxes, 2 of them 2-hit (4 holes, +2)
      'xx....x.', 'x.......', '.2....1.', '...2....', '.1....1.',
      '........', '..1..1..', '........', '........',
    ],
    [ // 17: 8 wide x 9 tall, 9 boxes, 3 of them 2-hit (6 holes, +3)
      'x......x', 'x......x', 'x..2...x', '.2....2.', '...1....',
      '.1....1.', '1..1...1', '........', '........',
    ],
    [ // 18: 8 wide x 9 tall, 8 boxes, 3 of them 2-hit (2 holes, +1)
      '.x....x.', '........', '........', '2..2...2', '..1.....',
      '.1....1.', '..1..1..', '........', '........',
    ],
    [ // 19: 8 wide x 10 tall, 7 boxes, 3 of them 2-hit (3 holes, +1)
      'xx......', 'x.......', '........', '.2.2..2.', '..1.....',
      '.1....1.', '...1....', '........', '........', '........',
    ],
    [ // 20: 8 wide x 10 tall, 8 boxes, 4 of them 2-hit (3 holes, +1)
      '......xx', '.......x', '...1....', '.2....2.', '...1....',
      '.2....2.', '.1....1.', '........', '........', '........',
    ],
    [ // 21: 8 wide x 10 tall, 10 boxes, 6 of them 2-hit (4 holes, +2)
      'x......x', 'x......x', '.2....2.', '...2....', '.1....1.',
      '2..2...1', '.2....1.', '........', '........', '........',
    ],
    [ // 22: 8 wide x 10 tall, 7 boxes, 4 of them 2-hit (3 holes, +1)
      'xx......', 'x.......', '........', '.2.2..2.', '..1.....',
      '.1....2.', '...1....', '........', '........', '........',
    ],
    [ // 23: 8 wide x 10 tall, 8 boxes, 6 of them 2-hit (2 holes, +1)
      'x......x', '........', '..2..2..', '........', '.2.2..2.',
      '2.......', '.1....1.', '........', '........', '........',
    ],
    [ // 24: 8 wide x 10 tall, 11 boxes, 8 of them 2-hit (6 holes, +3)
      'x......x', 'x......x', 'x......x', '.2.2..2.', '1.2..2..',
      '.2....2.', '.1.2..1.', '........', '........', '........',
    ],
  ];
}
