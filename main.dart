import 'package:flutter/material.dart';
import 'home_page.dart';

void main() => runApp(const TotoApp());

class TotoApp extends StatelessWidget {
  const TotoApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Toto AI',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: Colors.green, useMaterial3: true),
        darkTheme: ThemeData(
            colorSchemeSeed: Colors.green,
            brightness: Brightness.dark,
            useMaterial3: true),
        home: const HomePage(),
      );
}
