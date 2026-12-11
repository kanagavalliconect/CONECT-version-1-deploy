import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

class CampusTwinPage extends StatelessWidget {
  const CampusTwinPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Campus Twin')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                        color: AppColors.primary.withOpacity(0.4),
                        blurRadius: 30,
                        offset: const Offset(0, 12))
                  ],
                ),
                child:
                    const Icon(Icons.view_in_ar, color: Colors.white, size: 64),
              ),
              const SizedBox(height: 24),
              const Text('Virtual Campus Tour',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text(
                '3D immersive campus walkthrough — explore every building, classroom, and facility from anywhere.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textMuted, height: 1.5),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('🎨 3D tour loading — coming soon!')),
                    );
                  },
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Start Tour'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
