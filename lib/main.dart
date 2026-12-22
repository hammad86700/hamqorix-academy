import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'config.dart';
import 'db.dart';
import 'logic.dart';
import 'screens.dart';
import 'special_screens.dart';
import 'state.dart';

bool _hasUser = false;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = AppDb();
  await db.open();
  _hasUser = await db.hasAnyUser();
  final themeName = await db.setting('theme_mode', 'system');
  final themeMode = switch (themeName) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };
  runApp(
    ProviderScope(
      overrides: [
        dbProvider.overrideWithValue(db),
        themeModeProvider.overrideWith((ref) => themeMode),
      ],
      child: const AcademyApp(),
    ),
  );
}

const _navy = Color(0xFF0B2A5B);
const _blue = Color(0xFF1565D8);
const _cyan = Color(0xFF00B4D8);

ThemeData _theme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: _blue,
    brightness: brightness,
    primary: brightness == Brightness.dark ? _cyan : _navy,
    secondary: _cyan,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    appBarTheme: AppBarTheme(
      backgroundColor: brightness == Brightness.dark ? null : _navy,
      foregroundColor: Colors.white,
    ),
    cardTheme: CardThemeData(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
  );
}

class AcademyApp extends ConsumerWidget {
  const AcademyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = GoRouter(
      initialLocation: _hasUser ? '/login' : '/setup',
      redirect: (context, state) {
        final session = ref.read(sessionProvider);
        final loc = state.matchedLocation;
        if (session == null && loc.startsWith('/m/')) {
          return _hasUser ? '/login' : '/setup';
        }
        if (session != null && (loc == '/login' || loc == '/setup')) {
          return '/m/dashboard';
        }
        return null;
      },
      routes: [
        GoRoute(path: '/setup', builder: (_, __) => const SetupPage()),
        GoRoute(path: '/login', builder: (_, __) => const LoginPage()),
        GoRoute(
          path: '/m/:module',
          builder: (_, state) =>
              ShellPage(module: state.pathParameters['module'] ?? 'dashboard'),
        ),
      ],
    );
    return MaterialApp.router(
      title: 'Academy Management',
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      themeMode: ref.watch(themeModeProvider),
      routerConfig: router,
    );
  }
}

Widget _brandHeader(BuildContext context, {String subtitle = ''}) {
  return Column(
    children: [
      Container(
        width: 84,
        height: 84,
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [_navy, _blue, _cyan]),
          borderRadius: BorderRadius.circular(22),
        ),
        child: const Icon(Icons.school, size: 46, color: Colors.white),
      ),
      const SizedBox(height: 14),
      Text(
        'Academy Management',
        style: Theme.of(context).textTheme.headlineSmall,
        textAlign: TextAlign.center,
      ),
      const Text(
        'HAMQORIX Software House',
        style: TextStyle(fontWeight: FontWeight.bold, color: _blue),
      ),
      const Text('Turning Ideas Into Software.'),
      if (subtitle.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(subtitle, textAlign: TextAlign.center),
      ],
    ],
  );
}

class SetupPage extends ConsumerStatefulWidget {
  const SetupPage({super.key});
  @override
  ConsumerState<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends ConsumerState<SetupPage> {
  final _academy = TextEditingController();
  final _name = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    ref.read(dbProvider).setting('academy_name').then((v) {
      if (mounted) _academy.text = v;
    });
  }

  Future<void> _create() async {
    if (_name.text.trim().isEmpty || _username.text.trim().isEmpty) {
      setState(() => _error = 'Enter your name and a username.');
      return;
    }
    if (_password.text.length < 8) {
      setState(() => _error = 'Password must be at least 8 characters.');
      return;
    }
    if (_password.text != _confirm.text) {
      setState(() => _error = 'Passwords do not match.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final db = ref.read(dbProvider);
    try {
      if (_academy.text.trim().isNotEmpty) {
        await db.setSetting('academy_name', _academy.text.trim());
      }
      await db.createUser(
        name: _name.text.trim(),
        username: _username.text.trim(),
        password: _password.text,
        role: 'Academy Admin',
      );
      final user = await db.login(_username.text.trim(), _password.text);
      _hasUser = true;
      ref.read(sessionProvider.notifier).state = user;
      if (mounted) context.go('/m/dashboard');
    } catch (e) {
      setState(() {
        _busy = false;
        _error = 'Could not create admin account: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                children: [
                  _brandHeader(
                    context,
                    subtitle:
                        'First-time setup. Create your Academy Admin '
                        'account. There is no default password — choose your own '
                        'and keep it safe.',
                  ),
                  const SizedBox(height: 22),
                  TextField(
                    controller: _academy,
                    decoration: const InputDecoration(
                      labelText: 'Academy Name',
                      prefixIcon: Icon(Icons.business),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _name,
                    decoration: const InputDecoration(
                      labelText: 'Your Full Name',
                      prefixIcon: Icon(Icons.person),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _username,
                    decoration: const InputDecoration(
                      labelText: 'Admin Username',
                      prefixIcon: Icon(Icons.alternate_email),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _password,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Password (min 8 characters)',
                      prefixIcon: Icon(Icons.lock),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _confirm,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Confirm Password',
                      prefixIcon: Icon(Icons.lock_outline),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _busy ? null : _create,
                      icon: _busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.admin_panel_settings),
                      label: const Text('Create Admin & Start'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Demo data is included so you can explore. Clear it '
                    'anytime in Settings.',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});
  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  Future<void> _login() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final db = ref.read(dbProvider);
    final user = await db.login(_username.text, _password.text);
    if (user == null) {
      setState(() {
        _busy = false;
        _error = 'Invalid username or password.';
      });
      return;
    }
    await _maybeFeeReminder(db, user);
    ref.read(sessionProvider.notifier).state = user;
    if (mounted) context.go('/m/dashboard');
  }

  /// One in-app fee reminder per day when dues are pending.
  Future<void> _maybeFeeReminder(AppDb db, DbRow user) async {
    try {
      final role = user['role'].toString();
      if (role != 'Academy Admin' && role != 'Accountant') return;
      if (await db.setting('last_fee_reminder') == todayStr()) return;
      final invs = await db.invoicesWithBalance();
      final pending = invs.where((i) => (i['balance'] as double) > 0).length;
      if (pending == 0) return;
      final total = invs.fold<double>(
        0,
        (a, i) => a + (i['balance'] as double),
      );
      await db.insertRow('notifications', {
        'title': 'Fee reminder: $pending invoice(s) pending',
        'message':
            'Total pending fees are ${money(total)}. '
            'Open Fee Management to see details.',
        'type': 'Fee Reminder',
        'audience': 'All',
        'created_at': DateTime.now().toIso8601String(),
        'is_read': 0,
      });
      await db.setSetting('last_fee_reminder', todayStr());
    } catch (_) {
      // Reminders must never block login.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                children: [
                  _brandHeader(context),
                  const SizedBox(height: 26),
                  TextField(
                    controller: _username,
                    decoration: const InputDecoration(
                      labelText: 'Username',
                      prefixIcon: Icon(Icons.alternate_email),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _password,
                    obscureText: true,
                    onSubmitted: (_) => _login(),
                    decoration: const InputDecoration(
                      labelText: 'Password',
                      prefixIcon: Icon(Icons.lock),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _busy ? null : _login,
                      icon: _busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.login),
                      label: const Text('Login'),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Works fully offline. Your data stays on this phone.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ShellPage extends ConsumerWidget {
  final String module;
  const ShellPage({super.key, required this.module});

  Widget _pageFor(String module) {
    switch (module) {
      case 'students':
        return const TabbedEntitiesPage(entityKeys: ['students']);
      case 'admissions':
        return const TabbedEntitiesPage(entityKeys: ['admissions']);
      case 'courses':
        return const TabbedEntitiesPage(entityKeys: ['courses', 'departments']);
      case 'batches':
        return const TabbedEntitiesPage(entityKeys: ['batches']);
      case 'teachers':
        return const TabbedEntitiesPage(
          entityKeys: ['teachers', 'staff', 'leaves', 'salaries'],
        );
      case 'attendance':
        return const AttendancePage();
      case 'fees':
        return const FeesPage();
      case 'exams':
        return const TabbedEntitiesPage(entityKeys: ['exams', 'subjects']);
      case 'marks':
        return const MarksPage();
      case 'timetable':
        return const TabbedEntitiesPage(entityKeys: ['timetable']);
      case 'idcards':
        return const IdCardsPage();
      case 'notifications':
        return const TabbedEntitiesPage(entityKeys: ['notifications']);
      case 'reports':
        return const ReportsPage();
      case 'users':
        return const UsersPage();
      case 'settings':
        return const SettingsPage();
      default:
        return const DashboardPage();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(refreshProvider);
    final user = ref.watch(sessionProvider);
    final role = user?['role']?.toString() ?? 'Student';
    final db = ref.read(dbProvider);
    return FutureBuilder<Map<String, String>>(
      future: db.allSettings(),
      builder: (context, snap) {
        final settings = snap.data ?? {};
        final off = (settings['modules_off'] ?? '')
            .split(',')
            .where((e) => e.isNotEmpty)
            .toSet();
        final visible = modules
            .where((m) => canAccess(role, m.id) && !off.contains(m.id))
            .toList();
        final allowed =
            visible.any((m) => m.id == module) || module == 'dashboard';
        final current = allowed ? module : 'dashboard';
        final title = modules
            .firstWhere((m) => m.id == current, orElse: () => modules.first)
            .title;
        const bottomIds = ['dashboard', 'students', 'attendance', 'fees'];
        final bottom = visible.where((m) => bottomIds.contains(m.id)).toList();
        final bottomIndex = bottom.indexWhere((m) => m.id == current);
        return Scaffold(
          appBar: AppBar(
            title: Text(title),
            actions: [
              IconButton(
                icon: const Icon(Icons.notifications),
                tooltip: 'Notifications',
                onPressed: () => context.go('/m/notifications'),
              ),
              PopupMenuButton<String>(
                onSelected: (v) async {
                  if (v == 'logout') {
                    await db.audit(
                      'logout',
                      'User logged out',
                      user?['username']?.toString() ?? '',
                    );
                    ref.read(sessionProvider.notifier).state = null;
                    if (context.mounted) context.go('/login');
                  }
                },
                itemBuilder: (ctx) => [
                  PopupMenuItem(
                    enabled: false,
                    child: Text('${user?['name']} • $role'),
                  ),
                  const PopupMenuItem(value: 'logout', child: Text('Logout')),
                ],
              ),
            ],
          ),
          drawer: Drawer(
            child: SafeArea(
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(colors: [_navy, _blue]),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.school, size: 40, color: Colors.white),
                        const SizedBox(height: 8),
                        Text(
                          settings['academy_short'] ?? 'Academy Management',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${user?['name'] ?? ''} • $role',
                          style: const TextStyle(color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      children: [
                        for (final m in visible)
                          ListTile(
                            leading: Icon(m.icon),
                            title: Text(m.title),
                            selected: m.id == current,
                            onTap: () {
                              Navigator.pop(context);
                              context.go('/m/${m.id}');
                            },
                          ),
                      ],
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.all(14),
                    child: Text(
                      'Powered by HAMQORIX\nTurning Ideas Into Software.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
          ),
          body: _pageFor(current),
          bottomNavigationBar: bottom.length < 2
              ? null
              : NavigationBar(
                  selectedIndex: bottomIndex < 0 ? 0 : bottomIndex,
                  onDestinationSelected: (i) =>
                      context.go('/m/${bottom[i].id}'),
                  destinations: bottom
                      .map(
                        (m) => NavigationDestination(
                          icon: Icon(m.icon),
                          label: m.title.split(' ').first,
                        ),
                      )
                      .toList(),
                ),
        );
      },
    );
  }
}
