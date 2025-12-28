import 'dart:ui';
import 'package:flutter/material.dart';
import 'app_colors.dart';

class NeonScaffold extends StatelessWidget {
  final PreferredSizeWidget? appBar;
  final Widget? body;
  final Widget? floatingActionButton;
  final FloatingActionButtonLocation? floatingActionButtonLocation;

  const NeonScaffold({
    super.key,
    this.appBar,
    this.body,
    this.floatingActionButton,
    this.floatingActionButtonLocation,
  });

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.of(context).padding.top;
    final appBarHeight = appBar?.preferredSize.height ?? 0.0;

    // Keep content under status bar + appbar (avoid double SafeArea)
    final contentTopPadding = topInset + appBarHeight;

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.transparent,
      appBar: appBar,
      floatingActionButton: floatingActionButton,
      floatingActionButtonLocation: floatingActionButtonLocation,
      body: Stack(
        children: [
          const _NeonBackground(),
          Padding(
            padding: EdgeInsets.only(top: contentTopPadding),
            child: SafeArea(
              top: false,
              bottom: true,
              child: body ?? const SizedBox.shrink(),
            ),
          ),
        ],
      ),
    );
  }
}

/// Centered scroll used by Auth screens (login/register/reset).
class NeonCenteredScroll extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final EdgeInsets padding;

  const NeonCenteredScroll({
    super.key,
    required this.child,
    this.maxWidth = 420,
    this.padding = const EdgeInsets.fromLTRB(16, 18, 16, 28),
  });

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: EdgeInsets.only(
            left: padding.left,
            top: padding.top,
            right: padding.right,
            bottom: padding.bottom + bottomInset,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: child,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _NeonBackground extends StatelessWidget {
  const _NeonBackground();

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.bgTop, AppColors.bgMid, AppColors.bgBottom],
          ),
        ),
        child: Stack(
          children: [
            const _GlowBlob(color: AppColors.neonBlue, align: Alignment(-0.8, -0.8)),
            const _GlowBlob(color: AppColors.neonPurple, align: Alignment(0.9, -0.2)),
            const _GlowBlob(color: AppColors.neonPink, align: Alignment(-0.2, 0.9)),

            // Not const (ImageFilter.blur is not const)
            BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: Container(color: Colors.transparent),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlowBlob extends StatelessWidget {
  final Color color;
  final Alignment align;

  const _GlowBlob({required this.color, required this.align});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: align,
      child: Container(
        width: 320,
        height: 320,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withOpacity(0.10),
          boxShadow: [
            BoxShadow(
              blurRadius: 120,
              spreadRadius: 40,
              color: color.withOpacity(0.16),
            ),
          ],
        ),
      ),
    );
  }
}

/// NeonCard optimized:
/// - Default blurSigma = 0 (FAST scrolling)
/// - Use blurSigma only when needed (small count widgets)
class NeonCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadius borderRadius;

  /// 0 = no blur (fast)
  final double blurSigma;

  const NeonCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = const BorderRadius.all(Radius.circular(22)),
    this.blurSigma = 0,
  });

  @override
  Widget build(BuildContext context) {
    final cardBody = Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        color: AppColors.surface2.withOpacity(0.62),
        border: Border.all(color: AppColors.divider.withOpacity(0.65)),
        boxShadow: [
          BoxShadow(
            blurRadius: 24,
            color: Colors.black.withOpacity(0.30),
          ),
        ],
      ),
      child: child,
    );

    if (blurSigma <= 0) {
      return ClipRRect(borderRadius: borderRadius, child: cardBody);
    }

    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: cardBody,
      ),
    );
  }
}

class GlowPill extends StatelessWidget {
  final String text;
  final Color color;
  final bool solid;

  const GlowPill({
    super.key,
    required this.text,
    required this.color,
    this.solid = false,
  });

  @override
  Widget build(BuildContext context) {
    final bg = solid ? color.withOpacity(0.20) : color.withOpacity(0.12);
    final border = solid ? color.withOpacity(0.70) : color.withOpacity(0.55);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: bg,
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            blurRadius: solid ? 22 : 16,
            color: color.withOpacity(solid ? 0.20 : 0.16),
          ),
        ],
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.text,
          fontWeight: FontWeight.w800,
          fontSize: 12,
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  const SectionTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w900,
      ),
    );
  }
}

/// Shared snackbars (use everywhere)
class AppSnack {
  static void info(BuildContext context, String msg) {
    _show(context, msg, icon: Icons.info_outline_rounded);
  }

  static void success(BuildContext context, String msg) {
    _show(context, msg, icon: Icons.check_circle_outline_rounded);
  }

  static void error(BuildContext context, String msg) {
    _show(context, msg, icon: Icons.error_outline_rounded);
  }

  static void _show(
    BuildContext context,
    String msg, {
    required IconData icon,
  }) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(icon, color: AppColors.text),
            const SizedBox(width: 10),
            Expanded(child: Text(msg)),
          ],
        ),
      ),
    );
  }
}

/// Shared empty state widget
class AppEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? action;

  const AppEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: NeonCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 34, color: AppColors.neonBlue),
              const SizedBox(height: 10),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 8),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.muted, height: 1.35),
              ),
              if (action != null) ...[
                const SizedBox(height: 14),
                action!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Loading primary button (reusable)
class PrimaryButton extends StatelessWidget {
  final String label;
  final bool loading;
  final VoidCallback? onPressed;

  const PrimaryButton({
    super.key,
    required this.label,
    required this.loading,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      width: double.infinity,
      child: ElevatedButton(
        onPressed: loading ? null : onPressed,
        child: loading
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(label),
      ),
    );
  }
}
