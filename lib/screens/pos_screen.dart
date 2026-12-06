import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../data/database_helper.dart';
import '../models/models.dart';
import '../theme.dart';
import 'admin_dashboard_screen.dart';
import 'pin_login_screen.dart';
import 'receipt_modal.dart';

class PosScreen extends StatefulWidget {
  final User user;
  const PosScreen({super.key, required this.user});

  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  StallSettings _settings = const StallSettings();
  List<Category> _categories = [];
  List<MenuItem> _menuItems = [];
  final List<CartItem> _cart = [];
  int _categoryId = 0;
  String _search = '';
  bool _lowStock = false;
  double _discount = 0;
  double _customDiscount = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final settings = await DatabaseHelper.instance.getSettings();
    final categories = await DatabaseHelper.instance.getCategories();
    final menu = await DatabaseHelper.instance.getMenuItems();
    final low = await DatabaseHelper.instance.hasLowStock();
    if (!mounted) return;
    setState(() {
      _settings = settings;
      _categories = categories;
      _menuItems = menu;
      _lowStock = low;
    });
  }

  double get subtotal =>
      _cart.fold(0, (sum, item) => sum + item.lineTotal);
  double get discountAmount => _discount == 20 ? subtotal * 0.20 : _customDiscount;
  double get total => (subtotal - discountAmount).clamp(0, double.infinity);
  int get cartQuantity =>
      _cart.fold(0, (sum, item) => sum + item.quantity);

  Future<void> _add(MenuItem item) async {
    if (!item.isAvailable) return;
    final max = await DatabaseHelper.instance.maxServable(item);
    final matches = _cart.where((cartItem) => cartItem.menuItem.id == item.id).toList();
    final existing = matches.isEmpty ? null : matches.first;
    final quantity = existing?.quantity ?? 0;
    if (quantity >= max) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Insufficient Stock')),
      );
      return;
    }
    setState(() {
      if (existing != null) {
        existing.quantity++;
      } else {
        _cart.add(CartItem(menuItem: item));
      }
    });
  }

  void _removeOne(CartItem item) {
    final removedIndex = _cart.indexOf(item);
    setState(() {
      if (item.quantity > 1) {
        item.quantity--;
      } else {
        _cart.remove(item);
      }
    });
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 4),
        content: const Text('Item removed'),
        action: SnackBarAction(
          label: 'UNDO',
          onPressed: () => setState(() {
            if (removedIndex >= 0) {
              _cart.insert(removedIndex.clamp(0, _cart.length), item);
            }
          }),
        ),
      ),
    );
  }

  void _clearCart() {
    if (_cart.isEmpty) return;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear the current order?'),
        content: const Text('This removes every item from the active cart.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: QuickTillTheme.danger),
            onPressed: () {
              setState(_cart.clear);
              Navigator.pop(context);
            },
            child: const Text('Clear Cart'),
          ),
        ],
      ),
    );
  }

  Future<void> _checkout() async {
    if (_cart.isEmpty) return;
    await showDialog<void>(
      context: context,
      builder: (_) => CheckoutDialog(
        settings: _settings,
        cashier: widget.user,
        cart: List<CartItem>.from(_cart),
        subtotal: subtotal,
        discountAmount: discountAmount,
        total: total,
        onPaid: (order) async {
          final items = await DatabaseHelper.instance.getOrderItems(order.id);
          if (!mounted) return;
          await _load();
          setState(_cart.clear);
          await showDialog<void>(
            context: context,
            barrierDismissible: false,
            builder: (_) => ReceiptModal(
              order: order,
              items: items,
              settings: _settings,
              cashierName: widget.user.name,
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 720;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 56,
        backgroundColor: QuickTillTheme.text,
        foregroundColor: Colors.white,
        title: Row(
          children: [
            Expanded(
              child: Text(_settings.stallName,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
            if (_lowStock)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 8),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: QuickTillTheme.warning,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text('! LOW STOCK',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {},
            child: Text('${widget.user.name} • SHIFT',
                style: const TextStyle(color: Colors.white)),
          ),
          TextButton(
            onPressed: () {},
            child: const Text('History', style: TextStyle(color: Colors.white)),
          ),
          if (widget.user.role == 'ADMIN')
            TextButton(
              onPressed: () async {
                await Navigator.push(context,
                    MaterialPageRoute(builder: (_) => AdminDashboardScreen(user: widget.user)));
                await _load();
              },
              child: const Text('Admin Hub', style: TextStyle(color: Colors.white)),
            ),
          IconButton(
            tooltip: 'Lock PIN',
            onPressed: () => Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(builder: (_) => const PinLoginScreen()),
              (_) => false,
            ),
            icon: const Icon(Icons.lock_outline),
          ),
        ],
      ),
      body: wide
          ? Row(
              children: [
                Expanded(flex: 65, child: _menuWorkspace(wide)),
                SizedBox(width: 340, child: _cartPanel()),
              ],
            )
          : Stack(
              children: [
                _menuWorkspace(wide),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: _mobileCartBar(),
                ),
              ],
            ),
    );
  }

  Widget _menuWorkspace(bool wide) {
    final visible = _menuItems.where((item) {
      final categoryMatch = _categoryId == 0 || item.categoryId == _categoryId;
      final searchMatch =
          _search.isEmpty || item.name.toLowerCase().contains(_search.toLowerCase());
      return categoryMatch && searchMatch;
    }).toList();
    final columns = wide
        ? (MediaQuery.sizeOf(context).width > 1024 ? 4 : 3)
        : 2;
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          TextField(
            onChanged: (value) => setState(() => _search = value),
            decoration: const InputDecoration(
              hintText: 'Search menu',
              prefixIcon: Icon(Icons.search),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _categoryChip(0, 'All'),
                for (final category in _categories)
                  _categoryChip(category.id, category.name),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: GridView.builder(
              padding: EdgeInsets.only(bottom: wide ? 12 : 84),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                mainAxisExtent: 112,
              ),
              itemCount: visible.length,
              itemBuilder: (_, index) => _menuTile(visible[index]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _categoryChip(int id, String label) {
    final active = _categoryId == id;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: SizedBox(
          height: 44,
          child: Center(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700))),
        ),
        selected: active,
        onSelected: (_) => setState(() => _categoryId = id),
        selectedColor: QuickTillTheme.text,
        labelStyle: TextStyle(color: active ? Colors.white : QuickTillTheme.text),
        side: const BorderSide(color: QuickTillTheme.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Widget _menuTile(MenuItem item) {
    final matches = _cart.where((element) => element.menuItem.id == item.id).toList();
    final cartItem = matches.isEmpty ? null : matches.first;
    return FutureBuilder<int>(
      future: DatabaseHelper.instance.maxServable(item),
      builder: (context, snapshot) {
        final portions = snapshot.data ?? 999999;
        final out = !item.isAvailable || portions <= 0;
        final low = portions <= 5;
        return Semantics(
          label: '${item.name}, ${_settings.currencySymbol}${item.price.toStringAsFixed(2)} pesos, '
              '$portions available, ${cartItem?.quantity ?? 0} in cart. Double tap to add.',
          button: true,
          child: InkWell(
            onTap: out ? null : () => _add(item),
            child: Opacity(
              opacity: out ? 0.50 : 1,
              child: Container(
                decoration: BoxDecoration(
                  color: QuickTillTheme.surface,
                  border: Border.all(
                    color: cartItem != null ? QuickTillTheme.text : QuickTillTheme.border,
                    width: cartItem != null ? 2 : 1.5,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Stack(
                  children: [
                    Positioned(left: 0, top: 0, bottom: 0, width: 4,
                        child: Container(color: _hex(item.colorHex))),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(item.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: Text(NumberFormat.currency(symbol: _settings.currencySymbol, decimalDigits: 2).format(item.price),
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()])),
                              ),
                              if (out)
                                const Text('OUT OF STOCK', style: TextStyle(color: QuickTillTheme.danger, fontSize: 10, fontWeight: FontWeight.w800))
                              else
                                Text(low ? '! LOW: $portions' : '$portions left',
                                    style: TextStyle(
                                      color: low ? QuickTillTheme.warning : QuickTillTheme.secondary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    )),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (cartItem != null)
                      Positioned(
                        right: 8,
                        top: 8,
                        child: CircleAvatar(
                          radius: 13,
                          backgroundColor: QuickTillTheme.text,
                          child: Text('${cartItem.quantity}',
                              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _cartPanel() {
    return Container(
      decoration: const BoxDecoration(
        color: QuickTillTheme.surface,
        border: Border(left: BorderSide(color: QuickTillTheme.border, width: 1.5)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
            child: Row(
              children: [
                Expanded(child: Text('Current Order • ${cartQuantity} items',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
                TextButton(
                  onPressed: _clearCart,
                  style: TextButton.styleFrom(foregroundColor: QuickTillTheme.danger),
                  child: const Text('Clear'),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(child: _cartList()),
          _cartSummary(),
        ],
      ),
    );
  }

  Widget _cartList() {
    if (_cart.isEmpty) {
      return const Center(child: Text('No items yet'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _cart.length,
      itemBuilder: (_, index) {
        final item = _cart[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.menuItem.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(NumberFormat.currency(symbol: _settings.currencySymbol).format(item.lineTotal),
                          style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()])),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Decrease ${item.menuItem.name} quantity',
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  onPressed: () => _removeOne(item),
                  icon: const Icon(Icons.remove),
                ),
                Text('${item.quantity}', style: const TextStyle(fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()])),
                IconButton(
                  tooltip: 'Increase ${item.menuItem.name} quantity',
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  onPressed: () => _add(item.menuItem),
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _cartSummary() {
    final money = NumberFormat.currency(symbol: _settings.currencySymbol, decimalDigits: 2);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: QuickTillTheme.border)),
      ),
      child: Column(
        children: [
          Row(children: [
            const Text('Subtotal'),
            const Spacer(),
            Text(money.format(subtotal), style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()])),
          ]),
          const SizedBox(height: 8),
          SegmentedButton<double>(
            segments: const [
              ButtonSegment(value: 0, label: Text('None')),
              ButtonSegment(value: 20, label: Text('20%')),
            ],
            selected: {_discount},
            onSelectionChanged: (selected) => setState(() {
              _discount = selected.first;
              if (_discount != 20) _customDiscount = 0;
            }),
          ),
          const SizedBox(height: 8),
          Row(children: [
            const Text('Total', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const Spacer(),
            Text(money.format(total),
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: QuickTillTheme.cash, fontFeatures: [FontFeature.tabularFigures()])),
          ]),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 60,
            child: FilledButton(
              onPressed: _cart.isEmpty ? null : _checkout,
              style: FilledButton.styleFrom(backgroundColor: QuickTillTheme.cash),
              child: Text('CHARGE ${money.format(total)}', style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _mobileCartBar() {
    final money = NumberFormat.currency(symbol: _settings.currencySymbol, decimalDigits: 2);
    return Container(
      height: 68,
      decoration: const BoxDecoration(
        color: QuickTillTheme.surface,
        border: Border(top: BorderSide(color: QuickTillTheme.border, width: 1.5)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: QuickTillTheme.text, borderRadius: BorderRadius.circular(8)),
            child: Text('$cartQuantity', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(money.format(total),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()]))),
          FilledButton(
            onPressed: _cart.isEmpty ? null : _openMobileCart,
            style: FilledButton.styleFrom(backgroundColor: QuickTillTheme.cash, minimumSize: const Size(120, 56)),
            child: const Text('View Order'),
          ),
        ],
      ),
    );
  }

  void _openMobileCart() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.90,
        minChildSize: 0.60,
        maxChildSize: 0.95,
        expand: false,
        builder: (_, controller) => SizedBox(
          height: double.infinity,
          child: Column(
            children: [
              const SizedBox(height: 8),
              Container(width: 48, height: 4, color: QuickTillTheme.border),
              Expanded(
                child: ListView(controller: controller, children: [
                  _cartList(),
                  _cartSummary(),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _hex(String value) {
    try {
      return Color(int.parse(value.replaceFirst('#', '0xff')));
    } catch (_) {
      return QuickTillTheme.warning;
    }
  }
}

class CheckoutDialog extends StatefulWidget {
  final StallSettings settings;
  final User cashier;
  final List<CartItem> cart;
  final double subtotal;
  final double discountAmount;
  final double total;
  final Future<void> Function(Order order) onPaid;

  const CheckoutDialog({
    super.key,
    required this.settings,
    required this.cashier,
    required this.cart,
    required this.subtotal,
    required this.discountAmount,
    required this.total,
    required this.onPaid,
  });

  @override
  State<CheckoutDialog> createState() => _CheckoutDialogState();
}

class _CheckoutDialogState extends State<CheckoutDialog> {
  String _method = 'CASH';
  final _tenderedText = TextEditingController();
  final _gcashReference = TextEditingController();
  double get tendered => double.tryParse(_tenderedText.text) ?? 0;
  double get change => _method == 'CASH'
      ? (tendered - widget.total).clamp(0, double.infinity)
      : 0;

  void _setTendered(String value) {
    setState(() {
      if (value == 'back') {
        if (_tenderedText.text.isNotEmpty) {
          _tenderedText.text = _tenderedText.text.substring(0, _tenderedText.text.length - 1);
        }
      } else {
        _tenderedText.text += value;
      }
      _tenderedText.selection = TextSelection.collapsed(offset: _tenderedText.text.length);
    });
  }

  Future<void> _confirm() async {
    if (_method == 'CASH' && tendered < widget.total) return;
    final amount = _method == 'CASH' ? tendered : widget.total;
    try {
      final order = await DatabaseHelper.instance.checkout(
        cashier: widget.cashier,
        cart: widget.cart,
        subtotal: widget.subtotal,
        discountAmount: widget.discountAmount,
        totalAmount: widget.total,
        paymentMethod: _method,
        amountTendered: amount,
        gcashReference: _gcashReference.text.trim(),
      );
      if (!mounted) return;
      Navigator.pop(context);
      await widget.onPaid(order);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString())),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final money = NumberFormat.currency(symbol: widget.settings.currencySymbol, decimalDigits: 2);
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Total Due: ${money.format(widget.total)}',
                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'CASH', label: Text('CASH'), icon: Icon(Icons.payments)),
                    ButtonSegment(value: 'GCASH', label: Text('GCASH'), icon: Icon(Icons.qr_code)),
                  ],
                  selected: {_method},
                  onSelectionChanged: (value) => setState(() => _method = value.first),
                ),
                const SizedBox(height: 12),
                if (_method == 'CASH') ...[
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ActionChip(label: const Text('Exact'), onPressed: () => setState(() => _tenderedText.text = widget.total.toStringAsFixed(2))),
                      for (final value in [50, 100, 200, 500, 1000])
                        ActionChip(
                          label: Text('${widget.settings.currencySymbol}${value.toString()}'),
                          onPressed: () => setState(() => _tenderedText.text = value.toString()),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _tenderedText,
                    readOnly: true,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Amount Tendered',
                      suffixText: widget.settings.currencySymbol,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 8),
                  if (tendered < widget.total)
                    Text('Cash tendered is ${money.format(widget.total - tendered)} short',
                        style: const TextStyle(color: QuickTillTheme.danger, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text('Change Due: ${money.format(change)}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: QuickTillTheme.cash, fontFeatures: [FontFeature.tabularFigures()])),
                  ),
                  const SizedBox(height: 8),
                  GridView.count(
                    shrinkWrap: true,
                    crossAxisCount: 3,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 2,
                    children: [
                      for (final value in ['1', '2', '3', '4', '5', '6', '7', '8', '9', '00', '0', 'back'])
                        SizedBox(
                          height: 56,
                          child: OutlinedButton(
                            onPressed: () => _setTendered(value),
                            child: value == 'back'
                                ? const Icon(Icons.backspace_outlined)
                                : Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                          ),
                        ),
                    ],
                  ),
                ] else ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      border: Border.all(color: QuickTillTheme.gcash, width: 2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        const Icon(Icons.qr_code_2, size: 80, color: QuickTillTheme.gcash),
                        Text(widget.settings.gcashAccountName.isEmpty ? 'GCash Account' : widget.settings.gcashAccountName,
                            style: const TextStyle(fontWeight: FontWeight.w800)),
                        Text(widget.settings.gcashNumber.isEmpty ? 'No GCash number configured' : widget.settings.gcashNumber),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _gcashReference,
                    decoration: const InputDecoration(
                      labelText: 'GCash Reference No. (optional)',
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 56,
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Cancel'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: SizedBox(
                        height: 56,
                        child: FilledButton(
                          onPressed: (_method == 'CASH' && tendered < widget.total) ? null : _confirm,
                          style: FilledButton.styleFrom(
                            backgroundColor: _method == 'CASH' ? QuickTillTheme.cash : QuickTillTheme.gcash,
                          ),
                          child: const Text('CONFIRM PAYMENT'),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
