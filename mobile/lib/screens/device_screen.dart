import 'package:flutter/material.dart';
import '../core/i18n.dart';

import '../services/device_service.dart';
import '../theme.dart';
import '../widgets/vm_widgets.dart';

class DeviceScreen extends StatefulWidget {
  DeviceScreen({super.key, this.device});

  final DeviceService? device;

  @override
  State<DeviceScreen> createState() => _DeviceScreenState();
}

class _DeviceScreenState extends State<DeviceScreen> {
  late final DeviceService _device = widget.device ?? DeviceService();

  @override
  void dispose() {
    if (widget.device == null) _device.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('ربط النظارة'))),
      body: SafeArea(
        child: AnimatedBuilder(
          animation: _device,
          builder: (context, _) {
            final glasses = _device.device;
            return ListView(
              padding: EdgeInsets.fromLTRB(20, 20, 20, 32),
              children: [
                Center(
                  child: Container(
                    width: 140,
                    height: 140,
                    decoration: BoxDecoration(
                      color: VmColors.surface,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: glasses.connected ? VmColors.success : VmColors.border,
                        width: 4,
                      ),
                    ),
                    child: Icon(
                      Icons.remove_red_eye_outlined,
                      size: 64,
                      color: glasses.connected ? VmColors.success : VmColors.textDim,
                    ),
                  ),
                ),
                SizedBox(height: 24),
                Center(
                  child: Text(
                    glasses.name,
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                  ),
                ),
                SizedBox(height: 10),
                Center(
                  child: StatusPill(
                    label: glasses.connected ? tr('وضع تجريبي (محاكاة)') : tr('مش متصلة'),
                    ok: glasses.connected,
                  ),
                ),
                SizedBox(height: 24),
                if (!glasses.connected)
                  VmPanel(
                    child: Text(
                      tr('الربط الحقيقي بالنظارة عن طريق البلوتوث لسه مش متاح في النسخة دي. مفيش نظارة متصلة، والتطبيق شغال بالكاميرا والمعرض.'),
                      style: TextStyle(fontSize: 16, height: 1.7, color: VmColors.text),
                    ),
                  ),
                SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(tr('مفيش نظارة قريبة. الربط بالبلوتوث لسه مش متاح.'))),
                  ),
                  icon: Icon(Icons.bluetooth_searching),
                  label: Text(tr('ابحث عن النظارة')),
                ),
                SizedBox(height: 12),
                VmPanel(
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _device.demoMode,
                    onChanged: _device.setDemoMode,
                    title: Text(tr('وضع تجريبي'), style: TextStyle(fontSize: 18)),
                    subtitle: Text(tr('محاكاة اتصال بنظارة للتجربة بس. مش نظارة حقيقية، ومفيش بطارية حقيقية.')),
                  ),
                ),
                SizedBox(height: 30),
                SectionTitle(tr('إزاي تستخدمها')),
                Text(
                  tr('لما النظارة تتوفر: 1. شغّلها. 2. اربطها من هنا. 3. زر التصوير فيها يبعت الصورة للتطبيق على طول.'),
                  style: TextStyle(fontSize: 17, height: 1.7, color: VmColors.textDim),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
