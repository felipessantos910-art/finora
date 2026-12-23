import 'package:sqlite3/sqlite3.dart';

BigInt _number(Object? value) => switch (value) {
  int() => BigInt.from(value),
  String() => BigInt.parse(value),
  null => BigInt.zero,
  _ => throw ArgumentError.value(value),
};

class _MoneySum implements WindowFunction<BigInt> {
  @override
  AggregateContext<BigInt> createContext() => AggregateContext(BigInt.zero);
  @override
  void step(SqliteArguments arguments, AggregateContext<BigInt> context) =>
      context.value += _number(arguments.first);
  @override
  void inverse(SqliteArguments arguments, AggregateContext<BigInt> context) =>
      context.value -= _number(arguments.first);
  @override
  Object value(AggregateContext<BigInt> context) => context.value.toString();
  @override
  Object finalize(AggregateContext<BigInt> context) => value(context);
}

class _MoneyExtreme implements AggregateFunction<BigInt?> {
  final bool maximum;
  _MoneyExtreme(this.maximum);
  @override
  AggregateContext<BigInt?> createContext() => AggregateContext(null);
  @override
  void step(SqliteArguments arguments, AggregateContext<BigInt?> context) {
    final next = _number(arguments.first);
    final old = context.value;
    if (old == null || (maximum ? next > old : next < old)) {
      context.value = next;
    }
  }

  @override
  Object? finalize(AggregateContext<BigInt?> context) =>
      context.value?.toString();
}

void registerMoneyFunctions(Database db) {
  for (final maximum in [false, true]) {
    db.createAggregateFunction(
      functionName: maximum ? 'money_max' : 'money_min',
      argumentCount: const AllowedArgumentCount(1),
      function: _MoneyExtreme(maximum),
    );
  }
  db.createAggregateFunction(
    functionName: 'money_sum',
    argumentCount: const AllowedArgumentCount(1),
    function: _MoneySum(),
  );
  db.createFunction(
    functionName: 'money_neg',
    argumentCount: const AllowedArgumentCount(1),
    function: (args) => (-_number(args.first)).toString(),
  );
  db.createFunction(
    functionName: 'money_cmp',
    argumentCount: const AllowedArgumentCount(2),
    function: (args) => _number(args[0]).compareTo(_number(args[1])),
  );
  db.createFunction(
    functionName: 'money_mul_cmp',
    argumentCount: const AllowedArgumentCount(4),
    function: (args) => (_number(args[0]) * _number(args[1])).compareTo(
      _number(args[2]) * _number(args[3]),
    ),
  );
}
