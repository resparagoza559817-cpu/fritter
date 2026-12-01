/// Plain Dart classes for the data. Each one can turn itself into a Map
/// (to save in SQLite) and back (fromMap).

class Profile {
  final int id;
  final String name;

  const Profile({required this.id, required this.name});

  factory Profile.fromMap(Map<String, Object?> m) =>
      Profile(id: m['id'] as int, name: m['name'] as String);
}

class ExpenseCategory {
  final int id;
  final int profileId;
  final String name;
  final bool isPreset;

  const ExpenseCategory({
    required this.id,
    required this.profileId,
    required this.name,
    required this.isPreset,
  });

  factory ExpenseCategory.fromMap(Map<String, Object?> m) => ExpenseCategory(
        id: m['id'] as int,
        profileId: m['profile_id'] as int,
        name: m['name'] as String,
        isPreset: (m['is_preset'] as int) == 1,
      );
}

class Expense {
  final int? id;
  final int profileId;
  final int categoryId;
  final String name;
  final String description;
  final int amountCents; // in the original currency
  final String currency; // 'PHP' or 'USD'
  final double rate; // PHP per 1 unit of currency, when it was logged
  final int phpCents; // amount converted to PHP
  final DateTime date;
  final int? subscriptionId;
  final DateTime? deletedAt;

  const Expense({
    this.id,
    required this.profileId,
    required this.categoryId,
    required this.name,
    required this.description,
    required this.amountCents,
    required this.currency,
    required this.rate,
    required this.phpCents,
    required this.date,
    this.subscriptionId,
    this.deletedAt,
  });

  factory Expense.fromMap(Map<String, Object?> m) => Expense(
        id: m['id'] as int,
        profileId: m['profile_id'] as int,
        categoryId: m['category_id'] as int,
        name: m['name'] as String,
        description: (m['description'] as String?) ?? '',
        amountCents: m['amount_cents'] as int,
        currency: m['currency'] as String,
        rate: (m['rate'] as num).toDouble(),
        phpCents: m['php_cents'] as int,
        date: DateTime.parse(m['date'] as String),
        subscriptionId: m['subscription_id'] as int?,
        deletedAt: m['deleted_at'] == null
            ? null
            : DateTime.parse(m['deleted_at'] as String),
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'profile_id': profileId,
        'category_id': categoryId,
        'name': name,
        'description': description,
        'amount_cents': amountCents,
        'currency': currency,
        'rate': rate,
        'php_cents': phpCents,
        'date': date.toIso8601String(),
        'subscription_id': subscriptionId,
        'deleted_at': deletedAt?.toIso8601String(),
      };
}

class Subscription {
  final int? id;
  final int profileId;
  final String name;
  final String description;
  final int amountCents;
  final String currency;
  final String frequency; // 'weekly' or 'monthly'
  final DateTime nextDue;
  final bool paused;
  final DateTime? deletedAt;

  const Subscription({
    this.id,
    required this.profileId,
    required this.name,
    required this.description,
    required this.amountCents,
    required this.currency,
    required this.frequency,
    required this.nextDue,
    this.paused = false,
    this.deletedAt,
  });

  factory Subscription.fromMap(Map<String, Object?> m) => Subscription(
        id: m['id'] as int,
        profileId: m['profile_id'] as int,
        name: m['name'] as String,
        description: (m['description'] as String?) ?? '',
        amountCents: m['amount_cents'] as int,
        currency: m['currency'] as String,
        frequency: m['frequency'] as String,
        nextDue: DateTime.parse(m['next_due'] as String),
        paused: (m['paused'] as int) == 1,
        deletedAt: m['deleted_at'] == null
            ? null
            : DateTime.parse(m['deleted_at'] as String),
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'profile_id': profileId,
        'name': name,
        'description': description,
        'amount_cents': amountCents,
        'currency': currency,
        'frequency': frequency,
        'next_due': nextDue.toIso8601String(),
        'paused': paused ? 1 : 0,
        'deleted_at': deletedAt?.toIso8601String(),
      };
}

class Budget {
  final int profileId;
  final int amountCents;
  final String period; // 'daily', 'weekly' or 'monthly'

  const Budget({
    required this.profileId,
    required this.amountCents,
    required this.period,
  });

  factory Budget.fromMap(Map<String, Object?> m) => Budget(
        profileId: m['profile_id'] as int,
        amountCents: m['amount_cents'] as int,
        period: m['period'] as String,
      );
}
