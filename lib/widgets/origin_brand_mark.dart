import 'package:flutter/widgets.dart';

class OriginBrandMark extends StatelessWidget {
  const OriginBrandMark({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/icons/origin_brand.png',
      width: size,
      height: size,
      excludeFromSemantics: true,
    );
  }
}
