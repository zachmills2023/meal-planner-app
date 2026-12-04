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
import 'package:meal_planner_app/side_catalog.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

late List<CountrySauce> sauceCatalog;
late List<Meal> entreeMeals;
late List<CountrySide> sideCatalog;

Future<void> _pumpApp(
  WidgetTester tester,
  MealPlannerDatabase database,
) async {
  await tester.pumpWidget(
    MealPlannerApp(
      database: database,
      sauceCatalog: sauceCatalog,
      sideCatalog: sideCatalog,
    ),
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

Finder _servingsField(String key) => find.descendant(
      of: find.byKey(ValueKey(key)),
      matching: find.byType(TextField),
    );

TextField _servingsTextField(WidgetTester tester, String key) {
  return tester.widget<TextField>(
    _servingsField(key),
  );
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
      await rootBundle.loadString('data/entree_catalog.json'),
    );
    sideCatalog = parseSideCatalog('''
      {
        "schemaVersion": 1,
        "countryCount": 2,
        "sideCount": 1,
        "countries": [
          {
            "number": 1,
            "name": "United States",
            "sides": []
          },
          {
            "number": 2,
            "name": "Mexico",
            "sides": [
              {
                "id": "mexico-side-1",
                "name": "Guacamole",
                "description": "A fresh avocado and lime accompaniment."
              }
            ]
          }
        ]
      }
    ''');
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
    await tester.enterText(find.byType(TextField), 'Bajan Brown Stew');
    await tester.pumpAndSettle();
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

  testWidgets('opens the custom meal builder from Plan Meal', (tester) async {
    await _pumpApp(tester, database);
    await tester.tap(find.text('Plan Meal'));
    await tester.pumpAndSettle();

    expect(
        find.byKey(const ValueKey('builder-country-dropdown')), findsOneWidget);
    expect(
        find.byKey(const ValueKey('builder-sauce-dropdown-1')), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('builder-entree-dropdown')),
      300,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey('builder-list')),
        matching: find.byType(Scrollable),
      ),
    );
    expect(
      find.byKey(const ValueKey('builder-entree-dropdown')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('builder-carbohydrate-dropdown')),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('builder-side-dropdown')),
      300,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey('builder-list')),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.byKey(const ValueKey('builder-side-dropdown')), findsOneWidget);
    expect(find.text('Restaurant-style menu'), findsNothing);
  });

  testWidgets('searches sauces across countries', (tester) async {
    await _pumpApp(tester, database);
    await tester.tap(find.text('Plan Meal'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('builder-sauce-dropdown-1')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('builder-sauce-search')),
      'Salsa Verde',
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('builder-sauce-result-002-2')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('builder-sauce-result-002-2')));
    await tester.pumpAndSettle();

    expect(find.text('Mexico'), findsOneWidget);
    expect(find.text('Salsa Verde'), findsOneWidget);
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

  testWidgets('finds an entrée from the final country in the catalog',
      (tester) async {
    await _pumpApp(tester, database);
    await tester.enterText(find.byType(TextField), 'Indo-Fijian Chicken Curry');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Indo-Fijian Chicken Curry').last);
    await tester.pumpAndSettle();

    expect(find.text('Fiji · 4 servings'), findsOneWidget);
    expect(find.text('needs review'), findsOneWidget);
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
    await tester.enterText(
      find.byKey(const ValueKey('default-servings-field')),
      '12',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byTooltip('Add Breakfast recipe for Monday'),
    );
    await tester.tap(find.byTooltip('Add Breakfast recipe for Monday'));
    await tester.pumpAndSettle();

    await _selectRecipeFromPicker(
      tester,
      'guide:entree:008-1',
      'Griot',
    );
    await _waitForDatabase(tester, database);

    for (var serving = 0; serving < 6; serving++) {
      final increaseServings =
          find.byTooltip('Increase Breakfast servings for Monday');
      await tester.ensureVisible(increaseServings);
      await tester.tap(increaseServings);
      await _waitForDatabase(tester, database);
    }

    await tester.scrollUntilVisible(
      find.text('Shopping list'),
      -500,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Shopping list'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('9 lb'));
    expect(find.text('9 lb'), findsOneWidget);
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

    await tester.ensureVisible(
      find.byTooltip('Add Breakfast recipe for Monday'),
    );
    await tester.tap(find.byTooltip('Add Breakfast recipe for Monday'));
    await tester.pumpAndSettle();
    await _selectRecipeFromPicker(
      tester,
      'vegetable-fried-rice',
      'Vegetable Fried Rice',
    );
    await _waitForDatabase(tester, database);

    await tester.ensureVisible(
      find.byKey(const ValueKey('Monday_breakfast_servings')),
    );
    expect(
        _servingsTextField(tester, 'Monday_breakfast_servings')
            .controller!
            .text,
        '4');

    final increaseServings =
        find.byTooltip('Increase Breakfast servings for Monday');
    await tester.ensureVisible(increaseServings);
    await tester.tap(increaseServings);
    await _waitForDatabase(tester, database);

    expect(
        _servingsTextField(tester, 'Monday_breakfast_servings')
            .controller!
            .text,
        '5');
  });

  testWidgets('default servings apply to new meals and can be overridden',
      (tester) async {
    await _pumpApp(tester, database);
    await tester.tap(find.text('My Week'));
    await tester.pumpAndSettle();

    final defaultField = find.byKey(const ValueKey('default-servings-field'));
    await tester.enterText(defaultField, '5');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byTooltip('Add Breakfast recipe for Monday'),
    );
    await tester.tap(find.byTooltip('Add Breakfast recipe for Monday'));
    await tester.pumpAndSettle();
    await _selectRecipeFromPicker(
      tester,
      'vegetable-fried-rice',
      'Vegetable Fried Rice',
    );
    await _waitForDatabase(tester, database);

    expect(
      _servingsTextField(tester, 'Monday_breakfast_servings').controller!.text,
      '5',
    );
    await tester.enterText(_servingsField('Monday_breakfast_servings'), '7');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await _waitForDatabase(tester, database);
    expect(
      _servingsTextField(tester, 'Monday_breakfast_servings').controller!.text,
      '7',
    );

    await tester.scrollUntilVisible(
      defaultField,
      -500,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(defaultField, '3');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(
      _servingsTextField(tester, 'Monday_breakfast_servings').controller!.text,
      '7',
    );

    await tester.ensureVisible(find.byTooltip('Add Lunch recipe for Monday'));
    await tester.tap(find.byTooltip('Add Lunch recipe for Monday'));
    await tester.pumpAndSettle();
    await _selectRecipeFromPicker(
      tester,
      'vegetable-fried-rice',
      'Vegetable Fried Rice',
    );
    await _waitForDatabase(tester, database);
    expect(_servingsTextField(tester, 'Monday_lunch_servings').controller!.text,
        '3');
  });

  testWidgets('shows ingredient quantities scaled to planned servings',
      (tester) async {
    await _pumpApp(tester, database);
    await tester.tap(find.text('My Week'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byTooltip('Add Breakfast recipe for Monday'),
    );
    await tester.tap(find.byTooltip('Add Breakfast recipe for Monday'));
    await tester.pumpAndSettle();
    await _selectRecipeFromPicker(
      tester,
      'vegetable-fried-rice',
      'Vegetable Fried Rice',
    );
    await _waitForDatabase(tester, database);
    await tester.ensureVisible(
      find.byTooltip('Increase Breakfast servings for Monday'),
    );
    await tester.tap(find.byTooltip('Increase Breakfast servings for Monday'));
    await _waitForDatabase(tester, database);
    await tester.ensureVisible(find.text('View scaled ingredients'));
    await tester.tap(find.text('View scaled ingredients'));
    await tester.pumpAndSettle();

    expect(find.text('Ingredients for 5 servings'), findsOneWidget);
    expect(find.text('5 cups'), findsOneWidget);
    expect(find.text('2.5 large'), findsOneWidget);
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

    await tester.ensureVisible(
      find.byTooltip('Add Breakfast recipe for Monday'),
    );
    await tester.tap(find.byTooltip('Add Breakfast recipe for Monday'));
    await tester.pumpAndSettle();
    await _selectRecipeFromPicker(
      tester,
      'vegetable-fried-rice',
      'Vegetable Fried Rice',
    );
    await _waitForDatabase(tester, database);
    await tester.ensureVisible(find.byTooltip('Add Lunch recipe for Monday'));
    await tester.tap(find.byTooltip('Add Lunch recipe for Monday'));
    await tester.pumpAndSettle();
    await _selectRecipeFromPicker(
      tester,
      'vegetable-fried-rice',
      'Vegetable Fried Rice',
    );
    await _waitForDatabase(tester, database);

    await tester.scrollUntilVisible(
      find.text('Shopping list'),
      -500,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Shopping list'));
    await tester.pumpAndSettle();

    expect(find.text('8 cups'), findsOneWidget);
    expect(find.text('4 large'), findsOneWidget);
    expect(find.text('Totals include the scaled servings for each meal.'),
        findsOneWidget);
    expect(find.byTooltip('Back to weekly plan'), findsOneWidget);

    await tester.tap(find.byTooltip('Back to weekly plan'));
    await tester.pumpAndSettle();
    expect(find.byType(ShoppingListSheet), findsNothing);
    expect(find.text('Shopping list'), findsOneWidget);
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
    await tester.ensureVisible(
      find.byTooltip('Add Breakfast recipe for Monday'),
    );
    await tester.tap(find.byTooltip('Add Breakfast recipe for Monday'));
    await tester.pumpAndSettle();
    await _selectRecipeFromPicker(
      tester,
      'vegetable-fried-rice',
      'Vegetable Fried Rice',
    );
    await _waitForDatabase(tester, database);
    final increaseServings =
        find.byTooltip('Increase Breakfast servings for Monday');
    await tester.ensureVisible(increaseServings);
    await tester.tap(increaseServings);
    await _waitForDatabase(tester, database);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await _pumpApp(tester, database);
    await tester.tap(find.text('My Week'));
    await tester.pumpAndSettle();

    expect(find.text('1 meals planned'), findsOneWidget);
    expect(find.text('Vegetable Fried Rice'), findsOneWidget);
    await tester.ensureVisible(find.text('1 meals planned'));
    expect(
        _servingsTextField(tester, 'Monday_breakfast_servings')
            .controller!
            .text,
        '5');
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
    expect(
        _servingsTextField(tester, 'Monday_breakfast_servings')
            .controller!
            .text,
        '4');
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

    await tester.tap(find.byKey(const ValueKey('builder-country-dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mexico').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('builder-sauce-dropdown-2')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('builder-sauce-search')),
      'Salsa Verde',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('builder-sauce-result-002-2')));
    await tester.pumpAndSettle();
    tester.testTextInput.hide();
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('builder-side-dropdown')),
      300,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey('builder-list')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('builder-side-dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mexico · Guacamole'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('builder-save-button')),
      300,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey('builder-list')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('builder-save-button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('builder-save-button')));
    await tester.runAsync(() => database.getPlannedMeals());
    await tester.pump();
    for (var attempt = 0; attempt < 3; attempt++) {
      await tester.runAsync(() => database.getPlannedMeals());
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text('1 meals planned'), findsOneWidget);
    expect(
      find.text('chicken with Salsa Verde and Guacamole'),
      findsOneWidget,
    );

    await tester.tap(find.text('Shopping list'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Custom-meal items are portion counts, not measured ingredient '
        'quantities.',
      ),
      findsOneWidget,
    );
    expect(find.text('4 portion'), findsNWidgets(4));
    expect(find.byTooltip('Back to weekly plan'), findsOneWidget);

    await tester.tap(find.byTooltip('Back to weekly plan'));
    await tester.pumpAndSettle();
    final savedMeals = await tester.runAsync(() => database.getMeals());
    final customMeal = savedMeals!.singleWhere((meal) => meal.isComposed);

    await tester.ensureVisible(
      find.byTooltip('Add Breakfast recipe for Monday'),
    );
    await tester.tap(find.byTooltip('Add Breakfast recipe for Monday'));
    await tester.pumpAndSettle();
    await _selectRecipeFromPicker(tester, customMeal.id, customMeal.name);
    await _waitForDatabase(tester, database);

    final planRows = await tester.runAsync(() => database.getPlannedMeals());
    expect(planRows, hasLength(2));
    expect(
      planRows!.any(
        (row) =>
            row['slot'] == MealSlot.breakfast.name &&
            row['meal_id'] == customMeal.id,
      ),
      isTrue,
    );
  });
}
