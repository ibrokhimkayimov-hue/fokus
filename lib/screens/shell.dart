import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/i18n.dart';
import '../ui/palette.dart';
import 'apps.dart';
import 'home.dart';
import 'plan.dart';
import 'profile.dart';
import 'stats.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    AppScope.of(context);
    final pal = context.pal;
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(() => _tab = 0);
      },
      child: Scaffold(
        body: switch (_tab) {
          0 => HomeScreen(onOpenApps: () => setState(() => _tab = 1)),
          1 => const AppsScreen(),
          2 => const StatsScreen(),
          3 => const PlanScreen(),
          _ => const ProfileScreen(),
        },
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            color: pal.card,
            border: Border(top: BorderSide(color: pal.line)),
          ),
          child: NavigationBarTheme(
            data: NavigationBarThemeData(
              backgroundColor: Colors.transparent,
              elevation: 0,
              height: 68,
              indicatorColor: indigo.withValues(alpha: 0.2),
              labelTextStyle: WidgetStateProperty.resolveWith(
                (s) => TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  overflow: TextOverflow.ellipsis,
                  color: s.contains(WidgetState.selected) ? pal.accent : pal.muted,
                ),
              ),
              iconTheme: WidgetStateProperty.resolveWith(
                (s) => IconThemeData(color: s.contains(WidgetState.selected) ? pal.accent : pal.muted),
              ),
            ),
            child: NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: (i) => setState(() => _tab = i),
              destinations: [
                NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home_rounded), label: t('tabHome')),
                NavigationDestination(icon: const Icon(Icons.grid_view_outlined), selectedIcon: const Icon(Icons.grid_view_rounded), label: t('tabApps')),
                NavigationDestination(icon: const Icon(Icons.bar_chart_rounded), label: t('tabStats')),
                NavigationDestination(icon: const Icon(Icons.event_note_outlined), selectedIcon: const Icon(Icons.event_note_rounded), label: t('tabPlan')),
                NavigationDestination(icon: const Icon(Icons.person_outline_rounded), selectedIcon: const Icon(Icons.person_rounded), label: t('tabProfile')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
