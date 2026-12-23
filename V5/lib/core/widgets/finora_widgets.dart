import '../../domain/money.dart';

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' hide LoadingIndicator;
import 'package:flutter/services.dart';

import '../../domain/finance.dart';
import '../formatters/money.dart';
import '../theme/finora_theme.dart';
import 'artwork.dart';

class FinoraLogo extends StatelessWidget {
  final double size;
  const FinoraLogo({super.key, this.size = 56});
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Finora',
    image: true,
    child: SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _LogoPainter(context.greenColor)),
    ),
  );
}

class _LogoPainter extends CustomPainter {
  final Color color;
  _LogoPainter(this.color);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 64, size.height / 64);
    final paint = Paint()..color = color;
    for (final bar in [
      const Rect.fromLTWH(11, 45, 10, 13),
      const Rect.fromLTWH(27, 36, 10, 22),
      const Rect.fromLTWH(43, 25, 10, 33),
    ]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(bar, const Radius.circular(2)),
        paint,
      );
    }
    final line = Path()
      ..moveTo(11, 37)
      ..quadraticBezierTo(32, 31, 53, 8);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(line, stroke);
    canvas.drawPath(
      Path()
        ..moveTo(43, 9)
        ..lineTo(55, 6)
        ..lineTo(53, 18),
      stroke,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LogoPainter oldDelegate) => color != oldDelegate.color;
}

class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  const PrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.busy = false,
  });
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: 52,
    child: FilledButton(
      onPressed: busy ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: context.greenColor,
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
      ),
      child: busy
          ? const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(label),
    ),
  );
}

class SecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  const SecondaryButton({super.key, required this.label, this.onPressed});
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: 48,
    child: TextButton(onPressed: onPressed, child: Text(label)),
  );
}

class FinancialCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const FinancialCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });
  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: context.cardColor,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: context.borderColor),
    ),
    child: Material(type: MaterialType.transparency, child: child),
  );
}

class CategoryIcon extends StatelessWidget {
  final CategoryInfo category;
  final double size;
  const CategoryIcon({super.key, required this.category, this.size = 24});
  static IconData iconFor(String key) => switch (key) {
    'work' => Icons.work_outline_rounded,
    'computer' => Icons.laptop_outlined,
    'trend' => Icons.trending_up_rounded,
    'gift' => Icons.card_giftcard_rounded,
    'diamond' => Icons.diamond_outlined,
    'food' => Icons.restaurant_outlined,
    'car' => Icons.directions_car_outlined,
    'home' => Icons.home_outlined,
    'repeat' => Icons.autorenew_rounded,
    'movie' => Icons.movie_outlined,
    'health' => Icons.favorite_outline_rounded,
    'bag' => Icons.shopping_bag_outlined,
    'school' => Icons.school_outlined,
    'fitness' => Icons.fitness_center_rounded,
    _ => Icons.more_horiz_rounded,
  };
  static Color colorFor(int index) => FinoraColors.category[index.clamp(0, 5)];
  @override
  Widget build(BuildContext context) {
    final icon = Icon(
      iconFor(category.icon),
      size: size,
      color: colorFor(category.color),
    );
    return category.imageData == null
        ? icon
        : Artwork(
            data: category.imageData,
            size: size,
            fallback: icon,
            circle: false,
          );
  }
}

class CategoryTile extends StatelessWidget {
  final CategoryInfo category;
  final bool selected;
  final VoidCallback onTap;
  const CategoryTile({
    super.key,
    required this.category,
    required this.selected,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: Material(
      color: selected
          ? context.greenColor.withValues(alpha: .09)
          : context.cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected ? context.greenColor : context.borderColor,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                CategoryIcon.iconFor(category.icon),
                color: selected
                    ? context.greenColor
                    : CategoryIcon.colorFor(category.color),
              ),
              const SizedBox(height: 6),
              Text(
                category.name,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class TransactionTile extends StatelessWidget {
  final LedgerEntry entry;
  final Preferences preferences;
  final VoidCallback? onTap;
  final bool showDate;
  const TransactionTile({
    super.key,
    required this.entry,
    required this.preferences,
    this.onTap,
    this.showDate = true,
  });
  @override
  Widget build(BuildContext context) {
    final income = entry.kind == EntryKind.income;
    final color = income ? context.greenColor : context.redColor;
    final today = DateTime.now();
    final day = DateTime(today.year, today.month, today.day);
    final dateLabel = DateUtils.isSameDay(entry.date, day)
        ? 'Hoje'
        : DateUtils.isSameDay(
            entry.date,
            DateTime(day.year, day.month, day.day - 1),
          )
        ? 'Ontem'
        : '${entry.date.day.toString().padLeft(2, '0')}/${entry.date.month.toString().padLeft(2, '0')}';
    final detail = entry.isScheduled(today)
        ? 'Agendada'
        : '$dateLabel · ${entry.kind.label}';
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 2),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withValues(alpha: .13),
              ),
              child: Artwork(
                data: entry.imageData ?? entry.category.imageData,
                size: 42,
                fallback: Icon(
                  income ? Icons.north_east_rounded : Icons.south_rounded,
                  color: color,
                  size: 21,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  if (showDate) ...[
                    const SizedBox(height: 3),
                    Text(
                      detail,
                      style: TextStyle(fontSize: 12, color: context.mutedColor),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                '${preferences.hideAmounts
                    ? ''
                    : income
                    ? '+ '
                    : '− '}${MoneyFormat.format(entry.amount, preferences.currency, hidden: preferences.hideAmounts)}',
                textAlign: TextAlign.end,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class FilterChipButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const FilterChipButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: Material(
      color: selected ? context.greenColor : context.cardColor,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? context.greenColor : context.borderColor,
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: Text(
            label,
            style: TextStyle(
              color: selected
                  ? Theme.of(context).colorScheme.onPrimary
                  : context.mutedColor,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              fontSize: 13,
            ),
          ),
        ),
      ),
    ),
  );
}

class PeriodSelector extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;
  const PeriodSelector({
    super.key,
    required this.labels,
    required this.selected,
    required this.onChanged,
  });
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          FilterChipButton(
            label: labels[i],
            selected: selected == i,
            onTap: () => onChanged(i),
          ),
          if (i < labels.length - 1) const SizedBox(width: 8),
        ],
      ],
    ),
  );
}

class SearchField extends StatelessWidget {
  final ValueChanged<String> onChanged;
  final bool autofocus;
  const SearchField({
    super.key,
    required this.onChanged,
    this.autofocus = false,
  });
  @override
  Widget build(BuildContext context) => TextField(
    autofocus: autofocus,
    onChanged: onChanged,
    decoration: const InputDecoration(
      hintText: 'Buscar nome, descrição ou categoria',
      prefixIcon: Icon(Icons.search_rounded),
    ),
  );
}

class AmountInput extends StatelessWidget {
  final TextEditingController controller;
  final String currency;
  final String? error;
  const AmountInput({
    super.key,
    required this.controller,
    required this.currency,
    this.error,
  });
  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    inputFormatters: [
      FilteringTextInputFormatter.allow(RegExp(r'[0-9,.]')),
      LengthLimitingTextInputFormatter(64),
    ],
    style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w600),
    decoration: InputDecoration(
      labelText: 'Valor',
      hintText: '0,00',
      errorText: error,
      prefixText: '${MoneyFormat.symbols[currency] ?? currency} ',
    ),
  );
}

class DateSelector extends StatelessWidget {
  final DateTime date;
  final ValueChanged<DateTime> onChanged;
  const DateSelector({super.key, required this.date, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final label = date == today
        ? 'Hoje'
        : '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
    return SettingsTile(
      icon: Icons.calendar_today_outlined,
      title: 'Data',
      trailingText: label,
      onTap: () async {
        final result = await showDatePicker(
          context: context,
          initialDate: date,
          firstDate: DateTime(1900),
          lastDate: DateTime(2100, 12, 31),
          locale: const Locale('pt', 'BR'),
        );
        if (result != null) onChanged(result);
      },
    );
  }
}

class SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? trailingText;
  final VoidCallback? onTap;
  final Widget? trailing;
  const SettingsTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailingText,
    this.onTap,
    this.trailing,
  });
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 1),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    leading: Icon(icon, color: context.mutedColor),
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle!),
    trailing:
        trailing ??
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (trailingText != null)
              Text(trailingText!, style: TextStyle(color: context.greenColor)),
            const Icon(Icons.chevron_right_rounded),
          ],
        ),
    onTap: onTap,
  );
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final Widget? action;
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 12),
    child: Column(
      children: [
        Icon(icon, size: 34, color: context.mutedColor),
        const SizedBox(height: 10),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
        ),
        const SizedBox(height: 5),
        Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(color: context.mutedColor, fontSize: 13),
        ),
        if (action != null) ...[const SizedBox(height: 12), action!],
      ],
    ),
  );
}

class LoadingIndicator extends StatelessWidget {
  const LoadingIndicator({super.key});
  @override
  Widget build(BuildContext context) =>
      const Center(child: CircularProgressIndicator());
}

Future<bool> confirmationDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(
              foregroundColor: destructive
                  ? context.redColor
                  : context.greenColor,
            ),
            child: Text(confirmLabel),
          ),
        ],
      ),
    ) ??
    false;

class BalanceCard extends StatelessWidget {
  final Money balance;
  final Preferences preferences;
  final double? change;
  final List<MonthPoint> points;
  final VoidCallback? onToggle;
  final bool showChart;
  const BalanceCard({
    super.key,
    required this.balance,
    required this.preferences,
    this.change,
    required this.points,
    this.onToggle,
    this.showChart = true,
  });
  @override
  Widget build(BuildContext context) => FinancialCard(
    padding: const EdgeInsets.all(18),
    child: Row(
      children: [
        Expanded(
          flex: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Saldo atual',
                    style: TextStyle(color: context.mutedColor, fontSize: 13),
                  ),
                  if (onToggle != null)
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 30,
                        minHeight: 30,
                      ),
                      tooltip: preferences.hideAmounts
                          ? 'Mostrar valores'
                          : 'Ocultar valores',
                      onPressed: onToggle,
                      icon: Icon(
                        preferences.hideAmounts
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 17,
                        color: context.mutedColor,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  MoneyFormat.format(
                    balance,
                    preferences.currency,
                    hidden: preferences.hideAmounts,
                  ),
                  style: const TextStyle(
                    fontSize: 27,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                preferences.hideAmounts
                    ? 'Valores ocultos'
                    : change == null
                    ? 'Sem base no mês anterior'
                    : '${change! >= 0 ? '↑' : '↓'} ${change!.abs().toStringAsFixed(1).replaceAll('.', ',')}% no mês',
                style: TextStyle(fontSize: 11, color: context.mutedColor),
              ),
            ],
          ),
        ),
        if (!preferences.hideAmounts && showChart) ...[
          const SizedBox(width: 6),
          Expanded(
            flex: 2,
            child: SizedBox(
              height: 64,
              child: FinancialChart(points: points, line: true),
            ),
          ),
        ],
      ],
    ),
  );
}

class FinancialChart extends StatelessWidget {
  final List<MonthPoint> points;
  final bool line;
  const FinancialChart({super.key, required this.points, this.line = false});
  @override
  Widget build(BuildContext context) => Semantics(
    label: line ? 'Evolução do resultado' : 'Movimentações mensais',
    child: CustomPaint(
      painter: _ChartPainter(
        points,
        line,
        context.greenColor,
        context.borderColor,
      ),
      size: Size.infinite,
    ),
  );
}

class _ChartPainter extends CustomPainter {
  final List<MonthPoint> points;
  final bool line;
  final Color color;
  final Color grid;
  _ChartPainter(this.points, this.line, this.color, this.grid);
  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty || size.isEmpty) return;
    final paint = Paint()
      ..color = grid.withValues(alpha: .5)
      ..strokeWidth = 1;
    for (var i = 1; i <= 3; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
    if (line) {
      final values = points.map((e) => e.totals.net.toDouble()).toList();
      if (values.length == 1) {
        canvas.drawCircle(
          Offset(size.width / 2, size.height / 2),
          3,
          Paint()..color = color,
        );
        return;
      }
      final low = values.reduce(math.min);
      final high = values.reduce(math.max);
      final span = high - low;
      final path = Path();
      for (var i = 0; i < values.length; i++) {
        final x = values.length == 1
            ? 0.0
            : size.width * i / (values.length - 1);
        final y = span == 0
            ? size.height * .65
            : size.height * (.9 - .8 * (values[i] - low) / span);
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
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
      return;
    }
    final maxValue = points.fold(
      Money.zero,
      (v, e) => maxMoney(v, maxMoney(e.totals.income, e.totals.expense)),
    );
    final slot = size.width / points.length;
    for (var i = 0; i < points.length; i++) {
      final total = points[i].totals;
      final width = math.min(22.0, slot * .32);
      for (var j = 0; j < 2; j++) {
        final value = j == 0 ? total.income : total.expense;
        if (value.isZero || maxValue.isZero) continue;
        final height = size.height * .9 * (value / maxValue);
        final x = slot * (i + .5) + (j == 0 ? -width : 1);
        final rect = Rect.fromLTWH(x, size.height - height, width - 1, height);
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(4)),
          Paint()
            ..color = j == 0
                ? color.withValues(alpha: i == points.length - 1 ? 1 : .45)
                : FinoraColors.red.withValues(alpha: .7),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_ChartPainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.line != line ||
      oldDelegate.color != color ||
      oldDelegate.grid != grid;
}

class DonutChart extends StatelessWidget {
  final List<CategoryTotal> totals;
  const DonutChart({super.key, required this.totals});
  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _DonutPainter(totals, context.borderColor),
    size: const Size.square(112),
  );
}

class _DonutPainter extends CustomPainter {
  final List<CategoryTotal> totals;
  final Color empty;
  _DonutPainter(this.totals, this.empty);
  @override
  void paint(Canvas canvas, Size size) {
    final total = totals.fold(Money.zero, (sum, e) => sum + e.amount);
    final rect = (Offset.zero & size).deflate(9);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14;
    if (total.isZero) {
      canvas.drawCircle(
        size.center(Offset.zero),
        rect.width / 2,
        paint..color = empty,
      );
      return;
    }
    var angle = -math.pi / 2;
    for (final item in totals) {
      final sweep = 2 * math.pi * (item.amount / total);
      canvas.drawArc(
        rect,
        angle,
        sweep,
        false,
        paint..color = CategoryIcon.colorFor(item.category.color),
      );
      angle += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter oldDelegate) =>
      oldDelegate.totals != totals || oldDelegate.empty != empty;
}

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}
