import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../features/auth/data/repositories/auth_repository.dart';
import '../features/auth/presentation/screens/login_screen.dart';
import '../features/auth/presentation/screens/register_screen.dart';
import '../features/home/presentation/screens/home_screen.dart';
class MasariApp extends StatelessWidget {
  const MasariApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'مساري',
      theme: AppTheme.lightTheme,
      builder: (context, child) {
        return Directionality(textDirection: TextDirection.rtl, child: child!);   },
      home: const AuthGate(),);}}
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});
  @override
  State<AuthGate> createState() => _AuthGateState();}
class _AuthGateState extends State<AuthGate> {
  late Future<Widget> _initialScreen;
  @override
  void initState() {
    super.initState();
    _initialScreen = _resolveInitialScreen();}
  Future<Widget> _resolveInitialScreen() async {
    final auth = AuthRepository.instance;
    // An active session goes directly to Home.
    if (await auth.isLoggedIn()) {
      return const HomeScreen();  }
    // Existing account requires login.
    if (await auth.hasAccount()) {
      return const LoginScreen();  }
    // First use requires account creation.
    return const RegisterScreen(); }
  void _retry() {
    setState(() {
      _initialScreen = _resolveInitialScreen();
    });}
  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Widget>(
      future: _initialScreen,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: Colors.white,
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          debugPrint('MASARI AUTH INITIALIZATION ERROR: ${snapshot.error}');
          return Scaffold(
            backgroundColor: Colors.white,
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(25),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: Colors.red,
                      size: 55,
                    ),
                    const SizedBox(height: 15),
                    const Text(
                      'تعذر فتح التطبيق',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 15),
                    ElevatedButton.icon(
                      onPressed: _retry,
                      icon: const Icon(Icons.refresh),
                      label: const Text('إعادة المحاولة'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        return snapshot.data ?? const RegisterScreen();
      },
    );
  }
}
