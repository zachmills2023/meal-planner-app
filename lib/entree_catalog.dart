import 'dart:convert';

import 'meal.dart';

const entreePrototypeSize = 300;

List<Meal> parseEntreeShoppingPrototype(String sourceJson) {
  final decoded = jsonDecode(sourceJson);
  final root = _object(decoded, 'catalog');
  if (_integer(root, 'schemaVersion', 'catalog') != 1) {
    throw const FormatException('Unsupported entrée catalog schema version.');
  }
  if (_string(root, 'source', 'catalog') != 'entrees.md') {
    throw const FormatException('The entrée catalog has an unexpected source.');
  }
  final sourceSha256 = _string(root, 'sourceSha256', 'catalog');
  if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(sourceSha256)) {
    throw const FormatException('The entrée catalog source hash is invalid.');
  }

  final countries = _array(root['countries'], 'catalog.countries');
  const expectedCountryCount = entreePrototypeSize ~/ 3;
  if (countries.length != expectedCountryCount ||
      _integer(root, 'countryCount', 'catalog') != countries.length ||
      _integer(root, 'entreeCount', 'catalog') != entreePrototypeSize) {
    throw FormatException(
      'The shopping prototype must contain $expectedCountryCount countries '
      'and $entreePrototypeSize entrées.',
    );
  }

  final meals = <Meal>[];
  final ids = <String>{};
  for (var countryIndex = 0; countryIndex < countries.length; countryIndex++) {
    final path = 'catalog.countries[$countryIndex]';
    final country = _object(countries[countryIndex], path);
    final countryNumber = _integer(country, 'number', path);
    if (countryNumber != countryIndex + 1) {
      throw FormatException('$path has an unexpected country number.');
    }
    final countryName = _string(country, 'name', path);
    final entrees = _array(country['entrees'], '$path.entrees');
    if (entrees.length != 3) {
      throw FormatException('$path must contain exactly three entrées.');
    }

    for (var entreeIndex = 0; entreeIndex < entrees.length; entreeIndex++) {
      final entreePath = '$path.entrees[$entreeIndex]';
      final entree = _object(entrees[entreeIndex], entreePath);
      final id = _string(entree, 'id', entreePath);
      if (!ids.add(id)) {
        throw FormatException('Duplicate entrée ID: $id');
      }

      final servingsText = _string(entree, 'servings', entreePath);
      final servings = _integer(entree, 'shoppingServings', entreePath);
      if (int.tryParse(servingsText) != servings || servings < 1) {
        throw FormatException('$entreePath has an invalid shopping yield.');
      }

      final sourceIngredients = _stringList(
        entree['ingredients'],
        '$entreePath.ingredients',
      );
      final shoppingIngredients = _array(
        entree['shoppingIngredients'],
        '$entreePath.shoppingIngredients',
      );
      if (sourceIngredients.isEmpty ||
          sourceIngredients.length != shoppingIngredients.length) {
        throw FormatException(
          '$entreePath must preserve every source ingredient for shopping.',
        );
      }

      final ingredients = <Ingredient>[];
      for (var ingredientIndex = 0;
          ingredientIndex < shoppingIngredients.length;
          ingredientIndex++) {
        final ingredientPath =
            '$entreePath.shoppingIngredients[$ingredientIndex]';
        final shoppingIngredient =
            _object(shoppingIngredients[ingredientIndex], ingredientPath);
        final sourceText =
            _string(shoppingIngredient, 'sourceText', ingredientPath);
        if (sourceText != sourceIngredients[ingredientIndex]) {
          throw FormatException(
            '$ingredientPath does not match the source ingredient text.',
          );
        }

        final kindText = _string(shoppingIngredient, 'kind', ingredientPath);
        if (!IngredientKind.values.any((kind) => kind.name == kindText)) {
          throw FormatException('$ingredientPath has an unknown item kind.');
        }
        final quantityValue = shoppingIngredient['quantity'];
        if (quantityValue is! num || quantityValue <= 0) {
          throw FormatException('$ingredientPath has an invalid quantity.');
        }

        ingredients.add(
          Ingredient(
            name: _string(shoppingIngredient, 'name', ingredientPath),
            quantity: quantityValue.toDouble(),
            unit: _string(shoppingIngredient, 'unit', ingredientPath),
            sourceText: sourceText,
            kind: IngredientKind.values.byName(kindText),
            optional: _boolean(shoppingIngredient, 'optional', ingredientPath),
            scaleWithServings: _boolean(
              shoppingIngredient,
              'scaleWithServings',
              ingredientPath,
            ),
          ),
        );
      }

      final instructions = _stringList(
        entree['instructions'],
        '$entreePath.instructions',
      );
      if (instructions.isEmpty) {
        throw FormatException('$entreePath has no instructions.');
      }

      meals.add(
        Meal(
          id: id,
          name: _string(entree, 'name', entreePath),
          description: _string(entree, 'description', entreePath),
          prepMinutes: null,
          servings: servings,
          ingredients: ingredients,
          instructions: instructions,
          entreeDetails: EntreeDetails(
            countryNumber: countryNumber,
            country: countryName,
            servingsText: servingsText,
            prepTime: _string(entree, 'prepTime', entreePath),
            cookTime: _string(entree, 'cookTime', entreePath),
            foodSafety: _string(entree, 'foodSafety', entreePath),
            sources: _string(entree, 'sources', entreePath),
            review: _string(entree, 'review', entreePath),
            sourceIngredients: sourceIngredients,
          ),
        ),
      );
    }
  }

  if (meals.length != entreePrototypeSize) {
    throw const FormatException(
      'The entrée shopping prototype must contain $entreePrototypeSize unique recipes.',
    );
  }
  return List.unmodifiable(meals);
}

Map<String, dynamic> _object(Object? value, String path) {
  if (value is! Map) {
    throw FormatException('$path must be an object.');
  }
  return value.cast<String, dynamic>();
}

List<Object?> _array(Object? value, String path) {
  if (value is! List) {
    throw FormatException('$path must be a list.');
  }
  return value;
}

String _string(Map<String, dynamic> value, String key, String path) {
  final result = value[key];
  if (result is! String || result.trim().isEmpty) {
    throw FormatException('$path.$key must be a non-empty string.');
  }
  return result;
}

int _integer(Map<String, dynamic> value, String key, String path) {
  final result = value[key];
  if (result is! int) {
    throw FormatException('$path.$key must be an integer.');
  }
  return result;
}

bool _boolean(Map<String, dynamic> value, String key, String path) {
  final result = value[key];
  if (result is! bool) {
    throw FormatException('$path.$key must be a boolean.');
  }
  return result;
}

List<String> _stringList(Object? value, String path) {
  final items = _array(value, path);
  if (items.any((item) => item is! String || item.trim().isEmpty)) {
    throw FormatException('$path must contain non-empty strings.');
  }
  return items.cast<String>();
}
