import 'package:material_ui/material_ui.dart';
import 'package:project_flow_ai/projectflow_ai/application/project_plan_generator.dart';
import 'package:project_flow_ai/projectflow_ai/domain/project_plan.dart';

import 'projectflow_auth.dart';
import 'screens/projectflow_screens.dart';

part 'overview_screen.dart';

const _background = Color(0xFF090B16);
const _sidebarBackground = Color(0xFF0D1020);
const _surface = Color(0xFF111426);
const _card = Color(0xFF171B30);
const _cardBorder = Color(0x2223344D);
const _foreground = Color(0xFFF8FAFC);
const _muted = Color(0xFF94A3B8);
const _purple = Color(0xFF8B5CF6);
const _indigo = Color(0xFF6366F1);
const _cyan = Color(0xFF22D3EE);
const _pink = Color(0xFFEC4899);
const _green = Color(0xFF10B981);
const _amber = Color(0xFFF59E0B);
const _red = Color(0xFFEF4444);

const _navigationItems = <_NavigationItem>[
  _NavigationItem('Overview', Icons.grid_view_rounded),
  _NavigationItem('My Projects', Icons.folder_open_outlined),
  _NavigationItem('AI Project Planner', Icons.auto_awesome_outlined),
  _NavigationItem('Requirements', Icons.description_outlined),
  _NavigationItem('Tasks', Icons.check_circle_outline_rounded),
  _NavigationItem('User Stories', Icons.menu_book_outlined),
  _NavigationItem('Risk Analysis', Icons.shield_outlined),
  _NavigationItem('Sprints', Icons.sync_rounded),
  _NavigationItem('Reports', Icons.bar_chart_rounded),
  _NavigationItem('Team Members', Icons.people_outline_rounded),
  _NavigationItem('Settings', Icons.settings_outlined),
];

String _screenForNavigation(String destination) => switch (destination) {
  'Requirements' => 'Requirements Management',
  'Tasks' => 'Task Management Dashboard',
  'User Stories' => 'User Stories Generator',
  'Risk Analysis' => 'Risk Analysis Dashboard',
  'Sprints' => 'Sprint Dashboard',
  'Reports' => 'Project Analytics',
  'Team Members' => 'Team Management',
  _ => destination,
};

String _navigationForScreen(String screen) => switch (screen) {
  'AI-Generated Project Plan' => 'AI Project Planner',
  'Requirements Management' || 'Acceptance Criteria' => 'Requirements',
  'Task Management Dashboard' || 'Task Details' => 'Tasks',
  'User Stories Generator' => 'User Stories',
  'Risk Analysis Dashboard' || 'AI Risk Detection' => 'Risk Analysis',
  'Sprint Dashboard' || 'Sprint Planning' || 'Sprint Reports' => 'Sprints',
  'Project Analytics' || 'Report Generation' => 'Reports',
  'Team Management' => 'Team Members',
  'Notifications' || 'Settings' => 'Settings',
  _ => screen,
};

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  bool _sidebarCollapsed = false;
  bool _isAuthenticated = false;
  String _screen = 'Overview';
  ProjectPlan? _generatedPlan;
  final ProjectPlanGenerator _planGenerator = const LocalProjectPlanGenerator();

  void _selectNavigation(String destination) {
    setState(() => _screen = _screenForNavigation(destination));
  }

  void _navigateToScreen(String destination) {
    setState(() => _screen = destination);
  }

  Future<void> _generatePlan(ProjectBrief brief) async {
    final plan = await _planGenerator.generate(brief);
    if (!mounted) return;
    setState(() {
      _generatedPlan = plan;
      _screen = 'AI-Generated Project Plan';
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_isAuthenticated) {
      return ProjectFlowAuth(
        onEnter: () => setState(() => _isAuthenticated = true),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 800;
        return Scaffold(
          backgroundColor: _background,
          drawer: isDesktop
              ? null
              : Drawer(
                  width: 270,
                  backgroundColor: _sidebarBackground,
                  child: SafeArea(
                    child: Builder(
                      builder: (drawerContext) => _Sidebar(
                        collapsed: false,
                        showToggle: false,
                        selectedNavigation: _navigationForScreen(_screen),
                        onToggleCollapsed: () {},
                        onDestinationSelected: (destination) {
                          Scaffold.of(drawerContext).closeDrawer();
                          _selectNavigation(destination);
                        },
                      ),
                    ),
                  ),
                ),
          body: isDesktop
              ? Row(
                  children: [
                    SizedBox(
                      width: _sidebarCollapsed ? 76 : 244,
                      child: _Sidebar(
                        collapsed: _sidebarCollapsed,
                        showToggle: true,
                        selectedNavigation: _navigationForScreen(_screen),
                        onToggleCollapsed: () {
                          setState(
                            () => _sidebarCollapsed = !_sidebarCollapsed,
                          );
                        },
                        onDestinationSelected: _selectNavigation,
                      ),
                    ),
                    Expanded(
                      child: _MainArea(
                        isMobile: false,
                        screen: _screen,
                        generatedPlan: _generatedPlan,
                        onDestinationSelected: _navigateToScreen,
                        onGeneratePlan: _generatePlan,
                      ),
                    ),
                  ],
                )
              : _MainArea(
                  isMobile: true,
                  screen: _screen,
                  generatedPlan: _generatedPlan,
                  onDestinationSelected: _navigateToScreen,
                  onGeneratePlan: _generatePlan,
                ),
        );
      },
    );
  }
}

class _MainArea extends StatelessWidget {
  const _MainArea({
    required this.isMobile,
    required this.screen,
    required this.generatedPlan,
    required this.onDestinationSelected,
    required this.onGeneratePlan,
  });

  final bool isMobile;
  final String screen;
  final ProjectPlan? generatedPlan;
  final ValueChanged<String> onDestinationSelected;
  final Future<void> Function(ProjectBrief) onGeneratePlan;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _TopBar(
          isMobile: isMobile,
          onAskAi: () => onDestinationSelected('AI Project Assistant'),
          onNotifications: () => onDestinationSelected('Notifications'),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              isMobile ? 14 : 30,
              isMobile ? 20 : 28,
              isMobile ? 14 : 30,
              isMobile ? 24 : 52,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1600),
                child: screen == 'Overview'
                    ? _Dashboard(
                        isMobile: isMobile,
                        onDestinationSelected: onDestinationSelected,
                      )
                    : ProjectFlowScreens.build(
                        screen,
                        isMobile: isMobile,
                        onNavigate: onDestinationSelected,
                        generatedPlan: generatedPlan,
                        onGeneratePlan: onGeneratePlan,
                      ),
              ),
            ),
          ),
        ),
        if (isMobile)
          _MobileNavigation(
            screen: screen,
            onDestinationSelected: onDestinationSelected,
          ),
      ],
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.collapsed,
    required this.showToggle,
    required this.selectedNavigation,
    required this.onToggleCollapsed,
    required this.onDestinationSelected,
  });

  final bool collapsed;
  final bool showToggle;
  final String selectedNavigation;
  final VoidCallback onToggleCollapsed;
  final ValueChanged<String> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _sidebarBackground,
      padding: EdgeInsets.fromLTRB(collapsed ? 12 : 14, 20, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 42,
            child: Row(
              children: [
                Expanded(child: _ProjectFlowLogo(compact: collapsed)),
                if (showToggle)
                  IconButton(
                    tooltip: collapsed ? 'Expand sidebar' : 'Collapse sidebar',
                    onPressed: onToggleCollapsed,
                    icon: Icon(
                      collapsed
                          ? Icons.keyboard_double_arrow_right
                          : Icons.keyboard_double_arrow_left,
                      size: 18,
                    ),
                    color: _muted,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 28,
                      height: 28,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Container(
            height: 62,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.025),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _cardBorder),
            ),
            padding: EdgeInsets.all(collapsed ? 8 : 10),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [_purple, _indigo]),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const Text(
                    'PF',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                  ),
                ),
                if (!collapsed) ...[
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'PixelForge Labs',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            height: 1,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Product workspace',
                          style: TextStyle(
                            fontSize: 8,
                            height: 1,
                            color: _muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.keyboard_arrow_down,
                    size: 16,
                    color: _muted,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                for (final item in _navigationItems)
                  _SidebarItem(
                    item: item,
                    selected: item.title == selectedNavigation,
                    collapsed: collapsed,
                    onTap: () => onDestinationSelected(item.title),
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.only(top: 12),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: _cardBorder)),
            ),
            child: Column(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(9),
                  onTap: () => onDestinationSelected('Settings'),
                  child: Padding(
                    padding: const EdgeInsets.all(9),
                    child: Row(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: _purple.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.auto_awesome,
                            size: 16,
                            color: Color(0xFFC4B5FD),
                          ),
                        ),
                        if (!collapsed) ...[
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Upgrade your plan',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Unlock advanced AI',
                                  style: TextStyle(fontSize: 9, color: _muted),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const _Avatar(name: 'Alex Morgan'),
                    if (!collapsed) ...[
                      const SizedBox(width: 9),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Alex Morgan',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'alex@pixelforge.io',
                              style: TextStyle(fontSize: 9, color: _muted),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.more_horiz, size: 17, color: _muted),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.item,
    required this.selected,
    required this.collapsed,
    required this.onTap,
  });

  final _NavigationItem item;
  final bool selected;
  final bool collapsed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = selected
        ? const Color(0xFFC4B5FD)
        : const Color(0xFF8E9AB0);
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Tooltip(
        message: collapsed ? item.title : '',
        child: Material(
          color: selected
              ? _purple.withValues(alpha: 0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          child: InkWell(
            borderRadius: BorderRadius.circular(9),
            onTap: onTap,
            child: SizedBox(
              height: 40,
              child: Row(
                children: [
                  if (selected)
                    Container(
                      width: 3,
                      height: 20,
                      decoration: const BoxDecoration(
                        color: _purple,
                        borderRadius: BorderRadius.horizontal(
                          right: Radius.circular(3),
                        ),
                      ),
                    ),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: collapsed ? 0 : 12,
                      ),
                      child: Row(
                        mainAxisAlignment: collapsed
                            ? MainAxisAlignment.center
                            : MainAxisAlignment.start,
                        children: [
                          Icon(item.icon, size: 18, color: foreground),
                          if (!collapsed) ...[
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: foreground,
                                  fontSize: 12,
                                  fontWeight: selected
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                            if (item.title == 'Risk Analysis')
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: _red.withValues(alpha: 0.17),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Text(
                                  '3',
                                  style: TextStyle(
                                    color: Color(0xFFF87171),
                                    fontSize: 9,
                                  ),
                                ),
                              ),
                          ],
                        ],
                      ),
                    ),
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

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.isMobile,
    required this.onAskAi,
    required this.onNotifications,
  });

  final bool isMobile;
  final VoidCallback onAskAi;
  final VoidCallback onNotifications;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: isMobile ? 60 : 70,
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 14 : 28),
      decoration: BoxDecoration(
        color: _background.withValues(alpha: 0.92),
        border: const Border(bottom: BorderSide(color: _cardBorder)),
      ),
      child: Row(
        children: [
          if (isMobile)
            Builder(
              builder: (context) => IconButton(
                tooltip: 'Open navigation',
                onPressed: () => Scaffold.of(context).openDrawer(),
                icon: const Icon(Icons.menu),
                color: _muted,
              ),
            ),
          if (!isMobile)
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: const _GlobalSearch(),
                ),
              ),
            )
          else
            const Spacer(),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _AskAiButton(onPressed: onAskAi, compact: isMobile),
              const SizedBox(width: 8),
              _NotificationButton(onPressed: onNotifications),
              if (!isMobile) ...[
                const SizedBox(width: 10),
                Container(
                  height: 38,
                  padding: const EdgeInsets.only(left: 9),
                  decoration: const BoxDecoration(
                    border: Border(left: BorderSide(color: _cardBorder)),
                  ),
                  child: const Row(
                    children: [
                      _Avatar(name: 'Alex Morgan'),
                      SizedBox(width: 8),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Alex Morgan',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Project Manager',
                            style: TextStyle(fontSize: 8, color: _muted),
                          ),
                        ],
                      ),
                      SizedBox(width: 6),
                      Icon(Icons.keyboard_arrow_down, size: 16, color: _muted),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _GlobalSearch extends StatelessWidget {
  const _GlobalSearch();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 11),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.02),
        border: Border.all(color: _cardBorder),
        borderRadius: BorderRadius.circular(9),
      ),
      child: const Row(
        children: [
          Icon(Icons.search, color: _muted, size: 18),
          SizedBox(width: 9),
          Expanded(
            child: TextField(
              style: TextStyle(color: _foreground, fontSize: 11),
              decoration: InputDecoration(
                hintText: 'Search projects, tasks, people...',
                hintStyle: TextStyle(color: _muted, fontSize: 11),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          SizedBox(width: 8),
          Text('⌘ K', style: TextStyle(color: Color(0xFF64748B), fontSize: 9)),
        ],
      ),
    );
  }
}

class _AskAiButton extends StatelessWidget {
  const _AskAiButton({required this.onPressed, required this.compact});

  final VoidCallback onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: const Color(0xFFD8D4FF),
        backgroundColor: _purple.withValues(alpha: 0.07),
        side: BorderSide(color: _purple.withValues(alpha: 0.2)),
        padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 12),
        minimumSize: const Size(0, 36),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      ),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [_purple, _indigo]),
              borderRadius: BorderRadius.circular(7),
            ),
            child: const Icon(
              Icons.auto_awesome,
              size: 14,
              color: Colors.white,
            ),
          ),
          if (!compact) ...[
            const SizedBox(width: 7),
            const Text(
              'Ask ProjectFlow',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
            ),
          ],
        ],
      ),
    );
  }
}

class _NotificationButton extends StatelessWidget {
  const _NotificationButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Notifications',
      onPressed: onPressed,
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          const Icon(Icons.notifications_none_rounded, size: 20),
          Positioned(
            right: 0,
            top: 0,
            child: Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: _pink,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      ),
      color: _muted,
    );
  }
}

class _PageHeader extends StatelessWidget {
  const _PageHeader({
    required this.title,
    required this.subtitle,
    required this.action,
    required this.isMobile,
    required this.onAction,
  });

  final String title;
  final String subtitle;
  final String action;
  final bool isMobile;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'PROJECTFLOW / OVERVIEW',
                style: TextStyle(
                  color: Color(0xFF64748B),
                  fontSize: 8,
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                style: TextStyle(
                  color: _foreground,
                  fontSize: isMobile ? 20 : 24,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                subtitle,
                style: const TextStyle(
                  color: _muted,
                  fontSize: 11,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        _PrimaryButton(
          label: action,
          icon: Icons.add,
          compact: isMobile,
          onPressed: onAction,
        ),
      ],
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.isMobile});

  final bool isMobile;

  @override
  Widget build(BuildContext context) {
    final stats = <_StatData>[
      const _StatData(
        label: 'Total projects',
        value: '12',
        delta: '+2 this month',
        icon: Icons.folder_open_outlined,
        color: _purple,
      ),
      const _StatData(
        label: 'Active projects',
        value: '08',
        delta: '+12.5%',
        icon: Icons.sync_rounded,
        color: _cyan,
      ),
      const _StatData(
        label: 'Tasks completed',
        value: '247',
        delta: '+18.2%',
        icon: Icons.check_rounded,
        color: _green,
      ),
      const _StatData(
        label: 'Pending tasks',
        value: '36',
        delta: '8 due soon',
        icon: Icons.schedule_rounded,
        color: _amber,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth < 600
            ? 2
            : constraints.maxWidth < 1050
            ? 2
            : 4;
        const spacing = 14.0;
        final itemWidth =
            (constraints.maxWidth - (spacing * (columns - 1))) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final stat in stats)
              SizedBox(
                width: itemWidth,
                child: _StatCard(data: stat, compact: isMobile),
              ),
          ],
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.data, required this.compact});

  final _StatData data;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      padding: EdgeInsets.all(compact ? 11 : 16),
      child: Row(
        children: [
          Container(
            width: compact ? 31 : 38,
            height: compact ? 31 : 38,
            decoration: BoxDecoration(
              color: data.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(data.icon, color: data.color, size: 19),
          ),
          SizedBox(width: compact ? 8 : 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _muted, fontSize: 9),
                ),
                const SizedBox(height: 5),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      data.value,
                      style: TextStyle(
                        color: _foreground,
                        fontSize: compact ? 17 : 21,
                        height: 1,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (!compact) ...[
                      const SizedBox(width: 7),
                      Flexible(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: Text(
                            data.delta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: data.delta.startsWith('+')
                                  ? const Color(0xFF34D399)
                                  : _muted,
                              fontSize: 8,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DashboardCards extends StatelessWidget {
  const _DashboardCards({
    required this.isMobile,
    required this.onDestinationSelected,
  });

  final bool isMobile;
  final ValueChanged<String> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (width < 600) {
          return Column(
            children: [
              _ProjectProgressCard(),
              const SizedBox(height: 10),
              _ActiveProjectsCard(
                onViewAll: () => onDestinationSelected('My Projects'),
              ),
              const SizedBox(height: 10),
              _RecentActivityCard(),
              const SizedBox(height: 10),
              _CurrentSprintCard(
                onViewSprint: () => onDestinationSelected('Sprint Dashboard'),
              ),
            ],
          );
        }

        const gap = 14.0;
        if (width < 1050) {
          final halfWidth = (width - gap) / 2;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              SizedBox(width: width, child: _ProjectProgressCard()),
              SizedBox(width: halfWidth, child: const _ProjectHealthCard()),
              SizedBox(width: halfWidth, child: _RecentActivityCard()),
              SizedBox(
                width: width,
                child: _ActiveProjectsCard(
                  onViewAll: () => onDestinationSelected('My Projects'),
                ),
              ),
              SizedBox(
                width: width,
                child: _CurrentSprintCard(
                  onViewSprint: () => onDestinationSelected('Sprint Dashboard'),
                ),
              ),
            ],
          );
        }

        final unitWidth = (width - (gap * 2)) / 2.85;
        final twoColumnWidth = (unitWidth * 2) + gap;
        final oneColumnWidth = unitWidth * 0.85;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            SizedBox(width: twoColumnWidth, child: _ProjectProgressCard()),
            SizedBox(width: oneColumnWidth, child: const _ProjectHealthCard()),
            SizedBox(
              width: twoColumnWidth,
              child: _ActiveProjectsCard(
                onViewAll: () => onDestinationSelected('My Projects'),
              ),
            ),
            SizedBox(width: oneColumnWidth, child: _RecentActivityCard()),
            SizedBox(
              width: width,
              child: _CurrentSprintCard(
                onViewSprint: () => onDestinationSelected('Sprint Dashboard'),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ProjectProgressCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return _Panel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _PanelHeading(
            title: 'Project progress',
            subtitle: 'Tasks completed across all projects',
            trailing: _PeriodSelector(),
          ),
          const SizedBox(height: 15),
          const Row(
            children: [
              Text(
                '1,284',
                style: TextStyle(
                  fontSize: 23,
                  height: 1,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(width: 9),
              _StatusBadge(label: '+16.8%', color: _green),
            ],
          ),
          const SizedBox(height: 12),
          const SizedBox(height: 140, child: _ProgressChart()),
          const SizedBox(height: 12),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _ChartLabel('May 1'),
              _ChartLabel('May 7'),
              _ChartLabel('May 14'),
              _ChartLabel('May 21'),
              _ChartLabel('May 28'),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProgressChart extends StatelessWidget {
  const _ProgressChart();

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(
          width: 24,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _ChartLabel('100'),
              _ChartLabel('75'),
              _ChartLabel('50'),
              _ChartLabel('25'),
              _ChartLabel('0'),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: CustomPaint(
            painter: _ProgressChartPainter(),
            child: const SizedBox.expand(),
          ),
        ),
      ],
    );
  }
}

class _ProgressChartPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = const Color(0x1A94A3B8)
      ..strokeWidth = 1;
    for (var index = 0; index <= 4; index++) {
      final y = size.height * index / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final line = Path()
      ..moveTo(0, size.height * 0.82)
      ..cubicTo(
        size.width * 0.08,
        size.height * 0.76,
        size.width * 0.12,
        size.height * 0.48,
        size.width * 0.19,
        size.height * 0.55,
      )
      ..cubicTo(
        size.width * 0.3,
        size.height * 0.68,
        size.width * 0.33,
        size.height * 0.67,
        size.width * 0.38,
        size.height * 0.4,
      )
      ..cubicTo(
        size.width * 0.47,
        size.height * 0.25,
        size.width * 0.49,
        size.height * 0.62,
        size.width * 0.57,
        size.height * 0.3,
      )
      ..cubicTo(
        size.width * 0.66,
        size.height * 0.17,
        size.width * 0.7,
        size.height * 0.49,
        size.width * 0.76,
        size.height * 0.22,
      )
      ..cubicTo(
        size.width * 0.85,
        size.height * 0.04,
        size.width * 0.9,
        size.height * 0.39,
        size.width,
        size.height * 0.08,
      );

    final area = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    final fillPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x558B5CF6), Color(0x008B5CF6)],
      ).createShader(Offset.zero & size);
    canvas.drawPath(area, fillPaint);
    canvas.drawPath(
      line,
      Paint()
        ..color = _purple
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _ProgressChartPainter oldDelegate) => false;
}

class _ProjectHealthCard extends StatelessWidget {
  const _ProjectHealthCard();

  @override
  Widget build(BuildContext context) {
    return _Panel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _PanelHeading(
            title: 'Project health',
            subtitle: 'Overall portfolio score',
            trailing: Icon(Icons.more_horiz, size: 18, color: _muted),
          ),
          const SizedBox(height: 14),
          Center(
            child: SizedBox(
              width: 150,
              height: 150,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 150,
                    height: 150,
                    child: CircularProgressIndicator(
                      value: 0.86,
                      strokeWidth: 8,
                      strokeCap: StrokeCap.round,
                      backgroundColor: const Color(0xFF252A43),
                      valueColor: const AlwaysStoppedAnimation(_purple),
                    ),
                  ),
                  const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '86',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Excellent',
                        style: TextStyle(color: Color(0xFF34D399), fontSize: 8),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          const Divider(color: _cardBorder, height: 1),
          const SizedBox(height: 12),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _HealthLegend(color: _green, label: 'On track', count: '8'),
              _HealthLegend(color: _amber, label: 'At risk', count: '3'),
              _HealthLegend(color: _red, label: 'Delayed', count: '1'),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActiveProjectsCard extends StatelessWidget {
  const _ActiveProjectsCard({required this.onViewAll});

  final VoidCallback onViewAll;

  static const projects = <_ProjectData>[
    _ProjectData(
      name: 'ProjectFlow Mobile App',
      category: 'Product',
      progress: 78,
      dueDate: 'Jun 24',
      initials: 'SK',
      color: _purple,
    ),
    _ProjectData(
      name: 'Customer Portal 2.0',
      category: 'Engineering',
      progress: 62,
      dueDate: 'Jul 08',
      initials: 'DM',
      color: _cyan,
    ),
    _ProjectData(
      name: 'AI Analytics Engine',
      category: 'AI / ML',
      progress: 46,
      dueDate: 'Aug 18',
      initials: 'MR',
      color: _pink,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return _Panel(
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          _PanelHeading(
            title: 'Active projects',
            subtitle: 'Your highest priority work',
            trailing: TextButton.icon(
              onPressed: onViewAll,
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.chevron_right, size: 15),
              label: const Text('View all'),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFFA78BFA),
                padding: EdgeInsets.zero,
                textStyle: const TextStyle(fontSize: 9),
              ),
            ),
          ),
          const SizedBox(height: 8),
          for (var index = 0; index < projects.length; index++)
            _ProjectRow(
              data: projects[index],
              showDivider: index < projects.length - 1,
            ),
        ],
      ),
    );
  }
}

class _ProjectRow extends StatelessWidget {
  const _ProjectRow({required this.data, required this.showDivider});

  final _ProjectData data;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: showDivider
            ? const Border(bottom: BorderSide(color: Color(0x1494A3B8)))
            : null,
      ),
      child: Row(
        children: [
          _ProjectFolderIcon(color: data.color),
          const SizedBox(width: 10),
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  data.category,
                  style: const TextStyle(color: _muted, fontSize: 8),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('${data.progress}%', style: const TextStyle(fontSize: 8)),
                const SizedBox(height: 5),
                _ProgressBar(value: data.progress / 100),
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (MediaQuery.sizeOf(context).width >= 800) ...[
            const Icon(Icons.calendar_today_outlined, size: 12, color: _muted),
            const SizedBox(width: 4),
            Text(
              data.dueDate,
              style: const TextStyle(color: _muted, fontSize: 8),
            ),
            const SizedBox(width: 10),
            _Avatar(name: data.initials, size: 25, color: data.color),
          ],
        ],
      ),
    );
  }
}

class _RecentActivityCard extends StatelessWidget {
  const _RecentActivityCard();

  static const activities = <_ActivityData>[
    _ActivityData(
      initials: 'SK',
      title: 'Sarah completed “Design system audit”',
      time: '12 min ago',
      color: _green,
    ),
    _ActivityData(
      initials: 'DM',
      title: 'David created 4 tasks in Mobile App',
      time: '38 min ago',
      color: _cyan,
    ),
    _ActivityData(
      initials: 'AI',
      title: 'AI detected a new schedule risk',
      time: '1 hour ago',
      color: _purple,
    ),
    _ActivityData(
      initials: 'MR',
      title: 'Maya approved Sprint 24 plan',
      time: '2 hours ago',
      color: _pink,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return _Panel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _PanelHeading(
            title: 'Recent activity',
            subtitle: 'Latest team updates',
          ),
          const SizedBox(height: 6),
          for (var index = 0; index < activities.length; index++)
            _ActivityRow(
              data: activities[index],
              showDivider: index < activities.length - 1,
            ),
        ],
      ),
    );
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({required this.data, required this.showDivider});

  final _ActivityData data;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(
        border: showDivider
            ? const Border(bottom: BorderSide(color: Color(0x1494A3B8)))
            : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Avatar(name: data.initials, size: 25, color: data.color),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data.title,
                  style: const TextStyle(fontSize: 8, height: 1.45),
                ),
                const SizedBox(height: 3),
                Text(
                  data.time,
                  style: const TextStyle(color: _muted, fontSize: 7),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CurrentSprintCard extends StatelessWidget {
  const _CurrentSprintCard({required this.onViewSprint});

  final VoidCallback onViewSprint;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 600;
    return _Panel(
      padding: const EdgeInsets.all(18),
      gradient: const LinearGradient(
        colors: [Color(0xFF282044), _surface],
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      ),
      child: compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _SprintInfo(),
                const SizedBox(height: 18),
                const _SprintMetrics(),
                const SizedBox(height: 16),
                _SecondaryButton(label: 'View sprint', onPressed: onViewSprint),
              ],
            )
          : Row(
              children: [
                const Expanded(flex: 4, child: _SprintInfo()),
                const Expanded(flex: 5, child: _SprintMetrics()),
                _SecondaryButton(label: 'View sprint', onPressed: onViewSprint),
              ],
            ),
    );
  }
}

class _SprintInfo extends StatelessWidget {
  const _SprintInfo();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'CURRENT SPRINT',
          style: TextStyle(
            color: Color(0xFFA78BFA),
            fontSize: 7,
            letterSpacing: 1,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Sprint 24 — Core Experience',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 5),
        const Text(
          'May 13 – May 27 · 6 days remaining',
          style: TextStyle(color: _muted, fontSize: 8),
        ),
        const SizedBox(height: 9),
        const Row(
          children: [
            _Avatar(name: 'SK', size: 25),
            _Avatar(name: 'DM', size: 25, color: _cyan),
            _Avatar(name: 'MR', size: 25, color: _pink),
            _Avatar(name: 'AT', size: 25, color: _green),
            SizedBox(width: 3),
            _MoreAvatarCount(),
          ],
        ),
      ],
    );
  }
}

class _SprintMetrics extends StatelessWidget {
  const _SprintMetrics();

  @override
  Widget build(BuildContext context) {
    const metrics = [
      ('68%', 'Progress'),
      ('41/60', 'Story points'),
      ('18', 'Tasks left'),
    ];
    return Row(
      children: [
        for (final metric in metrics)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    metric.$1,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    metric.$2,
                    style: const TextStyle(color: _muted, fontSize: 8),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _PanelHeading extends StatelessWidget {
  const _PanelHeading({
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                subtitle,
                style: const TextStyle(color: _muted, fontSize: 9),
              ),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class _PeriodSelector extends StatelessWidget {
  const _PeriodSelector();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: _surface,
        border: Border.all(color: _cardBorder),
        borderRadius: BorderRadius.circular(7),
      ),
      child: const Row(
        children: [
          Text('Last 30 days', style: TextStyle(fontSize: 9)),
          SizedBox(width: 4),
          Icon(Icons.keyboard_arrow_down, size: 13, color: _muted),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        border: Border.all(color: color.withValues(alpha: 0.14)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 4,
            height: 4,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 7,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _HealthLegend extends StatelessWidget {
  const _HealthLegend({
    required this.color,
    required this.label,
    required this.count,
  });

  final Color color;
  final String label;
  final String count;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 5,
          height: 5,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(color: _muted, fontSize: 8)),
        const SizedBox(width: 3),
        Text(count, style: const TextStyle(color: _foreground, fontSize: 8)),
      ],
    );
  }
}

class _ProjectFolderIcon extends StatelessWidget {
  const _ProjectFolderIcon({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Icon(Icons.folder_outlined, color: color, size: 18),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(5),
      child: LinearProgressIndicator(
        value: value,
        minHeight: 4,
        backgroundColor: const Color(0xFF262B43),
        valueColor: const AlwaysStoppedAnimation(_purple),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, this.size = 31, this.color = _purple});

  final String name;
  final double size;
  final Color color;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.take(2).map((part) => part.characters.first).join();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color, Color.lerp(color, _indigo, 0.6)!],
        ),
        shape: BoxShape.circle,
        border: Border.all(color: _card, width: 2),
      ),
      child: Text(
        initials.toUpperCase(),
        style: TextStyle(
          color: Colors.white,
          fontSize: size < 28 ? 7 : 8,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _MoreAvatarCount extends StatelessWidget {
  const _MoreAvatarCount();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 25,
      height: 25,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFF262B43),
        shape: BoxShape.circle,
        border: Border.all(color: _card, width: 2),
      ),
      child: const Text(
        '+4',
        style: TextStyle(fontSize: 7, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _ProjectFlowLogo extends StatelessWidget {
  const _ProjectFlowLogo({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 29,
          height: 29,
          child: Stack(
            children: [
              _LogoDiamond(left: 8, top: 1, color: const Color(0xFFA78BFA)),
              _LogoDiamond(left: 2, top: 12, color: _indigo),
              _LogoDiamond(left: 14, top: 12, color: _cyan),
            ],
          ),
        ),
        if (!compact) ...[
          const SizedBox(width: 9),
          const Flexible(
            child: Text.rich(
              TextSpan(
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                children: [
                  TextSpan(text: 'ProjectFlow'),
                  TextSpan(
                    text: ' AI',
                    style: TextStyle(color: Color(0xFFA78BFA)),
                  ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ],
    );
  }
}

class _LogoDiamond extends StatelessWidget {
  const _LogoDiamond({
    required this.left,
    required this.top,
    required this.color,
  });

  final double left;
  final double top;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: left,
      top: top,
      child: Transform.rotate(
        angle: 0.785,
        child: Container(
          width: 13,
          height: 13,
          decoration: BoxDecoration(
            border: Border.all(color: color, width: 2),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.label,
    required this.icon,
    required this.compact,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final bool compact;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [_purple, _indigo]),
        borderRadius: BorderRadius.circular(9),
        boxShadow: [
          BoxShadow(
            color: _indigo.withValues(alpha: 0.2),
            blurRadius: 22,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 16),
        label: Text(label),
        style: ElevatedButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 15),
          minimumSize: const Size(0, 38),
          textStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        ),
      ),
    );
  }
}

class _SecondaryButton extends StatelessWidget {
  const _SecondaryButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: _foreground,
        backgroundColor: Colors.white.withValues(alpha: 0.035),
        side: const BorderSide(color: _cardBorder),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        minimumSize: const Size(0, 36),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        textStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
      ),
      child: Text(label),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.gradient,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: _card,
        gradient: gradient,
        border: Border.all(color: _cardBorder),
        borderRadius: BorderRadius.circular(13),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 30,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _MobileNavigation extends StatelessWidget {
  const _MobileNavigation({
    required this.screen,
    required this.onDestinationSelected,
  });

  final String screen;
  final ValueChanged<String> onDestinationSelected;

  static const items = <_NavigationItem>[
    _NavigationItem('Overview', Icons.grid_view_rounded),
    _NavigationItem('My Projects', Icons.folder_open_outlined),
    _NavigationItem('Tasks', Icons.check_circle_outline_rounded),
    _NavigationItem('AI Project Assistant', Icons.auto_awesome_outlined),
    _NavigationItem('Settings', Icons.settings_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      decoration: BoxDecoration(
        color: _sidebarBackground.withValues(alpha: 0.97),
        border: const Border(top: BorderSide(color: _cardBorder)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          for (final item in items)
            Expanded(
              child: InkWell(
                onTap: () => onDestinationSelected(item.title),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      item.icon,
                      size: 18,
                      color: item.title == _navigationForScreen(screen)
                          ? const Color(0xFFA78BFA)
                          : const Color(0xFF64748B),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.title == 'AI Project Assistant'
                          ? 'AI'
                          : item.title.replaceFirst('My ', ''),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 7,
                        color: item.title == _navigationForScreen(screen)
                            ? const Color(0xFFA78BFA)
                            : const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ChartLabel extends StatelessWidget {
  const _ChartLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(color: Color(0xFF536077), fontSize: 7),
    );
  }
}

class _NavigationItem {
  const _NavigationItem(this.title, this.icon);

  final String title;
  final IconData icon;
}

class _StatData {
  const _StatData({
    required this.label,
    required this.value,
    required this.delta,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final String delta;
  final IconData icon;
  final Color color;
}

class _ProjectData {
  const _ProjectData({
    required this.name,
    required this.category,
    required this.progress,
    required this.dueDate,
    required this.initials,
    required this.color,
  });

  final String name;
  final String category;
  final int progress;
  final String dueDate;
  final String initials;
  final Color color;
}

class _ActivityData {
  const _ActivityData({
    required this.initials,
    required this.title,
    required this.time,
    required this.color,
  });

  final String initials;
  final String title;
  final String time;
  final Color color;
}
