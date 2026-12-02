import 'package:flutter/material.dart';

import '../core/i18n.dart';
import '../theme.dart';

bool _reduceMotion(BuildContext c) => MediaQuery.maybeDisableAnimationsOf(c) ?? false;

/// Fades and lifts its child in once. [index] staggers a list of them.
class Reveal extends StatelessWidget {
  const Reveal({super.key, required this.child, this.index = 0});

  final Widget child;
  final int index;

  @override
  Widget build(BuildContext context) {
    if (_reduceMotion(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 380 + index * 70),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, (1 - t) * 14), child: child),
      ),
      child: child,
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(
          text,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(color: VmColors.textDim),
        ),
      ),
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.label, required this.ok, this.icon});

  final String label;
  final bool ok;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final color = ok ? VmColors.success : VmColors.textDim;
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: color.withOpacity(0.14),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon ?? (ok ? Icons.check_circle : Icons.info_outline), size: 18, color: color),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 14)),
          ],
        ),
      ),
    );
  }
}

/// A row on the home screen: icon, title, one line of help, chevron.
class ActionCard extends StatelessWidget {
  const ActionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.highlight = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final fg = highlight ? VmColors.onAccent : VmColors.text;
    final sub = highlight ? VmColors.onAccent.withOpacity(0.78) : VmColors.textDim;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Semantics(
      button: true,
      enabled: enabled,
      label: '$title. $subtitle',
      excludeSemantics: true,
      onTap: onTap,
      child: Opacity(
        opacity: enabled ? 1 : 0.55,
        child: Material(
          color: highlight ? VmColors.accent : VmColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: highlight ? BorderSide.none : BorderSide(color: VmColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 76),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: highlight ? VmColors.onAccent.withOpacity(0.14) : VmColors.surfaceAlt,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(icon, size: 26, color: highlight ? VmColors.onAccent : VmColors.accent),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title,
                              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: fg, height: 1.35)),
                          const SizedBox(height: 2),
                          Text(subtitle, style: TextStyle(fontSize: 14, color: sub, height: 1.4)),
                        ],
                      ),
                    ),
                    Icon(rtl ? Icons.chevron_left : Icons.chevron_right, color: sub),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ErrorBanner extends StatelessWidget {
  const ErrorBanner({super.key, required this.message, this.onRetry, this.retryLabel});

  final String message;
  final VoidCallback? onRetry;
  final String? retryLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      container: true,
      label: message,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: VmColors.danger.withOpacity(VmColors.isLight ? 0.08 : 0.12),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: VmColors.danger.withOpacity(0.7)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.error_outline, color: VmColors.danger, size: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(message,
                      style: TextStyle(color: VmColors.text, fontSize: 16, height: 1.5)),
                ),
              ],
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: Text(retryLabel ?? tr('حاول تاني')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class LoadingState extends StatelessWidget {
  const LoadingState({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: label,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(width: 40, height: 40, child: CircularProgressIndicator(strokeWidth: 3.5)),
          const SizedBox(height: 16),
          Text(label, style: const TextStyle(fontSize: 17)),
        ],
      ),
    );
  }
}

/// One of the three status cells on the home screen. The value is passed in
/// by the screen from real state; [busy] shows a spinner while it is checked.
class StatusTile extends StatelessWidget {
  const StatusTile({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    required this.ok,
    this.busy = false,
  });

  final IconData icon;
  final String title;
  final String value;
  final bool ok;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final color = busy ? VmColors.textDim : (ok ? VmColors.success : VmColors.textDim);
    return Semantics(
      label: '$title: $value',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: BoxDecoration(
          color: VmColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: VmColors.border),
        ),
        child: Column(
          children: [
            SizedBox(
              height: 28,
              child: busy
                  ? Padding(
                      padding: const EdgeInsets.all(3),
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5, color: color),
                      ),
                    )
                  : Icon(icon, color: color, size: 26),
            ),
            const SizedBox(height: 8),
            Text(title,
                style: TextStyle(fontSize: 13, color: VmColors.textDim, height: 1.3),
                textAlign: TextAlign.center),
            const SizedBox(height: 2),
            Text(value,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: color, height: 1.3),
                textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

/// Soft surface used for results and grouped content.
class VmPanel extends StatelessWidget {
  const VmPanel({super.key, required this.child, this.padding = const EdgeInsets.all(20), this.accent = false});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: VmColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent ? VmColors.accent.withOpacity(0.6) : VmColors.border),
      ),
      child: child,
    );
  }
}
