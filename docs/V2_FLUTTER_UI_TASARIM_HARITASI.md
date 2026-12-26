# V2 FLUTTER UI/UX TASARIM HARİTASI — Isı Kaybı & Tesisat Uygulaması

> **Durum:** Dalga 1 çıktısı — Flutter V2 UI/UX tasarım rehberi (bağlayıcı, salt okunur kod üzerinden).
> **Hedef uygulayıcı ve denetçiler:** `mazlum` (`v2/mobile/` uygulaması), `tester` (`127.0.0.1:5555` BlueStacks E2E), `Design Critic` (Dalga 2 ekran görüntüsü eleştirisi), `gardiyan` (final kalite kapısı).
> **Bağlayıcı kaynaklar:** `v2/specs/mermaid-diagram.svg`, `v2/specs/pasted-text.txt`, `v2/specs/pasted-text-2.txt`, `v2/docs/V2_DRIBBBLE_MOBILE_UI_TASARIM.md`, `v2/frontend/styles.css`, `v2/docs/V2_DALGA3C_TASARIM_TEKRAR_ELESTIRISI.md`.
> **Yüzey modu:** `Operate` (mühendislik hesap aracı; tarama hızı, sayısal kesinlik, durum dürüstlüğü ve erişilebilirlik süsten öndedir).

---

## 0. Özet: Hedef Kullanıcı, Tasarım Yönü ve Kırmızı Çizgiler

- **Hedef kullanıcı:** Sahada (390 dp telefon) ve ofiste/emülatörde (1600×900 BlueStacks / tablet) TS 825 / TS 2164 ısı kaybı, EN 442 radyatör ve tesisat hesabı yapan makina mühendisleri, tesisat ustaları/teknikerler, mimarlar ve taahhüt firmaları.
- **Karakter ve görsel dünya:** Sakin, keskin, teknik. Soğuk grafit yüzeyler, ince 1 dp kenarlıklar ve ısıyı temsil eden tek sıcak vurgu rengi (kor turuncusu).
- **Tekil vurgu anları:** (1) Hesap sonucu kartındaki büyük `tabularFigures` toplam ısı kaybı değeri, (2) 4 şüpheli ilçe (`Kahta`, `Bozcaada`, `Kuşadası`, `Yunak`) için kapatılamaz `.flag-panel` uyarı paneli.
- **Mutlak görsel yasaklar (`unslop` + `impeccable`):**
  - Bileşenlerde ham `Color(0x...)` veya hex yazımı YASAK; tüm renkler `Theme.of(context).colorScheme` ve `context.tokens` (`AppTokens`) üzerinden okunur.
  - Tonlar arası degrade (`LinearGradient` / `RadialGradient`), degrade metin, renkli glow, renkli gölge, neon kenarlık YASAK.
  - Yapısal ikon olarak emoji (`🔥 ⚙️ 🎨 🔔`) YASAK; tek çizgi ikon ailesi (`1.5 dp` çizgi kalınlığı, `20–24 dp` boyut) kullanılır.
  - Başlıklarda `FontWeight.w700`–`w900`, BÜYÜK HARF etiket, vurgu için italik, ünlem işareti (`!`) ve selamlama başlığı (`Hoş geldin!`) YASAK.
  - Sayıların tamamında (kW, kcal/h, °C, OTP haneleri, geri sayım, sayaçlar, tarih/saat) `fontFeatures: [FontFeature.tabularFigures()]` ZORUNLU.
  - Hitap dili tüm uygulamada tek tip **"sen"** (`projen`, `ekle`, `dene`, `doğrula`, `giriş yap`) olarak kilitlenir (Dalga 3C K-1 dersi).

---

## 1. Flutter `ThemeData` + `AppTokens` (`ThemeExtension`) Eşlemesi

### 1.1 Üç Katmanlı Tema Mimarisi ve `ThemeMode` Akışı

1. **Tema modları:** `ThemeMode.light`, `ThemeMode.dark`, `ThemeMode.system` (Profil → Ayarlar'dan 3'lü `SegmentedButton` ile seçilir).
2. **Açılışta yanıp sönme (FOUC) önleme:** Kullanıcı tercihi son bilinen değer olarak yerelde (`SharedPreferences`: `theme_preference`) önbelleklenir ve `runApp` öncesinde okunur. Oturum açılınca `/api/v2/auth/me` yanıtındaki `users.theme_preference` ile eşitlenir.
3. **Canlı güncelleme:** Profil → Ayarlar'da seçim yapıldığı anda `ThemeController` state'i güncellenir ve `PUT /api/v2/profile/settings` ile sunucuya yazılır. `ThemeMode.system` seçiliyken Android OS koyu/açık değişimi `MaterialApp.themeMode` üzerinden canlı yansır.
4. **Koyu tema derinlik kuralı:** Koyu temada kart yükseltmesi gölgeyle (`elevation > 0`) değil, `bg -> surface -> surface2` yüzey adımı + `1 dp` `border` ile verilir (`CardThemeData(elevation: 0)`).

### 1.2 Final 42/42 WCAG AA Semantic Token Tablosu (Birebir Korunacak)

Tüm değerler `v2/frontend/styles.css` final 42/42 WCAG AA matrisinden birebir aktarılmıştır. Değişiklik durumunda kontrast matrisi yeniden doğrulanmadan kabul edilmez.

| `AppTokens` Alanı | Light Hex | Light `Color` | Dark Hex | Dark `Color` | Kullanım |
|---|---|---|---|---|---|
| `bg` | `#F5F6F8` | `Color(0xFFF5F6F8)` | `#0F1115` | `Color(0xFF0F1115)` | `scaffoldBackgroundColor` |
| `surface` | `#FFFFFF` | `Color(0xFFFFFFFF)` | `#171A1F` | `Color(0xFF171A1F)` | Kart, AppBar, BottomSheet, NavigationBar |
| `surface2` | `#EDEFF2` | `Color(0xFFEDEFF2)` | `#1F232A` | `Color(0xFF1F232A)` | Koyu girdi zemini, hover/basma adımı, segment zemini |
| `surface3` | `#E7E9EE` | `Color(0xFFE7E9EE)` | `#232830` | `Color(0xFF232830)` | Skeleton yükleme dolgusu |
| `border` | `#DCE0E6` | `Color(0xFFDCE0E6)` | `#2B3038` | `Color(0xFF2B3038)` | Kart, liste ve ayraç 1 dp kenarlığı |
| `borderStrong` | `#C3C9D2` | `Color(0xFFC3C9D2)` | `#3C434D` | `Color(0xFF3C434D)` | İkincil buton, avatar ve sürükleme tutamacı |
| `controlBorder` | `#8A919C` | `Color(0xFF8A919C)` | `#5E6672` | `Color(0xFF5E6672)` | Form input, dropdown, arama ve OTP kutusu (≥3:1) |
| `switchTrack` | `#7C8490` | `Color(0xFF7C8490)` | `#5E6672` | `Color(0xFF5E6672)` | Kapalı Switch izi (≥3:1) |
| `textPrimary` | `#1A1D23` | `Color(0xFF1A1D23)` | `#F0F2F5` | `Color(0xFFF0F2F5)` | H1–H3 ve gövde metni |
| `textSecondary` | `#4B515B` | `Color(0xFF4B515B)` | `#BCC2CB` | `Color(0xFFBCC2CB)` | Alt başlık, ikincil satır |
| `textMuted` | `#5D6470` | `Color(0xFF5D6470)` | `#9BA3AE` | `Color(0xFF9BA3AE)` | Yer tutucu, zaman damgası, yardımcı not (≥4.5:1) |
| `accent` | `#C2410C` | `Color(0xFFC2410C)` | `#F46A2E` | `Color(0xFFF46A2E)` | Birincil buton zemini, aktif adım, aktif switch |
| `accentHover` | `#A83809` | `Color(0xFFA83809)` | `#E05A22` | `Color(0xFFE05A22)` | Birincil buton basılı/hover durumu |
| `accentText` | `#B03A0A` | `Color(0xFFB03A0A)` | `#FF9A66` | `Color(0xFFFF9A66)` | Vurgu linki, aktif sekme metni, seçili çip metni |
| `onAccent` | `#FFFFFF` | `Color(0xFFFFFFFF)` | `#1C0B02` | `Color(0xFF1C0B02)` | `accent` zemin üstündeki metin/ikon (≥4.5:1) |
| `accentSoft` | `rgba(194,65,12,0.10)` | `Color(0x1AC2410C)` | `rgba(255,138,80,0.14)` | `Color(0x24FF8A50)` | Seçili çip, araç ikonu ve aktif adım yumuşak zemini |
| `danger` | `#B3261E` | `Color(0xFFB3261E)` | `#C0342B` | `Color(0xFFC0342B)` | Yıkıcı onay butonu, bildirim rozeti (≥4.5:1) |
| `dangerText` | `#A3221B` | `Color(0xFFA3221B)` | `#FF9C94` | `Color(0xFFFF9C94)` | Hata metni, geçersiz alan kenarlığı, OTP kalan hak |
| `onDanger` | `#FFFFFF` | `Color(0xFFFFFFFF)` | `#FFFFFF` | `Color(0xFFFFFFFF)` | `danger` zemin üstündeki metin/ikon |
| `success` | `#176B3C` | `Color(0xFF176B3C)` | `#4CC38A` | `Color(0xFF4CC38A)` | Auto-save noktası, başarı rozeti metni/ikonu |
| `successSoft` | `rgba(23,107,60,0.10)` | `Color(0x1A176B3C)` | `rgba(76,195,138,0.14)` | `Color(0x244CC38A)` | Başarı rozeti zemini (çift vurgu yok) |
| `info` | `#1554B5` | `Color(0xFF1554B5)` | `#7EB3FF` | `Color(0xFF7EB3FF)` | Bilgi notu/ikonu |
| `warnBg` | `#FDF0DC` | `Color(0xFFFDF0DC)` | `#2B2113` | `Color(0xFF2B2113)` | `.flag-panel` ve mühendis sorumluluk bandı zemini |
| `warnText` | `#7A4A00` | `Color(0xFF7A4A00)` | `#F5C67B` | `Color(0xFFF5C67B)` | Uyarı paneli metni ve ikonu (≥4.5:1) |
| `warnBorder` | `#EBD5AE` | `Color(0xFFEBD5AE)` | `#4A3A1E` | `Color(0xFF4A3A1E)` | Uyarı paneli 1 dp kenarlığı |
| `critBg` | `#FCE8E6` | `Color(0xFFFCE8E6)` | `#2E1A17` | `Color(0xFF2E1A17)` | Kritik admin banner, hata kartı ve Hesabı Sil başlığı |
| `critText` | `#A3221B` | `Color(0xFFA3221B)` | `#FF9C94` | `Color(0xFFFF9C94)` | Kritik banner ve hata kartı metni (≥4.5:1) |
| `critBorder` | `#F2C1BC` | `Color(0xFFF2C1BC)` | `#5A2C26` | `Color(0xFF5A2C26)` | Kritik banner ve tehlike bölgesi kenarlığı |
| `focusRing` | `#C2410C` | `Color(0xFFC2410C)` | `#FF8A50` | `Color(0xFFFF8A50)` | Klavye/D-pad odak kenarlığı (2–3 dp, ≥3:1) |
| `scrim` | `rgba(15,17,21,0.48)` | `Color(0x7A0F1115)` | `rgba(0,0,0,0.60)` | `Color(0x99000000)` | Modal / BottomSheet arka plan perdesi |

### 1.3 Material 3 `ColorScheme` ve `ThemeData` Referans Eşlemesi

`mazlum` aşağıdaki eşlemeyi `lib/theme/app_theme.dart` ve `lib/theme/app_tokens.dart` dosyalarında doğrudan kullanır:

```dart
// lib/theme/app_tokens.dart — ThemeExtension sözleşmesi (ham hex yalnız burada yaşar)
@immutable
class AppTokens extends ThemeExtension<AppTokens> {
  const AppTokens({
    required this.bg, required this.surface, required this.surface2, required this.surface3,
    required this.border, required this.borderStrong, required this.controlBorder, required this.switchTrack,
    required this.textPrimary, required this.textSecondary, required this.textMuted,
    required this.accent, required this.accentHover, required this.accentText, required this.onAccent, required this.accentSoft,
    required this.danger, required this.dangerText, required this.onDanger,
    required this.success, required this.successSoft, required this.info,
    required this.warnBg, required this.warnText, required this.warnBorder,
    required this.critBg, required this.critText, required this.critBorder,
    required this.focusRing, required this.scrim,
  });

  final Color bg, surface, surface2, surface3;
  final Color border, borderStrong, controlBorder, switchTrack;
  final Color textPrimary, textSecondary, textMuted;
  final Color accent, accentHover, accentText, onAccent, accentSoft;
  final Color danger, dangerText, onDanger;
  final Color success, successSoft, info;
  final Color warnBg, warnText, warnBorder;
  final Color critBg, critText, critBorder;
  final Color focusRing, scrim;

  static const light = AppTokens(
    bg: Color(0xFFF5F6F8), surface: Color(0xFFFFFFFF), surface2: Color(0xFFEDEFF2), surface3: Color(0xFFE7E9EE),
    border: Color(0xFFDCE0E6), borderStrong: Color(0xFFC3C9D2), controlBorder: Color(0xFF8A919C), switchTrack: Color(0xFF7C8490),
    textPrimary: Color(0xFF1A1D23), textSecondary: Color(0xFF4B515B), textMuted: Color(0xFF5D6470),
    accent: Color(0xFFC2410C), accentHover: Color(0xFFA83809), accentText: Color(0xFFB03A0A), onAccent: Color(0xFFFFFFFF), accentSoft: Color(0x1AC2410C),
    danger: Color(0xFFB3261E), dangerText: Color(0xFFA3221B), onDanger: Color(0xFFFFFFFF),
    success: Color(0xFF176B3C), successSoft: Color(0x1A176B3C), info: Color(0xFF1554B5),
    warnBg: Color(0xFFFDF0DC), warnText: Color(0xFF7A4A00), warnBorder: Color(0xFFEBD5AE),
    critBg: Color(0xFFFCE8E6), critText: Color(0xFFA3221B), critBorder: Color(0xFFF2C1BC),
    focusRing: Color(0xFFC2410C), scrim: Color(0x7A0F1115),
  );

  static const dark = AppTokens(
    bg: Color(0xFF0F1115), surface: Color(0xFF171A1F), surface2: Color(0xFF1F232A), surface3: Color(0xFF232830),
    border: Color(0xFF2B3038), borderStrong: Color(0xFF3C434D), controlBorder: Color(0xFF5E6672), switchTrack: Color(0xFF5E6672),
    textPrimary: Color(0xFFF0F2F5), textSecondary: Color(0xFFBCC2CB), textMuted: Color(0xFF9BA3AE),
    accent: Color(0xFFF46A2E), accentHover: Color(0xFFE05A22), accentText: Color(0xFFFF9A66), onAccent: Color(0xFF1C0B02), accentSoft: Color(0x24FF8A50),
    danger: Color(0xFFC0342B), dangerText: Color(0xFFFF9C94), onDanger: Color(0xFFFFFFFF),
    success: Color(0xFF4CC38A), successSoft: Color(0x244CC38A), info: Color(0xFF7EB3FF),
    warnBg: Color(0xFF2B2113), warnText: Color(0xFFF5C67B), warnBorder: Color(0xFF4A3A1E),
    critBg: Color(0xFF2E1A17), critText: Color(0xFFFF9C94), critBorder: Color(0xFF5A2C26),
    focusRing: Color(0xFFFF8A50), scrim: Color(0x99000000),
  );
  // copyWith(...) ve lerp(covariant ThemeExtension<AppTokens>? other, double t) Color.lerp ile uygulanır.
}

extension AppTokensX on BuildContext {
  AppTokens get tokens => Theme.of(this).extension<AppTokens>()!;
}
```

**`ThemeData` temel ayarları (`buildTheme(AppTokens t, Brightness b)`):**
- `useMaterial3: true`, `brightness: b`, `scaffoldBackgroundColor: t.bg`, `extensions: [t]`
- `colorScheme`: `primary: t.accent`, `onPrimary: t.onAccent`, `secondary: t.accentText`, `onSecondary: t.onAccent`, `surface: t.surface`, `onSurface: t.textPrimary`, `surfaceContainerHighest: t.surface2`, `onSurfaceVariant: t.textSecondary`, `error: t.danger`, `onError: t.onDanger`, `outline: t.controlBorder`, `outlineVariant: t.border`, `scrim: t.scrim`
- `materialTapTargetSize: MaterialTapTargetSize.padded` (tüm Material kontrollerde ≥48×48 dp)
- `cardTheme`: `color: t.surface`, `elevation: 0`, `shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: t.border))`
- `inputDecorationTheme`: `filled: true`, `fillColor: b == Brightness.dark ? t.surface2 : t.surface`, `border`/`enabledBorder`: `1 dp t.controlBorder` + `radius 8`, `focusedBorder`: `2 dp t.focusRing`, `errorBorder`: `1.5 dp t.dangerText`, `hintStyle: TextStyle(color: t.textMuted)`
- `filledButtonTheme`: `minimumSize: Size(48, 48)`, `backgroundColor: t.accent`, `foregroundColor: t.onAccent`, `shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))`
- `outlinedButtonTheme`: `minimumSize: Size(48, 48)`, `side: BorderSide(color: t.borderStrong)`, `foregroundColor: t.textPrimary`, `shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))`
- `bottomSheetTheme`: `backgroundColor: t.surface`, `modalBarrierColor: t.scrim`, `shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16)))`

### 1.4 Tipografi, Ölçü ve Hareket Tokenları

- **Font ailesi:** `Inter` (yerel asset veya sistem sans-serif yedeği; harici ağ çağrısı yapılmaz, çevrimdışı çalışır).
- **Ağırlık sınırı:** Yalnız `FontWeight.w400`, `w500`, `w600`.
- **Sayısal biçim:** `const tabular = [FontFeature.tabularFigures()];` tüm sayısal `TextStyle` tanımlarına eklenir.

| Rol | `TextTheme` Karşılığı | Boyut / Satır | Ağırlık | Renk |
|---|---|---|---|---|
| Ekran başlığı (H1) | `headlineSmall` | `24 / 32 sp` | `w600` | `textPrimary` |
| Bölüm başlığı (H2) | `titleLarge` | `20 / 28 sp` | `w600` | `textPrimary` |
| Kart başlığı (H3) | `titleMedium` | `17 / 24 sp` | `w500` | `textPrimary` |
| Gövde | `bodyLarge` | `15 / 22 sp` | `w400` | `textPrimary` |
| İkincil metin | `bodyMedium` | `13 / 18 sp` | `w400` | `textSecondary` |
| Yardımcı / etiket | `bodySmall` | `12 / 16 sp` | `w400` | `textMuted` |
| Buton etiketi | `labelLarge` | `15 / 20 sp` | `w500` | `onAccent` / `textPrimary` |
| OTP hanesi | özel stil | `24 / 32 sp` | `w600` | `textPrimary` + `tabularFigures` |
| Hesap sonucu değeri | `headlineMedium` | `28 / 36 sp` | `w600` | `textPrimary` + `tabularFigures` |

- **Köşe yarıçapları (`AppRadii`):** `control = 8`, `card = 12`, `panel = 16`, `full = 999` (yalnız rozet ve sayaç).
- **Boşluk ızgarası (`AppSpacing`):** 4 dp katları (`4, 8, 12, 16, 20, 24, 32, 40, 48, 56`). Kartlar arası `12 dp`, bölümler arası `24 dp`, mobil sayfa kenarı `16 dp`, geniş ekran kenarı `24–32 dp`.
- **Hareket (`AppMotion`):** `instant = 80 ms`, `fast = 150 ms`, `base = 240 ms`, tek eğri `Cubic(0.2, 0, 0, 1)`. `MediaQuery.disableAnimationsOf(context) == true` iken tüm süreler `Duration.zero`, skeleton statik, OTP sarsıntısı kapalı.

---

## 2. 5 Aşamalı Flutter Ekran ve Navigasyon Haritası

### 2.1 SVG Akışına %100 Sadık Rota Ağacı (`GoRouter`)

`mermaid-diagram.svg` içindeki 24 düğümün sırası değiştirilemez, ekran çıkarılamaz, onaysız adım eklenemez.

```mermaid
flowchart TD
  START["/splash\n(Tema + /api/v2/auth/me)"] --> AUTH_CHK{"Aktif oturum?"}
  AUTH_CHK -- "Hayır (401)" --> LOGIN["/auth/login"]
  AUTH_CHK -- "Evet" --> ONB_CHK{"onboarding_completed?"}

  LOGIN -- "Kayıt Ol" --> REG["/auth/register\n(KVKK v1.0-2026-12)"]
  LOGIN -- "Google" --> OAUTH["Google OAuth2/OIDC\n(503 zarif mesaj)"]
  REG -- "Google" --> OAUTH
  REG -- "E-posta Kayıt" --> REG_OTP["/auth/otp?purpose=register_verify"]
  LOGIN -- "E-posta+Şifre (Doğrulanmamış)" --> REG_OTP
  LOGIN -- "E-posta+Şifre (Doğrulanmış)" --> LOGIN_OTP["/auth/otp?purpose=login_otp"]
  LOGIN -- "Şifremi Unuttum" --> FP_EMAIL["/auth/forgot-password\n(Nötr mesaj)"]
  FP_EMAIL --> FP_OTP["/auth/otp?purpose=password_reset"]
  FP_OTP --> FP_NEW["/auth/reset-password\n(Eski oturumlar iptal)"]
  FP_NEW -- "Ekran kapanır" --> LOGIN

  REG_OTP -- "Doğrulandı" --> ONB["/onboarding\n(3 zorunlu alan)"]
  OAUTH --> ONB_CHK
  LOGIN_OTP -- "Doğrulandı" --> ONB_CHK

  ONB_CHK -- "Hayır" --> ONB
  ONB -- "Kaydet + welcome mail" --> HOME["/home (MAIN)"]
  ONB_CHK -- "Evet" --> HOME

  HOME <--> NOTIF["Bildirim Merkezi\n(Sheet / Sağ Drawer)"]
  HOME --> CALC["/calc/:id\n(3 Adımlı Rust Sihirbazı)"]
  HOME --> TOOLS["/tools/:toolId\n(8 Hızlı Araç)"]
  HOME --> PROF["/profile\n(4 Bölüm)"]
  PROF -- "Çıkış / Hesap Sil / Tümünden Çıkış" --> LOGIN
  PROF -- "Destek Talebi" --> ADMIN["/admin (yalnız role=admin)"]
  ADMIN -- "Bildirim / Kritik Banner" --> NOTIF
```

### 2.2 Aşama Bazlı Rota ve Koruma (`redirect`) Tablosu

| Aşama | Rota | Ekran / Panel | Erişim ve Koruma Kuralı |
|---|---|---|---|
| **Açılış** | `/splash` | Tema yükleme + `/api/v2/auth/me` | Misafir girişi YASAK; 401 → `/auth/login` |
| **1. AUTH** | `/auth/login` | Giriş (Google + E-posta/Şifre + Şifremi Unuttum + Kayıt Ol) | Doğrulanmamış hesap kilitlenmez → `register_verify` OTP; doğrulanmış → `login_otp` |
| **1. AUTH** | `/auth/register` | Kayıt (Google + E-posta/Şifre + KVKK `v1.0-2026-12` onayı) | Onay kutusu işaretlenmeden "Kayıt Ol" pasif |
| **1. AUTH** | `/auth/otp` | Ortak 6 kutulu OTP (`purpose`: `register_verify` / `login_otp` / `password_reset`) | Tek bileşen; 600 sn TTL, max 5 deneme, 60 sn geri sayım |
| **1. AUTH** | `/auth/forgot-password` | E-posta girişi (nötr mesaj) | Hesap varlığı sızdırılmaz (enumeration koruması) |
| **1. AUTH** | `/auth/reset-password` | Yeni şifre oluşturma (tüm oturumlar iptal) | Kayıt sonrası ekran kapanır (`context.go('/auth/login')`) → Login + Login OTP |
| **2. ONBOARDING** | `/onboarding` | 3 zorunlu alan: İsim Soyisim, Kullanım (`Ticari`/`Bireysel`), 6 Meslek çipi | `onboarding_completed=false` iken `/home`, `/calc`, `/tools` engelli; Firma/MMO Sicil No YASAK |
| **3. MAIN** | `/home` | Proje listesi (arama, il filtresi, çoğalt, onaylı sil) veya temiz Empty State | Sahte proje YASAK; üst bar: Zil+Rozet, Admin (varsa), Profil Avatarı; altında Kritik Banner |
| **3. CALC** | `/calc/new`, `/calc/:id` | 3 Adımlı Rust Hesap Sihirbazı + `.flag-panel` + Auto-save + EN 442 BOM | Yalnız Rust `dart:ffi` / backend; kapatılamaz mühendis bandı + tek tıkla PDF/yazdır |
| **3. CALC** | `/tools`, `/tools/:id` | 8 Hızlı Araç (`11PK`/`22PKKP`/`33PKKPKP` radyatör kodları dahil) | `onboarding_completed=true` zorunlu; kapatılamaz mühendis bandı görünür |
| **3. NOTIF** | Bottom Sheet / Drawer | Bildirim Merkezi (okunmamış sol accent çizgisi + "Tümünü okundu işaretle") | Mobilde `showModalBottomSheet`, ≥1024 dp'de sağ `380 dp` yan panel |
| **4. PROFILE** | `/profile` | 1. Kişisel Bilgiler (3 alan), 2. Ayarlar (Tema/Şifre/Tüm çıkış/Bildirim/Hesabı Sil), 3. Rehber & Destek (`guide_content.json` + SSS + Destek formu), 4. Çıkış Yap | Hesabı Sil: `"HESABIMI SIL"` + şifre doğrulaması + CASCADE özeti |
| **5. ADMIN_SYS** | `/admin` | 4 sekme: Bildirimler & Kritik Banner, Özel E-posta (`admin_custom` opt-in), Destek Talepleri, Gönderim Logları | Yalnız `role == 'admin'`; admin olmayanda buton, rota ve derin link görünmez (`/home`'a yönlendirilir) |

### 2.3 Adaptif Yerleşim: `390 dp` Telefon vs `1600×900` BlueStacks (K-4, K-7, K-10 Önlemleri)

Flutter uygulamasında iki ana test yüzeyi vardır: **390×844 dp portre telefon** ve **1600×900 BlueStacks emülatörü** (yatay geniş tuval).

| Özellik | Telefon (`<600 dp`, ör. 390 dp) | Tablet (`600–1023 dp`) | BlueStacks / Geniş (`≥1024 dp`, ör. 1600×900) |
|---|---|---|---|
| **Ana gezinme** | Alt `NavigationBar` (4 sekme: Projeler, Yeni Hesap, Araçlar, Profil; yükseklik `56 dp` + `SafeArea`) | Alt `NavigationBar` veya kompakt `NavigationRail` | **Sol `NavigationRail`** (`220 dp` genişletilmiş, alt sekme çubuğu KALDIRILIR — K-10 önlemi) |
| **İçerik genişliği** | Tam genişlik, `16 dp` yatay kenar | `maxWidth: 720 dp`, `24 dp` kenar | `maxWidth: 1120 dp` ortalanır, `32 dp` kenar |
| **Proje listesi** | Tek kolon kart listesi | Tek kolon geniş | **2 kolonlu ızgara**; tek sayıda kayıt varsa son kart tam genişliğe (`2` kolon) yayılır (K-4 önlemi) |
| **8 Hızlı Araç** | 2 kolon (`GridView`) | 3 kolon | **4 kolon** (`GridView`, eşit kart yüksekliği) |
| **3 Adımlı Sihirbaz** | Tek kolon + üstte kompakt özet | Tek kolon | **2 kolon** (`Expanded(flex: 14)` form + `SizedBox(width: 24)` + `Expanded(flex: 10)` yapışkan özet + sorumluluk bandı) |
| **Yeni Hesap CTA** | Tam genişlik (`48 dp`) alt veya liste üstü | Tam genişlik | Arama/filtre satırının sağında hizalı (K-7 önlemi: orantısız 380 px kesilme yok) |
| **İkincil paneller** (Bildirim, Filtre, Silme, İlçe/Malzeme seçici) | `showModalBottomSheet` (`isScrollControlled: true`, üst köşe `16 dp`, `maxHeight: 0.88`, tutamaç `32×4 dp`) | `showModalBottomSheet` (`maxWidth: 560 dp`) | Sağdan `380 dp` yan drawer veya ortalanmış `maxWidth: 480 dp` dialog |
| **Auth / Onboarding kartı** | Tek kolon, `16 dp` kenar | Ortalanmış `maxWidth: 440 dp` kart | Ortalanmış `maxWidth: 440 dp` kart (`bg` zemin üzerinde `surface` kart + `border`) |

**Yatay taşma (`RenderFlex overflow`) sıfır kuralı:** Tüm satırlarda uzun metinler `Expanded`/`Flexible` içinde sarılır; proje adları tek satırda kesilmek yerine **`maxLines: 2, overflow: TextOverflow.ellipsis`** kullanır (K-3 önlemi).

---

## 3. Kritik Bileşen Şartnamesi

### 3.1 Ortak 6 Ayrı Kutulu OTP Bileşeni (`OtpCodeInput`)

Kayıt doğrulama (`register_verify`), giriş doğrulama (`login_otp`) ve şifre sıfırlama (`password_reset`) adımlarının tamamı **aynı bileşeni** kullanır; yalnızca başlık, alt metin ve gönderme etiketi `purpose` parametresiyle değişir.

- **Geometri:** 6 ayrı `TextField` kutusu; her biri hedef **`48×56 dp`** (`LayoutBuilder` ile dar ekranda min `44×56 dp`), kutular arası `8 dp` boşluk, köşe yarıçapı `8 dp`, kenarlık `1.5 dp controlBorder` (odakta `2 dp focusRing` + `accentSoft` zemin dokunuşu).
- **Rakam stili:** `24 sp`, `w600`, `textPrimary`, `fontFeatures: [FontFeature.tabularFigures()]`, `textAlign: TextAlign.center`.
- **Pano yapıştırma (`paste`):** Herhangi bir kutuya 2+ rakam yapıştırıldığında (`FilteringTextInputFormatter.digitsOnly` ile temizlenerek) ilk 6 rakam sırayla 6 kutuya dağıtılır ve odak 6. kutuya (veya dolan son kutuya) taşınır. Yapıştırma otomatik gönderim tetiklemez; kullanıcı "Doğrula" butonuyla onaylar.
- **Oto-odak ve Backspace:** 1 rakam girilince sonraki `FocusNode.requestFocus()`; boş kutuda `LogicalKeyboardKey.backspace` basılınca önceki kutuya dönüp son karakteri temizler (`KeyboardListener` + `FocusNode`).
- **60 sn geri sayım ve Tekrar Gönder:** `"Kod 59 sn içinde tekrar gönderilebilir"` (`tabularFigures`, `textMuted`, `Semantics(liveRegion: true)`). Sayaç `0` olunca `"Kodu Tekrar Gönder"` butonu aktifleşir. Sunucudan `429` + `Retry-After` gelirse sayaç gelen saniyeyle yeniden kilitlenir ve Snackbar ile bilgi verilir.
- **Kalan deneme ve 5. hata:** Sunucudan dönen `error.details.remaining_attempts` okunur; hatalı denemede `"Kalan deneme hakkı: N"` satırı (`dangerText`, `tabularFigures`) görünür. 5. hatalı denemede kod iptal edilir, kutular pasifleşir ve `"Kod geçersiz kaldı. Yeni kod isteyebilirsin."` durumu açılır (hesap kilitlenmez).
- **Hata animasyonu:** Yanlış kodda `120 ms` hafif yatay sarsıntı (`±4 dp`, `disableAnimations` iken kapalı) + `dangerText` kenarlık; girilen rakamlar silinmez.
- **Erişilebilirlik:** Dış kapsayıcı `Semantics(container: true, label: '6 haneli doğrulama kodu')`; her kutu `Semantics(label: '$i. hane')`, `keyboardType: TextInputType.number`, `autofillHints: [AutofillHints.oneTimeCode]`.

### 3.2 Şüpheli İlçe Uyarı Paneli (`.flag-panel` → `FlaggedDistrictPanel`)

4 şüpheli ilçede sessiz hesaplama YASAKTIR. İlçe seçici listesinde ve Sihirbaz Adım 1'de şu veriler birebir yansır:

| İlçe | Ek-2 Ham Değer (Üstü Çizili) | Önerilen Değer | Ek Seçenek / Rüzgarlı Durum |
|---|---|---|---|
| **Kahta** | `9R` (`+9,0 °C`) | **`−9,0 °C`** | `windy: true` (Rüzgarlı bölge) |
| **Bozcaada** | `−15,0 °C` | **`−3,0 °C`** | Kıyı alternatifi: `0,0 °C` · `suggested_windy_region: true` |
| **Kuşadası** | `−15,0 °C` | **`−3,0 °C`** | Kıyı alternatifi: `0,0 °C` · `suggested_windy_region: true` |
| **Yunak** | `−2,0 °C` | **`−12,0 °C`** | `windy: false` (Normal rüzgar) |

- **İlçe seçici satırı (P0-3 uyumu):** Şüpheli ilçede turuncu bayrak noktası (`8 dp` daire, `accent`) + üstü çizili ham değer (`TextDecoration.lineThrough`, `12 sp textMuted`) + altında `"Önerilen: −9,0 °C"` (`12 sp w600 warnText`, `tabularFigures`).
- **Panel yapısı:** `warnBg` zemin, `1 dp warnBorder`, `12 dp` köşe yarıçapı, `16 dp` iç boşluk. **Kapatma (`X`) butonu ve daraltma (`ExpansionTile`) YASAKTIR.**
- **Onaylı durum (K-5 önlemi — sahte buton yasak):**
  - **Onaysız hâl:** Kullanıcıya `"Önerilen değeri onayla (−3,0 °C)"`, (Bozcaada/Kuşadası'nda) `"Kıyı değerini kullan (0,0 °C)"` veya manuel sıcaklık girişi + rüzgarlı bölge `Switch` kontrolü sunulur. Onaylanmadan "Devam Et" / "Hesapla" engellenir.
  - **Onaylı hâl:** Tıklandığında iş yapmayan sahte buton ÇİZİLMEZ. Bunun yerine salt okunur durum satırı (`surface` zemin, `1 dp warnBorder`, `radius 8`, check ikonu + `"Değer onaylandı: −3,0 °C · Rüzgarlı"`, `tabularFigures`) ve sağında küçük ikincil `"Değiştir"` metin butonu (`>=48 dp` hit alanı) yer alır.
- **Erişilebilirlik (K-8 önlemi):** `Semantics(liveRegion: true)` tüm paneli değil, yalnızca uyarı başlığı+açıklamasını ve `"Kaydedilecek: …"` durum satırını sarar; içindeki buton ve switch'ler bağımsız odaklanabilir düğümlerdir.

### 3.3 Kapatılamaz Mühendis Sorumluluk Bandı (`EngineerDisclaimerBanner`)

- **Birebir metin (değiştirilemez):** `"Ön hesaplama sonucudur, nihai onay yetkili mühendisin sorumluluğundadır."`
- **Görünüm:** `warnBg` zemin, `1 dp warnBorder`, `12 dp` yarıçap, `12×14 dp` iç boşluk, solda `18 dp` bilgi/uyarı çizgi ikonu + `12 sp / 18 sp` `warnText` metin.
- **Kurallar:** Kapatma düğmesi yok, gizlenemez, Sihirbaz Adım 1–3'te, sonuç kartının altında, 8 hızlı aracın sonucunda ve PDF/HTML rapor çıktısında her zaman görünür. `Semantics(container: true, readOnly: true)`.

### 3.4 Dört Zorunlu Ekran Durumu

Veri yükleyen her ekran (Proje Listesi, Bildirim Merkezi, Hesap Özeti, Rehber, Admin sekmeleri) bu 4 durumu eksiksiz barındırır:

1. **Skeleton Loading (`AppSkeleton`):**
   - İçerikle birebir aynı kart/satır geometrisinde `surface3` dolgulu bloklar (`radius 6–12 dp`); veri gelince layout shift `0`.
   - `1400 ms` hafif opacity geçişi (`0.55 ↔ 1.0`), `disableAnimations` iken statik.
   - `<150 ms` süren hızlı yanıtlarda yanıp sönmeyi önlemek için gösterim 150 ms geciktirilir.
   - `ExcludeSemantics` ile dekoratif bloklar gizlenir, kapsayıcıda tekil `Semantics(label: 'Yükleniyor')`.
2. **Empty State (`AppEmptyState` — K-2 & K-6 önlemleri):**
   - Sahte/örnek proje YASAK.
   - Üst başlık alt satırında yinelenen cümle kullanılmaz; sayı dili kullanılır: **`"0 proje"`** (dolu hâlde `"3 kayıtlı proje"` ile aynı kalıp — K-2).
   - Boş kart içinde tekil başlık (`"Henüz kayıtlı projen yok"`), tek cümle açıklama (`"İlk projeni oluşturarak TS 825 ısı kaybı hesabına başla."`) ve tek birincil CTA (`"+ Yeni Hesap Başlat"`).
   - Teknik radyatör çizimi (kullanılırsa) tek nötr renk (`borderStrong`) ve en az `10 sp` okunabilir etiketlerle çizilir (K-6).
3. **Error State + Tekrar Dene (`AppErrorCard`):**
   - Yerel hata yerel kalır (AppBar, profil ve diğer sekmeler çalışır).
   - `critBg` zemin, `1 dp critBorder`, `critText` başlık ve açıklama + tam genişlik `"Tekrar Dene"` birincil butonu.
   - Teknik ayrıntı (HTTP 500, stack trace) kullanıcıya gösterilmez; `"Bağlantını kontrol edip tekrar dene."` gibi düz Türkçe metin kullanılır.
   - `401 Unauthorized` durumunda hata kartı değil, sessizce oturum temizlenip `/auth/login`'e yönlendirme yapılır.
4. **Snackbar / Toast (`AppToast`):**
   - `ScaffoldMessenger.of(context)..clearSnackBars()..showSnackBar(...)` ile aynı anda en fazla 1 adet görünür.
   - `SnackBarBehavior.floating`, alt çubuk üstünde güvenli boşluk, `surface` zemin + `1 dp border` + sol kenarda `3 dp` anlam çizgisi (`success` / `info` / `danger`), metin `textPrimary`.
   - Süre: bilgi/başarı `4000 ms`, hata `6000 ms`; kapatma veya `"Tekrar Dene"` aksiyonu `>=48 dp` dokunma hedefiyle.

---

## 4. Erişilebilirlik, Dokunma Hedefleri ve K-1..K-10 Önleme Özeti

### 4.1 Erişilebilirlik Kuralları (WCAG 2.2 AA + Android TalkBack)

1. **Dokunma hedefleri:** Tüm etkileşimli öğeler (butonlar, ikon butonlar, avatar, çipler, OTP kutuları, proje satırı eylemleri, metin linkleri, switch'ler) minimum **`44×44 dp`**, Android Material standardı olarak **`48×48 dp`** (`MaterialTapTargetSize.padded` ve `ConstrainedBox(minWidth: 48, minHeight: 48)`).
2. **Metin ölçekleme:** `MediaQuery.textScalerOf(context)` desteklenir; sabit `height` ile metin kesilmez (`minHeight` kullanılır), `200%` ölçekte formlar ve OTP kutuları kırılmaz.
3. **Semantik etiketler:** İkon butonların tamamında `tooltip` / `Semantics(label: ..., button: true)` zorunludur (örn. `"3 okunmamış bildirim"`, `"Şifreyi göster"`). Metin yanındaki dekoratif ikonlar `ExcludeSemantics` ile gizlenir.
4. **Renk tek başına gösterge değildir:** Okunmamış bildirim = sol accent çizgisi + kalın başlık; hata = ikon + metin + kenarlık; seçili çip = check ikonu + kenarlık + `accentSoft` zemin.
5. **Klavye ve odak yönetimi:** BlueStacks / fiziksel klavye için `FocusTraversalGroup` ile görsel sırayla Tab gezinmesi ve `focusRing` kenarlığı korunur; parola yöneticileri ve yapıştırma (OTP + şifre) kesinlikle engellenmez.

### 4.2 Web Dalga 3C Kozmetik Derslerinin (K-1..K-10) Flutter'da Baştan Önlenişi

| Kod | Web'de Yakalanan Sorun | Flutter V2 Önlemi (Baştan Uygulanacak) |
|---|---|---|
| **K-1** | "sen" / "siz" karışık hitap dili | Tüm UI metinlerinde tek tip **"sen"** (`projen`, `ekle`, `dene`, `doğrula`, `giriş yap`). |
| **K-2** | Boş durumda "Henüz kayıtlı projeniz yok" tekrarı | Başlık altı `"0 proje"`, boş kart başlığı tekil `"Henüz kayıtlı projen yok"`. |
| **K-3** | Proje adının 390 dp'de tek satırda kesilmesi | Proje başlığında `maxLines: 2, overflow: TextOverflow.ellipsis`. |
| **K-4** | Geniş ekranda 2 kolonlu listede boş sağ hücre | 2 kolonlu proje ızgarasında tek sayıda kayıt varsa son öğe tam genişliğe yayılır. |
| **K-5** | Onaylı `.flag-panel` içinde iş yapmayan sahte buton | Onaylı hâlde salt okunur durum satırı (`✓ Değer onaylandı: …`) + ikincil `"Değiştir"` linki. |
| **K-6** | Boş durum çiziminde 7.5–8 px okunmayan etiketler | Çizim etiketleri en az `10 sp` veya sade çizim (gereksiz küçük etiket yok). |
| **K-7** | Geniş ekranda CTA ile arama çubuğu genişlik uyumsuzluğu | `≥1024 dp` ekranda `"Yeni Hesap Başlat"` arama/filtre satırının sağına hizalanır. |
| **K-8** | `.flag-panel` tamamının `alert` canlı bölgesi olması | `Semantics(liveRegion: true)` yalnız uyarı metni ve `"Kaydedilecek"` özet satırına verilir. |
| **K-9** | Dokunmatik ekranda içerikten 8 px çalan kaydırma çubuğu | Flutter yerel kaydırma çubuğu (`Scrollbar` yalnız geniş ekranda ve bindirmeli) içerikten yer çalmaz. |
| **K-10** | Geniş ekranda (1280/1600 px) alt sekme çubuğu kalması | `≥1024 dp` (1600×900 BlueStacks) kırılımında alt çubuk kalkar, sol `NavigationRail` açılır. |

---

## 5. `Design Critic` Kabul Kontrol Listesi, Varsayımlar ve Test Noktaları

### 5.1 `Design Critic` (Dalga 2) Kabul Kontrol Listesi

- [ ] `v2/mobile/lib/` içinde `app_tokens.dart` dışında ham `Color(0x...)` veya `Colors.*` (şeffaf `Colors.transparent` hariç) YOK.
- [ ] Light, Dark ve System (`ThemeMode`) geçişleri 42/42 WCAG AA token değerleriyle birebir eşleşiyor.
- [ ] Degrade, glow, renkli gölge, emoji ikon, `w700+` başlık ve ünlem işareti `0`.
- [ ] Sayısal değerlerin tamamında `FontFeature.tabularFigures()` etkin.
- [ ] 5 aşamanın tüm ekranları (`AUTH` → `ONBOARDING` → `MAIN`+`CALC`+`NOTIF` → `PROFILE` → `ADMIN_SYS`) SVG sırasıyla mevcut; misafir girişi ve sahte proje `0`.
- [ ] Ortak 6 kutulu OTP bileşeni (`>=48×56 dp` / dar ekranda `>=44×56 dp`) paste, oto-odak, 60 sn geri sayım ve kalan deneme ile çalışıyor.
- [ ] 4 şüpheli ilçede (`.flag-panel`) üstü çizili ham değer + önerilen değer + rüzgarlı durum görünüyor; onaylı hâlde sahte buton yok (K-5).
- [ ] Kapatılamaz mühendis sorumluluk bandı birebir metinle tüm hesap/araç/rapor ekranlarında görünür.
- [ ] 4 zorunlu ekran durumu (`Skeleton`, `Empty` K-2 uyumlu, `Error+Tekrar Dene`, `Snackbar`) eksiksiz.
- [ ] `390 dp` telefon ve `1600×900` BlueStacks emülatör ekran görüntülerinde yatay taşma (`RenderFlex overflow`) `0`; dokunma hedefleri `>=44×44 dp` (hedef `48×48 dp`).

### 5.2 Varsayımlar ve Açık Noktalar

- **Kullanıcı testi durumu:** Bu belge salt okunur kaynak analiziyle hazırlanmıştır; gerçek son kullanıcılarla kullanılabilirlik testi henüz yapılmamıştır.
- **Logo ve illüstrasyon:** Resmi marka logosu henüz onaylanmadığı için uygulama adı tipografik wordmark (`w600`) + sade çizgi simge ile gösterilir; logo geldiğinde yalnız başlık bileşeni değişir.
- **Çevrimdışı font:** Harici Google Fonts ağ çağrısı yerine yerel `Inter` font varlığı veya platform sans-serif yedeği kullanılır (emülatör ve saha çevrimdışı kullanım kararlılığı için).

### 5.3 Test Edilmesi Gereken Noktalar (`tester` ve `Design Critic` Girdisi)

| # | Test Görevi | Başarı Ölçütü | Kontrol Edilecek Risk |
|---|---|---|---|
| 1 | 6 haneli OTP kodunu panodan 1. kutuya yapıştır | 6 kutuya dağılır, odak 6. kutuda durur, otomatik submit olmaz | Klavye/pano yapıştırmada rakamların tek kutuda birikmesi |
| 2 | Hatalı OTP'yi 5 kez gir + 60 sn geri sayımı bekle | Kalan deneme `4→3→2→1`, 5. denemede iptal, 60 sn bitince Tekrar Gönder aktif | Sayacın arka planda donması veya rakamların silinmesi |
| 3 | `Bozcaada` veya `Kahta` seçip `.flag-panel` onayla | Üstü çizili ham + önerilen görünür; onay sonrası sahte buton yerine durum satırı gelir | Kapatma butonu sızması veya rüzgarlı bilgisinin kaybolması |
| 4 | Açık / Koyu / Sistem tema değiştir ve uygulamayı yeniden başlat | FOUC olmadan seçili tema açılır, koyu temada kontrast ve kenarlıklar okunur | `surface` / `surface2` ayrımının kaybolması |
| 5 | `1600×900` BlueStacks ve `390 dp` dar görünümde tüm 5 aşamayı gez | `RenderFlex overflow` = 0; geniş ekranda sol `NavigationRail` ve 2 kolonlu düzen aktif | Alt sekme çubuğunun 1600×900'de kalması veya buton taşması |
| 6 | Android TalkBack / 200% yazı tipi ölçeği ile Login + Sihirbaz | Etiketler eksiksiz okunur, hiçbir kontrol kırpılmaz veya üst üste binmez | Sabit yükseklikli kart/butonlarda metin kesilmesi |

*Ön hesaplama sonucudur, nihai onay yetkili mühendisin sorumluluğundadır.*
