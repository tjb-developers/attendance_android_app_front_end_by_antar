import 'package:flutter/material.dart';

import 'portal_widgets.dart';

class AppScaffoldWithNav extends StatelessWidget {
  const AppScaffoldWithNav({
    super.key,
    required this.path,
    required this.child,
  });
  final String path;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Punch owns its scroll controller so tapping its selected tab returns to the top.
    if (path == '/home') return child;
    return Scaffold(
      extendBody: true,
      body: child,
      bottomNavigationBar: PortalNav(selected: path),
    );
  }
}
