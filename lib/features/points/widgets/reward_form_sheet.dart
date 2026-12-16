import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chores/app/theme.dart';
import 'package:chores/features/points/widgets/section_card.dart';
import 'package:chores/models/models.dart';
import 'package:chores/providers/providers.dart';

/// Bottom sheet to add a reward, or edit [reward]: a title and a cost.
class RewardFormSheet extends ConsumerStatefulWidget {
  final Reward? reward;
  const RewardFormSheet({super.key, this.reward});

  @override
  ConsumerState<RewardFormSheet> createState() => _RewardFormSheetState();
}

class _RewardFormSheetState extends ConsumerState<RewardFormSheet> {
  late final _title = TextEditingController(text: widget.reward?.title);
  late final _cost =
      TextEditingController(text: widget.reward?.cost.toString());

  @override
  void dispose() {
    _title.dispose();
    _cost.dispose();
    super.dispose();
  }

  String get _cleanTitle => _title.text.trim();
  int? get _cleanCost {
    final cost = int.tryParse(_cost.text);
    return cost != null && cost >= 1 && cost <= 10000 ? cost : null;
  }

  void _save() {
    final hid = ref.read(householdIdProvider);
    final cost = _cleanCost;
    if (hid == null || cost == null || _cleanTitle.isEmpty) return;
    final repo = ref.read(rewardRepoProvider);
    final old = widget.reward;
    writeOrSnack(
      context,
      old == null
          ? repo.addReward(hid, _cleanTitle, cost)
          : repo.updateReward(
              hid, Reward(id: old.id, title: _cleanTitle, cost: cost)),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final valid = _cleanTitle.isNotEmpty && _cleanCost != null;
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(
          20, 16, 20, MediaQuery.of(context).viewInsets.bottom + 16),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.reward == null ? 'New reward' : 'Edit reward',
              style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _title,
              decoration: const InputDecoration(labelText: 'Title'),
              style: const TextStyle(color: AppColors.textPrimary),
              textCapitalization: TextCapitalization.sentences,
              autofocus: widget.reward == null,
              maxLength: 60,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _cost,
              decoration: const InputDecoration(
                  labelText: 'Cost', suffixText: 'pts', helperText: '1 to 10000'),
              style: const TextStyle(color: AppColors.textPrimary),
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(5),
              ],
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: valid ? _save : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                child: const Text('Save',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
