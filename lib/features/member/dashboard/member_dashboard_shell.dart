import 'package:flutter/material.dart';
import '../history/member_history_screen.dart';
import '../payment/member_payment_screen.dart';
import 'member_home_screen.dart';

class MemberDashboardShell extends StatefulWidget {
  const MemberDashboardShell({super.key});

  @override
  State<MemberDashboardShell> createState() => _MemberDashboardShellState();
}

class _MemberDashboardShellState extends State<MemberDashboardShell> {
  int _currentIndex = 0;

  static const List<Widget> _pages = [
    MemberHomeScreen(),
    MemberPaymentScreen(),
    MemberHistoryScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _pages[_currentIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.currency_rupee_outlined),
            selectedIcon: Icon(Icons.currency_rupee_rounded),
            label: 'Payment',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history_rounded),
            label: 'History',
          ),
        ],
      ),
    );
  }
}
