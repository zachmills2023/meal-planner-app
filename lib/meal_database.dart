import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'meal.dart';
import 'usda_food.dart';

class MealPlannerDatabase {
  MealPlannerDatabase._(this._database);

  final Database _database;

  static Future<MealPlannerDatabase> open({
    DatabaseFactory? factory,
    String? path,
    Iterable<Meal>? catalogSeeds,
    String? usdaDatasetJson,
  }) async {
    final databaseFactory = factory ?? await _platformDatabaseFactory();
    final databasePath = path ?? await _platformDatabasePath();
    final database = await databaseFactory.openDatabase(
      databasePath,
      options: OpenDatabaseOptions(
        version: 3,
        onConfigure: (database) async {
          await database.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: _createSchema,
        onUpgrade: _upgradeSchema,
      ),
    );
    final plannerDatabase = MealPlannerDatabase._(database);
    await plannerDatabase._seedMeals(catalogSeeds ?? sampleMeals);
    if (usdaDatasetJson != null) {
      await plannerDatabase.importUsdaDataset(usdaDatasetJson);
    }
    return plannerDatabase;
  }

  static Future<DatabaseFactory> _platformDatabaseFactory() async {
    if (Platform.isLinux) {
      sqfliteFfiInit();
      return databaseFactoryFfi;
    }
    return databaseFactory;
  }

  static Future<String> _platformDatabasePath() async {
    if (Platform.isLinux) {
      final supportDirectory = await getApplicationSupportDirectory();
      await supportDirectory.create(recursive: true);
      return p.join(supportDirectory.path, 'meal_planner.db');
    }
    return p.join(await getDatabasesPath(), 'meal_planner.db');
  }

  static Future<void> _createSchema(Database database, int version) async {
    await database.execute('''
      CREATE TABLE meals (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        description TEXT NOT NULL,
        prep_minutes INTEGER NOT NULL CHECK (prep_minutes > 0),
        servings INTEGER NOT NULL CHECK (servings > 0)
      )
    ''');
    await database.execute('''
      CREATE TABLE ingredients (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        meal_id TEXT NOT NULL REFERENCES meals(id) ON DELETE CASCADE,
        position INTEGER NOT NULL,
        name TEXT NOT NULL,
        quantity REAL NOT NULL CHECK (quantity > 0),
        unit TEXT NOT NULL,
        UNIQUE (meal_id, position)
      )
    ''');
    await database.execute('''
      CREATE TABLE instructions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        meal_id TEXT NOT NULL REFERENCES meals(id) ON DELETE CASCADE,
        position INTEGER NOT NULL,
        text TEXT NOT NULL,
        UNIQUE (meal_id, position)
      )
    ''');
    await database.execute('''
      CREATE TABLE weekly_plan (
        day TEXT NOT NULL CHECK (
          day IN ('Monday', 'Tuesday', 'Wednesday', 'Thursday',
                  'Friday', 'Saturday', 'Sunday')
        ),
        slot TEXT NOT NULL CHECK (slot IN ('breakfast', 'lunch', 'dinner')),
        meal_id TEXT NOT NULL REFERENCES meals(id),
        servings INTEGER NOT NULL CHECK (servings > 0),
        PRIMARY KEY (day, slot)
      )
    ''');
    await _createUsdaSchema(database);
  }

  static Future<void> _upgradeSchema(
    Database database,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await database.execute('PRAGMA defer_foreign_keys = ON');
      await database.update(
        'meals',
        {'id': 'teriyaki-chicken', 'name': 'Teriyaki Chicken'},
        where: 'id = ?',
        whereArgs: ['mirin-garlic-chicken'],
      );
      for (final table in ['ingredients', 'instructions', 'weekly_plan']) {
        await database.update(
          table,
          {'meal_id': 'teriyaki-chicken'},
          where: 'meal_id = ?',
          whereArgs: ['mirin-garlic-chicken'],
        );
      }
    }
    if (oldVersion < 3) {
      await _createUsdaSchema(database);
    }
  }

  static Future<void> _createUsdaSchema(DatabaseExecutor database) async {
    await database.execute('''
      CREATE TABLE usda_foods (
        fdc_id INTEGER PRIMARY KEY,
        description TEXT NOT NULL,
        category TEXT,
        data_type TEXT NOT NULL
      )
    ''');
    await database.execute(
      'CREATE INDEX usda_foods_description_idx '
      'ON usda_foods(description COLLATE NOCASE)',
    );
    await database.execute('''
      CREATE TABLE usda_nutrients (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        fdc_id INTEGER NOT NULL REFERENCES usda_foods(fdc_id)
          ON DELETE CASCADE,
        nutrient_number TEXT,
        name TEXT NOT NULL,
        unit TEXT NOT NULL,
        amount REAL,
        UNIQUE (fdc_id, nutrient_number)
      )
    ''');
    await database.execute('''
      CREATE TABLE usda_portions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        fdc_id INTEGER NOT NULL REFERENCES usda_foods(fdc_id)
          ON DELETE CASCADE,
        position INTEGER NOT NULL,
        amount REAL,
        unit TEXT,
        modifier TEXT NOT NULL,
        gram_weight REAL NOT NULL,
        UNIQUE (fdc_id, position)
      )
    ''');
  }

  Future<void> importUsdaDataset(String datasetJson) async {
    final existingFoods = await _database.rawQuery(
      'SELECT COUNT(*) AS count FROM usda_foods',
    );
    if ((existingFoods.single['count']! as int) > 0) {
      return;
    }

    final decoded = jsonDecode(datasetJson);
    if (decoded is! Map<String, dynamic> ||
        decoded['FoundationFoods'] is! List) {
      throw const FormatException(
        'USDA dataset must contain a FoundationFoods list.',
      );
    }

    final foods = <UsdaFood>[];
    for (final record in decoded['FoundationFoods'] as List) {
      if (record == null) {
        continue;
      }
      if (record is! Map<String, dynamic>) {
        throw const FormatException('USDA food records must be objects.');
      }
      foods.add(_parseUsdaFood(record));
    }

    await _database.transaction((transaction) async {
      final batch = transaction.batch();
      for (final food in foods) {
        batch.insert('usda_foods', {
          'fdc_id': food.fdcId,
          'description': food.description,
          'category': food.category,
          'data_type': food.dataType,
        });
        for (final nutrient in food.nutrients) {
          batch.insert('usda_nutrients', {
            'fdc_id': food.fdcId,
            'nutrient_number': nutrient.number,
            'name': nutrient.name,
            'unit': nutrient.unit,
            'amount': nutrient.amount,
          });
        }
        for (var index = 0; index < food.portions.length; index++) {
          final portion = food.portions[index];
          batch.insert('usda_portions', {
            'fdc_id': food.fdcId,
            'position': index,
            'amount': portion.amount,
            'unit': portion.unit,
            'modifier': portion.modifier,
            'gram_weight': portion.gramWeight,
          });
        }
      }
      await batch.commit(noResult: true);
    });
  }

  static UsdaFood _parseUsdaFood(Map<String, dynamic> record) {
    final fdcId = record['fdcId'];
    final description = record['description'];
    if (fdcId is! int || description is! String || description.isEmpty) {
      throw const FormatException(
        'USDA food records require an integer fdcId and description.',
      );
    }

    final nutrients = <UsdaNutrient>[];
    final nutrientRecords = record['foodNutrients'];
    if (nutrientRecords is List) {
      for (final nutrientRecord in nutrientRecords) {
        if (nutrientRecord == null) {
          continue;
        }
        if (nutrientRecord is! Map<String, dynamic>) {
          throw const FormatException('USDA nutrients must be objects.');
        }
        final nutrient = nutrientRecord['nutrient'];
        if (nutrient is! Map<String, dynamic>) {
          continue;
        }
        final number = nutrient['number'];
        final name = nutrient['name'];
        final unit = nutrient['unitName'];
        final amount = nutrientRecord['amount'];
        if ((number != null && number is! String) ||
            name is! String ||
            unit is! String ||
            (amount != null && amount is! num)) {
          continue;
        }
        nutrients.add(
          UsdaNutrient(
            number: number is String && number.isNotEmpty ? number : null,
            name: name,
            unit: unit,
            amount: (amount as num?)?.toDouble(),
          ),
        );
      }
    }

    final portions = <UsdaPortion>[];
    final portionRecords = record['foodPortions'];
    if (portionRecords is List) {
      for (final portionRecord in portionRecords) {
        if (portionRecord == null) {
          continue;
        }
        if (portionRecord is! Map<String, dynamic>) {
          throw const FormatException('USDA portions must be objects.');
        }
        final gramWeight = portionRecord['gramWeight'];
        if (gramWeight is! num || gramWeight <= 0) {
          continue;
        }
        final measureUnit = portionRecord['measureUnit'];
        portions.add(
          UsdaPortion(
            amount: (portionRecord['amount'] as num?)?.toDouble(),
            unit: measureUnit is Map<String, dynamic>
                ? measureUnit['name'] as String?
                : null,
            modifier: portionRecord['modifier'] as String? ?? '',
            gramWeight: gramWeight.toDouble(),
          ),
        );
      }
    }

    final foodCategory = record['foodCategory'];
    return UsdaFood(
      fdcId: fdcId,
      description: description,
      category: foodCategory is Map<String, dynamic>
          ? foodCategory['description'] as String?
          : null,
      dataType: record['dataType'] as String? ?? 'Foundation',
      nutrients: List.unmodifiable(nutrients),
      portions: List.unmodifiable(portions),
    );
  }

  Future<List<UsdaFood>> searchUsdaFoods(
    String query, {
    int limit = 50,
  }) async {
    if (limit <= 0) {
      throw ArgumentError.value(limit, 'limit', 'Must be greater than zero.');
    }
    final normalizedQuery = query.trim();
    final rows = await _database.query(
      'usda_foods',
      where: normalizedQuery.isEmpty ? null : 'description LIKE ?',
      whereArgs: normalizedQuery.isEmpty ? null : ['%$normalizedQuery%'],
      orderBy: 'description COLLATE NOCASE',
      limit: limit,
    );
    return rows
        .map(
          (row) => UsdaFood(
            fdcId: row['fdc_id']! as int,
            description: row['description']! as String,
            category: row['category'] as String?,
            dataType: row['data_type']! as String,
            nutrients: const [],
            portions: const [],
          ),
        )
        .toList(growable: false);
  }

  Future<UsdaFood?> getUsdaFood(int fdcId) async {
    final foodRows = await _database.query(
      'usda_foods',
      where: 'fdc_id = ?',
      whereArgs: [fdcId],
      limit: 1,
    );
    if (foodRows.isEmpty) {
      return null;
    }
    final nutrientRows = await _database.query(
      'usda_nutrients',
      where: 'fdc_id = ?',
      whereArgs: [fdcId],
      orderBy: 'name COLLATE NOCASE',
    );
    final portionRows = await _database.query(
      'usda_portions',
      where: 'fdc_id = ?',
      whereArgs: [fdcId],
      orderBy: 'position',
    );
    final row = foodRows.single;
    return UsdaFood(
      fdcId: row['fdc_id']! as int,
      description: row['description']! as String,
      category: row['category'] as String?,
      dataType: row['data_type']! as String,
      nutrients: List.unmodifiable(
        nutrientRows.map(
          (nutrient) => UsdaNutrient(
            number: nutrient['nutrient_number'] as String?,
            name: nutrient['name']! as String,
            unit: nutrient['unit']! as String,
            amount: (nutrient['amount'] as num?)?.toDouble(),
          ),
        ),
      ),
      portions: List.unmodifiable(
        portionRows.map(
          (portion) => UsdaPortion(
            amount: (portion['amount'] as num?)?.toDouble(),
            unit: portion['unit'] as String?,
            modifier: portion['modifier']! as String,
            gramWeight: (portion['gram_weight']! as num).toDouble(),
          ),
        ),
      ),
    );
  }

  Future<void> _seedMeals(Iterable<Meal> meals) async {
    await _database.transaction((transaction) async {
      for (final meal in meals) {
        final existingMeals = await transaction.query(
          'meals',
          columns: ['id'],
          where: 'id = ?',
          whereArgs: [meal.id],
          limit: 1,
        );
        if (existingMeals.isNotEmpty) {
          continue;
        }

        await transaction.insert('meals', {
          'id': meal.id,
          'name': meal.name,
          'description': meal.description,
          'prep_minutes': meal.prepMinutes,
          'servings': meal.servings,
        });
        for (var index = 0; index < meal.ingredients.length; index++) {
          final ingredient = meal.ingredients[index];
          await transaction.insert('ingredients', {
            'meal_id': meal.id,
            'position': index,
            'name': ingredient.name,
            'quantity': ingredient.quantity,
            'unit': ingredient.unit,
          });
        }
        for (var index = 0; index < meal.instructions.length; index++) {
          await transaction.insert('instructions', {
            'meal_id': meal.id,
            'position': index,
            'text': meal.instructions[index],
          });
        }
      }
    });
  }

  Future<List<Meal>> getMeals() async {
    final mealRows =
        await _database.query('meals', orderBy: 'name COLLATE NOCASE');
    final ingredientRows = await _database.query(
      'ingredients',
      orderBy: 'meal_id, position',
    );
    final instructionRows = await _database.query(
      'instructions',
      orderBy: 'meal_id, position',
    );
    final ingredientsByMeal = <String, List<Ingredient>>{};
    for (final row in ingredientRows) {
      (ingredientsByMeal[row['meal_id']! as String] ??= []).add(
        Ingredient(
          name: row['name']! as String,
          quantity: (row['quantity']! as num).toDouble(),
          unit: row['unit']! as String,
        ),
      );
    }
    final instructionsByMeal = <String, List<String>>{};
    for (final row in instructionRows) {
      (instructionsByMeal[row['meal_id']! as String] ??= []).add(
        row['text']! as String,
      );
    }

    return mealRows.map((row) {
      final mealId = row['id']! as String;
      return Meal(
        id: mealId,
        name: row['name']! as String,
        description: row['description']! as String,
        prepMinutes: row['prep_minutes']! as int,
        servings: row['servings']! as int,
        ingredients: ingredientsByMeal[mealId] ?? const [],
        instructions: instructionsByMeal[mealId] ?? const [],
      );
    }).toList(growable: false);
  }

  Future<List<Map<String, Object?>>> getPlannedMeals() {
    return _database.query('weekly_plan', orderBy: 'day, slot');
  }

  Future<void> savePlannedMeal({
    required String day,
    required String slot,
    required String mealId,
    required int servings,
  }) async {
    await _database.insert(
      'weekly_plan',
      {
        'day': day,
        'slot': slot,
        'meal_id': mealId,
        'servings': servings,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> removePlannedMeal({
    required String day,
    required String slot,
  }) async {
    await _database.delete(
      'weekly_plan',
      where: 'day = ? AND slot = ?',
      whereArgs: [day, slot],
    );
  }

  Future<void> close() => _database.close();
}
