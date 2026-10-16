
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: const String.fromEnvironment('https://gciqczoggxilcwnwmspk.supabase.co'),
    publishableKey:
    const String.fromEnvironment('sb_publishable_DCk4PVuCPyfHcKAHZV7AAw_k5-ekazZ'),
  );

  runApp(const SurplusFoodApp());
}

class SurplusFoodApp extends StatelessWidget {
  const SurplusFoodApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Surplus Food Distribution',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.teal,
        useMaterial3: true,
      ),
      home: const Scaffold(
        body: Center(
          child: Text('Surplus Food Distribution System'),
        ),
      ),
    );
  }
}
