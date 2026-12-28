import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/game_scope.dart';
import '../../app/pages.dart';
import '../../app/palette.dart';
import '../../core/controllers/game_controller.dart';
import '../../core/korean.dart';
import '../../core/models/catalog.dart';
import '../../core/models/cat_skill.dart';
import '../../core/models/missions.dart';
import '../../core/models/economy.dart';
import '../../core/models/save_data.dart';
import '../../game/house_geometry.dart';
import '../../painters/world_painter.dart';
import '../../widgets/bottom_nav.dart';
import '../../widgets/furniture_panel.dart';
import '../../widgets/game_ui.dart';
import '../../widgets/settings_card.dart';
import '../../widgets/shop_cards.dart';
import '../controllers/home_controller.dart';
import '../models/home_model.dart';
import '../../painters/cat_look.dart';
import '../../core/services/sound.dart';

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
    if (c.tapAt(d.localPosition)) Sound.selection();
  }

  void _onDragStart(Offset p) {
    final what = c.beginDrag(p);
    if (what == HomeDrag.cat) Sound.light();
    if (what == HomeDrag.move) Sound.selection();
  }

  void _onDragEnd() {
    if (c.endDrag()) Sound.selection();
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
        // What the cats made while the game was closed comes first.
        final offline = c.hasOverlay ? null : _game.offlineReport;
        final attendance = c.hasOverlay || offline != null ? null : _game.attendance;
        final arrival =
            c.hasOverlay || offline != null || attendance != null ? null : _game.nextArrival;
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
                  const SizedBox(width: 6),
                  RoundIconButton(
                    key: const ValueKey('settings-button'),
                    icon: Icons.settings_rounded,
                    size: 38,
                    onTap: c.openSettings,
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
            // Daily missions.
            Positioned(
              top: padding.top + 56,
              left: 12,
              child: _MissionButton(dot: _game.missionClaimable, onTap: c.openMissions),
            ),
            // Arrows between houses.
            if (_game.houseCount > 1) ...[
              Positioned(
                left: 4,
                top: g.body.center.dy - 22,
                child: RoundIconButton(
                  key: const ValueKey('house-prev'),
                  icon: Icons.chevron_left_rounded,
                  onTap: () => c.switchHouse(-1),
                ),
              ),
              Positioned(
                right: 4,
                top: g.body.center.dy - 22,
                child: RoundIconButton(
                  key: const ValueKey('house-next'),
                  icon: Icons.chevron_right_rounded,
                  onTap: () => c.switchHouse(1),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: (g.body.bottom + 4).clamp(0.0, size.height - 30),
                child: IgnorePointer(
                  child: Center(
                    child: _HouseLabel(
                      key: const ValueKey('house-label'),
                      text: '${_game.currentHouse + 1}번 집 · ${_game.houseCount}채',
                    ),
                  ),
                ),
              ),
            ],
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
                    if (c.panelDragEnd()) Sound.light();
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
            if (c.missionsOpen) ...[
              Positioned.fill(child: Scrim(onTap: c.closeMissions)),
              Center(
                child: _MissionCard(
                  missions: _game.missions,
                  bonusReady: _game.missionBonusReady,
                  bonusClaimed: _game.missionBonusClaimed,
                  onClaim: c.claimMission,
                  onBonus: c.claimMissionBonus,
                  onClose: c.closeMissions,
                ),
              ),
            ],
            if (c.settingsOpen) ...[
              Positioned.fill(child: Scrim(onTap: c.closeSettings)),
              Center(child: SettingsCard(game: _game, onClose: c.closeSettings)),
            ],
            if (offline != null) ...[
              const Positioned.fill(child: Scrim()),
              Center(
                child: _OfflineCard(report: offline, onOk: () {
                  Sound.play(Sfx.coin);
                  _game.offlineGoldShown();
                }),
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
      onTap: withClick(onTap),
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
      onTap: withClick(onTap),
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
          CatPortrait(look: CatLook.ofCat(cat), size: 70, happy: true),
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
                    Text(cat.coatLabel, style: gameText(12, color: Palette.textSoft)),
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
                if (cat.skill != null) ...[
                  const SizedBox(height: 4),
                  _SkillLine(skill: cat.skill!, stars: cat.stars),
                ],
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: GestureDetector(
                    key: const ValueKey('cat-stats-adopt'),
                    onTap: withClick(onAdopt),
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

/// How much the cats made while the game was closed (at most 8 hours).
class _OfflineCard extends StatelessWidget {
  const _OfflineCard({required this.report, required this.onOk});
  final OfflineReport report;
  final VoidCallback onOk;

  static String awayText(double seconds) {
    final minutes = (seconds / 60).floor();
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h == 0) return '${m < 1 ? 1 : m}분';
    return m == 0 ? '$h시간' : '$h시간 $m분';
  }

  @override
  Widget build(BuildContext context) {
    return PopCard(
      key: const ValueKey('offline-card'),
      width: 300,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('다녀오셨어요!', style: gameText(19, weight: FontWeight.w900)),
          const SizedBox(height: 6),
          Text(
            '집을 비운 ${awayText(report.seconds)} 동안\n고양이들이 골드를 모았어요',
            textAlign: TextAlign.center,
            style: gameText(13.5, color: Palette.textSoft),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CoinIcon(size: 30),
              const SizedBox(width: 8),
              Text('+${report.gold}',
                  key: const ValueKey('offline-gold'),
                  style: gameText(30, weight: FontWeight.w900)),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            report.capped
                ? '${Economy.offlineCapHours}시간이 넘어서 ${Economy.offlineCapHours}시간치까지만 모았어요'
                : '최대 ${Economy.offlineCapHours}시간까지 모을 수 있어요',
            key: const ValueKey('offline-cap'),
            textAlign: TextAlign.center,
            style: gameText(12, color: report.capped ? Palette.pinkShadow : Palette.textSoft),
          ),
          const SizedBox(height: 14),
          PillButton(
            key: const ValueKey('offline-ok'),
            label: '받기',
            icon: Icons.check_rounded,
            color: Palette.yellow,
            big: true,
            onTap: onOk,
          ),
        ],
      ),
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
          CatPortrait(look: CatLook.ofCat(cat), size: 110, happy: true),
          const SizedBox(height: 6),
          Text(cat.name, style: gameText(22, weight: FontWeight.w900)),
          Text(cat.coatLabel, style: gameText(13, color: Palette.textSoft)),
          const SizedBox(height: 4),
          StarRow(stars: cat.stars, size: 22),
          const SizedBox(height: 6),
          Text('골드 획득량 기본 ${cat.goldGain}/분', style: gameText(13.5)),
          if (cat.skill != null) ...[
            const SizedBox(height: 4),
            _SkillLine(skill: cat.skill!, stars: cat.stars),
          ],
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

/// A cat's skill, with what it does at its stars.
class _SkillLine extends StatelessWidget {
  const _SkillLine({required this.skill, required this.stars});
  final CatSkill skill;
  final int stars;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Palette.yellow.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.auto_awesome_rounded, size: 14, color: Palette.pinkShadow),
          const SizedBox(width: 4),
          Flexible(
            child: Text('스킬 · ${skill.describe(stars)}',
                style: gameText(12, weight: FontWeight.w900)),
          ),
        ],
      ),
    );
  }
}

/// Which house is showing.
class _HouseLabel extends StatelessWidget {
  const _HouseLabel({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: Palette.panel.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(text, style: gameText(13, weight: FontWeight.w900)),
    );
  }
}

/// The 미션 button, with a red dot when a reward waits.
class _MissionButton extends StatelessWidget {
  const _MissionButton({required this.dot, required this.onTap});
  final bool dot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const ValueKey('mission-button'),
      onTap: withClick(onTap),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Palette.panel,
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 4, offset: Offset(0, 2))],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.checklist_rounded, size: 18, color: Palette.pinkShadow),
                const SizedBox(width: 4),
                Text('미션', style: gameText(13, weight: FontWeight.w900)),
              ],
            ),
          ),
          if (dot)
            Positioned(
              right: -3,
              top: -3,
              child: Container(
                key: const ValueKey('mission-dot'),
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: const Color(0xFFE5484D),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Today's three missions and the bonus for finishing all of them.
class _MissionCard extends StatelessWidget {
  const _MissionCard({
    required this.missions,
    required this.bonusReady,
    required this.bonusClaimed,
    required this.onClaim,
    required this.onBonus,
    required this.onClose,
  });

  final List<Mission> missions;
  final bool bonusReady;
  final bool bonusClaimed;
  final void Function(int) onClaim;
  final VoidCallback onBonus;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return PopCard(
      key: const ValueKey('mission-card'),
      width: 330,
      onClose: onClose,
      closeKey: const ValueKey('mission-close'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('오늘의 미션', textAlign: TextAlign.center, style: gameText(19, weight: FontWeight.w900)),
          const SizedBox(height: 2),
          Text('자정에 새 미션으로 바뀌어요',
              textAlign: TextAlign.center, style: gameText(11.5, color: Palette.textSoft)),
          const SizedBox(height: 10),
          for (var i = 0; i < missions.length; i++) ...[
            _MissionRow(index: i, mission: missions[i], onClaim: () => onClaim(i)),
            const SizedBox(height: 8),
          ],
          Container(
            key: const ValueKey('mission-bonus'),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Palette.yellow.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const DiamondIcon(size: 18),
                const SizedBox(width: 6),
                Expanded(
                  child: Text('3개 모두 받으면 다이아 ${Missions.bonusDiamonds}개',
                      style: gameText(12.5, weight: FontWeight.w900)),
                ),
                if (bonusClaimed)
                  Text('받음', style: gameText(12.5, color: Palette.textSoft))
                else
                  PillButton(
                    key: const ValueKey('mission-bonus-claim'),
                    label: '받기',
                    enabled: bonusReady,
                    color: Palette.pink,
                    onTap: onBonus,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MissionRow extends StatelessWidget {
  const _MissionRow({required this.index, required this.mission, required this.onClaim});
  final int index;
  final Mission mission;
  final VoidCallback onClaim;

  @override
  Widget build(BuildContext context) {
    final k = mission.kind;
    final shown = mission.progress.clamp(0, k.target);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Palette.panel,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Palette.textSoft.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(k.title, style: gameText(13.5, weight: FontWeight.w900)),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: shown / k.target,
                    minHeight: 6,
                    backgroundColor: Palette.textSoft.withValues(alpha: 0.15),
                    color: Palette.pink,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Text('$shown/${k.target}', style: gameText(11, color: Palette.textSoft)),
                    const SizedBox(width: 8),
                    const CoinIcon(size: 12),
                    const SizedBox(width: 2),
                    Text('${k.reward}', style: gameText(11, color: Palette.textSoft)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (mission.claimed)
            Text('받음', style: gameText(12.5, color: Palette.textSoft))
          else
            PillButton(
              key: ValueKey('mission-claim-$index'),
              label: '받기',
              enabled: mission.claimable,
              onTap: onClaim,
            ),
        ],
      ),
    );
  }
}
