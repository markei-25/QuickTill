class StallSettings {
  final int id;
  final String stallName;
  final String currencySymbol;
  final String gcashAccountName;
  final String gcashNumber;
  final String receiptFooter;

  const StallSettings({
    this.id = 1,
    this.stallName = 'NEU Central Stall',
    this.currencySymbol = '₱',
    this.gcashAccountName = '',
    this.gcashNumber = '',
    this.receiptFooter = 'Thank you for your order!',
  });

  factory StallSettings.fromMap(Map<String, dynamic> map) => StallSettings(
        id: map['id'] as int? ?? 1,
        stallName: map['stall_name'] as String? ?? 'NEU Central Stall',
        currencySymbol: map['currency_symbol'] as String? ?? '₱',
        gcashAccountName: map['gcash_account_name'] as String? ?? '',
        gcashNumber: map['gcash_number'] as String? ?? '',
        receiptFooter: map['receipt_footer'] as String? ?? 'Thank you for your order!',
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'stall_name': stallName,
        'currency_symbol': currencySymbol,
        'gcash_account_name': gcashAccountName,
        'gcash_number': gcashNumber,
        'receipt_footer': receiptFooter,
      };
}

class User {
  final int id;
  final String name;
  final String role;
  final String pinHash;
  final bool isActive;

  const User({
    required this.id,
    required this.name,
    required this.role,
    required this.pinHash,
    this.isActive = true,
  });

  factory User.fromMap(Map<String, dynamic> map) => User(
        id: map['id'] as int,
        name: map['name'] as String,
        role: map['role'] as String,
        pinHash: map['pin_hash'] as String,
        isActive: (map['is_active'] as int? ?? 1) == 1,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'role': role,
        'pin_hash': pinHash,
        'is_active': isActive ? 1 : 0,
      };
}

class Category {
  final int id;
  final String name;
  final int sortOrder;

  const Category({required this.id, required this.name, this.sortOrder = 0});

  factory Category.fromMap(Map<String, dynamic> map) => Category(
        id: map['id'] as int,
        name: map['name'] as String,
        sortOrder: map['sort_order'] as int? ?? 0,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'sort_order': sortOrder,
      };
}

class MenuItem {
  final int id;
  final int categoryId;
  final String name;
  final double price;
  final String colorHex;
  final bool isAvailable;

  const MenuItem({
    required this.id,
    required this.categoryId,
    required this.name,
    required this.price,
    this.colorHex = '#F59E0B',
    this.isAvailable = true,
  });

  factory MenuItem.fromMap(Map<String, dynamic> map) => MenuItem(
        id: map['id'] as int,
        categoryId: map['category_id'] as int,
        name: map['name'] as String,
        price: (map['price'] as num).toDouble(),
        colorHex: map['color_hex'] as String? ?? '#F59E0B',
        isAvailable: (map['is_available'] as int? ?? 1) == 1,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'category_id': categoryId,
        'name': name,
        'price': price,
        'color_hex': colorHex,
        'is_available': isAvailable ? 1 : 0,
      };
}

class Ingredient {
  final int id;
  final String name;
  final String unit;
  final double currentStock;
  final double lowStockThreshold;

  const Ingredient({
    required this.id,
    required this.name,
    required this.unit,
    this.currentStock = 0,
    this.lowStockThreshold = 5,
  });

  factory Ingredient.fromMap(Map<String, dynamic> map) => Ingredient(
        id: map['id'] as int,
        name: map['name'] as String,
        unit: map['unit'] as String,
        currentStock: (map['current_stock'] as num? ?? 0).toDouble(),
        lowStockThreshold: (map['low_stock_threshold'] as num? ?? 5).toDouble(),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'unit': unit,
        'current_stock': currentStock,
        'low_stock_threshold': lowStockThreshold,
      };
}

class CartItem {
  final MenuItem menuItem;
  int quantity;
  String note;

  CartItem({required this.menuItem, this.quantity = 1, this.note = ''});

  double get lineTotal => menuItem.price * quantity;
}

class OrderItem {
  final int id;
  final int orderId;
  final int menuItemId;
  final String itemNameSnapshot;
  final double unitPriceSnapshot;
  final int quantity;
  final String note;

  const OrderItem({
    required this.id,
    required this.orderId,
    required this.menuItemId,
    required this.itemNameSnapshot,
    required this.unitPriceSnapshot,
    required this.quantity,
    this.note = '',
  });

  factory OrderItem.fromMap(Map<String, dynamic> map) => OrderItem(
        id: map['id'] as int,
        orderId: map['order_id'] as int,
        menuItemId: map['menu_item_id'] as int,
        itemNameSnapshot: map['item_name_snapshot'] as String,
        unitPriceSnapshot: (map['unit_price_snapshot'] as num).toDouble(),
        quantity: map['quantity'] as int,
        note: map['note'] as String? ?? '',
      );
}

class Order {
  final int id;
  final String receiptNo;
  final int queueNumber;
  final int userId;
  final String? cashierName;
  final double subtotal;
  final double discountAmount;
  final double totalAmount;
  final String paymentMethod;
  final double amountTendered;
  final double changeDue;
  final String? gcashReference;
  final String status;
  final String createdAt;

  const Order({
    required this.id,
    required this.receiptNo,
    required this.queueNumber,
    required this.userId,
    this.cashierName,
    required this.subtotal,
    required this.discountAmount,
    required this.totalAmount,
    required this.paymentMethod,
    required this.amountTendered,
    required this.changeDue,
    this.gcashReference,
    required this.status,
    required this.createdAt,
  });

  factory Order.fromMap(Map<String, dynamic> map) => Order(
        id: map['id'] as int,
        receiptNo: map['receipt_no'] as String,
        queueNumber: map['queue_number'] as int,
        userId: map['user_id'] as int,
        cashierName: map['cashier_name'] as String?,
        subtotal: (map['subtotal'] as num).toDouble(),
        discountAmount: (map['discount_amount'] as num).toDouble(),
        totalAmount: (map['total_amount'] as num).toDouble(),
        paymentMethod: map['payment_method'] as String,
        amountTendered: (map['amount_tendered'] as num).toDouble(),
        changeDue: (map['change_due'] as num).toDouble(),
        gcashReference: map['gcash_reference'] as String?,
        status: map['status'] as String,
        createdAt: map['created_at'] as String,
      );
}
