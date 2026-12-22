import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/game_scope.dart';
import '../../app/pages.dart';
import '../../app/palette.dart';
import '../../core/models/catalog.dart';
import '../../core/models/economy.dart';
import '../../core/models/stage_data.dart';
import '../../widgets/game_ui.dart';
import '../controllers/puzzle_controller.dart';
import '../models/board.dart';
import '../models/puzzle_fx.dart';
import '../widgets/board_painter.dart';
import '../widgets/truck_strip.dart';
import '../../painters/cat_look.dart';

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
    final loaded = c.collected.length + c.extras.length;
    if (loaded > _seenLoaded) {
      _seenLoaded = loaded;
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
            if (c.dragTo(target)) HapticFeedback.selectionClick();
          }
        },
        child: CustomPaint(
          painter: BoardPainter(c),
          size: Size.infinite,
        ),
      );
    });
  }

  Cell? _cellAt(Offset local) => BoardLayout(_boardSize, c.cols, c.rows).cellAt(local);

  bool _shop = false;

  /// "정말로 그만할까요?" is showing. The clock waits meanwhile.
  bool _quitAsk = false;

  void _askQuit() {
    setState(() => _quitAsk = true);
    c.held = true;
  }

  void _cancelQuit() {
    setState(() => _quitAsk = false);
    c.held = false;
    c.resume();
  }

  void _confirmQuit() {
    setState(() => _quitAsk = false);
    c.held = false;
    c.giveUp();
  }

  void _tapPunch() {
    if (c.togglePunch()) return;
    // None left: offer to buy some. The clock waits meanwhile.
    setState(() => _shop = true);
    c.held = true;
  }

  void _closeShop() {
    setState(() => _shop = false);
    c.held = false;
  }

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
                    _Hud(c: c, onPause: c.pause, onStop: _askQuit),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 4, 10, 12),
                        child: LayoutBuilder(builder: (context, outer) {
                          // The board is usually limited by width; on tall
                          // phones the moving truck fills the space above it.
                          final cell = math.min(outer.maxWidth / c.cols,
                              outer.maxHeight / c.rows);
                          final boardH = cell * c.rows;
                          final spare = outer.maxHeight - boardH;
                          final house = c.game.houseCats;
                          final board = DecoratedBox(
                            position: DecorationPosition.foreground,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: c.punchMode
                                  ? Border.all(color: Palette.pinkShadow, width: 4)
                                  : null,
                            ),
                            child: _board(),
                          );
                          if (spare < 70) return board;
                          return Column(
                            children: [
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: TruckStrip(
                                    loaded: c.collected,
                                    extra: c.extras.length,
                                    slots: StageDef.goal,
                                    look: house.isEmpty ? CatLook.cheese : CatLook.ofCat(house.first),
                                  ),
                                ),
                              ),
                              SizedBox(height: boardH, child: board),
                            ],
                          );
                        }),
                      ),
                    ),
                    _ItemBar(c: c, onPunch: _tapPunch),
                  ],
                ),
                if (c.clearFlash > 0 && c.phase != PuzzlePhase.ended)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Center(
                        child: Opacity(
                          opacity: (c.clearFlash / 0.4).clamp(0.0, 1.0),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const _Banner(text: '이사 완료!', color: Palette.mint),
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                decoration: BoxDecoration(
                                  color: Palette.panel,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: Palette.panelBorder, width: 2),
                                ),
                                child: Text('남은 시간 동안 추가 가구도 옮길 수 있어요',
                                    style: gameText(13.5, weight: FontWeight.w800)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                if (_shop) ...[
                  Positioned.fill(child: Scrim(onTap: _closeShop)),
                  Center(
                    child: _PunchShop(
                      onClose: _closeShop,
                      onBuy: (buy) {
                        final ok = switch (buy) {
                          _PunchBuy.gold => c.game.buyPunchWithGold(),
                          _PunchBuy.one => c.game.buyPunches(),
                          _PunchBuy.bundle => c.game.buyPunches(bundle: true),
                        };
                        if (ok) {
                          _closeShop();
                        } else {
                          setState(() {});
                        }
                      },
                    ),
                  ),
                ],
                if (c.phase == PuzzlePhase.ready)
                  _Countdown(left: c.readyLeft, tip: c.stage.number <= 2),
                if (c.paused && !_quitAsk) ...[
                  const Positioned.fill(child: Scrim()),
                  Center(
                    child: _PauseCard(
                      cleared: c.cleared,
                      onResume: c.resume,
                      onQuit: _askQuit,
                    ),
                  ),
                ],
                if (_quitAsk && c.phase != PuzzlePhase.ended) ...[
                  const Positioned.fill(child: Scrim()),
                  Center(
                    child: _QuitCard(
                      cleared: c.cleared,
                      onStay: _cancelQuit,
                      onQuit: _confirmQuit,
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
                            extras: c.extras,
                            reward: c.reward,
                            junkGold: c.junkGold,
                            diamonds: c.rewardDiamonds,
                            onHome: () => AppNav.backToHome(context),
                            onStages: () => AppNav.backToStages(context),
                          )
                        : _FailCard(
                            lost: c.collected,
                            junkGold: c.junkGold,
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
  const _Hud({required this.c, required this.onPause, required this.onStop});
  final PuzzleController c;
  final VoidCallback onPause;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final stage = c.stage;
    final frac = (c.timeLeft / c.startSeconds).clamp(0.0, 1.0);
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
          if (c.cleared)
            _ExtraCard(
              next: c.phase == PuzzlePhase.ended ? null : c.nextFurniture,
              got: c.extras.length,
              onStop: onStop,
            )
          else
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

/// After the clear: the next extra piece and a button to stop.
class _ExtraCard extends StatelessWidget {
  const _ExtraCard({required this.next, required this.got, required this.onStop});
  final FurnitureKind? next;
  final int got;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('extra-card'),
      height: 58,
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
      decoration: BoxDecoration(
        color: const Color(0xFFE3F7EF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Palette.mintShadow, width: 2.5),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 48,
            child: next == null ? null : FurnitureThumb(kind: next!),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('추가 가구', style: gameText(11.5, color: Palette.mintShadow, weight: FontWeight.w900)),
                Text(next == null ? '-' : FurnitureInfo.of(next!).name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: gameText(15, weight: FontWeight.w900)),
              ],
            ),
          ),
          if (got > 0)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text('+$got',
                  key: const ValueKey('extra-count'),
                  style: gameText(18, color: Palette.mintShadow, weight: FontWeight.w900)),
            ),
          PillButton(
            key: const ValueKey('stop-now'),
            label: '그만하기',
            color: Palette.panel,
            onTap: onStop,
          ),
        ],
      ),
    );
  }
}

/// Items under the board. For now only 냥냥펀치; more can be added here.
class _ItemBar extends StatelessWidget {
  const _ItemBar({required this.c, required this.onPunch});
  final PuzzleController c;
  final VoidCallback onPunch;

  @override
  Widget build(BuildContext context) {
    final left = Economy.punchesPerStage - c.punchesUsed;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      child: Row(
        children: [
          _ItemButton(
            key: const ValueKey('punch'),
            icon: Icons.back_hand_rounded,
            count: c.game.punches,
            active: c.punchMode,
            enabled: c.canUsePunch && c.phase != PuzzlePhase.ended,
            onTap: onPunch,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              c.punchMode
                  ? '부술 블럭을 눌러요 (다시 누르면 취소)'
                  : (c.canUsePunch ? '냥냥펀치 · 이번 판 $left번 더 쓸 수 있어요' : '냥냥펀치는 한 판에 3번까지예요'),
              style: gameText(12.5,
                  color: c.punchMode ? Palette.pinkShadow : Palette.textSoft,
                  weight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

class _ItemButton extends StatelessWidget {
  const _ItemButton({
    super.key,
    required this.icon,
    required this.count,
    required this.active,
    required this.enabled,
    required this.onTap,
  });
  final IconData icon;
  final int count;
  final bool active;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled || active ? onTap : null,
      child: Opacity(
        opacity: enabled || active ? 1 : 0.45,
        child: SizedBox(
          width: 58,
          height: 50,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: active ? Palette.pink : Palette.panel,
                  shape: BoxShape.circle,
                  border: Border.all(color: Palette.outline, width: 2.5),
                  boxShadow: const [BoxShadow(color: Color(0x33000000), offset: Offset(0, 3))],
                ),
                child: Icon(icon, size: 26, color: Palette.outline),
              ),
              Positioned(
                right: 0,
                bottom: -2,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: count > 0 ? Palette.yellow : Palette.gem,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Palette.outline, width: 2),
                  ),
                  child: count > 0
                      ? Text('$count', style: gameText(12, weight: FontWeight.w900))
                      : const Icon(Icons.add_rounded, size: 14, color: Palette.outline),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Buy 냥냥펀치 with diamonds, from inside a stage.
enum _PunchBuy { gold, one, bundle }

class _PunchShop extends StatelessWidget {
  const _PunchShop({required this.onClose, required this.onBuy});
  final VoidCallback onClose;
  final void Function(_PunchBuy buy) onBuy;

  @override
  Widget build(BuildContext context) {
    final game = GameScope.of(context);
    final (n, bundlePrice) = Economy.punchBundle;
    final goldBought = game.punchGoldBought;
    final goldLeft = goldBought < Economy.punchGoldPerDay;
    Widget row(String label, bool enabled, _PunchBuy buy, Key key,
            {String? note}) =>
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            children: [
              const Icon(Icons.back_hand_rounded, size: 22, color: Palette.outline),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: gameText(15, weight: FontWeight.w900)),
                    if (note != null) Text(note, style: gameText(11, color: Palette.textSoft)),
                  ],
                ),
              ),
              buy == _PunchBuy.gold
                  ? PillButton(
                      key: key,
                      label: '${Economy.punchGoldPrice}',
                      leading: const CoinIcon(size: 18),
                      color: Palette.yellow,
                      enabled: enabled,
                      onTap: () => onBuy(buy),
                    )
                  : PillButton(
                      key: key,
                      label: '${buy == _PunchBuy.bundle ? bundlePrice : Economy.punchPrice}',
                      leading: const DiamondIcon(size: 18),
                      color: Palette.gem,
                      enabled: enabled,
                      onTap: () => onBuy(buy),
                    ),
            ],
          ),
        );
    return PopCard(
      key: const ValueKey('punch-shop'),
      width: 300,
      onClose: onClose,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('냥냥펀치가 없어요', textAlign: TextAlign.center, style: gameText(19, weight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text('블럭 하나를 부숴요. 시간은 잠시 멈춰 있어요',
              textAlign: TextAlign.center, style: gameText(12.5, color: Palette.textSoft)),
          row(
            '골드로 1개',
            goldLeft && game.gold >= Economy.punchGoldPrice,
            _PunchBuy.gold,
            const ValueKey('buy-punch-gold'),
            note: goldLeft
                ? '골드로 사기 (오늘 $goldBought/${Economy.punchGoldPerDay})'
                : '오늘은 골드로 다 샀어요 · 내일 다시 살 수 있어요',
          ),
          row('1개', game.diamonds >= Economy.punchPrice, _PunchBuy.one,
              const ValueKey('buy-punch-1')),
          row('$n개', game.diamonds >= bundlePrice, _PunchBuy.bundle,
              const ValueKey('buy-punch-5')),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('가진 골드 ', style: gameText(12.5, color: Palette.textSoft)),
              const CoinIcon(size: 14),
              Text(' ${game.gold}', style: gameText(12.5, weight: FontWeight.w900)),
              Text('   다이아 ', style: gameText(12.5, color: Palette.textSoft)),
              const DiamondIcon(size: 14),
              Text(' ${game.diamonds}', style: gameText(12.5, weight: FontWeight.w900)),
            ],
          ),
          ),
        ],
      ),
    );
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
  const _PauseCard({required this.cleared, required this.onResume, required this.onQuit});
  final bool cleared;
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
          Text(cleared ? '지금 그만둬도 받은 보상과 가구는 그대로예요' : '그만두면 이번 의뢰는 실패로 끝나요',
              textAlign: TextAlign.center,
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
            label: cleared ? '그만하기' : '그만두기',
            icon: Icons.close_rounded,
            color: Palette.panel,
            onTap: onQuit,
          ),
        ],
      ),
    );
  }
}

/// Asks once more before the job ends.
class _QuitCard extends StatelessWidget {
  const _QuitCard({required this.cleared, required this.onStay, required this.onQuit});
  final bool cleared;
  final VoidCallback onStay;
  final VoidCallback onQuit;

  @override
  Widget build(BuildContext context) {
    return PopCard(
      key: const ValueKey('quit-confirm'),
      width: 290,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('정말로 그만할까요?', style: gameText(20, weight: FontWeight.w900)),
          const SizedBox(height: 6),
          Text(cleared ? '받은 보상과 옮긴 가구는 그대로예요' : '그만두면 이번 의뢰는 실패로 끝나요',
              textAlign: TextAlign.center,
              style: gameText(12.5, color: Palette.textSoft)),
          const SizedBox(height: 14),
          PillButton(
            key: const ValueKey('quit-stay'),
            label: '계속하기',
            icon: Icons.play_arrow_rounded,
            color: Palette.mint,
            big: true,
            onTap: onStay,
          ),
          const SizedBox(height: 8),
          PillButton(
            key: const ValueKey('quit-yes'),
            label: '그만하기',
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
    required this.extras,
    required this.reward,
    required this.junkGold,
    required this.diamonds,
    required this.onHome,
    required this.onStages,
  });

  final StageDef stage;
  final List<FurnitureKind> collected;
  final List<FurnitureKind> extras;
  final int reward;
  final int junkGold;
  final int diamonds;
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
          if (extras.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              key: const ValueKey('clear-extras'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFE3F7EF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Palette.mintShadow, width: 2),
              ),
              child: Row(
                children: [
                  Text('추가 가구 +${extras.length}',
                      style: gameText(13, color: Palette.mintShadow, weight: FontWeight.w900)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _names(extras),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: gameText(12, weight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CoinIcon(size: 22),
              const SizedBox(width: 6),
              Text('+${reward + junkGold}', style: gameText(22, weight: FontWeight.w900)),
              if (diamonds > 0) ...[
                const SizedBox(width: 14),
                const DiamondIcon(size: 22),
                const SizedBox(width: 6),
                Text('+$diamonds',
                    key: const ValueKey('clear-diamonds'),
                    style: gameText(22, weight: FontWeight.w900)),
              ],
            ],
          ),
          if (junkGold > 0)
            Text('쓰레기 치움 보너스 +$junkGold 포함',
                key: const ValueKey('clear-junk-gold'),
                style: gameText(12, color: Palette.textSoft, weight: FontWeight.w900)),
          if (diamonds > 0)
            Text('첫 이사 보너스!', style: gameText(12, color: Palette.gemDark, weight: FontWeight.w900)),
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

String _names(List<FurnitureKind> kinds) {
  final counts = <FurnitureKind, int>{};
  for (final k in kinds) {
    counts[k] = (counts[k] ?? 0) + 1;
  }
  return [
    for (final e in counts.entries)
      e.value > 1 ? '${FurnitureInfo.of(e.key).name} ×${e.value}' : FurnitureInfo.of(e.key).name,
  ].join(', ');
}

class _FailCard extends StatelessWidget {
  const _FailCard(
      {required this.lost, required this.junkGold, required this.onRetry, required this.onStages});
  final List<FurnitureKind> lost;
  final int junkGold;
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
          if (junkGold > 0)
            Text('쓰레기를 치운 골드 +$junkGold는 받았어요',
                key: const ValueKey('fail-junk-gold'),
                style: gameText(12, color: Palette.textSoft, weight: FontWeight.w900)),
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
