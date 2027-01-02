import 'package:material_ui/material_ui.dart';

/// Arch clipper matching `avatar-arch.svg` (semi-circular top, flat bottom).
class SfgArchClipper extends CustomClipper<Path> {
  const SfgArchClipper();

  @override
  Path getClip(Size size) {
    final radius = size.width / 2;
    return Path()
      ..moveTo(0, size.height)
      ..lineTo(0, radius)
      ..arcToPoint(Offset(size.width, radius), radius: Radius.circular(radius))
      ..lineTo(size.width, size.height)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
