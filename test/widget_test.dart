import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart'
    show Brightness, MaterialApp, Scaffold, Size, TextField, Theme, ThemeMode;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Scrollable, SizedBox, ValueKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:meal_planner_app/entree_catalog.dart';
import 'package:meal_planner_app/main.dart';
import 'package:meal_planner_app/meal.dart';
import 'package:meal_planner_app/meal_database.dart';
import 'package:meal_planner_app/sauce_catalog.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

late List<CountrySauce> sauceCatalog;
late List<Meal> entreeMeals;

Future<void> _pumpApp(
  WidgetTester tester,
  MealPlannerDatabase database,
) async {
  await tester.pumpWidget(
    MealPlannerApp(database: database, sauceCatalog: sauceCatalog),
  );
  await tester.runAsync(() => database.getMeals());
  await tester.pump();
  await tester.runAsync(() => database.getPlannedMeals());
  await tester.pump();
  for (var attempt = 0; attempt < 2; attempt++) {
    await tester.runAsync(() => database.getPlannedMeals());
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

Future<void> _waitForDatabase(
  WidgetTester tester,
  MealPlannerDatabase database,
) async {
  await tester.runAsync(() => database.getPlannedMeals());
  await tester.pump();
  await tester.pumpAndSettle();
}

Future<void> _selectRecipeFromPicker(
  WidgetTester tester,
  String mealId,
  String searchText,
) async {
  await tester.enterText(
    find.byKey(const ValueKey('recipe-picker-search')),
    searchText,
  );
  await tester.pumpAndSettle();
  final recipe = find.byKey(ValueKey('recipe-picker-$mealId'));
  await tester.tap(recipe);
}

void main() {
  late MealPlannerDatabase database;
  late Directory databaseDirectory;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    sauceCatalog = parseSauceCatalog(
      await rootBundle.loadString('data/sauce_catalog.json'),
    );
    entreeMeals = parseEntreeShoppingPrototype(
      await rootBundle.loadString('data/entree_shopping_prototype_30.json'),
    );
  });
  setUp(() async {
    databaseDirectory =
        await Directory.systemTemp.createTemp('meal-planner-widget-test-');
    database = await MealPlannerDatabase.open(
      factory: databaseFactoryFfi,
      path: '${databaseDirectory.path}/meal_planner.db',
      catalogSeeds: [...sampleMeals, ...entreeMeals],
    );
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() async {
    await database.close();
    await databaseDirectory.delete(recursive: true);
  });

  testWidgets('shows the recipe browser in the app shell', (tester) async {
    await _pumpApp(tester, database);

    expect(find.text('Recipes'), findsNWidgets(2));
    expect(find.text('Bajan Brown Stew Chicken / Pork'), findsOneWidget);
    expect(find.text('My Week'), findsOneWidget);
    expect(find.text('Plan Meal'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Teriyaki Chicken');
    await tester.pumpAndSettle();
    expect(find.text('Teriyaki Chicken').last, findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Vegetable Fried Rice');
    await tester.pumpAndSettle();
    expect(find.text('Vegetable Fried Rice').last, findsOneWidget);
  });

  testWidgets('uses the dark theme by default', (tester) async {
    await _pumpApp(tester, database);

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
    expect(app.darkTheme?.brightness, Brightness.dark);
    expect(
      Theme.of(tester.element(find.byType(Scaffold).first)).brightness,
      Brightness.dark,
    );
  });

  testWidgets('offers quick and restaurant-style planning options',
      (tester) async {
    await _pumpApp(tester, database);
    await tester.tap(find.text('Plan Meal'));
    await tester.pumpAndSettle();

    expect(find.text('Quick meal'), findsOneWidget);
    expect(find.text('Restaurant-style menu'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('restaurant-style-option')));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'The recipe browser and weekly planner now include a 30-entrée '
        'prototype. Most entries still need kitchen validation. Planning '
        'multi-recipe menus with sides and sauces is not available yet.',
      ),
      findsOneWidget,
    );

    await tester
        .tap(find.byKey(const ValueKey('restaurant-style-back-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('quick-meal-option')));
    await tester.pumpAndSettle();
    expect(
        find.byKey(const ValueKey('builder-country-dropdown')), findsOneWidget);
  });

  testWidgets('shows recipe details when a recipe is selected', (tester) async {
    await _pumpApp(tester, database);
    await tester.enterText(find.byType(TextField), 'Tomato Chickpea Bowl');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tomato Chickpea Bowl').last);
    await tester.pumpAndSettle();

    expect(find.text('Ingredients'), findsOneWidget);
    expect(find.text('Instructions'), findsOneWidget);
    expect(find.text('Cook the rice according to its package directions.'),
        findsOneWidget);
    expect(find.byTooltip('Back to recipes'), findsOneWidget);

    await tester.tap(find.byTooltip('Back to recipes'));
    await tester.pumpAndSettle();
    expect(find.text('Ingredients'), findsNothing);
    expect(find.byType(RecipeDetailsSheet), findsNothing);
  });

  testWidgets('browses an entrée and displays review and source details',
      (tester) async {
    await _pumpApp(tester, database);

    await tester.enterText(find.byType(TextField), 'Oxtail');
    await tester.pumpAndSettle();
    expect(find.text('Jamaican Oxtail Stew with Butter Beans'), findsOneWidget);
    await tester.tap(find.text('Jamaican Oxtail Stew with Butter Beans'));
    await tester.pumpAndSettle();

    expect(find.text('Jamaica · 6 servings'), findsOneWidget);
    expect(find.text('needs review'), findsOneWidget);
    expect(find.text('Food safety'), findsOneWidget);
    expect(find.text('3 lb beef oxtail pieces'), findsOneWidget);
    expect(find.textContaining('gracefoods.com'), findsOneWidget);
  });

  testWidgets('plans an entrée and shows its scaled shopping list',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpApp(tester, database);
    await tester.tap(find.text('My Week'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add Breakfast recipe for Monday'));
    await tester.pumpAndSettle();

    await _selectRecipeFromPicker(
      tester,
      'guide:entree:008-1',
      'Griot',
    );
    await _waitForDatabase(tester, database);

    for (var serving = 0; serving < 6; serving++) {
      await tester.tap(
        find.byTooltip('Increase Breakfast servings for Monday'),
      );
      await _waitForDatabase(tester, database);
    }

    await tester.tap(find.text('Shopping list'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('6 lb'));
    expect(find.text('6 lb'), findsOneWidget);
    expect(find.text('water (optional)'), findsOneWidget);
    expect(find.textContaining('topping up the broth'), findsOneWidget);
    expect(
      find.textContaining('Some entrée amounts are estimates'),
      findsOneWidget,
    );
  });

  testWidgets('assigns a recipe to the week and adjusts servings',
      (tester) async {
    await _pumpApp(tester, database);
    await tester.tap(find.text('My Week'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Add Breakfast recipe for Monday'));
    await tester.pumpAndSettle();
    await _selectRecipeFromPicker(
      tester,
      'vegetable-fried-rice',
      'Vegetable Fried Rice',
    );
    await _waitForDatabase(tester, database);

    expect(find.text('1 meals planned'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);

    await tester.tap(
      find.byTooltip('Increase Breakfast servings for Monday'),
    );
    await _waitForDatabase(tester, database);

    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('shows ingredient quantities scaled to planned servings',
      (tester) async {
    await _pumpApp(tester, database);
    await tester.tap(find.text('My Week'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Add Breakfast recipe for Monday'));
    await tester.pumpAndSettle();
    await _selectRecipeFromPicker(
      tester,
      'vegetable-fried-rice',
      'Vegetable Fried Rice',
    );
    await _waitForDatabase(tester, database);
    await tester.tap(find.byTooltip('Increase Breakfast servings for Monday'));
    await _waitForDatabase(tester, database);
    await tester.ensureVisible(find.text('View scaled ingredients'));
    await tester.tap(find.text('View scaled ingredients'));
    await tester.pumpAndSettle();

    expect(find.text('Ingredients for 3 servings'), findsOneWidget);
    expect(find.text('3 cups'), findsOneWidget);
    expect(find.text('1.5 large'), findsOneWidget);
    expect(find.byTooltip('Back to weekly plan'), findsOneWidget);

    await tester.tap(find.byTooltip('Back to weekly plan'));
    await tester.pumpAndSettle();
    expect(find.byType(ScaledIngredientsSheet), findsNothing);
    expect(find.text('View scaled ingredients'), findsOneWidget);
  });

  testWidgets('shows a combined shopping list for planned meals',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpApp(tester, database);
    await tester.tap(find.text('My Week'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Add Breakfast recipe for Monday'));
    await tester.pumpAndSettle();
    await _selectRecipeFromPicker(
      tester,
      'vegetable-fried-rice',
      'Vegetable Fried Rice',
    );
    await _waitForDatabase(tester, database);
    await tester.tap(find.byTooltip('Add Lunch recipe for Monday'));
    await tester.pumpAndSettle();
    await _selectRecipeFromPicker(
      tester,
      'vegetable-fried-rice',
      'Vegetable Fried Rice',
    );
    await _waitForDatabase(tester, database);

    await tester.tap(find.text('Shopping list'));
    await tester.pumpAndSettle();

    expect(find.text('4 cups'), findsOneWidget);
    expect(find.text('2 large'), findsOneWidget);
    expect(find.text('Totals include the scaled servings for each meal.'),
        findsOneWidget);
  });

  testWidgets('shows an empty state for a week with no planned meals',
      (tester) async {
    await _pumpApp(tester, database);
    await tester.tap(find.text('My Week'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Shopping list'));
    await tester.pumpAndSettle();

    expect(
      find.text('Add meals to your week to build a shopping list.'),
      findsOneWidget,
    );
  });

  testWidgets('restores a saved plan from SQLite after reopening the app',
      (tester) async {
    await _pumpApp(tester, database);
    await tester.tap(find.text('My Week'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add Breakfast recipe for Monday'));
    await tester.pumpAndSettle();
    await _selectRecipeFromPicker(
      tester,
      'vegetable-fried-rice',
      'Vegetable Fried Rice',
    );
    await _waitForDatabase(tester, database);
    await tester.tap(find.byTooltip('Increase Breakfast servings for Monday'));
    await _waitForDatabase(tester, database);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await _pumpApp(tester, database);
    await tester.tap(find.text('My Week'));
    await tester.pumpAndSettle();

    expect(find.text('1 meals planned'), findsOneWidget);
    expect(find.text('Vegetable Fried Rice'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('migrates an existing shared-preferences plan into SQLite',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'weekly_plan_v1': jsonEncode({
        'Monday': {
          'breakfast': {
            'mealId': 'vegetable-fried-rice',
            'servings': 4,
          },
        },
      }),
    });

    await _pumpApp(tester, database);
    await tester.tap(find.text('My Week'));
    await tester.pumpAndSettle();

    expect(find.text('1 meals planned'), findsOneWidget);
    expect(find.text('Vegetable Fried Rice'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(
      await SharedPreferences.getInstance().then(
        (preferences) => preferences.getString('weekly_plan_v1'),
      ),
      isNull,
    );
  });

  testWidgets('builds a sauce-based meal and adds it to the weekly plan',
      (tester) async {
    await _pumpApp(tester, database);
    await tester.tap(find.text('Plan Meal'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('quick-meal-option')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('builder-country-dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mexico').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('builder-sauce-dropdown-2')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salsa Verde').last);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('builder-save-button')),
      300,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey('builder-list')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('builder-save-button')));
    await tester.runAsync(() => database.getPlannedMeals());
    await tester.pump();
    for (var attempt = 0; attempt < 3; attempt++) {
      await tester.runAsync(() => database.getPlannedMeals());
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text('1 meals planned'), findsOneWidget);
    expect(find.text('chicken with Salsa Verde'), findsOneWidget);

    await tester.tap(find.text('Shopping list'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Custom-meal items are portion counts, not measured ingredient '
        'quantities.',
      ),
      findsOneWidget,
    );
    expect(find.text('1 portion'), findsNWidgets(3));
  });
}
