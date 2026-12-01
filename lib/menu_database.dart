import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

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

  String get formattedPrice {
    final dollars = priceCents ~/ 100;
    final cents = (priceCents % 100).toString().padLeft(2, '0');
    return '\$$dollars.$cents';
  }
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

  // Create and seed the menu when SQLite creates the database file.
  static Future<Database> _openDatabase() async {
    final directory = await getDatabasesPath();

    return openDatabase(
      path.join(directory, 'hungry_bunny.db'),
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE menu_items (
            id INTEGER PRIMARY KEY,
            name TEXT NOT NULL,
            category TEXT NOT NULL,
            price_cents INTEGER NOT NULL CHECK (price_cents > 0)
          )
        ''');

        final batch = db.batch();
        for (final (name, category, priceCents) in _starterMenu) {
          batch.insert('menu_items', {
            'name': name,
            'category': category,
            'price_cents': priceCents,
          });
        }
        await batch.commit(noResult: true);
      },
    );
  }

  // Read the saved menu in the order the items were added.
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
}
