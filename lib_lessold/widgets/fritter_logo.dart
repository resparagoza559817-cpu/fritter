import 'package:flutter/material.dart';

import '../theme.dart';

/// The Fritter logo from the DartPad prototype: a wallet icon over the name.
/// Drawn with code, so it needs no image file and stays sharp at any size.
class FritterLogo extends StatelessWidget {
  final double size;

  const FritterLogo({super.key, this.size = 96});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.account_balance_wallet, size: size, color: sage),
        SizedBox(height: size * 0.12),
        Text(
          'Fritter',
          style: TextStyle(
            color: sage,
            fontSize: size * 0.42,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}
