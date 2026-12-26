import 'package:flutter/material.dart';

/// Stitch Architectural: deep copper for white labels, brighter copper for focus.
/// Raw hex values live ONLY in this file.
@immutable
class AppTokens extends ThemeExtension<AppTokens> {
  const AppTokens({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.surface3,
    required this.border,
    required this.borderStrong,
    required this.controlBorder,
    required this.switchTrack,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.accentHover,
    required this.accentText,
    required this.onAccent,
    required this.accentSoft,
    required this.danger,
    required this.dangerText,
    required this.onDanger,
    required this.success,
    required this.successSoft,
    required this.info,
    required this.warnBg,
    required this.warnText,
    required this.warnBorder,
    required this.critBg,
    required this.critText,
    required this.critBorder,
    required this.focusRing,
    required this.scrim,
  });

  final Color bg;
  final Color surface;
  final Color surface2;
  final Color surface3;
  final Color border;
  final Color borderStrong;
  final Color controlBorder;
  final Color switchTrack;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;
  final Color accentHover;
  final Color accentText;
  final Color onAccent;
  final Color accentSoft;
  final Color danger;
  final Color dangerText;
  final Color onDanger;
  final Color success;
  final Color successSoft;
  final Color info;
  final Color warnBg;
  final Color warnText;
  final Color warnBorder;
  final Color critBg;
  final Color critText;
  final Color critBorder;
  final Color focusRing;
  final Color scrim;

  Color get metricBackground =>
      ThemeData.estimateBrightnessForColor(bg) == Brightness.dark
      ? const Color(0xFF111622)
      : const Color(0xFF0F172A);
  static const metricLabel = Color(0xFFCBD5E1);
  static const metricValue = Color(0xFFFFFFFF);
  static const metricAccent = Color(0xFFFB923C);

  static const light = AppTokens(
    bg: Color(0xFFF6F7F9),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFF1F5F9),
    surface3: Color(0xFFE7E9EE),
    border: Color(0xFFE2E8F0),
    borderStrong: Color(0xFFCBD5E1),
    controlBorder: Color(0xFF8A919C),
    switchTrack: Color(0xFF7C8490),
    textPrimary: Color(0xFF0F172A),
    textSecondary: Color(0xFF334155),
    textMuted: Color(0xFF5D6470),
    accent: Color(0xFFC2410C),
    accentHover: Color(0xFFA83809),
    accentText: Color(0xFFB03A0A),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0x1AEA580C),
    danger: Color(0xFFB3261E),
    dangerText: Color(0xFFA3221B),
    onDanger: Color(0xFFFFFFFF),
    success: Color(0xFF176B3C),
    successSoft: Color(0x1A176B3C),
    info: Color(0xFF1554B5),
    warnBg: Color(0xFFFDF0DC),
    warnText: Color(0xFF7A4A00),
    warnBorder: Color(0xFFEBD5AE),
    critBg: Color(0xFFFCE8E6),
    critText: Color(0xFFA3221B),
    critBorder: Color(0xFFF2C1BC),
    focusRing: Color(0xFFEA580C),
    scrim: Color(0x750F172A),
  );

  static const dark = AppTokens(
    bg: Color(0xFF0F1115),
    surface: Color(0xFF171A1F),
    surface2: Color(0xFF1F232A),
    surface3: Color(0xFF232830),
    border: Color(0xFF2B3038),
    borderStrong: Color(0xFF3C434D),
    controlBorder: Color(0xFF5E6672),
    switchTrack: Color(0xFF5E6672),
    textPrimary: Color(0xFFF0F2F5),
    textSecondary: Color(0xFFBCC2CB),
    textMuted: Color(0xFF9BA3AE),
    accent: Color(0xFFF46A2E),
    accentHover: Color(0xFFE05A22),
    accentText: Color(0xFFFF9A66),
    onAccent: Color(0xFF1C0B02),
    accentSoft: Color(0x24FF8A50),
    danger: Color(0xFFC0342B),
    dangerText: Color(0xFFFF9C94),
    onDanger: Color(0xFFFFFFFF),
    success: Color(0xFF4CC38A),
    successSoft: Color(0x244CC38A),
    info: Color(0xFF7EB3FF),
    warnBg: Color(0xFF2B2113),
    warnText: Color(0xFFF5C67B),
    warnBorder: Color(0xFF4A3A1E),
    critBg: Color(0xFF2E1A17),
    critText: Color(0xFFFF9C94),
    critBorder: Color(0xFF5A2C26),
    focusRing: Color(0xFFFF8A50),
    scrim: Color(0x99000000),
  );

  @override
  AppTokens copyWith({
    Color? bg,
    Color? surface,
    Color? surface2,
    Color? surface3,
    Color? border,
    Color? borderStrong,
    Color? controlBorder,
    Color? switchTrack,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? accent,
    Color? accentHover,
    Color? accentText,
    Color? onAccent,
    Color? accentSoft,
    Color? danger,
    Color? dangerText,
    Color? onDanger,
    Color? success,
    Color? successSoft,
    Color? info,
    Color? warnBg,
    Color? warnText,
    Color? warnBorder,
    Color? critBg,
    Color? critText,
    Color? critBorder,
    Color? focusRing,
    Color? scrim,
  }) {
    return AppTokens(
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      surface2: surface2 ?? this.surface2,
      surface3: surface3 ?? this.surface3,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      controlBorder: controlBorder ?? this.controlBorder,
      switchTrack: switchTrack ?? this.switchTrack,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      accent: accent ?? this.accent,
      accentHover: accentHover ?? this.accentHover,
      accentText: accentText ?? this.accentText,
      onAccent: onAccent ?? this.onAccent,
      accentSoft: accentSoft ?? this.accentSoft,
      danger: danger ?? this.danger,
      dangerText: dangerText ?? this.dangerText,
      onDanger: onDanger ?? this.onDanger,
      success: success ?? this.success,
      successSoft: successSoft ?? this.successSoft,
      info: info ?? this.info,
      warnBg: warnBg ?? this.warnBg,
      warnText: warnText ?? this.warnText,
      warnBorder: warnBorder ?? this.warnBorder,
      critBg: critBg ?? this.critBg,
      critText: critText ?? this.critText,
      critBorder: critBorder ?? this.critBorder,
      focusRing: focusRing ?? this.focusRing,
      scrim: scrim ?? this.scrim,
    );
  }

  @override
  AppTokens lerp(covariant ThemeExtension<AppTokens>? other, double t) {
    if (other is! AppTokens) return this;
    return AppTokens(
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surface2: Color.lerp(surface2, other.surface2, t)!,
      surface3: Color.lerp(surface3, other.surface3, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      controlBorder: Color.lerp(controlBorder, other.controlBorder, t)!,
      switchTrack: Color.lerp(switchTrack, other.switchTrack, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentHover: Color.lerp(accentHover, other.accentHover, t)!,
      accentText: Color.lerp(accentText, other.accentText, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerText: Color.lerp(dangerText, other.dangerText, t)!,
      onDanger: Color.lerp(onDanger, other.onDanger, t)!,
      success: Color.lerp(success, other.success, t)!,
      successSoft: Color.lerp(successSoft, other.successSoft, t)!,
      info: Color.lerp(info, other.info, t)!,
      warnBg: Color.lerp(warnBg, other.warnBg, t)!,
      warnText: Color.lerp(warnText, other.warnText, t)!,
      warnBorder: Color.lerp(warnBorder, other.warnBorder, t)!,
      critBg: Color.lerp(critBg, other.critBg, t)!,
      critText: Color.lerp(critText, other.critText, t)!,
      critBorder: Color.lerp(critBorder, other.critBorder, t)!,
      focusRing: Color.lerp(focusRing, other.focusRing, t)!,
      scrim: Color.lerp(scrim, other.scrim, t)!,
    );
  }
}

extension AppTokensX on BuildContext {
  AppTokens get tokens => Theme.of(this).extension<AppTokens>()!;
}
