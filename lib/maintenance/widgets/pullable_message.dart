import 'package:flutter/material.dart';

class PullableMessage extends StatelessWidget {
  const PullableMessage({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(height: constraints.maxHeight, child: child),
        ],
      ),
    );
  }
}
