# Meal Planner App

This Flutter/Dart app targets Android and iOS; Linux desktop is enabled as a
development convenience. The current UI has a searchable recipe browser,
recipe details, and a weekly planner for breakfast, lunch, and dinner across
seven days. Users can assign, change, or remove a recipe, adjust planned
servings, view scaled ingredients, and open a combined shopping list for the
week. Recipes and the weekly plan are stored in a local SQLite database. The
four sample recipes seed a relational catalog with separate ingredient and
instruction records. Existing weekly plans saved by the earlier prototype are
migrated from shared preferences the first time the database-backed planner
opens. The recipe ID rename for Teriyaki Chicken is also migrated without
losing its ingredients, instructions, or existing weekly-plan assignments. The
user has confirmed the app runs on Linux desktop and an Android emulator. iOS
has not been tested.

There is no nutrition database or paid API/AI model.

## Project files

- `pubspec.yaml` tells Flutter the app's package name, Dart version range, and
  dependencies. SQLite is used for the recipe catalog and weekly plan;
  `shared_preferences` remains only to migrate plans created by the earlier
  prototype.
- `lib/main.dart` starts the app and builds its navigation, recipe browser,
  recipe details, and database-backed weekly planner. `main()` opens the
  database before showing the app.
- `lib/meal_database.dart` creates the SQLite schema, seeds the initial sample
  catalog, and provides recipe and weekly-plan queries.
- `lib/meal.dart` defines `Meal` recipes, structured `Ingredient` quantities
  and units, planned servings, shopping-list aggregation, and sample recipes.
- `lib/meal_suggester.dart` contains the recommendation rule. It ranks meals
  with more selected ingredients first, then uses shorter preparation time to
  break ties. This is ordinary, explainable app logic, not generative AI; it is
  not connected to the current UI.
- `test/meal_test.dart` checks sample recipe completeness, scaling, shopping
  list aggregation, and immutable lists.
- `test/meal_suggester_test.dart` checks the recommendation rule with a few
  examples.
- `test/meal_database_test.dart` verifies catalog seeding and that weekly plans
  survive closing and reopening the SQLite database.
- `test/widget_test.dart` checks the recipe browser, recipe details, weekly
  planning, scaled ingredients, shopping list UI, and restoring the plan in a
  newly created app widget.

## Get it running

Install the Flutter SDK and follow the setup instructions for your target:

- Flutter SDK: <https://docs.flutter.dev/get-started/install>
- Linux desktop dependencies: <https://docs.flutter.dev/platform-integration/linux/setup>
- Android development: <https://docs.flutter.dev/platform-integration/android/setup>

Open this folder (the one containing `pubspec.yaml`) as the Flutter project in
Android Studio. Enable the Flutter and Dart plugins, and set Android Studio's
Flutter SDK path to the installed Flutter SDK directory (not its `bin`
subdirectory). The Android module is in `android/`.

If the Linux runner is missing, enable it once from this folder:

```sh
flutter create --platforms=linux .
```

Then fetch dependencies and run the tests:

```sh
flutter pub get
flutter test
```

Run on Linux desktop:

```sh
flutter run -d linux
```

Run on an Android emulator or connected device:

```sh
flutter devices
flutter run -d <device-id>
```

The app uses shared Dart and Flutter code across targets. The Android and iOS
platform folders are already present. iOS builds and device/simulator testing
require macOS and Xcode; macOS desktop support can be considered later.

If the `flutter` command is not recognized, Flutter is not installed or is not
on your `PATH`. The source files can still be read and edited, but the app and
tests cannot run until the SDK is available.

## Meal suggestion code

`lib/meal_suggester.dart` ranks meals by the number of selected ingredients,
then by shorter preparation time. It is ordinary, explainable app logic, not
generative AI. The current UI does not use this code yet.

## Suggested next steps

1. Replace the small seeded sample catalog with a substantial catalog whose
   source and license permit the intended project use.
2. Add explicit dietary/allergy filters, then connect the rule-based
   recommender to the UI.
3. Add nutrition estimates.
