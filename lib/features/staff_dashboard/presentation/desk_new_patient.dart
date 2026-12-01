/// Front desk: open an account for a patient who has none, so they can be
/// booked straight away. Identity and contact details only.
library;

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/theme.dart';
import '../../../core/di.dart';
import '../../../core/presentation/app_card.dart';
import '../../../core/presentation/readable_label.dart';
import '../../../core/result.dart';
import '../../../core/ui/patient/patient_components.dart';
import '../../../core/utils/format.dart';
import '../../../domain/entities/entities.dart';
import '../../../domain/enums.dart';
import '../../../domain/repositories/auth_repository.dart';
import '../../tasks/presentation/task_detail_screen.dart' show workText;

/// A random password the receptionist can read out: no look-alike characters.
String newTemporaryPassword([Random? random]) {
  const chars = 'ABCDEFGHJKMNPQRSTUVWXYZabcdefghjkmnpqrstuvwxyz23456789';
  final source = random ?? Random.secure();
  return List.generate(10, (_) => chars[source.nextInt(chars.length)]).join();
}

class DeskNewPatientForm extends ConsumerStatefulWidget {
  const DeskNewPatientForm({
    required this.onCreated,
    required this.onBack,
    super.key,
  });

  final void Function(Patient patient, String temporaryPassword) onCreated;
  final VoidCallback onBack;

  @override
  ConsumerState<DeskNewPatientForm> createState() => _DeskNewPatientState();
}

class _DeskNewPatientState extends ConsumerState<DeskNewPatientForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _nationalId = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  DateTime? _dob;
  Gender? _gender;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _nationalId.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dob ?? DateTime(now.year - 30),
      firstDate: DateTime(1900),
      lastDate: now,
    );
    if (picked != null && mounted) setState(() => _dob = picked);
  }

  Future<void> _create() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final password = newTemporaryPassword();
    final result = await ref
        .read(authRepositoryProvider)
        .registerPatient(
          PatientRegistration(
            fullName: _name.text.trim(),
            nationalId: _nationalId.text.trim(),
            phone: _phone.text.trim(),
            email: _email.text.trim(),
            password: password,
            dob: _dob,
            gender: _gender,
          ),
        );
    if (!mounted) return;
    switch (result) {
      case Ok(:final value):
        widget.onCreated(value, password);
      case Err(:final failure):
        setState(() {
          _busy = false;
          _error = failure.message;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    String t(String en, String ar) => workText(context, en, ar);
    String? required(String? v) =>
        (v ?? '').trim().isEmpty ? t('Required', 'مطلوب') : null;
    const gap = SizedBox(height: Space.sm);
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            key: const ValueKey('desk-new-name'),
            controller: _name,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: t('Full name *', 'الاسم الكامل *'),
            ),
            validator: required,
          ),
          gap,
          TextFormField(
            key: const ValueKey('desk-new-id'),
            controller: _nationalId,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: t('CPR / ID *', 'الرقم الشخصي *'),
            ),
            validator: required,
          ),
          gap,
          TextFormField(
            key: const ValueKey('desk-new-phone'),
            controller: _phone,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: t('Phone number *', 'رقم الهاتف *'),
            ),
            validator: (v) => RegExp(r'\d').allMatches(v ?? '').length < 8
                ? t('Enter at least 8 digits', 'أدخل ٨ أرقام على الأقل')
                : null,
          ),
          gap,
          TextFormField(
            key: const ValueKey('desk-new-email'),
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: t('Email *', 'البريد الإلكتروني *'),
            ),
            validator: (v) => (v ?? '').contains('@')
                ? null
                : t('Enter a valid email', 'أدخل بريداً إلكترونياً صحيحاً'),
          ),
          gap,
          OutlinedButton.icon(
            onPressed: _pickDob,
            icon: const Icon(Icons.cake_outlined),
            label: Text(
              _dob == null
                  ? t('Date of birth (optional)', 'تاريخ الميلاد (اختياري)')
                  : fmtDate(_dob!),
            ),
          ),
          gap,
          DropdownButtonFormField<Gender>(
            initialValue: _gender,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: t('Gender (optional)', 'الجنس (اختياري)'),
            ),
            items: [
              DropdownMenuItem(
                value: Gender.female,
                child: Text(t('Female', 'أنثى')),
              ),
              DropdownMenuItem(
                value: Gender.male,
                child: Text(t('Male', 'ذكر')),
              ),
            ],
            onChanged: (v) => _gender = v,
          ),
          if (_error != null) ...[gap, InlineBanner.error(_error!)],
          const SizedBox(height: Space.md),
          PrimaryActionButton(
            key: const ValueKey('desk-new-create'),
            label: t('Create account', 'إنشاء الحساب'),
            onPressed: _busy ? null : _create,
          ),
          const SizedBox(height: Space.xs),
          TextButton(
            onPressed: _busy ? null : widget.onBack,
            child: Text(t('Back to search', 'العودة إلى البحث')),
          ),
        ],
      ),
    );
  }
}

/// The new account's temporary password, shown once for the patient.
class DeskTemporaryPasswordCard extends StatelessWidget {
  const DeskTemporaryPasswordCard({required this.password, super.key});

  final String password;

  @override
  Widget build(BuildContext context) {
    String t(String en, String ar) => workText(context, en, ar);
    final theme = Theme.of(context);
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ReadableLabel(
            t(
              'Account created. Temporary password:',
              'تم إنشاء الحساب. كلمة المرور المؤقتة:',
            ),
          ),
          Row(
            children: [
              Expanded(
                child: SelectableText(
                  password,
                  key: const ValueKey('desk-temporary-password'),
                  textDirection: TextDirection.ltr,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: t('Copy', 'نسخ'),
                icon: const Icon(Icons.copy_outlined),
                onPressed: () =>
                    Clipboard.setData(ClipboardData(text: password)),
              ),
            ],
          ),
          ReadableLabel(
            t(
              'Give it to the patient now — it is shown only once. They sign '
                  'in with their CPR / ID or email and choose their own.',
              'سلّمها للمريض الآن، فهي تظهر مرة واحدة فقط. يسجل الدخول بالرقم '
                  'الشخصي أو البريد الإلكتروني ثم يختار كلمة مروره.',
            ),
          ),
        ],
      ),
    );
  }
}
