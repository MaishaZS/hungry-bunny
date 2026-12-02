import 'package:material_ui/material_ui.dart';

import 'menu_database.dart';

class SavedPlansScreen extends StatefulWidget {
  const SavedPlansScreen({super.key});

  @override
  State<SavedPlansScreen> createState() => _SavedPlansScreenState();
}

class _SavedPlansScreenState extends State<SavedPlansScreen> {
  DateTime? _filterDate;
  late Future<List<SavedPlan>> _plans = MenuDatabase.readPlans();

  void _loadPlans({DateTime? date}) {
    setState(() {
      _filterDate = date;
      _plans = MenuDatabase.readPlans(date: date);
    });
  }

  Future<void> _findByDate() async {
    final chosenDate = await showDatePicker(
      context: context,
      initialDate: _filterDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100, 12, 31),
    );

    if (!mounted || chosenDate == null) return;
    _loadPlans(date: chosenDate);
  }

  @override
  Widget build(BuildContext context) {
    final dates = MaterialLocalizations.of(context);
    final filterDate = _filterDate;
    final filterLabel = filterDate == null
        ? 'Newest first'
        : dates.formatFullDate(filterDate);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Saved plans', style: TextStyle(fontFamily: 'serif')),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: () => _loadPlans(),
                    child: const Text('All plans'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _findByDate,
                    icon: const Icon(Icons.calendar_today_outlined),
                    label: const Text('Find by date'),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(filterLabel),
            ),
            Expanded(
              child: FutureBuilder<List<SavedPlan>>(
                future: _plans,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (snapshot.hasError) {
                    return Center(
                      child: OutlinedButton(
                        onPressed: () => _loadPlans(date: filterDate),
                        child: const Text('Could not load plans. Retry'),
                      ),
                    );
                  }

                  final plans = snapshot.requireData;
                  if (plans.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          filterDate == null
                              ? 'You haven’t saved any plans yet.'
                              : 'No plan found for this date.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    itemCount: plans.length,
                    itemBuilder: (context, index) {
                      final plan = plans[index];

                      return Card(
                        color: const Color(0xFFEEE3CB),
                        child: ExpansionTile(
                          key: PageStorageKey<int>(plan.id),
                          title: Text(dates.formatFullDate(plan.date)),
                          subtitle: Text(
                            'Total ${formatMoney(plan.totalCents)}'
                            ' · Budget ${formatMoney(plan.budgetCents)}',
                          ),
                          children: [
                            for (final dish in plan.dishes)
                              ListTile(
                                dense: true,
                                title: Text(dish.name),
                                trailing: Text(formatMoney(dish.priceCents)),
                              ),
                          ],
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
    );
  }
}
