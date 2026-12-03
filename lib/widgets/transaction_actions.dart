import 'package:flutter/material.dart';

import '../models.dart';
import '../services/db.dart';
import '../theme.dart';
import 'balance_guard.dart';

/// Гүйлгээг устгах: баталгаажуулалт асууж, устгасны дараа "Буцаах" сонголт өгнө.
Future<bool> deleteTransactionWithUndo(BuildContext context, TxModel tx,
    {bool ask = true}) async {
  if (ask) {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Гүйлгээ устгах уу?'),
        content: Text('"${tx.title}" (${money(tx.amount)}) устгагдана.'
            '${tx.receiptId != null ? '\nТөлбөрийн баримт хадгалагдсаар үлдэнэ.' : ''}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Болих'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.expense),
            child: const Text('Устгах'),
          ),
        ],
      ),
    );
    if (ok != true) return false;
  }
  if (!context.mounted) return false;
  // Орлого устгавал үлдэгдэл хасах руу орж болохгүй.
  if (tx.isIncome &&
      !await ensureBalance(context, tx.amount, label: 'Устгах орлого')) {
    return false;
  }
  if (!context.mounted) return false;
  final messenger = ScaffoldMessenger.of(context);
  try {
    final data = await Db.deleteTransaction(tx.id);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('"${tx.title}" устгагдлаа.'),
        action: data == null
            ? null
            : SnackBarAction(
                label: 'Буцаах',
                onPressed: () => Db.restoreTransaction(tx.id, data),
              ),
      ));
    return true;
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('Алдаа гарлаа: $e')));
    return false;
  }
}

/// Гүйлгээг засах доод цонх.
Future<void> showEditTransactionSheet(BuildContext context, TxModel tx) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (_) => _EditSheet(tx: tx),
  );
}

class _EditSheet extends StatefulWidget {
  final TxModel tx;
  const _EditSheet({required this.tx});

  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  late final _title = TextEditingController(text: widget.tx.title);
  late final _amount =
      TextEditingController(text: widget.tx.amount.toStringAsFixed(2));
  late bool _isIncome = widget.tx.isIncome;
  late DateTime _date = widget.tx.date;
  bool _saving = false;

  bool get _locked => widget.tx.receiptId != null;

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _date = DateTime(
          picked.year, picked.month, picked.day, _date.hour, _date.minute));
    }
  }

  Future<void> _save() async {
    final amount = double.tryParse(_amount.text.trim().replaceAll(',', '.'));
    final title = _title.text.trim();
    if (title.isEmpty || amount == null || amount <= 0) {
      showMessage(context, 'Нэр, дүнгээ зөв оруулна уу.');
      return;
    }
    setState(() => _saving = true);
    try {
      // Засварын дараа үлдэгдэл хасах руу орж болохгүй.
      final old = widget.tx;
      final oldEffect = old.isIncome ? old.amount : -old.amount;
      final newEffect = _isIncome ? amount : -amount;
      if (!await ensureBalance(context, oldEffect - newEffect,
          label: 'Нэмэлт зарлага')) {
        if (mounted) setState(() => _saving = false);
        return;
      }
      await Db.updateTransaction(widget.tx.id,
          title: title, amount: amount, isIncome: _isIncome, date: _date);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showMessage(context, 'Алдаа гарлаа: $e');
    }
  }

  Future<void> _delete() async {
    final nav = Navigator.of(context);
    final parent = nav.context;
    nav.pop();
    await deleteTransactionWithUndo(parent, widget.tx);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          22, 0, 22, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_locked ? 'Гүйлгээний мэдээлэл' : 'Гүйлгээ засах',
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          if (_locked) ...[
            const SizedBox(height: 6),
            const Text(
              'Энэ гүйлгээ төлбөрийн баримттай холбоотой тул засах боломжгүй, зөвхөн устгана.',
              style: TextStyle(fontSize: 13, color: AppColors.grey),
            ),
          ],
          const SizedBox(height: 14),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Зарлага')),
              ButtonSegment(value: true, label: Text('Орлого')),
            ],
            selected: {_isIncome},
            onSelectionChanged:
                _locked ? null : (s) => setState(() => _isIncome = s.first),
            showSelectedIcon: false,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _title,
            enabled: !_locked,
            decoration: const InputDecoration(labelText: 'Нэр'),
          ),
          TextField(
            controller: _amount,
            enabled: !_locked,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration:
                const InputDecoration(labelText: 'Дүн', prefixText: '\$ '),
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: _locked ? null : _pickDate,
            child: InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Огноо',
                suffixIcon: Icon(Icons.calendar_month),
              ),
              child: Text(shortDate(_date)),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _saving ? null : _delete,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Устгах'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.expense,
                    side: const BorderSide(color: AppColors.expense),
                    minimumSize: const Size.fromHeight(48),
                  ),
                ),
              ),
              if (!_locked) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _saving ? null : _save,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      minimumSize: const Size.fromHeight(48),
                    ),
                    child: Text(_saving ? 'Хадгалж байна...' : 'Хадгалах'),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
