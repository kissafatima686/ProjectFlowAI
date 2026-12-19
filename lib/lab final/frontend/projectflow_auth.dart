import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test_app/projectflow_ai/application/auth_profile_api.dart';

part 'landing_screen.dart';
part 'sign_in_screen.dart';
part 'onboarding_screen.dart';

const _authBg = Color(0xFF090B16);
const _authSurface = Color(0xFF111426);
const _authCard = Color(0xFF171B30);
const _authBorder = Color(0x2223344D);
const _authText = Color(0xFFF8FAFC);
const _authMuted = Color(0xFF94A3B8);
const _authPurple = Color(0xFF8B5CF6);
const _authIndigo = Color(0xFF6366F1);
const _authCyan = Color(0xFF22D3EE);

class ProjectFlowAuth extends StatefulWidget {
  const ProjectFlowAuth({
    super.key,
    required this.onEnter,
    required this.onEnterDemo,
    required this.onSaveOnboarding,
    required this.onCheckOnboarding,
  });

  final Future<void> Function() onEnter;
  final VoidCallback onEnterDemo;
  final Future<void> Function(AuthOnboardingProfile) onSaveOnboarding;
  final Future<bool> Function() onCheckOnboarding;

  @override
  State<ProjectFlowAuth> createState() => _ProjectFlowAuthState();
}

class _ProjectFlowAuthState extends State<ProjectFlowAuth> {
  String _mode = 'landing';
  int _step = 1;
  String _selectedRole = 'Project Manager';
  String _teamSize = '6–10 people';
  final _emailController = TextEditingController();
  final _nameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _workspaceNameController = TextEditingController();
  final _organizationNameController = TextEditingController();
  final _authFormKey = GlobalKey<FormState>();
  final _workspaceFormKey = GlobalKey<FormState>();
  Future<void>? _googleSignInInitialization;
  bool _isGoogleSignInInProgress = false;
  bool _isEmailAuthInProgress = false;
  bool _isSavingOnboarding = false;

  @override
  void dispose() {
    _emailController.dispose();
    _nameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _workspaceNameController.dispose();
    _organizationNameController.dispose();
    super.dispose();
  }

  void _setMode(String mode) => setState(() => _mode = mode);

  bool _firebaseConfigured() {
    if (Firebase.apps.isNotEmpty) return true;
    _showAuthError(
      'Firebase is not configured for this platform. Add Firebase settings before creating an account.',
    );
    return false;
  }

  void _showAuthError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _submitAuth() async {
    if (!(_authFormKey.currentState?.validate() ?? false)) return;
    if (!_firebaseConfigured()) return;

    switch (_mode) {
      case 'signup':
        await _createEmailAccount();
        return;
      case 'forgot':
        await _sendPasswordReset();
        return;
      default:
        await _signInWithEmail();
    }
  }

  Future<void> _createEmailAccount() async {
    setState(() => _isEmailAuthInProgress = true);
    try {
      final credential = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
            email: _emailController.text.trim(),
            password: _passwordController.text,
          );
      final user = credential.user;
      if (!mounted) return;
      setState(() => _mode = 'verify_email');
      if (user == null) {
        _showAuthError(
          'Account was created, but could not start verification.',
        );
        return;
      }
      await user.updateDisplayName(_nameController.text.trim());
      await user.sendEmailVerification();
    } on FirebaseAuthException catch (error) {
      _showAuthError(error.message ?? 'Could not create your account.');
    } finally {
      if (mounted) setState(() => _isEmailAuthInProgress = false);
    }
  }

  Future<void> _signInWithEmail() async {
    setState(() => _isEmailAuthInProgress = true);
    try {
      final credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      final user = credential.user;
      if (user == null) {
        _showAuthError('Could not sign in. Please try again.');
      } else {
        _nameController.text = user.displayName ?? _nameController.text;
        _emailController.text = user.email ?? _emailController.text;
      }
      if (user != null && !user.emailVerified) {
        if (mounted) setState(() => _mode = 'verify_email');
        await user.sendEmailVerification();
      } else if (user != null) {
        await _continueAfterSignIn();
      }
    } on FirebaseAuthException catch (error) {
      _showAuthError(error.message ?? 'Could not sign in.');
    } on AuthProfileApiException catch (error) {
      _showAuthError(error.message);
    } finally {
      if (mounted) setState(() => _isEmailAuthInProgress = false);
    }
  }

  Future<void> _continueAfterSignIn() async {
    final onboardingComplete = await widget.onCheckOnboarding();
    if (!mounted) return;
    if (onboardingComplete) {
      await widget.onEnter();
    } else {
      setState(() {
        _step = 1;
        _mode = 'onboard1';
      });
    }
  }

  Future<void> _sendPasswordReset() async {
    if (!_firebaseConfigured()) return;
    setState(() => _isEmailAuthInProgress = true);
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(
        email: _emailController.text.trim(),
      );
      if (!mounted) return;
      _showAuthError('Password reset email sent. Check your inbox.');
      setState(() => _mode = 'login');
    } on FirebaseAuthException catch (error) {
      _showAuthError(error.message ?? 'Could not send the reset email.');
    } finally {
      if (mounted) setState(() => _isEmailAuthInProgress = false);
    }
  }

  Future<void> _checkEmailVerification() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _showAuthError('Please create your account or sign in again.');
      setState(() => _mode = 'signup');
      return;
    }
    setState(() => _isEmailAuthInProgress = true);
    try {
      await user.reload();
      final refreshedUser = FirebaseAuth.instance.currentUser;
      if (refreshedUser == null || !refreshedUser.emailVerified) {
        _showAuthError(
          'Email is not verified yet. Open the link in your inbox.',
        );
        return;
      }
      await refreshedUser.getIdToken(true);
      if (!mounted) return;
      setState(() {
        _step = 1;
        _mode = 'onboard1';
      });
    } on FirebaseAuthException catch (error) {
      _showAuthError(error.message ?? 'Could not verify the email yet.');
    } finally {
      if (mounted) setState(() => _isEmailAuthInProgress = false);
    }
  }

  Future<void> _resendVerificationEmail() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _showAuthError('Please create your account or sign in again.');
      return;
    }
    setState(() => _isEmailAuthInProgress = true);
    try {
      await user.sendEmailVerification();
      if (mounted) _showAuthError('Verification email sent again.');
    } on FirebaseAuthException catch (error) {
      _showAuthError(
        error.message ?? 'Could not resend the verification email.',
      );
    } finally {
      if (mounted) setState(() => _isEmailAuthInProgress = false);
    }
  }

  Future<void> _continueOnboarding() async {
    if (_step == 2 && !(_workspaceFormKey.currentState?.validate() ?? false)) {
      return;
    }
    if (_step < 4) {
      setState(() => _step++);
      return;
    }

    setState(() => _isSavingOnboarding = true);
    try {
      await widget.onSaveOnboarding(
        AuthOnboardingProfile(
          fullName: _nameController.text.trim(),
          workspaceName: _workspaceNameController.text.trim(),
          organizationName: _organizationNameController.text.trim(),
          teamSize: _teamSize,
          role: _selectedRole,
        ),
      );
      if (mounted) await widget.onEnter();
    } on AuthProfileApiException catch (error) {
      _showAuthError(error.message);
    } on FirebaseAuthException catch (error) {
      _showAuthError(error.message ?? 'Could not save your workspace setup.');
    } finally {
      if (mounted) setState(() => _isSavingOnboarding = false);
    }
  }

  Future<void> _signInWithGoogle() async {
    if (_isGoogleSignInInProgress) return;
    if (Firebase.apps.isEmpty) {
      _showGoogleSignInError(
        'Firebase Web configuration is missing. Add Firebase web options to enable Google sign-in.',
      );
      return;
    }
    setState(() => _isGoogleSignInInProgress = true);

    try {
      _googleSignInInitialization ??= GoogleSignIn.instance.initialize();
      await _googleSignInInitialization;

      final googleUser = await GoogleSignIn.instance.authenticate();
      final idToken = googleUser.authentication.idToken;
      if (idToken == null) {
        _showGoogleSignInError(
          'Google did not provide an ID token. Check the Firebase Android configuration.',
        );
        return;
      }

      final credential = GoogleAuthProvider.credential(idToken: idToken);
      final userCredential = await FirebaseAuth.instance.signInWithCredential(
        credential,
      );
      if (!mounted) return;
      final user = userCredential.user;
      if (user == null || !user.emailVerified) {
        _showGoogleSignInError(
          'Verify your Google account email before continuing.',
        );
        return;
      }

      _nameController.text = user.displayName ?? '';
      _emailController.text = user.email ?? '';
      if (userCredential.additionalUserInfo?.isNewUser ?? false) {
        setState(() {
          _step = 1;
          _mode = 'onboard1';
        });
      } else {
        await _continueAfterSignIn();
      }
    } on GoogleSignInException catch (error) {
      if (error.code != GoogleSignInExceptionCode.canceled) {
        _showGoogleSignInError('Google sign-in failed: ${error.description}');
      }
    } on FirebaseAuthException catch (error) {
      _showGoogleSignInError(error.message ?? 'Firebase sign-in failed.');
    } on FirebaseException catch (error) {
      _showGoogleSignInError(error.message ?? 'Firebase setup failed.');
    } on AuthProfileApiException catch (error) {
      _showGoogleSignInError(error.message);
    } finally {
      if (mounted) {
        setState(() => _isGoogleSignInInProgress = false);
      }
    }
  }

  void _showGoogleSignInError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        textTheme: theme.textTheme.apply(
          bodyColor: Colors.white,
          displayColor: Colors.white,
        ),
        primaryTextTheme: theme.primaryTextTheme.apply(
          bodyColor: Colors.white,
          displayColor: Colors.white,
        ),
      ),
      child: Builder(
        builder: (context) {
          if (_mode == 'landing') {
            return _LandingPage(
              onSignIn: () => _setMode('login'),
              onSignUp: () => _setMode('signup'),
              onExplore: widget.onEnterDemo,
            );
          }
          if (_mode.startsWith('onboard')) {
            return _OnboardingPage(
              step: _step,
              selectedRole: _selectedRole,
              teamSize: _teamSize,
              workspaceNameController: _workspaceNameController,
              organizationNameController: _organizationNameController,
              workspaceFormKey: _workspaceFormKey,
              isSaving: _isSavingOnboarding,
              onRoleSelected: (role) => setState(() => _selectedRole = role),
              onTeamSizeChanged: (teamSize) {
                if (teamSize != null) setState(() => _teamSize = teamSize);
              },
              onBack: () {
                if (_step == 1) {
                  _setMode('signup');
                } else {
                  setState(() => _step--);
                }
              },
              onContinue: _continueOnboarding,
            );
          }
          if (_mode == 'verify_email') {
            return _EmailVerificationPage(
              email: _emailController.text,
              isBusy: _isEmailAuthInProgress,
              onCheckVerification: _checkEmailVerification,
              onResend: _resendVerificationEmail,
              onBackToSignIn: () => setState(() {
                _mode = 'login';
                _passwordController.clear();
              }),
            );
          }
          return _AuthPage(
            mode: _mode,
            formKey: _authFormKey,
            nameController: _nameController,
            emailController: _emailController,
            passwordController: _passwordController,
            confirmPasswordController: _confirmPasswordController,
            isEmailAuthInProgress: _isEmailAuthInProgress,
            validateEmail: _validateEmail,
            validatePassword: _validatePassword,
            validateConfirmPassword: _validateConfirmPassword,
            isGoogleSignInInProgress: _isGoogleSignInInProgress,
            onGoogleSignIn: _signInWithGoogle,
            onBack: () => _setMode('landing'),
            onSwitch: (mode) => _setMode(mode),
            onForgot: () => _setMode('forgot'),
            onSubmit: () => unawaited(_submitAuth()),
          );
        },
      ),
    );
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Email is required.';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    if (_mode == 'forgot') return null;
    if (value == null || value.isEmpty) return 'Password is required.';
    if (_mode == 'signup' && value.length < 8) {
      return 'Use at least 8 characters.';
    }
    return null;
  }

  String? _validateConfirmPassword(String? value) {
    if (_mode != 'signup') return null;
    if (value != _passwordController.text) return 'Passwords do not match.';
    return null;
  }
}
