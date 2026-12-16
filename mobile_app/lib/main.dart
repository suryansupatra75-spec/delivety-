import 'package:flutter/material.dart';

import 'screens/admin_screen.dart';
import 'screens/driver_screen.dart';
import 'screens/home_screen.dart';
import 'services/api_client.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const DropJetApp());
}

class DropJetApp extends StatelessWidget {
  const DropJetApp({
    super.key,
    this.apiClient,
  });

  final DropJetApiClient? apiClient;

  @override
  Widget build(BuildContext context) {
    final client = apiClient ?? DropJetApiClient();
    return MaterialApp(
      title: 'DropJet',
      debugShowCheckedModeBanner: false,
      theme: DropJetTheme.lightTheme,
      home: DropJetShell(apiClient: client),
    );
  }
}

class DropJetShell extends StatefulWidget {
  const DropJetShell({
    super.key,
    required this.apiClient,
  });

  final DropJetApiClient apiClient;

  @override
  State<DropJetShell> createState() => _DropJetShellState();
}

class _DropJetShellState extends State<DropJetShell> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: switch (_selectedIndex) {
        0 => HomeScreen(apiClient: widget.apiClient),
        1 => DriverScreen(apiClient: widget.apiClient),
        _ => AdminScreen(apiClient: widget.apiClient),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        backgroundColor: DropJetColors.card,
        indicatorColor: DropJetColors.primaryTint,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.local_shipping_outlined),
            selectedIcon:
                Icon(Icons.local_shipping_rounded, color: DropJetColors.primary),
            label: 'Customer',
          ),
          NavigationDestination(
            icon: Icon(Icons.sports_motorsports_outlined),
            selectedIcon: Icon(Icons.sports_motorsports_rounded,
                color: DropJetColors.primary),
            label: 'Driver',
          ),
          NavigationDestination(
            icon: Icon(Icons.analytics_outlined),
            selectedIcon:
                Icon(Icons.analytics_rounded, color: DropJetColors.primary),
            label: 'Admin',
          ),
        ],
      ),
    );
  }
}
