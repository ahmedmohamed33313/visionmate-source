import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../core/i18n.dart';
import '../services/device_service.dart';
import '../state/session.dart';
import '../state/session_scope.dart';
import '../theme.dart';
import '../widgets/vm_logo.dart';
import '../widgets/vm_widgets.dart';
import 'assist_screen.dart';
import 'device_screen.dart';
import 'emergency_contact_screen.dart';
import 'handwriting_screen.dart';
import 'letter_screen.dart';
import 'history_screen.dart';
import 'login_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.device});

  final DeviceService? device;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final DeviceService _device = widget.device ?? DeviceService();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) SessionScope.read(context).refreshHealth();
    });
  }

  @override
  void dispose() {
    if (widget.device == null) _device.dispose();
    super.dispose();
  }

  void _open(Widget screen) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('تم النسخ'))));
  }

  Future<void> _share(String text) async {
    try {
      await Share.share(text);
    } catch (_) {
      await _copy(text);
    }
  }

  /// Status of the link to the server, from the last real `/api/health/` call.
  (String, bool, bool) _serverState(Session s) {
    if (s.healthChecking && s.health == null) return (tr('بيتحقق…'), false, true);
    if (s.health != null) return (tr('شغّال'), true, false);
    final code = s.healthError?.code;
    if (code == 'offline') return (tr('مفيش إنترنت'), false, false);
    return (tr('مش بيرد'), false, false);
  }

  (String, bool, bool) _aiState(Session s) {
    if (s.healthChecking && s.health == null) return (tr('بيتحقق…'), false, true);
    final h = s.health;
    if (h == null) return (tr('غير معروف'), false, false);
    return h.aiConfigured ? (tr('جاهزة'), true, false) : (tr('بدون مفتاح AI'), false, false);
  }

  @override
  Widget build(BuildContext context) {
    final Session session = SessionScope.of(context);
    final glasses = _device.device;
    final name = session.user?.fullName.isNotEmpty == true
        ? session.user!.fullName
        : (session.user?.email.split('@').first ?? '');
    final (serverText, serverOk, serverBusy) = _serverState(session);
    final (aiText, aiOk, aiBusy) = _aiState(session);
    final ready = session.health != null && session.health!.aiConfigured;
    final last = session.lastDescription;

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: session.refreshHealth,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              Reveal(
                child: Row(
                  children: [
                    VmLogo(size: 44),
                    const SizedBox(width: 10),
                    Text('VisionMate',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: VmColors.text)),
                    const Spacer(),
                    IconButton(
                      tooltip: tr('الإعدادات'),
                      icon: const Icon(Icons.settings_outlined, size: 28),
                      onPressed: () => _open(SettingsScreen()),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Reveal(
                index: 1,
                child: Semantics(
                  header: true,
                  child: Text(Lang.en ? 'Hello $name' : 'أهلاً $name',
                      style: Theme.of(context).textTheme.headlineSmall),
                ),
              ),
              const SizedBox(height: 4),
              Reveal(
                index: 1,
                child: Text(tr('اضغط على المساعدة عشان أقولك اللي قدامك'),
                    style: TextStyle(fontSize: 16, color: VmColors.textDim, height: 1.5)),
              ),
              const SizedBox(height: 20),
              Reveal(
                index: 2,
                child: Row(
                  children: [
                    Expanded(
                      child: StatusTile(
                        icon: Icons.bluetooth_connected,
                        title: tr('النظارة'),
                        value: glasses.connected ? tr('تجريبي') : tr('مش متصلة'),
                        ok: glasses.connected,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: StatusTile(
                        icon: Icons.cloud_done_outlined,
                        title: tr('السيرفر'),
                        value: serverText,
                        ok: serverOk,
                        busy: serverBusy,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: StatusTile(
                        icon: Icons.psychology_outlined,
                        title: tr('خدمة الذكاء'),
                        value: aiText,
                        ok: aiOk,
                        busy: aiBusy,
                      ),
                    ),
                  ],
                ),
              ),
              if (!serverOk && !serverBusy) ...[
                const SizedBox(height: 12),
                Reveal(
                  child: ErrorBanner(
                    message: session.healthError?.spokenFor(session.language) ?? tr('السيرفر مش بيرد. اسحب لتحت وجرب تاني.'),
                    onRetry: session.refreshHealth,
                  ),
                ),
              ],
              const SizedBox(height: 20),
              Reveal(
                index: 3,
                child: ActionCard(
                  icon: Icons.camera_alt_outlined,
                  title: tr('المساعدة بالذكاء الاصطناعي'),
                  subtitle: ready
                      ? tr('جاهز يستقبل صورة. صوّر أو ارفع صورة، وأنا أوصفها وأجاوب أسئلتك')
                      : tr('صوّر أو ارفع صورة، وأنا أوصفها وأجاوب أسئلتك'),
                  highlight: true,
                  onTap: () => _open(AssistScreen()),
                ),
              ),
              const SizedBox(height: 12),
              Reveal(
                index: 3,
                child: ActionCard(
                  icon: Icons.gesture,
                  title: tr('قراءة خط اليد'),
                  subtitle: tr('صفحة كاملة أو حرف واحد، وأنا أقراه بصوت'),
                  onTap: () => _open(HandwritingHubScreen(
                        pageMode: (context) => HandwritingScreen(embedded: true),
                      )),
                ),
              ),
              const SizedBox(height: 22),
              Reveal(index: 4, child: SectionTitle(tr('آخر وصف'))),
              Reveal(
                index: 4,
                child: VmPanel(
                  child: last == null
                      ? Row(
                          children: [
                            Icon(Icons.hearing_disabled_outlined, color: VmColors.textDim),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(tr('لسه مفيش وصف محفوظ'),
                                  style: TextStyle(color: VmColors.textDim, fontSize: 16)),
                            ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(last,
                                maxLines: 5,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 17, height: 1.65)),
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _MiniAction(Icons.volume_up_outlined, tr('اسمع'), session.repeatLastDescription),
                                _MiniAction(Icons.copy_outlined, tr('نسخ'), () => _copy(last)),
                                _MiniAction(Icons.ios_share, tr('مشاركة'), () => _share(last)),
                              ],
                            ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 22),
              Reveal(index: 5, child: SectionTitle(tr('المزيد'))),
              Reveal(
                index: 5,
                child: Column(
                  children: [
                    ActionCard(
                      icon: Icons.history,
                      title: tr('السجل'),
                      subtitle: tr('كل الأوصاف والأسئلة اللي فاتت'),
                      onTap: () => _open(HistoryScreen()),
                    ),
                    const SizedBox(height: 10),
                    ActionCard(
                      icon: Icons.bluetooth,
                      title: tr('ربط النظارة'),
                      subtitle: glasses.connected ? tr('وضع تجريبي (محاكاة)') : tr('مش متصلة. اعرف التفاصيل'),
                      onTap: () => _open(DeviceScreen(device: _device)),
                    ),
                    const SizedBox(height: 10),
                    ActionCard(
                      icon: Icons.health_and_safety_outlined,
                      title: tr('جهة الاتصال للطوارئ'),
                      subtitle: session.contact.isEmpty
                          ? tr('ضيف شخص تتصل بيه لو حصلت مشكلة')
                          : '${session.contact.name} · ${session.contact.phone}',
                      onTap: () => _open(EmergencyContactScreen()),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              OutlinedButton.icon(
                icon: const Icon(Icons.logout),
                onPressed: () async {
                  await session.signOut();
                  if (!context.mounted) return;
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
                    (route) => false,
                  );
                },
                label: Text(tr('تسجيل الخروج')),
              ),
              const SizedBox(height: 14),
              Text(
                tr('الوصف الصوتي مساعدة ومش ضمان إن الطريق آمن.'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: VmColors.textDim, height: 1.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniAction extends StatelessWidget {
  const _MiniAction(this.icon, this.label, this.onTap);

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 20),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, fontFamily: VmTheme.fontFamily),
      ),
    );
  }
}
