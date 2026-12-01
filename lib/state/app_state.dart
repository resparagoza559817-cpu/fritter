import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../data/database.dart';
import '../models/models.dart';
import '../services/exchange_rate_service.dart';
import '../services/notification_service.dart';
import '../utils/format.dart';

const presetCategories = [
  'General',
  'Food',
  'Bills',
  'Transport',
  'Subscriptions',
  'Shopping',
];

/// Holds everything the screens show. Screens call the methods below, and
/// every change ends with notifyListeners() so the screens redraw.
class AppState extends ChangeNotifier with WidgetsBindingObserver {
  late Database _db;
  final _rates = ExchangeRateService();
  final _notifier = NotificationService();

  bool ready = false;

  List<Profile> profiles = [];
  Profile? current;

  // Data of the current profile only.
  List<ExpenseCategory> categories = [];
  List<Expense> expenses = [];
  List<Expense> trashedExpenses = [];
  List<Subscription> subscriptions = [];
  List<Subscription> trashedSubscriptions = [];
  List<Budget> budgets = []; // daily, weekly and/or monthly (sorted)

  /// Subscription reminder notifications (on by default).
  bool remindersOn = true;
  bool get remindersSupported => _notifier.supported;

  /// Small explanation lines under things (on by default, switch in About).
  bool showHints = true;

  double usdRate = ExchangeRateService.defaultRate;
  DateTime? rateUpdated;

  // ---------------------------------------------------------------- startup

  Future<void> init() async {
    if (ready) return;
    _db = await openAppDatabase();
    usdRate = await _rates.savedRate();
    rateUpdated = await _rates.savedUpdated();
    final prefs = await SharedPreferences.getInstance();
    remindersOn = prefs.getBool('reminders_on') ?? true;
    showHints = prefs.getBool('show_hints') ?? true;
    await _purgeTrash();
    await _loadProfiles();
    await _syncReminders();
    ready = true;
    notifyListeners();
    WidgetsBinding.instance.addObserver(this);
    refreshRate(); // try the internet, but don't wait for it
  }

  /// Anything in the Trash for more than 7 days is removed for good.
  Future<void> _purgeTrash() async {
    final cutoff =
        DateTime.now().subtract(const Duration(days: 7)).toIso8601String();
    await _db.delete('expenses',
        where: 'deleted_at IS NOT NULL AND deleted_at < ?', whereArgs: [cutoff]);
    await _db.delete('subscriptions',
        where: 'deleted_at IS NOT NULL AND deleted_at < ?', whereArgs: [cutoff]);
  }

  // --------------------------------------------------------------- loading

  Future<void> _loadProfiles({int? select}) async {
    final prefs = await SharedPreferences.getInstance();
    final rows = await _db.query('profiles', orderBy: 'id');
    profiles = rows.map(Profile.fromMap).toList();

    final wanted = select ?? prefs.getInt('current_profile_id');
    Profile? found;
    for (final p in profiles) {
      if (p.id == wanted) found = p;
    }
    found ??= profiles.isEmpty ? null : profiles.first;
    current = found;

    if (found != null) {
      await prefs.setInt('current_profile_id', found.id);
    } else {
      await prefs.remove('current_profile_id');
    }
    await _loadProfileData();
  }

  Future<void> _loadProfileData() async {
    final p = current;
    if (p == null) {
      categories = [];
      expenses = [];
      trashedExpenses = [];
      subscriptions = [];
      trashedSubscriptions = [];
      budgets = [];
      return;
    }

    final catRows = await _db.query('categories',
        where: 'profile_id = ?', whereArgs: [p.id], orderBy: 'id');
    categories = catRows.map(ExpenseCategory.fromMap).toList();

    final expRows = await _db
        .query('expenses', where: 'profile_id = ?', whereArgs: [p.id]);
    final allExpenses = expRows.map(Expense.fromMap).toList();
    expenses = allExpenses.where((e) => e.deletedAt == null).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    trashedExpenses = allExpenses.where((e) => e.deletedAt != null).toList()
      ..sort((a, b) => b.deletedAt!.compareTo(a.deletedAt!));

    final subRows = await _db
        .query('subscriptions', where: 'profile_id = ?', whereArgs: [p.id]);
    final allSubs = subRows.map(Subscription.fromMap).toList();
    subscriptions = allSubs.where((s) => s.deletedAt == null).toList()
      ..sort((a, b) => a.nextDue.compareTo(b.nextDue));
    trashedSubscriptions = allSubs.where((s) => s.deletedAt != null).toList()
      ..sort((a, b) => b.deletedAt!.compareTo(a.deletedAt!));

    final budgetRows = await _db
        .query('budgets', where: 'profile_id = ?', whereArgs: [p.id]);
    const order = ['daily', 'weekly', 'monthly'];
    budgets = budgetRows.map(Budget.fromMap).toList()
      ..sort((a, b) =>
          order.indexOf(a.period).compareTo(order.indexOf(b.period)));
  }

  Future<void> _refresh() async {
    await _loadProfileData();
    notifyListeners();
    await _syncReminders();
  }

  // ------------------------------------------------------------- reminders

  /// Makes the scheduled notifications match the subscriptions in the
  /// database (all profiles). Never throws: a notification problem must not
  /// break the app.
  Future<void> _syncReminders() async {
    if (!_notifier.supported) return;
    try {
      if (!remindersOn) {
        await _notifier.cancelAll();
        return;
      }
      final rows = await _db.query('subscriptions',
          where: 'deleted_at IS NULL AND paused = 0');
      final subs = rows.map(Subscription.fromMap).toList();

      // Ask for permission once, the first time there is something to remind.
      final prefs = await SharedPreferences.getInstance();
      if (subs.isNotEmpty && !(prefs.getBool('reminders_asked') ?? false)) {
        await prefs.setBool('reminders_asked', true);
        await _notifier.askPermission();
      }
      await _notifier.scheduleAll(subs);
    } catch (e) {
      debugPrint('Reminders could not be scheduled: $e');
    }
  }

  Future<void> setShowHints(bool on) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('show_hints', on);
    showHints = on;
    notifyListeners();
  }

  /// Turns reminders on or off. Returns false if the user turned them on but
  /// Android's permission was refused.
  Future<bool> setReminders(bool on) async {
    final prefs = await SharedPreferences.getInstance();
    var allowed = true;
    if (on && _notifier.supported) {
      allowed = await _notifier.askPermission();
      await prefs.setBool('reminders_asked', true);
    }
    remindersOn = on && allowed;
    await prefs.setBool('reminders_on', remindersOn);
    notifyListeners();
    await _syncReminders();
    return allowed;
  }

  // -------------------------------------------------------------- profiles

  /// Returns false if the name is empty or already used by another profile.
  Future<bool> createProfile(String name) async {
    final clean = name.trim();
    if (clean.isEmpty) return false;
    for (final p in profiles) {
      if (p.name.toLowerCase() == clean.toLowerCase()) return false;
    }
    final id = await _db.insert('profiles', {'name': clean});
    for (final c in presetCategories) {
      await _db.insert(
          'categories', {'profile_id': id, 'name': c, 'is_preset': 1});
    }
    await _loadProfiles(select: id);
    notifyListeners();
    return true;
  }

  Future<void> switchProfile(int id) async {
    await _loadProfiles(select: id);
    notifyListeners();
  }

  Future<void> deleteProfile(int id) async {
    for (final table in ['expenses', 'subscriptions', 'categories', 'budgets']) {
      await _db.delete(table, where: 'profile_id = ?', whereArgs: [id]);
    }
    await _db.delete('profiles', where: 'id = ?', whereArgs: [id]);
    await _loadProfiles();
    notifyListeners();
    await _syncReminders();
  }

  // ------------------------------------------------------------ categories

  ExpenseCategory? categoryById(int id) {
    for (final c in categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  ExpenseCategory get generalCategory => categories.firstWhere(
      (c) => c.isPreset && c.name == 'General',
      orElse: () => categories.first);

  ExpenseCategory get subscriptionsCategory => categories.firstWhere(
      (c) => c.isPreset && c.name == 'Subscriptions',
      orElse: () => categories.first);

  /// Adds a category and returns its id (or the id of an existing one with
  /// the same name).
  Future<int?> addCategory(String name) async {
    final p = current;
    final clean = name.trim();
    if (p == null || clean.isEmpty) return null;
    for (final c in categories) {
      if (c.name.toLowerCase() == clean.toLowerCase()) return c.id;
    }
    final id = await _db.insert(
        'categories', {'profile_id': p.id, 'name': clean, 'is_preset': 0});
    await _refresh();
    return id;
  }

  /// Returns false if the new name is empty or already used.
  Future<bool> renameCategory(ExpenseCategory category, String name) async {
    final clean = name.trim();
    if (category.isPreset || clean.isEmpty) return false;
    for (final c in categories) {
      if (c.id != category.id && c.name.toLowerCase() == clean.toLowerCase()) {
        return false;
      }
    }
    await _db.update('categories', {'name': clean},
        where: 'id = ?', whereArgs: [category.id]);
    await _refresh();
    return true;
  }

  /// Deleting a custom category moves its expenses to General.
  Future<void> deleteCategory(ExpenseCategory category) async {
    if (category.isPreset) return;
    await _db.update('expenses', {'category_id': generalCategory.id},
        where: 'category_id = ?', whereArgs: [category.id]);
    await _db.delete('categories', where: 'id = ?', whereArgs: [category.id]);
    await _refresh();
  }

  // -------------------------------------------------------------- expenses

  double _rateFor(String currency) => currency == 'USD' ? usdRate : 1.0;

  Future<void> addExpense({
    required int categoryId,
    required String name,
    required String description,
    required int amountCents,
    required String currency,
    required DateTime date,
  }) async {
    final p = current;
    if (p == null) return;
    final rate = _rateFor(currency);
    final expense = Expense(
      profileId: p.id,
      categoryId: categoryId,
      name: name.trim(),
      description: description.trim(),
      amountCents: amountCents,
      currency: currency,
      rate: rate,
      phpCents: (amountCents * rate).round(),
      date: date,
    );
    await _db.insert('expenses', expense.toMap());
    await _refresh();
  }

  /// Editing keeps the rate the expense was logged with, unless the currency
  /// itself was changed.
  Future<void> updateExpense(
    Expense old, {
    required int categoryId,
    required String name,
    required String description,
    required int amountCents,
    required String currency,
    required DateTime date,
  }) async {
    final rate = old.currency == currency ? old.rate : _rateFor(currency);
    final updated = Expense(
      id: old.id,
      profileId: old.profileId,
      categoryId: categoryId,
      name: name.trim(),
      description: description.trim(),
      amountCents: amountCents,
      currency: currency,
      rate: rate,
      phpCents: (amountCents * rate).round(),
      date: date,
      subscriptionId: old.subscriptionId,
    );
    await _db.update('expenses', updated.toMap(),
        where: 'id = ?', whereArgs: [old.id]);
    await _refresh();
  }

  Future<void> trashExpense(int id) async {
    await _db.update(
        'expenses', {'deleted_at': DateTime.now().toIso8601String()},
        where: 'id = ?', whereArgs: [id]);
    await _refresh();
  }

  Future<void> restoreExpense(int id) async {
    await _db.update('expenses', {'deleted_at': null},
        where: 'id = ?', whereArgs: [id]);
    await _refresh();
  }

  // --------------------------------------------------------- subscriptions

  Future<void> addSubscription({
    required String name,
    required String description,
    required int amountCents,
    required String currency,
    required String frequency,
    required DateTime nextDue,
  }) async {
    final p = current;
    if (p == null) return;
    final sub = Subscription(
      profileId: p.id,
      name: name.trim(),
      description: description.trim(),
      amountCents: amountCents,
      currency: currency,
      frequency: frequency,
      nextDue: dateOnly(nextDue),
    );
    await _db.insert('subscriptions', sub.toMap());
    await _refresh();
  }

  Future<void> updateSubscription(
    Subscription old, {
    required String name,
    required String description,
    required int amountCents,
    required String currency,
    required String frequency,
    required DateTime nextDue,
  }) async {
    await _db.update(
      'subscriptions',
      {
        'name': name.trim(),
        'description': description.trim(),
        'amount_cents': amountCents,
        'currency': currency,
        'frequency': frequency,
        'next_due': dateOnly(nextDue).toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [old.id],
    );
    await _refresh();
  }

  Future<void> togglePause(Subscription s) async {
    await _db.update('subscriptions', {'paused': s.paused ? 0 : 1},
        where: 'id = ?', whereArgs: [s.id]);
    await _refresh();
  }

  Future<void> trashSubscription(int id) async {
    await _db.update(
        'subscriptions', {'deleted_at': DateTime.now().toIso8601String()},
        where: 'id = ?', whereArgs: [id]);
    await _refresh();
  }

  Future<void> restoreSubscription(int id) async {
    await _db.update('subscriptions', {'deleted_at': null},
        where: 'id = ?', whereArgs: [id]);
    await _refresh();
  }

  Future<void> _advanceDueDate(Subscription s) async {
    final next = nextDueAfter(s.nextDue, s.frequency);
    await _db.update('subscriptions', {'next_due': next.toIso8601String()},
        where: 'id = ?', whereArgs: [s.id]);
  }

  /// The user confirms the payment: an expense is created and the due date
  /// moves forward by one period.
  Future<void> markPaid(Subscription s) async {
    final p = current;
    if (p == null) return;
    final rate = _rateFor(s.currency);
    final expense = Expense(
      profileId: p.id,
      categoryId: subscriptionsCategory.id,
      name: s.name,
      description: s.description,
      amountCents: s.amountCents,
      currency: s.currency,
      rate: rate,
      phpCents: (s.amountCents * rate).round(),
      date: DateTime.now(),
      subscriptionId: s.id,
    );
    await _db.insert('expenses', expense.toMap());
    await _advanceDueDate(s);
    await _refresh();
  }

  /// The user did not pay this time: nothing is logged, the date just moves on.
  Future<void> skipSubscription(Subscription s) async {
    await _advanceDueDate(s);
    await _refresh();
  }

  // ---------------------------------------------------------------- budget

  /// Budget amounts by period, in cents. Used to fill in the dialog.
  Map<String, int> get budgetAmounts =>
      {for (final b in budgets) b.period: b.amountCents};

  /// Saves all three budgets at once. A null amount means "no budget" for
  /// that period and removes it.
  Future<void> saveBudgets(Map<String, int?> amounts) async {
    final p = current;
    if (p == null) return;
    for (final entry in amounts.entries) {
      final cents = entry.value;
      if (cents == null) {
        await _db.delete('budgets',
            where: 'profile_id = ? AND period = ?',
            whereArgs: [p.id, entry.key]);
      } else {
        await _db.insert(
          'budgets',
          {'profile_id': p.id, 'period': entry.key, 'amount_cents': cents},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    }
    await _refresh();
  }

  // ----------------------------------------------------------- exchange rate

  /// When the app comes back from the background, refresh the rate if the
  /// saved one is more than 3 hours old (phones rarely restart apps).
  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    if (lifecycle != AppLifecycleState.resumed) return;
    final last = rateUpdated;
    if (last == null || DateTime.now().difference(last).inHours >= 3) {
      refreshRate();
    }
  }

  /// Returns true if a fresh rate was fetched.
  Future<bool> refreshRate() async {
    final rate = await _rates.fetchAndSave();
    if (rate == null) return false;
    usdRate = rate;
    rateUpdated = await _rates.savedUpdated();
    notifyListeners();
    return true;
  }

  // ------------------------------------------------------- dashboard numbers

  int sumPhp(Iterable<Expense> list) =>
      list.fold<int>(0, (sum, e) => sum + e.phpCents);

  List<Expense> expensesBetween(DateTime start, DateTime end) => expenses
      .where((e) => !e.date.isBefore(start) && e.date.isBefore(end))
      .toList();

  DateTime get _monthStart {
    final now = DateTime.now();
    return DateTime(now.year, now.month, 1);
  }

  DateTime get _nextMonthStart {
    final now = DateTime.now();
    return DateTime(now.year, now.month + 1, 1);
  }

  DateTime get _lastMonthStart {
    final now = DateTime.now();
    return DateTime(now.year, now.month - 1, 1);
  }

  int get thisMonthTotal =>
      sumPhp(expensesBetween(_monthStart, _nextMonthStart));

  int get lastMonthTotal => sumPhp(expensesBetween(_lastMonthStart, _monthStart));

  /// This month's spending per category, biggest first.
  List<MapEntry<ExpenseCategory, int>> get categorySpendingThisMonth {
    final totals = <int, int>{};
    for (final e in expensesBetween(_monthStart, _nextMonthStart)) {
      totals[e.categoryId] = (totals[e.categoryId] ?? 0) + e.phpCents;
    }
    final result = <MapEntry<ExpenseCategory, int>>[];
    totals.forEach((id, cents) {
      final c = categoryById(id);
      if (c != null && cents > 0) result.add(MapEntry(c, cents));
    });
    result.sort((a, b) => b.value.compareTo(a.value));
    return result;
  }

  Expense? get biggestThisMonth {
    Expense? best;
    for (final e in expensesBetween(_monthStart, _nextMonthStart)) {
      if (best == null || e.phpCents > best.phpCents) best = e;
    }
    return best;
  }

  /// Start and end of the budget's current day, week (Monday start) or month.
  List<DateTime> _budgetRange(String period) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    switch (period) {
      case 'daily':
        return [today, DateTime(today.year, today.month, today.day + 1)];
      case 'weekly':
        final start =
            DateTime(today.year, today.month, today.day - (today.weekday - 1));
        return [start, DateTime(start.year, start.month, start.day + 7)];
      default:
        return [
          DateTime(now.year, now.month, 1),
          DateTime(now.year, now.month + 1, 1),
        ];
    }
  }

  /// How much was spent in the current day, week or month, in PHP cents.
  int spentFor(String period) {
    final range = _budgetRange(period);
    return sumPhp(expensesBetween(range[0], range[1]));
  }

  List<Subscription> get activeSubscriptions =>
      subscriptions.where((s) => !s.paused).toList();

  /// Total cost of active subscriptions per month, in PHP cents.
  int get monthlySubscriptionCents {
    var total = 0.0;
    for (final s in activeSubscriptions) {
      final php = s.amountCents * _rateFor(s.currency);
      total += s.frequency == 'weekly' ? php * 52 / 12 : php;
    }
    return total.round();
  }

  Subscription? get nextDueSubscription {
    final active = activeSubscriptions;
    return active.isEmpty ? null : active.first; // already sorted by due date
  }

  int get dueCount =>
      activeSubscriptions.where((s) => daysUntil(s.nextDue) <= 0).length;
}
