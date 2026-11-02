import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'meal.dart';
import 'meal_database.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final usdaDatasetJson =
      await rootBundle.loadString('data/FoodData_Recipe.json');
  final database = await MealPlannerDatabase.open(
    usdaDatasetJson: usdaDatasetJson,
  );
  runApp(MealPlannerApp(database: database));
}

class MealPlannerApp extends StatelessWidget {
  const MealPlannerApp({required this.database, super.key});

  final MealPlannerDatabase database;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Meal Planner',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF527A5A),
        ),
        useMaterial3: true,
      ),
      home: MealPlannerHome(database: database),
    );
  }
}

class MealPlannerHome extends StatefulWidget {
  const MealPlannerHome({required this.database, super.key});

  final MealPlannerDatabase database;

  @override
  State<MealPlannerHome> createState() => _MealPlannerHomeState();
}

class _MealPlannerHomeState extends State<MealPlannerHome> {
  int _selectedTab = 0;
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
    final titles = ['Recipes', 'My Week'];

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
          WeeklyPlannerPage(database: widget.database, meals: _meals),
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
            icon: Icon(Icons.calendar_month),
            label: 'My Week',
          ),
        ],
      ),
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
    final meals = widget.meals
        .where((meal) => meal.name.toLowerCase().contains(_searchText))
        .toList();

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
              const SizedBox(height: 6),
              Text(meal.description),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(Icons.schedule, size: 18),
                  const SizedBox(width: 4),
                  Text('${meal.prepMinutes} min'),
                  const SizedBox(width: 16),
                  const Icon(Icons.people_outline, size: 18),
                  const SizedBox(width: 4),
                  Text('${meal.servings} servings'),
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
            Text(meal.name, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(meal.description),
            const SizedBox(height: 20),
            Text('Ingredients', style: Theme.of(context).textTheme.titleMedium),
            for (final ingredient in meal.ingredients)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(ingredient.name),
                trailing: Text(
                  '${ingredient.quantity} ${ingredient.unit}',
                ),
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
    final selectedMeal = await showModalBottomSheet<Meal>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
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
              Expanded(
                child: ListView.separated(
                  itemCount: widget.meals.length,
                  separatorBuilder: (context, index) =>
                      const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final meal = widget.meals[index];
                    return ListTile(
                      title: Text(meal.name),
                      subtitle: Text(
                        '${meal.prepMinutes} min · ${meal.description}',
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
            Text(
              plannedMeal.meal.name,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text('Ingredients for ${plannedMeal.servings} servings'),
            const SizedBox(height: 12),
            for (final ingredient in plannedMeal.meal.ingredients)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(ingredient.name),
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
  const ShoppingListSheet({required this.items, super.key});

  final List<ShoppingListItem> items;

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
              const SizedBox(height: 12),
              for (final item in items)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(item.name),
                  trailing: Text(
                    '${_formatQuantity(item.quantity)} ${item.unit}',
                  ),
                ),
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
