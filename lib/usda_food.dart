class UsdaFood {
  const UsdaFood({
    required this.fdcId,
    required this.description,
    required this.category,
    required this.dataType,
    required this.nutrients,
    required this.portions,
  });

  final int fdcId;
  final String description;
  final String? category;
  final String dataType;
  final List<UsdaNutrient> nutrients;
  final List<UsdaPortion> portions;
}

class UsdaNutrient {
  const UsdaNutrient({
    required this.number,
    required this.name,
    required this.unit,
    required this.amount,
  });

  final String? number;
  final String name;
  final String unit;
  final double? amount;
}

class UsdaPortion {
  const UsdaPortion({
    required this.amount,
    required this.unit,
    required this.modifier,
    required this.gramWeight,
  });

  final double? amount;
  final String? unit;
  final String modifier;
  final double gramWeight;
}
