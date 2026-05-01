import 'package:flutter/material.dart';

import 'pages/app_palette.dart';
import 'pages/contacts_page.dart';
import 'pages/home_page.dart';
import 'pages/info_safety_guide_page.dart';
import 'pages/profile_page.dart';
import 'pages/report_page.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({
    super.key,
  });

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = 0;
  int _homeRefreshToken = 0;

  List<Widget> get _pages => <Widget>[
        HomePage(refreshToken: _homeRefreshToken),
        const InfoSafetyGuidePage(),
        const ReportPage(),
        const ContactsPage(),
        const ProfilePage(),
      ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _pages,
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        type: BottomNavigationBarType.fixed,
        backgroundColor: AppPalette.navySoft,
        selectedItemColor: AppPalette.teal,
        unselectedItemColor: AppPalette.slate,
        selectedFontSize: 12,
        unselectedFontSize: 11,
        onTap: (int index) {
          setState(() {
            _currentIndex = index;
            if (index == 0) {
              _homeRefreshToken++;
            }
          });
        },
        items: const <BottomNavigationBarItem>[
          BottomNavigationBarItem(icon: Icon(Icons.home_rounded), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.health_and_safety_outlined), label: 'Safety'),
          BottomNavigationBarItem(icon: Icon(Icons.report_outlined), label: 'Report'),
          BottomNavigationBarItem(icon: Icon(Icons.support_agent_rounded), label: 'Contacts'),
          BottomNavigationBarItem(icon: Icon(Icons.account_circle_outlined), label: 'Profile'),
        ],
      ),
    );
  }
}

class MainWrapper extends StatelessWidget {
  const MainWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return const MainScreen();
  }
}
