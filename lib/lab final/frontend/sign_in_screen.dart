part of 'projectflow_auth.dart';

class _AuthPage extends StatelessWidget {
  const _AuthPage({
    required this.mode,
    required this.formKey,
    required this.nameController,
    required this.emailController,
    required this.passwordController,
    required this.confirmPasswordController,
    required this.isEmailAuthInProgress,
    required this.validateEmail,
    required this.validatePassword,
    required this.validateConfirmPassword,
    required this.isGoogleSignInInProgress,
    required this.onGoogleSignIn,
    required this.onBack,
    required this.onSwitch,
    required this.onForgot,
    required this.onSubmit,
  });

  final String mode;
  final GlobalKey<FormState> formKey;
  final TextEditingController nameController;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final TextEditingController confirmPasswordController;
  final bool isEmailAuthInProgress;
  final String? Function(String?) validateEmail;
  final String? Function(String?) validatePassword;
  final String? Function(String?) validateConfirmPassword;
  final bool isGoogleSignInInProgress;
  final VoidCallback onGoogleSignIn;
  final VoidCallback onBack;
  final ValueChanged<String> onSwitch;
  final VoidCallback onForgot;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final signup = mode == 'signup';
    final forgot = mode == 'forgot';
    return Scaffold(
      backgroundColor: _authBg,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 800;
          return Row(
            children: [
              Expanded(
                child: SafeArea(
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: compact ? 24 : 70,
                      vertical: 24,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _BrandLogo(),
                        TextButton.icon(
                          onPressed: onBack,
                          icon: const Icon(Icons.arrow_back, size: 14),
                          label: const Text(
                            'Back to home',
                            style: TextStyle(fontSize: 9),
                          ),
                          style: TextButton.styleFrom(
                            foregroundColor: _authMuted,
                            padding: const EdgeInsets.only(top: 30),
                          ),
                        ),
                        Expanded(
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 370),
                              child: SingleChildScrollView(
                                child: _AuthFormContent(
                                  mode: mode,
                                  signup: signup,
                                  forgot: forgot,
                                  formKey: formKey,
                                  nameController: nameController,
                                  emailController: emailController,
                                  passwordController: passwordController,
                                  confirmPasswordController:
                                      confirmPasswordController,
                                  isEmailAuthInProgress: isEmailAuthInProgress,
                                  validateEmail: validateEmail,
                                  validatePassword: validatePassword,
                                  validateConfirmPassword:
                                      validateConfirmPassword,
                                  isGoogleSignInInProgress:
                                      isGoogleSignInInProgress,
                                  onGoogleSignIn: onGoogleSignIn,
                                  onForgot: onForgot,
                                  onSubmit: onSubmit,
                                  onSwitch: onSwitch,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (!compact) const Expanded(child: _AuthArtwork()),
            ],
          );
        },
      ),
    );
  }
}

class _AuthFormContent extends StatelessWidget {
  const _AuthFormContent({
    required this.mode,
    required this.signup,
    required this.forgot,
    required this.formKey,
    required this.nameController,
    required this.emailController,
    required this.passwordController,
    required this.confirmPasswordController,
    required this.isEmailAuthInProgress,
    required this.validateEmail,
    required this.validatePassword,
    required this.validateConfirmPassword,
    required this.isGoogleSignInInProgress,
    required this.onGoogleSignIn,
    required this.onForgot,
    required this.onSubmit,
    required this.onSwitch,
  });

  final String mode;
  final bool signup;
  final bool forgot;
  final GlobalKey<FormState> formKey;
  final TextEditingController nameController;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final TextEditingController confirmPasswordController;
  final bool isEmailAuthInProgress;
  final String? Function(String?) validateEmail;
  final String? Function(String?) validatePassword;
  final String? Function(String?) validateConfirmPassword;
  final bool isGoogleSignInInProgress;
  final VoidCallback onGoogleSignIn;
  final VoidCallback onForgot;
  final VoidCallback onSubmit;
  final ValueChanged<String> onSwitch;

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (forgot) ...[
            Container(
              width: 45,
              height: 45,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _authPurple.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.send_outlined, color: Color(0xFFA78BFA)),
            ),
            const SizedBox(height: 18),
            const Text(
              'Reset your password',
              style: TextStyle(
                fontSize: 27,
                fontWeight: FontWeight.w700,
                letterSpacing: -1,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Enter your email and we’ll send you a secure reset link.',
              style: TextStyle(color: _authMuted, fontSize: 10),
            ),
            const SizedBox(height: 20),
          ] else ...[
            Text(
              signup ? 'Create your workspace' : 'Welcome back',
              style: const TextStyle(
                fontSize: 27,
                fontWeight: FontWeight.w700,
                letterSpacing: -1,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              signup
                  ? 'Start planning smarter with ProjectFlow AI.'
                  : 'Enter your details to access your workspace.',
              style: const TextStyle(color: _authMuted, fontSize: 10),
            ),
            const SizedBox(height: 20),
            if (!forgot) ...[
              SizedBox(
                height: 40,
                child: OutlinedButton.icon(
                  onPressed: isGoogleSignInInProgress || isEmailAuthInProgress
                      ? null
                      : onGoogleSignIn,
                  icon: isGoogleSignInInProgress
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text(
                          'G',
                          style: TextStyle(
                            color: Color(0xFF60A5FA),
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                  label: Text(
                    isGoogleSignInInProgress
                        ? 'Connecting...'
                        : 'Continue with Google',
                    style: const TextStyle(fontSize: 9),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _authText,
                    side: const BorderSide(color: _authBorder),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Row(
                children: [
                  Expanded(child: Divider(color: _authBorder)),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      'or continue with email',
                      style: TextStyle(color: Color(0xFF64748B), fontSize: 7),
                    ),
                  ),
                  Expanded(child: Divider(color: _authBorder)),
                ],
              ),
            ],
          ],
          if (signup)
            _AuthField(
              label: 'FULL NAME',
              hint: 'Alex Morgan',
              controller: nameController,
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Name is required.'
                  : value.trim().length > 120
                  ? 'Name must be 120 characters or less.'
                  : null,
            ),
          _AuthField(
            label: 'EMAIL ADDRESS',
            hint: 'you@company.com',
            controller: emailController,
            keyboardType: TextInputType.emailAddress,
            validator: validateEmail,
          ),
          if (!forgot) ...[
            _AuthField(
              label: 'PASSWORD',
              hint: '••••••••',
              controller: passwordController,
              obscure: true,
              validator: validatePassword,
            ),
            if (signup)
              _AuthField(
                label: 'CONFIRM PASSWORD',
                hint: '••••••••',
                controller: confirmPasswordController,
                obscure: true,
                validator: validateConfirmPassword,
              ),
            if (!signup)
              Row(
                children: [
                  const Expanded(child: _RememberMe()),
                  TextButton(
                    onPressed: onForgot,
                    child: const Text(
                      'Forgot password?',
                      style: TextStyle(color: Color(0xFFA78BFA), fontSize: 8),
                    ),
                  ),
                ],
              ),
          ],
          const SizedBox(height: 14),
          _AuthButton(
            label: forgot
                ? 'Send reset link'
                : signup
                ? isEmailAuthInProgress
                      ? 'Creating account...'
                      : 'Create account'
                : isEmailAuthInProgress
                ? 'Signing in...'
                : 'Sign in',
            onPressed: isEmailAuthInProgress ? null : onSubmit,
            full: true,
          ),
          if (signup) ...[
            const SizedBox(height: 12),
            const Text(
              'By continuing, you agree to our Terms and Privacy Policy.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF64748B), fontSize: 7),
            ),
          ],
          const SizedBox(height: 20),
          Text.rich(
            TextSpan(
              style: const TextStyle(color: _authMuted, fontSize: 8),
              children: [
                TextSpan(
                  text: signup
                      ? 'Already have an account? '
                      : 'New to ProjectFlow? ',
                ),
                WidgetSpan(
                  child: GestureDetector(
                    onTap: () => onSwitch(signup ? 'login' : 'signup'),
                    child: Text(
                      signup ? 'Sign in' : 'Create an account',
                      style: const TextStyle(
                        color: Color(0xFFA78BFA),
                        fontSize: 8,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _EmailVerificationPage extends StatelessWidget {
  const _EmailVerificationPage({
    required this.email,
    required this.isBusy,
    required this.onCheckVerification,
    required this.onResend,
    required this.onBackToSignIn,
  });

  final String email;
  final bool isBusy;
  final VoidCallback onCheckVerification;
  final VoidCallback onResend;
  final VoidCallback onBackToSignIn;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _authBg,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _BrandLogo(),
                  const SizedBox(height: 32),
                  const Icon(
                    Icons.mark_email_read_outlined,
                    color: Color(0xFFA78BFA),
                    size: 48,
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Verify your email',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 25, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'We sent a verification link to $email. Verify your address before setting up your workspace.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: _authMuted,
                      fontSize: 10,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 22),
                  _AuthButton(
                    label: isBusy ? 'Checking...' : 'I’ve verified my email',
                    onPressed: isBusy ? null : onCheckVerification,
                    full: true,
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: isBusy ? null : onResend,
                    child: const Text('Resend verification email'),
                  ),
                  TextButton(
                    onPressed: onBackToSignIn,
                    child: const Text('Back to sign in'),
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

class _AuthArtwork extends StatelessWidget {
  const _AuthArtwork();

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.hardEdge,
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -0.3),
          radius: 0.8,
          colors: [Color(0xFF30215A), _authSurface],
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          const Positioned(top: 170, child: _AiOrb(size: 210)),
          Positioned(
            left: 0,
            right: 0,
            bottom: 55,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 70),
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: _authSurface.withValues(alpha: 0.8),
                border: Border.all(color: _authBorder),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.auto_awesome, color: Color(0xFFA78BFA), size: 16),
                  SizedBox(height: 12),
                  Text(
                    '“ProjectFlow helps us see around corners. Our team ships faster because the plan is always one step ahead.”',
                    style: TextStyle(fontSize: 13, height: 1.55),
                  ),
                  SizedBox(height: 15),
                  Row(
                    children: [
                      _TinyAvatar('MC', color: Color(0xFFEC4899)),
                      SizedBox(width: 9),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Maya Chen',
                            style: TextStyle(
                              fontSize: 8,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'VP Product, Northstar',
                            style: TextStyle(color: _authMuted, fontSize: 7),
                          ),
                        ],
                      ),
                    ],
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
