import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/palette.dart';
import '../game/cat.dart';
import '../game/furniture.dart';
import '../game/house_geometry.dart';
import '../game/room.dart';
import '../painters/world_painter.dart';
import '../widgets/bottom_nav.dart';
import '../widgets/furniture_panel.dart';
import 'placeholder_screen.dart';

enum _Drag { none, cat, move, add }

/// The main screen: the house with the cat, the furniture tab and the nav bar.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.animate = true});

  /// Tests can turn off the frame ticker.
  final bool animate;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  final Room room = Room();
  final Cat cat = Cat();
  final GlobalKey _worldKey = GlobalKey();

  Ticker? _ticker;
  Duration _last = Duration.zero;
  double _time = 0;

  /// Ticks every frame so only the scene repaints (no widget rebuild).
  final ValueNotifier<int> _frame = ValueNotifier(0);
  late final WorldScene _scene = WorldScene(room: room, cat: cat);

  late final AnimationController _panel = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  )..addListener(() => setState(() {}));

  HouseGeometry? _geo;
  Size _worldSize = Size.zero;

  // Drag state.
  _Drag _drag = _Drag.none;
  PlacedFurniture? _dragItem;
  FurnitureSpec? _dragSpec;
  Offset _finger = Offset.zero;
  Offset _grab = Offset.zero;
  DragGhost? _ghost;

  int? _selectedId;

  String? _toast;
  double _toastTime = 0;

  bool get _editMode => _panel.value > 0.5;

  @override
  void initState() {
    super.initState();
    if (widget.animate) {
      _ticker = createTicker(_tick)..start();
    }
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _panel.dispose();
    _frame.dispose();
    super.dispose();
  }

  void _tick(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = elapsed;
    _time += dt;
    final g = _geo;
    if (g != null) cat.update(dt, g, room);
    _scene.time = _time;
    if (_toastTime > 0) {
      _toastTime -= dt;
      if (_toastTime <= 0) setState(() => _toast = null);
    }
    _frame.value++;
  }

  void _showToast(String text) {
    _toast = text;
    _toastTime = 1.8;
  }

  // ------------------------------------------------------------- nav bar

  void _toggleFurniture() {
    if (_panel.value > 0.5 || _panel.status == AnimationStatus.forward) {
      _panel.reverse();
      setState(() => _selectedId = null);
    } else {
      _panel.forward();
    }
  }

  void _open(Widget screen) {
    Navigator.of(context).push(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (_, a, b) => screen,
      transitionsBuilder: (_, a, b, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(
            scale: Tween(begin: 0.96, end: 1.0).animate(
                CurvedAnimation(parent: a, curve: Curves.easeOutBack)),
            child: child),
      ),
    ));
  }

  // ------------------------------------------------------------- gestures

  Offset _toWorld(Offset global) {
    final box = _worldKey.currentContext?.findRenderObject() as RenderBox?;
    return box?.globalToLocal(global) ?? global;
  }

  PlacedFurniture? _hitFurniture(Offset p) {
    final g = _geo;
    if (g == null) return null;
    final order = room.drawOrder.reversed;
    for (final item in order) {
      if (g.visualRect(item).contains(p)) return item;
    }
    return null;
  }

  double get _panelTop =>
      _worldSize.height -
      (_navHeight - FurniturePanel.navOverlap) -
      FurniturePanel.height * Curves.easeOut.transform(_panel.value);

  double get _navHeight =>
      BottomNav.height + MediaQuery.paddingOf(context).bottom;

  void _onTapUpImpl(TapUpDetails d) {
    final g = _geo;
    if (g == null) return;
    final p = d.localPosition;
    if (cat.hitTest(p, g)) {
      HapticFeedback.selectionClick();
      cat.pet();
      return;
    }
    if (_editMode) {
      final hit = _hitFurniture(p);
      _selectedId = hit?.id;
    }
  }

  void _onPanStartImpl(DragStartDetails d) => _beginDrag(d.localPosition);

  void _beginDrag(Offset p) {
    final g = _geo;
    if (g == null || _drag != _Drag.none) return;
    _finger = p;
    if (cat.hitTest(p, g)) {
      _drag = _Drag.cat;
      HapticFeedback.lightImpact();
      cat.pickUp(p);
      _selectedId = null;
      return;
    }
    if (_editMode) {
      final hit = _hitFurniture(p);
      if (hit != null) {
        _drag = _Drag.move;
        _dragItem = hit;
        _selectedId = hit.id;
        final fp = g.footprintRect(hit.spec, hit.cell);
        _grab = fp.center - p;
        HapticFeedback.selectionClick();
        _updateGhost();
      }
    }
  }

  void _onPanUpdateImpl(DragUpdateDetails d) => _moveDrag(d.localPosition);

  void _moveDrag(Offset p) {
    _finger = p;
    switch (_drag) {
      case _Drag.cat:
        cat.dragTo(_finger);
        break;
      case _Drag.move:
        _updateGhost();
        break;
      default:
        break;
    }
  }

  void _onPanEndImpl() {
    final g = _geo;
    switch (_drag) {
      case _Drag.cat:
        if (g != null) cat.drop(g, room);
        break;
      case _Drag.move:
        final item = _dragItem!;
        if (_finger.dy > _panelTop && _editMode) {
          room.remove(item);
          _selectedId = null;
          _showToast('${item.spec.name}을(를) 가구 탭에 넣었어요');
        } else if (_ghost?.cell != null && _ghost!.ok) {
          room.move(item, _ghost!.cell!);
          HapticFeedback.selectionClick();
        } else {
          _showToast('여기엔 놓을 수 없어요');
        }
        break;
      default:
        break;
    }
    _drag = _Drag.none;
    _dragItem = null;
    _dragSpec = null;
    _ghost = null;
  }

  void _updateGhost() {
    final g = _geo;
    if (g == null) return;
    final spec = _drag == _Drag.move ? _dragItem!.spec : _dragSpec!;
    final center = _drag == _Drag.move
        ? _finger + _grab
        : _finger - Offset(0, g.cellW * 1.1);
    final overFloor = g.floor.inflate(g.cellW * 0.5).contains(center) &&
        _finger.dy < _panelTop;
    Point<int>? cell;
    var ok = false;
    if (overFloor) {
      cell = g.snapCell(spec, center);
      // Keep the preview inside the room.
      cell = Point(cell.x.clamp(0, Room.cols - spec.cols),
          cell.y.clamp(0, Room.rows - spec.rows));
      ok = room.canPlace(spec, cell, ignoreId: _dragItem?.id);
    }
    _ghost = DragGhost(
      spec: spec,
      center: center,
      cell: cell,
      ok: ok,
      hiddenId: _dragItem?.id,
    );
  }

  // ---------------------------------------------- dragging from the panel

  void _panelDragStartImpl(FurnitureSpec spec, Offset global) {
    if (_drag != _Drag.none) return; // e.g. the cat is already held
    _drag = _Drag.add;
    _dragSpec = spec;
    _selectedId = null;
    _finger = _toWorld(global);
    HapticFeedback.selectionClick();
    _updateGhost();
  }

  void _panelDragUpdateImpl(FurnitureSpec spec, Offset global) {
    if (_drag != _Drag.add) return;
    _finger = _toWorld(global);
    _updateGhost();
  }

  void _panelDragEndImpl(FurnitureSpec spec) {
    if (_drag != _Drag.add) return;
    final gh = _ghost;
    if (gh?.cell != null && gh!.ok) {
      final placed = room.place(spec.kind, gh.cell!);
      if (placed != null) {
        _selectedId = placed.id;
        HapticFeedback.lightImpact();
      }
    } else if (gh?.cell != null) {
      _showToast('여기엔 놓을 수 없어요');
    }
    _drag = _Drag.none;
    _dragSpec = null;
    _ghost = null;
  }

  /// Tapping a card puts the item on the first free spot, front to back.
  void _placeAnywhereImpl(FurnitureSpec spec) {
    const order = [2, 1, 3, 0, 4];
    for (final y in order) {
      if (y + spec.rows > Room.rows) continue;
      for (var dx = 0; dx <= Room.cols; dx++) {
        for (final sign in [1, -1]) {
          final x = (Room.cols - spec.cols) ~/ 2 + dx * sign;
          if (x < 0 || x + spec.cols > Room.cols) continue;
          final placed = room.place(spec.kind, Point(x, y));
          if (placed != null) {
            _selectedId = placed.id;
            HapticFeedback.lightImpact();
            return;
          }
        }
      }
    }
    _showToast('빈 자리가 없어요');
  }

  void _storeSelectedImpl() {
    final item = room.placed.where((p) => p.id == _selectedId).firstOrNull;
    if (item == null) return;
    room.remove(item);
    _selectedId = null;
    _showToast('${item.spec.name}을(를) 가구 탭에 넣었어요');
  }


  // Every input handler rebuilds so changes show even without the ticker.
  void _onTapUp(TapUpDetails d) => setState(() => _onTapUpImpl(d));
  void _onPanStart(DragStartDetails d) => setState(() => _onPanStartImpl(d));
  void _onPanUpdate(DragUpdateDetails d) => setState(() => _onPanUpdateImpl(d));
  void _onPanEnd() => setState(_onPanEndImpl);
  // Pressing and holding also lifts the cat (or furniture in the 가구 tab).
  void _onLongPressStart(LongPressStartDetails d) =>
      setState(() => _beginDrag(d.localPosition));
  void _onLongPressMove(LongPressMoveUpdateDetails d) =>
      setState(() => _moveDrag(d.localPosition));
  void _panelDragStart(FurnitureSpec s, Offset g) =>
      setState(() => _panelDragStartImpl(s, g));
  void _panelDragUpdate(FurnitureSpec s, Offset g) =>
      setState(() => _panelDragUpdateImpl(s, g));
  void _panelDragEnd(FurnitureSpec s) => setState(() => _panelDragEndImpl(s));
  void _placeAnywhere(FurnitureSpec s) => setState(() => _placeAnywhereImpl(s));
  void _storeSelected() => setState(_storeSelectedImpl);

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    // The Android back button closes the furniture panel before anything else.
    return PopScope(
      canPop: !_panelOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _panelOpen) _toggleFurniture();
      },
      child: _buildScaffold(context, padding),
    );
  }

  bool get _panelOpen =>
      _panel.status == AnimationStatus.forward ||
      _panel.status == AnimationStatus.completed;

  Widget _buildScaffold(BuildContext context, EdgeInsets padding) {
    return Scaffold(
      backgroundColor: Palette.skyBottom,
      body: LayoutBuilder(builder: (context, constraints) {
        final size = constraints.biggest;
        _worldSize = size;
        final navH = BottomNav.height + padding.bottom;
        final panelH = (FurniturePanel.height - FurniturePanel.navOverlap) *
            Curves.easeOut.transform(_panel.value);
        final area = Rect.fromLTRB(
          0,
          padding.top + 58,
          size.width,
          size.height - navH - panelH - 10,
        );
        final g = HouseGeometry.fit(area);
        if (_geo == null) cat.update(0, g, room); // place the cat before the first paint
        _geo = g;
        final horizon = ((g.body.bottom - g.body.height * 0.35) / size.height).clamp(0.3, 0.9);

        _scene
          ..geometry = g
          ..time = _time
          ..editMode = _editMode
          ..selectedId = _selectedId
          ..ghost = _ghost
          ..horizon = horizon;

        final selected = _editMode && _drag == _Drag.none
            ? room.placed.where((p) => p.id == _selectedId).firstOrNull
            : null;

        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                key: _worldKey,
                behavior: HitTestBehavior.opaque,
                dragStartBehavior: DragStartBehavior.down,
                onTapUp: _onTapUp,
                onPanStart: _onPanStart,
                onPanUpdate: _onPanUpdate,
                onPanEnd: (_) => _onPanEnd(),
                onPanCancel: _onPanEnd,
                onLongPressStart: _onLongPressStart,
                onLongPressMoveUpdate: _onLongPressMove,
                onLongPressEnd: (_) => _onPanEnd(),
                child: CustomPaint(
                  painter: WorldPainter(_scene, repaint: _frame),
                ),
              ),
            ),
            // Title ribbon.
            Positioned(
              top: padding.top + 10,
              left: 0,
              right: 0,
              child: const IgnorePointer(child: Center(child: _TitleRibbon())),
            ),
            // Put-away button above the selected furniture.
            if (selected != null)
              Builder(builder: (context) {
                final r = g.visualRect(selected);
                return Positioned(
                  left: (r.center.dx - 34).clamp(4.0, size.width - 72),
                  top: (r.top - 40).clamp(padding.top + 4, size.height),
                  child: _StoreButton(onTap: _storeSelected),
                );
              }),
            // Toast.
            if (_toast != null)
              Positioned(
                left: 0,
                right: 0,
                top: padding.top + 62,
                child: IgnorePointer(
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: Palette.outline.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(_toast!,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ),
              ),
            // Furniture tab.
            Positioned(
              left: 0,
              right: 0,
              bottom: navH - FurniturePanel.navOverlap - FurniturePanel.height * (1 - Curves.easeOut.transform(_panel.value)),
              child: IgnorePointer(
                ignoring: _panel.value < 0.9,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 0),
                  child: FurniturePanel(
                    room: room,
                    onTapItem: _placeAnywhere,
                    onDragStart: _panelDragStart,
                    onDragUpdate: _panelDragUpdate,
                    onDragEnd: _panelDragEnd,
                  ),
                ),
              ),
            ),
            // Nav bar.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: BottomNav(
                furnitureOpen: _panel.value > 0.5,
                onFurniture: _toggleFurniture,
                onMove: () => _open(const PlaceholderScreen.move()),
                onShop: () => _open(const PlaceholderScreen.shop()),
              ),
            ),
          ],
        );
      }),
    );
  }
}

class _TitleRibbon extends StatelessWidget {
  const _TitleRibbon();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
      decoration: BoxDecoration(
        color: Palette.panel,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Palette.outline, width: 2.5),
        boxShadow: const [BoxShadow(color: Color(0x22000000), offset: Offset(0, 3))],
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.pets_rounded, size: 18, color: Palette.catStripe),
          SizedBox(width: 6),
          Text('고양이 이삿짐센터',
              style: TextStyle(color: Palette.text, fontSize: 16, fontWeight: FontWeight.w900)),
        ],
      ),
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
