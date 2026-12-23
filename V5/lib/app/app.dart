import 'dart:async';

import 'package:material_ui/material_ui.dart' hide LoadingIndicator;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/finora_theme.dart';
import '../core/widgets/finora_widgets.dart';
import '../domain/finance.dart';
import '../features/onboarding/onboarding.dart';
import '../features/dashboard/dashboard.dart';
import '../features/transactions/transactions.dart';
import '../features/reports/reports.dart';
import '../features/settings/settings.dart';
import '../features/settings/personalization.dart';
import '../features/csv/csv_screens.dart';
import '../features/planning/budgets.dart';
import '../features/planning/goals.dart';
import '../features/planning/recurring.dart';
import '../features/planning/categories.dart';
import '../features/planning/planning_hub.dart';
import '../features/planning/insights.dart';
import '../features/intelligence/analysis_hub.dart';
import '../features/intelligence/trading_screen.dart';
import '../features/intelligence/heatmap_screen.dart';
import '../features/intelligence/category_trend_screens.dart';
import '../features/intelligence/reports_screen.dart';
import '../features/intelligence/alerts_screen.dart';
import '../features/intelligence/scheduled_screen.dart';
import '../shared/providers.dart';
import '../data/planning_repository.dart';
import '../features/wallets/wallet_screens.dart';

class FinoraApp extends ConsumerStatefulWidget {
  const FinoraApp({super.key});
  @override
  ConsumerState<FinoraApp> createState() => _FinoraAppState();
}

class _FinoraAppState extends ConsumerState<FinoraApp>
    with WidgetsBindingObserver {
  Timer? midnightTimer;
  late final GoRouter router = GoRouter(
    initialLocation: '/welcome',
    routes: [
      GoRoute(path: '/welcome', builder: (_, _) => const WelcomeScreen()),
      GoRoute(path: '/setup', builder: (_, _) => const SetupScreen()),
      ShellRoute(
        builder: (context, state, child) =>
            AppShell(location: state.uri.path, child: child),
        routes: [
          GoRoute(path: '/home', builder: (_, _) => const DashboardScreen()),
          GoRoute(path: '/analysis', builder: (_, _) => const AnalysisHub()),
          GoRoute(path: '/reports', builder: (_, _) => const ReportsScreen()),
          GoRoute(
            path: '/transactions',
            builder: (_, _) => const TransactionsScreen(),
          ),
          GoRoute(path: '/profile', builder: (_, _) => const SettingsScreen()),
        ],
      ),
      GoRoute(
        path: '/transaction/new',
        builder: (_, _) => const TransactionEditor(),
      ),
      GoRoute(
        path: '/entry/:id',
        builder: (_, state) =>
            EntryDetails(id: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/entry/:id/edit',
        builder: (_, state) =>
            TransactionEditor(id: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(path: '/wallets', builder: (_, _) => const WalletsScreen()),
      GoRoute(path: '/planning', builder: (_, _) => const PlanningHub()),
      GoRoute(path: '/scheduled', builder: (_, _) => const ScheduledScreen()),
      GoRoute(
        path: '/search',
        builder: (_, _) => const TransactionsScreen(initialSearch: true),
      ),
      GoRoute(
        path: '/analysis/trading',
        builder: (_, _) => const TradingScreen(),
      ),
      GoRoute(
        path: '/analysis/heatmap',
        builder: (_, _) => const HeatmapScreen(),
      ),
      GoRoute(
        path: '/analysis/categories',
        builder: (_, _) => const CategoryAnalysisScreen(),
      ),
      GoRoute(path: '/analysis/trends', builder: (_, _) => const TrendScreen()),
      GoRoute(
        path: '/analysis/reports',
        builder: (_, _) => const IntelligenceReportsScreen(),
      ),
      GoRoute(path: '/alerts', builder: (_, _) => const AlertsScreen()),
      GoRoute(
        path: '/alerts/settings',
        builder: (_, _) => const AlertSettingsScreen(),
      ),
      GoRoute(path: '/insights', builder: (_, _) => const InsightsScreen()),
      GoRoute(path: '/categories', builder: (_, _) => const CategoriesScreen()),
      GoRoute(
        path: '/personalization',
        builder: (_, _) => const PersonalizationScreen(),
      ),
      GoRoute(
        path: '/personalization/dashboard',
        builder: (_, _) => const DashboardEditor(),
      ),
      GoRoute(path: '/csv', builder: (_, _) => const CsvHomeScreen()),
      GoRoute(path: '/csv/import', builder: (_, _) => const CsvImportScreen()),
      GoRoute(path: '/csv/export', builder: (_, _) => const CsvExportScreen()),
      GoRoute(path: '/budgets', builder: (_, _) => const BudgetsScreen()),
      GoRoute(path: '/budgets/new', builder: (_, _) => const BudgetEditor()),
      GoRoute(
        path: '/budgets/:id',
        builder: (_, state) =>
            BudgetDetails(id: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/budgets/:id/edit',
        builder: (_, state) =>
            BudgetEditor(id: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(path: '/goals', builder: (_, _) => const GoalsScreen()),
      GoRoute(path: '/goals/new', builder: (_, _) => const GoalEditor()),
      GoRoute(
        path: '/goals/:id',
        builder: (_, state) =>
            GoalDetails(id: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/goals/:id/edit',
        builder: (_, state) =>
            GoalEditor(id: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(path: '/recurring', builder: (_, _) => const RecurringScreen()),
      GoRoute(
        path: '/recurring/new',
        builder: (_, _) => const RecurringEditor(),
      ),
      GoRoute(
        path: '/recurring/:id/edit',
        builder: (_, state) =>
            RecurringEditor(id: int.parse(state.pathParameters['id']!)),
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('Página indisponível')),
      body: Center(
        child: TextButton(
          onPressed: () => context.go('/home'),
          child: const Text('Ir para início'),
        ),
      ),
    ),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _resumeRecurrences();
    });
  }

  void _resumeRecurrences() {
    if (!ref.read(recurrenceProcessingEnabledProvider)) return;
    ref.invalidate(alertsProvider);
    unawaited(_processRecurrences());
    midnightTimer?.cancel();
    final now = DateTime.now();
    final nextDay = DateTime(now.year, now.month, now.day + 1, 0, 0, 1);
    midnightTimer = Timer(nextDay.difference(now), _resumeRecurrences);
  }

  Future<void> _processRecurrences() async {
    try {
      final db = ref.read(databaseProvider);
      final wallets = await db.select(db.wallets).get();
      for (final wallet in wallets) {
        await PlanningRepository(db, wallet.id).processDue();
      }
    } catch (_) {
      // A próxima abertura ou a ação manual permite tentar novamente.
      debugPrint('Não foi possível atualizar os agendamentos.');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _resumeRecurrences();
    } else {
      midnightTimer?.cancel();
    }
  }

  @override
  void dispose() {
    midnightTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(preferencesProvider);
    final appearance = prefs.value?.appearance ?? Appearance.dark;
    return MaterialApp.router(
      title: 'Finora',
      debugShowCheckedModeBanner: false,
      theme: FinoraTheme.build(
        Brightness.light,
        accentIndex: prefs.value?.accentIndex ?? 0,
        accentColor: prefs.value?.accentColor,
      ),
      darkTheme: FinoraTheme.build(
        Brightness.dark,
        accentIndex: prefs.value?.accentIndex ?? 0,
        accentColor: prefs.value?.accentColor,
      ),
      themeMode: FinoraTheme.mode(appearance),
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: router,
      builder: (context, child) => prefs.hasError
          ? Scaffold(
              body: SafeArea(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Não foi possível abrir os dados locais. Reinicie o aplicativo para tentar novamente.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            )
          : child ?? const LoadingIndicator(),
    );
  }
}

class AppShell extends StatelessWidget {
  final String location;
  final Widget child;
  const AppShell({super.key, required this.location, required this.child});
  @override
  Widget build(BuildContext context) => Scaffold(
    body: child,
    bottomNavigationBar: AppBottomNavigation(location: location),
  );
}

class AppBottomNavigation extends StatelessWidget {
  final String location;
  const AppBottomNavigation({super.key, required this.location});
  @override
  Widget build(BuildContext context) {
    final items = [
      (Icons.home_rounded, 'Início', '/home'),
      (Icons.format_list_bulleted_rounded, 'Transações', '/transactions'),
      (Icons.add_rounded, 'Adicionar', '/transaction/new'),
      (Icons.bar_chart_rounded, 'Análises', '/analysis'),
      (Icons.person_outline_rounded, 'Perfil', '/profile'),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.cardColor,
        border: Border(top: BorderSide(color: context.borderColor)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: i == 2
                      ? Center(
                          child: Semantics(
                            button: true,
                            label: 'Adicionar transação',
                            child: Material(
                              color: context.greenColor,
                              shape: const CircleBorder(),
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: () => context.push(items[i].$3),
                                child: SizedBox.square(
                                  dimension: 46,
                                  child: Icon(
                                    items[i].$1,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onPrimary,
                                    size: 28,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        )
                      : _NavItem(
                          icon: items[i].$1,
                          label: items[i].$2,
                          selected: location == items[i].$3,
                          onTap: () => context.go(items[i].$3),
                        ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final color = selected ? context.greenColor : context.mutedColor;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 23),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 10,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
