import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/game_scope.dart';
import '../../app/pages.dart';
import '../../app/palette.dart';
import '../../core/controllers/game_controller.dart';
import '../../core/korean.dart';
import '../../core/models/catalog.dart';
import '../../core/models/economy.dart';
import '../../core/models/save_data.dart';
import '../../game/house_geometry.dart';
import '../../painters/world_painter.dart';
import '../../widgets/bottom_nav.dart';
import '../../widgets/furniture_panel.dart';
import '../../widgets/game_ui.dart';
import '../../widgets/shop_cards.dart';
import '../controllers/home_controller.dart';
import '../models/home_model.dart';

/// The cats' house: cats wander and earn gold, the 가구 tab places and
/// upgrades furniture, and the nav bar leads to moving jobs and the cat list.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with TickerProviderStateMixin {
  HomeController? _controller;
  late GameController _game;
  final GlobalKey _worldKey = GlobalKey();
  Ticker? _ticker;
  Duration _last = Duration.zero;

  late final AnimationController _panel = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );

  HomeController get c => _controller!;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) return;
    _game = GameScope.read(context);
    _controller = HomeController(_game)..addListener(_followPanel);
    _panel.addListener(() => c.panelValue = _panel.value);
    if (_game.runTimers) {
      _ticker = createTicker(_tick)..start();
    }
  }

  void _tick(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = elapsed;
    c.tick(dt);
  }

  /// Opens or closes the 가구 tab to match the controller.
  void _followPanel() {
    final target = c.panelOpen ? 1.0 : 0.0;
    if (_panel.value != target && !_panel.isAnimating) {
      c.panelOpen ? _panel.forward() : _panel.reverse();
    } else if (_panel.isAnimating) {
      final goingUp = _panel.status == AnimationStatus.forward;
      if (goingUp != c.panelOpen) c.panelOpen ? _panel.forward() : _panel.reverse();
    }
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _panel.dispose();
    _controller?.dispose();
    super.dispose();
  }

  Offset _toWorld(Offset global) {
    final box = _worldKey.currentContext?.findRenderObject() as RenderBox?;
    return box?.globalToLocal(global) ?? global;
  }

  // Gestures: the page only forwards them to the controller.
  void _onTapUp(TapUpDetails d) {
    if (c.tapAt(d.localPosition)) HapticFeedback.selectionClick();
  }

  void _onDragStart(Offset p) {
    final what = c.beginDrag(p);
    if (what == HomeDrag.cat) HapticFeedback.lightImpact();
    if (what == HomeDrag.move) HapticFeedback.selectionClick();
  }

  void _onDragEnd() {
    if (c.endDrag()) HapticFeedback.selectionClick();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([c, _panel, _game]),
      builder: (context, _) => PopScope(
        canPop: !c.hasOverlay,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) c.back();
        },
        child: _buildScaffold(context),
      ),
    );
  }

  Widget _buildScaffold(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final panelT = Curves.easeOut.transform(_panel.value);
    return Scaffold(
      backgroundColor: Palette.skyBottom,
      body: LayoutBuilder(builder: (context, constraints) {
        final size = constraints.biggest;
        final navH = BottomNav.height + padding.bottom;
        final panelH = (FurniturePanel.height - FurniturePanel.navOverlap) * panelT;
        final area = Rect.fromLTRB(
          0,
          padding.top + 96,
          size.width,
          size.height - navH - panelH - 10,
        );
        final g = HouseGeometry.fit(area, cols: c.room.cols, rows: c.room.rows);
        final panelTop = size.height -
            (navH - FurniturePanel.navOverlap) -
            FurniturePanel.height * panelT;
        c.layout(g, panelTop);
        c.scene.horizon =
            ((g.body.bottom - g.body.height * 0.35) / size.height).clamp(0.3, 0.9);

        final selected = c.selectedItem;
        final statCat = c.statCat;
        final detail = c.detail;
        final attendance = c.hasOverlay ? null : _game.attendance;
        final arrival = c.hasOverlay || attendance != null ? null : _game.nextArrival;
        final adoptCat = c.adoptCat;

        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                key: _worldKey,
                behavior: HitTestBehavior.opaque,
                dragStartBehavior: DragStartBehavior.down,
                onTapUp: _onTapUp,
                onPanStart: (d) => _onDragStart(d.localPosition),
                onPanUpdate: (d) => c.moveDrag(d.localPosition),
                onPanEnd: (_) => _onDragEnd(),
                onPanCancel: _onDragEnd,
                // Pressing and holding also lifts a cat (or furniture in the 가구 tab).
                onLongPressStart: (d) => _onDragStart(d.localPosition),
                onLongPressMoveUpdate: (d) => c.moveDrag(d.localPosition),
                onLongPressEnd: (_) => _onDragEnd(),
                child: CustomPaint(painter: WorldPainter(c.scene, repaint: c.frame)),
              ),
            ),
            // Gold and house size.
            Positioned(
              top: padding.top + 10,
              left: 12,
              right: 12,
              child: Row(
                children: [
                  Flexible(
                    flex: 3,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GoldPill(gold: _game.gold, perMinute: _game.goldPerMinute),
                          const SizedBox(width: 6),
                          DiamondPill(diamonds: _game.diamonds, onTap: c.openShop),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    flex: 2,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: _ExpandButton(
                        cost: _game.nextHouseCost,
                        canPay: (_game.nextHouseCost ?? 1 << 30) <= _game.gold,
                        onTap: c.expandHouse,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Time until the next cat, above the roof.
            Positioned(
              left: 12,
              right: 12,
              top: (g.roofPeak.dy - 40).clamp(padding.top + 54, size.height),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: NextCatPill(
                    left: _game.nextCatIn,
                    cost: _game.callCost,
                    onCall: c.askCall,
                  ),
                ),
              ),
            ),
            if (selected != null)
              Builder(builder: (context) {
                final r = g.visualRect(selected);
                return Positioned(
                  left: (r.center.dx - 34).clamp(4.0, size.width - 72),
                  top: (r.top - 40).clamp(padding.top + 4, size.height),
                  child: _StoreButton(onTap: c.storeSelected),
                );
              }),
            if (c.toast != null)
              Positioned(
                left: 16,
                right: 16,
                top: padding.top + 100,
                child: IgnorePointer(child: Center(child: _Toast(c.toast!))),
              ),
            // 가구 tab.
            Positioned(
              left: 0,
              right: 0,
              bottom: navH -
                  FurniturePanel.navOverlap -
                  FurniturePanel.height * (1 - panelT),
              child: IgnorePointer(
                ignoring: _panel.value < 0.9,
                child: FurniturePanel(
                  room: c.room,
                  levelOf: _game.level,
                  upgradeLeftOf: (k) => _game.upgrading == k ? _game.upgradeLeft : null,
                  onTapItem: c.openDetail,
                  onDragStart: (k, p) => c.panelDragStart(k, _toWorld(p)),
                  onDragUpdate: (k, p) => c.panelDragUpdate(_toWorld(p)),
                  onDragEnd: (k) {
                    if (c.panelDragEnd()) HapticFeedback.lightImpact();
                  },
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: BottomNav(
                furnitureOpen: c.panelOpen,
                onFurniture: c.toggleFurniture,
                onMove: () => AppNav.toStages(context),
                onCats: () => AppNav.toCats(context),
              ),
            ),
            if (statCat != null)
              Positioned(
                left: 0,
                right: 0,
                bottom: navH + 12,
                child: Center(
                  child: _CatStatCard(
                    cat: statCat,
                    perMinute: _game.catPerMinute(statCat),
                    bonusPercent: c.bonusPercent,
                    onClose: c.closeStats,
                    onAdopt: () => c.askAdopt(statCat.id),
                  ),
                ),
              ),
            if (detail != null) ...[
              Positioned.fill(child: Scrim(onTap: c.closeDetail)),
              Center(
                child: _FurnitureDetailCard(
                  detail: detail,
                  gold: _game.gold,
                  onClose: c.closeDetail,
                  onPlace: c.placeFromDetail,
                  onUpgrade: c.upgradeFromDetail,
                  onSpeedUp: c.speedUpFromDetail,
                ),
              ),
            ],
            if (c.shopOpen) ...[
              Positioned.fill(child: Scrim(onTap: c.closeShop)),
              Center(
                child: ShopCard(
                  diamonds: _game.diamonds,
                  onClose: c.closeShop,
                  onBuyDiamonds: c.buyDiamonds,
                  onBuyGold: c.buyGold,
                ),
              ),
            ],
            if (c.callAsk && _game.callCost != null) ...[
              Positioned.fill(child: Scrim(onTap: c.cancelCall)),
              Center(
                child: CallNowCard(
                  cost: _game.callCost!,
                  callsLeft: _game.callsLeft,
                  onYes: c.confirmCall,
                  onNo: c.cancelCall,
                ),
              ),
            ],
            if (adoptCat != null) ...[
              Positioned.fill(child: Scrim(onTap: c.cancelAdopt)),
              Center(
                child: AdoptCard(cat: adoptCat, onYes: c.confirmAdopt, onNo: c.cancelAdopt),
              ),
            ],
            if (attendance != null) ...[
              const Positioned.fill(child: Scrim()),
              Center(
                child: AttendanceCard(
                  day: attendance.day,
                  diamonds: attendance.diamonds,
                  onOk: _game.attendanceShown,
                ),
              ),
            ],
            if (arrival != null) ...[
              const Positioned.fill(child: Scrim()),
              Center(
                child: _ArrivalCard(cat: arrival, onOk: _game.arrivalShown),
              ),
            ],
          ],
        );
      }),
    );
  }
}

class _ExpandButton extends StatelessWidget {
  const _ExpandButton({required this.cost, required this.canPay, required this.onTap});
  final int? cost;
  final bool canPay;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const ValueKey('house-expand'),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 5, 10, 5),
        decoration: BoxDecoration(
          color: canPay ? Palette.mint : Palette.panel,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Palette.outline, width: 2.5),
          boxShadow: const [BoxShadow(color: Color(0x22000000), offset: Offset(0, 3))],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.home_rounded, size: 20, color: Palette.text),
            const SizedBox(width: 4),
            Text(cost == null ? '최대 크기' : '집 넓히기', style: gameText(13, weight: FontWeight.w900)),
            if (cost != null) ...[
              const SizedBox(width: 5),
              const CoinIcon(size: 14),
              const SizedBox(width: 2),
              Text('$cost', style: gameText(12, weight: FontWeight.w900)),
            ],
          ],
        ),
      ),
    );
  }
}

class _Toast extends StatelessWidget {
  const _Toast(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Palette.outline.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
    );
  }
}

class _StoreButton extends StatelessWidget {
  const _StoreButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const ValueKey('store-selected'),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Palette.outline, width: 2),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inventory_2_rounded, size: 16, color: Palette.text),
            SizedBox(width: 4),
            Text('보관', style: TextStyle(color: Palette.text, fontSize: 13, fontWeight: FontWeight.w900)),
          ],
        ),
      ),
    );
  }
}

/// Short tap on a cat: who it is and how much gold it brings in.
class _CatStatCard extends StatelessWidget {
  const _CatStatCard({
    required this.cat,
    required this.perMinute,
    required this.bonusPercent,
    required this.onClose,
    required this.onAdopt,
  });

  final OwnedCat cat;
  final double perMinute;
  final int bonusPercent;
  final VoidCallback onClose;
  final VoidCallback onAdopt;

  @override
  Widget build(BuildContext context) {
    return PopCard(
      key: const ValueKey('cat-stats'),
      width: 320,
      onClose: onClose,
      closeKey: const ValueKey('cat-stats-close'),
      child: Row(
        children: [
          CatPortrait(breed: cat.breed, size: 70, happy: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(child: Text(cat.name, style: gameText(19, weight: FontWeight.w900))),
                    const SizedBox(width: 6),
                    Text(cat.breed.label, style: gameText(12, color: Palette.textSoft)),
                  ],
                ),
                const SizedBox(height: 2),
                StarRow(stars: cat.stars, size: 18),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const CoinIcon(size: 16),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text('골드 획득량 ${perMinute.toStringAsFixed(1)}/분',
                          style: gameText(14, weight: FontWeight.w900)),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text('기본 ${cat.goldGain}/분 · 가구 보너스 +$bonusPercent%',
                    style: gameText(11.5, color: Palette.textSoft)),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: GestureDetector(
                    key: const ValueKey('cat-stats-adopt'),
                    onTap: onAdopt,
                    child: Text('입양 보내기',
                        style: gameText(12, color: Palette.pinkShadow, weight: FontWeight.w900)
                            .copyWith(decoration: TextDecoration.underline)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Tap on a furniture card: what it does, placing it, and upgrading it.
class _FurnitureDetailCard extends StatelessWidget {
  const _FurnitureDetailCard({
    required this.detail,
    required this.gold,
    required this.onClose,
    required this.onPlace,
    required this.onUpgrade,
    required this.onSpeedUp,
  });

  final FurnitureDetail detail;
  final int gold;
  final VoidCallback onClose;
  final VoidCallback onPlace;
  final VoidCallback onUpgrade;
  final VoidCallback onSpeedUp;

  @override
  Widget build(BuildContext context) {
    final info = FurnitureInfo.of(detail.kind);
    final next = detail.nextLevel;
    return PopCard(
      key: const ValueKey('furniture-detail'),
      onClose: onClose,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(width: 84, height: 84, child: FurnitureThumb(kind: detail.kind)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    RarityTag(
                        key: const ValueKey('detail-rarity'), rarity: detail.kind.rarity, size: 11),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(info.name, style: gameText(19, weight: FontWeight.w900)),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        FurnitureStars(key: const ValueKey('detail-stars'), stars: detail.level, size: 16),
                        const SizedBox(width: 6),
                        Text('크기 ${info.sizeLabel}',
                            style: gameText(12.5, color: Palette.mintShadow, weight: FontWeight.w900)),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text('가지고 있는 수 ${detail.owned}개 · 집에 ${detail.placed}개',
                        style: gameText(12, color: Palette.textSoft)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _InfoLine(
              icon: Icons.pets_rounded,
              text: '집에 놓으면 고양이 골드 +${(detail.comfort * 5).round()}%'),
          _InfoLine(
              icon: Icons.auto_awesome_rounded,
              text: '높은 등급 고양이가 올 확률 조금 더 (+${detail.luck})'),
          if (detail.level >= 1 && (detail.upgrading || next != null))
            _UpgradePreview(kind: detail.kind, level: detail.level, upgrading: detail.upgrading),
          const SizedBox(height: 10),
          if (detail.upgrading) ...[
            _UpgradeTimer(left: detail.upgradeLeft!, target: detail.level + 1),
          ] else if (next != null) ...[
            Text('$next성 강화에 필요한 같은 가구', style: gameText(13, weight: FontWeight.w900)),
            const SizedBox(height: 5),
            _CopiesGauge(have: detail.owned, need: detail.copiesNeeded),
            const SizedBox(height: 3),
            Text(
                detail.busyWith != null
                    ? '${FurnitureInfo.of(detail.busyWith!).name} 강화가 끝나면 강화할 수 있어요'
                    : '강화에 ${formatLeft(detail.upgradeTime)} 걸려요 · 가구는 없어지지 않아요',
                style: gameText(11, color: detail.busyWith != null ? Palette.pinkShadow : Palette.textSoft)),
          ] else
            Text('최고 별이에요!', style: gameText(14, weight: FontWeight.w900)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: PillButton(
                  key: const ValueKey('detail-place'),
                  label: '집에 놓기',
                  icon: Icons.chair_rounded,
                  color: Palette.mint,
                  enabled: detail.available > 0,
                  onTap: onPlace,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: detail.upgrading
                    ? PillButton(
                        key: const ValueKey('detail-speedup'),
                        label: detail.speedUpCost == 0 ? '무료 완성' : '바로 완성 ${detail.speedUpCost}',
                        icon: Icons.bolt_rounded,
                        leading: detail.speedUpCost == 0 ? null : const DiamondIcon(size: 18),
                        color: detail.speedUpCost == 0 ? Palette.mint : Palette.gem,
                        onTap: onSpeedUp,
                      )
                    : PillButton(
                        key: const ValueKey('detail-upgrade'),
                        label: next == null ? '최고 별' : '강화 ${detail.goldNeeded}',
                        icon: Icons.upgrade_rounded,
                        leading: next == null ? null : const CoinIcon(size: 18),
                        enabled: detail.canUpgrade,
                        onTap: onUpgrade,
                      ),
              ),
            ],
          ),
          if (detail.owned == 0) ...[
            const SizedBox(height: 8),
            Text('이사 일을 하면 얻을 수 있어요', style: gameText(12, color: Palette.textSoft)),
          ],
        ],
      ),
    );
  }
}

/// An upgrade in progress: the stars it is going to and the time left.
class _UpgradeTimer extends StatelessWidget {
  const _UpgradeTimer({required this.left, required this.target});
  final Duration left;
  final int target;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('detail-upgrading'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFE3F7EF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Palette.mintShadow, width: 2),
      ),
      child: Row(
        children: [
          const Icon(Icons.hourglass_bottom_rounded, size: 18, color: Palette.mintShadow),
          const SizedBox(width: 6),
          Expanded(
            child: Text('$target성으로 강화 중 · ${formatLeft(left)} 남았어요',
                style: gameText(13, weight: FontWeight.w900)),
          ),
        ],
      ),
    );
  }
}

/// What the next star adds: the cat gold bonus and luck now and after.
class _UpgradePreview extends StatelessWidget {
  const _UpgradePreview({required this.kind, required this.level, required this.upgrading});
  final FurnitureKind kind;
  final int level;
  final bool upgrading;

  @override
  Widget build(BuildContext context) {
    final now = (Economy.comfort(kind, level) * 5).round();
    final then = (Economy.comfort(kind, level + 1) * 5).round();
    final luckNow = Economy.luck(kind, level);
    final luckThen = Economy.luck(kind, level + 1);
    return Container(
      key: const ValueKey('detail-upgrade-preview'),
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4D6),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Palette.yellowShadow, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${upgrading ? '강화가 끝나면' : '강화하면'} 고양이 골드 +$now% → +$then%',
            style: gameText(12.5, weight: FontWeight.w900),
          ),
          Text('높은 등급 고양이 확률 +$luckNow → +$luckThen',
              style: gameText(11.5, color: Palette.textSoft)),
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 3),
        child: Row(
          children: [
            Icon(icon, size: 15, color: Palette.catStripe),
            const SizedBox(width: 6),
            Expanded(child: Text(text, style: gameText(12.5))),
          ],
        ),
      );
}

/// How many copies of the furniture there are, against how many the next
/// level needs, as a bar that fills up.
class _CopiesGauge extends StatelessWidget {
  const _CopiesGauge({required this.have, required this.need});
  final int have;
  final int need;

  @override
  Widget build(BuildContext context) {
    final full = need > 0 && have >= need;
    final k = need <= 0 ? 1.0 : (have / need).clamp(0.0, 1.0);
    return Row(
      key: const ValueKey('detail-copies'),
      children: [
        Expanded(
          child: Container(
            height: 18,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: Palette.outline, width: 2),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(7),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: k,
                  heightFactor: 1,
                  child: ColoredBox(color: full ? Palette.mint : Palette.yellow),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text('$have/$need',
            style: gameText(13.5,
                weight: FontWeight.w900, color: full ? Palette.mintShadow : Palette.text)),
      ],
    );
  }
}

/// A new cat came to the house today.
class _ArrivalCard extends StatelessWidget {
  const _ArrivalCard({required this.cat, required this.onOk});
  final OwnedCat cat;
  final VoidCallback onOk;

  @override
  Widget build(BuildContext context) {
    return PopCard(
      key: const ValueKey('arrival-card'),
      width: 300,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('새 고양이가 찾아왔어요!', style: gameText(18, weight: FontWeight.w900)),
          const SizedBox(height: 8),
          CatPortrait(breed: cat.breed, size: 110, happy: true),
          const SizedBox(height: 6),
          Text(cat.name, style: gameText(22, weight: FontWeight.w900)),
          Text(cat.breed.label, style: gameText(13, color: Palette.textSoft)),
          const SizedBox(height: 4),
          StarRow(stars: cat.stars, size: 22),
          const SizedBox(height: 6),
          Text('골드 획득량 기본 ${cat.goldGain}/분', style: gameText(13.5)),
          const SizedBox(height: 4),
          Text(
            cat.inHouse
                ? '집에 들어와 살기로 했어요'
                : '집에는 ${Economy.maxCatsInHouse}마리까지 살 수 있어서 보관소에서 기다려요',
            textAlign: TextAlign.center,
            style: gameText(12.5, color: Palette.textSoft),
          ),
          const SizedBox(height: 12),
          PillButton(
            key: const ValueKey('arrival-ok'),
            label: '반가워!',
            icon: Icons.favorite_rounded,
            color: Palette.pink,
            big: true,
            onTap: onOk,
          ),
        ],
      ),
    );
  }
}
