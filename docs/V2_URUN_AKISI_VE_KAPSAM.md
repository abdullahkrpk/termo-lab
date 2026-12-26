# Isı Kaybı ve Tesisat Uygulaması (V2) — Ürün Akışı, Kapsam ve Kabul Kriterleri

> **Hazırlayan:** `ece` (Ürün Yönetimi ve Gereksinim Analizi)  
> **Referans:** `v2/MIMARI_VE_UYGULAMA_PLANI_V2.md`, `HESAP_MOTORU_VE_VERI_SARTNAMESI.md`, `data/golden_test_vectors.json`, `data/ek2_dogrulama_raporu.json`  
> **Hedef Doğrulayıcılar:** `tester`, `gardiyan`, `güvenlik`, `duru`, `asen`, `mazlum`  
> **Uygulanan Beceriler:** `brainstorming`, `writing-plans`

---

## 1. Ürün Hedefi, Kesin Değişiklikler ve Anti-Goals

- **Ürün Hedefi:** Eski denemelerdeki sahte proje listelerini ve girişsiz ana ekranı tamamen terk ederek; gerçek kimlik doğrulama, tek adımlı sade profil tamamlama, temiz boş başlangıç ve **saf Rust hesaplama motoru (`isi-kaybi-engine`)** üzerine kurulu, kullanımı basit ama çıktısı profesyonel TS 825 / TS 2164 ısı kaybı ve tesisat uygulaması sunmak.
- **Hedef Kullanıcılar:** Makina Mühendisi, Tesisat Ustası / Tekniker, Mimar / İnşaat, Firma / Taahhüt, Öğrenci / Akademik ve Diğer teknik kullanıcılar.

### Anti-Goals (Kesin Yasaklar — Teknik Olarak Çalışsa Bile Başarısızlık Sayılır)
1. **Sahte Proje / Örnek Veri Tohumlama Yok:** Yeni kayıt olan veya projesi olmayan kullanıcıya önceden doldurulmuş sahte projeler gösterilmez.
2. **Misafir Girişi Yok:** Kimlik doğrulama atlanarak `"Misafir olarak devam et"` ile ana ekrana geçilemez.
3. **Firma Adı ve MMO Sicil No Yok:** Kayıt, onboarding veya zorunlu profil adımlarında `Firma adı` ve `MMO Sicil No` kesinlikle istenmez ve veritabanında zorunlu tutulmaz.
4. **Çift / Tutarsız Hesap Motoru Yok:** İstemci (FFI/WASM) ve sunucu (API) yalnızca tek doğruluk kaynağı olan **Rust `isi-kaybi-engine`** crate'ini kullanır; 16 altın vektörden sapma kabul edilmez.
5. **Sessiz Hatalı İlçe ve Gizlenebilir Uyarı Yok:** 4 şüpheli ilçede (`Kahta`, `Bozcaada`, `Kuşadası`, `Yunak`) ham basım hatasıyla sessiz hesap yapılamaz; `"Ön hesaplama sonucudur, nihai onay yetkili mühendisin sorumluluğundadır."` uyarısı kapatılamaz.

---

## 2. Uçtan Uca V2 Kullanıcı Akışı

```mermaid
flowchart TD
  S0["Uygulama Açılışı\n(Oturum Kontrolü)"] -->|"Oturum yok"| A1["Giriş Yap\nE-posta + Şifre\nGoogle ile Giriş Yap\nŞifremi Unuttum | Kayıt Ol"]
  A1 -->|"Kayıt Ol seçildi"| A2["Kayıt Ol (Sade)\nE-posta + Şifre\nveya Google ile Kayıt Ol\n(+ E-posta Doğrulama)"]
  A1 -->|"Şifremi Unuttum"| A3["Şifre Sıfırlama\n1. E-posta → 2. Kod/Link → 3. Yeni Şifre"]
  A3 --> A1

  A1 -->|"Giriş başarılı\n(onboarding_completed = false)"| ONB["Onboarding (Tek Adım)\nYALNIZCA:\n1. Ad Soyad\n2. Meslek Grubu\n(Firma / MMO Sicil No YOK)"]
  A2 -->|"Kayıt tamamlandı"| ONB

  A1 -->|"Giriş başarılı\n(onboarding_completed = true)"| HOME
  ONB -->|"Kaydet & Devam Et"| HOME["Ana Ekran (Projeler)\nProje yoksa: Temiz Boş Durum\n+ Tek Belirgin 'Yeni Hesap Başlat'"]

  HOME -->|"Yeni Hesap Başlat"| W1["Adım 1: Proje & İl/İlçe\n(548 Yerleşim + 4 Şüpheli İlçe Uyarısı)"]
  W1 --> W2["Adım 2: Mahal & Yapı Elemanı\n(190 Malzeme, Otomatik K/U)"]
  W2 --> W3["Adım 3: Canlı Sonuç\nIsı Kaybı + Radyatör (EN 442)\nKazan + Boru + BOM + PDF Rapor"]

  HOME -->|"Profesyonel Araçlar"| TOOLS["Hızlı Araçlar\nRadyatör · Boru Çapı · Basınç/Pompa\nYerden Isıtma · Isı Pompası · U Değeri\n(+ Doğalgaz ≤50 mbar)"]
```

---

## 3. Ölçülebilir Kabul Kriterleri (Given / When / Then)

### 3.1. Kimlik Doğrulama (Auth) Akışı

| ID | Kriter | Given / When / Then | Doğrulama |
|---|---|---|---|
| **V2-AC-AUTH-01** | Misafir girişinin tamamen kaldırılması | **Given** oturumu kapalı bir kullanıcı uygulamayı açtığında<br>**When** ilk ekran yüklendiğinde<br>**Then** doğrudan Giriş Yap ekranı açılmalı; `"Misafir olarak devam et"` bağlantısı/düğmesi kesinlikle bulunmamalı ve kimlik doğrulama olmadan proje/hesap ekranına erişilememelidir. | UI + API `401` kontrolü |
| **V2-AC-AUTH-02** | E-posta + Şifre ile Giriş Yap | **Given** kayıtlı ve doğrulanmış bir kullanıcı Giriş Yap ekranında geçerli E-posta ve Şifre girdiğinde<br>**When** `"Giriş Yap"` düğmesine bastığında<br>**Then** oturum token'ı üretilmeli; `onboarding_completed = true` ise Ana Ekrana, `false` ise Onboarding ekranına yönlendirilmelidir. Hatalı şifrede genel `"E-posta veya şifre hatalı"` mesajı dönmelidir (hesap varlığı sızdırılmaz). | API + UI + Güvenlik |
| **V2-AC-AUTH-03** | Sade Kayıt Ol ve E-posta Doğrulama | **Given** yeni bir kullanıcı Kayıt Ol ekranını açtığında<br>**When** yalnızca E-posta ve Şifre girip `"Kayıt Ol"` dediğinde (veya `"Google ile Kayıt Ol"` seçtiğinde)<br>**Then** kayıt ekranında Ad Soyad, Meslek, Firma adı veya MMO Sicil No zorunlu tutulmamalı; e-posta doğrulama kodu/bağlantısı gönderilmeli ve doğrulama sonrası Onboarding ekranına geçilmelidir. | UI + DB `users` |
| **V2-AC-AUTH-04** | Google ile Giriş / Kayıt (OIDC + PKCE) | **Given** kullanıcı `"Google ile Giriş Yap"` veya `"Google ile Kayıt Ol"` düğmesine bastığında<br>**When** geçerli Google OIDC akışı tamamlandığında<br>**Then** `oauth_accounts` (`provider = 'google'`) kaydı `users` ile eşlenmeli; yeni kullanıcıysa Onboarding ekranına, mevcut kullanıcıysa Ana Ekrana geçilmelidir. | API + OIDC Testi |
| **V2-AC-AUTH-05** | Şifremi Unuttum (3 Adımlı Akış) | **Given** kullanıcı `"Şifremi unuttum"` akışına girip e-postasını gönderdiğinde<br>**When** sıfırlama kodu/bağlantısı ve yeni şifre girildiğinde<br>**Then** e-posta kayıtlı olsun ya da olmasın aynı nötr onay mesajı gösterilmeli (enumeration engeli); geçerli tek kullanımlık kod ile şifre güncellenmeli, eski oturumlar iptal edilmeli ve kullanıcı Giriş Yap ekranına yönlendirilmelidir. | API + UI + Güvenlik |

### 3.2. Tek Adımlı Onboarding (Kayıt Sonrası)

| ID | Kriter | Given / When / Then | Doğrulama |
|---|---|---|---|
| **V2-AC-ONB-01** | Yalnızca Ad Soyad ve Meslek Grubu alınması | **Given** yeni kayıt olmuş veya `onboarding_completed = false` olan kullanıcı Onboarding ekranına geldiğinde<br>**When** ekran alanları ve DB şeması (`users`) incelendiğinde<br>**Then** ekranda yalnızca **Ad Soyad** metin alanı ve **Meslek Grubu** seçimi (`Makina Mühendisi`, `Tesisat Ustası / Tekniker`, `Mimar / İnşaat`, `Firma / Taahhüt`, `Öğrenci / Akademik`, `Diğer`) bulunmalı; **Firma adı** ve **MMO Sicil No** alanları kesinlikle yer almamalıdır. | UI + `schema_v2.sql` |
| **V2-AC-ONB-02** | Onboarding tamamlanmadan ana ekrana geçilememesi | **Given** `onboarding_completed = false` durumundaki kullanıcı<br>**When** Ad Soyad boş veya Meslek Grubu seçilmeden devam etmeye çalıştığında<br>**Then** alan doğrulama hatası gösterilmeli; iki alan da doldurulup kaydedildiğinde `onboarding_completed = true` olarak güncellenip temiz boş Ana Ekrana geçilmelidir. | UI + API + DB |

### 3.3. Temiz Boş Başlangıç & Basit-Profesyonel Hesaplama Akışı

| ID | Kriter | Given / When / Then | Doğrulama |
|---|---|---|---|
| **V2-AC-APP-01** | Sahte projesiz temiz boş ana ekran | **Given** hiç projesi olmayan yeni bir kullanıcı Ana Ekrana geldiğinde<br>**When** proje listesi yüklendiğinde<br>**Then** önceden oluşturulmuş sahte/örnek projeler gösterilmemeli; sade bir boş durum mesajı ve tek belirgin `"Yeni Hesap Başlat"` düğmesi görünmelidir. Projeler yalnızca oturumdaki `user_id` ile izole edilmelidir. | UI + API (IDOR testi) |
| **V2-AC-APP-02** | 3 Basit Adımlı Proje Hesabı (M1–M3 + M4 + BOM + PDF) | **Given** kullanıcı `"Yeni Hesap Başlat"` ile 3 adımlı akışı başlattığında<br>**When** (1) 548 yerleşimden il/ilçe seçip, (2) 190 malzemeden kolay seçiciyle mahal ve yapı elemanı ekleyip, (3) hesaplamayı tamamladığında<br>**Then** TS 825 / TS 2164 ısı kaybı (`Q0, Qi, Qs, Qh`), EN 442 radyatör (`L > 2000 mm` parça bölme + BOM çarpımı), kazan/kombi kapasitesi, boru çapı/hız ve yazdırılabilir PDF/HTML rapor tek akışta üretilmelidir. | E2E + Rust `cargo test` |
| **V2-AC-APP-03** | Profesyonel Araçlara Sade Erişim | **Given** kullanıcı Araçlar sekmesine geçtiğinde<br>**When** araç kartları görüntülendiğinde<br>**Then** Radyatör, Boru Çapı, Basınç Kaybı/Pompa, Yerden Isıtma (TS EN 1264), Isı Pompası ve Yalıtım U Değeri araçları (ve kapsam sınırı `≤ 50 mbar` ile Doğalgaz ön hesap) tek dokunuşla açılmalı; ≥44×44 px dokunma hedefleri ve Duru'nun görsel tokenları (`#F5F1EA`, `#96450A`, `#221D15`) korunmalıdır. | UI + Design Critic |
| **V2-AC-APP-04** | 4 Şüpheli İlçe ve Zorunlu Sorumluluk Uyarısı | **Given** kullanıcı `Kahta`, `Bozcaada`, `Kuşadası` veya `Yunak` ilçelerinden birini seçtiğinde veya herhangi bir hesap sonucu/rapor açtığında<br>**When** hesaplama veya görüntüleme yapıldığında<br>**Then** 4 ilçede ham basım değeriyle sessiz hesap engellenip mühendis onay/override paneli açılmalı; tüm hesap ekranlarında ve PDF/HTML raporlarda `"Ön hesaplama sonucudur, nihai onay yetkili mühendisin sorumluluğundadır."` uyarısı kapatılamaz biçimde yer almalıdır. | UI + Rust Engine + Rapor |

### 3.4. Rust Çekirdek Motoru (`isi-kaybi-engine`) Kabul Kriterleri

| ID | Kriter | Given / When / Then | Doğrulama |
|---|---|---|---|
| **V2-AC-RUST-01** | 16 Altın Test Vektörü Tam Uyumu | **Given** `v2/engine/` altındaki saf Rust `isi-kaybi-engine` crate'i<br>**When** `cargo test` çalıştırıldığında<br>**Then** `data/golden_test_vectors.json` içindeki M1–M6 + Doğalgaz (`≤ 50 mbar`) **16 altın vektörün tamamı** tanımlı toleranslar (`rel_tol ≤ 0.001`) içinde geçmelidir. | `cargo test` (`GTV-M1-01`–`GTV-M6-03`) |
| **V2-AC-RUST-02** | 5 Kritik Kenar Durum Koruması | **Given** Rust motoru sınır dışı ve hatalı girdilerle çağrıldığında<br>**When** (1) `A_brüt ≤ ΣA_boşluk`, (2) Çizelge 3.6 aralık dışı `T_dış`, (3) 4 şüpheli ilçe `override` olmadan çağrı, (4) `L > 2000 mm` radyatör BOM, (5) `Q = 0` veya sıfır viskozite/yoğunluk test edildiğinde<br>**Then** panik/sıfıra bölme oluşmamalı; açık yapılandırılmış hata (`InvalidNetArea`, `FlaggedSettlementNeedsConfirmation`) veya güvenli kenetlenmiş/sıfır sonuç dönmelidir. | `cargo test` + API |
| **V2-AC-RUST-03** | API ve Çevrimdışı (FFI/WASM) Tek Doğruluk Kaynağı | **Given** aynı proje veya hızlı araç girdisi<br>**When** hem sunucu API'si üzerinden hem çevrimdışı istemci (FFI/WASM) üzerinden hesaplandığında<br>**Then** her iki ortam da aynı Rust `isi-kaybi-engine` çekirdeğini kullandığı için birebir özdeş sayısal sonuç ve `disclaimer` döndürmelidir. | Çapraz Entegrasyon Testi |

---

## 4. V2 Kapsam Matrisi (MVP vs Faz 2)

| Özellik / Modül | V2 Durumu | Kapsam Detayı ve Sınırlar |
|---|---|---|
| **Gerçek Auth (E-posta+Şifre, Kayıt, Şifremi Unuttum, Google OIDC)** | **V2 MVP** | Misafir girişi yok; Argon2id, PKCE, tek kullanımlık reset token, kullanıcı bazlı oturum. |
| **Tek Adımlı Onboarding** | **V2 MVP** | Yalnızca `Ad Soyad` + `Meslek Grubu`. **Firma adı ve MMO Sicil No YOK.** |
| **Temiz Boş Ana Ekran** | **V2 MVP** | Sahte projeler yok; tek belirgin `"Yeni Hesap Başlat"` + kullanıcıya izole proje listesi. |
| **Rust Çekirdek Motoru (`isi-kaybi-engine`)** | **V2 MVP** | M1–M6 + Doğalgaz (`≤ 50 mbar`), 548 ilçe (4 şüpheli bayraklı), 190 malzeme, `cargo test`. |
| **3 Basit Adımlı Hesap + PDF/HTML Rapor** | **V2 MVP** | İl/İlçe → Mahal/Eleman → Canlı Isı Kaybı, Radyatör (EN 442), Kazan, Boru, BOM, Rapor. |
| **Profesyonel Hızlı Araçlar** | **V2 MVP** | Radyatör, Boru Çapı, Basınç/Pompa, Yerden Isıtma, Isı Pompası, Yalıtım U (+ Doğalgaz `≤ 50 mbar`). |
| **Genleşme Tankı, Boyler/Eşanjör, Yakıt Deposu/Baca** | **Faz 2** | V2 MVP'de yer almaz; sunum/veri arşivleri Faz 2 için saklanır. |
| **Tam Doğalgaz (`> 50 mbar` çok dallı şebeke)** | **Faz 2** | V2 MVP yalnızca `≤ 50 mbar` alçak basınç ön hesabını kapsar; `> 50 mbar` engellenir. |
| **Ekip/Firma Paylaşımlı Çoklu Çalışma Alanı** | **Faz 2** | V2 MVP tek kullanıcı (`user_id`) izolasyonuyla başlar; ekip paylaşımı Faz 2'dir. |

---

## 5. Zorunlu Becerilerden (`brainstorming`, `writing-plans`) Çıkan Somut Kararlar

| Beceri | Uygulanan Somut Karar |
|---|---|
| **`brainstorming`** | Kullanıcının sıfırdan V2 yön değişikliği (gerçek Auth + tek adımlı sade Onboarding + temiz boş başlangıç + Rust motor) çerçevesinde, tekrar soru sormadan 5 kesin **Anti-Goal** (misafir girişi yok, sahte proje yok, Firma/MMO Sicil No yok, Rust dışı ikili motor yok, gizlenebilir uyarı yok) tanımlandı. |
| **`writing-plans`** | Ürün akışı; Auth, Onboarding, Boş Durum/Hesap Akışı ve Rust Motoru olarak bağımsız doğrulanabilir parçalara ayrıldı; her parça `tester`, `gardiyan` ve `güvenlik` tarafından doğrudan test edilebilecek atomik **Given / When / Then** kabul kriterlerine (`V2-AC-*`) ve net V2 MVP/Faz 2 sınır tablosuna bağlandı. |
