import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../models/fuel_card.dart';

@immutable
class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  final Color canvasBg;
  final Color surfaceCard;
  final Color surfaceElevated;
  final Color cardBorder;
  final Color subtleBorder;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accentPrimary;
  final Color mileageGreen;
  final Color distanceBlue;
  final Color costAmber;
  final Color navBarBg;
  final Color inputBorder;

  const AppSemanticColors({
    required this.canvasBg,
    required this.surfaceCard,
    required this.surfaceElevated,
    required this.cardBorder,
    required this.subtleBorder,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accentPrimary,
    required this.mileageGreen,
    required this.distanceBlue,
    required this.costAmber,
    required this.navBarBg,
    required this.inputBorder,
  });

  bool get isBorderless => cardBorder == Colors.transparent;

  BorderSide get cardBorderSide => isBorderless
      ? BorderSide.none
      : BorderSide(color: cardBorder, width: 1);

  BoxBorder? get cardBoxBorder =>
      isBorderless ? null : Border.all(color: cardBorder, width: 1);

  /// Soft Dark Slate — Low-glare slate surfaces with crisp 1px borders
  static const AppSemanticColors dark = AppSemanticColors(
    canvasBg: Color(0xFF121318),
    surfaceCard: Color(0xFF1B1C24),
    surfaceElevated: Color(0xFF232530),
    cardBorder: Color(0xFF2A2D39),
    subtleBorder: Color(0xFF2A2D39),
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xFFB8BCC8),
    textMuted: Color(0xFF8C90A0),
    accentPrimary: Color(0xFFE63946),
    mileageGreen: Color(0xFF3DDC84),
    distanceBlue: Color(0xFF4EA8DE),
    costAmber: Color(0xFFFFB020),
    navBarBg: Color(0xFF15161D),
    inputBorder: Color(0xFF6E7385),
  );

  /// Pure OLED Obsidian — Pitch #000000 void with borderless cards
  static const AppSemanticColors black = AppSemanticColors(
    canvasBg: Color(0xFF000000),
    surfaceCard: Color(0xFF0E0E12),
    surfaceElevated: Color(0xFF17171D),
    cardBorder: Colors.transparent,
    subtleBorder: Color(0xFF1B1B22),
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xFFB6B6BE),
    textMuted: Color(0xFF84848D),
    accentPrimary: Color(0xFFE63946),
    mileageGreen: Color(0xFF3DDC84),
    distanceBlue: Color(0xFF4EA8DE),
    costAmber: Color(0xFFFFB020),
    navBarBg: Color(0xFF050507),
    inputBorder: Color(0xFF6A6A76),
  );

  /// Option C — Swiss Light (Instrument Newsprint)
  static const AppSemanticColors light = AppSemanticColors(
    canvasBg: Color(0xFFF4F4F0),
    surfaceCard: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFEAEAE4),
    cardBorder: Color(0xFFDCDCD8),
    subtleBorder: Color(0xFFDCDCD8),
    textPrimary: Color(0xFF121212),
    textSecondary: Color(0xFF4E4E52),
    textMuted: Color(0xFF6B6B70),
    accentPrimary: Color(0xFFD62839),
    mileageGreen: Color(0xFF0E8A4D),
    distanceBlue: Color(0xFF1D6FA5),
    costAmber: Color(0xFF8A5200),
    navBarBg: Color(0xFFFFFFFF),
    inputBorder: Color(0xFF85857F),
  );

  @override
  AppSemanticColors copyWith({
    Color? canvasBg,
    Color? surfaceCard,
    Color? surfaceElevated,
    Color? cardBorder,
    Color? subtleBorder,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? accentPrimary,
    Color? mileageGreen,
    Color? distanceBlue,
    Color? costAmber,
    Color? navBarBg,
    Color? inputBorder,
  }) {
    return AppSemanticColors(
      canvasBg: canvasBg ?? this.canvasBg,
      surfaceCard: surfaceCard ?? this.surfaceCard,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      cardBorder: cardBorder ?? this.cardBorder,
      subtleBorder: subtleBorder ?? this.subtleBorder,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      accentPrimary: accentPrimary ?? this.accentPrimary,
      mileageGreen: mileageGreen ?? this.mileageGreen,
      distanceBlue: distanceBlue ?? this.distanceBlue,
      costAmber: costAmber ?? this.costAmber,
      navBarBg: navBarBg ?? this.navBarBg,
      inputBorder: inputBorder ?? this.inputBorder,
    );
  }

  @override
  AppSemanticColors lerp(ThemeExtension<AppSemanticColors>? other, double t) {
    if (other is! AppSemanticColors) return this;
    return AppSemanticColors(
      canvasBg: Color.lerp(canvasBg, other.canvasBg, t)!,
      surfaceCard: Color.lerp(surfaceCard, other.surfaceCard, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t)!,
      subtleBorder: Color.lerp(subtleBorder, other.subtleBorder, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      accentPrimary: Color.lerp(accentPrimary, other.accentPrimary, t)!,
      mileageGreen: Color.lerp(mileageGreen, other.mileageGreen, t)!,
      distanceBlue: Color.lerp(distanceBlue, other.distanceBlue, t)!,
      costAmber: Color.lerp(costAmber, other.costAmber, t)!,
      navBarBg: Color.lerp(navBarBg, other.navBarBg, t)!,
      inputBorder: Color.lerp(inputBorder, other.inputBorder, t)!,
    );
  }
}

extension AppColorsContext on BuildContext {
  AppSemanticColors get appColors =>
      Theme.of(this).extension<AppSemanticColors>() ?? AppSemanticColors.dark;

  bool get isDarkTheme => Theme.of(this).brightness == Brightness.dark;
}

extension FuelCardStatusColor on FuelCardStatus {
  Color color(AppSemanticColors c) {
    switch (this) {
      case FuelCardStatus.healthy:
        return c.mileageGreen;
      case FuelCardStatus.low:
        return c.costAmber;
      case FuelCardStatus.critical:
        return c.accentPrimary;
    }
  }
}

/// Shared Tadren Cockpit typography helpers using offline bundled TTFs.
abstract class AppTextStyles {
  static const String displayFontFamily = 'SpaceGrotesk';
  static const String monoFontFamily = 'JetBrainsMono';

  static TextStyle mono({
    double fontSize = 14,
    FontWeight fontWeight = FontWeight.w600,
    Color? color,
    double? height,
    double? letterSpacing,
  }) {
    return TextStyle(
      fontFamily: monoFontFamily,
      fontFamilyFallback: const [displayFontFamily],
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static TextStyle sectionHeader(AppSemanticColors c) {
    return TextStyle(
      fontFamily: displayFontFamily,
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.35,
      color: c.textSecondary,
    );
  }
}

class AppTheme {
  static const Color scaffoldBg = Color(0xFF000000);
  static const Color cardBg = Color(0xFF0E0E12);
  static const Color surfaceHigh = Color(0xFF17171D);
  static const Color borderColor = Color(0xFF1B1B22);

  static const Color primary = Color(0xFFE63946);
  static const Color primaryDark = Color(0xFFD62839);
  static const Color mileageGreen = Color(0xFF3DDC84);
  static const Color distanceBlue = Color(0xFF4EA8DE);
  static const Color costAmber = Color(0xFFFFB020);

  static Color hexToColor(String hex) {
    try {
      final clean = hex.replaceAll('#', '').trim();
      return Color(int.parse('FF$clean', radix: 16));
    } catch (_) {
      return primary;
    }
  }

  static const Map<String, List<Color>> vehicleGradients = {
    'red': [Color(0xFF9E1F2A), Color(0xFF2B0A0E)],
    'blue': [Color(0xFF1D6FA5), Color(0xFF0B2233)],
    'purple': [Color(0xFF6B2F8A), Color(0xFF1F0D2A)],
    'green': [Color(0xFF0E8A4D), Color(0xFF082617)],
    'orange': [Color(0xFFD97706), Color(0xFF361D04)],
    'cyan': [Color(0xFF0E7490), Color(0xFF07232B)],
  };

  static const Map<String, Color> vehiclePrimaryColors = {
    'red': Color(0xFFE63946),
    'blue': Color(0xFF4EA8DE),
    'purple': Color(0xFFC084FC),
    'green': Color(0xFF3DDC84),
    'orange': Color(0xFFFFB020),
    'cyan': Color(0xFF22D3EE),
  };

  static const List<String> vehicleCustomHexSwatches = [
    '#3B82F6',
    '#E63946',
    '#FF4D00',
    '#00D084',
    '#8B5CF6',
    '#06B6D4',
    '#FFB020',
    '#EC4899',
    '#A3E635',
    '#9CA3AF',
  ];

  /// Resolves either a named preset key (`red`, `blue`, ...) or a `#RRGGBB`
  /// custom hex string saved inside [Vehicle.colorKey].
  static Color resolveVehicleColor(String colorKey, {Color? fallback}) {
    final trimmed = colorKey.trim();
    if (trimmed.isEmpty) return fallback ?? primary;
    final preset = vehiclePrimaryColors[trimmed];
    if (preset != null) return preset;
    if (trimmed.startsWith('#') ||
        RegExp(r'^[0-9A-Fa-f]{6,8}$').hasMatch(trimmed)) {
      return hexToColor(trimmed);
    }
    return fallback ?? primary;
  }

  static const Map<String, IconData> vehicleIcons = {
    'bike': PhosphorIconsRegular.motorcycle,
    'car': PhosphorIconsRegular.car,
    'bus': PhosphorIconsRegular.bus,
    'van': PhosphorIconsRegular.van,
    'truck': PhosphorIconsRegular.truck,
  };

  static ThemeData get darkTheme => _buildTheme(Brightness.dark, AppSemanticColors.dark);
  static ThemeData get blackTheme => _buildTheme(Brightness.dark, AppSemanticColors.black);
  static ThemeData get lightTheme => _buildTheme(Brightness.light, AppSemanticColors.light);

  static ThemeData _buildTheme(Brightness brightness, AppSemanticColors colors) {
    final bool isDark = brightness == Brightness.dark;
    final baseTextTheme = isDark ? ThemeData.dark().textTheme : ThemeData.light().textTheme;
    final textTheme = baseTextTheme.apply(
      fontFamily: AppTextStyles.displayFontFamily,
      bodyColor: colors.textPrimary,
      displayColor: colors.textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: AppTextStyles.displayFontFamily,
      scaffoldBackgroundColor: colors.canvasBg,
      canvasColor: colors.surfaceCard,
      cardColor: colors.surfaceCard,
      dividerColor: colors.subtleBorder,
      primaryColor: colors.accentPrimary,
      extensions: [colors],
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: colors.accentPrimary,
        onPrimary: Colors.white,
        secondary: colors.accentPrimary,
        onSecondary: Colors.white,
        error: colors.accentPrimary,
        onError: Colors.white,
        surface: colors.surfaceCard,
        onSurface: colors.textPrimary,
        onSurfaceVariant: colors.textSecondary,
        surfaceContainerHighest: colors.surfaceElevated,
        outline: colors.subtleBorder,
      ),
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: colors.canvasBg,
        surfaceTintColor: Colors.transparent,
        foregroundColor: colors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: AppTextStyles.displayFontFamily,
          fontSize: 19,
          fontWeight: FontWeight.w700,
          color: colors.textPrimary,
          letterSpacing: -0.25,
        ),
      ),
      cardTheme: CardThemeData(
        color: colors.surfaceCard,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: colors.cardBorderSide,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: colors.surfaceElevated,
        selectedColor: colors.accentPrimary.withValues(alpha: isDark ? 0.22 : 0.14),
        secondarySelectedColor:
            colors.accentPrimary.withValues(alpha: isDark ? 0.22 : 0.14),
        checkmarkColor: colors.accentPrimary,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        side: WidgetStateBorderSide.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return BorderSide(
            color: selected
                ? colors.accentPrimary
                : (colors.isBorderless ? Colors.transparent : colors.cardBorder),
            width: 1,
          );
        }),
        labelStyle: TextStyle(
          fontFamily: AppTextStyles.displayFontFamily,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: colors.textPrimary,
        ),
        secondaryLabelStyle: TextStyle(
          fontFamily: AppTextStyles.displayFontFamily,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: isDark ? Colors.white : colors.accentPrimary,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return colors.textMuted.withValues(alpha: 0.55);
          }
          if (states.contains(WidgetState.selected)) {
            return Colors.white;
          }
          return isDark ? const Color(0xFFD2D5E0) : const Color(0xFF5C5C62);
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return colors.surfaceElevated.withValues(alpha: 0.45);
          }
          if (states.contains(WidgetState.selected)) {
            return colors.accentPrimary;
          }
          return colors.surfaceElevated;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return colors.subtleBorder;
          }
          if (states.contains(WidgetState.selected)) {
            return colors.accentPrimary;
          }
          return colors.inputBorder;
        }),
        trackOutlineWidth: const WidgetStatePropertyAll(1.1),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surfaceCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colors.subtleBorder, width: 1),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surfaceCard,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colors.subtleBorder,
        thickness: 1,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: colors.accentPrimary,
          elevation: 0,
          textStyle: const TextStyle(
            fontFamily: AppTextStyles.displayFontFamily,
            fontWeight: FontWeight.w700,
            fontSize: 14.5,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.textPrimary,
          side: BorderSide(color: colors.subtleBorder, width: 1),
          textStyle: const TextStyle(
            fontFamily: AppTextStyles.displayFontFamily,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colors.accentPrimary,
          textStyle: const TextStyle(
            fontFamily: AppTextStyles.displayFontFamily,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surfaceElevated,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: colors.inputBorder, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: colors.inputBorder, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: colors.accentPrimary, width: 1.4),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: colors.subtleBorder, width: 1),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: colors.accentPrimary, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: colors.accentPrimary, width: 1.4),
        ),
        labelStyle: TextStyle(color: colors.textSecondary, fontSize: 12.5),
        hintStyle: TextStyle(color: colors.textMuted, fontSize: 12.5),
      ),
    );
  }
}
