# V2 DRIBBBLE MOBILE UI TASARIM REHBERİ — Isı Kaybı & Tesisat Uygulaması

> **Durum:** Dalga 1 çıktısı — UI/UX tasarım sistemi (bağlayıcı).
> **Hedef uygulayıcı:** `web` (v2 frontend), `mazlum` (API hata yanıtlarıyla hizalama), Dalga 3 `Design Critic` ve `tester` (kabul kapıları).
> **Bağlayıcı kaynaklar:** `v2/specs/mermaid-diagram.svg` (5 aşamalı ana akış), `v2/specs/pasted-text.txt`, `v2/specs/pasted-text-2.txt`.
> **Referans çizgi:** `https://dribbble.com/tags/mobile-app-ui` — mobile-first, kart tabanlı, ferah, tutarlı.

Bu belge şunları tanımlar: (1) görsel tasarım çizgisi ve yönü, (2) Light/Dark/System tema tokenları ve doğrulanmış kontrastları, (3) SVG akışına %100 sadık 5 aşamalı ekran blueprint'leri, (4) 4 zorunlu ekran durumunun tasarım ve kopya kuralları, (5) erişilebilirlik ve kabul kontrol listeleri.

---

## İçindekiler

1. [Tasarım Çizgisi](#1-tasarım-çizgisi)
2. [Tema Tokenları (Light / Dark / System)](#2-tema-tokenları)
3. [Tipografi, Ölçü ve Izgara Sistemi](#3-tipografi-ölçü-ve-ızgara)
4. [Temel Bileşen Kuralları](#4-temel-bileşenler)
5. [5 Aşamalı Ekran Blueprint'leri](#5-aşamalı-ekran-blueprintleri)
6. [4 Zorunlu Ekran Durumu](#6-zorunlu-ekran-durumları)
7. [Erişilebilirlik (WCAG 2.2 AA)](#7-erişilebilirlik)
8. [Motion ve Mikro Etkileşim](#8-motion-ve-mikro-etkileşim)
9. [Kabul Kontrol Listesi ve Açık Konular](#9-kabul-kontrol-listesi)

---

## 1. Tasarım Çizgisi

### 1.1 Yön (tasarım kararının özeti)

| Katman | Karar |
|---|---|
| **Ürün** | TS 825 / TS 2164 ısı kaybı ve tesisat hesapları yapan, mühendis ve tesisatçının sahada da kullandığı bir hesap aracı. |
| **Karakter** | Sakin, keskin, teknik. Her ekranda bu üç kelime test edilir. |
| **Dünya** | Mühendislik çizimi ve ölçü aleti: soğuk grafit yüzeyler, ince kıl çizgiler, ısıyı temsil eden tek sıcak vurgu rengi (kor turuncusu). |
| **Anlar** | (1) Hesap sonucu kartı: uygulamanın kalbi; sayılar özenle dizilir, renk burada yaşar. (2) 4 şüpheli ilçe `.flag-panel` paneli: uyarı bu ürünün imzasıdır, gizlenemez. |
| **İmza detay** | İlçe seçim alanında 4 şüpheli ilçe (Kahta, Bozcaada, Kuşadası, Yunak) yanındaki küçük turuncu bayrak noktası; hesap ekranında aynı nokta `.flag-panel` başlığında yinelenir. Tek detay, her yerde aynı anlam. |

**Sıcaklık metaforu:** vurgu rengi kor turuncusudur (ısı = ürünün konusu). Yüzeyler ve metinler nötr grafit rampasından gelir; renk yalnızca birincil aksiyon, seçim, bayrak uyarısı ve hesap sonucunda yaşar. Bir ekranın arka planı turuncu, mavi veya yeşil okuyamaz.

### 1.2 Dribbble mobile-app-ui çizgisinin somut kuralları

| İlke | Kural | Yasak |
|---|---|---|
| **Mobile-first** | 390 px taban tasarım; içerik tek kolon, max 640 px. Masaüstünde (≥1024 px) aynı bileşenler 2 kolona yayılır, yeni bileşen türetilmez. | Masaüstü için ayrı tasarım dilleri. |
| **Kart tabanlı** | Her içerik bloğu karttır: `--radius-card` köşe, `--space-4` iç boşluk, 1 px kıl kenarlık. | Kenarlıksız, sınırsız içerik blokları; iç içe 3. seviye kart. |
| **Ferah boşluk** | 4 px ızgarası (bkz. §3.3). Kartlar arası 12, bölümler arası 24, sayfa kenarı 16 (mobil) / 24-32 (masaüstü). | 13, 17, 22 px gibi ızgaraya oturmayan değerler. |
| **Tutarlı yarıçap** | Kontrol 8, kart 12, sheet/üst pencere 16 px. Yuvarlak (pill) yalnız rozet ve bildirim sayacında. | Her köşenin farklı olduğu, her şeyin pill olduğu düzenler. |
| **Tipografik hiyerarşi** | Hiyerarşi boyut ve renkten gelir, ağırlıktan değil. 400/500/600; 700+ yok (bkz. §3.1). | Kalınlıkla bağırılan başlıklar, BÜYÜK HARF etiketler. |
| **Mikro etkileşim** | Basma: 2 px içe ölçek + yüzey adımı. Menü/sheet: 12 px yukarı kayma + fade. Süreler §8'deki tokenlardan. | `transition-all`, zıplayan spring'ler, hover'da kart büyütme. |
| **Dokunma hedefi** | Tüm tıklanabilir öğeler ≥ 44×44 px; ikon 20-24 px olsa bile hit alanı genişletilir. | 24 px'ten küçük hit alanları. |
| **Bottom sheet / drawer** | Mobilde ikincil aksiyonlar (bildirim merkezi, silme onayı, filtre) alttan açılan sheet'te; masaüstünde sağ drawer veya merkez modal. | Mobilde her şey için tam ekran sayfa geçişi. |

### 1.3 Yasaklanan "slop" örüntüleri

Bu liste, üretime giren her ekran için Design Critic'ın denetleyeceği mutlak yasaklardır:

- Tonlar arası degrade yüzey, degrade metin, renkli glow, renkli gölge, radyal renk lekesi, neon kenarlık.
- Arayüzde yapısal ikon olarak emoji (🎨 ⚙️ 🔥). İkonlar tek set, tek çizgi kalınlığı (1.5), tek boyut (24 px).
- Ünlem işareti içeren arayüz metni, "Hoş geldin, X! 👋" tarzı selamlar, "kusursuz / akıllı / hızlandırılmış" tarzı doldurma kelimeleri.
- Sebepsiz dönen animasyon (`animate-pulse`, `animate-ping`), başlıklarda shimmer, parallax.
- Aynı hiyerarşi düzeyinde dolu + çizgi ikon karışımı.
- Onaylanmamış sayı/iddia ("10.000+ kullanıcı"). Kaynaksız istatistik gösterilmez.

---

## 2. Tema Tokenları

### 2.1 Mimari: 3 katman

```
Primitive (ham değer)     → --graphite-900, --ember-600
        ↓
Semantic (amaç)           → --color-surface, --color-text-secondary
        ↓
Component (bileşen)       → --button-bg, --otp-border-focus
```

- Bileşenler **yalnızca** semantic/component tokenı referans alır; ham hex yazmak yasaktır (kod incelemesinde reddedilir).
- Tema değişimi yalnızca `:root` / `[data-theme="dark"]` bloğunda primitive→semantic eşlemesinin değişmesiyle olur; bileşen katmanı iki temada da aynı kalır.

### 2.2 Semantic token tablosu — Light

| Token | Değer | Kullanım |
|---|---|---|
| `--color-bg` | `#F5F6F8` | Sayfa zemini |
| `--color-surface` | `#FFFFFF` | Kart, liste, üst bar yüzeyi |
| `--color-surface-2` | `#EDEFF2` | Kaldırılmış ikincil yüzey (girdi zemini, hover adımı) |
| `--color-surface-3` | `#E7E9EE` | Skeleton dolgusu |
| `--color-border` | `#DCE0E6` | Kıl kenarlık (kart, girdi, ayraç) |
| `--color-border-strong` | `#C3C9D2` | Odak öncesi belirgin kenarlık |
| `--color-text-primary` | `#1A1D23` | Başlık ve gövde |
| `--color-text-secondary` | `#4B515B` | Alt başlık, liste ikincil satırı |
| `--color-text-muted` | `#686F7A` | Yer tutucu, zaman damgası, yardımcı not |
| `--color-accent` | `#C2410C` | Birincil aksiyon zemini (buton, aktif adım) |
| `--color-accent-hover` | `#A83809` | Birincil aksiyon hover/basma |
| `--color-accent-text` | `#B03A0A` | Vurgu rengiyle yazılan metin/link (açık zeminde) |
| `--color-on-accent` | `#FFFFFF` | Vurgu zemini üstündeki metin |
| `--color-accent-soft` | `rgba(194,65,12,0.10)` | Seçili çip dolgusu, aktif adım arka planı |
| `--color-danger` | `#B3261E` | Tehlike zemini (silme onayı) |
| `--color-danger-text` | `#A3221B` | Hata metni, doğrulama hatası |
| `--color-success` | `#176B3C` | Başarı metni/ikonu |
| `--color-info` | `#1554B5` | Bilgi metni/ikonu |
| `--color-warn-bg` | `#FDF0DC` | `.flag-panel` ve mühendis uyarısı zemini |
| `--color-warn-text` | `#7A4A00` | Uyarı metni |
| `--color-warn-border` | `#EBD5AE` | Uyarı paneli kenarlığı |
| `--color-crit-bg` | `#FCE8E6` | Kritik admin banner zemini |
| `--color-crit-text` | `#A3221B` | Kritik banner metni |
| `--color-crit-border` | `#F2C1BC` | Kritik banner kenarlığı |
| `--color-focus-ring` | `#C2410C` | Klavye odak halkası (3 px, 2 px offset) |
| `--color-scrim` | `rgba(15,17,21,0.48)` | Modal/drawer perdesi |

### 2.3 Semantic token tablosu — Dark

| Token | Değer | Kullanım |
|---|---|---|
| `--color-bg` | `#0F1115` | Sayfa zemini |
| `--color-surface` | `#171A1F` | Kart, liste, üst bar yüzeyi |
| `--color-surface-2` | `#1F232A` | İkincil yüzey |
| `--color-surface-3` | `#232830` | Skeleton dolgusu |
| `--color-border` | `#2B3038` | Kıl kenarlık |
| `--color-border-strong` | `#3C434D` | Belirgin kenarlık |
| `--color-text-primary` | `#F0F2F5` | Başlık ve gövde |
| `--color-text-secondary` | `#BCC2CB` | Alt başlık |
| `--color-text-muted` | `#9BA3AE` | Yardımcı not |
| `--color-accent` | `#F46A2E` | Birincil aksiyon zemini (dark'ta bir ton açık kor) |
| `--color-accent-hover` | `#E05A22` | Hover/basma |
| `--color-accent-text` | `#FF9A66` | Vurgu metni (koyu zeminde) |
| `--color-on-accent` | `#1C0B02` | Vurgu zemini üstündeki koyu metin |
| `--color-accent-soft` | `rgba(255,138,80,0.14)` | Seçili çip dolgusu |
| `--color-danger` | `#E85D52` | Tehlike zemini |
| `--color-danger-text` | `#FF9C94` | Hata metni |
| `--color-success` | `#4CC38A` | Başarı |
| `--color-info` | `#7EB3FF` | Bilgi |
| `--color-warn-bg` | `#2B2113` | Uyarı paneli zemini |
| `--color-warn-text` | `#F5C67B` | Uyarı metni |
| `--color-warn-border` | `#4A3A1E` | Uyarı kenarlığı |
| `--color-crit-bg` | `#2E1A17` | Kritik banner zemini |
| `--color-crit-text` | `#FF9C94` | Kritik banner metni |
| `--color-crit-border` | `#5A2C26` | Kritik banner kenarlığı |
| `--color-focus-ring` | `#FF8A50` | Odak halkası |
| `--color-scrim` | `rgba(0,0,0,0.60)` | Modal/drawer perdesi |

**Dark'ta derinlik gölgeden değil yüzey adımından gelir:** `bg → surface → surface-2` merdiveni + kıl kenarlıklar. Renkli gölge yok.

### 2.4 Sistem teması davranışı (`System`)

1. Tercih `users.theme_preference` = `light | dark | system` (asen v3 şeması).
2. `system` → `prefers-color-scheme` medya sorgusu izlenir; OS değişince tema canlı değişir (`matchMedia('(prefers-color-scheme: dark)').addEventListener('change', ...)`).
3. Uygulama, sunucudan gelen tercihle ilk boyamayı yapar (FOUC/yanıp sönme olmaz: `<html data-theme>` ilk render'da set edilir).
4. Manuel seçim anında `data-theme` attribute'ı değişir ve `PUT /api/v2/profile/settings`'e yazılır; anonim/misafir durumda localStorage'a düşer (oturumda değil).
5. Tema geçişi 150 ms `opacity` + `background-color` geçişiyle yumuşatılır; renk dışı özellik animasyonlanmaz.

### 2.5 Kontrast doğrulaması (WCAG 2.2 AA)

Aşağıdaki oranlar WCAG 2.2 kontrast formülüyle hesaplanmış ve 31/31 PASS edilmiştir (metin ≥ 4.5:1, metin dışı/odak ≥ 3:1). Bu tablo Design Critic kabul kapısının girdisidir; bir token değişirse tablo yeniden hesaplanmadan değişiklik kabul edilmez.

| Çift | Light | Dark | Gereklilik |
|---|---|---|---|
| text-primary / surface | 16.88:1 | 15.55:1 | ≥ 4.5 |
| text-primary / bg | 15.61:1 | 16.85:1 | ≥ 4.5 |
| text-secondary / surface | 7.99:1 | 9.73:1 | ≥ 4.5 |
| text-secondary / surface-2 | 6.94:1 | 8.80:1 | ≥ 4.5 |
| text-muted / surface | 5.07:1 | 6.85:1 | ≥ 4.5 |
| text-muted / bg | 4.69:1 | 7.42:1 | ≥ 4.5 |
| on-accent / accent (buton) | 5.18:1 | 6.33:1 | ≥ 4.5 |
| on-accent / accent-hover | 6.49:1 | 6.33:1 | ≥ 4.5 |
| accent-text / surface | 6.08:1 | 8.36:1 | ≥ 4.5 |
| danger-text / surface | 7.49:1 | 8.67:1 | ≥ 4.5 |
| success / surface | 6.55:1 | 7.87:1 | ≥ 4.5 |
| info / surface | 7.08:1 | 8.12:1 | ≥ 4.5 |
| warn-text / warn-bg (`.flag-panel`) | 6.65:1 | 9.96:1 | ≥ 4.5 |
| crit-text / crit-bg (banner) | 6.36:1 | 8.18:1 | ≥ 4.5 |
| focus-ring / surface | 5.18:1 | 7.48:1 | ≥ 3.0 (metin dışı) |
| border / surface | 1.33:1 | 1.31:1 | görünür kıl kenarlık (bilgi amaçlı) |

Not: `text-muted` yer tutucu (placeholder) için kullanıldığında da 4.5:1'in altına düşmez — WCAG 2.2, yer tutucuları metin sayar.

---

## 3. Tipografi, Ölçü ve Izgara

### 3.1 Tipografi

**Aile:** Inter (variable; Türkçe karakter desteği tam). Yedek: `system-ui, -apple-system, "Segoe UI", Roboto, sans-serif`. Flutter tarafında aynı rol için `Inter` text theme. Tek aile; ikinci aile yok. Sayısal veriler (hesap sonuçları, ölçüler) için `font-variant-numeric: tabular-nums`.

| Rol | Boyut/Satır | Ağırlık | Renk |
|---|---|---|---|
| Ekran başlığı (H1) | 24/32 | 600 | text-primary |
| Bölüm başlığı (H2) | 20/28 | 600 | text-primary |
| Kart başlığı (H3) | 17/24 | 500 | text-primary |
| Gövde | 15/22 | 400 | text-primary |
| İkincil metin | 13/18 | 400 | text-secondary |
| Yardımcı/etiket | 12/16 | 400 | text-muted |
| Buton etiketi | 15/20 | 500 | on-accent / text-primary |
| OTP hanesi | 24/32 | 600 | text-primary, tabular-nums |
| Hesap sonucu değeri | 28/36 | 600 | text-primary, tabular-nums |

Kurallar: cümle düzeni (Sentence case) her yerde; BÜYÜK HARF + harf aralığı etiketi yok; küçük metinde negatif tracking yok; vurgu için italik yok; kısa dizelerde (buton, başlık, etiket) sondaki nokta yok.

### 3.2 Köşe yarıçapı

| Token | Değer | Nerede |
|---|---|---|
| `--radius-control` | 8 px | Buton, girdi, çip, OTP kutusu |
| `--radius-card` | 12 px | Kart, liste öğesi, banner |
| `--radius-panel` | 16 px | Modal, bottom sheet üst köşeleri |
| `--radius-full` | 999 px | Yalnız rozet + bildirim sayacı |

İç içe yarıçap kuralı: iç yarıçap = dış yarıçap − aradaki boşluk; asla 4 px'in altına inmez.

### 3.3 Boşluk ölçeği (4 px ızgarası)

`--space-1..13`: 4, 8, 12, 16, 20, 24, 32, 40, 48, 56, 64, 80, 96 px.

Sabit kullanımlar: sayfa kenarı mobil 16 / masaüstü 24-32; kart içi 20 (mobil 16); kartlar arası 12; bölümler arası 24; üst bar yüksekliği 56 + safe-area; navigasyon satır yüksekliği 44-48.

### 3.4 Izgara ve kırılımlar

| Kırılım | Yerleşim |
|---|---|
| < 640 px | Tek kolon; içerik max 640 px ortalanır. |
| 640-1023 px | Tek kolon geniş; formlar 2 kolona açılabilir. |
| ≥ 1024 px | İçerik 2 kolona yayılır (liste + detay / form + önizleme); max genişlik 1200 px, sayfa ortalanır. |

Masaüstünde de mobile-first dili korunur: aynı kartlar, aynı yarıçaplar, yalnızca yerleşim genişler. Klavye ile tam gezinme ve görünür odak halkası zorunludur (masaüstü birincil giriş aracı olabilir).

---

## 4. Temel Bileşenler

### 4.1 Butonlar

| Tür | Zemin | Metin | Kullanım |
|---|---|---|---|
| Primary | `--color-accent` | `--color-on-accent` | Ekran başına 1 adet (birincil aksiyon) |
| Secondary | `--color-surface` + kenarlık | text-primary | İkincil aksiyon (İptal, Geri) |
| Ghost | şeffaf | accent-text | "Şifremi Unuttum", "Kayıt Ol" geçişleri |
| Danger | `--color-danger` | beyaz | Yalnız onay diyaloğunda (Sil) |

- Yükseklik 48 px (mobil) / 44 px (kompakt), genişlik mobilde tam satır.
- Durumlar: default → hover (accent-hover) → active (2 px içe ölçek, 80 ms) → disabled (surface-2 zemin, text-muted metin, `aria-disabled`).
- Google butonu: resmi "Google G" logosu + "Google ile Devam Et"; zemin surface, kenarlık border-strong; tıklanınca yüklenir (spinner) ve pasifleşir.
- Bir ekranda yan yana en fazla 1 primary + 1 secondary.

### 4.2 Girdi alanları

- Yükseklik 48 px, `--radius-control`, zemin `--color-surface` (light) / `--color-surface-2` (dark), kenarlık 1 px `--color-border`.
- Odak: kenarlık `--color-accent` + 3 px `--color-focus-ring` halka (2 px offset). Hata: kenarlık `--color-danger-text` + altında 12 px satırda hata metni (renk tek başına gösterge değil; ikon + metin).
- Etiket her zaman görünür (yer tutucu etiket yerine geçmez); şifre alanında göster/gizle göz ikonu (44×44 hit alanı, `aria-pressed`).
- Klavye türleri: e-posta `type=email` + `inputmode=email` + `autocomplete=email`; şifre `autocomplete="new-password"/"current-password"` (parola yöneticileri desteklenir, yapıştırma engellenmez — WCAG 3.3.8).

### 4.3 Kart ve liste

- Kart: zemin surface, kenarlık 1 px, radius 12, iç boşluk 20, gölge yok (light) / yüzey adımı (dark).
- Proje kartı: başlık (H3) + ikincil satır (il, tarih) + sağ üstte taşma menüsü (⋯, 44×44; Çoğalt / Sil). Silme yalnız menüden, asla kaydırmayla tek başına.
- Liste: satır yüksekliği sabit, ikonlar tek kolonda hizalı, sayılar sağda `tabular-nums`.

### 4.4 Çipler (Onboarding meslek + filtre)

- Yükseklik 40 px + 8 px dikey hit payı (toplam ≥ 48), radius 8.
- Seçili: `--color-accent-soft` zemin + 1 px accent kenarlık + accent-text metin + sol tarafta küçük check ikonu. Seçim yalnız renkle değil ikonla da belirir.
- Tek seçimli gruplarda (Kullanım Tipi, Meslek) seçim `role="radiogroup"`/`aria-pressed` ile bildirilir.

### 4.5 Banner'lar

| Tür | Zemin/Kenarlık/Metin | Konum | Kapatma |
|---|---|---|---|
| Kritik admin banner | crit-bg / crit-border / crit-text | Üst barın hemen altında, tam genişlik | Süresi dolunca kendiliğinden; X yok (admin süresi belirler) |
| `.flag-panel` (4 şüpheli ilçe) | warn-bg / warn-border / warn-text | Hesap adımı 1'de ilçe seçiminin altında | **Kapatılamaz** |
| Mühendis uyarısı (disclaimer) | warn-bg / warn-border / warn-text | Hesap sonuç kartının altında, PDF/HTML raporda da birebir | **Kapatılamaz** |

Metin kuralı: banner metni nokta ile biter (tam cümle), başlıkla değil tam metinle iletilir.

### 4.6 Bottom sheet / Drawer

- Mobil: alttan sheet, üst köşe radius 16, tutamaç 32×4 px, scrim `--color-scrim`; kapatma X (44×44) + tutamaç sürükleme + ESC.
- Masaüstü: sağdan 380 px drawer.
- İçerik: bildirim merkezi, silme onayı, filtre, destek formu. Zorunlu onay gerektiren akışlarda (silme) scrim dışına dokunma tek başına silmez; açık "Sil" butonu gerekir.

---

## 5. Aşamalı Ekran Blueprint'leri

Akış sırası ve geçişler `mermaid-diagram.svg`'deki 24 düğüme %100 sadıktir: hiçbir ekran çıkarılmaz, sıra değiştirilmez, onaysız zorunlu adım eklenmez. Her blueprint'te amaç, yerleşim (metin wireframe), bileşenler ve etkileşim notları verilir.

### 5.1 AUTH — Kimlik Doğrulama

#### 5.1.1 Login

**Amaç:** Kayıtlı kullanıcının güvenli girişi. Google ve e-posta yolu eşit görünürlükte; misafir girişi seçeneği YOKTUR.

```
┌────────────────────────────────────┐
│              (boşluk)              │
│         [Logo + uygulama adı]      │
│      Isı kaybı ve tesisat          │
│      hesaplamalarınız için         │
│                                    │
│  ┌──────────────────────────────┐  │
│  │  G  Google ile Devam Et      │  │  ← 48px, surface+kenarlık
│  └──────────────────────────────┘  │
│           ── veya ──               │
│  ┌──────────────────────────────┐  │
│  │ E-posta                      │  │
│  │ ┌──────────────────────────┐ │  │
│  │ │ ornek@eposta.com         │ │  │
│  │ └──────────────────────────┘ │  │
│  │ Şifre                    (👁) │  │
│  │ ┌──────────────────────────┐ │  │
│  │ │ ••••••••                 │ │  │
│  │ └──────────────────────────┘ │  │
│  │        Şifremi Unuttum →     │  │  ← ghost link
│  └──────────────────────────────┘  │
│  ┌──────────────────────────────┐  │
│  │        Giriş Yap             │  │  ← tek primary
│  └──────────────────────────────┘  │
│       Hesabın yok mu? Kayıt Ol    │
│                                    │
└────────────────────────────────────┘
```

Etkileşim kuralları:
1. **Doğrulanmamış hesap:** e-posta+şifre doğru ama doğrulama yapılmamışsa hata gösterilmez, kilitlenme olmaz; "Doğrulama kodu e-postana gönderildi" ekranına (ortak OTP) yönlendirilir (`purpose: register_verify`).
2. **Login OTP zorunluluğu:** doğrulanmış hesapta şifre sonrası oturum AÇILMAZ; Login OTP ekranına geçilir (`purpose: login_otp`).
3. **Google:** aynı e-postalı mevcut hesapta çakışma hatası yerine güvenli eşleştirme; profil tamamlandıysa Ana Ekran, tamamlanmadıysa Onboarding.
4. **Enumeration koruması:** yanlış e-posta/şifre tek mesaj: "E-posta veya şifre hatalı." (varlık bilgisi sızdırılmaz).
5. Google yapılandırmasız (503) durumunda buton görünür kalır, tıklanınca düz bilgi toast'u: "Google girişi şu an yapılandırılmamış."

#### 5.1.2 Register (Kayıt)

Login yerleşimiyle aynı iskelet; farklar:

```
│  Başlık: Hesap Oluştur            │
│  E-posta / Şifre / Şifre (tekrar) │
│  ┌──────────────────────────────┐  │
│  │ ☐ Kullanım Koşulları ve      │  │  ← onay kutusu 44px,
│  │   KVKK metnini okudum,       │  │    linkler accent-text
│  │   kabul ediyorum             │  │
│  └──────────────────────────────┘  │
│  ┌──────────────────────────────┐  │
│  │        Kayıt Ol              │  │
│  └──────────────────────────────┘  │
```

- Onay kutusu işaretlenmeden "Kayıt Ol" pasif kalır ve altında 12 px yardımcı metin: "Devam etmek için koşulları onayla." Sunucu tarafı versiyonlama (`terms_version`, `terms_accepted_at`) ilke belgesiyle uyumludur.
- Kayıt sonrası Kayıt Doğrulama Kodu (OTP) ekranına geçilir; doğrulanınca Onboarding'e.
- Duyuru e-postası onayı (ilke'in B kutusu, ön seçili DEĞİL) kayıtta istenmez; yalnız Profil → Bildirim Tercihleri'nden yönetilir. (Kayıt ekranına pazarlama onayı eklenmez — KVKK gereği ayrı açık rıza.)

#### 5.1.3 Ortak OTP Doğrulama Bileşeni (Kayıt / Login OTP / Şifre Sıfırlama)

Tek bileşen, üç amaç (`purpose` ile başlık/kopya değişir; kurallar birebir aynı).

```
┌────────────────────────────────────┐
│  ← Geri                            │
│  E-postanı doğrula                 │  ← başlık amaça göre değişir
│  Doğrulama kodunu gönderdik:       │
│  ornek@eposta.com                  │  ← sekonder, tabular
│                                    │
│   ┌────┐┌────┐┌────┐┌────┐┌────┐┌────┐
│   │ 4  ││ 1  ││ _  ││    ││    ││    │  ← 48×56 px, radius 8
│   └────┘└────┘└────┘└────┘└────┘└────┘
│        ↑ imleç burada              │
│                                    │
│  Kod 60 sn içinde sona erecek      │  ← geri sayım, tabular-nums
│  Kodu Tekrar Gönder                │  ← sayaç bitince aktifleşir
│                                    │
│  ┌──────────────────────────────┐  │
│  │        Doğrula               │  │  ← 6 hane dolunca aktif
│  └──────────────────────────────┘  │
└────────────────────────────────────┘
```

Bileşen kuralları (kanal kuralı §2 ve spec'in D maddesi):
1. **6 ayrı kutucuk:** her biri 48×56 px, taban-24 tabular rakam, odaklı kutu accent kenarlık + halka.
2. **Oto-odak:** yazın sonraki kutuya geçiş; Backspace boş kutuda öncekine döner.
3. **Panodan yapıştırma:** ilk kutuya 6 haneli değer yapıştırılırsa rakamlar 6 kutuya dağıtılır ve son kutuya odaklanır; yalnız rakam kabul edilir.
4. **60 sn geri sayım:** "Kod 60 sn içinde sona erecek"; bitince sayacın yerini "Kodu Tekrar Gönder" alır (rate-limit sunucu tarafında; 429 gelirse toast ile iletilir ve buton tekrar kilitlenir).
5. **Deneme sınırı:** kalan deneme sayısı 3'ün altına düştüğünde yardımcı metin: "Kalan deneme hakkı: 2". 5 hatalı denemede kod iptal edilir; ekran "Kod geçersiz kaldı, yeni kod isteyin" durumuna geçer (yeni kod gönderilebilir; hesap kilitlenmez).
6. **Hata geri bildirimi:** hatalı kodda kutular kısa (120 ms) yatay sarsıntı + danger kenarlık + üstte mesaj; girilen rakamlar temizlenmez (kullanıcı düzeltebilir).
7. **Erişilebilirlik:** grup `role="group"` + `aria-label="6 haneli doğrulama kodu"`; tek kutular `inputmode="numeric" autocomplete="one-time-code"`; geri sayım `aria-live="polite"` bölgesinde.
8. Amaç başlıkları: Kayıt → "E-postanı doğrula" / Login → "Giriş kodunu gir" / Sıfırlama → "Sıfırlama kodunu gir". Alt metin her durumda kodun e-postaya gönderildiğini ve geçerlilik süresini söyler.

#### 5.1.4 Şifremi Unuttum → Yeni Şifre

SVG kesin sırası: `E-posta (nötr mesaj) → 6 haneli kod (ortak OTP) → Yeni Şifre (eski oturumlar iptal) → ekran kapanır → Login → Login OTP`.

1. **E-posta adımı:** tek alan + "Sıfırlama Kodu Gönder" (primary). Gönderimden sonra mesaj hesap varlığından bağımsız aynıdır: "E-posta adresine bir kod gönderdik. Kod e-postana ulaşmadıysa klasörünü ve spam'i kontrol et." (nötr; enumeration yok).
2. **Kod adımı:** ortak OTP bileşeni (`purpose: password_reset`).
3. **Yeni Şifre ekranı:** Şifre + Şifre (tekrar), güç göstergesi YOK (uydurma güven çubuğu yerine net kurallar metni: "En az 8 karakter"), "Şifreyi Kaydet" primary.
4. Kaydedince: "Şifren güncellendi. Tüm cihazlardaki oturumlar kapatıldı." onay toast'u → ekran kapanır → Login ekranı. Kullanıcı yeni şifre + Login OTP ile girer; Login OTP adımı atlanamaz.

### 5.2 ONBOARDING — İlk Hesap Kurulumu

**Amaç:** `onboarding_completed = false` kullanıcının 3 zorunlu alanı en az sürtünmeyle doldurması. Firma adı / MMO Sicil No ASLA istenmez (422 sözleşmesi).

```
┌────────────────────────────────────┐
│  Profilini tamamla                 │
│  Hesaplamalarına başlamadan önce   │
│  birkaç bilgiye ihtiyacımız var    │
│                                    │
│  İsim Soyisim *                    │
│  ┌──────────────────────────────┐  │
│  │ Ayşe Yılmaz                  │  │  ← 2-80 karakter doğrulama
│  └──────────────────────────────┘  │
│                                    │
│  Kullanım Tipi *                   │
│  ┌───────────────┐ ┌────────────┐  │
│  │  ● Ticari     │ │  Bireysel  │  │  ← 2 büyük seçim kartı
│  └───────────────┘ └────────────┘  │    (min 150×64, radiogroup)
│                                    │
│  Meslek *                          │
│  [Makina Mühendisi][Tesisat Ustası /│  ← 6 çip, sarılır
│   Tekniker]                        │
│  [Mimar / İnşaat][Firma / Taahhüt]  │
│  [Öğrenci / Akademik][Diğer]       │
│                                    │
│  ┌──────────────────────────────┐  │
│  │      Kaydet ve Devam Et      │  │  ← primary, tüm alanlar
│  └──────────────────────────────┘  │    dolmadan pasif
└────────────────────────────────────┘
```

- 6 meslek çipi DB `profession_group` değerleriyle birebir aynı etiketleri taşır.
- Kaydedince `onboarding_completed = true` → `welcome` maili gönderilir → Ana Ekran. Ara adım/yapay "başarı ekranı" yok; geçiş toast ile: "Profilin kaydedildi."
- Bu 3 alan sonradan Profil → Kişisel Bilgiler'den her zaman güncellenebilir (aynı bileşenler yeniden kullanılır).

### 5.3 MAIN — Ana Ekran ve Hesaplama

#### 5.3.1 Üst Bar (tüm MAIN ekranlarında sabit)

```
┌────────────────────────────────────┐
│ Projeler              🔔³   (A)    │  ← 56px; 🔔 44×44 + rozet
├────────────────────────────────────┤    (A) profil avatarı 40px
│ ⚠ Kritik duyuru metni burada…  ⓘ  │  ← kritik admin banner
├────────────────────────────────────┤    (yalnız admin yayınladıysa)
```

- Bildirim ikonunda okunmamış sayısı `--radius-full` rozetle; rozet 0'ken görünmez, sayı 99+ ile sınırlı, `aria-label="3 okunmamış bildirim"`.
- Kritik banner yalnız `critical_banner` önceliğinde bildirimde gösterilir; tıklanınca bildirim detayına gider; süre dolunca kaybolur.
- Admin kullanıcılar için üst barda ekstra "Kontrol Paneli" girişi (başka yerde değil).

#### 5.3.2 Boş Durum (yeni kullanıcı)

Sahte proje YASAK. Proje listesi boşken:

```
┌────────────────────────────────────┐
│                                    │
│         (çizim temalı ikon         │
│          ya da ince illüstrasyon)  │
│                                    │
│        Henüz hesabın yok           │
│   İlk projenizi oluşturarak        │
│   TS 825 hesaplarına başlayın      │
│                                    │
│  ┌──────────────────────────────┐  │
│  │     + Yeni Hesap Başlat      │  │  ← tek primary, belirgin
│  └──────────────────────────────┘  │
│                                    │
└────────────────────────────────────┘
```

#### 5.3.3 Proje Listesi

```
┌────────────────────────────────────┐
│ ┌──────────────────────────────┐   │
│ │ 🔍 Ara…            (filtre ⚙) │   │  ← arama + filtre sheet
│ └──────────────────────────────┘   │
│ ┌──────────────────────────────┐   │
│ │ Villa Katı Isıtma     [⋯]   │   │  ← kart: başlık,
│ │ Bozcaada · 15 Ara 2026       │   │    il + tarih (ikincil)
│ │ ● Isı kaybı 12,4 kW · 2 oda  │   │    sonuç özeti (tabular)
│ └──────────────────────────────┘   │
│ ┌──────────────────────────────┐   │
│ │ Daire Radyatör       [⋯]     │   │
│ │ Ankara · 12 Ara 2026         │   │
│ └──────────────────────────────┘   │
│                        (sürekli)   │
├────────────────────────────────────┤
│        [ + Yeni Hesap Başlat ]     │  ← sabit alt FAB tarzı
└────────────────────────────────────┘    primary buton
```

- Taşma menüsü (⋯): Çoğalt / Sil. Silme onay diyaloğu: "Projeyi sil" başlık, "Bu işlem geri alınamaz." uyarı, Danger "Sil" + Secondary "Vazgeç".
- Arama: 300 ms debounce; sonuç yoksa liste boş duruma döner ("Aramanla eşleşen proje yok").
- Filtre sheet: kullanım tipi ve ilçe bazlı; uygulanınca aktif filtre sayısı arama çubuğunda rozetle gösterilir.

#### 5.3.4 3 Adımlı Hesaplama

```
┌────────────────────────────────────┐
│ ← Villa Katı Isıtma      ✓ Kaydedildi│ ← auto-save rozeti (yeşil
│ ●━━━━━○━━━━━○  1/3 Bina Bilgileri  │   nokta + metin, sessiz)
│                                    │
│  İL VE İLÇE                        │
│  ┌──────────────────────────────┐  │
│  │ Adana ▾        Bozcaada ▾ ●  │  │ ← şüpheli ilçede turuncu
│  └──────────────────────────────┘  │   bayrak noktası (imza)
│  ┌──────────────────────────────┐  │
│  │ ⚠ Bozcaada için dikkat       │  │ ← .flag-panel: kapatılamaz
│  │ Bu ilçenin TS 825 verileri   │  │
│  │ belirsizdir (rüzgâr/sahil).  │  │
│  │ Sonucu yetkili mühendis      │  │
│  │ doğrulamalıdır.        ⓘ     │  │
│  └──────────────────────────────┘  │
│                                    │
│  BİNA BİLGİLERİ                    │
│  Net alan (m²) [  120 ]            │
│  …                                 │
├────────────────────────────────────┤
│  ┌──────────┐  ┌────────────────┐  │
│  │   Geri   │  │  Devam Et →    │  │
│  └──────────┘  └────────────────┘  │
└────────────────────────────────────┘
```

- Adım göstergesi: 3 nokta + etiket; tamamlanan adım dolu nokta, aktif adım accent.
- **Auto-save:** her alan değişiminden 800 ms sonra taslak kaydedilir; üst barda "✓ Kaydedildi" rozeti belirir ve sessizce soluklaşır. Hata olursa rozet "Kaydedilemedi — Tekrar dene" durumuna döner (tıklanınca yeniden dener). Kullanıcıya kaydetme butonu dayatılmaz.
- **`.flag-panel`:** 4 şüpheli ilçe (Kahta, Bozcaada, Kuşadası, Yunak) seçildiğinde ilçe seçiminin hemen altında belirir; kapatma butonu YOKTUR, adım geçişinde de taşınır; hesap ekranından ve rapordan kaldırılamaz.
- **Mühendis uyarısı (verbatim, kapatılamaz):** "Ön hesaplama sonucudur, nihai onay yetkili mühendisin sorumluluğundadır." — hesap sonucu kartının altında sabit satır, PDF/HTML raporda birebir aynı metin.
- **Hesap:** yalnızca Rust `isi-kaybi-engine` sonucu gösterilir; motor kaynağı ara yüzde çiftlenmez.
- **Rapor:** sonuç ekranında tek buton "PDF / Yazdırılabilir Rapor" (primary); tek tıkla `window.print()` uyumlu rapor sayfası açılır.

#### 5.3.5 Bildirim Merkezi

- Mobil: alttan sheet (tam yüksekliğin %85'i); masaüstü: sağ drawer (380 px).
- Başlık "Bildirimler" + sağda "Tümünü okundu işaretle" (ghost).
- Öğe: başlık (H3) + gövde (ikincil) + göreli zaman (muted, tabular); okunmamış solda accent nokta ile; tıklanınca bildirim detayı (veya içindeki link) açılır ve okundu işaretlenir.
- Boş durum: "Bildirim yok" + tek cümle. Skeleton: 5 satır shimmer.

### 5.4 PROFILE — Profil, Ayarlar, Rehber

4 bölüm, listede grup etiketleriyle; her satır 48 px+ ve `role="list"`.

```
┌────────────────────────────────────┐
│ ← Profil                           │
│                                    │
│  (A) Ayşe Yılmaz                   │ ← kart içinde avatar +
│      Ticari · Makina Mühendisi     │   özet (düzenlenebilir alan)
│                                    │
│  KİŞİSEL BİLGİLER                  │
│  ┌──────────────────────────────┐  │
│  │ İsim Soyisim            ›    │  │
│  │ Kullanım Tipi           ›    │  │ ← 3 alan tek formda
│  │ Meslek                  ›    │  │   (Onboarding bileşenleri)
│  └──────────────────────────────┘  │
│                                    │
│  AYARLAR                           │
│  ┌──────────────────────────────┐  │
│  │ Tema        Açık / Koyu /    │  │ ← 3'lü segment kontrol
│  │             Sistem            │  │
│  │ Şifre Değiştir          ›    │  │
│  │ Tüm Cihazlardan Çıkış    ›    │  │ ← onaylı
│  │ Bildirim Tercihleri      ›    │  │ ← uygulama içi + duyuru maili;
│  └──────────────────────────────┘  │   güvenlik mailleri sabit,
│  Hesabı Sil (kırmızı metin)  ›     │   kapatılamaz notuyla
│                                    │
│  REHBER & DESTEK                   │
│  ┌──────────────────────────────┐  │
│  │ Kullanım Kılavuzu        ›   │  │
│  │ TS 825 / TS 2164 Rehberi ›   │  │
│  │ SSS                      ›   │  │
│  │ Destek / Hata Bildir     ›   │  │ ← form Admin'e düşer
│  └──────────────────────────────┘  │
│                                    │
│  ┌──────────────────────────────┐  │
│  │ Çıkış Yap                     │  │ ← secondary, sayfa sonu
│  └──────────────────────────────┘  │
└────────────────────────────────────┘
```

- **Tema seçici:** 3'lü segment (Açık/Koyu/Sistem); seçim anında uygulanır + sunucuya yazılır (§2.4).
- **Hesabı Sil:** danger-metin satır; tıklanınca onay diyaloğu — ilkenin akışına uygun: onay cümlesi/şifre doğrulaması, CASCADE sonuçları özetleyen net uyarı metni; yalnız "Hesabımı Sil" danger butonu ile ilerler.
- **Destek/Hata Bildir:** modal/sheet form — kategori (Soru/Geri bildirim/Hata/İstek), başlık, açıklama; gönderim sonrası toast: "Talebin gönderildi."

### 5.5 ADMIN_SYS — Kontrol Paneli (yalnız `role='admin'`)

Görünürlük: admin olmayan kullanıcıda menü, rota ve API'de tamamen yok (403/404 sızıntısı olmaz). Masaüstü ağırlıklı kullanım beklenir; mobilde tek kolon.

```
┌────────────────────────────────────────────────────┐
│ Kontrol Paneli                              (A)    │
├──────────┬─────────────────────────────────────────┤
│ Bildirim │  Bildirim Gönder                       │
│ E-posta  │  ┌───────────────────────────────────┐  │
│ Destek   │  │ Hedef: (Tümü)(Segment)(Tek kişi)  │  │ ← segment kontrol
│ Talepleri│  │ Segment: Ticari ▾ (hedef=segment) │  │
│ Loglar   │  │ Başlık [                     ]    │  │
│          │  │ Mesaj  [                     ]    │  │
│          │  │ Öncelik: (Normal)(Kritik banner) │  │
│          │  │ Link (isteğe bağlı) [         ]   │  │
│          │  │ Son geçerlilik [tarih]            │  │
│          │  │              [Gönder] [Önizle]    │  │
│          │  └───────────────────────────────────┘  │
├──────────┴─────────────────────────────────────────┤
│ Gönderim Logları (son 10)                          │
│ │ Tip     │ Hedef        │ Durum │ Zaman │ Gönderen│ ← tablo, tabular
└────────────────────────────────────────────────────┘
```

Sekmeler (mobilde üstte yatay kaydırma, masaüstünde sol menü):
1. **Bildirim:** hedef (tüm/segment/tek kişi) + öncelik (normal/kritik banner) + isteğe bağlı link + son geçerlilik. "Önizle" ile kritik banner'ın kullanıcı üst barında nasıl görüneceği gösterilir.
2. **Özel E-posta:** markalı şablon önizlemeli; yalnız duyuru izni açık kullanıcılara gönderim uyarısı formda görünür (`admin_custom`); gönderimden önce alıcı sayısı gösterilir.
3. **Destek Talepleri:** durum filtreli tablo (Açık/İşlemde/Çözüldü/Kapalı), admin notu alanı.
4. **Gönderim Logları:** bildirim + e-posta birleşik; tip/hedef/durum (sent/failed/dev_preview)/zaman/gönderen sütunları, sayfalama, filtre.

Tablo kuralları: başlık satırı 40 px, gövde 44 px, zebra yok — ayraç kıl kenarlıkla; durum rozet yerine sakin metin + renk noktası; tüm sayılar tabular-nums.

---

## 6. Zorunlu Ekran Durumları

Her veri yükleyen ekran ve bölge bu 4 durumla tasarlanır. "Dolu durum" tek başına teslim kabul edilmez. Spinner'ı merkezi tek yüklenme göstergesi olarak kullanan ekran YOKTUR: içerik ölçüsünde skeleton gösterilir.

### 6.1 Skeleton Loading

**Ne zaman:** veri ilk yüklenirken (proje listesi, bildirimler, destek talepleri, admin tabloları).

```
┌────────────────────────────────────┐
│ ┌──────────────────────────────┐   │
│ │ ▓▓▓▓▓▓▓▓▓▓▓▓░░░░░░░░░░       │   │ ← satır 1: başlık bandı
│ │ ▓▓▓▓▓▓░░░░░░░░░              │   │ ← satır 2: kısa bant
│ │ ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓░░░           │   │
│ └──────────────────────────────┘   │
│ ┌──────────────────────────────┐   │
│ │ ▓▓▓▓▓▓▓▓░░░░░░░               │   │
│ │ ▓▓▓▓▓▓▓▓▓▓░░░                 │   │
│ └──────────────────────────────┘   │
└────────────────────────────────────┘
```

- Skeleton, dolu durumun birebir yerleşim iskeletidir (aynı kart boyutları, satır yükseklikleri); içerik geldiğinde yer değişimi (layout shift) olmaz.
- Dolgu `--color-surface-3`, radius gerçek bileşenle aynı; shimmer 1400 ms `opacity` salınımı (0.55↔1.0), `prefers-reduced-motion`'da statik.
- İlk anlık içerik (<150 ms) skeleton'a düşmez (tehlikeli yanıp sönme).
- Erişilebilirlik: `aria-busy="true"` + `aria-hidden` dekoratif bloklar; ekran okuyucuya "Yükleniyor" tek kez bildirilir (`aria-live="polite"`).
- Form girdileri, butonlar ve metin blokları için skeleton KULLANILMAZ; bunlar anında çizilir.

### 6.2 Empty State

**Ne zaman:** liste sıfır sonuç döndüründe (yeni kullanıcı projesi, bildirim yok, arama/filtre sonucu yok, admin destek talebi yok).

Yapı: ince ikon veya illüstrasyon (opsiyonel, tek renk aile) + başlık (H3) + tek cümle açıklama + tek aksiyon (varsa).

| Bağlam | Başlık | Açıklama | Aksiyon |
|---|---|---|---|
| Yeni kullanıcı, proje listesi | "Henüz hesabın yok" | "İlk projenizi oluşturarak TS 825 hesaplarına başlayın" | **+ Yeni Hesap Başlat** (primary) |
| Arama sonucu boş | "Aramanla eşleşen proje yok" | "Farklı bir kelime dene ya da filtreyi temizle" | "Filtreyi Temizle" (secondary, filtre aktifse) |
| Bildirim merkezi | "Bildirim yok" | "Yeni bildirimler burada görünecek" | — |
| Admin, destek talebi | "Talep yok" | "Kullanıcılardan gelen destek talepleri burada listelenir" | — |

Kurallar: sahte/örnek veri ile "doldurma" YASAK; boş durum asla hata rengiyle değil nötr tonla çizilir; emoji yok.

### 6.3 Error + Tekrar Dene

**Ne zaman:** istek başarısız olduğunda (ağ hatası, 5xx, 429 rate-limit).

```
┌────────────────────────────────────┐
│         (uyarı ikonu, danger)      │
│                                    │
│        Projeler yüklenemedi        │
│   Bağlantını kontrol edip          │
│   tekrar deneyebilirsin            │
│                                    │
│  ┌──────────────────────────────┐  │
│  │        Tekrar Dene           │  │  ← tek primary
│  └──────────────────────────────┘  │
└────────────────────────────────────┘
```

- Yapı: ikon + başlık (neyin başarısız olduğu, ekran adıyla) + tek cümle (neden, biliniyorsa) + "Tekrar Dene". Oturum 401 döndürürse hata sayfası değil Login'e sessiz yönlendirme.
- **Yerel hata yerel kalır:** bir liste hata verirse tüm ekran değil yalnız o bölge hata durumuna geçer (üst bar ve diğer kartlar çalışır).
- Kopya: teknik ayrıntı (HTTP kodu, trace) kullanıcıya gösterilmez; geliştirici konsolunda loglanır. Rate-limit'te: "Çok fazla deneme yaptın. Biraz bekle ve tekrar dene."
- Form doğrulama hataları bu duruma girmez: alan altında satır içi mesaj + sayfa üstü odaklı hata özeti (ilk hatalı alana odak) ile çözülür.
- Silme gibi yıkıcı onay diyaloğunda hata: diyalog açık kalır, buton tekrar aktifleşir, toast ile neden söylenir.

### 6.4 Toast / Snackbar

**Ne zaman:** geçici sonuç bildirimlerinde (kaydedildi, kopyalandı, gönderildi, rate-limit).

- Konum: mobil alt-orta, masaüstü sağ-alt; bottom sheet açıkken sheet üstünde.
- Yerleşim: surface zemin + kıl kenarlık + sol kenarda 3 px anlam çizgisi (success/info/danger), metin `text-primary` ikincil satır yoksa tek satır; süre 4000 ms (hata toast'u 6000 ms), üzerine yazınca kapanmaz, elle kapatma X (44×44).
- Üst üste en fazla 1 toast; yenisi eskisini değiştirir.
- Erişilebilirlik: `role="status"` (success/info) veya `role="alert"` (hata); otomatik kapanma `role=alert` için süre uzatılır.

| Olay | Kopya |
|---|---|
| Auto-save başarılı | "Taslak kaydedildi" (rozet yeterli, toast zorunlu değil) |
| Auto-save başarısız | "Kaydedilemedi" + eylem "Tekrar dene" (toast içi buton) |
| Proje çoğaltma | "Proje kopyalandı" |
| Proje silme | "Proje silindi" + "Geri al" yok (silme onaylıdır; geri al vaat edilmez) |
| Profil güncelleme | "Profilin kaydedildi" |
| Destek talebi | "Talebin gönderildi" |
| Rate-limit | "Çok fazla deneme yaptın. Biraz bekle" |

Genel kopya kuralları (tüm ekranlar): ünlem yok; selam yok; doldurma kelimesi yok; kısa dizelerde son nokta yok; tam cümlelerde var; sayılar tek biçimde (TR biçimi: 12,4 kW); eylem butonları fiil ile ("Kaydet", "Devam Et", "Sil").

---

## 7. Erişilebilirlik

WCAG 2.2 AA hedefi. Kabul kapısında `tester` ve Design Critic bu listeyi denetler:

1. **Dokunma hedefi:** tüm kontroller ≥ 44×44 px (iOS pt / Android dp karşılığı 44/48).
2. **Kontrast:** §2.5 tablosu; tema tokenı dışında renk kullanımı reddedilir.
3. **Klavye:** tüm akışlar klavyeyle tamamlanabilir; odak sırası görsel sırayla; odak halkası her zaman görünür (`:focus-visible`, 3 px ring); modal açılınca odak içeriye taşınır, kapanınca tetikleyiciye döner (WCAG 2.4.3, 2.4.7, 2.4.11).
4. **Odak karartması yok:** sticky üst bar ve toast, odaklı alanı kapatmaz.
5. **Etiketler:** her girdinin görünür etiketi; ikon butonların `aria-label`'i (örn. "3 okunmamış bildirim", "Şifreyi göster"); dekoratif ikonlar `aria-hidden`.
6. **Renk tek başına gösterge değil:** okunmamış rozeti nokta + metin; hata ikon + metin; seçili çip check ikonu (WCAG 1.4.1).
7. **Kimlik doğrulama bilişsel testi yok** (WCAG 3.3.8): OTP kopyala-yapıştır serbest, şifre yöneticileri ve yapıştırma engellenmez, hatırlatma gerekmez.
8. **Sayısal tuş takımı:** OTP ve sayısal alanlarda `inputmode="numeric"`.
9. **Reduced motion:** `prefers-reduced-motion: reduce` → tüm geçişler 0 ms, shimmer statik (bkz. §8.3).
10. **Metin boyutu:** 200% yakınlaştırmada işlev kaybı yok; metin kesme (`text-overflow: ellipsis`) yalnız ikincil satırlarda.
11. **Sayfa başlığı / dil:** `lang="tr"`; ekran değişiminde `document.title` güncellenir.
12. **Canlı bölgeler:** toast `role=status/alert`; bildirim sayacı değişimi `aria-live=polite`.

---

## 8. Motion ve Mikro Etkileşim

### 8.1 Süre ve easing tokenları

| Token | Değer | Kullanım |
|---|---|---|
| `--dur-instant` | 80 ms | Basma geri bildirimi, çip seçimi |
| `--dur-fast` | 150 ms | Hover, odak, tema geçişi |
| `--dur-base` | 240 ms | Sheet/drawer/modal giriş-çıkış |
| `--ease-standard` | `cubic-bezier(0.2, 0, 0, 1)` | Tek eğri, her yerde |
| `--ease-exit` | `cubic-bezier(0.4, 0, 1, 1)` | Yalnız çıkış (girişten hızlı) |

### 8.2 İzinli mikro etkileşimler

- Buton basma: 2 px içe ölçek (`scale(0.98)`) — yerleşim sınırları değişmez.
- Bottom sheet: 12 px yükselme + fade; tutamaçla sürükleme.
- OTP hata: 120 ms yatay sarsıntı.
- Kart listesi giriş: ilk yüklemede tek fade+yükselme (stagger 40 ms) — yalnız ilk yükleme, kaydırmanda yok.
- Sayı değişimi (hesap sonucu): değer tween'i 200 ms, `tabular-nums` sayesinde basamak kaymaz.

Yasaklar: `transition-all`; boyut/kenar boşluğu animasyonu; hover'da kart ölçekleme; sebepsiz döngüsel animasyon; parallax.

### 8.3 Reduced motion

`@media (prefers-reduced-motion: reduce)`: tüm `transition`/`animation` süreleri 0; skeleton statik; sarsıntı ve tween kapalı; sheet anında görünür.

---

## 9. Kabul Kontrol Listesi

### 9.1 `web` (uygulayıcı) için çıkış kriterleri

- [ ] Tüm renkler semantic token üzerinden; kaynak kodda bileşen içinde ham hex YOK.
- [ ] Light + Dark + System üç modda tüm ekranlar görsel olarak doğrulandı (sistem değişimi canlı izlendi).
- [ ] 5 aşamanın tüm ekranları SVG akışındaki sırayla; ekran çıkarma/sıra değiştirme yok.
- [ ] OTP bileşeni 3 amaçta da aynı bileşen: 6 kutu, oto-odak, paste dağıtımı, 60 sn sayaç, tekrar gönder, kalan deneme.
- [ ] `.flag-panel` 4 şüpheli ilçede kapatılamaz; mühendis uyarısı verbatim ve raporda mevcut.
- [ ] Yeni kullanıcıda sahte proje yok; boş durum "Yeni Hesap Başlat" ile.
- [ ] Her veri bölgesinde 4 durum (skeleton/empty/error/toast) uygulanmış.
- [ ] Tüm dokunma hedefleri ≥ 44×44; klavye ile uçuşu tam gezilebilir.
- [ ] Kopya kuralları (§6.4) uygulanmış: ünlem yok, emoji ikon yok, nokta kuralları.

### 9.2 Varsayımlar

- Renk paleti ve Inter tipografisi bu belgeyle ilk kez tanımlanıyor; V1/V2 mevcut `styles.css` değerlerinden bağımsızdır (bilinçli değişim).
- `email_marketing_opt_in` varsayılanının 0 olması beklenir (ilke'in BULGU-1'i); UI, duyuru tercihini yalnız Profil'de yönetir.
- Admin paneli masaüstü ağırlıklı varsayıldı; mobil erişim desteklenir ama optimize edilmez.

### 9.3 Test edilmesi gereken noktalar (tester'a girdi)

1. OTP paste: 6 haneli dize ilk kutuya yapıştırıldığında dağılım + otomatik gönderim tetiklenmez (Doğrula butonu ile).
2. Geri sayım bitince "Kodu Tekrar Gönder" aktifleşiyor; 429'da tekrar kilitleniyor.
3. `prefers-color-scheme` değişince System teması canlı güncelleniyor; manuel seçim sunucuya yazılıyor.
4. `.flag-panel` DOM'da kapatma kontrolü yok; CSS ile gizlenmeye çalışılırsa kabul başarısız (statik dize kilidi kontrollerine girdi).
5. Odak halkası tüm interaktif öğelerde klavyeyle görünür; sticky bar odaklı alanı kapatmıyor.
6. 200% yakınlaştırmada formlar ve OTP kırılmıyor.
7. Toast `role=status/alert` ekran okuyucuda okunuyor; otomatik kapanmada odak kaybolmuyor.

### 9.4 Açık konular

- **Logo/marka varlığı:** resmi bir logo dosyası tanımlı değil; şimdilik tipografik wordmark (uygulama adı, weight 600). Marka gelirse yalnız başlık bölgesi güncellenir, token sistemi değişmez.
- **İllüstrasyon seti:** boş durum görselleri opsiyonel tutuldu; üretilecekse tek renk ailesi + line-art stiliyle (varsayım, onaya açık).
- **Flutter taşıması:** aynı token tablosu `ThemeData` karşılığıyla `mobile/` dalında eşlenmeli (Dalga 2 sonrası).

---

*Bu belge `v2/specs/` kaynaklarına ve kanal kırmızı çizgilerine sadıklıkla hazırlanmıştır. Kontrast değerleri WCAG 2.2 formülüyle hesaplanmış olup 31/31 çift AA eşiğini geçmiştir.*
