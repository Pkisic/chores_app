import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:chores/app/theme.dart';
import 'package:chores/models/models.dart';
import 'package:chores/providers/providers.dart';
import 'package:chores/shared/format.dart';
import 'package:chores/shared/month.dart';
import 'package:chores/features/budget/views/expense_form_sheet.dart';

/// Fires a write without waiting for the server ack (offline-friendly);
/// a failure shows a snackbar.
void writeInBackground(BuildContext context, Future<void> write) {
  final messenger = ScaffoldMessenger.of(context);
  write.then<void>(
    (_) {},
    onError: (Object e) {
      messenger.showSnackBar(SnackBar(content: Text('Could not save: $e')));
    },
  );
}

/// Mark paid / unpaid, edit or delete one expense.
void showExpenseActions(
  BuildContext context,
  WidgetRef ref,
  Expense expense,
  String currency,
) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.surface,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text(
              expense.title,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              formatMoney(expense.amountCents, currency),
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ),
          if (!expense.isPaid)
            ListTile(
              leading: const Icon(
                Icons.check_circle_outline,
                color: AppColors.accent,
              ),
              title: const Text('Mark paid'),
              onTap: () {
                Navigator.pop(sheet);
                showMarkPaid(context, ref, expense);
              },
            )
          else
            ListTile(
              leading: const Icon(Icons.undo, color: AppColors.textSecondary),
              title: const Text('Mark unpaid'),
              onTap: () {
                Navigator.pop(sheet);
                final hid = ref.read(householdIdProvider);
                if (hid == null) return;
                writeInBackground(
                  context,
                  ref.read(budgetRepoProvider).markUnpaid(hid, expense),
                );
              },
            ),
          ListTile(
            leading: const Icon(
              Icons.edit_outlined,
              color: AppColors.textSecondary,
            ),
            title: const Text('Edit'),
            onTap: () {
              Navigator.pop(sheet);
              showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (_) => ExpenseFormSheet(expense: expense),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline, color: AppColors.error),
            title: const Text(
              'Delete',
              style: TextStyle(color: AppColors.error),
            ),
            onTap: () {
              Navigator.pop(sheet);
              _confirmDelete(context, ref, expense);
            },
          ),
        ],
      ),
    ),
  );
}

/// Asks for the actual amount (prefilled with the estimate) and the paid
/// date (today by default).
Future<void> showMarkPaid(
  BuildContext context,
  WidgetRef ref,
  Expense expense,
) async {
  final paid = await showDialog<(int, DateTime)>(
    context: context,
    builder: (_) =>
        _MarkPaidDialog(expense: expense, today: ref.read(clockProvider)()),
  );
  if (paid == null || !context.mounted) return;
  final hid = ref.read(householdIdProvider);
  if (hid == null) return;
  writeInBackground(
    context,
    ref
        .read(budgetRepoProvider)
        .markPaid(hid, expense, amountCents: paid.$1, paidDate: paid.$2),
  );
}

/// Pops the entered amount in cents and the paid date.
class _MarkPaidDialog extends StatefulWidget {
  final Expense expense;
  final DateTime today;
  const _MarkPaidDialog({required this.expense, required this.today});

  @override
  State<_MarkPaidDialog> createState() => _MarkPaidDialogState();
}

class _MarkPaidDialogState extends State<_MarkPaidDialog> {
  late final _amount = TextEditingController(
    text: (widget.expense.amountCents / 100).toStringAsFixed(2),
  );
  late DateTime _date = widget.today;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: widget.today,
    );
    if (picked != null) setState(() => _date = picked);
  }

  void _submit() {
    final cents = parseCents(_amount.text);
    if (cents == null) {
      setState(() => _error = 'Enter an amount, e.g. 6500,00');
      return;
    }
    Navigator.pop(context, (cents, _date));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(
        'Pay ${widget.expense.title}',
        style: const TextStyle(color: AppColors.textPrimary),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _amount,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Amount paid',
              errorText: _error,
            ),
            style: const TextStyle(color: AppColors.textPrimary),
            onSubmitted: (_) => _submit(),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event, color: AppColors.textSecondary),
            title: Text(
              'Paid on ${DateFormat('MMM d, y').format(_date)}',
              style: const TextStyle(color: AppColors.textPrimary),
            ),
            onTap: _pickDate,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(
            'Cancel',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
        FilledButton(onPressed: _submit, child: const Text('Mark paid')),
      ],
    );
  }
}

/// For a monthly bill: true = this and future months, false = only this
/// month, null = cancelled.
Future<bool?> askRecurringScope(
  BuildContext context, {
  required String title,
  required String message,
}) {
  return showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(title, style: const TextStyle(color: AppColors.textPrimary)),
      content: Text(
        message,
        style: const TextStyle(color: AppColors.textSecondary),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog),
          child: const Text(
            'Cancel',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialog, false),
          child: const Text('Only this month'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialog, true),
          child: const Text('This and future months'),
        ),
      ],
    ),
  );
}

Future<void> _confirmDelete(
  BuildContext context,
  WidgetRef ref,
  Expense expense,
) async {
  final bool? future;
  if (expense.templateId != null) {
    future = await askRecurringScope(
      context,
      title: 'Delete expense?',
      message: '"${expense.title}" repeats every month.',
    );
  } else {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text(
          'Delete expense?',
          style: TextStyle(color: AppColors.textPrimary),
        ),
        content: Text(
          'Remove "${expense.title}"? This cannot be undone.',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text(
              'Delete',
              style: TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
    future = ok == true ? false : null;
  }
  if (future == null || !context.mounted) return;
  final hid = ref.read(householdIdProvider);
  if (hid == null) return;
  final repo = ref.read(budgetRepoProvider);
  if (!future) {
    writeInBackground(context, repo.skip(hid, expense));
    return;
  }
  // Both or neither: a half-done delete would leave the bill running.
  final batch = ref.read(firestoreProvider).batch();
  await repo.skip(hid, expense, batch: batch);
  await repo.endTemplate(
    hid,
    expense.templateId!,
    MonthId.shift(expense.monthId, -1),
    batch: batch,
  );
  if (context.mounted) writeInBackground(context, batch.commit());
}
