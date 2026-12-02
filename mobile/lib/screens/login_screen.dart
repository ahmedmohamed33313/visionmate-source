import 'package:flutter/material.dart';

import '../core/i18n.dart';
import '../state/session.dart';
import '../state/session_scope.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/vm_widgets.dart';
import 'home_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _passwordFocus = FocusNode();
  bool _obscure = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final Session session = SessionScope.read(context);
    if (session.busy) return; // no duplicate login requests
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final ok = await session.signIn(_email.text.trim(), _password.text);
    if (!mounted || !ok) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => const HomeScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final error = session.error;

    return Form(
      key: _formKey,
      child: AuthScaffold(
        title: tr('تسجيل الدخول'),
        subtitle: tr('أدخل بياناتك عشان تبدأ'),
        children: [
          if (error != null) ...[
            ErrorBanner(message: error.spokenFor(session.language)),
            const SizedBox(height: 16),
          ],
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            textDirection: TextDirection.ltr,
            onFieldSubmitted: (_) => _passwordFocus.requestFocus(),
            style: const TextStyle(fontSize: 18),
            decoration: InputDecoration(
              labelText: tr('البريد الإلكتروني'),
              prefixIcon: const Icon(Icons.mail_outline),
            ),
            validator: (value) {
              final text = value?.trim() ?? '';
              if (text.isEmpty) return tr('اكتب البريد الإلكتروني');
              if (!text.contains('@')) return tr('البريد الإلكتروني مش صحيح');
              return null;
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _password,
            focusNode: _passwordFocus,
            obscureText: _obscure,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.password],
            textDirection: TextDirection.ltr,
            onFieldSubmitted: (_) => _submit(),
            style: const TextStyle(fontSize: 18),
            decoration: InputDecoration(
              labelText: tr('كلمة المرور'),
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                tooltip: _obscure ? tr('إظهار كلمة المرور') : tr('إخفاء كلمة المرور'),
                icon: Icon(_obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
            validator: (value) => (value == null || value.isEmpty) ? tr('اكتب كلمة المرور') : null,
          ),
          const SizedBox(height: 22),
          FilledButton(
            onPressed: session.busy ? null : _submit,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: session.busy
                  ? SizedBox(
                      key: const ValueKey('busy'),
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                          strokeWidth: 3, color: Theme.of(context).colorScheme.onSurface),
                    )
                  : Text(tr('دخول'), key: const ValueKey('label')),
            ),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: session.busy
                ? null
                : () => Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => RegisterScreen())),
            child: Text(tr('معنديش حساب، أسجل')),
          ),
        ],
      ),
    );
  }
}
