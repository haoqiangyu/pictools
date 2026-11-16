import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// 裁剪遮罩层组件
class CropOverlay extends StatefulWidget {
  /// 图片显示区域
  final Size imageSize;

  /// 裁剪区域（归一化坐标 0-1）
  final Rect cropRect;

  /// 裁剪区域变化回调
  final ValueChanged<Rect>? onCropRectChanged;

  /// 目标比例（null 表示自由裁剪）
  final double? aspectRatio;

  const CropOverlay({
    super.key,
    required this.imageSize,
    required this.cropRect,
    this.onCropRectChanged,
    this.aspectRatio,
  });

  @override
  State<CropOverlay> createState() => _CropOverlayState();
}

class _CropOverlayState extends State<CropOverlay> {
  Rect? _startRect;
  Offset? _firstDown, _startFocal;
  _HandlePosition? _handle;
  Size? _gestureSize;
  int _pointerCount = 0;
  double _startScale = 1;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size = constraints.biggest;
      if (!size.isFinite || size.isEmpty) return const SizedBox.shrink();
      // A fold/rotation can change the image transform mid-gesture. Cancel the
      // gesture so old view coordinates are never applied to the new layout.
      if (_gestureSize != null && _gestureSize != size) _end();
      final rect = _pixels(widget.cropRect, size);
      return Listener(
        onPointerDown: (event) {
          if (_pointerCount == 0) _firstDown = event.localPosition;
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onScaleStart: (details) {
            _startRect = widget.cropRect;
            _startFocal = details.pointerCount == 1
                ? _firstDown ?? details.localFocalPoint
                : details.localFocalPoint;
            _pointerCount = details.pointerCount;
            _startScale = 1;
            _gestureSize = size;
            _handle = details.pointerCount == 1 && _firstDown != null
                ? _hitHandle(_startFocal!, rect, size)
                : null;
          },
          onScaleUpdate: (details) => _update(details, size),
          onScaleEnd: (_) => _end(),
          child: MouseRegion(
            cursor: SystemMouseCursors.move,
            child: CustomPaint(
              painter: _CropPainter(rect, widget.aspectRatio == null),
              size: Size.infinite,
            ),
          ),
        ),
      );
    },
  );

  _HandlePosition? _hitHandle(Offset point, Rect rect, Size size) {
    // Choose the nearest corner; overlapping targets never select the wrong
    // side of a small crop. Every point along an edge is also draggable.
    final corners =
        {
          _HandlePosition.topLeft: rect.topLeft,
          _HandlePosition.topRight: rect.topRight,
          _HandlePosition.bottomLeft: rect.bottomLeft,
          _HandlePosition.bottomRight: rect.bottomRight,
        }.entries.toList()..sort(
          (a, b) => (a.value - point).distanceSquared.compareTo(
            (b.value - point).distanceSquared,
          ),
        );
    Rect target(Offset center) => Rect.fromLTWH(
      (center.dx - 24).clamp(0.0, math.max(0.0, size.width - 48)),
      (center.dy - 24).clamp(0.0, math.max(0.0, size.height - 48)),
      math.min(48.0, size.width),
      math.min(48.0, size.height),
    );
    // Keep the complete touch target inside the image, even at a full-size
    // crop's corners. Otherwise most of a centered target is unreachable.
    for (final corner in corners) {
      if (target(corner.value).contains(point)) return corner.key;
    }
    if (widget.aspectRatio != null) return null;
    final edges = {
      _HandlePosition.left: (point.dx - rect.left).abs(),
      _HandlePosition.right: (point.dx - rect.right).abs(),
      _HandlePosition.top: (point.dy - rect.top).abs(),
      _HandlePosition.bottom: (point.dy - rect.bottom).abs(),
    }.entries.toList()..sort((a, b) => a.value.compareTo(b.value));
    final edgeTargets = {
      _HandlePosition.left: Rect.fromLTRB(
        target(rect.centerLeft).left,
        rect.top - 24,
        target(rect.centerLeft).right,
        rect.bottom + 24,
      ),
      _HandlePosition.right: Rect.fromLTRB(
        target(rect.centerRight).left,
        rect.top - 24,
        target(rect.centerRight).right,
        rect.bottom + 24,
      ),
      _HandlePosition.top: Rect.fromLTRB(
        rect.left - 24,
        target(rect.topCenter).top,
        rect.right + 24,
        target(rect.topCenter).bottom,
      ),
      _HandlePosition.bottom: Rect.fromLTRB(
        rect.left - 24,
        target(rect.bottomCenter).top,
        rect.right + 24,
        target(rect.bottomCenter).bottom,
      ),
    };
    for (final edge in edges) {
      if (edgeTargets[edge.key]!.contains(point)) return edge.key;
    }
    return null;
  }

  void _update(ScaleUpdateDetails details, Size size) {
    if (_startRect == null || _startFocal == null) return;
    if (details.pointerCount != _pointerCount) {
      _startRect = widget.cropRect;
      _startFocal = details.localFocalPoint;
      _startScale = details.scale;
      _pointerCount = details.pointerCount;
      // Continue with a pan when a finger is lifted, without jumping to a handle.
      _handle = null;
      return;
    }
    final start = _pixels(_startRect!, size);
    final delta = details.localFocalPoint - _startFocal!;
    Rect result;
    if (_pointerCount > 1) {
      final minimum = math.min(
        1.0,
        math.max(44 / start.width, 44 / start.height),
      );
      final maximum = math.min(
        size.width / start.width,
        size.height / start.height,
      );
      final scale = (details.scale / _startScale).clamp(minimum, maximum);
      final focal = details.localFocalPoint;
      final center = focal + (start.center - _startFocal!) * scale;
      result = _boundedMove(
        Rect.fromCenter(
          center: center,
          width: start.width * scale,
          height: start.height * scale,
        ),
        size,
      );
    } else if (_handle == null) {
      result = _boundedMove(start.shift(delta), size);
    } else {
      result = _resize(start, delta, size, _handle!);
    }
    widget.onCropRectChanged?.call(
      Rect.fromLTRB(
        result.left / size.width,
        result.top / size.height,
        result.right / size.width,
        result.bottom / size.height,
      ),
    );
  }

  Rect _boundedMove(Rect rect, Size size) => Rect.fromLTWH(
    rect.left.clamp(0.0, math.max(0.0, size.width - rect.width)),
    rect.top.clamp(0.0, math.max(0.0, size.height - rect.height)),
    rect.width,
    rect.height,
  );

  Rect _resize(Rect start, Offset delta, Size size, _HandlePosition handle) {
    final left =
        handle == _HandlePosition.left ||
        handle == _HandlePosition.topLeft ||
        handle == _HandlePosition.bottomLeft;
    final right =
        handle == _HandlePosition.right ||
        handle == _HandlePosition.topRight ||
        handle == _HandlePosition.bottomRight;
    final top =
        handle == _HandlePosition.top ||
        handle == _HandlePosition.topLeft ||
        handle == _HandlePosition.topRight;
    final bottom =
        handle == _HandlePosition.bottom ||
        handle == _HandlePosition.bottomLeft ||
        handle == _HandlePosition.bottomRight;
    final minWidth = math.min(44.0, start.width);
    final minHeight = math.min(44.0, start.height);
    if (widget.aspectRatio == null) {
      return Rect.fromLTRB(
        left
            ? (start.left + delta.dx).clamp(0.0, start.right - minWidth)
            : start.left,
        top
            ? (start.top + delta.dy).clamp(0.0, start.bottom - minHeight)
            : start.top,
        right
            ? (start.right + delta.dx).clamp(start.left + minWidth, size.width)
            : start.right,
        bottom
            ? (start.bottom + delta.dy).clamp(
                start.top + minHeight,
                size.height,
              )
            : start.bottom,
      );
    }
    // Work in displayed pixels, with the original image aspect accounted for.
    // Project onto the ratio diagonal and keep the opposite corner anchored.
    final ratio =
        widget.aspectRatio! / widget.imageSize.aspectRatio * size.aspectRatio;
    final anchor = Offset(
      left ? start.right : start.left,
      top ? start.bottom : start.top,
    );
    final sx = left ? -1.0 : 1.0, sy = top ? -1.0 : 1.0;
    final width =
        start.width +
        (sx * delta.dx + sy * delta.dy / ratio) / (1 + 1 / (ratio * ratio));
    final maxWidth = math.min(
      left ? anchor.dx : size.width - anchor.dx,
      (top ? anchor.dy : size.height - anchor.dy) * ratio,
    );
    final minimum = math.min(
      maxWidth,
      math.min(start.width, math.max(44.0, 44 * ratio)),
    );
    final w = width.clamp(minimum, maxWidth), h = w / ratio;
    return Rect.fromLTWH(
      left ? anchor.dx - w : anchor.dx,
      top ? anchor.dy - h : anchor.dy,
      w,
      h,
    );
  }

  void _end() {
    _startRect = null;
    _firstDown = null;
    _startFocal = null;
    _gestureSize = null;
    _pointerCount = 0;
    _handle = null;
  }

  Rect _pixels(Rect rect, Size size) => Rect.fromLTRB(
    rect.left * size.width,
    rect.top * size.height,
    rect.right * size.width,
    rect.bottom * size.height,
  );
}

class _CropPainter extends CustomPainter {
  const _CropPainter(this.rect, this.free);
  final Rect rect;
  final bool free;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRect(rect),
      Paint()..color = const Color(0xAA000000),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white,
    );
    final grid = Paint()
      ..color = Colors.white.withValues(alpha: .5)
      ..strokeWidth = .5;
    for (var i = 1; i < 3; i++) {
      final x = rect.left + rect.width * i / 3;
      final y = rect.top + rect.height * i / 3;
      canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), grid);
      canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), grid);
    }
    for (final point in [
      rect.topLeft,
      rect.topRight,
      rect.bottomLeft,
      rect.bottomRight,
      if (free) ...[
        rect.topCenter,
        rect.bottomCenter,
        rect.centerLeft,
        rect.centerRight,
      ],
    ]) {
      final handle = RRect.fromRectAndRadius(
        Rect.fromCenter(center: point, width: 14, height: 14),
        const Radius.circular(2),
      );
      canvas.drawRRect(handle, Paint()..color = Colors.white);
      canvas.drawRRect(
        handle,
        Paint()
          ..color = AppTheme.accentColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
  }

  @override
  bool shouldRepaint(_CropPainter old) => rect != old.rect || free != old.free;
}

enum _HandlePosition {
  topLeft,
  topRight,
  bottomLeft,
  bottomRight,
  top,
  bottom,
  left,
  right;

  bool get isCorner =>
      this == topLeft ||
      this == topRight ||
      this == bottomLeft ||
      this == bottomRight;
}
