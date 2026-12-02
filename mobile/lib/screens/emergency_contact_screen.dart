import 'package:flutter/material.dart';
import '../core/i18n.dart';
import '../theme.dart';

import '../state/session.dart';
import '../state/session_scope.dart';
import '../widgets/vm_widgets.dart';

class EmergencyContactScreen extends StatefulWidget {
  EmergencyContactScreen({super.key});

  @override
  State<EmergencyContactScreen> createState() => _EmergencyContactScreenState();
}

class _EmergencyContactScreenState extends State<EmergencyContactScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _relationship = TextEditingController();
  bool _notify = false;
  bool _loaded = false;
  bool _saved = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final Session session = SessionScope.read(context);
    _name.text = session.contact.name;
    _phone.text = session.contact.phone;
    _relationship.text = session.contact.relationship;
    _notify = session.contact.notifyOnFailure;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await session.loadContact();
      if (!mounted) return;
      setState(() {
        _name.text = session.contact.name;
        _phone.text = session.contact.phone;
        _relationship.text = session.contact.relationship;
        _notify = session.contact.notifyOnFailure;
      });
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _relationship.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final Session session = SessionScope.read(context);
    final ok = await session.saveContact({
      'name': _name.text.trim(),
      'phone': _phone.text.trim(),
      'relationship': _relationship.text.trim(),
      'notify_on_failure': _notify,
    });
    if (!mounted) return;
    setState(() => _saved = ok);
    await session.speech.speak(ok ? tr('تم الحفظ') : tr('مش قادر أحفظ. جرب تاني.'), urgent: true);
  }

  @override
  Widget build(BuildContext context) {
    final Session session = SessionScope.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(tr('جهة الاتصال للطوارئ'))),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Text(
              tr('شخص تثق فيه، عشان تقدر توصله بسرعة لو احتجت.'),
              style: TextStyle(fontSize: 17, color: VmColors.textDim),
            ),
            SizedBox(height: 22),
            TextField(
              controller: _name,
              style: TextStyle(fontSize: 19),
              decoration: InputDecoration(
                labelText: tr('الاسم'),
                prefixIcon: Icon(Icons.person_outline),
              ),
            ),
            SizedBox(height: 16),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              style: TextStyle(fontSize: 19),
              decoration: InputDecoration(
                labelText: tr('رقم التليفون'),
                prefixIcon: Icon(Icons.phone_outlined),
              ),
            ),
            SizedBox(height: 16),
            TextField(
              controller: _relationship,
              style: TextStyle(fontSize: 19),
              decoration: InputDecoration(
                labelText: tr('صلة القرابة'),
                prefixIcon: Icon(Icons.people_outline),
              ),
            ),
            SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _notify,
              title: Text(tr('بلّغه لو التحليل فشل'), style: TextStyle(fontSize: 19)),
              onChanged: (value) => setState(() => _notify = value),
            ),
            SizedBox(height: 20),
            FilledButton(
              onPressed: session.busy ? null : _save,
              child: Text(_saved ? tr('محفوظ ✓') : tr('احفظ')),
            ),
            if (session.error != null) ...[
              SizedBox(height: 16),
              ErrorBanner(message: session.error!.spokenFor(session.language)),
            ],
          ],
        ),
      ),
    );
  }
}
