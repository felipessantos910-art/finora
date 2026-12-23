import '../../domain/money.dart';

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart' hide LoadingIndicator;
import 'package:intl/intl.dart';

import '../../core/theme/finora_theme.dart';
import '../../domain/analytics.dart';

String chartAmount(Money value, String currency) {
  final scale = math.pow(10, Currencies.get(currency).precision).toDouble();
  final n = value.toDouble() / scale;
  if (n != 0 && n.abs() < .001) return n.toStringAsPrecision(2);
  return NumberFormat.compact(locale: 'pt_BR').format(n);
}

class CandleChart extends StatelessWidget {
  final List<FinancialCandle> candles;
  final int? selected;
  final ValueChanged<int>? onSelected;
  final ValueChanged<int>? onNavigate;
  final bool showAverage;
  final String currency;
  const CandleChart({
    super.key,
    required this.candles,
    this.selected,
    this.onSelected,
    this.onNavigate,
    this.showAverage = true,
    this.currency = 'BRL',
  });

  @override
  Widget build(BuildContext context) {
    if (candles.isEmpty) {
      return const Center(child: Text('Sem dados no período.'));
    }
    return Semantics(
      label: 'Gráfico de abertura, máxima, mínima e fechamento do saldo',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final plotWidth = math.max(1.0, constraints.maxWidth - 62);
          return GestureDetector(
            onTapUp: onSelected == null
                ? null
                : (details) {
                    if (details.localPosition.dx >= plotWidth) return;
                    final index =
                        (details.localPosition.dx / plotWidth * candles.length)
                            .floor()
                            .clamp(0, candles.length - 1);
                    onSelected!(index);
                  },
            onHorizontalDragEnd: onNavigate == null
                ? null
                : (details) {
                    final velocity = details.primaryVelocity ?? 0;
                    if (velocity.abs() > 50) onNavigate!(velocity > 0 ? -1 : 1);
                  },
            child: CustomPaint(
              size: Size.infinite,
              painter: _CandlePainter(
                candles,
                selected,
                showAverage,
                currency,
                context.greenColor,
                context.redColor,
                context.borderColor,
                context.mutedColor,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CandlePainter extends CustomPainter {
  final List<FinancialCandle> candles;
  final int? selected;
  final bool showAverage;
  final String currency;
  final Color green, red, grid, text;
  const _CandlePainter(
    this.candles,
    this.selected,
    this.showAverage,
    this.currency,
    this.green,
    this.red,
    this.grid,
    this.text,
  );

  void label(Canvas canvas, String value, Offset at, {double size = 10}) {
    final painter = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(color: text, fontSize: size),
      ),
      textDirection: ui.TextDirection.ltr,
    )..layout();
    painter.paint(canvas, at);
    painter.dispose();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 70 || size.height < 80 || candles.isEmpty) return;
    final width = size.width - 62;
    final chartHeight = size.height * .70;
    final volumeTop = chartHeight + 7;
    final volumeHeight = size.height * .17;
    var high = candles.first.high,
        low = candles.first.low,
        maxVolume = Money.zero;
    for (final c in candles) {
      high = maxMoney(high, c.high);
      low = minMoney(low, c.low);
      maxVolume = maxMoney(maxVolume, c.volume);
    }
    if (high == low) {
      high += 100;
      low -= 100;
    }
    final range = high - low;
    double y(Money value) =>
        4 + (high - value) / (high - low) * (chartHeight - 8);
    final line = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final yy = 4 + (chartHeight - 8) * i / 4;
      canvas.drawLine(Offset(0, yy), Offset(width, yy), line);
      final value = high - (range * i ~/ 4);
      label(canvas, chartAmount(value, currency), Offset(width + 5, yy - 6));
    }
    final slot = width / candles.length;
    final body = math.min(13.0, math.max(1.2, slot * .6));
    final average = Path();
    for (var i = 0; i < candles.length; i++) {
      final c = candles[i], x = slot * (i + .5);
      if (selected == i) {
        canvas.drawRect(
          Rect.fromLTWH(x - slot / 2, 0, slot, size.height * .88),
          Paint()..color = green.withValues(alpha: .09),
        );
        final cross = Paint()
          ..color = text.withValues(alpha: .8)
          ..strokeWidth = 1;
        canvas.drawLine(Offset(x, 0), Offset(x, size.height * .88), cross);
        canvas.drawLine(
          Offset(0, y(c.close)),
          Offset(width, y(c.close)),
          cross,
        );
      }
      final color = c.close == c.open
          ? text
          : c.close > c.open
          ? green
          : red;
      final paint = Paint()
        ..color = color
        ..strokeWidth = math.min(1.5, slot);
      canvas.drawLine(Offset(x, y(c.high)), Offset(x, y(c.low)), paint);
      final top = math.min(y(c.open), y(c.close));
      final height = math.max(1.4, (y(c.open) - y(c.close)).abs());
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - body / 2, top, body, height),
          const Radius.circular(1),
        ),
        paint,
      );
      if (maxVolume > 0 && c.volume > 0) {
        final h = volumeHeight * (c.volume / maxVolume);
        canvas.drawRect(
          Rect.fromLTWH(x - body / 2, volumeTop + volumeHeight - h, body, h),
          Paint()..color = color.withValues(alpha: .40),
        );
      }
      if (showAverage) {
        final start = math.max(0, i - 4);
        var sum = Money.zero;
        for (var j = start; j <= i; j++) {
          sum += candles[j].close;
        }
        final yy = y(sum ~/ (i - start + 1));
        if (i == 0) {
          average.moveTo(x, yy);
        } else {
          average.lineTo(x, yy);
        }
      }
    }
    if (selected != null && selected! >= 0 && selected! < candles.length) {
      final close = candles[selected!].close;
      final yy = y(close).clamp(10.0, chartHeight - 10);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(width + 1, yy - 9, 60, 18),
          const Radius.circular(3),
        ),
        Paint()..color = green,
      );
      label(
        canvas,
        chartAmount(close, currency),
        Offset(width + 4, yy - 6),
        size: 10,
      );
    }
    if (showAverage) {
      canvas.drawPath(
        average,
        Paint()
          ..color = const Color(0xffe9b768)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
    }
    for (final i in {0, candles.length ~/ 2, candles.length - 1}) {
      final date = DateFormat('dd/MM', 'pt_BR').format(candles[i].start);
      final x = (slot * (i + .5) - 14).clamp(0.0, math.max(0.0, width - 32));
      label(canvas, date, Offset(x.toDouble(), size.height * .89));
    }
  }

  @override
  bool shouldRepaint(covariant _CandlePainter old) =>
      old.candles != candles ||
      old.selected != selected ||
      old.showAverage != showAverage ||
      old.currency != currency ||
      old.green != green ||
      old.red != red ||
      old.grid != grid ||
      old.text != text;
}

class CandleViewport extends StatefulWidget {
  final List<FinancialCandle> candles;
  final int? selected;
  final int visibleCount;
  final int offset;
  final bool showAverage;
  final String currency;
  final ValueChanged<int> onSelected;
  final void Function(int count, int offset) onWindow;
  const CandleViewport({
    super.key,
    required this.candles,
    required this.selected,
    required this.visibleCount,
    required this.offset,
    required this.showAverage,
    this.currency = 'BRL',
    required this.onSelected,
    required this.onWindow,
  });

  @override
  State<CandleViewport> createState() => _CandleViewportState();
}

class _CandleViewportState extends State<CandleViewport> {
  int initialCount = 24, initialOffset = 0;
  double initialX = 0;

  @override
  Widget build(BuildContext context) {
    final length = widget.candles.length;
    if (length == 0) return const Center(child: Text('Sem dados no período.'));
    final count = widget.visibleCount.clamp(1, 120);
    final maxOffset = (length - count).clamp(0, length);
    final offset = widget.offset.clamp(0, maxOffset);
    final end = length - offset;
    final start = (end - count).clamp(0, end);
    final visible = widget.candles.sublist(start, end);
    final selected =
        widget.selected != null &&
            widget.selected! >= start &&
            widget.selected! < end
        ? widget.selected! - start
        : visible.length - 1;
    return LayoutBuilder(
      builder: (context, constraints) {
        final slot =
            (constraints.maxWidth - 62).clamp(1.0, double.infinity) /
            visible.length;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 260,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onScaleStart: (details) {
                  initialCount = count;
                  initialOffset = offset;
                  initialX = details.localFocalPoint.dx;
                },
                onScaleUpdate: (details) {
                  if (details.pointerCount > 1) {
                    final next = (initialCount / details.scale).round().clamp(
                      5,
                      120,
                    );
                    widget.onWindow(
                      next,
                      initialOffset.clamp(0, (length - next).clamp(0, length)),
                    );
                  } else {
                    final delta =
                        ((details.localFocalPoint.dx - initialX) / slot)
                            .round();
                    widget.onWindow(
                      count,
                      (initialOffset + delta).clamp(0, maxOffset),
                    );
                  }
                },
                child: CandleChart(
                  candles: visible,
                  selected: selected,
                  showAverage: widget.showAverage,
                  currency: widget.currency,
                  onSelected: (i) => widget.onSelected(start + i),
                ),
              ),
            ),
            if (maxOffset > 0)
              Row(
                children: [
                  IconButton(
                    tooltip: 'Candles anteriores',
                    icon: const Icon(Icons.chevron_left),
                    onPressed: offset >= maxOffset
                        ? null
                        : () => widget.onWindow(
                            count,
                            (offset + count ~/ 2).clamp(0, maxOffset),
                          ),
                  ),
                  Expanded(
                    child: Slider(
                      min: 0,
                      max: maxOffset.toDouble(),
                      value: offset.toDouble(),
                      onChanged: (v) => widget.onWindow(count, v.round()),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Candles seguintes',
                    icon: const Icon(Icons.chevron_right),
                    onPressed: offset == 0
                        ? null
                        : () => widget.onWindow(
                            count,
                            (offset - count ~/ 2).clamp(0, maxOffset),
                          ),
                  ),
                ],
              ),
          ],
        );
      },
    );
  }
}

class LineSeriesChart extends StatelessWidget {
  final List<Object> first;
  final List<Object>? second;
  final List<String> labels;
  final bool axes;
  final String currency;
  const LineSeriesChart({
    super.key,
    required this.first,
    this.second,
    this.labels = const [],
    this.axes = true,
    this.currency = 'BRL',
  });

  @override
  Widget build(BuildContext context) => Semantics(
    label: second == null
        ? 'Evolução do saldo'
        : 'Receitas e despesas por período',
    child: CustomPaint(
      size: Size.infinite,
      painter: _LinesPainter(
        first,
        second,
        labels,
        axes,
        currency,
        context.greenColor,
        context.redColor,
        context.borderColor,
        context.mutedColor,
      ),
    ),
  );
}

class _LinesPainter extends CustomPainter {
  final List<Object> first;
  final List<Object>? second;
  final List<String> labels;
  final bool axes;
  final String currency;
  final Color green, red, grid, text;
  const _LinesPainter(
    this.first,
    this.second,
    this.labels,
    this.axes,
    this.currency,
    this.green,
    this.red,
    this.grid,
    this.text,
  );
  void label(Canvas canvas, String value, Offset at) {
    final tp = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(color: text, fontSize: 10),
      ),
      textDirection: ui.TextDirection.ltr,
    )..layout();
    tp.paint(canvas, at);
    tp.dispose();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (first.isEmpty || size.width < 30 || size.height < 24) return;
    final all = [...first, ...?second].map(Money.new).toList();
    var high = all.reduce(maxMoney), low = all.reduce(minMoney);
    if (high == low) {
      high += 100;
      low -= 100;
    }
    final width = size.width - (axes ? 42 : 4),
        height = size.height - (axes ? 19 : 4);
    double x(int i) => first.length == 1
        ? width / 2
        : 2 + (width - 4) * i / (first.length - 1);
    double y(Money n) => 3 + (high - n) / (high - low) * (height - 6);
    if (axes) {
      final p = Paint()..color = grid;
      for (var i = 0; i <= 3; i++) {
        final yy = 3 + (height - 6) * i / 3;
        canvas.drawLine(Offset(0, yy), Offset(width, yy), p);
        label(
          canvas,
          chartAmount(high - ((high - low) * i ~/ 3), currency),
          Offset(width + 3, yy - 6),
        );
      }
    }
    void draw(List<Object> raw, Color color) {
      final values = raw.map(Money.new).toList();
      if (values.length != first.length || values.isEmpty) return;
      final path = Path()..moveTo(x(0), y(values.first));
      for (var i = 1; i < values.length; i++) {
        path.lineTo(x(i), y(values[i]));
      }
      if (values.length > 1) {
        final fill = Path.from(path)
          ..lineTo(x(values.length - 1), height)
          ..lineTo(x(0), height)
          ..close();
        canvas.drawPath(fill, Paint()..color = color.withValues(alpha: .09));
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.drawCircle(
        Offset(x(values.length - 1), y(values.last)),
        3,
        Paint()..color = color,
      );
    }

    draw(first, green);
    if (second != null) draw(second!, red);
    if (axes && labels.length == first.length && labels.isNotEmpty) {
      for (final i in {0, first.length ~/ 2, first.length - 1}) {
        label(
          canvas,
          labels[i],
          Offset((x(i) - 12).clamp(0.0, math.max(0.0, width - 28)), height + 2),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _LinesPainter old) =>
      old.first != first ||
      old.second != second ||
      old.labels != labels ||
      old.axes != axes ||
      old.currency != currency ||
      old.green != green ||
      old.red != red ||
      old.grid != grid ||
      old.text != text;
}
