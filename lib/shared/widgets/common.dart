import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_format.dart';

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});
  @override
  Widget build(BuildContext context) => const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: SizedBox(
            height: 30,
            width: 30,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              strokeCap: StrokeCap.round,
            ),
          ),
        ),
      );
}

class EmptyView extends StatelessWidget {
  final IconData icon;
  final String message;
  final Widget? action;
  const EmptyView({
    super.key,
    required this.icon,
    required this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Entrance(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 84,
                width: 84,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer.withValues(alpha: 0.45),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: scheme.primary.withValues(alpha: 0.15),
                    width: 1.5,
                  ),
                ),
                child: Icon(icon, size: 36, color: scheme.primary),
              ),
              const SizedBox(height: 18),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: Text(
                  message,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    height: 1.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (action != null) ...[
                const SizedBox(height: 22),
                action!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  final Object? error;
  const ErrorView({super.key, this.error});
  @override
  Widget build(BuildContext context) => EmptyView(
        icon: Icons.error_outline,
        message: 'Something went wrong.\n${error ?? ''}',
      );
}

/// A label/value pair for detail rows.
class InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const InfoRow({super.key, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.2,
                height: 1.5,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '—' : value,
              style: const TextStyle(fontWeight: FontWeight.w600, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

/// A card with a title header used across the health record + dashboard.
class SectionCard extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;
  final IconData? icon;
  const SectionCard({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (icon != null) ...[
                  IconBubble(icon: icon!, color: scheme.primary, size: 34),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 14),
            child,
          ],
        ),
      ),
    );
  }
}

void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Banner shown on owner-side clinical add forms, clarifying that the entry is
/// self-reported history and needs clinic verification (v1.1).
class SelfReportNotice extends StatelessWidget {
  const SelfReportNotice({super.key});
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: scheme.secondary.withValues(alpha: 0.25), width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.pending_actions_outlined, color: scheme.primary, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'This is your own record. It stays "unverified" until your clinic '
              'confirms it, and won’t drive reminders or the Pet ID until then.',
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 13,
                height: 1.45,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A small pill labeling a clinical record's provenance — clinic-verified vs.
/// owner-reported-and-unverified (v1.1).
class SourceBadge extends StatelessWidget {
  final bool isOwnerReported;
  final bool verified;
  const SourceBadge({
    super.key,
    required this.isOwnerReported,
    required this.verified,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Clinic-entered (or owner entry a vet has verified) needs no badge.
    if (!isOwnerReported || verified) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: scheme.tertiary.withValues(alpha: 0.35),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.hourglass_bottom_rounded,
              size: 10, color: scheme.onTertiaryContainer),
          const SizedBox(width: 3),
          Text(
            'Unverified',
            style: TextStyle(
              color: scheme.onTertiaryContainer,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}

/// Pops the current route, or navigates to [fallback] when there is nothing to
/// pop. go_router's [BuildContext.pop] throws on a single-entry stack (route
/// reached via a deep link or web refresh); calling it after a successful save
/// would otherwise surface as a spurious "could not save" error.
void popOrGo(BuildContext context, String fallback) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(fallback);
  }
}

/// A tappable date field that opens a date picker.
class DateField extends StatelessWidget {
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime> onChanged;
  final DateTime? firstDate;
  final DateTime? lastDate;
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.firstDate,
    this.lastDate,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: value ?? now,
          firstDate: firstDate ?? DateTime(now.year - 40),
          lastDate: lastDate ?? DateTime(now.year + 10),
        );
        if (picked != null) onChanged(picked);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: const Icon(Icons.calendar_month_outlined, size: 20),
        ),
        child: Text(
          value == null ? 'Not set' : fmtDate(value),
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: value == null ? scheme.onSurfaceVariant : scheme.onSurface,
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
//  Brand widgets
// ═══════════════════════════════════════════════════════════════════════

/// Round pet portrait. Falls back to a species-tinted gradient with a paw
/// mark when the pet has no photo, so lists stay colourful without images.
class PetAvatar extends StatelessWidget {
  final String? photoUrl;
  final double radius;
  final String? species;
  const PetAvatar({super.key, this.photoUrl, this.radius = 24, this.species});

  static List<Color> _gradientFor(String? species) {
    switch ((species ?? '').toLowerCase()) {
      case 'dog':
        return const [Color(0xFFE3A455), Color(0xFFC07A2C)]; // warm amber
      case 'cat':
        return const [Color(0xFF9D8CCF), Color(0xFF6F5BA8)]; // dusk violet
      default:
        return const [Color(0xFF57BA9B), Color(0xFF1D7A5D)]; // brand green
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasPhoto = photoUrl != null && photoUrl!.isNotEmpty;
    final size = radius * 2;
    return Container(
      height: size,
      width: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: hasPhoto
            ? null
            : LinearGradient(
                colors: _gradientFor(species),
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.6),
          width: radius >= 32 ? 2 : 1.5,
        ),
        image: hasPhoto
            ? DecorationImage(
                image: CachedNetworkImageProvider(photoUrl!),
                fit: BoxFit.cover,
              )
            : null,
      ),
      child: hasPhoto
          ? null
          : Icon(Icons.pets_rounded, color: Colors.white, size: radius * 0.9),
    );
  }
}

/// The app's logo mark — a paw on the brand gradient, in a soft squircle.
class BrandMark extends StatelessWidget {
  final double size;
  const BrandMark({super.key, this.size = 64});

  @override
  Widget build(BuildContext context) {
    final accents = context.accents;
    return Container(
      height: size,
      width: size,
      decoration: BoxDecoration(
        gradient: accents.heroGradient,
        borderRadius: BorderRadius.circular(size * 0.3),
        boxShadow: [
          BoxShadow(
            color: accents.hero.last.withValues(alpha: 0.35),
            blurRadius: size * 0.28,
            offset: Offset(0, size * 0.1),
          ),
        ],
      ),
      child: Icon(Icons.pets_rounded,
          color: accents.onHero, size: size * 0.52),
    );
  }
}

/// A small pill carrying a status colour: "Due in 3 days", "Confirmed"…
class StatusPill extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;
  const StatusPill({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 12,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}

/// An icon in a soft tinted circle — the leading mark on list rows.
class IconBubble extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  const IconBubble({
    super.key,
    required this.icon,
    required this.color,
    this.size = 40,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: size,
      width: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: size * 0.5, color: color),
    );
  }
}

/// Deep-pine gradient panel with a subtle paw-print pattern — the brand's
/// hero surface (login, dashboards, Pet ID).
class HeroPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadiusGeometry borderRadius;
  const HeroPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(24),
    this.borderRadius = const BorderRadius.all(Radius.circular(28)),
  });

  @override
  Widget build(BuildContext context) {
    final accents = context.accents;
    return Container(
      decoration: BoxDecoration(
        gradient: accents.heroGradient,
        borderRadius: borderRadius,
      ),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        painter: PawPatternPainter(
          color: Colors.white.withValues(alpha: 0.05),
        ),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Scatters softly rotated paw prints across the canvas. Deterministic (no
/// randomness), so it renders identically everywhere — including the Pet ID
/// image export.
class PawPatternPainter extends CustomPainter {
  final Color color;
  const PawPatternPainter({required this.color});

  // (x, y, scale, rotation) in normalized coordinates.
  static const _spots = <(double, double, double, double)>[
    (0.06, 0.16, 1.00, -0.45),
    (0.24, 0.72, 0.72, 0.50),
    (0.44, 0.24, 0.55, 0.25),
    (0.63, 0.78, 0.95, -0.30),
    (0.82, 0.18, 0.78, 0.65),
    (0.94, 0.58, 0.52, -0.55),
    (0.14, 0.47, 0.45, 1.05),
    (0.55, 0.52, 0.40, -0.95),
    (0.34, 0.04, 0.52, 0.90),
    (0.76, 0.44, 0.46, 0.15),
    (0.04, 0.88, 0.58, 0.75),
    (0.90, 0.92, 0.66, 0.35),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final base = size.shortestSide * 0.17;
    for (final (x, y, s, r) in _spots) {
      _paw(canvas, Offset(x * size.width, y * size.height), base * s, r, paint);
    }
  }

  void _paw(Canvas canvas, Offset center, double s, double angle, Paint p) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    // Main pad.
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(0, s * 0.34), width: s * 1.02, height: s * 0.82),
      p,
    );
    // Toes.
    for (final (dx, dy, w, h) in const <(double, double, double, double)>[
      (-0.55, -0.14, 0.40, 0.50),
      (-0.18, -0.42, 0.40, 0.54),
      (0.18, -0.42, 0.40, 0.54),
      (0.55, -0.14, 0.40, 0.50),
    ]) {
      canvas.drawOval(
        Rect.fromCenter(
            center: Offset(dx * s, dy * s), width: w * s, height: h * s),
        p,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PawPatternPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Fade + rise entrance. Give list items an increasing [index] for a gentle
/// stagger. Purely decorative — content is laid out immediately.
class Entrance extends StatelessWidget {
  final Widget child;
  final int index;
  const Entrance({super.key, required this.child, this.index = 0});

  @override
  Widget build(BuildContext context) {
    final delayMs = 45 * (index > 12 ? 12 : index);
    final totalMs = 380 + delayMs;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: totalMs),
      curve: Interval(delayMs / totalMs, 1, curve: Curves.easeOutCubic),
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, (1 - t) * 14),
          child: child,
        ),
      ),
      child: child,
    );
  }
}
