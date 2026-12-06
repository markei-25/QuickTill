import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sqflite/sqflite.dart';

import 'database_helper.dart';

class MenuCloner {
  Future<void> exportDatabase() async {
    final sourcePath = await DatabaseHelper.instance.databasePath();
    final source = File(sourcePath);
    if (!await source.exists()) throw const FormatException('Database backup could not be found.');
    final directory = await getApplicationDocumentsDirectory();
    final backup = File('${directory.path}${Platform.pathSeparator}quicktill_backup.db');
    await source.copy(backup.path);
    await SharePlus.instance.share(ShareParams(
      files: [XFile(backup.path)],
      text: 'QuickTill full database backup',
    ));
  }

  Future<void> restoreDatabase() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['db'],
      withData: false,
    );
    if (result == null || result.files.isEmpty || result.files.first.path == null) return;
    await DatabaseHelper.instance.close();
    final targetPath = await DatabaseHelper.instance.databasePath();
    await Directory(File(targetPath).parent.path).create(recursive: true);
    await File(result.files.first.path!).copy(targetPath);
    await DatabaseHelper.instance.database;
  }

  Future<Map<String, dynamic>> buildTemplate() async {
    final db = await DatabaseHelper.instance.database;
    final settingsRows = await db.query('stall_settings', where: 'id = 1');
    final settings = settingsRows.first;
    final categoryRows = await db.query('categories', orderBy: 'sort_order ASC');
    final ingredientRows = await db.query('ingredients', orderBy: 'name ASC');
    final itemRows = await db.query('menu_items', orderBy: 'category_id ASC, name ASC');
    final categories = categoryRows.map((row) => {
          'name': row['name'],
          'sort_order': row['sort_order'],
        }).toList();

    final menuItems = <Map<String, dynamic>>[];
    for (final item in itemRows) {
      final category = categoryRows.firstWhere(
          (category) => category['id'] == item['category_id']);
      final recipeRows = await db.rawQuery('''
        SELECT i.name AS ingredient, ii.quantity_required
        FROM item_ingredients ii
        JOIN ingredients i ON i.id = ii.ingredient_id
        WHERE ii.menu_item_id = ?
      ''', [item['id']]);
      menuItems.add({
        'category': category['name'],
        'name': item['name'],
        'price': item['price'],
        'color_hex': item['color_hex'],
        'recipe': recipeRows
            .map((row) => {
                  'ingredient': row['ingredient'],
                  'quantity_required': row['quantity_required'],
                })
            .toList(),
      });
    }

    return {
      'schema_version': 1,
      'exported_at': DateTime.now().toUtc().toIso8601String(),
      'source_stall_name': settings['stall_name'],
      'currency_symbol': settings['currency_symbol'],
      'categories': categories,
      'ingredients': ingredientRows
          .map((row) => {
                'name': row['name'],
                'unit': row['unit'],
                'low_stock_threshold': row['low_stock_threshold'],
              })
          .toList(),
      'menu_items': menuItems,
    };
  }

  Future<void> exportTemplate() async {
    final template = await buildTemplate();
    final json = const JsonEncoder.withIndent('  ').convert(template);
    final directory = await getApplicationDocumentsDirectory();
    final file = File('${directory.path}${Platform.pathSeparator}quicktill_menu_template.json');
    await file.writeAsString(json);
    await SharePlus.instance.share(ShareParams(
      files: [XFile(file.path)],
      text: 'QuickTill menu template',
    ));
  }

  Future<String?> pickAndReadTemplate() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return null;
    final file = result.files.first;
    if (file.bytes != null) return utf8.decode(file.bytes!);
    if (file.path != null) return File(file.path!).readAsString();
    return null;
  }

  Map<String, dynamic> validateTemplate(String source) {
    late final Map<String, dynamic> template;
    try {
      final decoded = jsonDecode(source);
      if (decoded is! Map) throw const FormatException('The template must contain a JSON object.');
      template = Map<String, dynamic>.from(decoded);
    } catch (_) {
      throw const FormatException('The file is not valid JSON.');
    }
    if (template['schema_version'] != 1) {
      throw const FormatException('Unsupported menu template schema version.');
    }
    for (final key in ['categories', 'ingredients', 'menu_items']) {
      if (template[key] is! List) {
        throw FormatException('Required "$key" list is missing.');
      }
    }
    for (final item in template['menu_items'] as List) {
      if (item is! Map ||
          item['name'] is! String ||
          item['category'] is! String ||
          item['price'] is! num ||
          (item['price'] as num) <= 0 ||
          item['recipe'] is! List) {
        throw const FormatException('Menu items require name, category, positive price, and recipe.');
      }
    }
    return template;
  }

  Future<void> importTemplate(String source, {required bool replace}) async {
    final template = validateTemplate(source);
    final db = await DatabaseHelper.instance.database;
    await db.transaction((txn) async {
      if (replace) {
        await txn.delete('order_items');
        await txn.delete('orders');
        await txn.delete('item_ingredients');
        await txn.delete('menu_items');
        await txn.delete('categories');
        await txn.delete('ingredients');
      }

      for (final raw in template['categories'] as List) {
        final category = Map<String, dynamic>.from(raw as Map);
        await txn.insert(
          'categories',
          {'name': category['name'], 'sort_order': category['sort_order'] ?? 0},
          conflictAlgorithm: replace ? null : ConflictAlgorithm.ignore,
        );
      }
      for (final raw in template['ingredients'] as List) {
        final ingredient = Map<String, dynamic>.from(raw as Map);
        await txn.insert(
          'ingredients',
          {
            'name': ingredient['name'],
            'unit': ingredient['unit'] ?? 'pcs',
            'current_stock': replace ? 0 : 0,
            'low_stock_threshold': ingredient['low_stock_threshold'] ?? 5,
          },
          conflictAlgorithm: replace ? null : ConflictAlgorithm.ignore,
        );
      }
      for (final raw in template['menu_items'] as List) {
        final item = Map<String, dynamic>.from(raw as Map);
        final categoryRows = await txn.query('categories',
            where: 'name = ?', whereArgs: [item['category']], limit: 1);
        if (categoryRows.isEmpty) continue;
        final existing = await txn.query('menu_items',
            where: 'name = ?', whereArgs: [item['name']], limit: 1);
        if (!replace && existing.isNotEmpty) continue;
        final menuItemId = await txn.insert('menu_items', {
          'category_id': categoryRows.first['id'],
          'name': item['name'],
          'price': item['price'],
          'color_hex': item['color_hex'] ?? '#F59E0B',
          'is_available': 1,
        });
        for (final rawRecipe in item['recipe'] as List) {
          final recipe = Map<String, dynamic>.from(rawRecipe as Map);
          final ingredientRows = await txn.query('ingredients',
              where: 'name = ?', whereArgs: [recipe['ingredient']], limit: 1);
          if (ingredientRows.isEmpty) continue;
          await txn.insert('item_ingredients', {
            'menu_item_id': menuItemId,
            'ingredient_id': ingredientRows.first['id'],
            'quantity_required': recipe['quantity_required'] ?? 1,
          });
        }
      }
    });
  }
}
