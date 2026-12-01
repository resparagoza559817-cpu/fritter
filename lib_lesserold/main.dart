import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'cloud/firebase_setup.dart';
import 'screens/home_shell.dart';
import 'screens/welcome_screen.dart';
import 'state/app_state.dart';
import 'theme.dart';
import 'widgets/fritter_logo.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Windows/Linux/macOS have no built-in SQLite, so use the FFI version there.
  // (On Android and iOS nothing changes.) Remove this block when you only
  // test on a phone, if you like.
  if (kIsWeb) {
    databaseFactory = databaseFactoryFfiWebNoWebWorker;
  } else if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  await initFirebase(); // cloud records (never stops the app if it fails)

  runApp(
    ChangeNotifierProvider(
      create: (_) => AppState(),
      child: const FritterApp(),
    ),
  );
}

class FritterApp extends StatelessWidget {
  const FritterApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Fritter',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: const SplashScreen(),
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  String? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final state = context.read<AppState>();
    try {
      // Open the database and show the logo for at least 2 seconds.
      await Future.wait<void>([
        state.init(),
        Future<void>.delayed(const Duration(seconds: 2)),
      ]);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) =>
            state.current == null ? const WelcomeScreen() : const HomeShell(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: forest,
      body: Center(
        child: _error == null
            ? const FritterLogo(size: 110)
            : Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Could not start Fritter.\n\n$_error\n\n'
                  '(If you are in a browser, make sure sqlite3.wasm is in the web folder.)',
                  style: const TextStyle(color: cream),
                  textAlign: TextAlign.center,
                ),
              ),
      ),
    );
  }
}
