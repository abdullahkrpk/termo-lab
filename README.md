# TermoLab — Isı Kaybı ve Tesisat Hesaplama Uygulaması

TS 825 / TS 2164 ısı kaybı, EN 442 radyatör, boru/hidrolik, pompa, yerden ısıtma,
ısı pompası ve doğalgaz hesaplarını yapan mobil ön yüz (Flutter) + FastAPI backend
+ Rust `isi-kaybi-engine` fizik çekirdeğinden oluşan açık kaynak proje.

🇹🇷 Türkçe | 🇬🇧 [English](#english)

---

## Hakkında

TermoLab, bina ısı kaybı ve tesisat tasarım hesaplarını yapan bir mühendislik
araçıdır. Tüm fizik hesapları yalnızca Rust tabanlı `isi-kaybi-engine` crate'i
üzerinden yapılır; backend veya mobil tarafta ikinci bir fizik motoru yoktur.

Kanal/kurulum kararlarına göre:

- **Mobil:** Flutter (Android), `org.termolab.app` paket kimliği.
- **Backend:** FastAPI/Python, SQLite WAL (`ISI_DB_PATH`), HTTPS API.
- **Fizik motoru:** Rust `isi-kaybi-engine` (dart:ffi üzerinden mobilde çağrılır).
- **Kimlik:** E-posta/şifre + OTP (KVKK/Koşul onayı), Google OAuth (opsiyonel, env ile).
- **Rapor:** PDF rapor üretimi (Rust motor çıktısından radyatör önerileri dahil).

## Başlarken

### 1. Depoyu klonlayın

```bash
git clone https://github.com/abdullahkrpk/termo-lab.git
cd termo-lab
```

### 2. Backend (FastAPI)

```bash
cd backend
cp .env.example .env   # .env'i düzenleyin: IK_TOKEN_SECRET, ISI_DB_PATH vb.
python -m venv .venv
source .venv/bin/activate   # Windows: .venv\Scripts\activate
pip install -r requirements.txt
python init_empty.py        # Boş SQLite şemasını oluşturur (ilk kez)
uvicorn app:app --reload    # varsayılan http://127.0.0.1:8080
```

Gerekli ortam değişkenleri için `.env.example` dosyasına bakın. `IK_TOKEN_SECRET`
en az 32 karakterli bir rastgele dize olmalıdır.

### 3. Rust fizik motoru

```bash
cd engine
cargo build --release
```

Derlenen kütüphane backend'in `ISI_ENGINE_LIB` ortam değişkeni ve mobil
uygulamanın yapılandırması üzerinden kullanılır.

### 4. Mobil (Flutter)

```bash
cd mobile
flutter pub get
flutter run
```

Mobil uygulama varsayılan olarak yerel backend'e (`127.0.0.1:8080` /
Android emülatörü için `10.0.2.2:8080`) bağlanır. Canlı sunucu için
`AppConfig.validateApiBaseUrl` ile HTTPS zorunluluğu uygulanır.

## Veritabanı

Gerçek kullanıcı veritabanı (`isi_kaybi_v2.db`) depoya dahil **değildir**.
`db/schema_v2.sql` dosyası boş şemayı içerir; `deploy/init_empty.py` ile
özel dizinde boş bir veritabanı oluşturulabilir ve `ISI_DB_PATH` ile gösterilir.

## Güvenlik

- Şifreler Argon2id ile özetlenir.
- Tokenlar ve ortam sırları (SMTP, Google OAuth, `IK_TOKEN_SECRET`) asla depoya
  yazılmaz; `.env` / cPanel ortam değişkenleriyle sağlanır.
- Gerçek veritabanı, session tokenları, OTP kodları ve IP adresleri yayından
  önce temizlenmiştir.

Güvenlik bildirimi için [`SECURITY.md`](SECURITY.md) dosyasına bakın.

## Katkıda Bulunanlar

Bu proje insan mühendisliği ve yapay zekâ iş birliği ile geliştirilmiştir:

- **Abdullah Kırpık** ([@abdullahkrpk](https://github.com/abdullahkrpk)) — Proje Sahibi & Mühendislik
- **Claude** (Anthropic) — Mimari & Geliştirme Katkısı
- **Gemini** (Google) — Arayüz, Dağıtım & Optimizasyon Katkısı
- **GPT** (OpenAI) — Geliştirme & Teknik Katkı

## Lisans

[MIT Lisansı](LICENSE).

---

## English

TermoLab — Heat Loss and Installation Calculation Application.

- Mobile: Flutter (Android)
- Backend: FastAPI/Python, SQLite WAL
- Physics engine: Rust `isi-kaybi-engine` (dart:ffi)
- Auth: Email/password + OTP, optional Google OAuth

### Contributors

- **Abdullah Kırpık** ([@abdullahkrpk](https://github.com/abdullahkrpk))
- **Claude** (Anthropic)
- **Gemini** (Google)
- **GPT** (OpenAI)

See the Turkish section above for setup instructions. Contributions welcome.
