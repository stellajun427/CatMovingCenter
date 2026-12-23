import 'package:material_ui/material_ui.dart';

import '../app/palette.dart';
import '../core/korean.dart';
import '../core/models/economy.dart';
import '../core/models/save_data.dart';
import 'game_ui.dart';
import '../painters/cat_look.dart';
import '../core/services/sound.dart';

/// The shop: diamond packs and gold for diamonds.
class ShopCard extends StatelessWidget {
  const ShopCard({
    super.key,
    required this.diamonds,
    required this.onClose,
    required this.onBuyDiamonds,
    required this.onBuyGold,
  });

  final int diamonds;
  final VoidCallback onClose;
  final void Function(int pack) onBuyDiamonds;
  final void Function(int pack) onBuyGold;

  @override
  Widget build(BuildContext context) {
    return PopCard(
      key: const ValueKey('shop'),
      width: 330,
      onClose: onClose,
      closeKey: const ValueKey('shop-close'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('상점', textAlign: TextAlign.center, style: gameText(20, weight: FontWeight.w900)),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('가진 다이아 ', style: gameText(12.5, color: Palette.textSoft)),
              const DiamondIcon(size: 15),
              Text(' $diamonds', style: gameText(13, weight: FontWeight.w900)),
            ],
          ),
          const SizedBox(height: 10),
          Text('다이아', style: gameText(14, weight: FontWeight.w900)),
          const SizedBox(height: 4),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.75,
            children: [
              for (var i = 0; i < Economy.diamondPacks.length; i++)
                _Tile(
                  key: ValueKey('buy-diamonds-$i'),
                  top: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const DiamondIcon(size: 20),
                      const SizedBox(width: 4),
                      Text('${Economy.diamondPacks[i].$1}', style: gameText(17, weight: FontWeight.w900)),
                    ],
                  ),
                  price: Text(Economy.diamondPacks[i].$2, style: gameText(13, weight: FontWeight.w900)),
                  color: Palette.gemLight,
                  onTap: () => onBuyDiamonds(i),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text('지금은 테스트 중이라 결제 없이 바로 들어와요',
              textAlign: TextAlign.center, style: gameText(11, color: Palette.textSoft)),
          const SizedBox(height: 10),
          Text('골드', style: gameText(14, weight: FontWeight.w900)),
          const SizedBox(height: 4),
          Row(
            children: [
              for (var i = 0; i < Economy.goldPacks.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 70,
                    child: _Tile(
                      key: ValueKey('buy-gold-$i'),
                      top: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const CoinIcon(size: 18),
                          Text('${Economy.goldPacks[i].$2}', style: gameText(15, weight: FontWeight.w900)),
                        ],
                      ),
                      price: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const DiamondIcon(size: 13),
                          const SizedBox(width: 2),
                          Text('${Economy.goldPacks[i].$1}', style: gameText(12.5, weight: FontWeight.w900)),
                        ],
                      ),
                      color: diamonds >= Economy.goldPacks[i].$1 ? const Color(0xFFFFF0C2) : Palette.panel,
                      onTap: () => onBuyGold(i),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({super.key, required this.top, required this.price, required this.color, required this.onTap});
  final Widget top;
  final Widget price;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: withClick(onTap),
      child: Container(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Palette.outline, width: 2),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [top, const SizedBox(height: 2), price],
        ),
      ),
    );
  }
}

/// Daily attendance diamonds, with the 7-day cycle.
class AttendanceCard extends StatelessWidget {
  const AttendanceCard({super.key, required this.day, required this.diamonds, required this.onOk});

  /// Day of the cycle, 1..7.
  final int day;
  final int diamonds;
  final VoidCallback onOk;

  @override
  Widget build(BuildContext context) {
    return PopCard(
      key: const ValueKey('attendance-card'),
      width: 330,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('출석 보상', style: gameText(20, weight: FontWeight.w900)),
          const SizedBox(height: 2),
          Text('$day일째 출석이에요', style: gameText(13, color: Palette.textSoft)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              for (var i = 0; i < Economy.attendanceRewards.length; i++)
                Container(
                  width: i == 6 ? 92 : 64,
                  height: 62,
                  decoration: BoxDecoration(
                    color: i + 1 == day
                        ? Palette.gem
                        : (i + 1 < day ? Palette.gemLight : Colors.white),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: i + 1 == day ? Palette.outline : Palette.panelBorder,
                        width: i + 1 == day ? 2.5 : 2),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('${i + 1}일', style: gameText(11, weight: FontWeight.w900)),
                      const SizedBox(height: 2),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const DiamondIcon(size: 14),
                          const SizedBox(width: 2),
                          Text('${Economy.attendanceRewards[i]}', style: gameText(13, weight: FontWeight.w900)),
                        ],
                      ),
                      if (i + 1 < day)
                        const Icon(Icons.check_rounded, size: 13, color: Palette.ok),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          PillButton(
            key: const ValueKey('attendance-ok'),
            label: '다이아 $diamonds개 받기',
            leading: const DiamondIcon(size: 18),
            color: Palette.gem,
            big: true,
            onTap: onOk,
          ),
        ],
      ),
    );
  }
}

/// Asks before calling the next cat for diamonds.
class CallNowCard extends StatelessWidget {
  const CallNowCard({
    super.key,
    required this.cost,
    required this.callsLeft,
    required this.onYes,
    required this.onNo,
  });

  final int cost;
  final int callsLeft;
  final VoidCallback onYes;
  final VoidCallback onNo;

  @override
  Widget build(BuildContext context) {
    return PopCard(
      key: const ValueKey('call-card'),
      width: 300,
      onClose: onNo,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('고양이를 지금 부를까요?', style: gameText(19, weight: FontWeight.w900)),
          const SizedBox(height: 6),
          Text('다음 고양이가 바로 찾아와요.\n자정에 오는 고양이도 그대로 와요.',
              textAlign: TextAlign.center, style: gameText(12.5, color: Palette.textSoft)),
          const SizedBox(height: 4),
          Text('오늘 $callsLeft번 더 부를 수 있어요 (하루 3번)',
              style: gameText(12.5, weight: FontWeight.w900)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: PillButton(
                  key: const ValueKey('call-no'),
                  label: '다음에',
                  color: Palette.panel,
                  onTap: onNo,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PillButton(
                  key: const ValueKey('call-yes'),
                  label: '부르기 $cost',
                  leading: const DiamondIcon(size: 17),
                  color: Palette.gem,
                  onTap: onYes,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Asks before sending a cat to a new family.
class AdoptCard extends StatelessWidget {
  const AdoptCard({super.key, required this.cat, required this.onYes, required this.onNo});
  final OwnedCat cat;
  final VoidCallback onYes;
  final VoidCallback onNo;

  @override
  Widget build(BuildContext context) {
    final gold = Economy.adoptGold(cat.stars);
    return PopCard(
      key: const ValueKey('adopt-card'),
      width: 300,
      onClose: onNo,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('${withParticle(cat.name, '을', '를')} 입양 보낼까요?',
              textAlign: TextAlign.center, style: gameText(19, weight: FontWeight.w900)),
          const SizedBox(height: 8),
          CatPortrait(look: CatLook.ofCat(cat), size: 80),
          StarRow(stars: cat.stars, size: 18),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('받는 골드 ', style: gameText(14)),
              const CoinIcon(size: 18),
              Text(' $gold', key: const ValueKey('adopt-gold'), style: gameText(17, weight: FontWeight.w900)),
            ],
          ),
          const SizedBox(height: 4),
          Text('새 가족에게 가면 다시 데려올 수 없어요',
              style: gameText(12, color: Palette.bad, weight: FontWeight.w900)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: PillButton(
                  key: const ValueKey('adopt-no'),
                  label: '안 보낼래요',
                  color: Palette.panel,
                  onTap: onNo,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PillButton(
                  key: const ValueKey('adopt-yes'),
                  label: '입양 보내기',
                  color: Palette.pink,
                  onTap: onYes,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Above the roof: time until the next cat, and a button to call one now.
class NextCatPill extends StatelessWidget {
  const NextCatPill({super.key, required this.left, required this.cost, required this.onCall});
  final Duration left;

  /// Diamonds for calling now, or null when today's calls are used up.
  final int? cost;
  final VoidCallback onCall;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('next-cat'),
      padding: const EdgeInsets.fromLTRB(10, 4, 4, 4),
      decoration: BoxDecoration(
        color: Palette.panel.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Palette.outline, width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.pets_rounded, size: 16, color: Palette.catStripe),
          const SizedBox(width: 5),
          Text('다음 고양이까지 ${formatLeft(left)}',
              key: const ValueKey('next-cat-time'),
              style: gameText(13, weight: FontWeight.w900)),
          const SizedBox(width: 6),
          GestureDetector(
            key: const ValueKey('call-now'),
            onTap: withClick(onCall),
            child: Opacity(
              opacity: cost == null ? 0.45 : 1,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Palette.gem,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Palette.outline, width: 2),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('지금 부르기', style: gameText(12, weight: FontWeight.w900)),
                    if (cost != null) ...[
                      const SizedBox(width: 3),
                      const DiamondIcon(size: 13),
                      Text('$cost', style: gameText(12, weight: FontWeight.w900)),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
