import 'package:flutter/material.dart';

/// A hand emoji that bursts from tap position and fades up.
class ClapBurst extends StatefulWidget {
  const ClapBurst({super.key});

  @override
  State<ClapBurst> createState() => _ClapBurstState();
}

class _ClapBurstState extends State<ClapBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _scale;
  late final Animation<double> _opacity;
  late final Animation<double> _offset;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _scale = Tween<double>(begin: 0.4, end: 1.6).animate(
      CurvedAnimation(parent: _c, curve: Curves.easeOutBack),
    );
    _opacity = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0, end: 1), weight: 30),
      TweenSequenceItem(tween: Tween(begin: 1, end: 0), weight: 70),
    ]).animate(_c);
    _offset = Tween<double>(begin: 0, end: -80).animate(
      CurvedAnimation(parent: _c, curve: Curves.easeOutCubic),
    );
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) => Transform.translate(
        offset: Offset(0, _offset.value),
        child: Transform.scale(
          scale: _scale.value,
          child: Opacity(
            opacity: _opacity.value,
            child: const Text(
              '👏',
              style: TextStyle(fontSize: 64),
            ),
          ),
        ),
      ),
    );
  }
}
