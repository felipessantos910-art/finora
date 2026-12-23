import 'package:sqlite3/sqlite3.dart';

// The older migration fixtures contain only the tables relevant to each test.
void createLegacyPlanningTables(Database db) {
  for (final sql in [
    'CREATE TABLE IF NOT EXISTS budgets (id INTEGER PRIMARY KEY, category_id INTEGER NOT NULL, monthly_limit_in_cents INTEGER NOT NULL, month INTEGER NOT NULL, year INTEGER NOT NULL, created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL)',
    'CREATE TABLE IF NOT EXISTS financial_goals (id INTEGER PRIMARY KEY, name TEXT NOT NULL, target_amount_in_cents INTEGER NOT NULL, current_amount_in_cents INTEGER NOT NULL, target_date INTEGER, description TEXT, created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL)',
    'CREATE TABLE IF NOT EXISTS recurring_transactions (id INTEGER PRIMARY KEY, title TEXT NOT NULL, amount_in_cents INTEGER NOT NULL, type TEXT NOT NULL, category_id INTEGER NOT NULL, frequency TEXT NOT NULL, start_date INTEGER NOT NULL, next_execution_date INTEGER NOT NULL, end_date INTEGER, is_active INTEGER NOT NULL, created_at INTEGER NOT NULL)',
    'CREATE TABLE IF NOT EXISTS budget_plans (id INTEGER PRIMARY KEY, name TEXT NOT NULL, start_date INTEGER NOT NULL, end_date INTEGER NOT NULL, legacy_budget_id INTEGER, created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL)',
    'CREATE TABLE IF NOT EXISTS budget_limits (id INTEGER PRIMARY KEY, plan_id INTEGER NOT NULL, category_id INTEGER NOT NULL, limit_in_cents INTEGER NOT NULL)',
    'CREATE TABLE IF NOT EXISTS goal_contributions (id INTEGER PRIMARY KEY, goal_id INTEGER NOT NULL, amount_in_cents INTEGER NOT NULL, date INTEGER NOT NULL, note TEXT)',
  ]) {
    db.execute(sql);
  }
}
