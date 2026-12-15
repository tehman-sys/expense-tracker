import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const MyApp());

const defaultCategories = ['Food', 'Grocery', 'Clothes', 'Shoes', 'Other'];

const categoryIcons = <String, IconData>{
  'Food': Icons.restaurant,
  'Grocery': Icons.shopping_cart,
  'Clothes': Icons.checkroom,
  'Shoes': Icons.directions_walk,
  'Other': Icons.category,
};

const monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December'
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

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final savedCategories = prefs.getString('categories');
    setState(() {
      expenses = jsonDecode(prefs.getString('expenses') ?? '[]');
      if (savedCategories != null) {
        categories = List<String>.from(jsonDecode(savedCategories));
      }
    });
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('expenses', jsonEncode(expenses));
    await prefs.setString('categories', jsonEncode(categories));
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
              onChanged: changed,
            ),
            CategoriesTab(
              categories: categories,
              expenses: expenses,
              onChanged: changed,
            ),
            const AiTab(),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) => setState(() => tab = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.category_outlined),
              selectedIcon: Icon(Icons.category),
              label: 'Categories',
            ),
            NavigationDestination(
              icon: Icon(Icons.smart_toy_outlined),
              selectedIcon: Icon(Icons.smart_toy),
              label: 'AI Bot',
            ),
          ],
        ),
      ),
    );
  }
}

/* ---------------- Home tab: list, month + date filters ---------------- */

class HomeTab extends StatefulWidget {
  final List<dynamic> expenses;
  final List<String> categories;
  final VoidCallback onChanged;

  const HomeTab({
    super.key,
    required this.expenses,
    required this.categories,
    required this.onChanged,
  });

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
    DateTime selected = DateTime(
    DateTime.now().year, DateTime.now().month, DateTime.now().day);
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
      0.0, (sum, i) => sum + (expenses[i]['amount'] as num).toDouble());

   void changeDay(int step) {
    setState(() => selected =
        DateTime(selected.year, selected.month, selected.day + step));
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
      initialDateRange: range ??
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
            : (current['amount'] as num).toStringAsFixed(0));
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
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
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
                      ? DateTime(selected.year, selected.month, selected.day,
                          now.hour, now.minute, now.second)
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
                        fontSize: 18, fontWeight: FontWeight.w600),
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
                        fontSize: 24, fontWeight: FontWeight.bold),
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
                      return Card(
                        margin: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 4),
                        child: ListTile(
                          onTap: () => showExpenseDialog(index: i),
                          leading: CircleAvatar(
                            child: Icon(iconFor(e['category'])),
                          ),
                          title: Text(e['title']),
                          subtitle: Text(
                              '${e['category']} • ${e['date'].substring(0, 10)}'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Rs ${(e['amount'] as num).toStringAsFixed(0)}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold),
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

/* ---------------- Categories tab: add / delete ---------------- */

class CategoriesTab extends StatelessWidget {
  final List<String> categories;
  final List<dynamic> expenses;
  final VoidCallback onChanged;

  const CategoriesTab({
    super.key,
    required this.categories,
    required this.expenses,
    required this.onChanged,
  });

  void addCategory(BuildContext context) {
    final name = TextEditingController();
    String? error;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: const Text('Add category'),
          content: TextField(
            controller: name,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: 'Category name',
              errorText: error,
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
                if (categories
                    .any((c) => c.toLowerCase() == value.toLowerCase())) {
                  setDialog(() => error = 'Category already exists');
                  return;
                }
                categories.add(value);
                onChanged();
                Navigator.pop(context);
              },
              child: const Text('Save'),
            ),
          ],
        ),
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
          final count = expenses.where((e) => e['category'] == name).length;
          return Card(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: ListTile(
              leading: CircleAvatar(child: Icon(iconFor(name))),
              title: Text(name),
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
        onPressed: () => addCategory(context),
        child: const Icon(Icons.add),
      ),
    );
  }
}

/* ---------------- AI Bot tab: placeholder for now ---------------- */

class AiTab extends StatelessWidget {
  const AiTab({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('AI Assistant')),
      body: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.smart_toy_outlined, size: 64),
            SizedBox(height: 12),
            Text('AI assistant coming soon'),
          ],
        ),
      ),
    );
  }
}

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
    _Slide(Icons.account_balance_wallet_outlined, 'Track your spending',
        'Add your daily expenses in a few taps and see where your money goes.'),
    _Slide(Icons.category_outlined, 'Organise with categories',
        'Use the default categories or create your own.'),
    _Slide(Icons.date_range, 'Filter by day or range',
        'Check any day or date range and see the total instantly.'),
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
                          child:
                              Icon(s.icon, size: 80, color: colors.primary),
                        ),
                        const SizedBox(height: 40),
                        Text(
                          s.title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 26, fontWeight: FontWeight.bold),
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