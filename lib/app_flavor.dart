enum AppFlavor { user, admin, dev }

enum DevAuthMode { user, admin }

extension AppFlavorX on AppFlavor {
  String get title {
    switch (this) {
      case AppFlavor.user:
        return 'User App';
      case AppFlavor.admin:
        return 'Admin App';
      case AppFlavor.dev:
        return 'Dev App';
    }
  }
}

extension DevAuthModeX on DevAuthMode {
  String get title {
    switch (this) {
      case DevAuthMode.user:
        return 'User Mode';
      case DevAuthMode.admin:
        return 'Admin Mode';
    }
  }
}
