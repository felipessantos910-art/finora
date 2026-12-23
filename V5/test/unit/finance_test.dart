import 'package:finora/domain/money.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:finora/core/formatters/money.dart';
import 'package:finora/domain/finance.dart';

LedgerEntry entry(int amount, EntryKind kind, DateTime date) => LedgerEntry(
  id: 1,
  title: 'Teste',
  amount: amount,
  kind: kind,
  date: date,
  category: CategoryInfo(
    id: 1,
    name: 'Teste',
    kind: kind,
    icon: 'more',
    color: 0,
  ),
  createdAt: date,
  updatedAt: date,
);

void main() {
  group('Regras financeiras', () {
    test('soma entradas, saídas e saldo inicial em centavos', () {
      final day = DateTime(2026, 12, 20);
      final totals = FinancialRules.sum([
        entry(500000, EntryKind.income, day),
        entry(200000, EntryKind.expense, day),
        entry(90, EntryKind.expense, day),
      ]);
      expect(totals.income, Money(500000));
      expect(totals.expense, Money(200090));
      expect(totals.net, Money(299910));
      expect(FinancialRules.balance(200000, totals), Money(499910));
    });
    test('saldo ignora lançamentos futuros e aceita períodos vazios', () {
      final day = DateTime(2026, 12, 20, 15);
      final totals = FinancialRules.sum([
        entry(10, EntryKind.income, DateTime(2026, 12, 20)),
        entry(900, EntryKind.expense, DateTime(2026, 12, 21)),
      ], through: day);
      expect(totals.net, Money(10));
      expect(FinancialRules.sum([]).net, Money(0));
    });
    test('comparação trata base zero e resultados negativos', () {
      expect(FinancialRules.changePercent(100, 0), isNull);
      expect(FinancialRules.changePercent(125, 100), 25);
      expect(FinancialRules.changePercent(-50, -100), 50);
    });
    test('períodos têm limite final exclusivo e atravessam o ano', () {
      final p = Period.month(DateTime(2026, 12, 23));
      expect(p.start, DateTime(2026, 12));
      expect(p.end, DateTime(2027, 1));
      expect(
        Period.days(DateTime(2026, 12, 1), DateTime(2026, 12, 2)).end,
        DateTime(2026, 12, 3),
      );
    });
  });

  group('Valores monetários', () {
    test('converte sem aritmética decimal intermediária', () {
      expect(MoneyFormat.parse('50,90'), Money(5090));
      expect(MoneyFormat.parse('1.234,56'), Money(123456));
      expect(MoneyFormat.parse('1234.5'), Money(123450));
      expect(MoneyFormat.parse('-0,01', allowNegative: true), Money(-1));
      expect(MoneyFormat.parse('9999999999,99'), Money(999999999999));
      expect(MoneyFormat.input(-5090), '-50,90');
      expect(
        MoneyFormat.format(123456, 'BRL').replaceAll('\u00a0', ' '),
        'R\$ 1.234,56',
      );
    });
    test('rejeita formatos inválidos e valores fora do limite', () {
      for (final value in [
        '',
        '-',
        '1,234',
        '1.23.45',
        'abc',
        '-1',
        '1000000000000000000000000000000000000000000000000000000000000',
      ]) {
        expect(MoneyFormat.parse(value), isNull, reason: value);
      }
      expect(MoneyFormat.format(123, 'BRL', hidden: true), '••••••');
    });
  });
}
