import 'package:flutter/foundation.dart' as foundation;
import 'package:material_ui/material_ui.dart';

import 'menu_database.dart';

/// Validated values returned by the add or edit dialog.
typedef _DishInput = ({String name, String category, int priceCents});

class ManageMenuScreen extends StatefulWidget {
  const ManageMenuScreen({super.key, required this.onChanged});

  /// Signals that the planner should reload its menu when this screen closes.
  final VoidCallback onChanged;

  @override
  State<ManageMenuScreen> createState() => _ManageMenuScreenState();
}

class _ManageMenuScreenState extends State<ManageMenuScreen> {
  late Future<List<MenuItem>> _items = MenuDatabase.readMenu();
  bool _writing = false;

  void _reloadMenu() {
    final refreshedItems = MenuDatabase.readMenu();
    setState(() {
      _items = refreshedItems;
    });
  }

  /// Wait for SQLite to finish before reloading the menu and showing success.
  Future<void> _changeMenu({
    required Future<void> Function() write,
    required String operation,
    required String confirmation,
  }) async {
    if (_writing) return;

    setState(() {
      _writing = true;
    });

    try {
      await write();
    } catch (error, stackTrace) {
      foundation.debugPrint('MANAGE MENU ERROR ($operation): $error');
      foundation.debugPrintStack(stackTrace: stackTrace, maxFrames: 8);

      if (mounted) {
        _showMessage('Could not $operation. Try again.');
      }
      return;
    } finally {
      if (mounted) {
        setState(() {
          _writing = false;
        });
      }
    }

    if (!mounted) return;

    widget.onChanged();
    _reloadMenu();
    _showMessage(confirmation);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _editDish([MenuItem? dish]) async {
    final input = await showDialog<_DishInput>(
      context: context,
      builder: (_) => _DishEditorDialog(dish: dish),
    );

    if (!mounted || input == null) return;

    if (dish == null) {
      await _changeMenu(
        write: () => MenuDatabase.addMenuItem(
          name: input.name,
          category: input.category,
          priceCents: input.priceCents,
        ),
        operation: 'add dish',
        confirmation: 'Dish added.',
      );
      return;
    }

    await _changeMenu(
      write: () {
        foundation.debugPrint(
          'PRICE EDIT: ${dish.name} ${dish.priceCents} -> '
              '${input.priceCents} cents',
        );

        return MenuDatabase.updateMenuItem(
          id: dish.id,
          name: input.name,
          category: input.category,
          priceCents: input.priceCents,
        );
      },
      operation: 'update dish',
      confirmation: 'Dish updated to ${formatMoney(input.priceCents)}.',
    );
  }

  Future<void> _deleteDish(MenuItem dish) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete dish?'),
        content: Text('Remove ${dish.name} from the menu?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (!mounted || confirmed != true) return;

    await _changeMenu(
      write: () => MenuDatabase.deleteMenuItem(dish.id),
      operation: 'delete dish',
      confirmation: 'Dish deleted.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<void>(
      canPop: !_writing,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'Manage menu',
            style: TextStyle(fontFamily: 'serif'),
          ),
        ),
        body: SafeArea(
          child: FutureBuilder<List<MenuItem>>(
            future: _items,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snapshot.hasError) {
                return Center(
                  child: OutlinedButton(
                    onPressed: _reloadMenu,
                    child: const Text('Could not load menu. Retry'),
                  ),
                );
              }

              final items = snapshot.requireData;
              if (items.isEmpty) {
                return const Center(child: Text('No dishes on the menu.'));
              }

              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final dish = items[index];

                  return Card(
                    key: ValueKey(dish.id),
                    color: const Color(0xFFEEE3CB),
                    child: ListTile(
                      title: Text(dish.name),
                      subtitle: Text(
                        '${dish.category} · ${dish.formattedPrice}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Edit ${dish.name}',
                            onPressed: _writing ? null : () => _editDish(dish),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                          IconButton(
                            tooltip: 'Delete ${dish.name}',
                            onPressed: _writing ? null : () => _deleteDish(dish),
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _writing ? null : () => _editDish(),
          icon: const Icon(Icons.add),
          label: const Text('Add dish'),
        ),
      ),
    );
  }
}

/// Owns the input controllers so they stay alive until the dialog closes.
class _DishEditorDialog extends StatefulWidget {
  const _DishEditorDialog({required this.dish});

  final MenuItem? dish;

  @override
  State<_DishEditorDialog> createState() => _DishEditorDialogState();
}

class _DishEditorDialogState extends State<_DishEditorDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _categoryController;
  late final TextEditingController _priceController;

  @override
  void initState() {
    super.initState();

    final dish = widget.dish;
    _nameController = TextEditingController(text: dish?.name ?? '');
    _categoryController = TextEditingController(text: dish?.category ?? '');

    // The input accepts a number, so remove the display-only dollar sign.
    _priceController = TextEditingController(
      text: dish == null ? '' : dish.formattedPrice.substring(1),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _categoryController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    // Read the latest text at the moment the user submits the form.
    final priceCents = parseMoneyCents(_priceController.text)!;
    Navigator.pop<_DishInput>(
      context,
      (
      name: _nameController.text.trim(),
      category: _categoryController.text.trim(),
      priceCents: priceCents,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.dish != null;

    return AlertDialog(
      scrollable: true,
      title: Text(isEditing ? 'Edit dish' : 'Add dish'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Dish name'),
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Enter a dish name.';
                }
                return null;
              },
            ),
            TextFormField(
              controller: _categoryController,
              decoration: const InputDecoration(
                labelText: 'Category',
                hintText: 'Drinks',
              ),
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Enter a category.';
                }
                return null;
              },
            ),
            TextFormField(
              controller: _priceController,
              decoration: const InputDecoration(
                labelText: 'Price in CAD',
                hintText: '5.25',
              ),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              validator: (value) {
                final cents = parseMoneyCents(value ?? '');
                if (cents == null || cents <= 0) {
                  return 'Enter a positive price like 5.25.';
                }
                return null;
              },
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
          onPressed: _submit,
          child: Text(isEditing ? 'Save changes' : 'Add dish'),
        ),
      ],
    );
  }
}