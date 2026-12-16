import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chores/app/theme.dart';
import 'package:chores/models/models.dart';
import 'package:chores/providers/providers.dart';
import 'package:chores/shared/format.dart';
import 'package:chores/features/budget/state/budget_providers.dart';
import 'package:chores/features/budget/views/expense_actions.dart';

/// Monthly budget amount and currency for the household.
class BudgetSettingsSheet extends ConsumerStatefulWidget {
  final Household? household;

  const BudgetSettingsSheet({super.key, this.household});

  @override
  ConsumerState<BudgetSettingsSheet> createState() =>
      _BudgetSettingsSheetState();
}

class _BudgetSettingsSheetState extends ConsumerState<BudgetSettingsSheet> {
  late final TextEditingController _amount;
  late final TextEditingController _currency;
  String? _error;

  @override
  void initState() {
    super.initState();
    final cents = widget.household?.budgetMonthlyCents;
    _amount = TextEditingController(
      text: cents == null ? '' : (cents / 100).toStringAsFixed(2),
    );
    _currency = TextEditingController(
      text: widget.household?.currency ?? 'RSD',
    );
  }

  @override
  void dispose() {
    _amount.dispose();
    _currency.dispose();
    super.dispose();
  }

  void _save() {
    final cents = parseCents(_amount.text);
    final currency = _currency.text.trim().toUpperCase();
    if (cents == null || currency.length != 3) {
      setState(
        () => _error = cents == null
            ? 'Enter an amount, e.g. 180000'
            : 'Currency is a 3-letter code, e.g. RSD',
      );
      return;
    }
    final hid = ref.read(householdIdProvider);
    if (hid == null) return;
    writeInBackground(
      context,
      ref
          .read(budgetRepoProvider)
          .setBudget(
            hid,
            monthlyCents: cents,
            currency: currency,
            startMonth: ref.read(currentMonthIdProvider),
          ),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        left: 20,
        right: 20,
        top: 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Monthly budget',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'The same amount every month, for the joint account.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: _amount,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(hintText: 'Amount'),
                  style: const TextStyle(color: AppColors.textPrimary),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 90,
                child: TextField(
                  controller: _currency,
                  maxLength: 3,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(hintText: 'RSD'),
                  style: const TextStyle(color: AppColors.textPrimary),
                ),
              ),
            ],
          ),
          if (_error != null)
            Text(_error!, style: const TextStyle(color: AppColors.error)),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: _save,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text(
                'Save',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
