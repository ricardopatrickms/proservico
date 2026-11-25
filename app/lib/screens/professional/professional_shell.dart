import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import '../../services/realtime_service.dart';
import '../../services/session_store.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_menu_screen.dart';
import '../auth/login_screen.dart';
import 'professional_dashboard_screen.dart';
import 'professional_history_screen.dart';
import 'professional_in_progress_screen.dart';
import 'professional_placeholder_screen.dart';
import 'professional_profile_screen.dart';
import 'professional_received_screen.dart';

enum ProfessionalNav {
  dashboard,
  received,
  inProgress,
  history,
  profile,
}

class ProfessionalShell extends StatefulWidget {
  const ProfessionalShell({super.key});

  @override
  State<ProfessionalShell> createState() => _ProfessionalShellState();
}

class _ProfessionalShellState extends State<ProfessionalShell>
    with WidgetsBindingObserver {
  ProfessionalNav _nav = ProfessionalNav.dashboard;
  static const double _sidebarBreakpoint = 900;

  bool _showingMenu = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      RealtimeService.instance.connect();
      RealtimeService.instance.requestResync();
    }
  }

  String get _userName {
    final name = SessionStore.instance.currentUser?.name.trim() ?? 'Profissional';
    return name.isEmpty ? 'Profissional' : name.split(RegExp(r'\s+')).first;
  }

  String get _initial {
    final name = SessionStore.instance.currentUser?.name.trim() ?? 'P';
    return name.isNotEmpty ? name[0].toUpperCase() : 'P';
  }

  Widget _pageFor(ProfessionalNav nav) {
    return switch (nav) {
      ProfessionalNav.dashboard => const ProfessionalDashboardScreen(),
      ProfessionalNav.history => const ProfessionalHistoryScreen(),
      ProfessionalNav.profile => const ProfessionalProfileScreen(),
      ProfessionalNav.received => const ProfessionalReceivedScreen(),
      ProfessionalNav.inProgress => const ProfessionalInProgressScreen(),
    };
  }

  Future<void> _logout() async {
    await AuthService.instance.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  void _openMenu() => setState(() => _showingMenu = true);

  void _closeMenu() => setState(() => _showingMenu = false);

  void _selectNav(ProfessionalNav nav) {
    setState(() {
      _showingMenu = false;
      _nav = nav;
    });
  }

  void _onMobileDestinationSelected(int i) {
    setState(() {
      _showingMenu = false;
      if (i == 0) _nav = ProfessionalNav.dashboard;
      if (i == 1) _nav = ProfessionalNav.received;
      if (i == 2) _nav = ProfessionalNav.profile;
    });
  }

  int _selectedBottomIndex() {
    return switch (_nav) {
      ProfessionalNav.received => 1,
      ProfessionalNav.profile => 2,
      _ => 0,
    };
  }

  Widget _mobileMenu() {
    return AppMenuScreen(
      title: 'Menu',
      subtitle: 'Olá, $_userName',
      onClose: _closeMenu,
      items: [
        AppMenuItem(
          label: 'Dashboard',
          icon: Icons.dashboard_outlined,
          onTap: () => _selectNav(ProfessionalNav.dashboard),
        ),
        AppMenuItem(
          label: 'Serviços Recebidos',
          icon: Icons.assignment_outlined,
          onTap: () => _selectNav(ProfessionalNav.received),
        ),
        AppMenuItem(
          label: 'Serviços em Andamento',
          icon: Icons.schedule_outlined,
          onTap: () => _selectNav(ProfessionalNav.inProgress),
        ),
        AppMenuItem(
          label: 'Histórico de Serviços',
          icon: Icons.history,
          onTap: () => _selectNav(ProfessionalNav.history),
        ),
        AppMenuItem(
          label: 'Meu Perfil',
          icon: Icons.person_outline,
          onTap: () => _selectNav(ProfessionalNav.profile),
        ),
      ],
      footerItems: [
        AppMenuItem(
          label: 'Sair',
          icon: Icons.logout,
          danger: true,
          onTap: _logout,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= _sidebarBreakpoint;

    return Theme(
      data: AppTheme.light,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: wide
            ? Row(
                children: [
                  _ProfessionalSidebar(
                    selected: _nav,
                    userName: _userName,
                    initial: _initial,
                    onSelect: (n) => setState(() => _nav = n),
                    onLogout: _logout,
                  ),
                  Expanded(child: _pageFor(_nav)),
                ],
              )
            : (_showingMenu
                ? _mobileMenu()
                : ProfessionalMenuScope(
                    onOpenMenu: _openMenu,
                    child: _pageFor(_nav),
                  )),
        bottomNavigationBar: wide || _showingMenu
            ? null
            : NavigationBar(
                selectedIndex: _selectedBottomIndex(),
                onDestinationSelected: _onMobileDestinationSelected,
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.dashboard_outlined),
                    selectedIcon: Icon(Icons.dashboard),
                    label: 'Dashboard',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.assignment_outlined),
                    selectedIcon: Icon(Icons.assignment),
                    label: 'Serviços recebidos',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.person_outline),
                    selectedIcon: Icon(Icons.person),
                    label: 'Perfil',
                  ),
                ],
              ),
      ),
    );
  }
}

class _ProfessionalSidebar extends StatelessWidget {
  final ProfessionalNav selected;
  final String userName;
  final String initial;
  final ValueChanged<ProfessionalNav> onSelect;
  final VoidCallback onLogout;

  const _ProfessionalSidebar({
    required this.selected,
    required this.userName,
    required this.initial,
    required this.onSelect,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 260,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(right: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Painel Profissional',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: AppColors.primary,
                        child: Text(
                          initial,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              userName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            const Text(
                              'Profissional',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                _item(ProfessionalNav.dashboard, Icons.dashboard_outlined, 'Dashboard'),
                _item(ProfessionalNav.received, Icons.assignment_outlined, 'Serviços Recebidos'),
                _item(ProfessionalNav.inProgress, Icons.schedule_outlined, 'Serviços em Andamento'),
                _item(ProfessionalNav.history, Icons.history, 'Histórico de Serviços'),
                _item(ProfessionalNav.profile, Icons.person_outline, 'Meu Perfil'),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 16),
            child: ListTile(
              dense: true,
              leading: const Icon(Icons.logout, size: 20, color: AppColors.danger),
              title: const Text(
                'Sair',
                style: TextStyle(fontSize: 14, color: AppColors.danger),
              ),
              onTap: onLogout,
            ),
          ),
        ],
      ),
    );
  }

  Widget _item(ProfessionalNav nav, IconData icon, String label) {
    final active = selected == nav;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: active ? AppColors.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: () => onSelect(nav),
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: active ? Colors.white : AppColors.textSecondary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      color: active ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
