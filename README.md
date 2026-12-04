# Meal Planner App

This Flutter/Dart app targets Android and iOS; Linux desktop is enabled as a
development convenience. The current UI has a searchable recipe browser,
recipe details, a Plan Meal tab, and a weekly planner for breakfast, lunch,
and dinner across seven days. Plan Meal opens the custom meal builder directly:
users search the full sauce catalog by name or country, choose an entrée and
carb, optionally add a vegetable and one side or appetizer, and select a
calendar slot. Choosing a sauce also updates the selected country. The side
catalog is currently an empty placeholder pending curation. Saved custom meals
can also be selected from the weekly planner. The recipe browser and weekly
planner include a 300-entry entrée shopping catalog; multi-recipe restaurant
menus are not implemented yet.
Users can assign, change, or remove a recipe, adjust planned servings, view
scaled ingredients, and open a combined shopping list for the week. The weekly
planner lets users set a persistent default serving count for newly planned
meals while retaining per-meal serving edits. Recipe details, scaled
ingredients, and the shopping list have visible back controls. The app
defaults to its dark theme on all targets, including Linux.
Recipes and the weekly plan are stored in a local SQLite database. Four sample
recipes and the 300-entry entrée catalog seed a relational catalog with
separate ingredient and instruction records. Entrée ingredient text, review
notes, food-safety notes, sources, and shopping metadata are preserved. Three
entrées are marked complete; the other 297 are drafts needing kitchen
validation. Their parsed shopping quantities are a prototype and should be
checked against the preserved source ingredient text. Existing weekly plans
saved by the earlier prototype are
migrated from shared preferences the first time the database-backed planner
opens. The recipe ID rename for Teriyaki Chicken is also migrated without
losing its ingredients, instructions, or existing weekly-plan assignments. The
user has confirmed the app runs on Linux desktop and an Android emulator. iOS
has not been tested.

The app also includes a custom meal builder backed by a project-provided sauce
guide with 100 countries and at least three sauce ideas per country. Users can
search sauces across the catalog by sauce name or country; selecting one updates
the country field. They choose an entrée and carb, optionally a vegetable and
one side or appetizer, then save the composed meal into a weekly planner slot.
Side choices are loaded from `data/side_catalog.json`; its versioned schema
stores numbered countries and sides with unique IDs, names, and descriptions,
and its declared country and side counts must match. The guide and side catalog
are idea sources, not verified or exhaustive culinary references, and the
composed meals are not complete measured recipes. Their selected components are
tracked as portions, so shopping-list quantities for them are portion counts
rather than measured ingredient amounts; no nutrition estimates are produced
for these custom meals.

The app also bundles a USDA FoodData Central Foundation Foods snapshot. On
startup, it loads the JSON asset and imports its 363 valid food records,
nutrients, and household portions into separate SQLite tables when those
tables are empty; 32 empty entries in the supplied dataset are skipped. The
database supports searching foods by description and retrieving a food's
nutrients and portions. This is data-layer support only: there is no USDA
browser in the UI yet, and recipe-ingredient matching, supported unit
conversions, and recipe nutrition estimates remain unimplemented. USDA
FoodData Central is credited as the source. No paid API or AI model is used.

The project owner reports that the OpenRecipes dataset license is verified for
prototype use (CC BY 3.0). The local `recipeItems.json` dump has 173,278 JSONL
records and is about 141.7 MB; it is not bundled as an app asset. The generated
20-entry pilot queue is for human review only: just one selected record has
directions in the dataset, and no candidate is approved. Verify each linked
recipe's provenance and reuse rights, and review or supply complete directions
and structured ingredients before importing any candidate into SQLite.

## Project files

- `pubspec.yaml` tells Flutter the app's package name, Dart version range, and
  dependencies. SQLite is used for the recipe catalog and weekly plan;
  `shared_preferences` remains only to migrate plans created by the earlier
  prototype.
- `lib/main.dart` starts the app and builds its navigation, recipe browser,
  recipe details, and database-backed weekly planner. `main()` loads the USDA,
  sauce, and 300-entry entrée catalog assets before opening the
  database.
- `lib/meal_database.dart` creates the SQLite schema, seeds the initial sample
  catalog, persists entrée review and shopping metadata, imports the bundled
  USDA dataset when the USDA tables are empty, and provides recipe, USDA food,
  and weekly-plan queries.
- `lib/meal.dart` defines `Meal` recipes, structured `Ingredient` quantities
  and units, entrée metadata, custom meal compositions, planned servings,
  shopping-list aggregation, and sample recipes.
- `lib/entree_catalog.dart` validates and parses the shopping-prototype JSON,
  retaining original ingredient text alongside the prototype's parsed
  quantities.
- `lib/sauce_catalog.dart` parses the bundled country and sauce guide.
- `lib/side_catalog.dart` parses the optional side and appetizer catalog.
- `data/sauce_catalog.json` contains the generated catalog of 100 countries
  and 302 sauce ideas, derived from the project-provided `sauces.md` guide.
- `data/side_catalog.json` is the currently empty, versioned placeholder for
  curated side and appetizer choices.
- `tool/generate_sauce_catalog.py` regenerates that JSON asset from a supplied
  copy of `sauces.md`.
- `data/entree_catalog.json` is the bundled catalog of 300 entrées across
  100 countries. It includes original recipe text, `shoppingServings`, and
  structured `shoppingIngredients`. Opening an existing database adds missing
  recipe IDs and preserves saved weekly plans.
- `data/entree_shopping_prototype_31_to_80.json` contains the next 50
  shopping-reviewed entries 31–80 as a standalone export.
  Generate the new export with
  `python3 meal_planner_app/tool/generate_entree_catalog.py entrees.md --shopping-prototype-next-50`.
- `data/entree_shopping_prototype_81_to_100.json` contains 20 more
  shopping-reviewed entries. Generate it with
  `python3 meal_planner_app/tool/generate_entree_catalog.py entrees.md --shopping-prototype-81-to-100`.
- `data/entree_shopping_prototype_101_to_150.json` contains the next 50
  shopping-reviewed entries. Generate it with
  `python3 meal_planner_app/tool/generate_entree_catalog.py entrees.md --shopping-prototype-101-to-150`.
- `data/entree_shopping_prototype_154_to_203.json` contains the 50
  shopping-reviewed entries after the Bulgaria checkpoint. From the workspace
  directory containing both repositories, generate it with
  `python3 meal_planner_app/tool/generate_entree_catalog.py meal-planner-private/entrees.md --shopping-prototype-154-to-203`.
- `data/entree_shopping_prototype_204_to_253.json` contains the next 50
  shopping-reviewed entries. From the workspace above both repositories, run
  `python3 meal_planner_app/tool/generate_entree_catalog.py meal-planner-private/entrees.md --shopping-prototype-204-to-253`.
- `data/entree_shopping_prototype_254_to_300.json` contains the final 47
  shopping-reviewed entries. From the workspace above both repositories, run
  `python3 meal_planner_app/tool/generate_entree_catalog.py meal-planner-private/entrees.md --shopping-prototype-254-to-300`.
- Regenerate the bundled entrée asset from the workspace containing both repositories with
  `python3 meal_planner_app/tool/generate_entree_catalog.py meal-planner-private/entrees.md`. The generator also retains the smaller prototype exports.
- `tool/generate_openrecipes_pilot.py` creates a review-only candidate queue
  from the local OpenRecipes JSONL dump; it does not add recipes to the app.
- `tool/openrecipes-pilot-review.json` contains the first 20 pilot candidates,
  their source links, raw ingredient lines, and pending review states. It is
  not a Flutter asset.
- `tool/test_generate_openrecipes_pilot.py` tests the candidate selection and
  review-queue generation.
- `lib/usda_food.dart` defines USDA food, nutrient, and household portion
  records.
- `data/FoodData_Recipe.json` contains the bundled USDA Foundation Foods
  snapshot (about 6.7 MB). USDA requests source credit; suggested citation:
  U.S. Department of Agriculture, Agricultural Research Service. FoodData
  Central. <https://fdc.nal.usda.gov/>.
- `lib/meal_suggester.dart` contains the recommendation rule. It ranks meals
  with more selected ingredients first, then uses shorter preparation time to
  break ties. This is ordinary, explainable app logic, not generative AI; it is
  not connected to the current UI.
- `test/meal_test.dart` checks sample recipe completeness, scaling, shopping
  list aggregation, and immutable lists.
- `test/meal_suggester_test.dart` checks the recommendation rule with a few
  examples.
- `test/meal_database_test.dart` verifies catalog seeding and that weekly plans
  survive closing and reopening the SQLite database, including entrée
  metadata.
- `test/entree_catalog_test.dart` verifies prototype parsing, source ingredient
  preservation, review states, and shopping-item behavior.
- `test/usda_database_test.dart` verifies importing and searching the USDA
  foods, preserving nutrient amounts and serving portions, and idempotent
  imports, including null nutrient amounts.
- `test/custom_meal_test.dart` verifies the sauce catalog, composition
  persistence, and portion-based shopping-list scaling.
- `test/widget_test.dart` checks the recipe browser, entrée details and review
  status, entrée planning and shopping, scaled ingredients, shopping-list UI,
  and restoring the plan in a newly created app widget, along with building
  and saving a custom meal.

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
3. Match recipe ingredients to appropriate USDA foods, implement only
   supported unit conversions, and add tested, clearly labeled nutrition
   estimates. The USDA records are available in SQLite but are not yet shown
   or used by the UI.
