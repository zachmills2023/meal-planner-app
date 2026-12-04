import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meal_planner_app/entree_catalog.dart';
import 'package:meal_planner_app/meal.dart';
import 'package:meal_planner_app/meal_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
  });

  test('renames existing teriyaki recipe ID and keeps planner references',
      () async {
    final directory =
        await Directory.systemTemp.createTemp('meal-planner-upgrade-test-');
    final path = '${directory.path}/meal_planner.db';
    final legacyDatabase = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onConfigure: (database) async {
          await database.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (database, version) async {
          await database.execute('''
            CREATE TABLE meals (
              id TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              description TEXT NOT NULL,
              prep_minutes INTEGER NOT NULL,
              servings INTEGER NOT NULL
            )
          ''');
          await database.execute('''
            CREATE TABLE ingredients (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              meal_id TEXT NOT NULL REFERENCES meals(id) ON DELETE CASCADE,
              position INTEGER NOT NULL,
              name TEXT NOT NULL,
              quantity REAL NOT NULL,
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
              day TEXT NOT NULL,
              slot TEXT NOT NULL,
              meal_id TEXT NOT NULL REFERENCES meals(id),
              servings INTEGER NOT NULL,
              PRIMARY KEY (day, slot)
            )
          ''');
          await database.insert('meals', {
            'id': 'mirin-garlic-chicken',
            'name': 'Mirin Garlic Chicken and Onion',
            'description': 'Legacy teriyaki chicken recipe.',
            'prep_minutes': 25,
            'servings': 2,
          });
          await database.insert('ingredients', {
            'meal_id': 'mirin-garlic-chicken',
            'position': 0,
            'name': 'chicken',
            'quantity': 10,
            'unit': 'ounces',
          });
          await database.insert('instructions', {
            'meal_id': 'mirin-garlic-chicken',
            'position': 0,
            'text': 'Cook the chicken.',
          });
          await database.insert('weekly_plan', {
            'day': 'Monday',
            'slot': 'dinner',
            'meal_id': 'mirin-garlic-chicken',
            'servings': 3,
          });
        },
      ),
    );
    await legacyDatabase.close();

    final database = await MealPlannerDatabase.open(
      factory: databaseFactoryFfi,
      path: path,
    );
    try {
      final meals = await database.getMeals();
      final teriyakiChicken = meals.singleWhere(
        (meal) => meal.id == 'teriyaki-chicken',
      );
      expect(teriyakiChicken.name, 'Teriyaki Chicken');
      expect(teriyakiChicken.ingredients.single.name, 'chicken');
      expect(teriyakiChicken.ingredients.single.kind, IngredientKind.food);
      expect(teriyakiChicken.ingredients.single.scaleWithServings, isTrue);
      expect(teriyakiChicken.instructions, ['Cook the chicken.']);
      expect(await database.getPlannedMeals(), [
        {
          'day': 'Monday',
          'slot': 'dinner',
          'meal_id': 'teriyaki-chicken',
          'servings': 3,
        },
      ]);
    } finally {
      await database.close();
      await directory.delete(recursive: true);
    }
  });

  test('seeds recipes and persists weekly plans across database reopen',
      () async {
    final directory =
        await Directory.systemTemp.createTemp('meal-planner-database-test-');
    final path = '${directory.path}/meal_planner.db';
    var database = await MealPlannerDatabase.open(
      factory: databaseFactoryFfi,
      path: path,
      catalogSeeds: sampleMeals.where(
        (meal) => meal.id != 'teriyaki-chicken',
      ),
    );

    try {
      final results = await Future.wait([
        database.getMeals(),
        database.getPlannedMeals(),
        database.getMeals(),
      ]);
      final meals = results.first as List<Meal>;
      expect(
        meals.map((meal) => meal.id),
        containsAll(
          sampleMeals
              .where((meal) => meal.id != 'teriyaki-chicken')
              .map((meal) => meal.id),
        ),
      );
      expect(
        meals
            .singleWhere((meal) => meal.id == 'vegetable-fried-rice')
            .ingredients
            .map((ingredient) => ingredient.name),
        sampleMeals[1].ingredients.map((ingredient) => ingredient.name),
      );

      await database.savePlannedMeal(
        day: 'Monday',
        slot: 'breakfast',
        mealId: 'vegetable-fried-rice',
        servings: 4,
      );
      await database.close();

      database = await MealPlannerDatabase.open(
        factory: databaseFactoryFfi,
        path: path,
      );
      final updatedMeals = await database.getMeals();
      final chickenRecipe = updatedMeals.singleWhere(
        (meal) => meal.id == 'teriyaki-chicken',
      );
      expect(
        chickenRecipe.ingredients
            .singleWhere((ingredient) => ingredient.name == 'chicken')
            .quantity,
        10,
      );
      expect(
        updatedMeals.map((meal) => meal.id).toSet().length,
        updatedMeals.length,
      );
      final savedPlan = await database.getPlannedMeals();
      expect(savedPlan, [
        {
          'day': 'Monday',
          'slot': 'breakfast',
          'meal_id': 'vegetable-fried-rice',
          'servings': 4,
        },
      ]);

      await database.removePlannedMeal(day: 'Monday', slot: 'breakfast');
      expect(await database.getPlannedMeals(), isEmpty);
    } finally {
      await database.close();
      await directory.delete(recursive: true);
    }
  });

  test('adds the full catalogue while preserving existing planned entrées',
      () async {
    final directory =
        await Directory.systemTemp.createTemp('entree-catalog-test-');
    final path = '${directory.path}/meal_planner.db';
    final catalogJson = await rootBundle.loadString('data/entree_catalog.json');
    final entreeMeals = parseEntreeShoppingPrototype(catalogJson);
    var database = await MealPlannerDatabase.open(
      factory: databaseFactoryFfi,
      path: path,
      catalogSeeds: entreeMeals.take(50),
    );

    try {
      final brisket = (await database.getMeals()).singleWhere(
        (meal) => meal.id == 'guide:entree:001-1',
      );
      expect(brisket.isEntree, isTrue);
      expect(brisket.entreeDetails!.country, 'United States');
      expect(brisket.entreeDetails!.sourceIngredients.first,
          contains('5 to 6 lb'));
      expect(
        brisket.ingredients
            .singleWhere(
              (ingredient) => ingredient.kind == IngredientKind.supply,
            )
            .scaleWithServings,
        isFalse,
      );

      await database.savePlannedMeal(
        day: 'Monday',
        slot: 'dinner',
        mealId: brisket.id,
        servings: 10,
      );
      await database.close();

      database = await MealPlannerDatabase.open(
        factory: databaseFactoryFfi,
        path: path,
        catalogSeeds: entreeMeals,
      );
      final expanded = await database.getMeals();
      expect(expanded, hasLength(300));
      expect(expanded.map((meal) => meal.id), contains('guide:entree:100-3'));
      final restored = expanded.singleWhere(
        (meal) => meal.id == 'guide:entree:001-1',
      );
      expect(restored.entreeDetails!.reviewStatus, 'complete');
      expect(restored.ingredients.first.sourceText, contains('5 to 6 lb'));
      expect(await database.getPlannedMeals(), [
        {
          'day': 'Monday',
          'slot': 'dinner',
          'meal_id': 'guide:entree:001-1',
          'servings': 10,
        },
      ]);
    } finally {
      await database.close();
      await directory.delete(recursive: true);
    }
  });
}
