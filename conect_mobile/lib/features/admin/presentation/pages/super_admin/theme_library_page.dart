import 'package:flutter/material.dart';
import '../../../../../core/theme/super_admin_theme.dart';

class ThemeLibraryPage extends StatelessWidget {
  const ThemeLibraryPage({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SuperAdminTheme.background,
      body: Center(child: Text('Theme Library')),
    );
  }
}
