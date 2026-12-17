part of 'app_shell.dart';

class _Dashboard extends StatelessWidget {
  const _Dashboard({
    required this.isMobile,
    required this.onDestinationSelected,
  });

  final bool isMobile;
  final ValueChanged<String> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PageHeader(
          title: 'Good morning, Alex',
          subtitle: 'Here’s what’s happening across your projects today.',
          action: 'Create project',
          isMobile: isMobile,
          onAction: () => onDestinationSelected('AI Project Planner'),
        ),
        const SizedBox(height: 24),
        _StatsGrid(isMobile: isMobile),
        const SizedBox(height: 14),
        _DashboardCards(
          isMobile: isMobile,
          onDestinationSelected: onDestinationSelected,
        ),
      ],
    );
  }
}
