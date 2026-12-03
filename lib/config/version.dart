/// Centralized Application Version Metadata for Tadren
/// Maintains Semantic Versioning (SemVer) and Android Build Numbers across the entire project.
class AppVersion {
  static const String appVersion = "3.4.0";
  static const int buildNumber = 29;
  static const String buildEdition = "Release";

  /// Standard display string: "Tadren - 3.4.0 (29)"
  static String get display => "Tadren - $appVersion ($buildNumber)";

  /// Clean display string: "Version - 3.4.0"
  static String get cleanVersion => "Version - $appVersion";

  /// Full display string: "Tadren - 3.4.0 (29)"
  static String get fullDisplay => "Tadren - $appVersion ($buildNumber)";
}
