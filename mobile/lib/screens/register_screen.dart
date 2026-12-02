import 'package:flutter/material.dart';
import '../core/i18n.dart';

import '../state/session.dart';
import '../state/session_scope.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/vm_widgets.dart';
import 'home_screen.dart';

class RegisterScreen extends StatefulWidget {
  RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (SessionScope.read(context).busy) return;
    if (!_formKey.currentState!.validate()) return;
    final Session session = SessionScope.read(context);
    final ok = await session.signUp(
      email: _email.text.trim(),
      password: _password.text,
      fullName: _name.text.trim(),
    );
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => HomeScreen()),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final error = session.error;

    Widget field(TextEditingController c, String label, IconData icon,
        {bool obscure = false,
        TextInputType? type,
        TextInputAction action = TextInputAction.next,
        String? Function(String?)? validator,
        VoidCallback? onSubmit,
        String? helper,
        bool ltr = false}) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextFormField(
          controller: c,
          obscureText: obscure,
          keyboardType: type,
          textInputAction: action,
          textDirection: ltr ? TextDirection.ltr : null,
          onFieldSubmitted: (_) => onSubmit?.call(),
          style: const TextStyle(fontSize: 18),
          decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon), helperText: helper, helperMaxLines: 2),
          validator: validator,
        ),
      );
    }

    return Form(
      key: _formKey,
      child: AuthScaffold(
        showBack: true,
        title: tr('حساب جديد'),
        subtitle: tr('أدخل بياناتك عشان تبدأ'),
        children: [
          if (error != null) ...[
            ErrorBanner(message: error.spokenFor(session.language)),
            const SizedBox(height: 16),
          ],
          field(_name, tr('الاسم'), Icons.person_outline),
          field(_email, tr('البريد الإلكتروني'), Icons.mail_outline, type: TextInputType.emailAddress, ltr: true,
              validator: (value) {
            final text = value?.trim() ?? '';
            if (text.isEmpty) return tr('اكتب البريد الإلكتروني');
            if (!text.contains('@')) return tr('البريد الإلكتروني مش صحيح');
            return null;
          }),
          field(_password, tr('كلمة المرور'), Icons.lock_outline, obscure: true, ltr: true,
              helper: tr('6 حروف على الأقل. أي نوع كلمة مرور مقبول'),
              validator: (value) {
            if ((value ?? '').length < 6) return tr('كلمة المرور 6 حروف على الأقل');
            return null;
          }),
          field(_confirm, tr('تأكيد كلمة المرور'), Icons.lock_outline,
              obscure: true,
              ltr: true,
              action: TextInputAction.done,
              onSubmit: _submit,
              validator: (value) => value == _password.text ? null : tr('كلمتين المرور مش زي بعض')),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: session.busy ? null : _submit,
            child: session.busy
                ? SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                        strokeWidth: 3, color: Theme.of(context).colorScheme.onSurface),
                  )
                : Text(tr('إنشاء الحساب')),
          ),
        ],
      ),
    );
  }
}
