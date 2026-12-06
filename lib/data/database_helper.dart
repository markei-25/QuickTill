import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite/sqflite.dart';

import '../models/models.dart';

class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();
  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
    final directory = await getApplicationDocumentsDirectory();
    final path = join(directory.path, 'QuickTill', 'quicktill.db');
    await Directory(dirname(path)).create(recursive: true);
    _database = await openDatabase(path, version: 1, onCreate: _create, onOpen: (db) async {
      await db.execute('PRAGMA foreign_keys = ON');
    });
    await _database!.execute('PRAGMA foreign_keys = ON');
    await _seedIfEmpty(_database!);
    return _database!;
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }

  Future<String> databasePath() async {
    final directory = await getApplicationDocumentsDirectory();
    return join(directory.path, 'QuickTill', 'quicktill.db');
  }

  Future<void> _create(Database db, int version) async {
    await db.execute('PRAGMA foreign_keys = ON');
    await db.execute('''
      CREATE TABLE stall_settings (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        stall_name TEXT NOT NULL DEFAULT 'NEU Central Stall',
        currency_symbol TEXT NOT NULL DEFAULT '₱',
        gcash_account_name TEXT DEFAULT '',
        gcash_number TEXT DEFAULT '',
        receipt_footer TEXT DEFAULT 'Thank you for your order!'
      )
    ''');
    await db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NOT NULL,
        role TEXT NOT NULL CHECK (role IN ('ADMIN', 'EMPLOYEE')),
        pin_hash TEXT NOT NULL,
        is_active INTEGER NOT NULL DEFAULT 1
      )
    '''.replaceAll('NOT NOT', 'NOT'));
    await db.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        sort_order INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE menu_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        price REAL NOT NULL,
        color_hex TEXT NOT NULL DEFAULT '#F59E0B',
        is_available INTEGER NOT NULL DEFAULT 1,
        FOREIGN KEY (category_id) REFERENCES categories(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE ingredients (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        unit TEXT NOT NULL,
        current_stock REAL NOT NULL DEFAULT 0,
        low_stock_threshold REAL NOT NULL DEFAULT 5
      )
    ''');
    await db.execute('''
      CREATE TABLE item_ingredients (
        menu_item_id INTEGER NOT NULL,
        ingredient_id INTEGER NOT NOT NULL,
        quantity_required REAL NOT NULL,
        PRIMARY KEY (menu_item_id, ingredient_id),
        FOREIGN KEY (menu_item_id) REFERENCES menu_items(id) ON DELETE CASCADE,
        FOREIGN KEY (ingredient_id) REFERENCES ingredients(id) ON DELETE CASCADE
      )
    '''.replaceAll('NOT NOT', 'NOT'));
    await db.execute('''
      CREATE TABLE orders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        receipt_no TEXT NOT NULL UNIQUE,
        queue_number INTEGER NOT NULL,
        user_id INTEGER NOT NULL,
        subtotal REAL NOT NULL,
        discount_amount REAL NOT NULL DEFAULT 0,
        total_amount REAL NOT NULL,
        payment_method TEXT NOT NULL CHECK (payment_method IN ('CASH', 'GCASH')),
        amount_tendered REAL NOT NULL,
        change_due REAL NOT NULL DEFAULT 0,
        gcash_reference TEXT,
        status TEXT NOT NULL DEFAULT 'COMPLETED' CHECK (status IN ('COMPLETED', 'VOIDED')),
        created_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime')),
        FOREIGN KEY (user_id) REFERENCES users(id)
      )
    ''');
    await db.execute('''
      CREATE TABLE order_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        order_id INTEGER NOT NULL,
        menu_item_id INTEGER NOT NULL,
        item_name_snapshot TEXT NOT NULL,
        unit_price_snapshot REAL NOT NULL,
        quantity INTEGER NOT NULL,
        note TEXT DEFAULT '',
        FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE CASCADE,
        FOREIGN KEY (menu_item_id) REFERENCES menu_items(id)
      )
    ''');
  }

  String pinHash(String pin) =>
      sha256.convert(pin.codeUnits).toString();

  Future<void> _seedIfEmpty(Database db) async {
    final settings = Sqflite.firstIntValue(await db.query('stall_settings', where: 'id = 1'));
    if (settings == null) {
      await db.insert('stall_settings', const StallSettings().toMap());
    }
    final userCount = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM users')) ?? 0;
    if (userCount == 0) {
      await db.insert('users', {'name': 'Cashier 1', 'role': 'EMPLOYEE', 'pin_hash': pinHash('1111'), 'is_active': 1});
      await db.insert('users', {'name': 'Stall Admin', 'role': 'ADMIN', 'pin_hash': pinHash('1234'), 'is_active': 1});
    }
    final categoryCount = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM categories')) ?? 0;
    if (categoryCount == 0) {
      final rice = await db.insert('categories', {'name': 'Rice Meals', 'sort_order': 1});
      final snacks = await db.insert('categories', {'name': 'Snacks', 'sort_order': 2});
      final drinks = await db.insert('categories', {'name': 'Drinks', 'sort_order': 3});
      final riceIngredient = await db.insert('ingredients', {'name': 'Steamed Rice', 'unit': 'cups', 'current_stock': 100, 'low_stock_threshold': 15});
      final patty = await db.insert('ingredients', {'name': 'Beef Patty', 'unit': 'pcs', 'current_stock': 60, 'low_stock_threshold': 10});
      final bun = await db.insert('ingredients', {'name': 'Burger Bun', 'unit': 'pcs', 'current_stock': 40, 'low_stock_threshold': 10});
      final cup = await db.insert('ingredients', {'name': '16oz Cup', 'unit': 'pcs', 'current_stock': 80, 'low_stock_threshold': 20});

      final burgerSteak = await db.insert('menu_items', {'category_id': rice, 'name': 'Burger Steak w/ Rice', 'price': 75.0, 'color_hex': '#D97706', 'is_available': 1});
      await db.insert('item_ingredients', {'menu_item_id': burgerSteak, 'ingredient_id': riceIngredient, 'quantity_required': 1.0});
      await db.insert('item_ingredients', {'menu_item_id': burgerSteak, 'ingredient_id': patty, 'quantity_required': 1.0});

      final burger = await db.insert('menu_items', {'category_id': snacks, 'name': 'Classic Beef Burger', 'price': 55.0, 'color_hex': '#B45309', 'is_available': 1});
      await db.insert('item_ingredients', {'menu_item_id': burger, 'ingredient_id': patty, 'quantity_required': 1.0});
      await db.insert('item_ingredients', {'menu_item_id': burger, 'ingredient_id': bun, 'quantity_required': 1.0});

      final tea = await db.insert('menu_items', {'category_id': drinks, 'name': 'Iced Tea', 'price': 35.0, 'color_hex': '#007DFE', 'is_available': 1});
      await db.insert('item_ingredients', {'menu_item_id': tea, 'ingredient_id': cup, 'quantity_required': 1.0});
    }
  }

  Future<List<User>> getUsers({bool activeOnly = true}) async {
    final db = await database;
    final rows = await db.query('users',
        where: activeOnly ? 'is_active = 1' : null,
        orderBy: 'role DESC, name ASC');
    return rows.map(User.fromMap).toList();
  }

  Future<User?> authenticate(String pin) async {
    final db = await database;
    final hash = pinHash(pin);
    final rows = await db.query('users',
        where: 'pin_hash = ? AND is_active = 1', whereArgs: [hash], limit: 1);
    return rows.isEmpty ? null : User.fromMap(rows.first);
  }

  Future<bool> verifyAdminPin(String pin) async {
    final db = await database;
    final rows = await db.query('users',
        where: 'role = ? AND pin_hash = ? AND is_active = 1',
        whereArgs: ['ADMIN', pinHash(pin)],
        limit: 1);
    return rows.isNotEmpty;
  }

  Future<StallSettings> getSettings() async {
    final db = await database;
    final rows = await db.query('stall_settings', where: 'id = 1');
    if (rows.isEmpty) return const StallSettings();
    return StallSettings.fromMap(rows.first);
  }

  Future<void> saveSettings(StallSettings settings) async {
    final db = await database;
    await db.update('stall_settings', settings.toMap(), where: 'id = 1');
  }

  Future<List<Category>> getCategories() async {
    final db = await database;
    final rows = await db.query('categories', orderBy: 'sort_order ASC, name ASC');
    return rows.map(Category.fromMap).toList();
  }

  Future<List<MenuItem>> getMenuItems() async {
    final db = await database;
    final rows = await db.query('menu_items', orderBy: 'category_id ASC, name ASC');
    return rows.map(MenuItem.fromMap).toList();
  }

  Future<List<Ingredient>> getIngredients() async {
    final db = await database;
    final rows = await db.query('ingredients', orderBy: 'name ASC');
    return rows.map(Ingredient.fromMap).toList();
  }

  Future<int> maxServable(MenuItem item) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT MIN(CASE WHEN ii.quantity_required <= 0 THEN 0
                      ELSE FLOOR(i.current_stock / ii.quantity_required) END) AS portions
      FROM item_ingredients ii
      JOIN ingredients i ON i.id = ii.ingredient_id
      WHERE ii.menu_item_id = ?
    ''', [item.id]);
    if (rows.isEmpty || rows.first['portions'] == null) return 999999;
    return (rows.first['portions'] as num).toInt();
  }

  Future<bool> hasLowStock() async {
    final db = await database;
    final row = await db.rawQuery(
        'SELECT COUNT(*) AS count FROM ingredients WHERE current_stock <= low_stock_threshold');
    return ((row.first['count'] as int?) ?? 0) > 0;
  }

  Future<Order> checkout({
    required User cashier,
    required List<CartItem> cart,
    required double subtotal,
    required double discountAmount,
    required double totalAmount,
    required String paymentMethod,
    required double amountTendered,
    required String? gcashReference,
  }) async {
    final db = await database;
    return db.transaction<Order>((txn) async {
      final queueRow = await txn.rawQuery(
          "SELECT COALESCE(MAX(queue_number), 0) + 1 AS next_queue FROM orders WHERE substr(created_at, 1, 10) = substr(datetime('now', 'localtime'), 1, 10)");
      final queue = (queueRow.first['next_queue'] as num).toInt();
      final date = DateTime.now().toIso8601String().substring(0, 10).replaceAll('-', '');
      final receiptNo = 'ORD-$date-${queue.toString().padLeft(3, '0')}';
      final changeDue = paymentMethod == 'CASH' ? amountTendered - totalAmount : 0.0;

      final orderId = await txn.insert('orders', {
        'receipt_no': receiptNo,
        'queue_number': queue,
        'user_id': cashier.id,
        'subtotal': subtotal,
        'discount_amount': discountAmount,
        'total_amount': totalAmount,
        'payment_method': paymentMethod,
        'amount_tendered': amountTendered,
        'change_due': changeDue,
        'gcash_reference': gcashReference,
        'status': 'COMPLETED',
      });

      for (final cartItem in cart) {
        await txn.insert('order_items', {
          'order_id': orderId,
          'menu_item_id': cartItem.menuItem.id,
          'item_name_snapshot': cartItem.menuItem.name,
          'unit_price_snapshot': cartItem.menuItem.price,
          'quantity': cartItem.quantity,
          'note': cartItem.note,
        });
        await txn.rawUpdate('''
          UPDATE ingredients
          SET current_stock = MAX(0, current_stock -
            COALESCE((SELECT quantity_required * ? FROM item_ingredients
                      WHERE menu_item_id = ? AND ingredient_id = ingredients.id), 0))
          WHERE id IN (SELECT ingredient_id FROM item_ingredients WHERE menu_item_id = ?)
        ''', [cartItem.quantity, cartItem.menuItem.id, cartItem.menuItem.id]);
      }
      final row = await txn.rawQuery('''
        SELECT o.*, u.name AS cashier_name
        FROM orders o JOIN users u ON u.id = o.user_id
        WHERE o.id = ?
      ''', [orderId]);
      return Order.fromMap(row.first);
    });
  }

  Future<List<OrderItem>> getOrderItems(int orderId) async {
    final db = await database;
    final rows = await db.query('order_items',
        where: 'order_id = ?', whereArgs: [orderId], orderBy: 'id ASC');
    return rows.map(OrderItem.fromMap).toList();
  }

  Future<List<Order>> getOrders({String? query, String? date}) async {
    final db = await database;
    final where = <String>[];
    final args = <Object?>[];
    if (query != null && query.trim().isNotEmpty) {
      where.add('(o.receipt_no LIKE ? OR u.name LIKE ?)');
      args.addAll(['%${query.trim()}%', '%${query.trim()}%']);
    }
    if (date != null) {
      where.add("substr(o.created_at, 1, 10) = ?");
      args.add(date);
    }
    final rows = await db.rawQuery('''
      SELECT o.*, u.name AS cashier_name
      FROM orders o JOIN users u ON u.id = o.user_id
      ${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'}
      ORDER BY o.created_at DESC, o.id DESC
    ''', args);
    return rows.map(Order.fromMap).toList();
  }

  Future<void> voidOrder(int orderId) async {
    final db = await database;
    await db.transaction((txn) async {
      final existing = await txn.query('orders',
          where: 'id = ? AND status = ?', whereArgs: [orderId, 'COMPLETED']);
      if (existing.isEmpty) throw Exception('Order is already voided.');
      final items = await txn.query('order_items',
          where: 'order_id = ?', whereArgs: [orderId]);
      for (final item in items) {
        await txn.rawUpdate('''
          UPDATE ingredients
          SET current_stock = current_stock +
            COALESCE((SELECT quantity_required * ? FROM item_ingredients
                      WHERE menu_item_id = ? AND ingredient_id = ingredients.id), 0)
          WHERE id IN (SELECT ingredient_id FROM item_ingredients WHERE menu_item_id = ?)
        ''', [item['quantity'], item['menu_item_id'], item['menu_item_id']]);
      }
      await txn.update('orders', {'status': 'VOIDED'},
          where: 'id = ?', whereArgs: [orderId]);
    });
  }

  Future<Map<String, dynamic>> zReading([String? date]) async {
    final db = await database;
    final day = date ?? DateTime.now().toIso8601String().substring(0, 10);
    final row = (await db.rawQuery('''
      SELECT
        COALESCE(SUM(CASE WHEN status = 'COMPLETED' THEN total_amount ELSE 0 END), 0) AS gross,
        COALESCE(SUM(CASE WHEN status = 'COMPLETED' THEN discount_amount ELSE 0 END), 0) AS discounts,
        COALESCE(SUM(CASE WHEN status = 'COMPLETED' THEN total_amount ELSE 0 END), 0) AS net,
        COALESCE(SUM(CASE WHEN status = 'COMPLETED' AND payment_method = 'CASH' THEN total_amount ELSE 0 END), 0) AS cash,
        COALESCE(SUM(CASE WHEN status = 'COMPLETED' AND payment_method = 'GCASH' THEN total_amount ELSE 0 END), 0) AS gcash,
        COALESCE(SUM(CASE WHEN status = 'VOIDED' THEN 1 ELSE 0 END), 0) AS void_count
      FROM orders WHERE substr(created_at, 1, 10) = ?
    ''', [day])).first;
    final topItems = await db.rawQuery('''
      SELECT oi.item_name_snapshot AS name, SUM(oi.quantity) AS quantity,
             SUM(oi.quantity * oi.unit_price_snapshot) AS revenue
      FROM order_items oi JOIN orders o ON o.id = oi.order_id
      WHERE o.status = 'COMPLETED' AND substr(o.created_at, 1, 10) = ?
      GROUP BY oi.item_name_snapshot ORDER BY revenue DESC LIMIT 5
    ''', [day]);
    final peakHours = await db.rawQuery('''
      SELECT substr(created_at, 12, 2) AS hour, COUNT(*) AS orders
      FROM orders WHERE status = 'COMPLETED' AND substr(created_at, 1, 10) = ?
      GROUP BY hour ORDER BY orders DESC LIMIT 5
    ''', [day]);
    return {'totals': row, 'top_items': topItems, 'peak_hours': peakHours};
  }

  Future<void> setCategory(Category category) async {
    final db = await database;
    if (category.id == 0) {
      await db.insert('categories', {'name': category.name, 'sort_order': category.sortOrder});
    } else {
      await db.update('categories', {'name': category.name, 'sort_order': category.sortOrder},
          where: 'id = ?', whereArgs: [category.id]);
    }
  }

  Future<void> deleteCategory(int id) async {
    final db = await database;
    await db.delete('categories', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> setMenuItem(MenuItem item) async {
    final db = await database;
    if (item.id == 0) {
      await db.insert('menu_items', item.toMap()..remove('id'));
    } else {
      await db.update('menu_items', item.toMap(), where: 'id = ?', whereArgs: [item.id]);
    }
  }

  Future<void> deleteMenuItem(int id) async {
    final db = await database;
    await db.delete('menu_items', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> setIngredient(Ingredient ingredient) async {
    final db = await database;
    if (ingredient.id == 0) {
      await db.insert('ingredients', ingredient.toMap()..remove('id'));
    } else {
      await db.update('ingredients', ingredient.toMap(),
          where: 'id = ?', whereArgs: [ingredient.id]);
    }
  }

  Future<void> adjustStock(int id, double stock) async {
    final db = await database;
    await db.update('ingredients', {'current_stock': stock},
        where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteUser(int id) async {
    final db = await database;
    final user = await db.query('users', where: 'id = ?', whereArgs: [id]);
    if (user.isEmpty) return;
    if (user.first['role'] == 'ADMIN') {
      final count = Sqflite.firstIntValue(await db.rawQuery(
          "SELECT COUNT(*) FROM users WHERE role = 'ADMIN' AND is_active = 1"));
      if (count != null && count <= 1) throw Exception('The last active Administrator cannot be removed.');
    }
    await db.update('users', {'is_active': 0}, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> setUser({int? id, required String name, required String role, required String pin}) async {
    final db = await database;
    final values = {'name': name, 'role': role, 'pin_hash': pinHash(pin), 'is_active': 1};
    if (id == null) {
      await db.insert('users', values);
    } else {
      await db.update('users', values, where: 'id = ?', whereArgs: [id]);
    }
  }
}
