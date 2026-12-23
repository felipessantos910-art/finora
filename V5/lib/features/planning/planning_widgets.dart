import '../../domain/money.dart';

import 'package:material_ui/material_ui.dart' hide LoadingIndicator;
import 'package:intl/intl.dart';

import '../../core/formatters/money.dart';
import '../../core/theme/finora_theme.dart';
import '../../core/widgets/finora_widgets.dart';
import '../../domain/finance.dart';

String shortDate(DateTime date) =>
    DateFormat('dd/MM/yyyy', 'pt_BR').format(date);
String rangeLabel(DateTime start, DateTime endExclusive) =>
    '${shortDate(start)} a ${shortDate(DateTime(endExclusive.year, endExclusive.month, endExclusive.day - 1))}';

class ProgressAmount extends StatelessWidget {
  final Money current;
  final Money target;
  final Preferences prefs;
  const ProgressAmount({
    super.key,
    required this.current,
    required this.target,
    required this.prefs,
  });
  @override
  Widget build(BuildContext context) {
    final ratio = target <= 0 ? 0.0 : current / target;
    final color = ratio > 1 ? context.redColor : context.greenColor;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${MoneyFormat.format(current, prefs.currency, hidden: prefs.hideAmounts)} / ${MoneyFormat.format(target, prefs.currency, hidden: prefs.hideAmounts)}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            if (!prefs.hideAmounts)
              Text('${(ratio * 100).round()}%', style: TextStyle(color: color)),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: ratio.clamp(0.0, 1.0),
            minHeight: 6,
            color: color,
            backgroundColor: context.borderColor,
          ),
        ),
      ],
    );
  }
}

class PlanningDateField extends StatelessWidget {
  final String label;
  final DateTime? date;
  final ValueChanged<DateTime> onChanged;
  final VoidCallback? onClear;
  final bool enabled;
  const PlanningDateField({
    super.key,
    required this.label,
    required this.date,
    required this.onChanged,
    this.onClear,
    this.enabled = true,
  });
  @override
  Widget build(BuildContext context) => FinancialCard(
    padding: EdgeInsets.zero,
    child: ListTile(
      leading: const Icon(Icons.calendar_today_outlined),
      title: Text(label),
      subtitle: Text(date == null ? 'Sem data' : shortDate(date!)),
      trailing: onClear != null && date != null
          ? IconButton(
              tooltip: 'Limpar data',
              icon: const Icon(Icons.close),
              onPressed: onClear,
            )
          : const Icon(Icons.chevron_right),
      enabled: enabled,
      onTap: !enabled
          ? null
          : () async {
              final selected = await showDatePicker(
                context: context,
                initialDate: date ?? DateTime.now(),
                firstDate: DateTime(1900),
                lastDate: DateTime(2100, 12, 31),
                locale: const Locale('pt', 'BR'),
              );
              if (selected != null) onChanged(selected);
            },
    ),
  );
}

class PlanningError extends StatelessWidget {
  final String message;
  const PlanningError({
    super.key,
    this.message = 'Não foi possível carregar os dados.',
  });
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Text(message, textAlign: TextAlign.center),
    ),
  );
}
