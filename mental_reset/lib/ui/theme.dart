import 'package:flutter/material.dart';

/// Палитра приложения: глубокий ночной синий + мягкие пастельные акценты практик.
abstract final class AppColors {
  static const background = Color(0xFF0E1424);
  static const surface = Color(0xFF161F35);
  static const surfaceHigh = Color(0xFF1E2944);
  static const primary = Color(0xFF8EA8FF);
  static const onPrimary = Color(0xFF0E1424);
  static const textMuted = Color(0xFF9AA5C4);
  static const outline = Color(0xFF2A3657);

  static const gradientTop = Color(0xFF1B2A55);
  static const gradientBottom = Color(0xFF0E1424);
}

/// Оформление одного типа практики: короткое имя, иконка, цвет.
class PracticeStyle {
  const PracticeStyle(this.name, this.tagline, this.icon, this.color);

  final String name;
  final String tagline;
  final IconData icon;
  final Color color;

  LinearGradient get gradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [color.withValues(alpha: 0.55), color.withValues(alpha: 0.18)],
      );
}

const practiceStyles = <String, PracticeStyle>{
  'breathe': PracticeStyle('Breathe', '4-7-8 breathing', Icons.air, Color(0xFF5CC8F5)),
  'meditation': PracticeStyle('Meditation', 'Stillness and calm', Icons.self_improvement, Color(0xFFB79CFF)),
  'timer': PracticeStyle('Focus Timer', 'Pomodoro focus', Icons.timer_outlined, Color(0xFFFF8E86)),
  'canvas': PracticeStyle('Calm Canvas', 'Art therapy', Icons.brush_outlined, Color(0xFFFFBC5C)),
};

PracticeStyle practiceStyle(String type) =>
    practiceStyles[type] ?? const PracticeStyle('Practice', '', Icons.spa, AppColors.primary);

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "30 Nov, 17:05"
String formatDate(DateTime d) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${d.day} ${_months[d.month - 1]}, ${two(d.hour)}:${two(d.minute)}';
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    brightness: Brightness.dark,
  ).copyWith(
    primary: AppColors.primary,
    onPrimary: AppColors.onPrimary,
    surface: AppColors.background,
    surfaceContainerLowest: AppColors.background,
    surfaceContainerLow: AppColors.surface,
    surfaceContainer: AppColors.surface,
    surfaceContainerHigh: AppColors.surfaceHigh,
    surfaceContainerHighest: AppColors.surfaceHigh,
    outline: AppColors.outline,
    outlineVariant: AppColors.outline,
    onSurfaceVariant: AppColors.textMuted,
  );

  final rounded = RoundedRectangleBorder(borderRadius: BorderRadius.circular(18));

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.background,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: Colors.white),
    ),
    cardTheme: CardThemeData(
      color: AppColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: rounded,
    ),
    listTileTheme: const ListTileThemeData(iconColor: AppColors.textMuted),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.outline)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
      errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: scheme.error)),
      focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: scheme.error, width: 1.5)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.surface,
      side: const BorderSide(color: AppColors.outline),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      indicatorColor: AppColors.primary.withValues(alpha: 0.22),
      surfaceTintColor: Colors.transparent,
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontSize: 12,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w400,
            color: s.contains(WidgetState.selected) ? Colors.white : AppColors.textMuted,
          )),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: AppColors.primary,
      foregroundColor: AppColors.onPrimary,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.surfaceHigh,
      contentTextStyle: const TextStyle(color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? AppColors.onPrimary : AppColors.textMuted),
      trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? AppColors.primary : AppColors.surfaceHigh),
    ),
  );
}

/// Фон с мягким вертикальным градиентом для «витринных» экранов.
class GradientBackground extends StatelessWidget {
  const GradientBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.gradientTop, AppColors.gradientBottom],
          ),
        ),
        child: child,
      );
}

/// Круглый «логотип» приложения.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 96});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF8EA8FF), Color(0xFFB79CFF)],
          ),
          boxShadow: [
            BoxShadow(color: AppColors.primary.withValues(alpha: 0.35), blurRadius: size * 0.4),
          ],
        ),
        child: Icon(Icons.spa, size: size * 0.52, color: AppColors.background),
      );
}

/// Цветной кружок с иконкой практики.
class PracticeBadge extends StatelessWidget {
  const PracticeBadge({super.key, required this.type, this.size = 44});

  final String type;
  final double size;

  @override
  Widget build(BuildContext context) {
    final s = practiceStyle(type);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: s.color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(s.icon, color: s.color, size: size * 0.52),
    );
  }
}

/// Заголовок раздела внутри списка.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
        child: Text(text,
            style: const TextStyle(
                fontSize: 13, letterSpacing: 0.6, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
      );
}

/// Плитка статистики: число + подпись.
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.value, required this.label, required this.icon});

  final String value;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 20, color: AppColors.primary),
                const SizedBox(height: 10),
                Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
              ],
            ),
          ),
        ),
      );
}
