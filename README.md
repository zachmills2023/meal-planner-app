# Meal Planner App Starter

This folder contains a Flutter app written in Dart, intended to share its
application code across Linux desktop and mobile. The current screen is a
"Hello, world!" example built with Flutter's built-in widgets. The sample meal
data and suggestion logic are also here for you to explore as you expand the
app. There is no paid API, AI model, database, or extra package.

## Project files

- `pubspec.yaml` tells Flutter the app's package name, Dart version range, and
  dependencies. For now, Flutter itself is the only dependency.
- `lib/main.dart` starts the app and builds the Hello World screen. `main()` is
  the entry point; `HelloWorldApp` describes the screen as Flutter widgets.
- `lib/meal.dart` defines `Meal` recipes, structured `Ingredient` quantities
  and units, serving counts, preparation steps, and sample recipes.
- `lib/meal_suggester.dart` contains the recommendation rule. It ranks meals
  with more selected ingredients first, then uses shorter preparation time to
  break ties. This is ordinary, explainable app logic, not generative AI.
- `test/meal_test.dart` checks sample recipe completeness and immutable lists.
- `test/meal_suggester_test.dart` checks the recommendation rule with a few
  examples.
- `test/widget_test.dart` checks that the app displays "Hello, world!".

## Get it running

Install the Flutter SDK and follow the setup instructions for your target:

- Flutter SDK: <https://docs.flutter.dev/get-started/install>
- Linux desktop dependencies: <https://docs.flutter.dev/platform-integration/linux/setup>
- Android development: <https://docs.flutter.dev/platform-integration/android/setup>

From this folder, enable the Linux desktop runner (one time):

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
generative AI. The current Hello World screen does not use this code yet.

## Suggested next steps

1. Replace the Hello World screen with recipe browsing and detail views.
2. Add dietary preferences and explicit filters before considering them in
   recommendations.
3. Decide how to save a weekly plan; keep storage local unless the project
   later needs accounts or syncing.
