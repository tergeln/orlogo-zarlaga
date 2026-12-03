import 'package:flutter/material.dart';

import '../screens/connect_wallet_screen.dart';
import '../services/db.dart';
import '../theme.dart';
import 'common.dart';

/// Түрийвчний үлдэгдэл [amount]-аас бага бол зарлагыг зөвшөөрөхгүй.
///
/// Хүрэлцэхгүй үед үлдэгдэл, хэрэгтэй дүн, дутууг харуулж,
/// "Цэнэглэх" товчоор түрийвч цэнэглэх дэлгэц рүү шилжүүлнэ.
/// Зөвшөөрөгдсөн бол true буцаана.
Future<bool> ensureBalance(
  BuildContext context,
  double amount, {
  String label = 'Зарцуулах дүн',
}) async {
  if (amount <= 0) return true;
  final balance = (await Db.totals()).balance;
  if (balance + 0.0001 >= amount) return true;
  if (!context.mounted) return false;
  final topUp = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.account_balance_wallet_outlined,
          color: AppColors.expense, size: 36),
      title: const Text('Үлдэгдэл хүрэлцэхгүй'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AmountRow('Түрийвчний үлдэгдэл', money(balance)),
          AmountRow(label, money(amount)),
          const Divider(),
          AmountRow('Дутуу', money(amount - balance),
              bold: true, valueColor: AppColors.expense),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Болих'),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.of(ctx).pop(true),
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
          icon: const Icon(Icons.add),
          label: const Text('Цэнэглэх'),
        ),
      ],
    ),
  );
  if (topUp == true && context.mounted) {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const ConnectWalletScreen()),
    );
  }
  return false;
}
