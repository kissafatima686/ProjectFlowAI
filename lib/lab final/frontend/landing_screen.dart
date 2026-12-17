part of 'projectflow_auth.dart';

class _LandingPage extends StatelessWidget {
  const _LandingPage({
    required this.onSignIn,
    required this.onSignUp,
    required this.onExplore,
  });

  final VoidCallback onSignIn;
  final VoidCallback onSignUp;
  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF080A14),
      body: Stack(
        children: [
          const Positioned(
            right: -120,
            top: -150,
            child: _AmbientGlow(color: Color(0x333F3BBF), size: 430),
          ),
          const Positioned(
            left: -180,
            bottom: -180,
            child: _AmbientGlow(color: Color(0x1A22D3EE), size: 380),
          ),
          SafeArea(
            child: Column(
              children: [
                _LandingHeader(onSignIn: onSignIn, onSignUp: onSignUp),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final stacked = constraints.maxWidth < 800;
                      return SingleChildScrollView(
                        padding: EdgeInsets.symmetric(
                          horizontal: stacked ? 20 : 36,
                          vertical: stacked ? 35 : 55,
                        ),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1200),
                            child: Flex(
                              direction: stacked
                                  ? Axis.vertical
                                  : Axis.horizontal,
                              children: [
                                Expanded(
                                  flex: stacked ? 0 : 1,
                                  child: _LandingCopy(
                                    onSignUp: onSignUp,
                                    onExplore: onExplore,
                                  ),
                                ),
                                if (!stacked) const SizedBox(width: 34),
                                if (stacked) const SizedBox(height: 34),
                                Expanded(
                                  flex: stacked ? 0 : 1,
                                  child: const _LandingVisual(),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LandingHeader extends StatelessWidget {
  const _LandingHeader({required this.onSignIn, required this.onSignUp});

  final VoidCallback onSignIn;
  final VoidCallback onSignUp;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: MediaQuery.sizeOf(context).width < 600 ? 16 : 28,
        vertical: 16,
      ),
      child: Row(
        children: [
          const Flexible(
            child: FittedBox(
              alignment: Alignment.centerLeft,
              fit: BoxFit.scaleDown,
              child: _BrandLogo(),
            ),
          ),
          const Spacer(),
          if (MediaQuery.sizeOf(context).width > 650) ...[
            for (final item in [
              'Features',
              'Solutions',
              'Resources',
              'Pricing',
            ])
              TextButton(
                onPressed: () {},
                child: Text(
                  item,
                  style: const TextStyle(color: _authMuted, fontSize: 10),
                ),
              ),
            const Spacer(),
          ],
          if (MediaQuery.sizeOf(context).width > 600)
            TextButton(
              onPressed: onSignIn,
              child: const Text(
                'Sign in',
                style: TextStyle(color: _authText, fontSize: 10),
              ),
            ),
          const SizedBox(width: 6),
          _AuthButton(label: 'Get started', onPressed: onSignUp),
        ],
      ),
    );
  }
}

class _LandingCopy extends StatelessWidget {
  const _LandingCopy({required this.onSignUp, required this.onExplore});

  final VoidCallback onSignUp;
  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _AuthBadge('INTRODUCING PROJECTFLOW AI 2.0'),
        const SizedBox(height: 22),
        Text.rich(
          TextSpan(
            style: TextStyle(
              color: _authText,
              fontSize: MediaQuery.sizeOf(context).width < 600 ? 39 : 54,
              height: 1.05,
              fontWeight: FontWeight.w800,
              letterSpacing: -2,
            ),
            children: const [
              TextSpan(text: 'Your projects.\n'),
              TextSpan(
                text: 'Powered by\nintelligence.',
                style: TextStyle(color: Color(0xFFA78BFA)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const Text(
          'The autonomous project management platform that plans smarter, identifies risk earlier, and helps your team deliver exceptional work.',
          style: TextStyle(color: _authMuted, fontSize: 13, height: 1.65),
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 9,
          runSpacing: 9,
          children: [
            _AuthButton(
              label: 'Start building for free',
              icon: Icons.arrow_forward,
              onPressed: onSignUp,
              large: true,
            ),
            _AuthButton(
              label: 'Explore live demo',
              onPressed: onExplore,
              secondary: true,
              large: true,
            ),
          ],
        ),
        const SizedBox(height: 26),
        const Row(
          children: [
            SizedBox(
              width: 93,
              height: 27,
              child: Stack(
                children: [
                  Positioned(left: 0, child: _TinyAvatar('AK')),
                  Positioned(
                    left: 22,
                    child: _TinyAvatar('MR', color: Color(0xFFEC4899)),
                  ),
                  Positioned(
                    left: 44,
                    child: _TinyAvatar('JD', color: _authCyan),
                  ),
                  Positioned(
                    left: 66,
                    child: _TinyAvatar('SA', color: Color(0xFF10B981)),
                  ),
                ],
              ),
            ),
            SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                TextSpan(
                  style: TextStyle(color: _authMuted, fontSize: 8),
                  children: [
                    TextSpan(
                      text: '4.9/5',
                      style: TextStyle(
                        color: _authText,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    TextSpan(text: ' from 2,000+ product teams'),
                  ],
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _LandingVisual extends StatelessWidget {
  const _LandingVisual();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = constraints.maxWidth < 390
            ? constraints.maxWidth / 390
            : 1.0;
        return SizedBox(
          height: 460 * scale,
          child: FittedBox(
            fit: BoxFit.contain,
            child: SizedBox(
              width: 390,
              height: 460,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Positioned(top: 15, child: _AiOrb(size: 155)),
                  Positioned(
                    right: 0,
                    top: 88,
                    child: _FloatCard(
                      icon: Icons.auto_awesome,
                      title: 'AI PROJECT HEALTH',
                      value: 'On track · 94%',
                      color: _authPurple,
                    ),
                  ),
                  Positioned(
                    left: 0,
                    top: 225,
                    child: _FloatCard(
                      icon: Icons.check_circle_outline,
                      title: 'TASK COMPLETED',
                      value: 'Mobile prototype',
                      color: const Color(0xFF10B981),
                    ),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 60,
                    child: _FloatCard(
                      icon: Icons.shield_outlined,
                      title: 'RISK DETECTED',
                      value: 'Timeline dependency',
                      color: const Color(0xFFF59E0B),
                    ),
                  ),
                  Positioned(
                    bottom: 0,
                    child: Container(
                      width: 390,
                      height: 235,
                      decoration: BoxDecoration(
                        color: _authSurface.withValues(alpha: 0.9),
                        border: Border.all(color: _authBorder),
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x88000000),
                            blurRadius: 60,
                            offset: Offset(0, 25),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 70,
                            color: _authBg.withValues(alpha: 0.7),
                          ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                children: [
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: Container(
                                      width: 100,
                                      height: 12,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF343957),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 22),
                                  const Row(
                                    children: [
                                      _FakeMetric(),
                                      SizedBox(width: 7),
                                      _FakeMetric(),
                                      SizedBox(width: 7),
                                      _FakeMetric(),
                                    ],
                                  ),
                                  const SizedBox(height: 16),
                                  const Expanded(child: _MiniDashboardChart()),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
