import 'package:material_ui/material_ui.dart';

import '../../app/game_scope.dart';
import '../../app/pages.dart';
import '../../app/palette.dart';
import '../../core/models/catalog.dart';
import '../../core/models/stage_data.dart';
import '../../widgets/game_ui.dart';
import '../controllers/stage_controller.dart';
import '../../core/services/sound.dart';

/// "이사 시작!" leads here: pick a moving job, see which furniture it has,
/// and start the 3-match game.
class StagePage extends StatefulWidget {
  const StagePage({super.key});

  @override
  State<StagePage> createState() => _StagePageState();
}

class _StagePageState extends State<StagePage> {
  StageController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller ??= StageController(GameScope.read(context));
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller!;
    final game = GameScope.of(context);
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final selected = c.selected;
        return PopScope(
          canPop: selected == null,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) c.close();
          },
          child: Scaffold(
            backgroundColor: Palette.skyBottom,
            body: Stack(
              children: [
                SafeArea(
                  child: Column(
                    children: [
                      PageTopBar(
                        title: '이사 의뢰',
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            GoldPill(gold: game.gold),
                            const SizedBox(width: 6),
                            DiamondPill(diamonds: game.diamonds),
                          ],
                        ),
                        onBack: () => AppNav.back(context),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                        child: Column(
                          children: [
                            Text(
                              '제한 시간 안에 가구 3개를 바닥까지 내려 주세요',
                              style: gameText(13, color: Palette.textSoft),
                            ),
                            const SizedBox(height: 4),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('가구 별 합계 ', style: gameText(13, weight: FontWeight.w900)),
                                const Icon(Icons.star_rounded, size: 17, color: Palette.mintShadow),
                                Text(' ${c.starSum}',
                                    key: const ValueKey('star-sum'),
                                    style: gameText(14, weight: FontWeight.w900)),
                                Text('  · 별이 모이면 다음 의뢰가 열려요',
                                    style: gameText(11.5, color: Palette.textSoft)),
                              ],
                            ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: GridView.builder(
                          padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            mainAxisSpacing: 10,
                            crossAxisSpacing: 10,
                            childAspectRatio: 0.82,
                          ),
                          itemCount: c.stages.length,
                          itemBuilder: (context, i) {
                            final s = c.stages[i];
                            return _StageCard(
                              stage: s,
                              offerFirst: c.offer(s).furniture.first,
                              unlocked: c.isUnlocked(s),
                              cleared: c.isCleared(s),
                              missingStars: c.missingStars(s),
                              starsNeeded: c.starsNeeded(s),
                              previousCleared: c.previousCleared(s),
                              onTap: () => c.select(s),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected != null) ...[
                  Positioned.fill(child: Scrim(onTap: c.close)),
                  Center(
                    child: _StageDetail(
                      stage: c.offer(selected),
                      cleared: c.isCleared(selected),
                      refreshCost: c.refreshCost(selected),
                      canRefresh: c.canRefresh(selected),
                      note: c.note,
                      skills: c.game.skillBonus.lines,
                      onRefresh: c.refresh,
                      onClose: c.close,
                      onStart: () {
                        final run = c.offer(selected);
                        c.close();
                        AppNav.toPuzzle(context, run);
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _StageCard extends StatelessWidget {
  const _StageCard({
    required this.stage,
    required this.offerFirst,
    required this.unlocked,
    required this.cleared,
    required this.missingStars,
    required this.starsNeeded,
    required this.previousCleared,
    required this.onTap,
  });

  final StageDef stage;
  final FurnitureKind offerFirst;
  final bool unlocked;
  final bool cleared;
  final int missingStars;
  final int starsNeeded;
  final bool previousCleared;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: ValueKey('stage-${stage.number}'),
      onTap: withClick(onTap),
      child: Container(
        decoration: BoxDecoration(
          color: unlocked ? Palette.panel : const Color(0xFFEDE3D6),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Palette.outline, width: 2.5),
          boxShadow: const [BoxShadow(color: Color(0x22000000), offset: Offset(0, 3))],
        ),
        padding: const EdgeInsets.all(6),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                  decoration: BoxDecoration(
                    color: unlocked ? Palette.yellow : Palette.panelBorder,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text('${stage.number}', style: gameText(13, weight: FontWeight.w900)),
                ),
                const Spacer(),
                if (cleared) const Icon(Icons.check_circle_rounded, size: 18, color: Palette.ok),
              ],
            ),
            Expanded(
              child: unlocked
                  ? Padding(
                      padding: const EdgeInsets.all(4),
                      child: FurnitureThumb(kind: offerFirst),
                    )
                  : const Center(
                      child: Icon(Icons.lock_rounded, size: 32, color: Palette.textSoft),
                    ),
            ),
            if (unlocked || missingStars == 0)
              Text(
                unlocked ? stage.title : '잠김',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: gameText(12, weight: FontWeight.w900),
              )
            else
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  key: ValueKey('stage-missing-${stage.number}'),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.star_rounded, size: 14, color: Palette.mintShadow),
                    Text('$missingStars개 모자라요',
                        style: gameText(11.5, color: Palette.mintShadow, weight: FontWeight.w900)),
                  ],
                ),
              ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                unlocked
                    ? '${stage.seconds}초'
                    : (previousCleared ? '가구 별 $starsNeeded개 필요' : '${stage.number - 1}단계 완료 필요'),
                style: gameText(10.5, color: Palette.textSoft),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The job card shown before starting: the time limit and the furniture
/// that will come down, in order.
class _StageDetail extends StatelessWidget {
  const _StageDetail({
    required this.stage,
    required this.cleared,
    required this.refreshCost,
    required this.canRefresh,
    required this.note,
    required this.onRefresh,
    required this.onClose,
    required this.onStart,
    this.skills = const [],
  });

  /// What the cats in the house add to this stage.
  final List<String> skills;

  final StageDef stage;
  final bool cleared;
  final int refreshCost;
  final bool canRefresh;
  final String? note;
  final VoidCallback onRefresh;
  final VoidCallback onClose;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return PopCard(
      key: const ValueKey('stage-detail'),
      onClose: onClose,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('${stage.number}. ${stage.title}', style: gameText(20, weight: FontWeight.w900)),
          const SizedBox(height: 4),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Icon(Icons.timer_rounded, size: 17, color: Palette.text),
              const SizedBox(width: 3),
              Text('제한 시간 ${stage.seconds}초', style: gameText(13.5)),
              const SizedBox(width: 10),
              const Icon(Icons.grid_view_rounded, size: 16, color: Palette.text),
              const SizedBox(width: 3),
              Text('블럭 ${stage.colors}색', style: gameText(13.5)),
            ],
          ),
          if (skills.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              key: const ValueKey('stage-skills'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Palette.yellow.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Text('고양이 스킬', style: gameText(12.5, weight: FontWeight.w900)),
                  const SizedBox(height: 2),
                  Text(skills.join(' · '),
                      textAlign: TextAlign.center, style: gameText(12, color: Palette.text)),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text('오늘 옮길 가구', style: gameText(13, weight: FontWeight.w900)),
          const SizedBox(height: 6),
          Row(
            key: const ValueKey('stage-furniture'),
            children: [
              for (final kind in stage.furniture)
                Expanded(child: _FurnitureSlot(kind: kind)),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              PillButton(
                key: const ValueKey('stage-refresh'),
                label: '새로고침 $refreshCost골드',
                icon: Icons.refresh_rounded,
                color: Palette.mint,
                enabled: canRefresh,
                onTap: onRefresh,
              ),
              Text('매일 자동으로 바뀌어요', style: gameText(11, color: Palette.textSoft)),
            ],
          ),
          if (note != null) ...[
            const SizedBox(height: 4),
            Text(note!,
                key: const ValueKey('stage-refresh-note'),
                style: gameText(12, color: Palette.mintShadow, weight: FontWeight.w900)),
          ],
          const SizedBox(height: 10),
          Text(
            '가구는 블럭 사이로 떨어져요. 빨간 점선까지 내려오면 획득! 밑에 깔린 블럭도 함께 터져요.\n'
            '시간 안에 3개를 못 모으면 실패하고 모은 가구도 사라져요.'
            '${stage.hasObstacles ? '\n회색 상자는 장애물이에요. 내려보내도 아무것도 얻지 못해요.' : ''}',
            textAlign: TextAlign.center,
            style: gameText(12, color: Palette.textSoft),
          ),
          if (stage.boxes > 0) ...[
            const SizedBox(height: 4),
            Text(
              stage.toughBoxes > 0
                  ? '상자 ${stage.boxes}개 · 2번 상자 ${stage.toughBoxes}개'
                  : '상자 ${stage.boxes}개',
              key: const ValueKey('stage-boxes'),
              textAlign: TextAlign.center,
              style: gameText(12, color: Palette.text, weight: FontWeight.w900),
            ),
            Text(
              '상자 속 블럭은 옮길 수 없어요. 그 블럭이나 옆 블럭을 터뜨리면 상자가 부서져요.'
              '${stage.toughBoxes > 0 ? ' 2번 상자는 두 번 맞아야 부서져요.' : ''}',
              textAlign: TextAlign.center,
              style: gameText(11.5, color: Palette.textSoft),
            ),
          ],
          if (cleared) ...[
            const SizedBox(height: 6),
            Text('이미 완료한 의뢰예요. 다시 해도 가구를 받아요.',
                style: gameText(12, color: Palette.mintShadow, weight: FontWeight.w900)),
          ],
          const SizedBox(height: 14),
          PillButton(
            key: const ValueKey('stage-start'),
            label: '이사 시작!',
            icon: Icons.local_shipping_rounded,
            big: true,
            onTap: onStart,
          ),
        ],
      ),
    );
  }
}

class _FurnitureSlot extends StatelessWidget {
  const _FurnitureSlot({required this.kind});
  final FurnitureKind kind;

  @override
  Widget build(BuildContext context) {
    final info = FurnitureInfo.of(kind);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Container(
        padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: kind.rarity == Rarity.common
                  ? Palette.panelBorder
                  : RarityColors.of(kind.rarity),
              width: kind.rarity == Rarity.common ? 2 : 3),
        ),
        child: Column(
          children: [
            SizedBox(height: 54, child: FurnitureThumb(kind: kind)),
            const SizedBox(height: 2),
            Text(info.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: gameText(11.5, weight: FontWeight.w900)),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                RarityTag(rarity: kind.rarity, size: 9.5),
                const SizedBox(width: 3),
                Text(info.sizeLabel, style: gameText(10.5, color: Palette.textSoft)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
