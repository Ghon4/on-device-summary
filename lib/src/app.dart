import 'package:flutter/material.dart';

import 'ui/home_screen.dart';

class OnDeviceApp extends StatelessWidget {
  const OnDeviceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(title: 'On-device summary', home: HomeScreen());
  }
}
