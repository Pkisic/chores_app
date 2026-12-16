import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:chores/app/theme.dart';
import 'package:chores/models/models.dart';
import 'package:chores/providers/providers.dart';

class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  bool _join = false;
  final _nameController = TextEditingController();
  final _codeController = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<User> _ensureAnonymousAuth() async {
    final auth = ref.read(firebaseAuthProvider);
    if (auth.currentUser != null) return auth.currentUser!;
    final cred = await auth.signInAnonymously();
    return cred.user!;
  }

  Future<void> _createHousehold() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Please enter your display name');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final user = await _ensureAnonymousAuth();
      final repo = ref.read(householdRepoProvider);
      final household = await repo.createHousehold(
        creator: Member(
          id: user.uid,
          displayName: name,
          joinedAt: Timestamp.now(),
        ),
      );

      await ref.read(householdIdProvider.notifier).set(household.id);

      if (mounted) {
        Navigator.of(context).pushReplacementNamed('/');
      }
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _joinHousehold() async {
    final name = _nameController.text.trim();
    final code = _codeController.text.trim().toUpperCase();
    if (name.isEmpty) {
      setState(() => _error = 'Please enter your display name');
      return;
    }
    if (code.isEmpty) {
      setState(() => _error = 'Please enter the invite code');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final user = await _ensureAnonymousAuth();
      final repo = ref.read(householdRepoProvider);
      final hid = await repo.joinByInviteCode(
        code,
        Member(id: user.uid, displayName: name, joinedAt: Timestamp.now()),
      );

      if (hid == null) {
        setState(() => _error = 'No household found with code "$code"');
        return;
      }

      await ref.read(householdIdProvider.notifier).set(hid);

      if (mounted) {
        Navigator.of(context).pushReplacementNamed('/');
      }
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-0.6, -1),
            radius: 1.1,
            colors: [Color(0x4DFF6B6B), Color(0x00FF6B6B)],
            stops: [0, 0.7],
          ),
        ),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment.bottomRight,
              radius: 0.9,
              colors: [Color(0x2E4ECDC4), Color(0x004ECDC4)],
              stops: [0, 0.7],
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.only(top: 40, bottom: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const _Intro(),
                          const SizedBox(height: 28),
                          _ModeTabs(
                            join: _join,
                            onChanged: (join) => setState(() {
                              _join = join;
                              _error = null;
                            }),
                          ),
                          const SizedBox(height: 28),
                          _Field(
                            label: 'Your name',
                            child: TextField(
                              controller: _nameController,
                              maxLength: 40,
                              decoration: _inputDecoration(
                                hint: 'How your partner sees you',
                              ),
                              style: const TextStyle(
                                fontSize: 16,
                                color: AppColors.textPrimary,
                              ),
                              textAlignVertical: TextAlignVertical.center,
                              textCapitalization: TextCapitalization.words,
                            ),
                          ),
                          if (_join) ...[
                            const SizedBox(height: 16),
                            _Field(
                              label: 'Invite code from your partner',
                              child: TextField(
                                controller: _codeController,
                                decoration: _inputDecoration(),
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 20,
                                  letterSpacing: 4,
                                  fontWeight: FontWeight.w700,
                                ),
                                textAlignVertical: TextAlignVertical.center,
                                textCapitalization:
                                    TextCapitalization.characters,
                              ),
                            ),
                          ] else ...[
                            const SizedBox(height: 12),
                            const Text(
                              'You get an invite code to share with your partner.',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                          if (_error != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              _error!,
                              style: const TextStyle(
                                color: AppColors.error,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 56,
                    child: ElevatedButton(
                      onPressed: _loading
                          ? null
                          : _join
                          ? _joinHousehold
                          : _createHousehold,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: _loading
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2.5,
                              ),
                            )
                          : Text(_join ? 'Join household' : 'Create household'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({String? hint}) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: color, width: 1.5),
    );
    return InputDecoration(
      hintText: hint,
      counterText: '',
      filled: true,
      fillColor: AppColors.surface,
      constraints: const BoxConstraints.tightFor(height: 52),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      enabledBorder: border(AppColors.divider),
      focusedBorder: border(AppColors.accent),
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro();

  @override
  Widget build(BuildContext context) {
    Widget square(Color color) => Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(9),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: Row(
            children: [
              square(AppColors.primary),
              const SizedBox(width: 6),
              square(AppColors.accent),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Semantics(
          header: true,
          child: const Text(
            'The Household App',
            style: TextStyle(
              fontSize: 40,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.2,
              height: 1.05,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Plan the week together, time each chore, and keep the household '
          'budget in one place.',
          style: TextStyle(
            fontSize: 16,
            height: 1.5,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

/// `New household` / `Join with a code` segmented tabs.
class _ModeTabs extends StatelessWidget {
  final bool join;
  final ValueChanged<bool> onChanged;

  const _ModeTabs({required this.join, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    Widget tab(String label, bool value) {
      final selected = join == value;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          child: Material(
            color: selected ? AppColors.surfaceLight : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => onChanged(value),
              child: SizedBox(
                height: 44,
                child: Center(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      color: selected
                          ? AppColors.textPrimary
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [tab('New household', false), tab('Join with a code', true)],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  final String label;
  final Widget child;

  const _Field({required this.label, required this.child});

  @override
  Widget build(BuildContext context) {
    // merged so the label is read with the field
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }
}
