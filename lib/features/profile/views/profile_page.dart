import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chores/app/theme.dart';
import 'package:chores/features/points/widgets/balance_card.dart';
import 'package:chores/features/points/widgets/points_history.dart';
import 'package:chores/features/points/widgets/redemptions_section.dart';
import 'package:chores/features/points/widgets/rewards_section.dart';
import 'package:chores/models/models.dart';
import 'package:chores/providers/providers.dart';
import 'package:chores/shared/constants.dart';
import 'package:chores/shared/member_colors.dart';
import 'package:chores/shared/widgets.dart';

/// Name, colour and household members of the signed-in user.
class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({super.key});

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  final _name = TextEditingController();
  String? _color;
  bool _loaded = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    final hid = ref.read(householdIdProvider);
    final me = ref.read(currentMemberIdProvider);
    final messenger = ScaffoldMessenger.of(context);
    if (name.isEmpty) {
      messenger.showSnackBar(
          const SnackBar(content: Text('Please enter your name')));
      return;
    }
    if (hid == null || me == null || _color == null) return;
    ref
        .read(householdRepoProvider)
        .updateProfile(hid, me, displayName: name, color: _color!)
        .then<void>((_) {}, onError: (Object e) {
      messenger.showSnackBar(SnackBar(content: Text('Could not save: $e')));
    });
    Navigator.of(context).pop();
  }

  Future<void> _leave() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Leave household?'),
        content: const Text(
            "You'll lose access until you rejoin with the invite code. Your history stays."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Leave',
                style: TextStyle(color: AppColors.primaryLight)),
          ),
        ],
      ),
    );
    final hid = ref.read(householdIdProvider);
    final me = ref.read(currentMemberIdProvider);
    if (ok != true || !mounted || hid == null || me == null) return;
    final messenger = ScaffoldMessenger.of(context);
    ref
        .read(householdRepoProvider)
        .leaveHousehold(hid, me, ref.read(clockProvider)())
        .then<void>((_) {}, onError: (Object e) {
      messenger.showSnackBar(SnackBar(content: Text('Could not leave: $e')));
    });
    final session = ref.read(householdIdProvider.notifier);
    Navigator.of(context).pop();
    // HomeShell sees no household and routes to onboarding.
    await session.clear();
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentMemberIdProvider);
    final membersAsync = ref.watch(membersProvider);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: IconButton(
                      tooltip: 'Back',
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.surface,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.chevron_left,
                          color: AppColors.textSecondary),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'Profile',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: membersAsync.when(
                loading: () => const LoadingIndicator(),
                error: (e, _) => ErrorDisplay(message: e.toString()),
                data: (members) => _body(members, me),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.background,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                  child: const Text('Save changes',
                      style:
                          TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(List<Member> all, String? me) {
    // Same colours as memberColorsProvider; only active members take a swatch.
    final hexes = memberColorHexes(all);
    final members = all.where((m) => !m.hasLeft).toList();
    final self = members.where((m) => m.id == me).firstOrNull;
    if (!_loaded && self != null) {
      _loaded = true;
      _name.text = self.displayName;
      _color = hexes[me];
    }
    // colour -> name of the other member using it
    final takenBy = <String, String>{
      for (final m in members.reversed)
        if (m.id != me) hexes[m.id]!: m.displayName,
    };
    final color = ChoreColors.fromHex(_color ?? MemberColors.options.first);
    const label = TextStyle(fontSize: 13, color: AppColors.textSecondary);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      children: [
        Row(
          children: [
            MemberAvatar(
                name: _name.text, color: color, size: 72, fontSize: 32),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _name.text,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                      'Your chores, time and history show in your colour.',
                      style: label),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        const Text('Name', style: label),
        const SizedBox(height: 6),
        TextField(
          controller: _name,
          maxLength: 40,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(counterText: ''),
          style: const TextStyle(color: AppColors.textPrimary, fontSize: 16),
          textCapitalization: TextCapitalization.words,
        ),
        const SizedBox(height: 22),
        const Text('Your colour', style: label),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 4,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (var i = 0; i < MemberColors.options.length; i++)
              _Swatch(
                hex: MemberColors.options[i],
                name: MemberColors.names[i],
                usedBy: takenBy[MemberColors.options[i]],
                selected: _color == MemberColors.options[i],
                onTap: () => setState(() => _color = MemberColors.options[i]),
              ),
          ],
        ),
        const SizedBox(height: 10),
        const Text(
          'Faded colours are already used by someone in your household.',
          style: TextStyle(fontSize: 12, color: Color(0xFF9A9AB0)),
        ),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Household',
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary)),
              for (final m in members) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: ChoreColors.fromHex(hexes[m.id]!),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        m.id == me ? '${m.displayName} (you)' : m.displayName,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 15, color: AppColors.textPrimary),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 4),
              TextButton(
                onPressed: _leave,
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 44),
                  foregroundColor: AppColors.primaryLight,
                ),
                child: const Text('Leave household',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ),
        const BalanceCard(),
        const ForYouSection(),
        const RewardsSection(),
        const YourRedemptionsSection(),
        const PointsHistory(),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  final String hex;
  final String name;
  final String? usedBy;
  final bool selected;
  final VoidCallback onTap;

  const _Swatch({
    required this.hex,
    required this.name,
    required this.usedBy,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final taken = usedBy != null && !selected;
    return Semantics(
      container: true,
      button: true,
      enabled: !taken,
      selected: selected,
      label: taken ? '$name, used by $usedBy' : name,
      // excludeSemantics drops the InkWell's tap, so screen readers need it here.
      onTap: taken ? null : onTap,
      excludeSemantics: true,
      child: Opacity(
        opacity: taken ? 0.3 : 1,
        child: Material(
          color: ChoreColors.fromHex(hex),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: selected
                ? const BorderSide(color: AppColors.textPrimary, width: 2)
                : BorderSide.none,
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: taken ? null : onTap,
            child: selected
                ? const Icon(Icons.check, color: AppColors.background, size: 22)
                : null,
          ),
        ),
      ),
    );
  }
}
