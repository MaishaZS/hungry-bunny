import 'package:material_ui/material_ui.dart';

import 'manage_menu_screen.dart';
import 'menu_database.dart';
import 'saved_plans_screen.dart';

void main() {
  runApp(const HungryBunnyApp());
}

class HungryBunnyApp extends StatelessWidget {
  const HungryBunnyApp({super.key, this.loadMenu = MenuDatabase.readMenu});

  final Future<List<MenuItem>> Function() loadMenu;

  static const cream = Color(0xFFF7EFD9);
  static const olive = Color(0xFF515740);
  static const darkBrown = Color(0xFF302C24);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hungry Bunny',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: olive,
          primary: olive,
          surface: cream,
          onSurface: darkBrown,
        ),
        scaffoldBackgroundColor: cream,
      ),
      home: HungryBunnyHome(loadMenu: loadMenu),
    );
  }
}

class HungryBunnyHome extends StatefulWidget {
  const HungryBunnyHome({super.key, required this.loadMenu});

  final Future<List<MenuItem>> Function() loadMenu;

  @override
  State<HungryBunnyHome> createState() => _HungryBunnyHomeState();
}

class _HungryBunnyHomeState extends State<HungryBunnyHome> {
  late Future<List<MenuItem>> _menu;
  final Map<int, MenuItem> _selected = {};

  DateTime? _date;
  int? _budgetCents;
  bool _saving = false;
  bool _refreshingMenu = false;

  int get _totalCents =>
      _selected.values.fold<int>(0, (sum, item) => sum + item.priceCents);

  @override
  void initState() {
    super.initState();
    _menu = widget.loadMenu();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pickDate() async {
    final chosenDate = await showDatePicker(
      context: context,
      initialDate: _date ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100, 12, 31),
    );

    if (!mounted || chosenDate == null) return;
    setState(() => _date = chosenDate);
  }

  Future<void> _setBudget() async {
    final formKey = GlobalKey<FormState>();
    final currentBudget = _budgetCents;
    var input = currentBudget == null
        ? ''
        : formatMoney(currentBudget).substring(1);

    final budget = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Daily budget'),
        content: Form(
          key: formKey,
          child: TextFormField(
            initialValue: input,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Budget in CAD',
              hintText: '20.00',
            ),
            onChanged: (value) => input = value,
            validator: (value) {
              final cents = parseMoneyCents(value ?? '');

              if (cents == null || cents <= 0) {
                return 'Enter an amount greater than zero.';
              }
              if (cents < _totalCents) {
                return 'Remove a dish before lowering the budget this far.';
              }
              return null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext, parseMoneyCents(input));
              }
            },
            child: const Text('Set budget'),
          ),
        ],
      ),
    );

    if (!mounted || budget == null) return;
    setState(() => _budgetCents = budget);
  }

  void _toggleItem(MenuItem item) {
    if (_selected.containsKey(item.id)) {
      setState(() => _selected.remove(item.id));
      return;
    }

    final budget = _budgetCents;
    if (budget == null) {
      _showMessage('Set a daily budget before adding dishes.');
      return;
    }

    if (item.priceCents > budget - _totalCents) {
      _showMessage('Adding ${item.name} would go over your budget.');
      return;
    }

    setState(() => _selected[item.id] = item);
  }

  Future<void> _savePlan() async {
    final date = _date;
    final budget = _budgetCents;

    if (date == null || budget == null || _selected.isEmpty) {
      _showMessage('Pick a date, set a budget, and select at least one dish.');
      return;
    }

    setState(() => _saving = true);
    try {
      final saved = await MenuDatabase.savePlan(
        date: date,
        budgetCents: budget,
        items: _selected.values.toList(),
      );

      if (!mounted) return;
      _showMessage(
        saved ? 'Order plan saved.' : 'A plan already exists for this date.',
      );
    } catch (_) {
      if (mounted) _showMessage('Could not save the plan. Try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _openMenuManagement() async {
    var changed = false;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ManageMenuScreen(onChanged: () => changed = true),
      ),
    );
    if (!mounted || !changed) return;

    final refreshedMenu = widget.loadMenu();
    setState(() {
      _menu = refreshedMenu;
      _refreshingMenu = true;
    });

    try {
      final items = await refreshedMenu;
      if (!mounted) return;

      final byId = {for (final item in items) item.id: item};
      final previousCount = _selected.length;
      setState(() {
        _selected.removeWhere((id, previous) {
          final current = byId[id];
          return current == null ||
              current.name != previous.name ||
              current.priceCents != previous.priceCents;
        });
      });
      if (previousCount != _selected.length) {
        _showMessage('Changed or deleted dishes were removed from your draft.');
      }
    } catch (_) {
      if (mounted) setState(_selected.clear);
    } finally {
      if (mounted) setState(() => _refreshingMenu = false);
    }
  }

  void _openSavedPlans() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const SavedPlansScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final date = _date;
    final budget = _budgetCents;
    final dateLabel = date == null
        ? 'Pick date'
        : MaterialLocalizations.of(context).formatShortDate(date);

    return Scaffold(
      appBar: AppBar(
        leading: const Center(
          child: CustomPaint(size: Size(40, 40), painter: BunnyLogoPainter()),
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Hungry Bunny', style: TextStyle(fontFamily: 'serif')),
            Text('Meal Planner', style: TextStyle(fontSize: 13)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : _openSavedPlans,
            child: const Text('Saved plans'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: _saving ? null : _pickDate,
                    child: Text(dateLabel),
                  ),
                  OutlinedButton(
                    onPressed: _saving ? null : _setBudget,
                    child: Text(
                      budget == null
                          ? 'Set budget'
                          : 'Budget ${formatMoney(budget)}',
                    ),
                  ),
                  TextButton(
                    onPressed: _saving || _refreshingMenu
                        ? null
                        : _openMenuManagement,
                    child: const Text('Manage menu'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: FutureBuilder<List<MenuItem>>(
                future: _menu,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (snapshot.hasError) {
                    return const Center(
                      child: Text('Could not load the menu. Reopen the app.'),
                    );
                  }

                  final items = snapshot.requireData;
                  if (items.isEmpty) {
                    return const Center(child: Text('The menu is empty.'));
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = items[index];

                      return Card(
                        color: const Color(0xFFEEE3CB),
                        child: CheckboxListTile(
                          value: _selected.containsKey(item.id),
                          onChanged: _saving || _refreshingMenu
                              ? null
                              : (_) => _toggleItem(item),
                          title: Text(item.name),
                          subtitle: Row(
                            children: [
                              Expanded(child: Text(item.category)),
                              Text(item.formattedPrice),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Row(
            children: [
              Expanded(child: Text('Total ${formatMoney(_totalCents)}')),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _saving || _refreshingMenu ? null : _savePlan,
                child: Text(_saving ? 'Saving…' : 'Save plan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class BunnyLogoPainter extends CustomPainter {
  const BunnyLogoPainter();

  // Draw the bunny's ears, head, and face inside the logo area.
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 96, size.height / 96);

    final outline = Paint()
      ..color = HungryBunnyApp.olive
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    final face = Paint()..color = HungryBunnyApp.cream;
    final details = Paint()..color = HungryBunnyApp.olive;

    canvas.drawOval(const Rect.fromLTWH(28, 8, 14, 42), outline);
    canvas.drawOval(const Rect.fromLTWH(53, 8, 14, 42), outline);

    const head = Rect.fromLTWH(21, 36, 54, 44);
    canvas.drawOval(head, face);
    canvas.drawOval(head, outline);

    canvas.drawCircle(const Offset(38, 56), 2, details);
    canvas.drawCircle(const Offset(58, 56), 2, details);
    canvas.drawOval(const Rect.fromLTWH(45, 62, 6, 4), details);

    final mouth = Path()
      ..moveTo(48, 66)
      ..quadraticBezierTo(45, 72, 41, 68)
      ..moveTo(48, 66)
      ..quadraticBezierTo(51, 72, 55, 68);
    canvas.drawPath(mouth, outline);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant BunnyLogoPainter oldDelegate) => false;
}
