import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Size;

import 'package:flutter/material.dart' show TextField;
import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:meal_planner_app/main.dart';
import 'package:meal_planner_app/meal_database.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _pumpApp(
  WidgetTester tester,
  MealPlannerDatabase database,
) async {
  await tester.pumpWidget(MealPlannerApp(database: database));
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

void main() {
  late MealPlannerDatabase database;
  late Directory databaseDirectory;

  setUpAll(sqfliteFfiInit);
  setUp(() async {
    databaseDirectory =
        await Directory.systemTemp.createTemp('meal-planner-widget-test-');
    database = await MealPlannerDatabase.open(
      factory: databaseFactoryFfi,
      path: '${databaseDirectory.path}/meal_planner.db',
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
    expect(find.text('Teriyaki Chicken'), findsOneWidget);
    expect(find.text('Tomato Chickpea Bowl'), findsOneWidget);
    expect(find.text('My Week'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Vegetable Fried Rice');
    expect(find.text('Vegetable Fried Rice'), findsOneWidget);
  });

  testWidgets('shows recipe details when a recipe is selected', (tester) async {
    await _pumpApp(tester, database);
    await tester.tap(find.text('Tomato Chickpea Bowl'));
    await tester.pumpAndSettle();

    expect(find.text('Ingredients'), findsOneWidget);
    expect(find.text('Instructions'), findsOneWidget);
    expect(find.text('Cook the rice according to its package directions.'),
        findsOneWidget);
  });

  testWidgets('assigns a recipe to the week and adjusts servings',
      (tester) async {
    await _pumpApp(tester, database);
    await tester.tap(find.text('My Week'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Add Breakfast recipe for Monday'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vegetable Fried Rice'));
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
    await tester.tap(find.text('Vegetable Fried Rice'));
    await _waitForDatabase(tester, database);
    await tester.tap(find.byTooltip('Increase Breakfast servings for Monday'));
    await _waitForDatabase(tester, database);
    await tester.ensureVisible(find.text('View scaled ingredients'));
    await tester.tap(find.text('View scaled ingredients'));
    await tester.pumpAndSettle();

    expect(find.text('Ingredients for 3 servings'), findsOneWidget);
    expect(find.text('3 cups'), findsOneWidget);
    expect(find.text('1.5 large'), findsOneWidget);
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
    await tester.tap(find.text('Vegetable Fried Rice'));
    await _waitForDatabase(tester, database);
    await tester.tap(find.byTooltip('Add Lunch recipe for Monday'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vegetable Fried Rice').last);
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
    await tester.tap(find.text('Vegetable Fried Rice'));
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
}
