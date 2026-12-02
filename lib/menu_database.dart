import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

String formatMoney(int amountCents) {
  final dollars = amountCents ~/ 100;
  final cents = (amountCents % 100).toString().padLeft(2, '0');
  return '\$$dollars.$cents';
}

// Parse a dollar amount into cents without floating-point rounding.
int? parseMoneyCents(String value) {
  final match = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$').firstMatch(value.trim());
  if (match == null) return null;

  final cents = (match.group(2) ?? '').padRight(2, '0');
  return int.tryParse('${match.group(1)}$cents');
}

class MenuItem {
  const MenuItem({
    required this.id,
    required this.name,
    required this.category,
    required this.priceCents,
  });

  final int id;
  final String name;
  final String category;
  final int priceCents;

  String get formattedPrice => formatMoney(priceCents);
}

// A saved dish keeps the name and price captured when it joined the plan.
class SavedDish {
  const SavedDish({required this.name, required this.priceCents});

  final String name;
  final int priceCents;
}

class SavedPlan {
  const SavedPlan({
    required this.id,
    required this.date,
    required this.budgetCents,
    required this.dishes,
  });

  final int id;
  final DateTime date;
  final int budgetCents;
  final List<SavedDish> dishes;

  int get totalCents =>
      dishes.fold<int>(0, (sum, dish) => sum + dish.priceCents);
}

class MenuDatabase {
  static final Future<Database> _database = _openDatabase();

  static const _starterMenu = [
    ('Steamed Chicken Momos', 'Small Plates', 950),
    ('Pan-Fried Pork Dumplings', 'Small Plates', 995),
    ('Fried Calamari', 'Small Plates', 1295),
    ('Vegetable Spring Rolls', 'Small Plates', 650),
    ('Miso Ramen', 'Mains', 1550),
    ('Egg Fried Rice', 'Mains', 1195),
    ('Tandoori Chicken', 'Mains', 1695),
    ('Salmon Avocado Sushi Roll', 'Mains', 1250),
    ('Vegetable Chow Mein', 'Mains', 1295),
    ('Fish & Chips', 'Mains', 1650),
    ('Panta Bhaat', 'Mains', 895),
    ('Ilish Fry', 'Mains', 1595),
    ('Vanilla Panna Cotta', 'Desserts', 650),
    ('Chocolate Éclair', 'Desserts', 595),
    ('Assorted Macarons', 'Desserts', 750),
    ('Chocolate Fudge', 'Desserts', 550),
    ('Thai Mango Fruit Salad', 'Desserts', 795),
    ('Falooda Custard', 'Desserts', 750),
    ('Brown Sugar Boba Milk Tea', 'Drinks', 650),
    ('Peach Iced Tea', 'Drinks', 450),
  ];

  // Use the same calendar date format for saving, editing, and searching.
  static String _dateKey(DateTime date) =>
      date.toIso8601String().split('T').first;

  // Seed the menu on first launch and add plan tables to version 1 installs.
  static Future<Database> _openDatabase() async {
    final directory = await getDatabasesPath();

    return openDatabase(
      path.join(directory, 'hungry_bunny.db'),
      version: 2,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE menu_items (
            id INTEGER PRIMARY KEY,
            name TEXT NOT NULL,
            category TEXT NOT NULL,
            price_cents INTEGER NOT NULL CHECK (price_cents > 0)
          )
        ''');

        final seedBatch = db.batch();
        for (final (name, category, priceCents) in _starterMenu) {
          seedBatch.insert('menu_items', {
            'name': name,
            'category': category,
            'price_cents': priceCents,
          });
        }

        await seedBatch.commit(noResult: true);
        await _createPlanTables(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createPlanTables(db);
        }
      },
    );
  }

  // Each calendar date can have one plan with one or more saved dishes.
  static Future<void> _createPlanTables(Database db) async {
    await db.execute('''
      CREATE TABLE order_plans (
        id INTEGER PRIMARY KEY,
        plan_date TEXT NOT NULL UNIQUE,
        budget_cents INTEGER NOT NULL CHECK (budget_cents > 0)
      )
    ''');

    await db.execute('''
      CREATE TABLE order_plan_items (
        id INTEGER PRIMARY KEY,
        plan_id INTEGER NOT NULL REFERENCES order_plans(id) ON DELETE CASCADE,
        item_name TEXT NOT NULL,
        price_cents INTEGER NOT NULL CHECK (price_cents > 0)
      )
    ''');
  }

  // Load menu items in the order they were added.
  static Future<List<MenuItem>> readMenu() async {
    final db = await _database;
    final rows = await db.query('menu_items', orderBy: 'id ASC');

    return rows.map((row) {
      return MenuItem(
        id: row['id'] as int,
        name: row['name'] as String,
        category: row['category'] as String,
        priceCents: row['price_cents'] as int,
      );
    }).toList();
  }

  static Map<String, Object> _menuValues({
    required String name,
    required String category,
    required int priceCents,
  }) {
    final cleanName = name.trim();
    final cleanCategory = category.trim();
    if (cleanName.isEmpty || cleanCategory.isEmpty || priceCents <= 0) {
      throw ArgumentError('A dish needs a name, category, and positive price.');
    }

    return {
      'name': cleanName,
      'category': cleanCategory,
      'price_cents': priceCents,
    };
  }

  static Future<void> addMenuItem({
    required String name,
    required String category,
    required int priceCents,
  }) async {
    final db = await _database;
    await db.insert(
      'menu_items',
      _menuValues(name: name, category: category, priceCents: priceCents),
    );
  }

  static Future<void> updateMenuItem({
    required int id,
    required String name,
    required String category,
    required int priceCents,
  }) async {
    final db = await _database;
    final updated = await db.update(
      'menu_items',
      _menuValues(name: name, category: category, priceCents: priceCents),
      where: 'id = ?',
      whereArgs: [id],
    );
    if (updated != 1) throw StateError('This dish is no longer on the menu.');
  }

  // Saved plans keep their copies of deleted dishes.
  static Future<void> deleteMenuItem(int id) async {
    final db = await _database;
    final deleted = await db.delete(
      'menu_items',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (deleted != 1) throw StateError('This dish is no longer on the menu.');
  }

  // New plans start with the names and prices of the selected menu items.
  static Future<bool> savePlan({
    required DateTime date,
    required int budgetCents,
    required List<MenuItem> items,
  }) {
    return _writePlan(
      date: date,
      budgetCents: budgetCents,
      dishes: [
        for (final item in items)
          SavedDish(name: item.name, priceCents: item.priceCents),
      ],
    );
  }

  // An edit can keep dishes that have since been removed from the live menu.
  static Future<bool> updatePlan({
    required int planId,
    required DateTime date,
    required int budgetCents,
    required List<SavedDish> dishes,
  }) {
    return _writePlan(
      planId: planId,
      date: date,
      budgetCents: budgetCents,
      dishes: dishes,
    );
  }

  // Save the plan and its dishes together. A taken date leaves the plan intact.
  static Future<bool> _writePlan({
    int? planId,
    required DateTime date,
    required int budgetCents,
    required List<SavedDish> dishes,
  }) async {
    final dishesToSave = List<SavedDish>.of(dishes);
    if (budgetCents <= 0 || dishesToSave.isEmpty) {
      throw ArgumentError('A plan needs a budget and at least one dish.');
    }

    var remaining = budgetCents;
    for (final dish in dishesToSave) {
      if (dish.priceCents <= 0 || dish.priceCents > remaining) {
        throw ArgumentError('The selected dishes must fit the budget.');
      }
      remaining -= dish.priceCents;
    }

    final db = await _database;
    final dateKey = _dateKey(date);

    return db.transaction((txn) async {
      final existing = await txn.query(
        'order_plans',
        columns: ['id'],
        where: 'plan_date = ?',
        whereArgs: [dateKey],
        limit: 1,
      );

      // Allow an existing plan to keep its own date.
      if (existing.isNotEmpty && existing.first['id'] != planId) {
        return false;
      }

      final values = {'plan_date': dateKey, 'budget_cents': budgetCents};
      final int savedId;

      if (planId == null) {
        savedId = await txn.insert('order_plans', values);
      } else {
        final updated = await txn.update(
          'order_plans',
          values,
          where: 'id = ?',
          whereArgs: [planId],
        );
        if (updated != 1) throw StateError('The plan no longer exists.');

        savedId = planId;
        await txn.delete(
          'order_plan_items',
          where: 'plan_id = ?',
          whereArgs: [savedId],
        );
      }

      // If an insert fails, the transaction restores the old plan and dishes.
      final itemsBatch = txn.batch();
      for (final dish in dishesToSave) {
        itemsBatch.insert('order_plan_items', {
          'plan_id': savedId,
          'item_name': dish.name,
          'price_cents': dish.priceCents,
        });
      }
      await itemsBatch.commit(noResult: true);
      return true;
    });
  }

  // The foreign key removes the plan's dish rows when the plan is deleted.
  static Future<void> deletePlan(int planId) async {
    final db = await _database;
    final deleted = await db.delete(
      'order_plans',
      where: 'id = ?',
      whereArgs: [planId],
    );
    if (deleted != 1) throw StateError('The plan no longer exists.');
  }

  // Read all plans newest first, or return only the plan for the given date.
  static Future<List<SavedPlan>> readPlans({DateTime? date}) async {
    final db = await _database;
    final dateFilter = date == null ? '' : 'WHERE plans.plan_date = ?';
    final rows = await db.rawQuery('''
      SELECT
        plans.id AS plan_id,
        plans.plan_date,
        plans.budget_cents,
        dishes.item_name,
        dishes.price_cents
      FROM order_plans AS plans
      INNER JOIN order_plan_items AS dishes ON dishes.plan_id = plans.id
      $dateFilter
      ORDER BY plans.plan_date DESC, dishes.id ASC
    ''', date == null ? null : [_dateKey(date)]);

    final plansById = <int, SavedPlan>{};

    for (final row in rows) {
      final planId = row['plan_id'] as int;
      final plan = plansById.putIfAbsent(
        planId,
        () => SavedPlan(
          id: planId,
          date: DateTime.parse(row['plan_date'] as String),
          budgetCents: row['budget_cents'] as int,
          dishes: <SavedDish>[],
        ),
      );

      plan.dishes.add(
        SavedDish(
          name: row['item_name'] as String,
          priceCents: row['price_cents'] as int,
        ),
      );
    }

    return plansById.values.toList();
  }
}
