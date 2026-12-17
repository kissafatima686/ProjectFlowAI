import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:material_ui/material_ui.dart';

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
  const ProjectFlowAuth({super.key, required this.onEnter});

  final VoidCallback onEnter;

  @override
  State<ProjectFlowAuth> createState() => _ProjectFlowAuthState();
}

class _ProjectFlowAuthState extends State<ProjectFlowAuth> {
  String _mode = 'landing';
  int _step = 1;
  String _selectedRole = 'Project Manager';
  final _emailController = TextEditingController();
  final _nameController = TextEditingController();
  Future<void>? _googleSignInInitialization;
  bool _isGoogleSignInInProgress = false;

  @override
  void dispose() {
    _emailController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  void _setMode(String mode) => setState(() => _mode = mode);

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

      if (userCredential.additionalUserInfo?.isNewUser ?? false) {
        setState(() {
          _step = 1;
          _mode = 'onboard1';
        });
      } else {
        widget.onEnter();
      }
    } on GoogleSignInException catch (error) {
      if (error.code != GoogleSignInExceptionCode.canceled) {
        _showGoogleSignInError('Google sign-in failed: ${error.description}');
      }
    } on FirebaseAuthException catch (error) {
      _showGoogleSignInError(error.message ?? 'Firebase sign-in failed.');
    } on FirebaseException catch (error) {
      _showGoogleSignInError(error.message ?? 'Firebase setup failed.');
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
              onExplore: widget.onEnter,
            );
          }
          if (_mode.startsWith('onboard')) {
            return _OnboardingPage(
              step: _step,
              selectedRole: _selectedRole,
              onRoleSelected: (role) => setState(() => _selectedRole = role),
              onBack: () {
                if (_step == 1) {
                  _setMode('signup');
                } else {
                  setState(() => _step--);
                }
              },
              onContinue: () {
                if (_step == 4) {
                  widget.onEnter();
                } else {
                  setState(() => _step++);
                }
              },
            );
          }
          return _AuthPage(
            mode: _mode,
            nameController: _nameController,
            emailController: _emailController,
            isGoogleSignInInProgress: _isGoogleSignInInProgress,
            onGoogleSignIn: _signInWithGoogle,
            onBack: () => _setMode('landing'),
            onSwitch: (mode) => _setMode(mode),
            onForgot: () => _setMode('forgot'),
            onSubmit: () {
              if (_mode == 'signup') {
                setState(() {
                  _step = 1;
                  _mode = 'onboard1';
                });
              } else if (_mode == 'forgot') {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Password reset link sent.')),
                );
                _setMode('login');
              } else {
                widget.onEnter();
              }
            },
          );
        },
      ),
    );
  }
}
