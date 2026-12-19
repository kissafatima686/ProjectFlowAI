part of 'projectflow_auth.dart';

class _OnboardingPage extends StatelessWidget {
  const _OnboardingPage({
    required this.step,
    required this.selectedRole,
    required this.teamSize,
    required this.workspaceNameController,
    required this.organizationNameController,
    required this.workspaceFormKey,
    required this.isSaving,
    required this.onRoleSelected,
    required this.onTeamSizeChanged,
    required this.onBack,
    required this.onContinue,
  });

  final int step;
  final String selectedRole;
  final String teamSize;
  final TextEditingController workspaceNameController;
  final TextEditingController organizationNameController;
  final GlobalKey<FormState> workspaceFormKey;
  final bool isSaving;
  final ValueChanged<String> onRoleSelected;
  final ValueChanged<String?> onTeamSizeChanged;
  final VoidCallback onBack;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _authBg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
              child: Row(
                children: [
                  const _BrandLogo(),
                  const Spacer(),
                  Text(
                    'STEP $step OF 4',
                    style: const TextStyle(
                      color: _authMuted,
                      fontSize: 8,
                      letterSpacing: 1,
                    ),
                  ),
                ],
              ),
            ),
            LinearProgressIndicator(
              value: step / 4,
              minHeight: 2,
              backgroundColor: const Color(0xFF191D31),
              valueColor: const AlwaysStoppedAnimation(_authPurple),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: _OnboardingCard(
                      step: step,
                      selectedRole: selectedRole,
                      teamSize: teamSize,
                      workspaceNameController: workspaceNameController,
                      organizationNameController: organizationNameController,
                      workspaceFormKey: workspaceFormKey,
                      isSaving: isSaving,
                      onRoleSelected: onRoleSelected,
                      onTeamSizeChanged: onTeamSizeChanged,
                      onBack: onBack,
                      onContinue: onContinue,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingCard extends StatelessWidget {
  const _OnboardingCard({
    required this.step,
    required this.selectedRole,
    required this.teamSize,
    required this.workspaceNameController,
    required this.organizationNameController,
    required this.workspaceFormKey,
    required this.isSaving,
    required this.onRoleSelected,
    required this.onTeamSizeChanged,
    required this.onBack,
    required this.onContinue,
  });

  final int step;
  final String selectedRole;
  final String teamSize;
  final TextEditingController workspaceNameController;
  final TextEditingController organizationNameController;
  final GlobalKey<FormState> workspaceFormKey;
  final bool isSaving;
  final ValueChanged<String> onRoleSelected;
  final ValueChanged<String?> onTeamSizeChanged;
  final VoidCallback onBack;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(30),
      decoration: BoxDecoration(
        color: _authSurface.withValues(alpha: 0.78),
        border: Border.all(color: _authBorder),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (step == 1)
            const _WelcomeStep()
          else if (step == 2)
            _WorkspaceStep(
              formKey: workspaceFormKey,
              workspaceNameController: workspaceNameController,
              organizationNameController: organizationNameController,
              teamSize: teamSize,
              onTeamSizeChanged: onTeamSizeChanged,
            )
          else if (step == 3)
            _RoleStep(
              selectedRole: selectedRole,
              onRoleSelected: onRoleSelected,
            )
          else
            const _InviteStep(),
          const SizedBox(height: 25),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (step > 1)
                TextButton(
                  onPressed: onBack,
                  child: const Text(
                    'Back',
                    style: TextStyle(color: _authMuted),
                  ),
                )
              else
                const SizedBox(width: 70),
              _AuthButton(
                label: isSaving
                    ? 'Saving workspace...'
                    : step == 4
                    ? 'Enter workspace'
                    : 'Continue',
                icon: Icons.arrow_forward,
                onPressed: isSaving ? null : onContinue,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WelcomeStep extends StatelessWidget {
  const _WelcomeStep();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Center(child: _AiOrb(size: 90)),
        const SizedBox(height: 22),
        const _AuthBadge('MEET YOUR AI PROJECT PARTNER'),
        const SizedBox(height: 16),
        const Text(
          'Welcome to the future of project management.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 25,
            height: 1.2,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'ProjectFlow AI helps your team turn ambitious ideas into clear plans, spot risks early, and deliver with confidence.',
          textAlign: TextAlign.center,
          style: TextStyle(color: _authMuted, fontSize: 10, height: 1.6),
        ),
        const SizedBox(height: 24),
        const Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _FeaturePill(Icons.auto_awesome, 'AI-generated project plans'),
            _FeaturePill(Icons.shield_outlined, 'Proactive risk detection'),
            _FeaturePill(Icons.bar_chart, 'Intelligent recommendations'),
          ],
        ),
      ],
    );
  }
}

class _WorkspaceStep extends StatelessWidget {
  const _WorkspaceStep({
    required this.formKey,
    required this.workspaceNameController,
    required this.organizationNameController,
    required this.teamSize,
    required this.onTeamSizeChanged,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController workspaceNameController;
  final TextEditingController organizationNameController;
  final String teamSize;
  final ValueChanged<String?> onTeamSizeChanged;

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Create your workspace',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 23, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          const Text(
            'Set up a home for your team and projects.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _authMuted, fontSize: 10),
          ),
          const SizedBox(height: 20),
          const Center(child: _WorkspaceAvatar()),
          _AuthField(
            label: 'WORKSPACE NAME',
            hint: 'PixelForge Labs',
            controller: workspaceNameController,
            validator: _requiredWorkspaceField,
          ),
          _AuthField(
            label: 'ORGANIZATION NAME',
            hint: 'PixelForge Technologies',
            controller: organizationNameController,
            validator: _requiredWorkspaceField,
          ),
          _AuthDropdown(
            label: 'TEAM SIZE',
            value: teamSize,
            values: ['6–10 people', '11–25 people'],
            onChanged: onTeamSizeChanged,
          ),
        ],
      ),
    );
  }

  String? _requiredWorkspaceField(String? value) {
    if (value == null || value.trim().isEmpty) return 'This field is required.';
    if (value.trim().length > 120) return 'Use 120 characters or fewer.';
    return null;
  }
}

class _RoleStep extends StatelessWidget {
  const _RoleStep({required this.selectedRole, required this.onRoleSelected});

  final String selectedRole;
  final ValueChanged<String> onRoleSelected;

  static const roles = [
    ('Project Manager', Icons.sync),
    ('Software Developer', Icons.description_outlined),
    ('Team Lead', Icons.people_outline),
    ('Product Owner', Icons.auto_awesome),
    ('Other', Icons.more_horiz),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Text(
          'What best describes your role?',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 23, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        const Text(
          'We’ll tailor your ProjectFlow experience around how you work.',
          textAlign: TextAlign.center,
          style: TextStyle(color: _authMuted, fontSize: 10),
        ),
        const SizedBox(height: 22),
        for (final role in roles)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              onTap: () => onRoleSelected(role.$1),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: selectedRole == role.$1
                      ? _authPurple.withValues(alpha: 0.08)
                      : Colors.transparent,
                  border: Border.all(
                    color: selectedRole == role.$1 ? _authPurple : _authBorder,
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Icon(role.$2, color: const Color(0xFFA78BFA), size: 18),
                    const SizedBox(width: 10),
                    Text(
                      role.$1,
                      style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    if (selectedRole == role.$1)
                      const Icon(
                        Icons.check_circle,
                        color: _authPurple,
                        size: 16,
                      ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _InviteStep extends StatelessWidget {
  const _InviteStep();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        Icon(Icons.group_add_outlined, color: Color(0xFFA78BFA), size: 38),
        SizedBox(height: 18),
        Text(
          'Invite your team later',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 23, fontWeight: FontWeight.w700),
        ),
        SizedBox(height: 8),
        Text(
          'Team invitations are not enabled yet. You can finish setting up your workspace now.',
          textAlign: TextAlign.center,
          style: TextStyle(color: _authMuted, fontSize: 10, height: 1.6),
        ),
      ],
    );
  }
}

class _AuthField extends StatelessWidget {
  const _AuthField({
    required this.label,
    required this.hint,
    this.controller,
    this.obscure = false,
    this.keyboardType,
    this.validator,
  });

  final String label;
  final String hint;
  final TextEditingController? controller;
  final bool obscure;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: _authMuted,
              fontSize: 8,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: controller,
            obscureText: obscure,
            keyboardType: keyboardType,
            validator: validator,
            style: const TextStyle(fontSize: 10),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 9),
              filled: true,
              fillColor: _authSurface,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 11,
                vertical: 11,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: _authBorder),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: _authBorder),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AuthDropdown extends StatelessWidget {
  const _AuthDropdown({
    required this.label,
    required this.value,
    required this.values,
    required this.onChanged,
  });

  final String label;
  final String value;
  final List<String> values;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: _authMuted,
              fontSize: 8,
              fontWeight: FontWeight.w600,
            ),
          ),
          DropdownButtonFormField<String>(
            initialValue: value,
            dropdownColor: _authCard,
            style: const TextStyle(fontSize: 9, color: _authText),
            items: [
              for (final item in values)
                DropdownMenuItem(value: item, child: Text(item)),
            ],
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _RememberMe extends StatefulWidget {
  const _RememberMe();

  @override
  State<_RememberMe> createState() => _RememberMeState();
}

class _RememberMeState extends State<_RememberMe> {
  bool _remember = false;

  @override
  Widget build(BuildContext context) {
    return CheckboxListTile(
      value: _remember,
      onChanged: (value) => setState(() => _remember = value ?? false),
      dense: true,
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      title: const Text('Remember me', style: TextStyle(fontSize: 8)),
      activeColor: _authPurple,
    );
  }
}

class _WorkspaceAvatar extends StatelessWidget {
  const _WorkspaceAvatar();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 64,
      height: 64,
      margin: const EdgeInsets.symmetric(vertical: 18),
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [_authPurple, _authIndigo]),
        borderRadius: BorderRadius.all(Radius.circular(16)),
      ),
      child: const Text(
        'PF',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _FeaturePill extends StatelessWidget {
  const _FeaturePill(this.icon, this.label);

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 145,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: _authSurface.withValues(alpha: 0.7),
        border: Border.all(color: _authBorder),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Column(
        children: [
          Icon(icon, size: 18, color: const Color(0xFFA78BFA)),
          const SizedBox(height: 7),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 8),
          ),
        ],
      ),
    );
  }
}

class _BrandLogo extends StatelessWidget {
  const _BrandLogo();

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _LogoMark(),
        SizedBox(width: 9),
        Text(
          'ProjectFlow',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        SizedBox(width: 3),
        Text(
          'AI',
          style: TextStyle(
            color: Color(0xFFA78BFA),
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _LogoMark extends StatelessWidget {
  const _LogoMark();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 29,
      height: 29,
      child: Stack(
        children: const [
          _LogoDiamond(left: 8, top: 1, color: Color(0xFFA78BFA)),
          _LogoDiamond(left: 2, top: 12, color: _authIndigo),
          _LogoDiamond(left: 14, top: 12, color: _authCyan),
        ],
      ),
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

class _AuthButton extends StatelessWidget {
  const _AuthButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.secondary = false,
    this.large = false,
    this.full = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool secondary;
  final bool large;
  final bool full;

  @override
  Widget build(BuildContext context) {
    final child = Row(
      mainAxisSize: full ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(label),
        if (icon != null) ...[const SizedBox(width: 7), Icon(icon, size: 14)],
      ],
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(9),
    );
    if (secondary) {
      return OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: _authText,
          side: const BorderSide(color: _authBorder),
          minimumSize: Size(full ? double.infinity : 0, large ? 45 : 38),
          padding: EdgeInsets.symmetric(horizontal: large ? 18 : 13),
          shape: shape,
          textStyle: TextStyle(
            fontSize: large ? 10 : 9,
            fontWeight: FontWeight.w600,
          ),
        ),
        child: child,
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [_authPurple, _authIndigo]),
        borderRadius: BorderRadius.circular(9),
      ),
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          minimumSize: Size(full ? double.infinity : 0, large ? 45 : 38),
          padding: EdgeInsets.symmetric(horizontal: large ? 18 : 13),
          shape: shape,
          textStyle: TextStyle(
            fontSize: large ? 10 : 9,
            fontWeight: FontWeight.w600,
          ),
        ),
        child: child,
      ),
    );
  }
}

class _AuthBadge extends StatelessWidget {
  const _AuthBadge(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: _authPurple.withValues(alpha: 0.1),
        border: Border.all(color: _authPurple.withValues(alpha: 0.18)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Color(0xFFC4B5FD),
          fontSize: 7,
          letterSpacing: 0.4,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _TinyAvatar extends StatelessWidget {
  const _TinyAvatar(this.initials, {this.color = _authPurple});

  final String initials;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 27,
      height: 27,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: _authCard, width: 2),
      ),
      child: Text(
        initials,
        style: const TextStyle(fontSize: 7, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _FloatCard extends StatelessWidget {
  const _FloatCard({
    required this.icon,
    required this.title,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String title;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: _authCard.withValues(alpha: 0.9),
        border: Border.all(color: _authBorder),
        borderRadius: BorderRadius.circular(10),
        boxShadow: const [BoxShadow(color: Color(0x44000000), blurRadius: 25)],
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(color: _authMuted, fontSize: 6),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 8,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FakeMetric extends StatelessWidget {
  const _FakeMetric();

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          color: const Color(0xFF272C48),
          border: Border.all(color: _authBorder),
          borderRadius: BorderRadius.circular(7),
        ),
      ),
    );
  }
}

class _MiniDashboardChart extends StatelessWidget {
  const _MiniDashboardChart();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x448B5CF6), Color(0x00171930)],
        ),
        border: Border(bottom: BorderSide(color: _authPurple)),
      ),
      child: const SizedBox.expand(),
    );
  }
}

class _AiOrb extends StatelessWidget {
  const _AiOrb({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const RadialGradient(
          colors: [
            Color(0xFFE0C6FF),
            Color(0xFF9F7AEA),
            _authIndigo,
            Color(0xFF142050),
          ],
        ),
        boxShadow: [
          BoxShadow(color: _authPurple.withValues(alpha: 0.4), blurRadius: 26),
        ],
      ),
      child: Center(
        child: Container(
          width: size * 0.55,
          height: size * 0.55,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withValues(alpha: 0.45)),
          ),
        ),
      ),
    );
  }
}

class _AmbientGlow extends StatelessWidget {
  const _AmbientGlow({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
      ),
    );
  }
}
