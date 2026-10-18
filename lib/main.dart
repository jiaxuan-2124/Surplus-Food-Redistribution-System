import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const supabaseUrl = 'https://gciqczoggxilcwnwmspk.supabase.co';
const supabaseAnonKey = 'sb_publishable_DCk4PVuCPyfHcKAHZV7AAw_k5-ekazZ';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: supabaseUrl,
    anonKey: supabaseAnonKey,
  );

  debugPrint('Supabase initialized successfully.');
  runApp(const SurplusFoodApp());
}

class SurplusFoodApp extends StatelessWidget {
  const SurplusFoodApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Supabase Connection Test',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.teal,
        useMaterial3: true,
      ),
      home: const ConnectionTestPage(),
    );
  }
}

class ConnectionTestPage extends StatefulWidget {
  const ConnectionTestPage({super.key});

  @override
  State<ConnectionTestPage> createState() => _ConnectionTestPageState();
}

class _ConnectionTestPageState extends State<ConnectionTestPage> {
  bool isLoading = false;
  String resultMessage = 'Tap the button to test database connection.';
  List<Map<String, dynamic>> records = [];

  Future<void> testDatabaseConnection() async {
    setState(() {
      isLoading = true;
      resultMessage = 'Connecting to database...';
    });

    try {
      final supabase = Supabase.instance.client;

      // Querying the connection test table
      final data = await supabase
          .from('connection_test')
          .select();

      debugPrint('Connection test result: $data');

      if (!mounted) return;

      setState(() {
        records = List<Map<String, dynamic>>.from(data);
        resultMessage = records.isEmpty
            ? 'Connected successfully, but table is empty.'
            : 'Connected successfully! Fetched ${records.length} record(s).';
      });
    } catch (error) {
      debugPrint('Connection error: $error');

      if (!mounted) return;

      setState(() {
        resultMessage = 'Connection Failed:\n$error';
        records = [];
      });
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Supabase Connectivity Test'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const Icon(
              Icons.wifi_rounded,
              size: 60,
              color: Colors.teal,
            ),
            const SizedBox(height: 12),
            const Text(
              'Database Status',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              resultMessage,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: isLoading ? null : testDatabaseConnection,
              icon: const Icon(Icons.sync),
              label: Text(
                isLoading ? 'Testing...' : 'Test Connection',
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: records.isEmpty
                  ? const Center(
                child: Text('No records to display yet.'),
              )
                  : ListView.builder(
                itemCount: records.length,
                itemBuilder: (context, index) {
                  final record = records[index];

                  return Card(
                    child: ListTile(
                      leading: const CircleAvatar(
                        child: Icon(Icons.data_object),
                      ),
                      title: Text(
                        // Dynamically grabs the first available text key or falls back
                        record.values.isNotEmpty
                            ? record.values.first.toString()
                            : 'Record $index',
                      ),
                      subtitle: Text(
                        record.entries
                            .map((entry) => '${entry.key}: ${entry.value}')
                            .join('\n'),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}