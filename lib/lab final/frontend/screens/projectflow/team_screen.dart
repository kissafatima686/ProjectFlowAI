part of '../projectflow_screens.dart';

class _TeamScreen extends StatefulWidget {
  const _TeamScreen({
    required this.isMobile,
    required this.signedIn,
    required this.onLoadTeam,
    required this.onSetActiveWorkspace,
    required this.onCreateInvitation,
    required this.onCancelInvitation,
    required this.onRemoveMember,
    required this.onSignInRequired,
  });

  final bool isMobile;
  final bool signedIn;
  final Future<TeamWorkspace> Function() onLoadTeam;
  final Future<void> Function(String) onSetActiveWorkspace;
  final Future<String> Function(String) onCreateInvitation;
  final Future<void> Function(String) onCancelInvitation;
  final Future<void> Function(String) onRemoveMember;
  final VoidCallback onSignInRequired;

  @override
  State<_TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends State<_TeamScreen> {
  TeamWorkspace? _workspace;
  String _query = '';
  String? _error;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    if (widget.signedIn) _loadTeam();
  }

  @override
  void didUpdateWidget(covariant _TeamScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.signedIn && !oldWidget.signedIn) _loadTeam();
  }

  Future<void> _loadTeam() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final workspace = await widget.onLoadTeam();
      if (mounted) setState(() => _workspace = workspace);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _inviteMember() async {
    final controller = TextEditingController();
    final email = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _card,
        title: const Text('Invite a teammate'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            labelText: 'Email address',
            hintText: 'teammate@example.com',
          ),
          onSubmitted: (value) => Navigator.of(context).pop(value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () =>
                Navigator.of(context).pop(controller.text.trim()),
            child: const Text('Create invite link'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (email == null || email.isEmpty || !mounted) return;

    try {
      final link = await widget.onCreateInvitation(email);
      if (!mounted) return;
      await Clipboard.setData(ClipboardData(text: link));
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: _card,
          title: const Text('Invite link copied'),
          content: SelectableText(
            '$link\n\nThis one-time link expires in 7 days and can only be used '
            'by $email after email verification.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Done'),
            ),
          ],
        ),
      );
      await _loadTeam();
    } on Exception catch (error) {
      if (mounted) _toast(context, error.toString());
    }
  }

  Future<void> _cancelInvitation(TeamInvitation invitation) async {
    try {
      await widget.onCancelInvitation(invitation.id);
      await _loadTeam();
    } on Exception catch (error) {
      if (mounted) _toast(context, error.toString());
    }
  }

  Future<void> _removeMember(TeamMember member) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _card,
        title: const Text('Remove team member?'),
        content: Text(
          '${member.fullName.isEmpty ? member.email : member.fullName} will lose '
          'access to this workspace and its projects.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await widget.onRemoveMember(member.uid);
      await _loadTeam();
    } on Exception catch (error) {
      if (mounted) _toast(context, error.toString());
    }
  }

  Future<void> _selectWorkspace(String? workspaceId) async {
    if (workspaceId == null || workspaceId == _workspace?.id) return;
    try {
      await widget.onSetActiveWorkspace(workspaceId);
      await _loadTeam();
    } on Exception catch (error) {
      if (mounted) _toast(context, error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final workspace = _workspace;
    final query = _query.trim().toLowerCase();
    final members = workspace?.members.where((member) {
      return member.fullName.toLowerCase().contains(query) ||
          member.email.toLowerCase().contains(query);
    }).toList();
    final isOwner = workspace?.role == 'owner';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PageHeader(
          title: 'Team Management',
          subtitle: workspace == null
              ? 'Manage access and roles across your workspace.'
              : '${workspace.name} · ${workspace.members.length} '
                    '${workspace.members.length == 1 ? 'member' : 'members'}',
          action: isOwner ? 'Invite member' : null,
          onAction: isOwner ? _inviteMember : null,
        ),
        const SizedBox(height: 18),
        if (!widget.signedIn)
          _FlowCard(
            child: _TeamMessage(
              icon: Icons.lock_outline,
              message: 'Sign in with a verified Firebase account to view your team.',
              action: 'Sign in',
              onAction: widget.onSignInRequired,
            ),
          )
        else if (_isLoading && workspace == null)
          const _FlowCard(
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            ),
          )
        else if (_error != null && workspace == null)
          _FlowCard(
            child: _TeamMessage(
              icon: Icons.error_outline,
              message: _error!,
              action: 'Retry',
              onAction: _loadTeam,
            ),
          )
        else if (workspace != null) ...[
          _FlowCard(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _SearchBox(
                        hint: 'Search name or email...',
                        onChanged: (value) => setState(() => _query = value),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _Badge(workspace.role, color: _purple),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Refresh team',
                      onPressed: _loadTeam,
                      icon: const Icon(Icons.refresh, color: _muted, size: 18),
                    ),
                  ],
                ),
                if (workspace.workspaces.length > 1) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: SizedBox(
                      width: widget.isMobile ? double.infinity : 320,
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: workspace.id,
                          isExpanded: true,
                          dropdownColor: _card,
                          style: const TextStyle(
                            color: _text,
                            fontSize: 10,
                          ),
                          iconEnabledColor: _muted,
                          items: [
                            for (final choice in workspace.workspaces)
                              DropdownMenuItem(
                                value: choice.id,
                                child: Text(
                                  '${choice.name} · ${choice.role}',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: _selectWorkspace,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                if (_error != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      _error!,
                      style: const TextStyle(color: _red, fontSize: 10),
                    ),
                  ),
                if (members!.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Text(
                      'No team members match this search.',
                      style: TextStyle(color: _muted, fontSize: 11),
                    ),
                  )
                else
                  for (final member in members)
                    _TeamMemberRow(
                      member: member,
                      compact: widget.isMobile,
                      onRemove: isOwner && member.role == 'member'
                          ? () => _removeMember(member)
                          : null,
                    ),
              ],
            ),
          ),
          if (isOwner && workspace.invitations.isNotEmpty) ...[
            const SizedBox(height: 14),
            _FlowCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _CardHeading(
                    title: 'Pending invitations',
                    subtitle: 'One-time links waiting for a verified account.',
                  ),
                  const SizedBox(height: 10),
                  for (final invitation in workspace.invitations)
                    _PendingInvitationRow(
                      invitation: invitation,
                      onCancel: () => _cancelInvitation(invitation),
                    ),
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }
}

class _TeamMessage extends StatelessWidget {
  const _TeamMessage({
    required this.icon,
    required this.message,
    required this.action,
    required this.onAction,
  });

  final IconData icon;
  final String message;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: _muted, size: 19),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            message,
            style: const TextStyle(color: _muted, fontSize: 10),
          ),
        ),
        _SecondaryButton(label: action, onPressed: onAction),
      ],
    );
  }
}

class _TeamMemberRow extends StatelessWidget {
  const _TeamMemberRow({
    required this.member,
    required this.compact,
    this.onRemove,
  });

  final TeamMember member;
  final bool compact;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final displayName = member.fullName.isEmpty ? member.email : member.fullName;
    final avatarColor = member.role == 'owner' ? _purple : _cyan;
    return Container(
      constraints: const BoxConstraints(minHeight: 58),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: _border)),
      ),
      child: Row(
        children: [
          _Avatar(name: displayName, color: avatarColor, size: 36),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
                ),
                Text(
                  member.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _muted, fontSize: 8),
                ),
              ],
            ),
          ),
          if (!compact) const SizedBox(width: 12),
          _Badge(member.role, color: avatarColor),
          if (onRemove != null)
            IconButton(
              tooltip: 'Remove member',
              onPressed: onRemove,
              icon: const Icon(Icons.person_remove_outlined, color: _muted, size: 16),
            ),
        ],
      ),
    );
  }
}

class _PendingInvitationRow extends StatelessWidget {
  const _PendingInvitationRow({
    required this.invitation,
    required this.onCancel,
  });

  final TeamInvitation invitation;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final expiry = DateTime.tryParse(invitation.expiresAt);
    final expiryLabel = expiry == null
        ? 'Expiry unavailable'
        : 'Expires ${expiry.toLocal().toString().split(' ').first}';
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: _border)),
      ),
      child: Row(
        children: [
          const Icon(Icons.mark_email_unread_outlined, color: _amber, size: 17),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(invitation.email, style: const TextStyle(fontSize: 9)),
                Text(
                  expiryLabel,
                  style: const TextStyle(color: _muted, fontSize: 8),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Cancel invitation',
            onPressed: onCancel,
            icon: const Icon(Icons.close, color: _muted, size: 16),
          ),
        ],
      ),
    );
  }
}
