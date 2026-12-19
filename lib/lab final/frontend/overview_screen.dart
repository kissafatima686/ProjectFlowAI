part of 'app_shell.dart';

class _Dashboard extends StatelessWidget {
  const _Dashboard({
    required this.isMobile,
    required this.onDestinationSelected,
    required this.signedIn,
    required this.overview,
    required this.isLoading,
    required this.errorMessage,
    required this.onRetry,
    required this.onSignInRequired,
  });

  final bool isMobile;
  final ValueChanged<String> onDestinationSelected;
  final bool signedIn;
  final DashboardOverview? overview;
  final bool isLoading;
  final String? errorMessage;
  final Future<void> Function() onRetry;
  final VoidCallback onSignInRequired;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PageHeader(
          title: 'Project overview',
          subtitle: 'A live summary of your projects and their progress.',
          action: 'Create project',
          isMobile: isMobile,
          onAction: () => onDestinationSelected('AI Project Planner'),
        ),
        const SizedBox(height: 24),
        if (!signedIn)
          _OverviewMessage(
            message: 'Sign in with a verified account to load your project overview.',
            action: 'Sign in',
            onPressed: onSignInRequired,
          )
        else if (isLoading)
          const _OverviewMessage(
            message: 'Loading your project overview...',
            isLoading: true,
          )
        else if (errorMessage != null)
          _OverviewMessage(
            message: errorMessage!,
            action: 'Retry',
            onPressed: onRetry,
            isError: true,
          )
        else if (overview != null) ...[
          _StatsGrid(isMobile: isMobile, overview: overview!),
          const SizedBox(height: 14),
          _DashboardCards(
            overview: overview!,
            onDestinationSelected: onDestinationSelected,
          ),
        ],
      ],
    );
  }
}

class _OverviewMessage extends StatelessWidget {
  const _OverviewMessage({
    required this.message,
    this.action,
    this.onPressed,
    this.isLoading = false,
    this.isError = false,
  });

  final String message;
  final String? action;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          if (isLoading)
            const CircularProgressIndicator()
          else
            Icon(
              isError ? Icons.error_outline : Icons.dashboard_outlined,
              color: isError ? _red : _muted,
            ),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isError ? const Color(0xFFFCA5A5) : _muted,
              fontSize: 10,
            ),
          ),
          if (action != null && onPressed != null) ...[
            const SizedBox(height: 12),
            _SecondaryButton(label: action!, onPressed: onPressed!),
          ],
        ],
      ),
    );
  }
}

class _DashboardCards extends StatelessWidget {
  const _DashboardCards({
    required this.overview,
    required this.onDestinationSelected,
  });

  final DashboardOverview overview;
  final ValueChanged<String> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PanelHeading(
            title: 'Recent projects',
            subtitle: 'Latest project activity across your workspaces',
            trailing: _SecondaryButton(
              label: 'View all',
              onPressed: () => onDestinationSelected('My Projects'),
            ),
          ),
          const SizedBox(height: 10),
          if (overview.recentProjects.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 22),
              child: Text(
                'No projects yet. Create a project to see it here.',
                textAlign: TextAlign.center,
                style: TextStyle(color: _muted, fontSize: 9),
              ),
            )
          else
            for (var index = 0; index < overview.recentProjects.length; index++)
              _DashboardProjectRow(
                project: overview.recentProjects[index],
                showDivider: index < overview.recentProjects.length - 1,
                onTap: () => onDestinationSelected('My Projects'),
              ),
        ],
      ),
    );
  }
}

class _DashboardProjectRow extends StatelessWidget {
  const _DashboardProjectRow({
    required this.project,
    required this.showDivider,
    required this.onTap,
  });

  final DashboardProject project;
  final bool showDivider;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final statusColor = switch (project.status) {
      'complete' => _green,
      'generating' => _cyan,
      _ => _amber,
    };
    final progress = (project.completedPhases / 4).clamp(0.0, 1.0);
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: showDivider
              ? const Border(bottom: BorderSide(color: Color(0x1494A3B8)))
              : null,
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: _purple.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(9),
              ),
              child: const Icon(
                Icons.folder_outlined,
                color: Color(0xFFC4B5FD),
                size: 17,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 4,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    project.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    project.archived
                        ? 'Archived'
                        : 'Updated ${project.updatedAt.toLocal().toString().split(' ').first}',
                    style: const TextStyle(color: _muted, fontSize: 7),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 3,
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 4,
                backgroundColor: Colors.white.withValues(alpha: 0.07),
                color: statusColor,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 82,
              child: Text(
                project.archived
                    ? 'Archived'
                    : project.status[0].toUpperCase() +
                          project.status.substring(1),
                textAlign: TextAlign.end,
                style: TextStyle(
                  color: statusColor,
                  fontSize: 8,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
