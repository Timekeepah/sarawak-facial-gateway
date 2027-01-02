import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/core/widgets/sfg_svg.dart';

/// Decorative triple arch outlines bleeding off the right edge of every orange header.
class SfgHeaderArchesPainter extends CustomPainter {
  const SfgHeaderArchesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final configs = [
      (width: 240.0, top: -18.0, opacity: 0.14),
      (width: 192.0, top: 8.0, opacity: 0.18),
      (width: 144.0, top: 34.0, opacity: 0.22),
    ];
    final cx = size.width - 12;
    final bottom = size.height + 24;

    for (final cfg in configs) {
      final left = cx - cfg.width / 2;
      final right = cx + cfg.width / 2;
      final radius = cfg.width / 2;
      final path = Path()
        ..moveTo(left, bottom)
        ..lineTo(left, cfg.top + radius)
        ..arcToPoint(
          Offset(right, cfg.top + radius),
          radius: Radius.circular(radius),
        )
        ..lineTo(right, bottom);
      canvas.drawPath(
        path,
        Paint()
          ..color = AppColors.paper.withValues(alpha: cfg.opacity)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Flat `#EA580C` header with decorative receding arches and an overlapping
/// 28 dp top-rounded white content sheet matching `BUILDER_NOTE.md`.
///
/// The header grows cleanly if titles wrap or system text scale increases.
class SfgDoorwayScaffold extends StatelessWidget {
  const SfgDoorwayScaffold({
    super.key,
    required this.headerHeight,
    required this.body,
    this.title,
    this.headerContent,
    this.onBack,
    this.backKey,
    this.trailing,
    this.sheetPadding = const EdgeInsets.fromLTRB(20, 24, 20, 32),
    this.sheetScrollable = true,
    this.maxContentWidth = 420,
    this.overlap = 28,
    this.backgroundColor = AppColors.paper,
    this.headerCenterWidget,
  });

  final double headerHeight;
  final String? title;
  final Widget? headerContent;
  final Widget? headerCenterWidget;
  final VoidCallback? onBack;
  final Key? backKey;
  final Widget? trailing;
  final Widget body;
  final EdgeInsetsGeometry sheetPadding;
  final bool sheetScrollable;
  final double maxContentWidth;
  final double overlap;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final minHeaderHeight = (headerHeight - overlap).clamp(96.0, 320.0);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: backgroundColor,
        body: Column(
          children: [
            // Flat #EA580C header with right-bleeding faint arch outlines.
            Container(
              width: double.infinity,
              constraints: BoxConstraints(
                minHeight: minHeaderHeight + topInset,
              ),
              color: AppColors.door,
              child: Stack(
                children: [
                  const Positioned.fill(
                    child: ExcludeSemantics(
                      child: ClipRect(
                        child: CustomPaint(painter: SfgHeaderArchesPainter()),
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(20, topInset + 8, 20, 16),
                    child:
                        headerContent ??
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (onBack != null || trailing != null)
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  if (onBack != null)
                                    Transform.translate(
                                      offset: const Offset(-12, 0),
                                      child: IconButton(
                                        key: backKey,
                                        tooltip: 'Back',
                                        constraints: const BoxConstraints(
                                          minWidth: 48,
                                          minHeight: 48,
                                        ),
                                        onPressed: onBack,
                                        icon: const SfgIcon(
                                          'arrow-left',
                                          size: 24,
                                          color: AppColors.paper,
                                        ),
                                      ),
                                    )
                                  else
                                    const SizedBox(width: 48, height: 48),
                                  ?trailing,
                                ],
                              ),
                            if (headerCenterWidget != null)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 16,
                                ),
                                child: Center(child: headerCenterWidget),
                              )
                            else if (title != null) ...[
                              SizedBox(
                                height: onBack != null || trailing != null
                                    ? 8
                                    : 28,
                              ),
                              Text(
                                title!,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  color: AppColors.paper,
                                  fontSize: 30,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.9,
                                  height: 34 / 30,
                                ),
                              ),
                            ],
                          ],
                        ),
                  ),
                ],
              ),
            ),
            // White sheet seamlessly meeting the flat #EA580C header with 28 dp rounded top corners.
            Expanded(
              child: ColoredBox(
                color: AppColors.door,
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: backgroundColor,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(overlap),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: MediaQuery.removePadding(
                    context: context,
                    removeTop: true,
                    child: sheetScrollable
                        ? SingleChildScrollView(
                            padding: sheetPadding,
                            child: Center(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: maxContentWidth,
                                ),
                                child: body,
                              ),
                            ),
                          )
                        : Center(
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: maxContentWidth,
                              ),
                              child: Padding(
                                padding: sheetPadding,
                                child: body,
                              ),
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
