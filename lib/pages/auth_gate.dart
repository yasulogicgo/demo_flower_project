import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../app_flavor.dart';
import '../controllers/auth_controller.dart';
import '../widgets/auth_shell.dart';
import 'admin_dashboard.dart';
import 'login_page.dart';
import 'user_home_page.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key, required this.flavor});

  final AppFlavor flavor;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  static const String _defaultAdminEmail = String.fromEnvironment(
    'DEFAULT_ADMIN_EMAIL',
  );
  static const String _defaultAdminPassword = String.fromEnvironment(
    'DEFAULT_ADMIN_PASSWORD',
  );

  DevAuthMode? _devAuthMode;
  String? _signedOutMessage;

  void _setDevAuthMode(DevAuthMode mode) {
    setState(() {
      _devAuthMode = mode;
      _signedOutMessage = null;
    });
  }

  Future<_AccessResolution> _resolveAccess() async {
    final role = await AuthController.instance.getCurrentUserRole();
    if (role == null) {
      const message =
          'Your user profile was not found. Please contact an admin to set up your account.';
      await _signOutWithMessage(message, clearDevMode: false);
      return const _AccessResolution.signedOut();
    }

    switch (widget.flavor) {
      case AppFlavor.user:
        if (role == 'user') {
          return const _AccessResolution.user();
        }
        await _signOutWithMessage(
          'This account is an admin account. Please use the Admin app to sign in.',
        );
        return const _AccessResolution.signedOut();
      case AppFlavor.admin:
        if (role == 'admin') {
          return const _AccessResolution.admin();
        }
        await _signOutWithMessage('This account does not have admin access.');
        return const _AccessResolution.signedOut();
      case AppFlavor.dev:
        final selectedMode = _devAuthMode;
        if (selectedMode == null) {
          return role == 'admin'
              ? const _AccessResolution.admin()
              : const _AccessResolution.user();
        }
        if (selectedMode == DevAuthMode.admin && role == 'admin') {
          return const _AccessResolution.admin();
        }
        if (selectedMode == DevAuthMode.user && role == 'user') {
          return const _AccessResolution.user();
        }
        await _signOutWithMessage(
          selectedMode == DevAuthMode.admin
              ? 'Only admin accounts can enter Dev Admin mode.'
              : 'Only user accounts can enter Dev User mode.',
          clearDevMode: false,
        );
        return const _AccessResolution.signedOut();
    }
  }

  Future<void> _signOutWithMessage(
    String message, {
    bool clearDevMode = true,
  }) async {
    if (mounted) {
      setState(() {
        _signedOutMessage = message;
        if (clearDevMode && widget.flavor == AppFlavor.dev) {
          _devAuthMode = null;
        }
      });
    }
    await AuthController.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: AuthController.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (!snapshot.hasData || snapshot.data == null) {
          if (widget.flavor == AppFlavor.dev && _devAuthMode == null) {
            return _DevModeSelectionPage(
              message: _signedOutMessage,
              onUserMode: () => _setDevAuthMode(DevAuthMode.user),
              onAdminMode: () => _setDevAuthMode(DevAuthMode.admin),
            );
          }
          return LoginPage(
            title: _loginTitle,
            subtitle: _loginSubtitle,
            allowRegistration: _allowRegistration,
            infoMessage: _signedOutMessage,
            initialEmail: _prefillAdminCredentials ? _defaultAdminEmail : null,
            initialPassword: _prefillAdminCredentials
                ? _defaultAdminPassword
                : null,
          );
        }

        return FutureBuilder<_AccessResolution>(
          future: _resolveAccess(),
          builder: (context, accessSnapshot) {
            if (accessSnapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }

            final resolution =
                accessSnapshot.data ?? const _AccessResolution.signedOut();
            if (resolution.destination == _Destination.admin) {
              return const AdminDashboardPage();
            }
            if (resolution.destination == _Destination.user) {
              return const UserHomePage();
            }

            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          },
        );
      },
    );
  }

  String get _loginTitle {
    switch (widget.flavor) {
      case AppFlavor.user:
        return 'User Login';
      case AppFlavor.admin:
        return 'Admin Login';
      case AppFlavor.dev:
        return _devAuthMode == DevAuthMode.admin
            ? 'Dev Admin Login'
            : 'Dev User Login';
    }
  }

  String get _loginSubtitle {
    switch (widget.flavor) {
      case AppFlavor.user:
        return 'Sign in to browse folders and submit upload requests.';
      case AppFlavor.admin:
        return 'Sign in with an admin account to manage folders and approvals.';
      case AppFlavor.dev:
        return _devAuthMode == DevAuthMode.admin
            ? 'Testing admin-only access in the development shell.'
            : 'Testing the user registration and login flow in development.';
    }
  }

  bool get _allowRegistration {
    return widget.flavor == AppFlavor.user ||
        (widget.flavor == AppFlavor.dev && _devAuthMode == DevAuthMode.user);
  }

  bool get _prefillAdminCredentials {
    return widget.flavor == AppFlavor.admin ||
        (widget.flavor == AppFlavor.dev && _devAuthMode == DevAuthMode.admin);
  }
}

enum _Destination { user, admin, signedOut }

class _AccessResolution {
  const _AccessResolution._(this.destination);

  const _AccessResolution.user() : this._(_Destination.user);
  const _AccessResolution.admin() : this._(_Destination.admin);
  const _AccessResolution.signedOut() : this._(_Destination.signedOut);

  final _Destination destination;
}

class _DevModeSelectionPage extends StatelessWidget {
  const _DevModeSelectionPage({
    required this.onUserMode,
    required this.onAdminMode,
    this.message,
  });

  final VoidCallback onUserMode;
  final VoidCallback onAdminMode;
  final String? message;

  @override
  Widget build(BuildContext context) {
    return AuthShell(
      badge: 'Development',
      title: 'Choose a flow to test',
      description:
          'Use the development shell to test the user journey and the admin journey separately, without mixing access rules.',
      bannerMessage: message,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ElevatedButton.icon(
            onPressed: onUserMode,
            icon: const Icon(Icons.person_outline_rounded),
            label: const Text('Continue as User'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onAdminMode,
            icon: const Icon(Icons.admin_panel_settings_outlined),
            label: const Text('Continue as Admin'),
          ),
        ],
      ),
    );
  }
}
