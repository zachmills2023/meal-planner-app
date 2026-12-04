enum IngredientKind { food, pantry, supply }

class Ingredient {
  const Ingredient({
    required this.name,
    required this.quantity,
    required this.unit,
    this.sourceText,
    this.kind = IngredientKind.food,
    this.optional = false,
    this.scaleWithServings = true,
  });

  final String name;
  final double quantity;
  final String unit;
  final String? sourceText;
  final IngredientKind kind;
  final bool optional;
  final bool scaleWithServings;

  double quantityForServings({
    required int originalServings,
    required int desiredServings,
  }) {
    if (!scaleWithServings) {
      return quantity;
    }
    return quantity * desiredServings / originalServings;
  }
}

class EntreeDetails {
  EntreeDetails({
    required this.countryNumber,
    required this.country,
    required this.servingsText,
    required this.prepTime,
    required this.cookTime,
    required this.foodSafety,
    required this.sources,
    required this.review,
    required List<String> sourceIngredients,
  }) : sourceIngredients = List.unmodifiable(sourceIngredients);

  final int countryNumber;
  final String country;
  final String servingsText;
  final String prepTime;
  final String cookTime;
  final String foodSafety;
  final String sources;
  final String review;
  final List<String> sourceIngredients;

  String get reviewStatus => review.split(' — ').first.trim();

  String? get reviewNote {
    final separator = review.indexOf(' — ');
    if (separator < 0) {
      return null;
    }
    return review.substring(separator + 3).trim();
  }
}

class Meal {
  Meal({
    required this.id,
    required this.name,
    required this.description,
    required this.prepMinutes,
    required this.servings,
    required List<Ingredient> ingredients,
    required List<String> instructions,
    this.composition,
    this.entreeDetails,
  })  : ingredients = List.unmodifiable(ingredients),
        instructions = List.unmodifiable(instructions);

  final String id;
  final String name;
  final String description;
  final int? prepMinutes;
  final int servings;
  final List<Ingredient> ingredients;
  final List<String> instructions;
  final MealComposition? composition;
  final EntreeDetails? entreeDetails;

  bool get isComposed => composition != null;
  bool get isEntree => entreeDetails != null;
}

class MealComposition {
  const MealComposition({
    required this.countryNumber,
    required this.country,
    required this.sauceId,
    required this.sauceName,
    required this.sauceDescription,
    required this.protein,
    required this.carbohydrate,
    required this.vegetable,
    this.sideCountryNumber,
    this.sideCountry,
    this.sideId,
    this.sideName,
    this.sideDescription,
  });

  final int countryNumber;
  final String country;
  final String sauceId;
  final String sauceName;
  final String sauceDescription;
  final String protein;
  final String carbohydrate;
  final String? vegetable;
  final int? sideCountryNumber;
  final String? sideCountry;
  final String? sideId;
  final String? sideName;
  final String? sideDescription;

  String get mealId {
    final components = [
      'custom',
      countryNumber.toString().padLeft(3, '0'),
      sauceId,
      protein,
      carbohydrate,
      vegetable ?? 'no-vegetable',
    ];
    if (sideId != null) {
      components.add(sideId!);
    }
    return components.map(_slug).join(':');
  }
}

String _slug(String value) {
  return value
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-|-$'), '');
}

Meal mealFromComposition(MealComposition composition) {
  final components = [
    composition.protein,
    composition.carbohydrate,
    if (composition.vegetable != null) composition.vegetable!,
  ];
  final sideDescription = composition.sideDescription;
  return Meal(
    id: composition.mealId,
    name: '${composition.protein} with ${composition.sauceName}'
        '${composition.sideName == null ? '' : ' and ${composition.sideName}'}',
    description: 'Custom meal idea with ${components.join(', ')}. '
        '${composition.sauceDescription}'
        '${sideDescription == null ? '' : ' Side or appetizer: $sideDescription'} '
        'Component amounts are portions, not measured recipe quantities.',
    prepMinutes: null,
    servings: 1,
    composition: composition,
    ingredients: [
      Ingredient(name: composition.sauceName, quantity: 1, unit: 'portion'),
      Ingredient(name: composition.protein, quantity: 1, unit: 'portion'),
      Ingredient(
        name: composition.carbohydrate,
        quantity: 1,
        unit: 'portion',
      ),
      if (composition.vegetable != null)
        Ingredient(name: composition.vegetable!, quantity: 1, unit: 'portion'),
      if (composition.sideName != null)
        Ingredient(name: composition.sideName!, quantity: 1, unit: 'portion'),
    ],
    instructions: [
      'Use the sauce guide description as inspiration; it is not a measured '
          'sauce recipe.',
      'Prepare the selected protein using your preferred cooking method and '
          'follow food-safety guidance.',
      'Prepare the selected carbohydrate and vegetable separately, then serve '
          'with the sauce and protein.',
      if (composition.sideName != null)
        'Serve with ${composition.sideName}, following its preparation '
            'guidance.',
    ],
  );
}

class PlannedMeal {
  const PlannedMeal({required this.meal, required this.servings});

  final Meal meal;
  final int servings;

  double scaledQuantity(Ingredient ingredient) {
    return ingredient.quantityForServings(
      originalServings: meal.servings,
      desiredServings: servings,
    );
  }
}

class ShoppingListItem {
  ShoppingListItem({
    required this.name,
    required this.quantity,
    required this.unit,
    this.kind = IngredientKind.food,
    this.optional = false,
    List<String> sourceTexts = const [],
  }) : sourceTexts = List.unmodifiable(sourceTexts);

  final String name;
  final double quantity;
  final String unit;
  final IngredientKind kind;
  final bool optional;
  final List<String> sourceTexts;
}

List<ShoppingListItem> buildShoppingList(
  Iterable<PlannedMeal> plannedMeals,
) {
  final items = <String, ShoppingListItem>{};

  for (final plannedMeal in plannedMeals) {
    for (final ingredient in plannedMeal.meal.ingredients) {
      final normalizedName = ingredient.name.trim().toLowerCase();
      final normalizedUnit = ingredient.unit.trim().toLowerCase();
      final key = '${ingredient.kind.name}\u0000${ingredient.optional}\u0000'
          '$normalizedName\u0000$normalizedUnit';
      final existing = items[key];
      final sourceTexts = existing?.sourceTexts ?? const <String>[];
      final sourceText = ingredient.sourceText;
      items[key] = ShoppingListItem(
        name: existing?.name ?? ingredient.name.trim(),
        quantity:
            (existing?.quantity ?? 0) + plannedMeal.scaledQuantity(ingredient),
        unit: existing?.unit ?? ingredient.unit.trim(),
        kind: ingredient.kind,
        optional: ingredient.optional,
        sourceTexts: [
          ...sourceTexts,
          if (sourceText != null && !sourceTexts.contains(sourceText))
            sourceText,
        ],
      );
    }
  }

  final result = items.values.toList()
    ..sort((first, second) {
      final kindOrder = first.kind.index.compareTo(second.kind.index);
      if (kindOrder != 0) {
        return kindOrder;
      }
      final nameOrder =
          first.name.toLowerCase().compareTo(second.name.toLowerCase());
      return nameOrder != 0
          ? nameOrder
          : first.unit.toLowerCase().compareTo(second.unit.toLowerCase());
    });
  return List.unmodifiable(result);
}

final sampleMeals = List<Meal>.unmodifiable([
  Meal(
    id: 'tomato-chickpea-bowl',
    name: 'Tomato Chickpea Bowl',
    description: 'A quick, filling bowl with greens and rice.',
    prepMinutes: 18,
    servings: 2,
    ingredients: [
      const Ingredient(name: 'chickpeas', quantity: 1, unit: 'can'),
      const Ingredient(name: 'tomato', quantity: 1, unit: 'medium'),
      const Ingredient(name: 'spinach', quantity: 2, unit: 'cups'),
      const Ingredient(name: 'rice', quantity: 1, unit: 'cup'),
    ],
    instructions: [
      'Cook the rice according to its package directions.',
      'Warm the chickpeas and chopped tomato in a pan.',
      'Stir in the spinach until wilted, then serve over rice.',
    ],
  ),
  Meal(
    id: 'vegetable-fried-rice',
    name: 'Vegetable Fried Rice',
    description: 'A simple way to use leftover rice and vegetables.',
    prepMinutes: 15,
    servings: 2,
    ingredients: [
      const Ingredient(name: 'rice', quantity: 2, unit: 'cups'),
      const Ingredient(name: 'egg', quantity: 1, unit: 'large'),
      const Ingredient(name: 'carrot', quantity: 1, unit: 'medium'),
      const Ingredient(name: 'soy sauce', quantity: 1, unit: 'tablespoon'),
    ],
    instructions: [
      'Dice the carrot and cook it in a lightly oiled pan until tender.',
      'Add the egg and scramble until fully cooked.',
      'Stir in the rice and soy sauce; cook until hot.',
    ],
  ),
  Meal(
    id: 'tomato-spinach-pasta',
    name: 'Tomato Spinach Pasta',
    description: 'Pasta tossed with tomato, spinach, and parmesan.',
    prepMinutes: 20,
    servings: 2,
    ingredients: [
      const Ingredient(name: 'pasta', quantity: 180, unit: 'grams'),
      const Ingredient(name: 'tomato', quantity: 1, unit: 'cup, chopped'),
      const Ingredient(name: 'spinach', quantity: 2, unit: 'cups'),
      const Ingredient(name: 'parmesan', quantity: 2, unit: 'tablespoons'),
    ],
    instructions: [
      'Cook the pasta according to its package directions.',
      'Warm the chopped tomato in a pan, then add the spinach.',
      'Toss the sauce with the drained pasta and top with parmesan.',
    ],
  ),
  Meal(
    id: 'teriyaki-chicken',
    name: 'Teriyaki Chicken',
    description:
        'Chicken with julienned onion in a sweet-savory, equal-parts sauce.',
    prepMinutes: 25,
    servings: 2,
    ingredients: [
      const Ingredient(name: 'chicken', quantity: 10, unit: 'ounces'),
      const Ingredient(name: 'sugar', quantity: 1, unit: 'tablespoon'),
      const Ingredient(name: 'mirin', quantity: 1, unit: 'tablespoon'),
      const Ingredient(name: 'soy sauce', quantity: 1, unit: 'tablespoon'),
      const Ingredient(name: 'rice wine', quantity: 1, unit: 'tablespoon'),
      const Ingredient(
        name: 'fresh garlic',
        quantity: 2,
        unit: 'cloves, minced',
      ),
      const Ingredient(name: 'onion', quantity: 1, unit: 'medium, julienned'),
      const Ingredient(
        name: 'neutral oil',
        quantity: 1,
        unit: 'teaspoon',
      ),
    ],
    instructions: [
      'Whisk together the sugar, mirin, soy sauce, and rice wine.',
      'Cut the chicken into bite-sized pieces. Heat the oil in a pan over '
          'medium-high heat, then add the chicken and cook until browned and '
          'cooked through to 165 F.',
      'Add the julienned onion and cook until it begins to soften. Stir in the '
          'minced fresh garlic and cook for about 30 seconds.',
      'Pour in the sauce and simmer, stirring, about 2 minutes or until '
          'thickened and coats the chicken and onion.',
    ],
  ),
]);
