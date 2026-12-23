import 'package:material_ui/material_ui.dart';

import '../../app/game_scope.dart';
import '../../app/pages.dart';
import '../../app/palette.dart';
import '../../core/korean.dart';
import '../../core/models/cat_skill.dart';
import '../../core/models/economy.dart';
import '../../core/models/save_data.dart';
import '../../widgets/game_ui.dart';
import '../../widgets/shop_cards.dart';
import '../controllers/cats_controller.dart';
import '../../painters/cat_look.dart';
import '../../core/services/sound.dart';

/// "고양이" button: every cat you have, who lives in the house (up to 3)
/// and who waits in storage.
class CatsPage extends StatefulWidget {
  const CatsPage({super.key});

  @override
  State<CatsPage> createState() => _CatsPageState();
}

class _CatsPageState extends State<CatsPage> {
  CatsController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller ??= CatsController(GameScope.read(context));
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller!;
    return ListenableBuilder(
      listenable: Listenable.merge([c, c.game]),
      builder: (context, _) {
        final swapping = c.swapping;
        final adopting = c.adopting;
        return PopScope(
          canPop: swapping == null && adopting == null,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) c.cancelSwap();
          },
          child: Scaffold(
            backgroundColor: Palette.skyBottom,
            body: Stack(
              children: [
              SafeArea(
              child: Column(
                children: [
                  PageTopBar(
                    title: '고양이',
                    trailing: GoldPill(gold: c.game.gold, perMinute: c.game.goldPerMinute),
                    onBack: () => AppNav.back(context),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                      children: [
                        _OddsCard(odds: c.starOdds, skillPoints: c.game.skillBonus.catPoints),
                        if (c.note != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(c.note!,
                                key: const ValueKey('cats-note'),
                                textAlign: TextAlign.center,
                                style: gameText(13, color: Palette.mintShadow, weight: FontWeight.w900)),
                          ),
                        const SizedBox(height: 12),
                        _SectionTitle(
                          icon: Icons.home_rounded,
                          text: c.game.houseCount > 1
                              ? '${c.game.currentHouse + 1}번 집 고양이 ${c.houseCats.length}/${Economy.maxCatsInHouse}'
                              : '집에 사는 고양이 ${c.houseCats.length}/${Economy.maxCatsInHouse}',
                        ),
                        if (swapping != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(
                              '${withParticle(swapping.name, '과', '와')} 자리를 바꿀 고양이를 골라 주세요',
                              style: gameText(12.5, color: Palette.pinkShadow, weight: FontWeight.w900),
                            ),
                          ),
                        if (c.houseCats.isEmpty) const _Empty(text: '집이 비어 있어요'),
                        for (final cat in c.houseCats)
                          _CatRow(
                            cat: cat,
                            perMinute: c.perMinute(cat),
                            highlight: swapping != null,
                            onAdopt: c.canAdopt ? () => c.askAdopt(cat) : null,
                            action: swapping != null
                                ? _RowAction('이 고양이와 교체', Icons.swap_horiz_rounded,
                                    Palette.pink, () => c.swapWith(cat), 'swap-${cat.id}')
                                : _RowAction('보관소로', Icons.inventory_2_rounded, Palette.panel,
                                    () => c.toStorage(cat), 'store-${cat.id}'),
                          ),
                        for (var h = 0; h < c.game.houseCount; h++)
                          if (h != c.game.currentHouse) ...[
                            const SizedBox(height: 10),
                            _SectionTitle(
                              icon: Icons.home_work_rounded,
                              text: '${h + 1}번 집 고양이 ${c.game.catsIn(h).length}/${Economy.maxCatsInHouse}',
                            ),
                            if (c.game.catsIn(h).isEmpty) const _Empty(text: '이 집은 비어 있어요'),
                            for (final cat in c.game.catsIn(h))
                              _CatRow(
                                cat: cat,
                                perMinute: c.perMinute(cat),
                                onAdopt: c.canAdopt ? () => c.askAdopt(cat) : null,
                                action: _RowAction('보관소로', Icons.inventory_2_rounded, Palette.panel,
                                    () => c.toStorage(cat), 'store-${cat.id}'),
                              ),
                          ],
                        const SizedBox(height: 14),
                        _SectionTitle(
                          icon: Icons.inventory_2_rounded,
                          text: '보관소 ${c.storedCats.length}마리',
                        ),
                        if (c.storedCats.isEmpty)
                          const _Empty(text: '4마리째부터는 여기서 기다려요'),
                        for (final cat in c.storedCats)
                          _CatRow(
                            cat: cat,
                            perMinute: null,
                            selected: swapping?.id == cat.id,
                            onAdopt: c.canAdopt ? () => c.askAdopt(cat) : null,
                            action: _RowAction(
                              c.houseFull
                                  ? (swapping?.id == cat.id ? '취소' : '교체')
                                  : '집에 들이기',
                              c.houseFull ? Icons.swap_horiz_rounded : Icons.home_rounded,
                              Palette.mint,
                              () => c.toHouse(cat),
                              'home-${cat.id}',
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
              if (adopting != null) ...[
                Positioned.fill(child: Scrim(onTap: c.cancelAdopt)),
                Center(
                  child: AdoptCard(cat: adopting, onYes: c.confirmAdopt, onNo: c.cancelAdopt),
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

class _RowAction {
  const _RowAction(this.label, this.icon, this.color, this.onTap, this.key);
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final String key;
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6, left: 2),
        child: Row(
          children: [
            Icon(icon, size: 18, color: Palette.text),
            const SizedBox(width: 6),
            Text(text, style: gameText(15, weight: FontWeight.w900)),
          ],
        ),
      );
}

class _Empty extends StatelessWidget {
  const _Empty({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Center(child: Text(text, style: gameText(13, color: Palette.textSoft))),
      );
}

class _CatRow extends StatelessWidget {
  const _CatRow({
    required this.cat,
    required this.perMinute,
    required this.action,
    this.highlight = false,
    this.selected = false,
    this.onAdopt,
  });

  final OwnedCat cat;
  final VoidCallback? onAdopt;

  /// Gold per minute with furniture bonus, or null while in storage.
  final double? perMinute;
  final _RowAction action;
  final bool highlight;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: ValueKey('cat-row-${cat.id}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(8, 8, 10, 8),
      decoration: BoxDecoration(
        color: selected ? const Color(0xFFFFE8EF) : Palette.panel,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: highlight || selected ? Palette.pinkShadow : Palette.outline,
          width: highlight || selected ? 3 : 2.5,
        ),
        boxShadow: const [BoxShadow(color: Color(0x1A000000), offset: Offset(0, 3))],
      ),
      child: Row(
        children: [
          CatPortrait(look: CatLook.ofCat(cat), size: 58),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(cat.name,
                          overflow: TextOverflow.ellipsis,
                          style: gameText(16, weight: FontWeight.w900)),
                    ),
                    const SizedBox(width: 5),
                    Text(cat.coatLabel, style: gameText(11.5, color: Palette.textSoft)),
                  ],
                ),
                StarRow(stars: cat.stars, size: 15),
                if (cat.skill != null)
                  Text('스킬 · ${cat.skill!.describe(cat.stars)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: gameText(11.5, color: Palette.pinkShadow, weight: FontWeight.w900)),
                const SizedBox(height: 2),
                Row(
                  children: [
                    const CoinIcon(size: 13),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        perMinute == null
                            ? '기본 ${cat.goldGain}/분 · 쉬는 중'
                            : '${perMinute!.toStringAsFixed(1)}/분',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: gameText(12),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 104,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PillButton(
                  key: ValueKey(action.key),
                  label: action.label,
                  icon: action.icon,
                  color: action.color,
                  onTap: action.onTap,
                ),
                if (onAdopt != null) ...[
                  const SizedBox(height: 6),
                  GestureDetector(
                    key: ValueKey('adopt-${cat.id}'),
                    behavior: HitTestBehavior.opaque,
                    onTap: withClick(onAdopt),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text('입양 보내기',
                          style: gameText(11.5, color: Palette.pinkShadow, weight: FontWeight.w900)
                              .copyWith(decoration: TextDecoration.underline)),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Tomorrow's visitor: chance of each star rating. Furniture raises it.
class _OddsCard extends StatelessWidget {
  const _OddsCard({required this.odds, this.skillPoints = 0});
  final List<double> odds;
  final int skillPoints;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Palette.panelBorder, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('내일 찾아올 고양이 등급 확률', style: gameText(13.5, weight: FontWeight.w900)),
          const SizedBox(height: 2),
          Text('하루에 한 마리씩 찾아와요. 가구를 강화하면 높은 등급이 잘 와요.',
              style: gameText(11.5, color: Palette.textSoft)),
          if (skillPoints > 0)
            Text('고양이 스킬로 높은 등급 확률 +$skillPoints%p가 들어갔어요',
                key: const ValueKey('odds-skill'),
                style: gameText(11.5, color: Palette.pinkShadow, weight: FontWeight.w900)),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var s = 1; s < odds.length; s++)
                Expanded(
                  child: Column(
                    children: [
                      Text('$s★', style: gameText(12, color: Palette.yellowShadow, weight: FontWeight.w900)),
                      Text('${(odds[s] * 100).toStringAsFixed(odds[s] < 0.1 ? 1 : 0)}%',
                          style: gameText(12.5, weight: FontWeight.w900)),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
