import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';

void main() => runApp(const MyApp());

const defaultCategories = ['Food', 'Grocery', 'Clothes', 'Shoes', 'Other'];

// 12 category colours. A category remembers its position in this list.
class PaletteColor {
  final String name;
  final Color color;
  const PaletteColor(this.name, this.color);
}

const palette = [
  PaletteColor('Amber', Color(0xFFF59E0B)),
  PaletteColor('Sky Blue', Color(0xFF0EA5E9)),
  PaletteColor('Indigo', Color(0xFF6366F1)),
  PaletteColor('Rose', Color(0xFFF43F5E)),
  PaletteColor('Teal', Color(0xFF0D9488)),
  PaletteColor('Red', Color(0xFFEF4444)),
  PaletteColor('Purple', Color(0xFFA855F7)),
  PaletteColor('Emerald', Color(0xFF059669)),
  PaletteColor('Cyan', Color(0xFF0891B2)),
  PaletteColor('Fuchsia', Color(0xFFD946EF)),
  PaletteColor('Orange', Color(0xFFF97316)),
  PaletteColor('Slate', Color(0xFF64748B)),
];

// one colour per bottom tab: Home, Categories, AI Bot
const navColors = [
  Color(0xFF0D9488), // Home - teal
  Color(0xFFF59E0B), // Debts - amber
  Color(0xFFA855F7), // Categories - purple
  Color(0xFF6366F1), // AI Bot - indigo
  Color(0xFF0EA5E9), // Settings - sky blue
];
// starting colours for the default categories (positions in the palette)
const defaultColors = {
  'Food': 0, // Amber
  'Grocery': 7, // Emerald
  'Clothes': 3, // Rose
  'Shoes': 1, // Sky Blue
  'Other': 6, // Purple
};

Color colorOf(Map<String, int> colors, String name) {
  final v = colors[name];
  if (v == null) return Colors.grey;
  if (v < palette.length) return palette[v].color; // old saved palette index
  return Color(v); // new custom colour
}

int firstFreeColor(Map<String, int> colors) {
  for (var i = 0; i < palette.length; i++) {
    if (!colors.values.contains(i)) return i;
  }
  return 0;
}

const categoryIcons = <String, IconData>{
  'Food': Icons.restaurant,
  'Grocery': Icons.shopping_cart,
  'Clothes': Icons.checkroom,
  'Shoes': Icons.directions_walk,
  'Other': Icons.category,
};

const monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

// categories the user adds get a default icon
IconData iconFor(String name) => categoryIcons[name] ?? Icons.label_outline;

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Expense Tracker',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
      home: const Launcher(),
    );
  }
}

/* ---------------- Root: holds the data + bottom menu ---------------- */

class RootPage extends StatefulWidget {
  const RootPage({super.key});

  @override
  State<RootPage> createState() => _RootPageState();
}

class _RootPageState extends State<RootPage> {
  int tab = 0;
  List<dynamic> expenses = [];
  List<String> categories = List.of(defaultCategories);
  Map<String, int> categoryColors = Map.of(defaultColors);

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final savedCategories = prefs.getString('categories');
    final savedColors = prefs.getString('categoryColors');
    setState(() {
      expenses = jsonDecode(prefs.getString('expenses') ?? '[]');
      if (savedCategories != null) {
        categories = List<String>.from(jsonDecode(savedCategories));
      }
      categoryColors = savedColors == null
          ? Map<String, int>.from(defaultColors)
          : Map<String, int>.from(jsonDecode(savedColors));
      // forget colours of deleted categories, and give a free colour
      // to any category that has none (like your old saved ones)
      categoryColors.removeWhere((name, _) => !categories.contains(name));
      for (final c in categories) {
        categoryColors.putIfAbsent(c, () => firstFreeColor(categoryColors));
      }
    });
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('expenses', jsonEncode(expenses));
    await prefs.setString('categories', jsonEncode(categories));
    await prefs.setString('categoryColors', jsonEncode(categoryColors));
  }

  // child screens call this after changing the lists
  void changed() {
    setState(() {});
    save();
  }

  Future<void> confirmExit() async {
    final exit = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Exit app?'),
        content: const Text('Do you want to close the app?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('No'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Yes'),
          ),
        ],
      ),
    );
    if (exit == true) SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (tab != 0) {
          setState(() => tab = 0); // back from another tab goes Home first
        } else {
          confirmExit();
        }
      },
      child: Scaffold(
        body: IndexedStack(
          index: tab,
          children: [
            HomeTab(
              expenses: expenses,
              categories: categories,
              colors: categoryColors,
              onChanged: changed,
            ),
            const DebtsTab(),
            CategoriesTab(
              categories: categories,
              colors: categoryColors,
              expenses: expenses,
              onChanged: changed,
            ),
            const AiTab(),
            const SettingsTab(),
          ],
        ),
        bottomNavigationBar: NavigationBarTheme(
          data: NavigationBarThemeData(
            labelTextStyle: WidgetStateProperty.resolveWith((states) {
              final selected = states.contains(WidgetState.selected);
              return TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                color: selected ? navColors[tab] : Colors.grey.shade600,
              );
            }),
          ),
          child: NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (i) => setState(() => tab = i),
            backgroundColor: Colors.white,
            indicatorColor: navColors[tab].withValues(alpha: 0.15),
            destinations: [
              NavigationDestination(
                icon: Icon(
                  Icons.home_outlined,
                  color: navColors[0].withValues(alpha: 0.6),
                ),
                selectedIcon: Icon(Icons.home, color: navColors[0]),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(
                  Icons.account_balance_wallet_outlined,
                  color: navColors[1].withValues(alpha: 0.6),
                ),
                selectedIcon: Icon(
                  Icons.account_balance_wallet,
                  color: navColors[1],
                ),
                label: 'Debts',
              ),
              NavigationDestination(
                icon: Icon(
                  Icons.category_outlined,
                  color: navColors[2].withValues(alpha: 0.6),
                ),
                selectedIcon: Icon(Icons.category, color: navColors[2]),
                label: 'Categories',
              ),
              NavigationDestination(
                icon: Icon(
                  Icons.smart_toy_outlined,
                  color: navColors[3].withValues(alpha: 0.6),
                ),
                selectedIcon: Icon(Icons.smart_toy, color: navColors[3]),
                label: 'AI Bot',
              ),
              NavigationDestination(
                icon: Icon(
                  Icons.settings_outlined,
                  color: navColors[4].withValues(alpha: 0.6),
                ),
                selectedIcon: Icon(Icons.settings, color: navColors[4]),
                label: 'Settings',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/* ---------------- Home tab: list, month + date filters ---------------- */

class HomeTab extends StatefulWidget {
  final List<dynamic> expenses;
  final List<String> categories;
  final Map<String, int> colors; // category name -> position in the palette
  final VoidCallback onChanged;

  const HomeTab({
    super.key,
    required this.expenses,
    required this.categories,
    required this.colors,
    required this.onChanged,
  });

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  DateTime selected = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
  );
  DateTimeRange? range; // when set, it replaces the month filter

  List<dynamic> get expenses => widget.expenses;

  String fmt(DateTime d) =>
      '${d.day} ${monthNames[d.month - 1].substring(0, 3)} ${d.year}';

  // positions (in the full list) of expenses that pass the current filter
  List<int> get visible {
    final result = <int>[];
    for (var i = 0; i < expenses.length; i++) {
      final d = DateTime.parse(expenses[i]['date']);
      final day = DateTime(d.year, d.month, d.day);
      final ok = range != null
          ? !day.isBefore(range!.start) && !day.isAfter(range!.end)
          : day == selected;
      if (ok) result.add(i);
    }
    return result;
  }

  double get total => visible.fold(
    0.0,
    (sum, i) => sum + (expenses[i]['amount'] as num).toDouble(),
  );

  void changeDay(int step) {
    setState(
      () => selected = DateTime(
        selected.year,
        selected.month,
        selected.day + step,
      ),
    );
  }

  Future<void> pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selected,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => selected = picked);
  }

  Future<void> pickRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDateRange:
          range ??
          DateTimeRange(
            start: DateTime(now.year, now.month, 1),
            end: DateTime(now.year, now.month + 1, 0), // last day of month
          ),
    );
    if (picked != null) setState(() => range = picked);
  }

  // one dialog for both adding (index == null) and editing
  void showExpenseDialog({int? index}) {
    final current = index == null ? null : expenses[index];
    final title = TextEditingController(text: current?['title'] ?? '');
    final amount = TextEditingController(
      text: current == null
          ? ''
          : (current['amount'] as num).toStringAsFixed(0),
    );
    String category = current?['category'] ?? widget.categories.first;
    String? error;

    // keep the old category selectable if it was deleted later
    final options = [...widget.categories];
    if (!options.contains(category)) options.add(category);

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: Text(current == null ? 'Add expense' : 'Edit expense'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: title,
                  decoration: const InputDecoration(labelText: 'Title'),
                ),
                TextField(
                  controller: amount,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Amount (Rs)',
                    errorText: error,
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButton<String>(
                  value: category,
                  isExpanded: true,
                  items: options
                      .map(
                        (c) => DropdownMenuItem(
                          value: c,
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 6,
                                backgroundColor: colorOf(widget.colors, c),
                              ),
                              const SizedBox(width: 10),
                              Text(c),
                            ],
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (c) => setDialog(() => category = c!),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final value = double.tryParse(amount.text);
                if (title.text.trim().isEmpty || value == null || value <= 0) {
                  setDialog(() => error = 'Enter a title and a valid amount');
                  return;
                }
                if (current != null) {
                  current['title'] = title.text.trim();
                  current['amount'] = value;
                  current['category'] = category;
                } else {
                  final now = DateTime.now();
                  final date = range == null
                      ? DateTime(
                          selected.year,
                          selected.month,
                          selected.day,
                          now.hour,
                          now.minute,
                          now.second,
                        )
                      : now;
                  expenses.insert(0, {
                    'title': title.text.trim(),
                    'amount': value,
                    'category': category,
                    'date': date.toIso8601String(),
                  });
                }
                widget.onChanged();
                Navigator.pop(context);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = visible;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Expense Tracker'),
        actions: [
          IconButton(
            icon: const Icon(Icons.date_range),
            tooltip: 'Filter by date',
            onPressed: pickRange,
          ),
        ],
      ),
      body: Column(
        children: [
          // filter bar: date range chip OR month arrows
          if (range != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Chip(
                avatar: const Icon(Icons.date_range, size: 18),
                label: Text('${fmt(range!.start)} - ${fmt(range!.end)}'),
                onDeleted: () => setState(() => range = null),
              ),
            )
          else
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => changeDay(-1),
                ),
                TextButton.icon(
                  onPressed: pickDay,
                  icon: const Icon(Icons.calendar_today, size: 18),
                  label: Text(
                    fmt(selected),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => changeDay(1),
                ),
              ],
            ),
          Card(
            color: Theme.of(context).colorScheme.primaryContainer,
            margin: const EdgeInsets.symmetric(horizontal: 16),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Total spent', style: TextStyle(fontSize: 16)),
                  Text(
                    'Rs ${total.toStringAsFixed(0)}',
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: items.isEmpty
                ? const Center(child: Text('No expenses found'))
                : ListView.builder(
                    itemCount: items.length,
                    itemBuilder: (context, n) {
                      final i = items[n];
                      final e = expenses[i];
                      final color = colorOf(widget.colors, e['category']);
                      return Card(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        elevation: 0,
                        clipBehavior: Clip.antiAlias,
                        color: color.withValues(alpha: 0.10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: color.withValues(alpha: 0.30),
                          ),
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border(
                              left: BorderSide(color: color, width: 5),
                            ),
                          ),
                          child: ListTile(
                            onTap: () => showExpenseDialog(index: i),
                            leading: CircleAvatar(
                              backgroundColor: color,
                              child: Icon(
                                iconFor(e['category']),
                                color: Colors.white,
                              ),
                            ),
                            title: Text(
                              e['title'],
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              '${e['category']} • ${e['date'].substring(0, 10)}',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Rs ${(e['amount'] as num).toStringAsFixed(0)}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Color.lerp(
                                      color,
                                      Colors.black,
                                      0.45,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () {
                                    expenses.removeAt(i);
                                    widget.onChanged();
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: null,
        onPressed: () => showExpenseDialog(),
        child: const Icon(Icons.add),
      ),
    );
  }
}

/* ---------------- Categories tab: add / edit / delete ---------------- */

class CategoriesTab extends StatelessWidget {
  final List<String> categories;
  final Map<String, int> colors; // category name -> position in the palette
  final List<dynamic> expenses;
  final VoidCallback onChanged;

  const CategoriesTab({
    super.key,
    required this.categories,
    required this.colors,
    required this.expenses,
    required this.onChanged,
  });

  // one dialog for both adding (existing == null) and editing
  void showCategoryDialog(BuildContext context, {String? existing}) {
    final name = TextEditingController(text: existing ?? '');
    // colours that belong to OTHER categories
    final taken = colors.entries
        .where((e) => e.key != existing)
        .map((e) => colorOf(colors, e.key))
        .toList();
    Color chosen = existing != null
        ? colorOf(colors, existing)
        : palette[firstFreeColor(colors)].color;
    String? error;
    String? colorError;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) {
          final isCustom = !palette.any(
            (p) => p.color.toARGB32() == chosen.toARGB32(),
          );
          return AlertDialog(
            title: Text(existing == null ? 'New category' : 'Edit category'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: name,
                    autofocus: true,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: 'Category name',
                      errorText: error,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      CircleAvatar(radius: 10, backgroundColor: chosen),
                      const SizedBox(width: 8),
                      const Text(
                        'Colour',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  if (colorError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        colorError!,
                        style: const TextStyle(color: Colors.red, fontSize: 12),
                      ),
                    ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      // ready-made colours
                      ...palette.map((p) {
                        final isTaken = taken.any((t) => tooClose(t, p.color));
                        final isSelected =
                            p.color.toARGB32() == chosen.toARGB32();
                        return GestureDetector(
                          onTap: isTaken
                              ? null
                              : () => setDialog(() {
                                  chosen = p.color;
                                  colorError = null;
                                }),
                          child: Opacity(
                            opacity: isTaken ? 0.25 : 1,
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: p.color,
                                shape: BoxShape.circle,
                                border: isSelected
                                    ? Border.all(
                                        color: Colors.black87,
                                        width: 3,
                                      )
                                    : null,
                              ),
                              child: isSelected
                                  ? const Icon(
                                      Icons.check,
                                      color: Colors.white,
                                      size: 20,
                                    )
                                  : isTaken
                                  ? const Icon(
                                      Icons.lock,
                                      color: Colors.white,
                                      size: 16,
                                    )
                                  : null,
                            ),
                          ),
                        );
                      }),
                      // custom colour (rainbow circle)
                      GestureDetector(
                        onTap: () async {
                          final c = await pickCustomColor(context, chosen);
                          if (c != null) {
                            setDialog(() {
                              chosen = c;
                              colorError = null;
                            });
                          }
                        },
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isCustom ? chosen : null,
                            gradient: isCustom
                                ? null
                                : const SweepGradient(
                                    colors: [
                                      Colors.red,
                                      Colors.yellow,
                                      Colors.green,
                                      Colors.cyan,
                                      Colors.blue,
                                      Colors.purple,
                                      Colors.red,
                                    ],
                                  ),
                            border: isCustom
                                ? Border.all(color: Colors.black87, width: 3)
                                : null,
                          ),
                          child: Icon(
                            isCustom ? Icons.check : Icons.colorize,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  final value = name.text.trim();
                  if (value.isEmpty) {
                    setDialog(() => error = 'Enter a name');
                    return;
                  }
                  final duplicate = categories.any(
                    (c) =>
                        c.toLowerCase() == value.toLowerCase() && c != existing,
                  );
                  if (duplicate) {
                    setDialog(() => error = 'Category already exists');
                    return;
                  }
                  if (taken.any((t) => tooClose(t, chosen))) {
                    setDialog(
                      () => colorError =
                          'Too similar to another category. Pick a different colour.',
                    );
                    return;
                  }
                  if (existing == null) {
                    categories.add(value);
                    colors[value] = chosen.toARGB32();
                  } else {
                    categories[categories.indexOf(existing)] = value;
                    colors.remove(existing);
                    colors[value] = chosen.toARGB32();
                    // keep old expenses linked to the renamed category
                    for (final e in expenses) {
                      if (e['category'] == existing) e['category'] = value;
                    }
                  }
                  onChanged();
                  Navigator.pop(context);
                },
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );
  }

  void deleteCategory(BuildContext context, String name) {
    if (categories.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You need at least one category')),
      );
      return;
    }
    categories.remove(name);
    colors.remove(name); // frees its colour for another category
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Categories')),
      body: ListView.builder(
        padding: const EdgeInsets.only(top: 8, bottom: 80),
        itemCount: categories.length,
        itemBuilder: (context, i) {
          final name = categories[i];
          final color = colorOf(colors, name);
          final count = expenses.where((e) => e['category'] == name).length;
          return Card(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            color: color.withValues(alpha: 0.08),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: color.withValues(alpha: 0.35)),
            ),
            child: ListTile(
              onTap: () => showCategoryDialog(context, existing: name),
              leading: CircleAvatar(
                backgroundColor: color,
                child: Icon(iconFor(name), color: Colors.white),
              ),
              title: Text(
                name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text('$count expenses'),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () => deleteCategory(context, name),
              ),
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: null,
        onPressed: () => showCategoryDialog(context),
        child: const Icon(Icons.add),
      ),
    );
  }
}

/* ---------------- AI Bot tab: placeholder for now ---------------- */

/* ---------------- Onboarding (shown once) ---------------- */

// decides: show onboarding (first launch) or go straight to the app
class Launcher extends StatefulWidget {
  const Launcher({super.key});

  @override
  State<Launcher> createState() => _LauncherState();
}

class _LauncherState extends State<Launcher> {
  bool? seen; // null while we are still reading storage

  @override
  void initState() {
    super.initState();
    check();
  }

  Future<void> check() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => seen = prefs.getBool('onboarded') ?? false);
  }

  Future<void> finish() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarded', true);
    setState(() => seen = true);
  }

  @override
  Widget build(BuildContext context) {
    if (seen == null) return const Scaffold(); // blank for a split second
    if (seen == false) return OnboardingPage(onDone: finish);
    return const RootPage();
  }
}

class _Slide {
  final IconData icon;
  final String title;
  final String text;
  const _Slide(this.icon, this.title, this.text);
}

class OnboardingPage extends StatefulWidget {
  final VoidCallback onDone;
  const OnboardingPage({super.key, required this.onDone});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final controller = PageController();
  int page = 0;

  static const slides = [
    _Slide(
      Icons.account_balance_wallet_outlined,
      'Track your spending',
      'Add your daily expenses in a few taps and see where your money goes.',
    ),
    _Slide(
      Icons.category_outlined,
      'Organise with categories',
      'Use the default categories or create your own.',
    ),
    _Slide(
      Icons.date_range,
      'Filter by day or range',
      'Check any day or date range and see the total instantly.',
    ),
  ];

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final last = page == slides.length - 1;
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Skip button (hidden on the last slide but keeps its space)
            Align(
              alignment: Alignment.centerRight,
              child: Visibility(
                visible: !last,
                maintainSize: true,
                maintainAnimation: true,
                maintainState: true,
                child: TextButton(
                  onPressed: widget.onDone,
                  child: const Text('Skip'),
                ),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: controller,
                itemCount: slides.length,
                onPageChanged: (i) => setState(() => page = i),
                itemBuilder: (context, i) {
                  final s = slides[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircleAvatar(
                          radius: 80,
                          backgroundColor: colors.primaryContainer,
                          child: Icon(s.icon, size: 80, color: colors.primary),
                        ),
                        const SizedBox(height: 40),
                        Text(
                          s.title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          s.text,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 16),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            // dots
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                slides.length,
                (i) => AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.all(4),
                  width: i == page ? 24 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: i == page ? colors.primary : colors.outlineVariant,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
            // Next / Get Started
            Padding(
              padding: const EdgeInsets.all(24),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    if (last) {
                      widget.onDone();
                    } else {
                      controller.nextPage(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeInOut,
                      );
                    }
                  },
                  child: Text(last ? 'Get Started' : 'Next'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// true if two colours look almost the same
bool tooClose(Color a, Color b) {
  final dr = (a.r - b.r) * 255;
  final dg = (a.g - b.g) * 255;
  final db = (a.b - b.b) * 255;
  return (dr * dr + dg * dg + db * db) < 45 * 45;
}

// opens the gradient picker, returns the chosen colour (or null if cancelled)
Future<Color?> pickCustomColor(BuildContext context, Color start) {
  Color temp = start;
  return showDialog<Color>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Pick a colour'),
      content: SingleChildScrollView(
        child: ColorPicker(
          pickerColor: start,
          onColorChanged: (c) => temp = c,
          enableAlpha: false,
          labelTypes: const [],
          pickerAreaHeightPercent: 0.7,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, temp),
          child: const Text('Select'),
        ),
      ],
    ),
  );
}

class DebtsTab extends StatefulWidget {
  const DebtsTab({super.key});

  @override
  State<DebtsTab> createState() => _DebtsTabState();
}

class _DebtsTabState extends State<DebtsTab> {
  static const giveColor = Color(0xFFF59E0B); // amber
  static const receiveColor = Color(0xFF059669); // green

  List<dynamic> debts = [];
  String filter = 'All';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('debts');
    if (saved != null) setState(() => debts = jsonDecode(saved));
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('debts', jsonEncode(debts));
  }

  void changed() {
    setState(() {});
    save();
  }

  String fmt(DateTime d) => '${d.day}/${d.month}/${d.year}';

  // total of unsettled debts of one type
  double sum(String type) => debts
      .where((d) => d['type'] == type && d['settled'] != true)
      .fold<double>(0, (s, d) => s + (d['amount'] as num).toDouble());

  List<dynamic> get visible {
    return debts
        .where((d) {
          if (filter == 'Settled') return d['settled'] == true;
          if (d['settled'] == true) return false;
          if (filter == 'To Give') return d['type'] == 'GIVE';
          if (filter == 'To Receive') return d['type'] == 'RECEIVE';
          return true;
        })
        .toList()
        .reversed
        .toList();
  }

  void showDebtDialog() {
    final person = TextEditingController();
    final amount = TextEditingController();
    final note = TextEditingController();
    String type = 'GIVE';
    DateTime? due;
    String? error;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: const Text('Add debt'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'GIVE', label: Text('To Give')),
                    ButtonSegment(value: 'RECEIVE', label: Text('To Receive')),
                  ],
                  selected: {type},
                  onSelectionChanged: (s) => setDialog(() => type = s.first),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: person,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: 'Person name',
                    errorText: error,
                  ),
                ),
                TextField(
                  controller: amount,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Amount'),
                ),
                TextField(
                  controller: note,
                  decoration: const InputDecoration(
                    labelText: 'Note (optional)',
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    icon: const Icon(Icons.event),
                    label: Text(
                      due == null ? 'Due date (optional)' : fmt(due!),
                    ),
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: due ?? DateTime.now(),
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) setDialog(() => due = picked);
                    },
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final value = double.tryParse(amount.text.trim());
                if (person.text.trim().isEmpty) {
                  setDialog(() => error = 'Enter a name');
                  return;
                }
                if (value == null || value <= 0) {
                  setDialog(() => error = 'Enter a valid amount');
                  return;
                }
                debts.add({
                  'id': DateTime.now().millisecondsSinceEpoch,
                  'person': person.text.trim(),
                  'type': type,
                  'amount': value,
                  'note': note.text.trim(),
                  'due': due?.toIso8601String(),
                  'settled': false,
                });
                changed();
                Navigator.pop(context);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  Widget summary(String label, double value, Color color, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: color),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(color: color, fontWeight: FontWeight.w600),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Rs ${value.toStringAsFixed(0)}',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color.lerp(color, Colors.black, 0.45),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget debtCard(dynamic d) {
    final isGive = d['type'] == 'GIVE';
    final settled = d['settled'] == true;
    final color = settled ? Colors.grey : (isGive ? giveColor : receiveColor);
    final due = d['due'] == null ? null : DateTime.parse(d['due']);
    final now = DateTime.now();
    final overdue =
        due != null &&
        !settled &&
        due.isBefore(DateTime(now.year, now.month, now.day));

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      color: color.withValues(alpha: 0.10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: color.withValues(alpha: 0.30)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: color,
                  child: Icon(
                    isGive ? Icons.arrow_upward : Icons.arrow_downward,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        d['person'],
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      if ((d['note'] as String).isNotEmpty)
                        Text(
                          d['note'],
                          style: TextStyle(color: Colors.grey.shade700),
                        ),
                    ],
                  ),
                ),
                Text(
                  'Rs ${(d['amount'] as num).toStringAsFixed(0)}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: Color.lerp(color, Colors.black, 0.45),
                  ),
                ),
              ],
            ),
            if (due != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Icon(
                      Icons.event,
                      size: 16,
                      color: overdue ? Colors.red : Colors.grey.shade600,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Due ${fmt(due)}${overdue ? ' (overdue)' : ''}',
                      style: TextStyle(
                        fontSize: 13,
                        color: overdue ? Colors.red : Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (!settled)
                  FilledButton.tonalIcon(
                    onPressed: () {
                      d['settled'] = true;
                      changed();
                    },
                    icon: const Icon(Icons.check),
                    label: const Text('Mark settled'),
                  )
                else
                  const Text(
                    'Settled',
                    style: TextStyle(
                      color: Colors.grey,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () {
                    debts.remove(d);
                    changed();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = visible;
    return Scaffold(
      appBar: AppBar(title: const Text('Debts')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: showDebtDialog,
        icon: const Icon(Icons.add),
        label: const Text('Add debt'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                summary('To Give', sum('GIVE'), giveColor, Icons.arrow_upward),
                const SizedBox(width: 12),
                summary(
                  'To Receive',
                  sum('RECEIVE'),
                  receiveColor,
                  Icons.arrow_downward,
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: ['All', 'To Give', 'To Receive', 'Settled']
                  .map(
                    (f) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(f),
                        selected: filter == f,
                        onSelected: (_) => setState(() => filter = f),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: items.isEmpty
                ? const Center(child: Text('No debts here'))
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 90),
                    itemCount: items.length,
                    itemBuilder: (context, i) => debtCard(items[i]),
                  ),
          ),
        ],
      ),
    );
  }
}

class AiTab extends StatefulWidget {
  const AiTab({super.key});

  @override
  State<AiTab> createState() => _AiTabState();
}

class _AiTabState extends State<AiTab> {
  static const aiColor = Color(0xFF6366F1);
  static const suggestions = [
    'How much did I spend today?',
    'Which category costs most?',
    'Give me a saving tip',
  ];

  final input = TextEditingController();
  final scroll = ScrollController();
  final List<Map<String, dynamic>> messages = [
    {
      'text':
          "Hi! I'm your expense assistant. Ask me about your spending, "
          "or tap a suggestion below.",
      'mine': false,
    },
  ];
  bool typing = false;

  @override
  void dispose() {
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  void scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scroll.hasClients) {
        scroll.animateTo(
          scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void send(String text) {
    final t = text.trim();
    if (t.isEmpty) return;
    setState(() {
      messages.add({'text': t, 'mine': true});
      typing = true;
    });
    input.clear();
    scrollDown();
    // design only: fake reply after a short delay
    Future.delayed(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      setState(() {
        typing = false;
        messages.add({
          'text':
              'Smart answers are coming soon. This screen is a design preview.',
          'mine': false,
        });
      });
      scrollDown();
    });
  }

  Widget bubble(String text, bool mine) {
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: mine ? aiColor : aiColor.withValues(alpha: 0.10),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(mine ? 16 : 4),
            bottomRight: Radius.circular(mine ? 4 : 16),
          ),
        ),
        child: Text(
          text,
          style: TextStyle(color: mine ? Colors.white : Colors.black87),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: aiColor.withValues(alpha: 0.15),
              child: const Icon(Icons.smart_toy, size: 18, color: aiColor),
            ),
            const SizedBox(width: 10),
            const Text('AI Assistant'),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: scroll,
              padding: const EdgeInsets.all(16),
              itemCount: messages.length + (typing ? 1 : 0),
              itemBuilder: (context, i) {
                if (i == messages.length) return bubble('Typing...', false);
                final m = messages[i];
                return bubble(m['text'], m['mine']);
              },
            ),
          ),
          if (messages.length == 1)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: suggestions
                    .map(
                      (s) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ActionChip(
                          label: Text(s),
                          onPressed: () => send(s),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: input,
                    textInputAction: TextInputAction.send,
                    onSubmitted: send,
                    decoration: InputDecoration(
                      hintText: 'Ask about your expenses...',
                      filled: true,
                      fillColor: aiColor.withValues(alpha: 0.08),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(28),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton.filledTonal(
                  icon: const Icon(Icons.mic_none),
                  onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Voice input coming soon')),
                  ),
                ),
                IconButton.filled(
                  style: IconButton.styleFrom(backgroundColor: aiColor),
                  icon: const Icon(Icons.send),
                  onPressed: () => send(input.text),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class SettingsTab extends StatefulWidget {
  const SettingsTab({super.key});

  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> {
  String name = '';

  @override
  void initState() {
    super.initState();
    loadName();
  }

  Future<void> loadName() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => name = prefs.getString('userName') ?? '');
  }

  void editName() {
    final controller = TextEditingController(text: name);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Your name'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final prefs = await SharedPreferences.getInstance();
              await prefs.setString('userName', controller.text.trim());
              setState(() => name = controller.text.trim());
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> replayOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarded', false);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('You will see the intro next time you open the app'),
      ),
    );
  }

  void confirmDeleteAll() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete all data?'),
        content: const Text(
          'This removes all expenses, categories and debts from this phone. '
          'The app will close.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              final prefs = await SharedPreferences.getInstance();
              await prefs.clear();
              SystemNavigator.pop();
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  Widget tile(
    IconData icon,
    Color color,
    String title,
    String subtitle,
    VoidCallback onTap,
  ) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: color.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: color.withValues(alpha: 0.25)),
      ),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color,
          child: Icon(icon, color: Colors.white),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }

  Widget sectionTitle(String text) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 8),
    child: Text(
      text,
      style: TextStyle(
        fontWeight: FontWeight.bold,
        color: Colors.grey.shade600,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xFF0EA5E9);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: accent.withValues(alpha: 0.10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: accent.withValues(alpha: 0.30)),
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              leading: CircleAvatar(
                radius: 26,
                backgroundColor: accent,
                child: Text(
                  name.isEmpty ? '?' : name[0].toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              title: Text(
                name.isEmpty ? 'Add your name' : name,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
              subtitle: const Text('Tap to edit your profile'),
              trailing: const Icon(Icons.edit_outlined),
              onTap: editName,
            ),
          ),
          sectionTitle('GENERAL'),
          tile(
            Icons.slideshow,
            const Color(0xFF6366F1),
            'Replay intro',
            'Show the welcome screens again',
            replayOnboarding,
          ),
          tile(
            Icons.info_outline,
            const Color(0xFFF59E0B),
            'About',
            'Expense Tracker v1.0.0',
            () => showAboutDialog(
              context: context,
              applicationName: 'Expense Tracker',
              applicationVersion: '1.0.0',
              children: const [
                Text(
                  'A simple expense and debt tracker. '
                  'All your data stays on your phone.',
                ),
              ],
            ),
          ),
          sectionTitle('DATA'),
          tile(
            Icons.delete_outline,
            Colors.red,
            'Delete all data',
            'Remove everything and start fresh',
            confirmDeleteAll,
          ),
        ],
      ),
    );
  }
}
