import 'package:flutter/material.dart';

import '../theme.dart';

class DieFace extends StatelessWidget {
  final int value;
  final double size;
  const DieFace({super.key, required this.value, this.size = 52});

  static const _pips = {
    1: [4],
    2: [0, 8],
    3: [0, 4, 8],
    4: [0, 2, 6, 8],
    5: [0, 2, 4, 6, 8],
    6: [0, 2, 3, 5, 6, 8],
  };

  @override
  Widget build(BuildContext context) {
    final on = _pips[value.clamp(1, 6)]!;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      transitionBuilder: (child, a) => RotationTransition(turns: Tween(begin: 0.75, end: 1.0).animate(a), child: child),
      child: Container(
        key: ValueKey(value),
        width: size,
        height: size,
        padding: EdgeInsets.all(size * 0.14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(size * 0.22),
          border: Border.all(color: AppColors.paperInk, width: size * 0.05),
        ),
        child: GridView.count(
          crossAxisCount: 3,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          children: [
            for (var i = 0; i < 9; i++)
              Center(
                child: on.contains(i)
                    ? Container(
                        width: size * 0.15,
                        height: size * 0.15,
                        decoration: const BoxDecoration(color: AppColors.paperInk, shape: BoxShape.circle),
                      )
                    : null,
              ),
          ],
        ),
      ),
    );
  }
}
