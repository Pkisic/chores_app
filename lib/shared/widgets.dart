import 'package:flutter/material.dart';
import 'package:chores/app/theme.dart';

/// Reusable glassmorphic card used throughout the app.
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets? padding;
  final EdgeInsets? margin;
  final VoidCallback? onTap;
  final Color? borderColor;

  const GlassCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.onTap,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final card = Container(
      margin: margin ?? const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.card.withAlpha(200),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: borderColor ?? AppColors.divider,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(40),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: padding ?? const EdgeInsets.all(16),
        child: child,
      ),
    );

    if (onTap != null) {
      return GestureDetector(onTap: onTap, child: card);
    }
    return card;
  }
}

/// Header backdrop: a soft radial glow of [accent] from the [from] corner.
class HeaderGlow extends StatelessWidget {
  final Widget child;
  final Color accent;
  final Alignment from;

  const HeaderGlow({
    super.key,
    required this.child,
    this.accent = AppColors.primary,
    this.from = Alignment.topLeft,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 16,
        left: 20,
        right: 20,
        bottom: 16,
      ),
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: from,
          // relative to the shorter side (height): fades out ~60% across
          radius: 3,
          colors: [accent.withAlpha(71), accent.withAlpha(0)],
          stops: const [0, 0.6],
        ),
      ),
      child: child,
    );
  }
}

/// Screen header: big title with optional actions on the glow backdrop, and
/// an optional [bottom] below the title row.
class GradientHeader extends StatelessWidget {
  final String title;
  final List<Widget>? actions;
  final Widget? bottom;
  final Color accent;
  final Alignment glowFrom;

  const GradientHeader({
    super.key,
    required this.title,
    this.actions,
    this.bottom,
    this.accent = AppColors.primary,
    this.glowFrom = Alignment.topLeft,
  });

  @override
  Widget build(BuildContext context) {
    final row = Row(
      children: [
        Expanded(child: Text(title, style: headerTitleStyle)),
        ...?actions,
      ],
    );
    return HeaderGlow(
      accent: accent,
      from: glowFrom,
      child: bottom == null
          ? row
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [row, bottom!],
            ),
    );
  }
}

const headerTitleStyle = TextStyle(
  fontSize: 26,
  fontWeight: FontWeight.w800,
  letterSpacing: -0.5,
  color: AppColors.textPrimary,
);

/// Simple loading indicator.
class LoadingIndicator extends StatelessWidget {
  const LoadingIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: CircularProgressIndicator(
        color: AppColors.primary,
        strokeWidth: 3,
      ),
    );
  }
}

/// Error display widget.
class ErrorDisplay extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const ErrorDisplay({super.key, required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, color: AppColors.error, size: 48),
          const SizedBox(height: 12),
          Text(message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary)),
          if (onRetry != null) ...[
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Rounded square with the member's initial on their colour.
class MemberAvatar extends StatelessWidget {
  final String name;
  final Color color;
  final double size;
  final double fontSize;
  final VoidCallback? onTap;

  const MemberAvatar({
    super.key,
    required this.name,
    required this.color,
    this.size = 44,
    this.fontSize = 18,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    final face = SizedBox(
      width: size,
      height: size,
      child: Center(
        // dark text: every member colour is light, white would fail contrast
        child: Text(
          initial,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w800,
            color: AppColors.background,
          ),
        ),
      ),
    );
    // Colour lives on the Material so the InkWell's ink and focus show on top.
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(size / 3),
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? face : InkWell(onTap: onTap, child: face),
    );
  }
}
