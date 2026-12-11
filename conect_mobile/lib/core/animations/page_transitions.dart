import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class FadeSlideTransition extends CustomTransitionPage {
  FadeSlideTransition({
    required Widget child,
    required LocalKey key,
  }) : super(
          key: key,
          child: child,
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final curve =
                CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
            return FadeTransition(
              opacity: curve,
              child: SlideTransition(
                position: Tween<Offset>(
                        begin: const Offset(0.04, 0), end: Offset.zero)
                    .animate(curve),
                child: child,
              ),
            );
          },
          transitionDuration: const Duration(milliseconds: 320),
        );
}
