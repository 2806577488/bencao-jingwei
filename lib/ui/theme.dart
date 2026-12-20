import 'package:material_ui/material_ui.dart';

class AppColors {
  static const ink = Color(0xFF173F35);
  static const inkDeep = Color(0xFF0C2A23);
  static const inkSoft = Color(0xFF2F6252);
  static const inkMist = Color(0xFFDDEAE3);
  static const paper = Color(0xFFF4EFE3);
  static const paperLight = Color(0xFFFFFCF6);
  static const paperDark = Color(0xFFEAE2D1);
  static const line = Color(0xFFDDD4C1);
  static const lineSoft = Color(0xFFECE6D9);
  static const cinnabar = Color(0xFFB25038);
  static const cinnabarDark = Color(0xFF8E3B28);
  static const cinnabarSoft = Color(0xFFF8E7DF);
  static const gold = Color(0xFFBE9552);
  static const goldSoft = Color(0xFFF4EAD6);
  static const jade = Color(0xFF34735F);
  static const jadeSoft = Color(0xFFE1EEE8);
  static const blue = Color(0xFF486C8E);
  static const blueSoft = Color(0xFFE5EDF5);
  static const amber = Color(0xFF9B6C26);
  static const amberSoft = Color(0xFFF6EBD5);
  static const plum = Color(0xFF7A4E69);
  static const plumSoft = Color(0xFFF1E6EC);
  static const text = Color(0xFF26332E);
  static const textSoft = Color(0xFF4D5E56);
  static const textMuted = Color(0xFF78837C);
  static const textFaint = Color(0xFFA0A69D);
  static const danger = Color(0xFFAD3F32);
  static const dangerSoft = Color(0xFFF9E7E2);
}

const String kSerif = 'NotoSerifSC';
const String kSans = 'NotoSansSC';

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.ink,
    brightness: Brightness.light,
    primary: AppColors.ink,
    onPrimary: AppColors.paperLight,
    secondary: AppColors.cinnabar,
    onSecondary: Colors.white,
    surface: AppColors.paperLight,
    onSurface: AppColors.text,
    error: AppColors.danger,
  );
  final baseText = Typography.material2021().black.apply(
        fontFamily: kSans,
        bodyColor: AppColors.text,
        displayColor: AppColors.text,
      );
  final textTheme = baseText.copyWith(
    displayLarge: baseText.displayLarge?.copyWith(fontFamily: kSerif, fontWeight: FontWeight.w700, color: AppColors.text),
    displayMedium: baseText.displayMedium?.copyWith(fontFamily: kSerif, fontWeight: FontWeight.w700, color: AppColors.text),
    displaySmall: baseText.displaySmall?.copyWith(fontFamily: kSerif, fontWeight: FontWeight.w700, color: AppColors.text),
    headlineLarge: baseText.headlineLarge?.copyWith(fontFamily: kSerif, fontWeight: FontWeight.w700, color: AppColors.text, letterSpacing: 0.2),
    headlineMedium: baseText.headlineMedium?.copyWith(fontFamily: kSerif, fontWeight: FontWeight.w700, color: AppColors.text),
    headlineSmall: baseText.headlineSmall?.copyWith(fontFamily: kSerif, fontWeight: FontWeight.w700, color: AppColors.text),
    titleLarge: baseText.titleLarge?.copyWith(fontFamily: kSerif, fontWeight: FontWeight.w700, color: AppColors.text),
    titleMedium: baseText.titleMedium?.copyWith(fontWeight: FontWeight.w600, color: AppColors.text),
    titleSmall: baseText.titleSmall?.copyWith(fontWeight: FontWeight.w600, color: AppColors.text),
    bodyLarge: baseText.bodyLarge?.copyWith(height: 1.65, color: AppColors.text),
    bodyMedium: baseText.bodyMedium?.copyWith(height: 1.6, color: AppColors.text),
    bodySmall: baseText.bodySmall?.copyWith(height: 1.5, color: AppColors.textMuted),
    labelLarge: baseText.labelLarge?.copyWith(fontWeight: FontWeight.w600, letterSpacing: 0.2),
  );
  final rounded12 = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  final rounded14 = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.paper,
    fontFamily: kSans,
    textTheme: textTheme,
    splashFactory: InkRipple.splashFactory,
    visualDensity: VisualDensity.standard,
    dividerColor: AppColors.lineSoft,
    iconTheme: const IconThemeData(color: AppColors.textSoft, size: 20),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.paper,
      foregroundColor: AppColors.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(fontFamily: kSerif, fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.ink),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.paperLight,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      hintStyle: const TextStyle(color: AppColors.textFaint, fontSize: 13.5),
      labelStyle: const TextStyle(color: AppColors.textMuted, fontSize: 13.5),
      floatingLabelStyle: const TextStyle(color: AppColors.inkSoft, fontSize: 13),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.line)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.line)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.inkSoft, width: 1.6)),
      errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.danger)),
      focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.danger, width: 1.6)),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.ink,
        foregroundColor: AppColors.paperLight,
        disabledBackgroundColor: AppColors.line,
        disabledForegroundColor: AppColors.textMuted,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
        textStyle: const TextStyle(fontFamily: kSans, fontSize: 14, fontWeight: FontWeight.w600),
        shape: rounded12,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink,
        side: const BorderSide(color: AppColors.line),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        textStyle: const TextStyle(fontFamily: kSans, fontSize: 14, fontWeight: FontWeight.w600),
        shape: rounded12,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.inkSoft,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        textStyle: const TextStyle(fontFamily: kSans, fontSize: 13.5, fontWeight: FontWeight.w600),
        shape: rounded12,
      ),
    ),
    cardTheme: CardThemeData(
      color: AppColors.paperLight,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: AppColors.lineSoft)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.paperLight,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titleTextStyle: const TextStyle(fontFamily: kSerif, fontSize: 21, fontWeight: FontWeight.w700, color: AppColors.text),
      contentTextStyle: const TextStyle(fontFamily: kSans, fontSize: 14, color: AppColors.textSoft, height: 1.6),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.inkDeep,
      contentTextStyle: const TextStyle(fontFamily: kSans, fontSize: 13.5, color: AppColors.paperLight),
      behavior: SnackBarBehavior.floating,
      shape: rounded14,
      insetPadding: const EdgeInsets.all(18),
      width: 420,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: AppColors.inkDeep, borderRadius: BorderRadius.circular(8)),
      textStyle: const TextStyle(fontFamily: kSans, fontSize: 12, color: AppColors.paperLight),
      waitDuration: const Duration(milliseconds: 400),
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStateProperty.all(AppColors.ink.withValues(alpha: 0.22)),
      radius: const Radius.circular(8),
      thickness: WidgetStateProperty.all(6),
    ),
    drawerTheme: const DrawerThemeData(backgroundColor: AppColors.inkDeep, surfaceTintColor: Colors.transparent, width: 280),
    popupMenuTheme: PopupMenuThemeData(
      color: AppColors.paperLight,
      surfaceTintColor: Colors.transparent,
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: AppColors.lineSoft)),
      textStyle: const TextStyle(fontFamily: kSans, fontSize: 13.5, color: AppColors.text),
    ),
  );
}

TextStyle serifStyle({double size = 20, FontWeight weight = FontWeight.w700, Color color = AppColors.text, double? height}) {
  return TextStyle(fontFamily: kSerif, fontSize: size, fontWeight: weight, color: color, height: height);
}

TextStyle sansStyle({double size = 13.5, FontWeight weight = FontWeight.w400, Color color = AppColors.text, double? height}) {
  return TextStyle(fontFamily: kSans, fontSize: size, fontWeight: weight, color: color, height: height);
}
