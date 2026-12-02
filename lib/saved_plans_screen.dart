import 'package:material_ui/material_ui.dart';

import 'edit_plan_screen.dart';
import 'menu_database.dart';

class SavedPlansScreen extends StatefulWidget {
  const SavedPlansScreen({super.key});

  @override
  State<SavedPlansScreen> createState() => _SavedPlansScreenState();
}

class _SavedPlansScreenState extends State<SavedPlansScreen> {
  DateTime? _filterDate;
  late Future<List<SavedPlan>> _plans = MenuDatabase.readPlans();
  bool _deleting = false;

  // A null date loads the full history in newest-first order.
  void _loadPlans({DateTime? date}) {
    final query = MenuDatabase.readPlans(date: date);
    setState(() {
      _filterDate = date;
      _plans = query;
    });
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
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

  Future<void> _editPlan(SavedPlan plan) async {
    final savedDate = await Navigator.of(context).push<DateTime>(
      MaterialPageRoute<DateTime>(builder: (_) => EditPlanScreen(plan: plan)),
    );

    if (!mounted || savedDate == null) return;

    // If the user came from a date search, show the plan on its new date.
    _loadPlans(date: _filterDate == null ? null : savedDate);
    _showMessage('Plan updated.');
  }

  Future<void> _deletePlan(SavedPlan plan) async {
    final dateLabel = MaterialLocalizations.of(context)
        .formatFullDate(plan.date);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete plan?'),
        content: Text('Delete your meal plan for $dateLabel?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete plan'),
          ),
        ],
      ),
    );

    if (!mounted || confirmed != true) return;

    setState(() {
      _deleting = true;
    });

    try {
      await MenuDatabase.deletePlan(plan.id);
      if (!mounted) return;

      // Refresh the current search so it reflects the deletion immediately.
      _loadPlans(date: _filterDate);
      _showMessage('Plan deleted.');
    } catch (error) {
      debugPrint('Could not delete plan ${plan.id}: $error');
      if (mounted) _showMessage('Could not delete the plan. Try again.');
    } finally {
      if (mounted) {
        setState(() {
          _deleting = false;
        });
      }
    }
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
                    onPressed: _deleting ? null : () => _loadPlans(),
                    child: const Text('All plans'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _deleting ? null : _findByDate,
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
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                              child: Wrap(
                                spacing: 8,
                                children: [
                                  TextButton(
                                    onPressed: _deleting
                                        ? null
                                        : () => _editPlan(plan),
                                    child: const Text('Edit plan'),
                                  ),
                                  TextButton(
                                    onPressed: _deleting
                                        ? null
                                        : () => _deletePlan(plan),
                                    child: const Text('Delete plan'),
                                  ),
                                ],
                              ),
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
