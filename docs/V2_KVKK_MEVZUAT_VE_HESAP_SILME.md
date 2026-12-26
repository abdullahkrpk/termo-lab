# V2 KVKK, Mevzuat ve Hesap Silme Uyum Şartnamesi (v1.0)

> **Hazırlayan:** `ilke` — Dalga 1 (Mevzuat/KVKK), görev `23985146` · **Tarih:** 2026-12-15
> **Bağlayıcı kaynaklar:** `v2/specs/pasted-text.txt`, `v2/specs/pasted-text-2.txt`
> **Hizalamanın esas alındığı:** `v2/docs/V2_SVG_KABUL_KRITERLERI_VE_API_SOZLESMESI.md` (ece, AC-AUTH-02/03, AC-PROF-04, AC-ADM-03, §"Açık Karar 3"), `v2/db/schema_v2.sql` (asen v2; v3 alan adları görev emrindeki tanımla hizalandı)
> **Zorunlu beceriler:** `writing-plans`, `verification-before-completion` (§7)
>
> ⚠️ Bu doküman teknik uyum şartnamesidir, **hukuki görüş değildir**. §6'daki metinler yayınlanmadan önce Türkiye'de yetkin bir bilişim hukukçusuna onaylatılmalıdır. Kanun/Yönetmelik atıfları RG tarihleriyle doğrulanmıştır (erişim 2026-12-15).

---

## 0. Kapsam ve Dayanaklar

V2 ürün tanımı: kayıtlı kullanıcıya (e-posta/şifre + Google) hizmet veren, **ücretsiz, aboneliksiz, satışsız**, bulut sunucuda çalışan web/mobil uygulaması. Kişisel veriler sunucuda (`v2/db/isi_kaybi_v2.db`) işlenir; V1'deki "yalnız yerel" varsayımı V2'de **geçerli değildir**.

| # | Dayanak | Kaynak / Tarih | Bu dokümandaki yeri |
|---|---|---|---|
| D1 | 6698 sayılı KVKK (m.4 işlemeyi ilkeleri, m.5 işleme şartları, m.10 aydınlatma, m.11 ilgili kişi başvurusu, m.12 güvenlik) | RG 07.04.2016-29677 (mük.), tam yürürlük 07.10.2016 | §1, §2, §3 |
| D2 | Kişisel Verilerin Silinmesi, Yok Edilmesi veya Anonim Hale Getirilmesi Hakkında Yönetmelik | RG 28.10.2017-30224 (yürürlük 01.01.2018) | §3 silme/anonimleştirme teknik karşılıkları |
| D3 | 6563 sayılı Elektronik Ticaretin Düzenlenmesi Hakkında Kanun m.3 + Ticari İletişim ve Ticari Elektronik İletiler Hakkında Yönetmelik | Kanun RG 23.10.2014-29156; Yönetmelik RG 15.07.2015-29420 (değişikliklerle) | §2 İYS / opt-out / konu satırı kuralları |
| D4 | Apple App Store Review Guideline **5.1.1(v)** (hesap oluşturulan uygulamalarda uygulama içi hesap silme zorunluluğu) | developer.apple.com app-store/review/guidelines (güncel sürüm yayınlanmakta) | §3.1 mağaza uyumu |
| D5 | Google Play "Hesap Silme" geliştirici politikası (hesap oluşturulan uygulamalarda uygulama içi VEYA kolay erişimli web silme + silindiğinin kullanıcıya bildirimi) | support.google.com/googleplay/android-developer (hesap silme politikası) | §3.1 mağaza uyumu |
| D6 | TS 825 (Mayıs 2008, mecburi standart tebliği RG 26.08.2008), TS 2164, Binalarda Enerji Performansı Yönetmeliği (RG 05.12.2008-27075), 3458/6235, İmar Kanunu m.28 | V1 dokümanı §1'de RG teyitli | §4 mühendis sorumluluk gerekçesi |

**Uygulanmaz (gerekçeli):** Mesafeli Sözleşmeler, Tüketici Kanunu 6502'nin satış hükümleri, ETBİS kaydı, BTK ticari ileti **izin (İYS) zorunluluğunun tamamı** — ürün satışı/aboneliği olmayan ücretsiz araçtır. İYS yalnızca §2.3'teki koşullu pazarlama senaryosunda gündeme gelir. Ücrete dayalı model eklenirse (Faz 2) bu satırlar yeniden açılır.

---

## 1. Kayıt: KVKK Aydınlatma + Kullanım Koşulları Onayı ve Versiyonlama

### 1.1 İki farklı onay, iki farklı hukuki sebep (karıştırmak KVKK ihlali)

| Onay | Hukuki dayanak | Zorunlu mu? | Kayıt engeller mi? |
|---|---|---|---|
| **A. KVKK Aydınlatma metnini okudum + Kullanım Koşullarını kabul ediyorum** | Sözleşmenin kurulması/ifası (KVKK m.5/2-f) — veri işlemek için ek "açık rıza" GEREKMEZ; aydınlatma (m.10) metnidir, onay kutusu koşullar kabulüdür | **Zorunlu** | Evet: `terms_accepted: false` → `422 TERMS_NOT_ACCEPTED` (ece AC-AUTH-02, kırmızı çizgi) |
| **B. Duyuru/tanıtım e-postaları almak istiyorum (ticari elektronik ileti + KVKK açık rıza)** | KVKK m.5/1 **açık rıza** + 6563Yönetmelik ileti onayı | **İsteğe bağlı, ayrı kutu** | Hayır; reddedilirse hesap yine açılır |

> **KESİN KURAL (K1):** A ve B tek kutuya birleştirilemez; B kutusu ön seçili gelemez ve A'nın koşuluna bağlanamaz (KVKK Kurulu ve İYS içtihadı: öntanımlı/açık rıza bloke şartı geçersizdir).
>
> **BULGU-1 (Dalga 1 kararı bekliyor):** asen'in v3 görev emrinde `email_marketing_opt_in NOT NULL DEFAULT 1` tanımlı. Açık rıza rejimiyle çelişir. **Önerilen karar:** DB varsayılanı `0` olsun; `1` değeri YALNIZ kayıt/onboarding ekranında B kutusu işaretlenirse set edilsin. (Kutu geri alınabilir: tercih her an `PATCH /api/v2/profile/preferences` ile 0'a döner.)

### 1.2 Kayıt ekranı metin taslakları (yer tutuculu; hukukçu onayı olmadan yayınlanmaz)

**A kutusu (zorunlu, kayıt düğmesinin hemen üstü):**
> ☐ **Kullanım Koşulları**nı okudum, kabul ediyorum ve **KVKK Aydınlatma Metni**'nde açıklanan kapsamda kişisel verilerimin işlenmesini kabul ediyorum.

**B kutusu (opsiyonel, ayrı satır, ön seçili değil):**
> ☐ Ürün geliştirme, duyuru ve tanıtım e-postaları almak istiyorum. (İsterseniz Profil → Ayarlar'dan her zaman vazgeçebilirsiniz.)

**Aydınlatma metni içeriği (m.10 — tam metin hukukçu tarafından yazılır, başlık listesi bağlayıcıdır):** veri sorumlusu `[UNVAN — yer tutucu, kullanıcıdan istenecek]`, iletişim `[E-POSTA — yer tutucu]`, işlenen veri kategorileri (§1.3 envanteri), işleme amaçları ve sebepleri, aktarım alanları (§1.4), toplama yöntemi ve hukuki sebep (m.5/2-f; pazarlama için m.5/1), ilgili kişi hakları (m.11) ve başvuru yolu. Metnin kendisi kalıcı olarak versiyonlu bir statik içerik olarak sunucuda durur.

### 1.3 KVKK veri envanteri (V2, alan alan — minimizasyon kanıtı)

| Tablo.alan | Kişisel veri? | İşleme sebebi |
|---|---|---|
| `users.email`, `email_verified` | Evet (kimlik) | Sözleşme ifası m.5/2-f |
| `users.full_name`, `profession_group`, `usage_type` | Evet (kimlik/meslek) | Sözleşme ifası; `usage_type` ayrıca segment tercihi |
| `users.password_hash` (Argon2id), `theme_preference`, `onboarding_completed` | Doğrudan hayır (bağlamsal) | Güvenlik/işlev |
| `users.terms_accepted_at`, `terms_version`, `email_marketing_opt_in`, `in_app_notifications_enabled` | Evet (ispat/kayıt verisi) | m.5/2 ç (hukuki yükümlülük/ispat) + m.12 |
| `sessions.device_label/ip`, `otp_codes.sent_ip/user_agent` | Evet (bağlantı verisi) | Güvenlik m.5/2-f (doğru meşru menfaat/f-maddesi: m.5/2-f meşru menfaat değil; m.5/2-f "sözleşme", m.5/2 (açık rıza dışı) içinde güvenlik **meşru menfaat m.5/2-f** yerine **m.5/2-f sözleşme + m.12** gerekçesi) → raporda basit gerekçe: "hesap güvenliği, sözleşme ifası" |
| `oauth_accounts.provider_user_id` | Evet (tanımlayıcı) | Google ile giriş hizmeti |
| `projects.*` (adı, konum, BOM, snapshot) | **Koşullu** — proje adı/`settlement_override_note` müşteri adı içerirse mühendisin kendi işlediği üçüncü kişi verisi olur | Sözleşme ifası; mühendise Ayarlar'da bilgilendirme satırı (§3.4) |
| `notifications`, `support_tickets` | Evet (içerik bağımlı) | Bildirim hizmeti / destek talebi |
| `email_logs.recipient_email, subject` | Evet (iletişim + içerik) | Güvenlik/loglama; silmede anonimleşir (§3.3) |

**Minimizasyon kırmızı çizgisi (mevcut `verify_schema_v2.py` denetimini korur):** `company`, `chamber_no`, T.C. kimlik no, telefon, doğum tarihi, hassas veri sütunları **açılamaz**. Firma/MMO bilgisinin kasıtsız sızabileceği tek yer `projects.name` ve `support_tickets.message` serbest metinleridir → UI placeholder'ları müşteri kimliği yerine bina/konum kodu önerir ("Örn. Karşıyaka Ofis Binası").

### 1.4 Aktarım (üçüncü taraflar)
- **Google (OIDC):** kayıt/girişte `sub`, e-posta, ad, fotoğraf URI Google'dan gelir (biz göndermeyiz); aktarım Google altyapısına → aydınlatma metninde "hizmet sağlayıcı: Google LLC, ülke: ABD" olarak yazılmalı (KVKK m.11 Aydınlatma; ürün ücretsiz-kayıt amaçlı, Kurul'un "fiili imkânsızlık/alenileştirme" değil, açık rıza değil **sözleşmenin ifası** m.5/2-f gerekçesi savunulur; hukukçu onayına sun).
- **SMTP sağlayıcısı:** e-posta adresi + şablon içeriği işleyen sıfatıyla aktarılır → aydınlatma + işleyen sözleşmesi (m.12/5) zorunlu; sağlayıcı seçildiğinde envantere eklenir.
- Başka aktarım yok; analitik/çerez/izleme aracı **yok** (çerez yalnızca `ik_session` zorunlu oturum çerezi; aydınlatmada "yalnız doğrulanmış oturum çerezi" satırı yeter).

### 1.5 `terms_version` ve `terms_accepted_at` kayıt kuralları (kesin)

| Kural | Tanım |
|---|---|
| V1 Format | `terms_version` = `v<BÜYÜK.KÜÇÜK>-<YYYY>-<AA>`, ör. `v1.0-2026-12`. Sunucu tarafında `^v\d+\.\d+-\d{4}-\d{2}$` kalıbıyla doğrulanır. **ece sözleşmesindeki `"2026.1"` örneği bu formatla değiştirilmelidir** (dalga-2 düzeltme notu). |
| V2 Sunucu otoritesi | İstemciden gelen `terms_version` DEĞERİNE güvenilmez: sunucu kabul ettiği aktif sürümü (`ACTIVE_TERMS_VERSION` ortam/sabit) istekle karşılaştırır; eşleşmezse `422 TERMS_VERSION_OUTDATED` + istemci metni yenileyip yeniden onaylar. Yazılan değer **sunucunun aktif sürümüdür**. |
| V3 Zaman | `terms_accepted_at` yalnız sunucuda UTC ISO-8601 üretilir, istemciden alınmaz, sonra değiştirilemez (UPDATE'i olmayan tek alan ailesi). |
| V4 Kimlik eşleştirme | Onay kanıtı `(user_id, terms_version, terms_accepted_at)` üçlüsüdür; metnin tam PDF/HTML'i `terms_version` ile eşleşen arşiv dosyasından üretilir → "hangi kullanıcı hangi metni ne zaman kabul etti" ispatı (m.12 ispat yükü). |
| V5 Yeniden onay eşiği | **Maddi değişiklik** (kapsam, amaç, aktarım tarafı değişimi) → yeni major sürüm (`v2.0-...`): girişte `me` yanıtı `reconsent_required: true` döner, kullanıcı onaylayana kadar hesap kilitlenmez ama hesaplamalar hariç ana içerik uyarı bandıyla yürür (uydurma zorunluluk eklenmez; band + tek onay). **Minor** (yazım/açıklama) → yenileme zorunlu değil, aydınlatma sayfası güncel sürümü sunar. |
| V6 Google ile kayıt | OIDC dönüşünde kayıt açılıyorsa onay, hesap oluşturan adımda (seçim ekranında) alınır; Google üzerinden hiç onay alınmamışsa hesap `terms_accepted_at IS NULL` oluşamaz — kayıt akışının kendisi bloklanır (kırmızı çizgi). |

---

## 2. E-posta Türleri: İşlem/Güvenlik vs. Duyuru (İYS & KVKK Ayrımı)

### 2.1 Sınıflandırma tablosu (kesin)

| Şablon | Tür | Kapatılabilir mi? | Hukuki sebep | İYS kaydı | Gövdede opt-out linki |
|---|---|---|---|---|---|
| `register_verify` | İşlem (hesap güvenliği) | **Hayır** | Sözleşme ifası m.5/2-f; 6563 m.3/1 kapsam dışı: "ticari amaç taşımayan, işbirliği/ilişkinin devamı niteliğindeki bildirim" | Hayır | Hayır (kapatma seçeneği SUNULMAZ; sunulursa kullanıcı yanıltılır) |
| `login_otp` | İşlem (güvenlik) | **Hayır** | Yukarıdaki + m.12 teknik güvenlik tedbiri; kapalıysa hesap güvenliği çöker | Hayır | Hayır |
| `password_reset` | İşlem (güvenlik) | **Hayır** | Aynı; hesap kurtarma haktır | Hayır | Hayır |
| `welcome` | İşlem (onboarding tamamlandı bildirimi + rehber) | **Hayır** | Sözleşme kapsamında tek seferlik hizmet içi bilgilendirme; **pazarlama cümlesi/indirim/çapraz satış İÇEREMEZ** — içerirse anında ticari iletiye dönüşür ve 2.2 rejimine tabi olur | Hayır (temiz kalırsa) | Hayır |
| `admin_custom` | **Duyuru/ticari elektronik ileti** | **Evet** — `email_marketing_opt_in = 0` ise hiç gönderilmez (ece AC-ADM-03 `skipped_opt_out`) | KVKK m.5/1 açık rıza + 6563 yönetmelik | **Şartlı:** içerik "ticari elektronik ileti" niteliğindeyse (ürün tanıtımı, kampanya, ücretli hizmet duyurusu) ve alıcı gerçek kişiyse → gönderim öncesi İYS'e rıza kaydı, gönderim logunun İYS'e aktarımı zorunlu. Salt teknik/servis içi bilgilendirme ("bakım saati") ticari ileti değildir, İYS gerekmez | **Zorunlu** (her iki durumda da; profil tercih linki) |

**Neden kapatılamazlar (kural metni — Ayarlar ekranında gösterilecek):** *"Kimlik doğrulama, giriş ve şifre sıfırlama e-postaları hesap güvenliğinin ayrılmaz parçasıdır ve KVKK m.12 uyarınca zorunlu güvenlik tedbiri olduğundan kapatılamaz. Kapatılabilen tek kalem duyuru/tanıtım e-postalarıdır."*

### 2.2 `admin_custom` gönderim kontrol listesi (her gönderimde doğrulanır)

- [ ] M1 Hedef kitlenin tamamı için `email_marketing_opt_in = 1` filtresi (sunucu tarafında, ece sözleşmesi; istemci filtresine güvenilmez).
- [ ] M2 Konu satırında marka/gönderici tanınırlığı (Yönetmelik m.10: "ileti konusu, gönderenin ticari unvanını/markasını içerir") → konu şablonu: `[Isı Kaybı & Tesisat] <admin konusu>` ön eki motor tarafından zorunlu eklenir.
- [ ] M3 Gövdede geçerli **abi/tercih yönetimi linki** (Profil → Ayarlar derin bağlantısı veya tek tık `POST /api/v2/profile/preferences {email_marketing_opt_in:false}` imzalı token ile) + "tüm duyuru maillerinizi kapatır" açık açık ifadesi.
- [ ] M4 `POST /api/v2/admin/emails/send` yanıtındaki `skipped_opt_out` sayısı loglanır; kapalılara **tek** deneme bile yapılmaz.
- [ ] M5 İçerik türü kararı (ticari mi, teknik bilgilendirme mi) admin panelinde gönderenden zorunlu tek seçim: `"ticari_iletisim" | "servis_bilgisi"`; `ticari_iletisim` seçilirse İYS kontrol adımı açılır (sağlayıcı bağlı değilse gönderim engellenir — sessiz geçiş yok).
- [ ] M6 Her gönderim `email_logs`'a satır yazar (ECEP/6563 m.11 log zorunluluğu; loglama KVKK m.5/2-f meşru/hukuki yükümlülük).
- [ ] M7 İYS içtihadı: gönderim **onaydan sonra** yapılmalı; "önce gönder, sonra kavra" yok. Opt-in kanıtı = `email_marketing_opt_in` + kayıt anı (B kutusu) + `email_logs`.
- [ ] M8 Şablon motoru `admin_custom` dışı şablonlarla admin gönderimini **reddeder** (`422`), zira `register_verify` vb. şablonlara pazarlama metni enjekte edilmesi sınıf değiştirip kapatma hakkını doğurur (kırmızı çizgi koruması).

### 2.3 İYS (İleti Yönetim Sistemi) ne zaman zorunlu — karar ağacı

```mermaid
flowchart TD
  A[admin_custom gönderimi] --> B{İçerik ticari mi?\ntanıtım/kampanya/ücretli hizmet}
  B -- "Hayır (teknik/servis içi)" --> C[İYS gerekmez\nM3 opt-out linki yine zorunlu]
  B -- Evet --> D{Alıcı gerçek kişi mi?}
  D -- Evet --> E[İYS rıza kaydı + İYS log aktarımı ZORUNLU]
  D -- "Hayır (tüzel kişi)" --> F[Tüzel kişilere İYS zorunluluğu yok\nyine de opt-out M3 zorunlu]
```

> MVP içeriği (ücretsiz araç, tanıtımsız duyuru) tipik olarak "servis_bilgisi"dir → İYS devreye girmez. Ücrete/dayalı satış duyurusu yapıldığı gün M5 zorunlu hale gelir. Karar hukukçu onayına (§6).

---

## 3. Hesabı Silme — KVKK + Mağaza Uyumlu Akış

### 3.1 Mağaza zorunlulukları (D4, D5) ve tasarım karşılığı

| Mağaza kuralı | Uygulama karşılığı |
|---|---|
| Apple 5.1.1(v): hesap oluşturan her uygulama **uygulama içinden** silme sunmak zorunda (yalnız web linki App içi kabul edilmez) | Profil → Ayarlar → **Hesabı Sil** birincil ve yeterli yol (`DELETE /api/v2/profile/account`) |
| Google Play: uygulama içi VEYA kolay erişimli web silme + talebin alındığı ve tamamlandığının kullanıcıya bildirimi | Aynısı + `200 {"deleted": true}` sonrası uygulama içi "Hesabınız kalıcı olarak silindi" son durumu + `LOGIN` ekranına otomatik geçiş; web sürümünde de aynı akış bulunur |
| Mağazalar "onaysız tek dokunuşla silme" istemez ama onay adımı **kolay** olmalı | İki kademeli onay (§3.2) — iki ekranı geçmez, e-posta onayı istenmez (giriş yapılmış oturumda fazladan sürtünme mağaza politikasına aykırı yorumlanabilir) |

### 3.2 Silme akışı (kesin sıra)

1. Profil → Ayarlar → Hesabı Sil (kırmızı ikincilButon).
2. **Açıklama ekranı:** silinecekler özeti + "kalıcıdır, geri alınamaz" + veri saklama notu (e-posta loglarının anonimleştirileceği dürüstçe belirtilir).
3. **Doğrulama adımı:** ece sözleşmesiyle kilitli → `confirm_phrase: "HESABIMI SIL"` (birebir; Türkçe İ'li "SİL" varyantı sunucu `strip().upper()`+Türkçe i/harf katlamasıyla normalize eder) **ve** `password_hash` dolu hesaplarda **şifre zorunlu**; yalnız-Google hesapta şifre alanı gösterilmez, aktif oturum (Login OTP ile açılmış) yeter. Hatalı şifre: `422 INVALID_CREDENTIALS`, sayaç Login OTP rate-limit'iyle aynı.
4. Sunucu işlemi tek transaction'da yürütür (§3.3), `Set-Cookie: ik_session=; Max-Age=0` ile oturumu kapatır.
5. `200 {"deleted": true, "next_step": "login"}` → istemci son durumu gösterir → Login. Silinen hesabın e-postasıyla tekrar kayıt yapılabilir (yeni `user_id`; eski veri kalıntısı devredilmez).

### 3.3 Tablo bazlı silme/anonimleştirme matrisi (ece "Açık Karar 3"ün kapandığı yer)

| Tablo | İşlem | Anında? | Gerekçe |
|---|---|---|---|
| `users` | **Fiziksel sil** (satır DELETE) | Evet | Talep üzerine gecikmesiz silme (m.7/3; Yönetmelik m.10 derhal, en geç 30 gün kuralına üst sınır — biz anında yapıyoruz) |
| `sessions`, `oauth_accounts`, `otp_codes`/`email_verifications`/`password_reset_tokens`, `projects`→`rooms`→`building_elements`→`calculation_snapshots`, `notifications`, `support_tickets` | **`ON DELETE CASCADE` fiziksel sil** (şemadaki FK zinciriyle) | Evet | Kullanıcı içeriğinin tamamı hesapla birlikte yok olur; yedek tutulmaz. `sessions` satırları token hash olsa da kullanıcıya bağlı olduğundan anonim log sayılmaz → silinir |
| `email_logs` | **Anonimleştir:** `user_id → NULL` (FK `ON DELETE SET NULL`), `recipient_email → 'deleted_' || substr(sha256(email),1,16) || '@silindi.invalid'`, `subject` **genel şablon konu başlığıyla değiştirilir** (`admin_custom` gövdeleri silinmez ama subject'ten kişiye özel metin taşınıyorsa maskelenir), `status/sent_by/created_at/template_name` **kalır** | Evet | KVKK: anonim hâle getirilen veri artık kişisel veri değildir (Kanun m.3/1 tanımı, Yönetmelik m.7 teknik karşılığı: yer değiştirme+silme+bilinmez kılma). 6563 m.11 / ECEP log yükümlülüğü **anonim** satırla karşılanır; denetim izi ile silme hakkı çakışmaz. **Ham `recipient_email` hiçbir yedekte kalmaz** (yedek rotasyonu ≤ 30 gün, D2 süre kuralına uyum; "geri yükleme" durumunda satır anonim kalır) |
| `calculation_snapshots.disclaimer` | Konu dışı (satır zaten silinir) | — | — |

**İspat/test beklentileri (tester'a):** silme sonrası (a) `users`/`projects`/`sessions`/`support_tickets` satır sayıları 0; (b) `email_logs`'ta o kullanıcıya ait `user_id` NULL ve `recipient_email LIKE 'deleted_%@silindi.invalid'`; (c) aynı e-posta ile yeni kayıt eski `email_logs` satırlarına bağlanamaz; (d) silinen oturumun `ik_session`'ı ile `GET /api/v2/auth/me` → `401`; (e) silme işleminin ortasında güç kesintisi simülasyonunda (crash-test) transaction rollback: yarım silme kalıntısı yok.

### 3.4 İlgili kişi başvurusu (silme dışı haklar)
Uygulama içi tek yetkili yol hesap silmedir; düzeltme/erişim/itiraz talepleri **Destek formu** (`support_tickets`) üzerinden alınır ve mühendis-ekip 30 gün içinde (Yönetmelik azami süresi) yanıtlar. Ayarlar'da tek satır: "KVKK m.11 haklarınız için Destek formunu kullanın; yanıtlar 30 günü geçmez." (Başvuru formu URL'si/eposta yer tutucusu §6'da).

---

## 4. Mühendislik Sorumluluk Uyarısı (kaldırılamazlık gerekçesi)

### 4.1 Metin (kilitli, tek harfi değişmez)

> **"Ön hesaplama sonucudur, nihai onay yetkili mühendisin sorumluluğundadır."**

### 4.2 Hukuki gerekçe (neden kaldırılamaz)

1. **Standart zorunluluğu ve mesleki sorumluluk rejimi (D6):** Binalarda Enerji Performansı Yönetmeliği (RG 05.12.2008-27075), ısı yalıtım projesinin ve ısıtma tasarım hesabının odasına kayıtlı **yetkili makine mühendisi** sorumluluğunda hazırlanmasını/emir ve denetimini zorunlu kılar; TS 825 (2008) mecburi standarttır. Uygulamanın ürettiği değerler ön hesap olduğu için, uyarısız çıktı "hazır proje" yanılgısı yaratarak mevzuatın öngördüğü mühendislik onay sürecini fiilen devre dışı bırakabilir.
2. **Yaniltma yasağı ve sorumluluktan kurtulma sınırları:** Uyarının kaldırılması, 6098 sayılı TBK haksız fiil/kusur hükümleri ve TCK ilgili sorumluluk rejimlerinde "kullanıcıyı doğru bilgilendirmeme" olarak değerlendirilebilir; uyarı, hizmetin **sınırını açıkça tarif eden tek hukuki kalkandır** — kendisi sorumluluğu sıfırlamaz ama kusur tespitinde belirleyici delildir. Kaldırılması, üretici/kullanıcı arasındaki risk dağılımını sinsi biçimde üreticiye kaydırır; bu yüzden kanal kırmızı çizgisi olarak DB/rapor/API'nin her üç katmanında mühürlenmiştir.
3. **Tüketici/cayma rejimi değil, teknik hizmet uyarısı:** Uyarı bir "sözleşme şartı" değil **ürün güvenliği etiketi** gibidir; bir defa kabul edildi diye sonraki ekranlardan silinmesi metnin sözleşmesel değil bilgilendirici karakterinden gelir (m.10 aydınlatma mantığı). Bu nedenle "kullanıcı bir kere onayladı, artık göstermeyelim" argümanı geçersizdir.

### 4.3 Teknik mühürleme + kabul kontrol listesi

| # | Katman | Zorunluluk | Otomatik kanıt |
|---|---|---|---|
| C1 | Rust motor | Her hesap yanıtı `disclaimer` alanını taşır (motor sabiti; Python/JS tarafı ekleyemez/çıkaramaz — tek motor kuralının güvenlik gerekçesi) | `cargo test` disclaimer assertion |
| C2 | API | Hesap/rapor yanıtlarında disclaimer alanısız `200` yok | pytest (`test_api`) |
| C3 | DB | `calculation_snapshots.disclaimer CHECK (length(trim(disclaimer)) > 0)` (mevcut şema) | `verify_schema_v2.py` |
| C4 | Web/mobil ekranlar | Sonuç kartı + 8 hızlı araç sonucu + PDF/HTML raporda kapatılamaz banner (×/otomatik gizleme/tema bazlı gizleme YOK); koyu temada kontrast AA | UI sözleşme kontrolü + Design Critic görsel denetim |
| C5 | Yazdırma | `@media print`'te üst+alt çift banner, `print-color-adjust: exact` | tarayıcı print testi (tester) |
| C6 | Çevrimdışı mod | Önbellekteki sonuç görüntülenirken de banner DOM'dadır | offline UI testi |
| C7 | Regresyon kilidi | Metni arayan statik kontrol: `grep`/sözleşme betiğinde birebir dize; dize silinirse CI kırmızı | `v2/scripts/check_web_contract.py` benzeri kontrol maddesi |

Kabul kapısı: C1–C7 kanıtları gösterilmeden "uyarı mevcut" denilemez (verification-before-completion).

---

## 5. Dalga 2'ye Devredilen İşler (sahip bazlı, doğrulanabilir)

| # | İş | Sahip | Doğrulama |
|---|---|---|---|
| W1 | `terms_version` formatını ece sözleşmesindeki `2026.1` → `v1.0-2026-12` kalıbına çevir; `422 TERMS_VERSION_OUTDATED` kodunu ekle | ece → mazlum/web | pytest + sözleşme kontrolü |
| W2 | BULGU-1: `email_marketing_opt_in DEFAULT 1` → `DEFAULT 0` + kayıt ekranı B kutusu (öne tanımsız) | asen/mazlum + web | şema testi + UI akış testi |
| W3 | `DELETE /api/v2/profile/account`: §3.2 akış + §3.3 transaction'ı (email_logs anonimleştirme dahil) | mazlum | §3.3 (a)-(e) testlerinin tamamı |
| W4 | `admin_custom` gövdesine zorunlu tercih linki + konu ön eki; gönderen için `ticari_iletisim|servis_bilgisi` seçim alanı | mazlum + web | AC-ADM + M2/M3/M5 testleri |
| W5 | Ayarlar "güvenlik mailleri kapatılamaz" bilgi metni + KVKK m.11 başvuru satırı | web (kopya: duru) | UI sözleşme kontrolü |
| W6 | Aydınlatma metni + Kullanım Koşulları tam metinlerinin hukukçu onayı ve `terms_version` arşiv dosyası | bilge → hukukçu | onaylı PDF arşivi |

---

## 6. Hukukçu Onayı Bekleyen Metinler ve Açık Sorular

1. §1.2 aydınlatma + koşul metin taslakları ve **veri sorumlusu unvanı/iletişimi yer tutucularının gerçek değerleri** (bende yok, uydurmadım).
2. Google aktarımı gerekçesinin "sözleşmenin ifası" olarak savunulabilirliği; SMTP işleyen sözleşmesinin imzası.
3. §2.3 İYS karar ağacının ürün içeriğine uygulanması; İYS sağlayıcı entegrasyonu gerekiyorsa hangi sağlayıcı.
4. `support_tickets` mesaj içeriğinde kullanıcının üçüncü kişi (müşteri) verisi yazma riskine karşı forma uyarı satırı konulması (önerim: evet).
5. Yeniden onay eşiğinde (V5) "hesaplamalar hariç içerik" ayrımının orantılılığı.

---

## 7. Beceri Kararları (`writing-plans`, `verification-before-completion`)

**`writing-plans` kararları:**
- Her kural **dosya/uç nokta/test bağında** yazıldı (K1, V1–V6, M1–M8, C1–C7, W1–W6) — "uygun önlem alın" tipi satır yok; becerinin karar-vermeyen-satır yasağı gereği her madde tek uygulanabilir işe karşılık geliyor.
- Silme matrisi (§3.3) tablo-tablo **işlem + zamanlama + gerekçe** üçlüsüyle verildi; Dalga 2 geliştiricisi ek soru sormadan transaction yazabilir düzey.
- ece'nin "Açık Karar 3"ü (email_logs anonimleştirme mi, cascade mi) bu dokümanda **kapanan karar** olarak bağlandı ve test beklentileri (a)-(e) ile mühürlendi.

**`verification-before-completion` kararları:**
- Teslim öncesi kontrol listesi (bu dokümanı yazdıktan sonra uygulandı): her RG tarihi önceki V1 çalışmasındaki doğrulanmış değerlerle tutarlı; doğrulanamayan mağaza kuralı sürüm numarası verilmeyerek kaynak adı + erişim yöntemiyle yazıldı (uydurma yasağı).
- Schema hizalaması dosyanın kendisinden okunarak yapıldı (`schema_v2.sql` satır satır); asen'in v3 alan adları görev emrindeki tanım olduğu için "görev emriyle hizalı" etiketiyle yazıldı, mevcut şemadaymış gibi iddia edilmedi.
- ece sözleşmesiyle çelişki (`terms_version` örnek değeri) ve asen varsayılanıyla (`DEFAULT 1`) çelişki **teslimden önce fark edilip** W1/W2 olarak açık işe dönüştürüldü; "temiz teslim" süsü verilmedi.

*Ön hesaplama sonucudur, nihai onay yetkili mühendisin sorumluluğundadır.*
