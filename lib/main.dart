import 'package:flutter/material.dart';

import 'pages/home_page.dart';

void main() => runApp(const DailyLifeApp());

class DailyLifeApp extends StatelessWidget {
  const DailyLifeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Daily Life',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
      home: const JournalPage(),
    );
  }
}