import 'package:flutter/material.dart';

/// Loads the app logo when College runs on its own or inside the School app.
class ConectLogoImage extends StatelessWidget {
  const ConectLogoImage({super.key, this.fit = BoxFit.contain});

  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/conect_logo_silver_transparent.png',
      package: 'conect_college_erp',
      fit: fit,
      filterQuality: FilterQuality.high,
      errorBuilder: (context, error, stackTrace) => Image.asset(
        'assets/images/conect_logo_silver_transparent.png',
        fit: fit,
        filterQuality: FilterQuality.high,
      ),
    );
  }
}
