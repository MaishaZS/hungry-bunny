import 'package:material_ui/material_ui.dart';

import 'menu_database.dart';

class EditPlanScreen extends StatefulWidget {
  const EditPlanScreen({super.key, required this.plan});

  final SavedPlan plan;

  @override
  State<EditPlanScreen> createState() => _EditPlanScreenState();
}

class _EditPlanScreenState extends State<EditPlanScreen> {
  late final TextEditingController _budgetController;
  late final Future<List<MenuItem>> _menu;
  late final List<SavedDish> _dishes;
  late DateTime _date;
  bool _saving = false;

  int get _totalCents =>
      _dishes.fold<int>(0, (total, dish) => total + dish.priceCents);

  @override
  void initState() {
    super.initState();
    _date = widget.plan.date;

    // Edit a copy so using Back leaves the saved plan intact.
    _dishes = List<SavedDish>.of(widget.plan.dishes);
    _budgetController = TextEditingController(
      text: formatMoney(widget.plan.budgetCents).substring(1),
    );
    _menu = MenuDatabase.readMenu();
  }

  @override
  void dispose() {
    _budgetController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _editDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100, 12, 31),
    );

    if (!mounted || date == null) return;
    setState(() {
      _date = date;
    });
  }

  bool _alreadySelected(MenuItem item) {
    return _dishes.any(
      (dish) => dish.name == item.name && dish.priceCents == item.priceCents,
    );
  }

  void _addDish(MenuItem item) {
    final budget = parseMoneyCents(_budgetController.text);
    if (budget == null || budget <= 0) {
      _showMessage('Enter a positive budget before adding a dish.');
      return;
    }

    if (item.priceCents > budget - _totalCents) {
      _showMessage('Adding ${item.name} would go over your budget.');
      return;
    }

    // Newly added dishes use the current menu price.
    setState(() {
      _dishes.add(SavedDish(name: item.name, priceCents: item.priceCents));
    });
  }

  Future<void> _saveChanges() async {
    final budget = parseMoneyCents(_budgetController.text);
    if (budget == null || budget <= 0) {
      _showMessage('Enter a positive budget, such as 20.00.');
      return;
    }

    if (_dishes.isEmpty) {
      _showMessage('Keep at least one dish in the plan.');
      return;
    }

    if (_totalCents > budget) {
      _showMessage('The selected dishes total more than your budget.');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
    });

    try {
      final updated = await MenuDatabase.updatePlan(
        planId: widget.plan.id,
        date: _date,
        budgetCents: budget,
        dishes: _dishes,
      );

      if (!mounted) return;
      if (!updated) {
        _showMessage('A different plan already uses that date.');
        return;
      }

      // Return the saved date so an active date search can follow the edit.
      Navigator.pop<DateTime>(context, _date);
    } catch (error) {
      debugPrint('Could not update plan ${widget.plan.id}: $error');
      if (mounted) _showMessage('Could not update the plan. Try again.');
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dates = MaterialLocalizations.of(context);

    return PopScope<DateTime>(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Edit plan', style: TextStyle(fontFamily: 'serif')),
        ),
        body: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.all(16),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              OutlinedButton.icon(
                onPressed: _saving ? null : _editDate,
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(dates.formatFullDate(_date)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _budgetController,
                enabled: !_saving,
                decoration: const InputDecoration(
                  labelText: 'Daily budget in CAD',
                  border: OutlineInputBorder(),
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Selected dishes',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (_dishes.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text('Select a dish from the menu below.'),
                ),
              for (var index = 0; index < _dishes.length; index++)
                Card(
                  color: const Color(0xFFEEE3CB),
                  child: ListTile(
                    title: Text(_dishes[index].name),
                    subtitle: Text(formatMoney(_dishes[index].priceCents)),
                    trailing: IconButton(
                      tooltip: 'Remove ${_dishes[index].name}',
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: _saving
                          ? null
                          : () {
                              setState(() {
                                _dishes.removeAt(index);
                              });
                            },
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              Text(
                'Add from menu',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              FutureBuilder<List<MenuItem>>(
                future: _menu,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return const Text('Could not load the current menu.');
                  }

                  final items = snapshot.requireData;
                  if (items.isEmpty) {
                    return const Text(
                      'There are no dishes on the current menu.',
                    );
                  }

                  return Column(
                    children: [
                      for (final item in items)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(item.name),
                          subtitle: Text(item.formattedPrice),
                          trailing: IconButton(
                            tooltip: 'Add ${item.name}',
                            icon: const Icon(Icons.add_circle_outline),
                            onPressed: _saving || _alreadySelected(item)
                                ? null
                                : () => _addDish(item),
                          ),
                        ),
                    ],
                  );
                },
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
                  onPressed: _saving ? null : _saveChanges,
                  child: Text(_saving ? 'Saving…' : 'Save changes'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
