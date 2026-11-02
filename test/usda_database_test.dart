import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meal_planner_app/meal_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(sqfliteFfiInit);

  test('imports USDA foods, nutrients, and portions into SQLite', () async {
    final directory =
        await Directory.systemTemp.createTemp('meal-planner-usda-test-');
    final datasetJson =
        await rootBundle.loadString('data/FoodData_Recipe.json');
    final database = await MealPlannerDatabase.open(
      factory: databaseFactoryFfi,
      path: '${directory.path}/meal_planner.db',
      usdaDatasetJson: datasetJson,
    );

    try {
      final foods = await database.searchUsdaFoods('grape, raw');
      expect(foods, hasLength(1));
      expect(foods.single.description, 'Tomatoes, grape, raw');
      expect(foods.single.fdcId, 321360);
      expect((await database.searchUsdaFoods('', limit: 500)), hasLength(363));

      final tomato = await database.getUsdaFood(321360);
      expect(tomato, isNotNull);
      expect(tomato!.category, 'Vegetables and Vegetable Products');
      expect(
        tomato.nutrients
            .singleWhere((nutrient) => nutrient.number == '208')
            .amount,
        27,
      );
      expect(
        tomato.nutrients
            .singleWhere((nutrient) => nutrient.number == '208')
            .unit,
        'kcal',
      );
      expect(
        tomato.nutrients
            .singleWhere((nutrient) => nutrient.number == '333')
            .amount,
        isNull,
      );
      expect(
        tomato.portions
            .singleWhere((portion) => portion.unit == 'cup')
            .gramWeight,
        152,
      );
      expect(await database.getUsdaFood(-1), isNull);

      await database.importUsdaDataset(datasetJson);
      expect((await database.searchUsdaFoods('', limit: 500)), hasLength(363));
    } finally {
      await database.close();
      await directory.delete(recursive: true);
    }
  });
}
