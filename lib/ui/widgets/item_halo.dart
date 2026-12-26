import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../art/art.dart';

/// 그림 윤곽을 따라 번지는 빛 (반짝 아이템, D-150). 그림을 한 가지 색(또는 무지개)으로 칠해 조금 크게 ·
/// 흐리게 뒤에 깐다. 흐림은 비싸서 한 번만 계산해 그림으로 구워 두고 같은 아이템끼리 나눠 쓴다 (D-403).
class ItemHalo extends StatefulWidget {
  const ItemHalo({
    super.key,
    required this.art,
    required this.size,
    required this.sweep,
    this.solid,
  });
  final ArtRef art;
  final double size;

  /// 한 가지 색. 없으면 [sweep].
  final Color? solid;
  final Gradient sweep;

  @override
  State<ItemHalo> createState() => _ItemHaloState();
}

class _ItemHaloState extends State<ItemHalo> {
  static final Map<(String, Color?, double, double), Future<ui.Image?>> _baked =
      {};
  static const double _spread = 1.7;
  ui.Image? _image;
  Object? _key;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  @override
  void didUpdateWidget(ItemHalo old) {
    super.didUpdateWidget(old);
    _load();
  }

  void _load() {
    if (!widget.art.available) return;
    final px = min(MediaQuery.devicePixelRatioOf(context), 3.0);
    final key = (widget.art.path, widget.solid, widget.size, px);
    if (_key == key) return;
    _key = key;
    _image = null;
    if (_baked.length > 40) _baked.clear();
    final made = _baked.putIfAbsent(
      key,
      () => _bake(createLocalImageConfiguration(context), px),
    );
    unawaited(
      made.then((im) {
        if (mounted && _key == key) setState(() => _image = im);
      }),
    );
  }

  Future<ui.Image?> _bake(ImageConfiguration config, double px) {
    final done = Completer<ui.Image?>();
    final s = widget.size, solid = widget.solid, sweep = widget.sweep;
    final stream = AssetImage(widget.art.path).resolve(config);
    late final ImageStreamListener on;
    on = ImageStreamListener(
      (info, _) {
        stream.removeListener(on);
        done.complete(_draw(info.image, s, px, solid, sweep));
      },
      onError: (_, _) {
        stream.removeListener(on);
        done.complete(null);
      },
    );
    stream.addListener(on);
    return done.future;
  }

  static Future<ui.Image> _draw(
    ui.Image src,
    double s,
    double px,
    Color? solid,
    Gradient sweep,
  ) {
    final rec = ui.PictureRecorder();
    final side = s * _spread;
    final c = Canvas(rec)
      ..scale(px)
      ..translate(side / 2, side / 2);
    // contain: 그림 비율 그대로 칸 안에
    final k = min(s / src.width, s / src.height);
    final dst = Rect.fromCenter(
      center: Offset.zero,
      width: src.width * k,
      height: src.height * k,
    );
    final whole = Offset.zero & Size(src.width * 1.0, src.height * 1.0);
    for (final (scale, blur, alpha) in [
      (1.22, s * 0.07, 0.75),
      (1.09, s * 0.015, 1.0),
    ]) {
      c.save();
      c.scale(scale);
      c.saveLayer(
        null,
        Paint()
          ..imageFilter = ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur)
          ..color = Color.fromRGBO(0, 0, 0, alpha),
      );
      c.drawImageRect(
        src,
        whole,
        dst,
        Paint()
          ..filterQuality = FilterQuality.medium
          ..colorFilter = ColorFilter.mode(
            solid ?? Colors.white,
            BlendMode.srcIn,
          ),
      );
      if (solid == null) {
        final box = Rect.fromCenter(center: Offset.zero, width: s, height: s);
        c.drawRect(
          box,
          Paint()
            ..blendMode = BlendMode.srcATop
            ..shader = sweep.createShader(box),
        );
      }
      c.restore();
      c.restore();
    }
    final pic = rec.endRecording();
    final im = pic.toImage((side * px).ceil(), (side * px).ceil());
    return im.whenComplete(pic.dispose);
  }

  @override
  Widget build(BuildContext context) {
    final im = _image;
    return im == null
        ? const SizedBox.shrink()
        : OverflowBox(
            maxWidth: widget.size * _spread,
            maxHeight: widget.size * _spread,
            child: RawImage(
              image: im,
              width: widget.size * _spread,
              height: widget.size * _spread,
              fit: BoxFit.fill,
              filterQuality: FilterQuality.low,
            ),
          );
  }
}
