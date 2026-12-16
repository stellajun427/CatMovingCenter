import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/game_scope.dart';
import '../../app/pages.dart';
import '../../app/palette.dart';
import '../../core/models/catalog.dart';
import '../../core/models/stage_data.dart';
import '../../widgets/game_ui.dart';
import '../controllers/puzzle_controller.dart';
import '../models/board.dart';
import '../models/puzzle_fx.dart';
import '../widgets/board_painter.dart';
import '../widgets/truck_strip.dart';

/// The 3-match moving job.
class PuzzlePage extends StatefulWidget {
  const PuzzlePage({super.key, required this.stage});

  final StageDef stage;

  @override
  State<PuzzlePage> createState() => _PuzzlePageState();
}

class _PuzzlePageState extends State<PuzzlePage> with SingleTickerProviderStateMixin {
  PuzzleController? _controller;
  Ticker? _ticker;
  Duration _last = Duration.zero;
  Size _boardSize = Size.zero;

  PuzzleController get c => _controller!;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) return;
    final game = GameScope.read(context);
    _controller = PuzzleController(game: game, stage: widget.stage)
      ..addListener(_buzz);
    if (game.runTimers) {
      _ticker = createTicker(_tick)..start();
    } else {
      c.startNow();
    }
  }

  int _seenLoaded = 0;

  /// A little buzz when a piece of furniture is loaded onto the truck.
  void _buzz() {
    if (c.collected.length > _seenLoaded) {
      _seenLoaded = c.collected.length;
      HapticFeedback.mediumImpact();
    }
  }

  void _tick(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = elapsed;
    c.tick(dt);
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _controller?.dispose();
    super.dispose();
  }

  Widget _board() {
    return LayoutBuilder(builder: (context, box) {
      _boardSize = box.biggest;
      return GestureDetector(
        key: const ValueKey('puzzle-board'),
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) {
          final cell = _cellAt(d.localPosition);
          if (cell != null) c.tapCell(cell);
        },
        onPanStart: (d) {
          final cell = _cellAt(d.localPosition);
          if (cell != null) c.pressCell(cell);
        },
        onPanUpdate: (d) {
          final cell = _cellAt(d.localPosition);
          if (cell != null && c.selected != null && cell != c.selected) {
            // Only one step at a time, along the main direction.
            final (sr, sc) = c.selected!;
            final dr = cell.$1 - sr;
            final dc = cell.$2 - sc;
            final target = dr.abs() >= dc.abs()
                ? (sr + dr.sign, sc)
                : (sr, sc + dc.sign);
            c.dragTo(target);
            HapticFeedback.selectionClick();
          }
        },
        child: CustomPaint(
          painter: BoardPainter(c),
          size: Size.infinite,
        ),
      );
    });
  }

  Cell? _cellAt(Offset local) => BoardLayout(_boardSize).cellAt(local);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) => PopScope(
        canPop: c.phase == PuzzlePhase.ended,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) c.paused ? c.resume() : c.pause();
        },
        child: Scaffold(
          backgroundColor: const Color(0xFFFFE9CC),
          body: SafeArea(
            child: Stack(
              children: [
                Column(
                  children: [
                    _Hud(c: c, onPause: c.pause),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 4, 10, 12),
                        child: LayoutBuilder(builder: (context, outer) {
                          // The board is usually limited by width; on tall
                          // phones the moving truck fills the space above it.
                          final cell = math.min(outer.maxWidth / PuzzleController.cols,
                              outer.maxHeight / PuzzleController.rows);
                          final boardH = cell * PuzzleController.rows;
                          final spare = outer.maxHeight - boardH;
                          final house = c.game.houseCats;
                          final board = _board();
                          if (spare < 70) return board;
                          return Column(
                            children: [
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: TruckStrip(
                                    loaded: c.collected,
                                    slots: StageDef.goal,
                                    breed: house.isEmpty ? CatBreed.cheese : house.first.breed,
                                  ),
                                ),
                              ),
                              SizedBox(height: boardH, child: board),
                            ],
                          );
                        }),
                      ),
                    ),
                  ],
                ),
                if (c.phase == PuzzlePhase.ready)
                  _Countdown(left: c.readyLeft, tip: c.stage.number <= 2),
                if (c.paused) ...[
                  const Positioned.fill(child: Scrim()),
                  Center(
                    child: _PauseCard(
                      onResume: c.resume,
                      onQuit: c.giveUp,
                    ),
                  ),
                ],
                if (c.phase == PuzzlePhase.ended && !c.showResult)
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: c.skipToResult,
                      child: Center(
                        child: _Banner(
                          text: c.result == PuzzleResult.cleared ? '이사 완료!' : '시간 초과!',
                          color: c.result == PuzzleResult.cleared ? Palette.mint : Palette.bad,
                        ),
                      ),
                    ),
                  ),
                if (c.showResult) ...[
                  const Positioned.fill(child: Scrim()),
                  Center(
                    child: c.result == PuzzleResult.cleared
                        ? _ClearCard(
                            stage: widget.stage,
                            collected: c.collected,
                            reward: c.reward,
                            onHome: () => AppNav.backToHome(context),
                            onStages: () => AppNav.backToStages(context),
                          )
                        : _FailCard(
                            lost: c.collected,
                            onRetry: () => AppNav.retry(context, widget.stage),
                            onStages: () => AppNav.backToStages(context),
                          ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Top of the game: pause, the job name, the clock and the furniture slots.
class _Hud extends StatelessWidget {
  const _Hud({required this.c, required this.onPause});
  final PuzzleController c;
  final VoidCallback onPause;

  @override
  Widget build(BuildContext context) {
    final stage = c.stage;
    final frac = (c.timeLeft / stage.seconds).clamp(0.0, 1.0);
    final low = c.timeLeft < 15;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
      child: Column(
        children: [
          Row(
            children: [
              RoundIconButton(key: const ValueKey('pause'), icon: Icons.pause_rounded, onTap: onPause),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${stage.number}. ${stage.title}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: gameText(16, weight: FontWeight.w900)),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.timer_rounded, size: 18, color: low ? Palette.bad : Palette.text),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Container(
                            height: 14,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Palette.outline, width: 2),
                            ),
                            child: FractionallySizedBox(
                              alignment: Alignment.centerLeft,
                              widthFactor: frac,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: low ? Palette.bad : Palette.mint,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        SizedBox(
                          width: 44,
                          child: Text('${c.timeLeft.ceil()}',
                              maxLines: 1,
                              softWrap: false,
                              key: const ValueKey('time-left'),
                              textAlign: TextAlign.right,
                              style: gameText(15,
                                  color: low ? Palette.bad : Palette.text, weight: FontWeight.w900)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 0; i < stage.furniture.length; i++)
                Expanded(
                  child: _Slot(
                    kind: stage.furniture[i],
                    got: _gotCount(stage.furniture[i], i),
                    next: i == c.dropped && c.phase != PuzzlePhase.ended,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// Slot [i] is filled when that furniture has been collected (counting
  /// repeats of the same kind in order).
  bool _gotCount(FurnitureKind kind, int i) {
    final before = c.stage.furniture.take(i).where((k) => k == kind).length;
    return c.collected.where((k) => k == kind).length > before;
  }
}

class _Slot extends StatelessWidget {
  const _Slot({required this.kind, required this.got, required this.next});
  final FurnitureKind kind;
  final bool got;
  final bool next;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Container(
        height: 58,
        decoration: BoxDecoration(
          color: got ? const Color(0xFFE3F7EF) : Colors.white.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: got ? Palette.mintShadow : (next ? Palette.yellowShadow : Palette.panelBorder),
            width: got || next ? 2.5 : 2,
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: Opacity(
                opacity: got ? 1 : 0.45,
                child: Padding(padding: const EdgeInsets.all(3), child: FurnitureThumb(kind: kind)),
              ),
            ),
            if (got)
              const Positioned(
                right: 3,
                top: 3,
                child: Icon(Icons.check_circle_rounded, size: 18, color: Palette.ok),
              )
            else if (next)
              Positioned(
                left: 4,
                top: 2,
                child: Text('다음', style: gameText(10, color: Palette.yellowShadow, weight: FontWeight.w900)),
              ),
          ],
        ),
      ),
    );
  }
}

class _Countdown extends StatelessWidget {
  const _Countdown({required this.left, this.tip = false});
  final double left;
  final bool tip;

  @override
  Widget build(BuildContext context) {
    final go = left < 0.6;
    final k = go ? 1 - left / 0.6 : (PuzzleController.readySeconds - left) % 1;
    return Positioned.fill(
      child: IgnorePointer(
        child: Container(
          color: Colors.black.withValues(alpha: 0.15),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Transform.scale(
                  scale: 1 + 0.2 * math.sin(k * math.pi),
                  child: _Banner(text: go ? '시작!' : '준비', color: go ? Palette.yellow : Palette.panel),
                ),
                if (tip) ...[
                  const SizedBox(height: 18),
                  Container(
                    key: const ValueKey('ready-tip'),
                    margin: const EdgeInsets.symmetric(horizontal: 28),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: Palette.panel,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Palette.panelBorder, width: 2),
                    ),
                    child: Text(
                      '블럭을 맞춰 가구를 빨간 점선 아래까지 내리면\n트럭에 실려요. 가구 3개를 실으면 이사 완료!',
                      textAlign: TextAlign.center,
                      style: gameText(14, weight: FontWeight.w700),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 12),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: Palette.outline, width: 3),
        boxShadow: const [BoxShadow(color: Color(0x33000000), offset: Offset(0, 5))],
      ),
      child: Text(text, style: gameText(34, weight: FontWeight.w900)),
    );
  }
}

class _PauseCard extends StatelessWidget {
  const _PauseCard({required this.onResume, required this.onQuit});
  final VoidCallback onResume;
  final VoidCallback onQuit;

  @override
  Widget build(BuildContext context) {
    return PopCard(
      key: const ValueKey('pause-card'),
      width: 290,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('잠깐 쉬어요', style: gameText(20, weight: FontWeight.w900)),
          const SizedBox(height: 6),
          Text('그만두면 이번 의뢰는 실패로 끝나요',
              style: gameText(12.5, color: Palette.textSoft)),
          const SizedBox(height: 14),
          PillButton(
            key: const ValueKey('resume'),
            label: '계속하기',
            icon: Icons.play_arrow_rounded,
            color: Palette.mint,
            big: true,
            onTap: onResume,
          ),
          const SizedBox(height: 8),
          PillButton(
            key: const ValueKey('give-up'),
            label: '그만두기',
            icon: Icons.close_rounded,
            color: Palette.panel,
            onTap: onQuit,
          ),
        ],
      ),
    );
  }
}

class _ClearCard extends StatelessWidget {
  const _ClearCard({
    required this.stage,
    required this.collected,
    required this.reward,
    required this.onHome,
    required this.onStages,
  });

  final StageDef stage;
  final List<FurnitureKind> collected;
  final int reward;
  final VoidCallback onHome;
  final VoidCallback onStages;

  @override
  Widget build(BuildContext context) {
    return PopCard(
      key: const ValueKey('clear-card'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('이사 완료!', style: gameText(24, weight: FontWeight.w900)),
          Text('${stage.customer}네 가족이 고마워해요', style: gameText(13, color: Palette.textSoft)),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final k in collected)
                Expanded(
                  child: Column(
                    children: [
                      SizedBox(height: 64, child: FurnitureThumb(kind: k)),
                      Text(FurnitureInfo.of(k).name, style: gameText(12, weight: FontWeight.w900)),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CoinIcon(size: 22),
              const SizedBox(width: 6),
              Text('+$reward', style: gameText(22, weight: FontWeight.w900)),
            ],
          ),
          const SizedBox(height: 4),
          Text('가구는 집의 가구 탭에 들어갔어요', style: gameText(12, color: Palette.textSoft)),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: PillButton(
                  key: const ValueKey('clear-stages'),
                  label: '의뢰 목록',
                  icon: Icons.list_rounded,
                  color: Palette.panel,
                  onTap: onStages,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PillButton(
                  key: const ValueKey('clear-home'),
                  label: '집으로',
                  icon: Icons.home_rounded,
                  color: Palette.mint,
                  onTap: onHome,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FailCard extends StatelessWidget {
  const _FailCard({required this.lost, required this.onRetry, required this.onStages});
  final List<FurnitureKind> lost;
  final VoidCallback onRetry;
  final VoidCallback onStages;

  @override
  Widget build(BuildContext context) {
    return PopCard(
      key: const ValueKey('fail-card'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('이사 실패', style: gameText(24, weight: FontWeight.w900)),
          const SizedBox(height: 6),
          Text(
            lost.isEmpty
                ? '시간 안에 가구를 다 옮기지 못했어요'
                : '모은 가구 ${lost.length}개는 다시 돌려드렸어요',
            textAlign: TextAlign.center,
            style: gameText(13, color: Palette.textSoft),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: PillButton(
                  key: const ValueKey('fail-stages'),
                  label: '의뢰 목록',
                  icon: Icons.list_rounded,
                  color: Palette.panel,
                  onTap: onStages,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PillButton(
                  key: const ValueKey('fail-retry'),
                  label: '다시 하기',
                  icon: Icons.refresh_rounded,
                  onTap: onRetry,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
