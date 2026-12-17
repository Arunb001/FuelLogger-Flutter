/// Centralized Application Version Metadata for Tadren
/// Maintains Semantic Versioning (SemVer) and Android Build Numbers across the entire project.
class AppVersion {
  static const String appVersion = "3.6.1";
  static const int buildNumber = 40;
  static const String buildEdition = "Release";

  /// Standard display string: "Tadren - 3.6.1 (40)"
  static String get display => "Tadren - $appVersion ($buildNumber)";

  /// Clean display string: "Version - 3.5.2"
  static String get cleanVersion => "Version - $appVersion";

  /// Full display string: "Tadren - 3.5.2 (37)"
  static String get fullDisplay => "Tadren - $appVersion ($buildNumber)";
}
