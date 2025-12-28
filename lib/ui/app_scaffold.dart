import 'package:flutter/material.dart';

class AppScaffold extends StatelessWidget {
  final String title;
  final List<Widget>? actions;
  final Widget child;

  /// if true: makes the content scroll + keyboard safe (perfect for forms)
  final bool scrollable;

  /// if true: centers content vertically when there is space (perfect for auth pages)
  final bool centerContent;

  /// extra padding around the content
  final EdgeInsets padding;

  const AppScaffold({
    super.key,
    required this.title,
    required this.child,
    this.actions,
    this.scrollable = false,
    this.centerContent = false,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    Widget content = Padding(
      padding: EdgeInsets.fromLTRB(
        padding.left,
        padding.top,
        padding.right,
        padding.bottom + bottomInset,
      ),
      child: child,
    );

    if (scrollable) {
      content = LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: centerContent ? Center(child: content) : content,
            ),
          );
        },
      );
    } else {
      if (centerContent) content = Center(child: content);
    }

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          title: Text(title),
          actions: actions,
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
        body: Stack(
          children: [
            const _AppBackground(),
            SafeArea(
              // ✅ This is the important fix:
              // body starts behind appBar because extendBodyBehindAppBar=true
              // so we push content down by toolbar height.
              child: Padding(
                padding: const EdgeInsets.only(top: kToolbarHeight),
                child: content,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AppBackground extends StatelessWidget {
  const _AppBackground();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF070A1A),
            Color(0xFF0A1030),
            Color(0xFF050716),
          ],
        ),
      ),
      child: Stack(
        children: const [
          _Glow(alignment: Alignment(-0.9, -0.7), color: Color(0xFF2BD9FF)),
          _Glow(alignment: Alignment(0.9, -0.2), color: Color(0xFF9B5CFF)),
          _Glow(alignment: Alignment(0.0, 0.9), color: Color(0xFF2BD9FF)),
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  final Alignment alignment;
  final Color color;

  const _Glow({required this.alignment, required this.color});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: Container(
        width: 380,
        height: 380,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              color.withOpacity(0.22),
              color.withOpacity(0.0),
            ],
          ),
        ),
      ),
    );
  }
}