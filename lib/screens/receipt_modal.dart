import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/models.dart';
import '../theme.dart';

class ReceiptModal extends StatelessWidget {
  final Order order;
  final List<OrderItem> items;
  final StallSettings settings;
  final String cashierName;

  const ReceiptModal({
    super.key,
    required this.order,
    required this.items,
    required this.settings,
    required this.cashierName,
  });

  @override
  Widget build(BuildContext context) {
    final money = NumberFormat.currency(
      symbol: settings.currencySymbol,
      decimalDigits: 2,
    );
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Material(
          color: QuickTillTheme.surface,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(settings.stallName,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
                const SizedBox(height: 4),
                Text(order.receiptNo, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(DateFormat('yyyy-MM-dd • hh:mm a').format(DateTime.parse(order.createdAt)),
                    style: const TextStyle(color: QuickTillTheme.secondary, fontFeatures: [FontFeature.tabularFigures()])),
                Text('Cashier: $cashierName'),
                const SizedBox(height: 12),
                const Divider(color: QuickTillTheme.text, height: 1),
                const SizedBox(height: 12),
                ...items.map((item) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text('${item.quantity} × ${item.itemNameSnapshot}',
                                style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()])),
                          ),
                          Text(money.format(item.quantity * item.unitPriceSnapshot),
                              style: const TextStyle(fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()])),
                        ],
                      ),
                    )),
                const SizedBox(height: 12),
                const Divider(color: QuickTillTheme.text, height: 1),
                _receiptRow('SUBTOTAL', money.format(order.subtotal)),
                _receiptRow('DISCOUNT', money.format(order.discountAmount)),
                _receiptRow('TOTAL', money.format(order.totalAmount), bold: true),
                _receiptRow('PAYMENT', order.paymentMethod),
                if (order.gcashReference != null && order.gcashReference!.isNotEmpty)
                  _receiptRow('GCASH REF', order.gcashReference!),
                _receiptRow('TENDERED', money.format(order.amountTendered)),
                _receiptRow('CHANGE', money.format(order.changeDue)),
                const SizedBox(height: 12),
                Text(settings.receiptFooter, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: FilledButton.icon(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.check),
                    label: const Text('START NEW ORDER'),
                    style: FilledButton.styleFrom(backgroundColor: QuickTillTheme.cash),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _receiptRow(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Text(label, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600)),
          const Spacer(),
          Text(value,
              style: TextStyle(
                fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              )),
        ],
      ),
    );
  }
}
