import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/database_helper.dart';
import '../data/menu_cloner.dart';
import '../models/models.dart';
import '../theme.dart';
import 'receipt_modal.dart';

class AdminDashboardScreen extends StatefulWidget {
  final User user;
  const AdminDashboardScreen({super.key, required this.user});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 6, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: QuickTillTheme.text,
        foregroundColor: Colors.white,
        title: const Text('Admin Hub'),
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.grey,
          tabs: const [
            Tab(text: 'Sales'),
            Tab(text: 'History'),
            Tab(text: 'Menu'),
            Tab(text: 'Stock'),
            Tab(text: 'Staff & Stall'),
            Tab(text: 'Clone Menu'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _SalesTab(),
          _HistoryTab(),
          _MenuTab(),
          _StockTab(),
          _StaffStallTab(),
          _CloneTab(),
        ],
      ),
    );
  }
}

class _SalesTab extends StatefulWidget {
  @override
  State<_SalesTab> createState() => _SalesTabState();
}

class _SalesTabState extends State<_SalesTab> {
  String _date = DateTime.now().toIso8601String().substring(0, 10);
  Map<String, dynamic>? _report;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final report = await DatabaseHelper.instance.zReading(_date);
    if (!mounted) return;
    setState(() => _report = report);
  }

  @override
  Widget build(BuildContext context) {
    final money = NumberFormat.currency(symbol: '₱', decimalDigits: 2);
    if (_report == null) return const Center(child: CircularProgressIndicator());
    final totals = _report!['totals'] as Map<String, dynamic>;
    final topItems = _report!['top_items'] as List;
    final peakHours = _report!['peak_hours'] as List;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Z-Reading', style: Theme.of(context).textTheme.titleLarge),
            ),
            OutlinedButton.icon(
              onPressed: () async {
                final chosen = await showDatePicker(
                  context: context,
                  initialDate: DateTime.parse(_date),
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now(),
                );
                if (chosen != null) {
                  setState(() => _date = chosen.toIso8601String().substring(0, 10));
                  await _load();
                }
              },
              icon: const Icon(Icons.calendar_today),
              label: Text(_date),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _metric('Gross Sales', money.format(totals['gross'])),
            _metric('Discounts', money.format(totals['discounts'])),
            _metric('Net Sales', money.format(totals['net'])),
            _metric('Cash Total', money.format(totals['cash'])),
            _metric('GCash Total', money.format(totals['gcash'])),
            _metric('Voided Orders', '${totals['void_count']}'),
          ],
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Top 5 Revenue Items', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                for (final row in topItems)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Expanded(child: Text(row['name'].toString())),
                        Text('${row['quantity']} sold',
                            style: const TextStyle(color: QuickTillTheme.secondary)),
                        const SizedBox(width: 16),
                        Text(money.format(row['revenue']),
                            style: const TextStyle(fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()])),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Peak Hours', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                for (final row in peakHours)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Expanded(child: Text('${row['hour']}:00')),
                        Text('${row['orders']} orders'),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _metric(String label, String value) {
    return SizedBox(
      width: 180,
      height: 96,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(label, style: const TextStyle(color: QuickTillTheme.secondary)),
              const SizedBox(height: 6),
              Text(value,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()])),
            ],
          ),
        ),
      ),
    );
  }
}

class _HistoryTab extends StatefulWidget {
  @override
  State<_HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<_HistoryTab> {
  List<Order> _orders = [];
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final orders = await DatabaseHelper.instance.getOrders(query: _search.text);
    if (!mounted) return;
    setState(() => _orders = orders);
  }

  Future<void> _voidOrder(Order order) async {
    final pin = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Void this order?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Order ${order.receiptNo} will be marked VOIDED and ingredient stock restored.'),
            const SizedBox(height: 12),
            TextField(
              controller: pin,
              obscureText: true,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Admin PIN'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: QuickTillTheme.danger),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Void Order'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (!await DatabaseHelper.instance.verifyAdminPin(pin.text)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Admin PIN invalid')));
      return;
    }
    await DatabaseHelper.instance.voidOrder(order.id);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final money = NumberFormat.currency(symbol: '₱', decimalDigits: 2);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: _search,
            onChanged: (_) => _load(),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search receipt or cashier',
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: _orders.length,
            itemBuilder: (_, index) {
              final order = _orders[index];
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: ListTile(
                  title: Text(order.receiptNo, style: const TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: Text('${order.cashierName ?? 'Cashier'} • ${order.paymentMethod} • ${order.createdAt}'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(money.format(order.totalAmount),
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: order.status == 'VOIDED' ? QuickTillTheme.danger : QuickTillTheme.cash,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          )),
                      const SizedBox(width: 8),
                      if (order.status == 'COMPLETED')
                        IconButton(
                          tooltip: 'Void Order',
                          onPressed: () => _voidOrder(order),
                          icon: const Icon(Icons.cancel_outlined, color: QuickTillTheme.danger),
                        ),
                    ],
                  ),
                  onTap: () async {
                    final settings = await DatabaseHelper.instance.getSettings();
                    final items = await DatabaseHelper.instance.getOrderItems(order.id);
                    if (!context.mounted) return;
                    showDialog<void>(
                      context: context,
                      builder: (_) => ReceiptModal(
                        order: order,
                        items: items,
                        settings: settings,
                        cashierName: order.cashierName ?? 'Cashier',
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _MenuTab extends StatefulWidget {
  @override
  State<_MenuTab> createState() => _MenuTabState();
}

class _MenuTabState extends State<_MenuTab> {
  List<Category> _categories = [];
  List<MenuItem> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final categories = await DatabaseHelper.instance.getCategories();
    final items = await DatabaseHelper.instance.getMenuItems();
    if (!mounted) return;
    setState(() {
      _categories = categories;
      _items = items;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            const Expanded(child: Text('Menu & Categories', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
            OutlinedButton.icon(
              onPressed: () => _editCategory(null),
              icon: const Icon(Icons.add),
              label: const Text('Category'),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: () => _editItem(null),
              icon: const Icon(Icons.add),
              label: const Text('Menu Item'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (final category in _categories)
          Card(
            child: ExpansionTile(
              title: Text(category.name, style: const TextStyle(fontWeight: FontWeight.w800)),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(onPressed: () => _editCategory(category), icon: const Icon(Icons.edit_outlined)),
                  IconButton(onPressed: () => DatabaseHelper.instance.deleteCategory(category.id).then((_) => _load()),
                      icon: const Icon(Icons.delete_outline, color: QuickTillTheme.danger)),
                ],
              ),
              children: [
                for (final item in _items.where((item) => item.categoryId == category.id))
                  ListTile(
                    title: Text(item.name),
                    subtitle: Text('₱${item.price.toStringAsFixed(2)}'),
                    trailing: IconButton(onPressed: () => _editItem(item), icon: const Icon(Icons.edit_outlined)),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _editCategory(Category? category) async {
    final name = TextEditingController(text: category?.name ?? '');
    final order = TextEditingController(text: '${category?.sortOrder ?? _categories.length + 1}');
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(category == null ? 'Add Category' : 'Edit Category'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
            const SizedBox(height: 8),
            TextField(controller: order, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Sort Order')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ),
    );
    if (saved != true || name.text.trim().isEmpty) return;
    await DatabaseHelper.instance.setCategory(Category(
      id: category?.id ?? 0,
      name: name.text.trim(),
      sortOrder: int.tryParse(order.text) ?? 0,
    ));
    await _load();
  }

  Future<void> _editItem(MenuItem? item) async {
    if (_categories.isEmpty) return;
    final name = TextEditingController(text: item?.name ?? '');
    final price = TextEditingController(text: item?.price.toStringAsFixed(2) ?? '');
    var categoryId = item?.categoryId ?? _categories.first.id;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, setDialogState) => AlertDialog(
          title: Text(item == null ? 'Add Menu Item' : 'Edit Menu Item'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
              const SizedBox(height: 8),
              TextField(controller: price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Price')),
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                initialValue: categoryId,
                items: _categories.map((category) => DropdownMenuItem(value: category.id, child: Text(category.name))).toList(),
                onChanged: (value) => setDialogState(() => categoryId = value ?? categoryId),
                decoration: const InputDecoration(labelText: 'Category'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    final parsedPrice = double.tryParse(price.text);
    if (saved != true || name.text.trim().isEmpty || parsedPrice == null || parsedPrice <= 0) return;
    await DatabaseHelper.instance.setMenuItem(MenuItem(
      id: item?.id ?? 0,
      categoryId: categoryId,
      name: name.text.trim(),
      price: parsedPrice,
      colorHex: item?.colorHex ?? '#F59E0B',
      isAvailable: item?.isAvailable ?? true,
    ));
    await _load();
  }
}

class _StockTab extends StatefulWidget {
  @override
  State<_StockTab> createState() => _StockTabState();
}

class _StockTabState extends State<_StockTab> {
  List<Ingredient> _ingredients = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ingredients = await DatabaseHelper.instance.getIngredients();
    if (!mounted) return;
    setState(() => _ingredients = ingredients);
  }

  Future<void> _edit(Ingredient? ingredient) async {
    final name = TextEditingController(text: ingredient?.name ?? '');
    final unit = TextEditingController(text: ingredient?.unit ?? 'pcs');
    final stock = TextEditingController(text: '${ingredient?.currentStock ?? 0}');
    final threshold = TextEditingController(text: '${ingredient?.lowStockThreshold ?? 5}');
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(ingredient == null ? 'Add Ingredient' : 'Edit Ingredient'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
            const SizedBox(height: 8),
            TextField(controller: unit, decoration: const InputDecoration(labelText: 'Unit')),
            const SizedBox(height: 8),
            TextField(controller: stock, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Current Stock')),
            const SizedBox(height: 8),
            TextField(controller: threshold, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Low-Stock Threshold')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ),
    );
    if (saved != true) return;
    await DatabaseHelper.instance.setIngredient(Ingredient(
      id: ingredient?.id ?? 0,
      name: name.text.trim(),
      unit: unit.text.trim(),
      currentStock: double.tryParse(stock.text) ?? 0,
      lowStockThreshold: double.tryParse(threshold.text) ?? 5,
    ));
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            const Expanded(child: Text('Ingredient Stock', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
            FilledButton.icon(onPressed: () => _edit(null), icon: const Icon(Icons.add), label: const Text('Ingredient')),
          ],
        ),
        const SizedBox(height: 12),
        for (final ingredient in _ingredients)
          Card(
            child: ListTile(
              leading: Icon(
                ingredient.currentStock <= ingredient.lowStockThreshold
                    ? Icons.warning_amber
                    : Icons.inventory_2_outlined,
                color: ingredient.currentStock <= ingredient.lowStockThreshold
                    ? QuickTillTheme.warning
                    : QuickTillTheme.text,
              ),
              title: Text(ingredient.name),
              subtitle: Text('${ingredient.currentStock} ${ingredient.unit} • Low: ${ingredient.lowStockThreshold}'),
              trailing: IconButton(onPressed: () => _edit(ingredient), icon: const Icon(Icons.edit_outlined)),
            ),
          ),
      ],
    );
  }
}

class _StaffStallTab extends StatefulWidget {
  @override
  State<_StaffStallTab> createState() => _StaffStallTabState();
}

class _StaffStallTabState extends State<_StaffStallTab> {
  List<User> _users = [];
  final _stallName = TextEditingController();
  final _currency = TextEditingController();
  final _gcashName = TextEditingController();
  final _gcashNumber = TextEditingController();
  final _footer = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final settings = await DatabaseHelper.instance.getSettings();
    final users = await DatabaseHelper.instance.getUsers(activeOnly: false);
    if (!mounted) return;
    setState(() {
      _users = users.where((user) => user.isActive).toList();
    });
    _stallName.text = settings.stallName;
    _currency.text = settings.currencySymbol;
    _gcashName.text = settings.gcashAccountName;
    _gcashNumber.text = settings.gcashNumber;
    _footer.text = settings.receiptFooter;
  }

  Future<void> _saveSettings() async {
    await DatabaseHelper.instance.saveSettings(StallSettings(
      stallName: _stallName.text.trim(),
      currencySymbol: _currency.text.trim().isEmpty ? '₱' : _currency.text.trim(),
      gcashAccountName: _gcashName.text.trim(),
      gcashNumber: _gcashNumber.text.trim(),
      receiptFooter: _footer.text.trim(),
    ));
    await _load();
  }

  Future<void> _editUser(User? user) async {
    final name = TextEditingController(text: user?.name ?? '');
    final pin = TextEditingController();
    var role = user?.role ?? 'EMPLOYEE';
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, setDialogState) => AlertDialog(
          title: Text(user == null ? 'Add Staff' : 'Edit Staff PIN'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
              const SizedBox(height: 8),
              TextField(controller: pin, obscureText: true, keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'PIN')),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: role,
                items: const [
                  DropdownMenuItem(value: 'EMPLOYEE', child: Text('Employee')),
                  DropdownMenuItem(value: 'ADMIN', child: Text('Administrator')),
                ],
                onChanged: (value) => setDialogState(() => role = value ?? role),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (saved != true || name.text.trim().isEmpty || pin.text.isEmpty) return;
    await DatabaseHelper.instance.setUser(id: user?.id, name: name.text.trim(), role: role, pin: pin.text);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Stall Settings', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        TextField(controller: _stallName, decoration: const InputDecoration(labelText: 'Stall Name')),
        const SizedBox(height: 8),
        TextField(controller: _currency, decoration: const InputDecoration(labelText: 'Currency Symbol')),
        const SizedBox(height: 8),
        TextField(controller: _gcashName, decoration: const InputDecoration(labelText: 'GCash Account Name')),
        const SizedBox(height: 8),
        TextField(controller: _gcashNumber, decoration: const InputDecoration(labelText: 'GCash Number')),
        const SizedBox(height: 8),
        TextField(controller: _footer, decoration: const InputDecoration(labelText: 'Receipt Footer')),
        const SizedBox(height: 12),
        FilledButton(onPressed: _saveSettings, child: const Text('Save Stall Settings')),
        const SizedBox(height: 24),
        Row(
          children: [
            const Expanded(child: Text('Staff', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
            FilledButton.icon(onPressed: () => _editUser(null), icon: const Icon(Icons.add), label: const Text('Staff')),
          ],
        ),
        for (final user in _users)
          Card(
            child: ListTile(
              title: Text(user.name),
              subtitle: Text(user.role),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(onPressed: () => _editUser(user), icon: const Icon(Icons.edit_outlined)),
                  IconButton(
                    onPressed: () async {
                      try {
                        await DatabaseHelper.instance.deleteUser(user.id);
                        await _load();
                      } catch (error) {
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$error')));
                      }
                    },
                    icon: const Icon(Icons.person_remove_outlined, color: QuickTillTheme.danger),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _CloneTab extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Portable Menu Clone', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(Icons.backup_outlined),
            title: const Text('Export Full Database'),
            subtitle: const Text('Save a complete quicktill.db backup'),
            trailing: FilledButton(
              onPressed: () => MenuCloner().exportDatabase(),
              child: const Text('Export'),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(Icons.restore),
            title: const Text('Restore Full Database'),
            subtitle: const Text('Replace this device data from a .db backup'),
            trailing: OutlinedButton(
              onPressed: () => _restoreDatabase(context),
              child: const Text('Restore'),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(Icons.file_upload_outlined),
            title: const Text('Export Menu Template'),
            subtitle: const Text('Share a JSON menu without orders or staff PINs'),
            trailing: FilledButton(onPressed: () => MenuCloner().exportTemplate(), child: const Text('Export')),
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(Icons.call_merge),
            title: const Text('Merge / Append'),
            subtitle: const Text('Add template items and skip duplicate names'),
            trailing: OutlinedButton(
              onPressed: () => _import(context, replace: false),
              child: const Text('Choose JSON'),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(Icons.cleaning_services_outlined),
            title: const Text('Replace Menu'),
            subtitle: const Text('Clear the existing menu and load the template'),
            trailing: OutlinedButton(
              onPressed: () => _import(context, replace: true),
              child: const Text('Choose JSON'),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _restoreDatabase(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Restore full database?'),
        content: const Text('This replaces all local orders, menu data, stock, and staff.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: QuickTillTheme.danger),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await MenuCloner().restoreDatabase();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Database restored')));
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Restore failed: $error')));
    }
  }

  Future<void> _import(BuildContext context, {required bool replace}) async {
    final source = await MenuCloner().pickAndReadTemplate();
    if (source == null) return;
    try {
      await MenuCloner().importTemplate(source, replace: replace);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Menu template imported')));
    } catch (error) {
      if (!context.mounted) return;
      showDialog<void>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Could not import menu'),
          content: Text(error.toString()),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
        ),
      );
    }
  }
}
