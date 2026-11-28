import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'entree_catalog.dart';
import 'meal.dart';
import 'meal_database.dart';
import 'sauce_catalog.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final usdaDatasetJson =
      await rootBundle.loadString('data/FoodData_Recipe.json');
  final sauceCatalogJson =
      await rootBundle.loadString('data/sauce_catalog.json');
  final entreeCatalogJson =
      await rootBundle.loadString('data/entree_shopping_prototype_30.json');
  final entreeMeals = parseEntreeShoppingPrototype(entreeCatalogJson);
  final database = await MealPlannerDatabase.open(
    catalogSeeds: [...sampleMeals, ...entreeMeals],
    usdaDatasetJson: usdaDatasetJson,
  );
  runApp(
    MealPlannerApp(
      database: database,
      sauceCatalog: parseSauceCatalog(sauceCatalogJson),
    ),
  );
}

class MealPlannerApp extends StatelessWidget {
  const MealPlannerApp({
    required this.database,
    required this.sauceCatalog,
    super.key,
  });

  final MealPlannerDatabase database;
  final List<CountrySauce> sauceCatalog;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Meal Planner',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF527A5A),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF527A5A),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      themeMode: ThemeMode.dark,
      home: MealPlannerHome(
        database: database,
        sauceCatalog: sauceCatalog,
      ),
    );
  }
}

class MealPlannerHome extends StatefulWidget {
  const MealPlannerHome({
    required this.database,
    required this.sauceCatalog,
    super.key,
  });

  final MealPlannerDatabase database;
  final List<CountrySauce> sauceCatalog;

  @override
  State<MealPlannerHome> createState() => _MealPlannerHomeState();
}

class _MealPlannerHomeState extends State<MealPlannerHome> {
  int _selectedTab = 0;
  int _plannerRefreshKey = 0;
  List<Meal> _meals = const [];
  bool _isLoading = true;
  Object? _loadError;

  @override
  void initState() {
    super.initState();
    _loadMeals();
  }

  Future<void> _loadMeals() async {
    try {
      final meals = await widget.database.getMeals();
      if (mounted) {
        setState(() {
          _meals = meals;
          _isLoading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _loadError = error;
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final titles = ['Recipes', 'Plan Meal', 'My Week'];

    if (_isLoading || _loadError != null) {
      return Scaffold(
        appBar: AppBar(title: Text(titles[_selectedTab])),
        body: Center(
          child: _isLoading
              ? const CircularProgressIndicator()
              : Text('Could not load recipes: $_loadError'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(titles[_selectedTab])),
      body: IndexedStack(
        index: _selectedTab,
        children: [
          RecipeBrowserPage(meals: _meals),
          PlanMealPage(
            database: widget.database,
            sauceCatalog: widget.sauceCatalog,
            onMealSaved: _onComposedMealSaved,
          ),
          WeeklyPlannerPage(
            key: ValueKey(_plannerRefreshKey),
            database: widget.database,
            meals: _meals,
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedTab,
        onDestinationSelected: (index) {
          setState(() => _selectedTab = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.restaurant_menu),
            label: 'Recipes',
          ),
          NavigationDestination(
            icon: Icon(Icons.restaurant),
            label: 'Plan Meal',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month),
            label: 'My Week',
          ),
        ],
      ),
    );
  }

  void _onComposedMealSaved(Meal meal) {
    setState(() {
      final index = _meals.indexWhere((existing) => existing.id == meal.id);
      if (index == -1) {
        _meals = List.unmodifiable([..._meals, meal]);
      } else {
        _meals = List.unmodifiable([
          for (var i = 0; i < _meals.length; i++) i == index ? meal : _meals[i],
        ]);
      }
      _plannerRefreshKey++;
      _selectedTab = 2;
    });
  }
}

enum _MealPlanningMode { choose, quick, restaurant }

class PlanMealPage extends StatefulWidget {
  const PlanMealPage({
    required this.database,
    required this.sauceCatalog,
    required this.onMealSaved,
    super.key,
  });

  final MealPlannerDatabase database;
  final List<CountrySauce> sauceCatalog;
  final ValueChanged<Meal> onMealSaved;

  @override
  State<PlanMealPage> createState() => _PlanMealPageState();
}

class _PlanMealPageState extends State<PlanMealPage> {
  _MealPlanningMode _mode = _MealPlanningMode.choose;

  @override
  Widget build(BuildContext context) {
    return switch (_mode) {
      _MealPlanningMode.choose => _buildModeChoices(context),
      _MealPlanningMode.quick => Column(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const ValueKey('quick-meal-back-button'),
                onPressed: () {
                  setState(() => _mode = _MealPlanningMode.choose);
                },
                icon: const Icon(Icons.arrow_back),
                label: const Text('Back to meal options'),
              ),
            ),
            Expanded(
              child: MealBuilderPage(
                database: widget.database,
                sauceCatalog: widget.sauceCatalog,
                onMealSaved: widget.onMealSaved,
              ),
            ),
          ],
        ),
      _MealPlanningMode.restaurant => _buildRestaurantStyle(context),
    };
  }

  Widget _buildModeChoices(BuildContext context) {
    return ListView(
      key: const ValueKey('plan-meal-choices'),
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'How would you like to plan?',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        const Text(
            'Choose a quick custom meal or plan a restaurant-style menu.'),
        const SizedBox(height: 16),
        Card(
          child: ListTile(
            key: const ValueKey('quick-meal-option'),
            leading: const Icon(Icons.bolt),
            title: const Text('Quick meal'),
            subtitle: const Text(
              'Choose a sauce, protein, carbohydrate, and optional vegetable.',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              setState(() => _mode = _MealPlanningMode.quick);
            },
          ),
        ),
        Card(
          child: ListTile(
            key: const ValueKey('restaurant-style-option'),
            leading: const Icon(Icons.restaurant_menu),
            title: const Text('Restaurant-style menu'),
            subtitle: const Text(
              'Plan an entrée with optional appetizers, sides, and sauces.',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              setState(() => _mode = _MealPlanningMode.restaurant);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildRestaurantStyle(BuildContext context) {
    return ListView(
      key: const ValueKey('restaurant-style-intro'),
      padding: const EdgeInsets.all(16),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const ValueKey('restaurant-style-back-button'),
            onPressed: () {
              setState(() => _mode = _MealPlanningMode.choose);
            },
            icon: const Icon(Icons.arrow_back),
            label: const Text('Back to meal options'),
          ),
        ),
        Text(
          'Restaurant-style menu',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        const Text(
          'The recipe browser and weekly planner now include a 30-entrée '
          'prototype. Most entries still need kitchen validation. Planning '
          'multi-recipe menus with sides and sauces is not available yet.',
        ),
      ],
    );
  }
}

class RecipeBrowserPage extends StatefulWidget {
  const RecipeBrowserPage({required this.meals, super.key});

  final List<Meal> meals;

  @override
  State<RecipeBrowserPage> createState() => _RecipeBrowserPageState();
}

class _RecipeBrowserPageState extends State<RecipeBrowserPage> {
  String _searchText = '';

  @override
  Widget build(BuildContext context) {
    final meals = widget.meals.where((meal) {
      final entree = meal.entreeDetails;
      return meal.name.toLowerCase().contains(_searchText) ||
          (entree?.country.toLowerCase().contains(_searchText) ?? false);
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Find something good to make.',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 16),
        TextField(
          decoration: const InputDecoration(
            labelText: 'Search recipes',
            prefixIcon: Icon(Icons.search),
            border: OutlineInputBorder(),
          ),
          onChanged: (value) {
            setState(() => _searchText = value.trim().toLowerCase());
          },
        ),
        const SizedBox(height: 16),
        for (final meal in meals)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: RecipeCard(
              meal: meal,
              onTap: () => _showRecipeDetails(context, meal),
            ),
          ),
        if (meals.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(child: Text('No recipes match that search.')),
          ),
      ],
    );
  }

  void _showRecipeDetails(BuildContext context, Meal meal) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => RecipeDetailsSheet(meal: meal),
    );
  }
}

class MealBuilderPage extends StatefulWidget {
  const MealBuilderPage({
    required this.database,
    required this.sauceCatalog,
    required this.onMealSaved,
    super.key,
  });

  final MealPlannerDatabase database;
  final List<CountrySauce> sauceCatalog;
  final ValueChanged<Meal> onMealSaved;

  @override
  State<MealBuilderPage> createState() => _MealBuilderPageState();
}

class _MealBuilderPageState extends State<MealBuilderPage> {
  static const _proteins = [
    'Chicken',
    'Beef',
    'Pork',
    'Fish',
    'Shrimp',
    'Tofu',
    'Beans',
    'Eggs',
    'Lamb',
  ];
  static const _carbohydrates = [
    'Rice',
    'Fries',
    'Mashed potatoes',
    'Potatoes',
    'Bread',
    'Pasta',
    'Noodles',
    'Tortillas',
    'Chips',
  ];
  static const _vegetables = [
    'No vegetable',
    'Broccoli',
    'Carrots',
    'Green beans',
    'Mixed vegetables',
    'Salad greens',
    'Spinach',
  ];
  static const _days = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  late int _countryNumber;
  late String _sauceId;
  String _protein = _proteins.first;
  String _carbohydrate = _carbohydrates.first;
  String _vegetable = _vegetables.first;
  String _day = _days.first;
  MealSlot _slot = MealSlot.dinner;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _countryNumber = widget.sauceCatalog.first.countryNumber;
    _sauceId = widget.sauceCatalog.first.id;
  }

  List<CountrySauce> get _selectedCountrySauces => widget.sauceCatalog
      .where((sauce) => sauce.countryNumber == _countryNumber)
      .toList(growable: false);

  List<CountrySauce> get _countries {
    final seen = <int>{};
    return widget.sauceCatalog
        .where((sauce) => seen.add(sauce.countryNumber))
        .toList(growable: false);
  }

  CountrySauce get _selectedSauce =>
      widget.sauceCatalog.singleWhere((sauce) => sauce.id == _sauceId);

  @override
  Widget build(BuildContext context) {
    if (widget.sauceCatalog.isEmpty) {
      return const Center(child: Text('No sauce guide is available.'));
    }

    return ListView(
      key: const ValueKey('builder-list'),
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Build a meal',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        const Text(
          'Choose a country-inspired sauce, protein, carbohydrate, and '
          'optional vegetable, then add your combination to the week.',
        ),
        const SizedBox(height: 12),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              'Sauce descriptions are culinary ideas, not verified recipes. '
              'Custom components are counted as portions, not measured '
              'ingredient quantities or nutrition data.',
            ),
          ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          key: const ValueKey('builder-country-dropdown'),
          initialValue: _countryNumber,
          decoration: const InputDecoration(
            labelText: 'Country',
            border: OutlineInputBorder(),
          ),
          items: [
            for (final country in _countries)
              DropdownMenuItem(
                value: country.countryNumber,
                child: Text(country.country),
              ),
          ],
          onChanged: (value) {
            if (value == null) return;
            setState(() {
              _countryNumber = value;
              _sauceId = _selectedCountrySauces.first.id;
            });
          },
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          key: ValueKey('builder-sauce-dropdown-$_countryNumber'),
          initialValue: _sauceId,
          decoration: const InputDecoration(
            labelText: 'Sauce',
            border: OutlineInputBorder(),
          ),
          items: [
            for (final sauce in _selectedCountrySauces)
              DropdownMenuItem(value: sauce.id, child: Text(sauce.name)),
          ],
          onChanged: (value) {
            if (value != null) setState(() => _sauceId = value);
          },
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(_selectedSauce.description),
          ),
        ),
        const SizedBox(height: 12),
        _buildDropdown<String>(
          key: const ValueKey('builder-protein-dropdown'),
          label: 'Protein',
          value: _protein,
          options: _proteins,
          onChanged: (value) => setState(() => _protein = value),
        ),
        const SizedBox(height: 12),
        _buildDropdown<String>(
          key: const ValueKey('builder-carbohydrate-dropdown'),
          label: 'Carbohydrate',
          value: _carbohydrate,
          options: _carbohydrates,
          onChanged: (value) => setState(() => _carbohydrate = value),
        ),
        const SizedBox(height: 12),
        _buildDropdown<String>(
          key: const ValueKey('builder-vegetable-dropdown'),
          label: 'Vegetable (optional)',
          value: _vegetable,
          options: _vegetables,
          onChanged: (value) => setState(() => _vegetable = value),
        ),
        const SizedBox(height: 12),
        _buildDropdown<String>(
          key: const ValueKey('builder-day-dropdown'),
          label: 'Plan for day',
          value: _day,
          options: _days,
          onChanged: (value) => setState(() => _day = value),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<MealSlot>(
          key: const ValueKey('builder-slot-dropdown'),
          initialValue: _slot,
          decoration: const InputDecoration(
            labelText: 'Meal',
            border: OutlineInputBorder(),
          ),
          items: [
            for (final slot in MealSlot.values)
              DropdownMenuItem(value: slot, child: Text(slot.label)),
          ],
          onChanged: (value) {
            if (value != null) setState(() => _slot = value);
          },
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          key: const ValueKey('builder-save-button'),
          onPressed: _isSaving ? null : _saveToPlanner,
          icon: _isSaving
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.add_to_queue),
          label: const Text('Add custom meal to My Week'),
        ),
      ],
    );
  }

  Widget _buildDropdown<T>({
    required Key key,
    required String label,
    required T value,
    required List<T> options,
    required ValueChanged<T> onChanged,
  }) {
    return DropdownButtonFormField<T>(
      key: key,
      initialValue: value,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      items: [
        for (final option in options)
          DropdownMenuItem(value: option, child: Text(option.toString())),
      ],
      onChanged: (selected) {
        if (selected != null) onChanged(selected);
      },
    );
  }

  Future<void> _saveToPlanner() async {
    final existingPlans = await widget.database.getPlannedMeals();
    if (!mounted) return;
    final hasExistingMeal = existingPlans.any(
      (row) => row['day'] == _day && row['slot'] == _slot.name,
    );
    if (hasExistingMeal) {
      final replace = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Replace planned meal?'),
          content: Text('$_day ${_slot.label} already has a meal. Replace it?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Replace'),
            ),
          ],
        ),
      );
      if (replace != true) return;
    }

    setState(() => _isSaving = true);
    final selectedVegetable =
        _vegetable == _vegetables.first ? null : _vegetable.toLowerCase();
    final composition = MealComposition(
      countryNumber: _countryNumber,
      country: _selectedSauce.country,
      sauceId: _selectedSauce.id,
      sauceName: _selectedSauce.name,
      sauceDescription: _selectedSauce.description,
      protein: _protein.toLowerCase(),
      carbohydrate: _carbohydrate.toLowerCase(),
      vegetable: selectedVegetable,
    );
    try {
      final meal = await widget.database.saveComposedMeal(
        composition: composition,
        day: _day,
        slot: _slot.name,
        servings: 1,
      );
      if (mounted) {
        setState(() => _isSaving = false);
        widget.onMealSaved(meal);
      }
    } catch (error) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save your custom meal: $error')),
        );
      }
    }
  }
}

class RecipeCard extends StatelessWidget {
  const RecipeCard({
    required this.meal,
    required this.onTap,
    super.key,
  });

  final Meal meal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(meal.name, style: Theme.of(context).textTheme.titleLarge),
              if (meal.entreeDetails case final details?) ...[
                const SizedBox(height: 4),
                Text(
                  'Entrée · ${details.country} · ${details.reviewStatus}',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ],
              const SizedBox(height: 6),
              Text(meal.description),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(Icons.schedule, size: 18),
                  const SizedBox(width: 4),
                  Text(
                    meal.entreeDetails != null
                        ? 'Prep estimate'
                        : meal.prepMinutes == null
                            ? 'Custom meal'
                            : '${meal.prepMinutes} min',
                  ),
                  const SizedBox(width: 16),
                  const Icon(Icons.people_outline, size: 18),
                  const SizedBox(width: 4),
                  Text(
                    '${meal.entreeDetails?.servingsText ?? meal.servings} '
                    'servings',
                  ),
                  const Spacer(),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RecipeDetailsSheet extends StatelessWidget {
  const RecipeDetailsSheet({required this.meal, super.key});

  final Meal meal;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Back to recipes',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.arrow_back),
                ),
                Expanded(
                  child: Text(
                    meal.name,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
              ],
            ),
            if (meal.entreeDetails case final details?) ...[
              const SizedBox(height: 8),
              Text('${details.country} · ${details.servingsText} servings'),
              Text('Prep: ${details.prepTime}'),
              Text('Cook: ${details.cookTime}'),
              const SizedBox(height: 8),
              Chip(
                label: Text(details.reviewStatus),
                avatar: Icon(
                  details.reviewStatus == 'complete'
                      ? Icons.verified_outlined
                      : Icons.pending_outlined,
                ),
              ),
              if (details.reviewNote case final note?) Text(note),
            ],
            const SizedBox(height: 8),
            Text(meal.description),
            if (meal.isComposed) ...[
              const SizedBox(height: 8),
              const Text(
                'This is a custom meal idea. Component amounts are portions, '
                'not measured recipe quantities.',
              ),
            ],
            const SizedBox(height: 20),
            Text('Ingredients', style: Theme.of(context).textTheme.titleMedium),
            for (final ingredient in meal.ingredients)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(ingredient.sourceText ?? ingredient.name),
                trailing: ingredient.sourceText == null
                    ? Text('${ingredient.quantity} ${ingredient.unit}')
                    : ingredient.optional
                        ? const Text('Optional')
                        : null,
              ),
            const SizedBox(height: 8),
            Text('Instructions',
                style: Theme.of(context).textTheme.titleMedium),
            for (var i = 0; i < meal.instructions.length; i++)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  radius: 14,
                  child: Text('${i + 1}'),
                ),
                title: Text(meal.instructions[i]),
              ),
            if (meal.entreeDetails case final details?) ...[
              const SizedBox(height: 8),
              Text('Food safety',
                  style: Theme.of(context).textTheme.titleMedium),
              Text(details.foodSafety),
              const SizedBox(height: 12),
              Text('Sources', style: Theme.of(context).textTheme.titleMedium),
              Text(details.sources),
            ],
          ],
        ),
      ),
    );
  }
}

enum MealSlot {
  breakfast('Breakfast', Icons.wb_sunny_outlined),
  lunch('Lunch', Icons.lunch_dining),
  dinner('Dinner', Icons.dinner_dining);

  const MealSlot(this.label, this.icon);

  final String label;
  final IconData icon;
}

class WeeklyPlannerPage extends StatefulWidget {
  const WeeklyPlannerPage({
    required this.database,
    required this.meals,
    super.key,
  });

  final MealPlannerDatabase database;
  final List<Meal> meals;

  @override
  State<WeeklyPlannerPage> createState() => _WeeklyPlannerPageState();
}

class _WeeklyPlannerPageState extends State<WeeklyPlannerPage> {
  static const _days = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  static const String _weeklyPlanKey = 'weekly_plan_v1';

  final Map<String, Map<MealSlot, PlannedMeal>> _plan = {};
  bool _isLoading = true;
  Object? _loadError;

  @override
  void initState() {
    super.initState();
    _loadPlan();
  }

  @override
  Widget build(BuildContext context) {
    if (_loadError != null) {
      return Center(child: Text('Could not load your plan: $_loadError'));
    }
    final plannedCount = _plan.values.fold<int>(
      0,
      (count, dayPlan) => count + dayPlan.length,
    );

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Plan your week',
            style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(
          'Choose a recipe for each meal. You can change portions anytime.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        Card(
          child: ListTile(
            leading: const Icon(Icons.event_available),
            title: Text('$plannedCount meals planned'),
            subtitle: const Text('Saved automatically on this device.'),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.shopping_cart_outlined),
            title: const Text('Shopping list'),
            subtitle: const Text('Combine ingredients for all planned meals.'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _showShoppingList,
          ),
        ),
        const SizedBox(height: 8),
        for (final day in _days) _buildDayCard(context, day),
      ],
    );
  }

  Future<void> _loadPlan() async {
    try {
      final mealsById = {for (final meal in widget.meals) meal.id: meal};
      var plannedRows = await widget.database.getPlannedMeals();

      if (plannedRows.isEmpty) {
        final prefs = await SharedPreferences.getInstance();
        final rawPlan = prefs.getString(_weeklyPlanKey);
        if (rawPlan != null) {
          final decoded = jsonDecode(rawPlan);
          if (decoded is! Map) {
            throw const FormatException('The saved weekly plan is invalid.');
          }

          for (final dayEntry in decoded.entries) {
            final day = dayEntry.key.toString();
            final dayValue = dayEntry.value;
            if (!_days.contains(day) || dayValue is! Map) {
              continue;
            }

            for (final slotEntry in dayValue.entries) {
              final slot = _slotForName(slotEntry.key.toString());
              final slotValue = slotEntry.value;
              if (slot == null || slotValue is! Map) {
                continue;
              }

              final mealId = slotValue['mealId']?.toString();
              final servingsValue = slotValue['servings'];
              final servings = servingsValue is int
                  ? servingsValue
                  : (servingsValue is num ? servingsValue.toInt() : null);
              if (mealId == null ||
                  !mealsById.containsKey(mealId) ||
                  servings == null ||
                  servings < 1) {
                continue;
              }

              await widget.database.savePlannedMeal(
                day: day,
                slot: slot.name,
                mealId: mealId,
                servings: servings,
              );
            }
          }
          await prefs.remove(_weeklyPlanKey);
          plannedRows = await widget.database.getPlannedMeals();
        }
      }

      final loadedPlan = <String, Map<MealSlot, PlannedMeal>>{};
      for (final row in plannedRows) {
        final day = row['day']! as String;
        final slot = _slotForName(row['slot']! as String);
        final meal = mealsById[row['meal_id']! as String];
        final servings = row['servings']! as int;
        if (slot == null || meal == null || servings < 1) {
          continue;
        }

        (loadedPlan[day] ??= {})[slot] =
            PlannedMeal(meal: meal, servings: servings);
      }

      if (mounted) {
        setState(() {
          _plan.clear();
          _plan.addAll(loadedPlan);
          _isLoading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _loadError = error;
          _isLoading = false;
        });
      }
    }
  }

  MealSlot? _slotForName(String name) {
    for (final slot in MealSlot.values) {
      if (slot.name == name) {
        return slot;
      }
    }
    return null;
  }

  Widget _buildDayCard(BuildContext context, String day) {
    final dayPlan = _plan[day] ?? const <MealSlot, PlannedMeal>{};

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(day, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            for (final slot in MealSlot.values)
              _buildMealSlot(context, day, slot, dayPlan[slot]),
          ],
        ),
      ),
    );
  }

  Widget _buildMealSlot(
    BuildContext context,
    String day,
    MealSlot slot,
    PlannedMeal? plannedMeal,
  ) {
    final hasMeal = plannedMeal != null;

    return Column(
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(slot.icon),
          title: Text(slot.label),
          subtitle: Text(
            plannedMeal?.meal.name ?? 'No recipe planned',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: IconButton(
            tooltip: hasMeal
                ? 'Change ${slot.label} recipe for $day'
                : 'Add '
                    '${slot.label} recipe for $day',
            icon:
                Icon(hasMeal ? Icons.edit_outlined : Icons.add_circle_outline),
            onPressed: () => _chooseMeal(day, slot),
          ),
        ),
        if (plannedMeal != null)
          Padding(
            padding: const EdgeInsets.only(left: 48, bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text('Servings'),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Decrease ${slot.label} servings for $day',
                      visualDensity: VisualDensity.compact,
                      onPressed: plannedMeal.servings > 1
                          ? () => _setServings(
                                day,
                                slot,
                                plannedMeal.servings - 1,
                              )
                          : null,
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    Text('${plannedMeal.servings}'),
                    IconButton(
                      tooltip: 'Increase ${slot.label} servings for $day',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _setServings(
                        day,
                        slot,
                        plannedMeal.servings + 1,
                      ),
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Remove ${slot.label} recipe for $day',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _removeMeal(day, slot),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
                ),
                TextButton.icon(
                  onPressed: () => _showScaledIngredients(plannedMeal),
                  icon: const Icon(Icons.list_alt),
                  label: const Text('View scaled ingredients'),
                ),
              ],
            ),
          ),
        const Divider(height: 1),
      ],
    );
  }

  Future<void> _chooseMeal(String day, MealSlot slot) async {
    var searchText = '';
    final selectedMeal = await showModalBottomSheet<Meal>(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          final meals = widget.meals.where((meal) {
            final entree = meal.entreeDetails;
            return meal.name.toLowerCase().contains(searchText) ||
                (entree?.country.toLowerCase().contains(searchText) ?? false);
          }).toList();

          return SafeArea(
            child: SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.7,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
                    child: Text(
                      'Choose a recipe for $day ${slot.label.toLowerCase()}',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                    child: TextField(
                      key: const ValueKey('recipe-picker-search'),
                      decoration: const InputDecoration(
                        labelText: 'Search recipes or countries',
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (value) {
                        setModalState(
                          () => searchText = value.trim().toLowerCase(),
                        );
                      },
                    ),
                  ),
                  Expanded(
                    child: meals.isEmpty
                        ? const Center(
                            child: Text('No recipes match that search.'),
                          )
                        : ListView.separated(
                            itemCount: meals.length,
                            separatorBuilder: (context, index) =>
                                const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final meal = meals[index];
                              return ListTile(
                                key: ValueKey('recipe-picker-${meal.id}'),
                                title: Text(meal.name),
                                subtitle: Text(
                                  '${meal.entreeDetails?.country ?? (meal.prepMinutes == null ? 'Custom meal' : '${meal.prepMinutes} min')}'
                                  ' · ${meal.description}',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () => Navigator.pop(context, meal),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (!mounted || selectedMeal == null) {
      return;
    }

    try {
      await widget.database.savePlannedMeal(
        day: day,
        slot: slot.name,
        mealId: selectedMeal.id,
        servings: selectedMeal.servings,
      );
      if (mounted) {
        setState(() {
          (_plan[day] ??= {})[slot] = PlannedMeal(
            meal: selectedMeal,
            servings: selectedMeal.servings,
          );
        });
      }
    } catch (error) {
      _showDatabaseError(error);
    }
  }

  void _showScaledIngredients(PlannedMeal plannedMeal) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => ScaledIngredientsSheet(plannedMeal: plannedMeal),
    );
  }

  void _showShoppingList() {
    final plannedMeals = _plan.values.expand((dayPlan) => dayPlan.values);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => ShoppingListSheet(
        items: buildShoppingList(plannedMeals),
        includesCustomMealPortions: plannedMeals.any(
          (plannedMeal) => plannedMeal.meal.isComposed,
        ),
        includesDraftEntrees: plannedMeals.any(
          (plannedMeal) =>
              plannedMeal.meal.entreeDetails?.reviewStatus != null &&
              plannedMeal.meal.entreeDetails!.reviewStatus != 'complete',
        ),
      ),
    );
  }

  Future<void> _setServings(String day, MealSlot slot, int servings) async {
    final plannedMeal = _plan[day]?[slot];
    if (plannedMeal == null) {
      return;
    }

    try {
      await widget.database.savePlannedMeal(
        day: day,
        slot: slot.name,
        mealId: plannedMeal.meal.id,
        servings: servings,
      );
      if (mounted) {
        setState(() {
          _plan[day]![slot] = PlannedMeal(
            meal: plannedMeal.meal,
            servings: servings,
          );
        });
      }
    } catch (error) {
      _showDatabaseError(error);
    }
  }

  Future<void> _removeMeal(String day, MealSlot slot) async {
    try {
      await widget.database.removePlannedMeal(day: day, slot: slot.name);
      if (mounted) {
        setState(() {
          final dayPlan = _plan[day];
          dayPlan?.remove(slot);
          if (dayPlan?.isEmpty ?? false) {
            _plan.remove(day);
          }
        });
      }
    } catch (error) {
      _showDatabaseError(error);
    }
  }

  void _showDatabaseError(Object error) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Could not save your plan: $error')),
    );
  }
}

class ScaledIngredientsSheet extends StatelessWidget {
  const ScaledIngredientsSheet({required this.plannedMeal, super.key});

  final PlannedMeal plannedMeal;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Back to weekly plan',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.arrow_back),
                ),
                Expanded(
                  child: Text(
                    plannedMeal.meal.name,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text('Ingredients for ${plannedMeal.servings} servings'),
            if (plannedMeal.meal.isComposed) ...[
              const SizedBox(height: 6),
              const Text(
                'These are component portions, not measured ingredient '
                'quantities.',
              ),
            ],
            if (plannedMeal.meal.entreeDetails case final details?) ...[
              const SizedBox(height: 6),
              Text(
                'Amounts are based on the guide prototype; '
                '${details.reviewStatus}.',
              ),
            ],
            const SizedBox(height: 12),
            for (final ingredient in plannedMeal.meal.ingredients)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(ingredient.sourceText ?? ingredient.name),
                trailing: Text(
                  '${_formatQuantity(plannedMeal.scaledQuantity(ingredient))} '
                  '${ingredient.unit}',
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _formatQuantity(double quantity) {
    return quantity.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  }
}

class ShoppingListSheet extends StatelessWidget {
  const ShoppingListSheet({
    required this.items,
    this.includesCustomMealPortions = false,
    this.includesDraftEntrees = false,
    super.key,
  });

  final List<ShoppingListItem> items;
  final bool includesCustomMealPortions;
  final bool includesDraftEntrees;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Shopping list',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child:
                      Text('Add meals to your week to build a shopping list.'),
                ),
              )
            else ...[
              const Text('Totals include the scaled servings for each meal.'),
              if (includesCustomMealPortions) ...[
                const SizedBox(height: 6),
                const Text(
                  'Custom-meal items are portion counts, not measured '
                  'ingredient quantities.',
                ),
              ],
              if (includesDraftEntrees) ...[
                const SizedBox(height: 6),
                const Text(
                  'Some entrée amounts are estimates and need kitchen '
                  'validation. Optional items are included and labeled.',
                ),
              ],
              const SizedBox(height: 12),
              for (final kind in IngredientKind.values)
                if (items.any((item) => item.kind == kind)) ...[
                  Text(
                    switch (kind) {
                      IngredientKind.food => 'Ingredients',
                      IngredientKind.pantry => 'Pantry',
                      IngredientKind.supply => 'Cooking supplies',
                    },
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  for (final item in items.where((item) => item.kind == kind))
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        item.optional ? '${item.name} (optional)' : item.name,
                      ),
                      subtitle: item.sourceTexts.isEmpty
                          ? null
                          : Text(item.sourceTexts.join(' · ')),
                      trailing: Text(
                        '${_formatQuantity(item.quantity)} ${item.unit}',
                      ),
                    ),
                ],
            ],
          ],
        ),
      ),
    );
  }

  String _formatQuantity(double quantity) {
    return quantity.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  }
}
