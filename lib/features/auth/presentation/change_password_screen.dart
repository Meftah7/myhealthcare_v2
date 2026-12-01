/// Shown right after signing in with a temporary password: nothing else opens
/// until the account holder chooses their own.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/theme.dart';
import '../../../core/di.dart';
import '../../../core/presentation/app_card.dart';
import '../../../core/presentation/app_scaffold.dart';
import '../../../core/presentation/feedback.dart';
import '../../../core/result.dart';
import '../../../l10n/app_localizations.dart';
import '../../tasks/presentation/task_detail_screen.dart' show workText;
import '../application/session.dart';

class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() => _ChangePasswordState();
}

class _ChangePasswordState extends ConsumerState<ChangePasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final userId = ref.read(currentUserProvider)?.id;
    if (_busy || userId == null) return;
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await ref
        .read(authRepositoryProvider)
        .changePassword(
          userId: userId,
          currentPassword: _current.text,
          newPassword: _next.text,
        );
    if (!mounted) return;
    switch (result) {
      case Ok():
        ref.read(sessionProvider.notifier).passwordChanged();
      case Err(:final failure):
        setState(() {
          _busy = false;
          _error = describeFailure(
            AppLocalizations.of(context)!,
            failure,
          ).message;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    String w(String en, String ar) => workText(context, en, ar);
    const gap = SizedBox(height: Space.sm);
    return AppScaffold(
      title: t.changePasswordTitle,
      centerBody: false,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Space.lg),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    w(
                      'You signed in with a temporary password. Choose your '
                          'own to continue.',
                      'سجلت الدخول بكلمة مرور مؤقتة. اختر كلمة مرور خاصة بك '
                          'للمتابعة.',
                    ),
                  ),
                  const SizedBox(height: Space.md),
                  TextFormField(
                    key: const ValueKey('temp-current'),
                    controller: _current,
                    obscureText: _obscure,
                    decoration: InputDecoration(
                      labelText: w('Temporary password', 'كلمة المرور المؤقتة'),
                    ),
                    validator: (v) =>
                        (v ?? '').isEmpty ? t.passwordRequired : null,
                  ),
                  gap,
                  TextFormField(
                    key: const ValueKey('temp-new'),
                    controller: _next,
                    obscureText: _obscure,
                    decoration: InputDecoration(labelText: t.newPasswordLabel),
                    validator: (v) =>
                        (v ?? '').length < 8 ? t.atLeast8Characters : null,
                  ),
                  gap,
                  TextFormField(
                    key: const ValueKey('temp-confirm'),
                    controller: _confirm,
                    obscureText: _obscure,
                    onFieldSubmitted: (_) => _save(),
                    decoration: InputDecoration(
                      labelText: t.confirmNewPasswordLabel,
                    ),
                    validator: (v) =>
                        v != _next.text ? t.passwordsDoNotMatch : null,
                  ),
                  CheckboxListTile(
                    value: !_obscure,
                    onChanged: (v) => setState(() => _obscure = !(v ?? false)),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(t.showPassword),
                  ),
                  if (_error != null) ...[InlineBanner.error(_error!), gap],
                  FilledButton(
                    key: const ValueKey('temp-save'),
                    onPressed: _busy ? null : _save,
                    child: Text(t.changePasswordAction),
                  ),
                  gap,
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => ref.read(sessionProvider.notifier).logout(),
                    child: Text(w('Sign out', 'تسجيل الخروج')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
