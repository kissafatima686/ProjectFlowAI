part of '../projectflow_screens.dart';

class _SettingsScreen extends StatefulWidget {
  const _SettingsScreen({
    required this.signedIn,
    required this.onLoadSettings,
    required this.onSaveSettings,
    required this.onSignInRequired,
  });

  final bool signedIn;
  final Future<UserSettings> Function() onLoadSettings;
  final Future<UserSettings> Function(UserSettings) onSaveSettings;
  final VoidCallback onSignInRequired;

  @override
  State<_SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<_SettingsScreen> {
  static const _roles = [
    'Project Manager',
    'Software Developer',
    'Team Lead',
    'Product Owner',
    'Other',
  ];
  static const _approaches = ['Agile / Scrum', 'Kanban'];

  final _fullNameController = TextEditingController();
  final _workspaceController = TextEditingController();
  final _orgController = TextEditingController();

  UserSettings? _settings;
  String _role = 'Project Manager';
  String _approach = 'Agile / Scrum';
  bool _emailNotifications = true;
  bool _riskAlerts = true;
  bool _sprintReminders = true;
  bool _aiAutoSuggestions = true;

  bool _loading = false;
  bool _saving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    if (widget.signedIn) _load();
  }

  @override
  void didUpdateWidget(covariant _SettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.signedIn && !oldWidget.signedIn) _load();
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _workspaceController.dispose();
    _orgController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });
    try {
      final settings = await widget.onLoadSettings();
      if (!mounted) return;
      setState(() {
        _settings = settings;
        _fullNameController.text = settings.fullName;
        _workspaceController.text = settings.workspaceName;
        _orgController.text = settings.organizationName;
        _role = _roles.contains(settings.role)
            ? settings.role
            : 'Project Manager';
        _approach = _approaches.contains(settings.defaultDeliveryApproach)
            ? settings.defaultDeliveryApproach
            : 'Agile / Scrum';
        _emailNotifications = settings.emailNotifications;
        _riskAlerts = settings.riskAlerts;
        _sprintReminders = settings.sprintReminders;
        _aiAutoSuggestions = settings.aiAutoSuggestions;
      });
    } on SettingsApiException catch (error) {
      if (error.requiresSignIn) {
        widget.onSignInRequired();
        return;
      }
      setState(() => _errorMessage = error.message);
    } on ProjectStoreApiException catch (error) {
      if (error.requiresSignIn) {
        widget.onSignInRequired();
        return;
      }
      setState(() => _errorMessage = error.message);
    } on Exception catch (error) {
      setState(() => _errorMessage = 'Could not load settings: $error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if (_fullNameController.text.trim().isEmpty ||
        _workspaceController.text.trim().isEmpty) {
      setState(
        () => _errorMessage = 'Full name and workspace name are required.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _errorMessage = null;
    });
    try {
      final updated = await widget.onSaveSettings(
        UserSettings(
          email: _settings?.email ?? '',
          fullName: _fullNameController.text.trim(),
          workspaceName: _workspaceController.text.trim(),
          organizationName: _orgController.text.trim(),
          role: _role,
          emailNotifications: _emailNotifications,
          riskAlerts: _riskAlerts,
          sprintReminders: _sprintReminders,
          aiAutoSuggestions: _aiAutoSuggestions,
          defaultDeliveryApproach: _approach,
        ),
      );
      if (!mounted) return;
      setState(() => _settings = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Settings saved.')),
      );
    } on SettingsApiException catch (error) {
      if (error.requiresSignIn) {
        widget.onSignInRequired();
        return;
      }
      setState(() => _errorMessage = error.message);
    } on ProjectStoreApiException catch (error) {
      if (error.requiresSignIn) {
        widget.onSignInRequired();
        return;
      }
      setState(() => _errorMessage = error.message);
    } on Exception catch (error) {
      setState(() => _errorMessage = 'Could not save settings: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.signedIn) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _PageHeader(
            title: 'Settings',
            subtitle: 'Configure your profile, workspace, and AI preferences.',
          ),
          const SizedBox(height: 20),
          _FlowCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Sign in to manage workspace settings',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 16),
                _GradientButton(
                  label: 'Sign in',
                  icon: Icons.login,
                  onPressed: widget.onSignInRequired,
                ),
              ],
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PageHeader(
          title: 'Settings',
          subtitle: 'Configure your profile, workspace, and AI preferences.',
          action: _saving ? 'Saving...' : 'Save changes',
          onAction: _loading || _saving ? null : _save,
        ),
        if (_errorMessage != null) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _red.withValues(alpha: 0.14),
              border: Border.all(color: _red.withValues(alpha: 0.4)),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              _errorMessage!,
              style: const TextStyle(color: _text, fontSize: 10),
            ),
          ),
        ],
        const SizedBox(height: 18),
        if (_loading)
          const _FlowCard(
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 850;
              final profileCard = _FlowCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _CardHeading(
                      title: 'Profile & workspace',
                      subtitle: 'Synced with your ProjectFlow account.',
                    ),
                    const SizedBox(height: 14),
                    if ((_settings?.email ?? '').isNotEmpty) ...[
                      Text(
                        'Signed in as ${_settings!.email}',
                        style: const TextStyle(color: _muted, fontSize: 9),
                      ),
                      const SizedBox(height: 10),
                    ],
                    TextField(
                      controller: _fullNameController,
                      style: const TextStyle(fontSize: 11, color: _text),
                      decoration: const InputDecoration(labelText: 'Full name'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _workspaceController,
                      style: const TextStyle(fontSize: 11, color: _text),
                      decoration: const InputDecoration(
                        labelText: 'Workspace name',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _orgController,
                      style: const TextStyle(fontSize: 11, color: _text),
                      decoration: const InputDecoration(
                        labelText: 'Organization name',
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _role,
                      dropdownColor: _card,
                      style: const TextStyle(fontSize: 11, color: _text),
                      decoration: const InputDecoration(labelText: 'Role'),
                      items: [
                        for (final r in _roles)
                          DropdownMenuItem(value: r, child: Text(r)),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _role = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _approach,
                      dropdownColor: _card,
                      style: const TextStyle(fontSize: 11, color: _text),
                      decoration: const InputDecoration(
                        labelText: 'Default delivery approach',
                      ),
                      items: [
                        for (final a in _approaches)
                          DropdownMenuItem(value: a, child: Text(a)),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _approach = v);
                      },
                    ),
                  ],
                ),
              );

              final prefsCard = _FlowCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _CardHeading(
                      title: 'Notifications & AI preferences',
                      subtitle: 'Control workspace alerts and AI automation.',
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: _purple,
                      title: const Text(
                        'Email notifications',
                        style: TextStyle(fontSize: 10),
                      ),
                      subtitle: const Text(
                        'Receive summary updates for workspace activity.',
                        style: TextStyle(color: _muted, fontSize: 8),
                      ),
                      value: _emailNotifications,
                      onChanged: (v) =>
                          setState(() => _emailNotifications = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: _purple,
                      title: const Text(
                        'Critical risk alerts',
                        style: TextStyle(fontSize: 10),
                      ),
                      subtitle: const Text(
                        'Highlight critical and high-impact risks.',
                        style: TextStyle(color: _muted, fontSize: 8),
                      ),
                      value: _riskAlerts,
                      onChanged: (v) => setState(() => _riskAlerts = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: _purple,
                      title: const Text(
                        'Sprint reminders',
                        style: TextStyle(fontSize: 10),
                      ),
                      subtitle: const Text(
                        'Get notified about active sprint deadlines.',
                        style: TextStyle(color: _muted, fontSize: 8),
                      ),
                      value: _sprintReminders,
                      onChanged: (v) => setState(() => _sprintReminders = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: _purple,
                      title: const Text(
                        'AI auto suggestions',
                        style: TextStyle(fontSize: 10),
                      ),
                      subtitle: const Text(
                        'Enable proactive AI recommendations across screens.',
                        style: TextStyle(color: _muted, fontSize: 8),
                      ),
                      value: _aiAutoSuggestions,
                      onChanged: (v) => setState(() => _aiAutoSuggestions = v),
                    ),
                    const SizedBox(height: 12),
                    _GradientButton(
                      label: _saving ? 'Saving...' : 'Save preferences',
                      icon: Icons.check,
                      onPressed: _saving ? null : _save,
                    ),
                  ],
                ),
              );

              return Flex(
                direction: wide ? Axis.horizontal : Axis.vertical,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (wide)
                    Expanded(flex: 6, child: profileCard)
                  else
                    profileCard,
                  SizedBox(width: wide ? 14 : 0, height: wide ? 0 : 14),
                  if (wide)
                    Expanded(flex: 5, child: prefsCard)
                  else
                    prefsCard,
                ],
              );
            },
          ),
      ],
    );
  }
}

class _NotificationsScreen extends StatefulWidget {
  const _NotificationsScreen({
    required this.signedIn,
    required this.onLoadNotifications,
    required this.onMarkNotificationRead,
    required this.onMarkAllNotificationsRead,
    required this.onSignInRequired,
  });

  final bool signedIn;
  final Future<List<AppNotification>> Function() onLoadNotifications;
  final Future<void> Function(String) onMarkNotificationRead;
  final Future<void> Function() onMarkAllNotificationsRead;
  final VoidCallback onSignInRequired;

  @override
  State<_NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<_NotificationsScreen> {
  List<AppNotification> _items = [];
  bool _loading = false;
  bool _working = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    if (widget.signedIn) _load();
  }

  @override
  void didUpdateWidget(covariant _NotificationsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.signedIn && !oldWidget.signedIn) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });
    try {
      final items = await widget.onLoadNotifications();
      if (!mounted) return;
      setState(() => _items = items);
    } on SettingsApiException catch (error) {
      if (error.requiresSignIn) {
        widget.onSignInRequired();
        return;
      }
      setState(() => _errorMessage = error.message);
    } on ProjectStoreApiException catch (error) {
      if (error.requiresSignIn) {
        widget.onSignInRequired();
        return;
      }
      setState(() => _errorMessage = error.message);
    } on Exception catch (error) {
      setState(() => _errorMessage = 'Could not load notifications: $error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _markRead(AppNotification item) async {
    if (item.read) return;
    setState(() => _working = true);
    try {
      await widget.onMarkNotificationRead(item.id);
      if (!mounted) return;
      setState(() {
        _items = _items
            .map((n) => n.id == item.id ? n.copyWith(read: true) : n)
            .toList(growable: false);
      });
    } on SettingsApiException catch (error) {
      if (error.requiresSignIn) {
        widget.onSignInRequired();
        return;
      }
      setState(() => _errorMessage = error.message);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _markAllRead() async {
    setState(() => _working = true);
    try {
      await widget.onMarkAllNotificationsRead();
      if (!mounted) return;
      setState(() {
        _items = _items
            .map((n) => n.copyWith(read: true))
            .toList(growable: false);
      });
    } on SettingsApiException catch (error) {
      if (error.requiresSignIn) {
        widget.onSignInRequired();
        return;
      }
      setState(() => _errorMessage = error.message);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.signedIn) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _PageHeader(
            title: 'Notifications',
            subtitle: 'Stay current on the updates that need your attention.',
          ),
          const SizedBox(height: 20),
          _FlowCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Sign in to view workspace notifications',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 16),
                _GradientButton(
                  label: 'Sign in',
                  icon: Icons.login,
                  onPressed: widget.onSignInRequired,
                ),
              ],
            ),
          ),
        ],
      );
    }

    final unreadCount = _items.where((item) => !item.read).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PageHeader(
          title: 'Notifications',
          subtitle: 'Stay current on the updates that need your attention.',
          action: unreadCount > 0 && !_working ? 'Mark all read' : null,
          onAction: unreadCount > 0 && !_working ? _markAllRead : null,
        ),
        if (_errorMessage != null) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _red.withValues(alpha: 0.14),
              border: Border.all(color: _red.withValues(alpha: 0.4)),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              _errorMessage!,
              style: const TextStyle(color: _text, fontSize: 10),
            ),
          ),
        ],
        const SizedBox(height: 18),
        _FlowCard(
          child: _loading
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(),
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _Badge(
                          unreadCount > 0 ? '$unreadCount UNREAD' : 'ALL READ',
                          color: unreadCount > 0 ? _purple : _green,
                        ),
                        const Spacer(),
                        _SecondaryButton(
                          label: 'Refresh',
                          icon: Icons.refresh,
                          onPressed: _load,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    for (final item in _items)
                      InkWell(
                        onTap: () => _markRead(item),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 8,
                          ),
                          decoration: BoxDecoration(
                            color: item.read
                                ? Colors.transparent
                                : _purple.withValues(alpha: 0.08),
                            border: const Border(
                              top: BorderSide(color: _border),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                item.category == 'risk'
                                    ? Icons.shield_outlined
                                    : item.category == 'sprint'
                                    ? Icons.sync
                                    : Icons.notifications_none,
                                size: 18,
                                color: item.severity == 'critical'
                                    ? _red
                                    : item.severity == 'warning'
                                    ? _amber
                                    : _cyan,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.title,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: item.read
                                            ? FontWeight.w500
                                            : FontWeight.w700,
                                      ),
                                    ),
                                    if (item.body.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        item.body,
                                        style: const TextStyle(
                                          color: _muted,
                                          fontSize: 9,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              if (!item.read)
                                const Icon(
                                  Icons.circle,
                                  size: 8,
                                  color: _purple,
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _DetailScreen extends StatelessWidget {
  const _DetailScreen({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final details = switch (title) {
      'Acceptance Criteria' => (
        'Define clear, testable conditions for every story.',
        [
          'Given a team member is viewing a project board',
          'When another teammate updates a task',
          'Then the task card updates within two seconds',
          'And the change author is displayed',
          'And the update persists after reconnecting',
        ],
      ),
      'Task Details' => (
        'Everything the team needs to complete this work.',
        [
          'Implement real-time task synchronization',
          'Add WebSocket event handling for task create, update, and delete actions.',
          'Create optimistic update strategy',
          'Handle connection recovery',
          'Add event conflict tests',
        ],
      ),
      'Report Generation' => (
        'Create polished, shareable reports from live project data.',
        [
          'Project Status Report',
          'Sprint Report',
          'Risk Report',
          'Team Performance Report',
          'Task Completion Report',
        ],
      ),
      _ => (
        'A focused workspace for your project workflow.',
        ['Overview', 'Current status', 'Recent activity'],
      ),
    };
    final rows = details.$2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PageHeader(
          title: title,
          subtitle: details.$1,
          action: title == 'Report Generation' ? 'Generate report' : null,
          onAction: () => _toast(context, 'Report generated.'),
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 850;
            return Flex(
              direction: wide ? Axis.horizontal : Axis.vertical,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (wide)
                  Expanded(
                    flex: 7,
                    child: _FlowCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const _Badge('PROJECTFLOW'),
                          const SizedBox(height: 14),
                          Text(
                            rows.first,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            details.$1,
                            style: const TextStyle(
                              color: _muted,
                              fontSize: 10,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 16),
                          for (var index = 1; index < rows.length; index++)
                            _DetailRow(
                              text: rows[index],
                              subtitle:
                                  'Clear, actionable, and ready for your team.',
                              settings: false,
                            ),
                        ],
                      ),
                    ),
                  )
                else
                  _FlowCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _Badge('PROJECTFLOW'),
                        const SizedBox(height: 14),
                        Text(
                          rows.first,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          details.$1,
                          style: const TextStyle(
                            color: _muted,
                            fontSize: 10,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 16),
                        for (var index = 1; index < rows.length; index++)
                          _DetailRow(
                            text: rows[index],
                            subtitle:
                                'Clear, actionable, and ready for your team.',
                            settings: false,
                          ),
                      ],
                    ),
                  ),
                SizedBox(width: wide ? 14 : 0, height: wide ? 0 : 14),
                if (wide)
                  const Expanded(flex: 3, child: _AiSuggestionCard())
                else
                  const _AiSuggestionCard(),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.text,
    required this.subtitle,
    required this.settings,
  });

  final String text;
  final String subtitle;
  final bool settings;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 13),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: _border)),
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: _purple.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              settings ? Icons.settings_outlined : Icons.check,
              size: 15,
              color: const Color(0xFFA78BFA),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  text,
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(color: _muted, fontSize: 7),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: _muted, size: 16),
        ],
      ),
    );
  }
}

class _AiSuggestionCard extends StatelessWidget {
  const _AiSuggestionCard();

  @override
  Widget build(BuildContext context) {
    return _FlowCard(
      gradient: const RadialGradient(
        center: Alignment.topRight,
        radius: 1.3,
        colors: [Color(0xFF292149), _card],
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _AiOrb(size: 42),
          SizedBox(height: 14),
          _Badge('AI SUGGESTION'),
          SizedBox(height: 12),
          Text(
            'Everything looks ready',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          SizedBox(height: 8),
          Text(
            'ProjectFlow AI has reviewed this area and found no critical blockers.',
            style: TextStyle(color: _muted, fontSize: 9, height: 1.6),
          ),
          SizedBox(height: 16),
          _SecondaryButton(label: 'Apply suggestion', icon: Icons.auto_awesome),
        ],
      ),
    );
  }
}
