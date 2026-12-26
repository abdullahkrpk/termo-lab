# V2 Backend (FastAPI)

TS 825 / TS 2164 hesaplama uygulamasinin V2 sunucusu. Tum fizik hesaplari
`v2/engine` altindaki saf Rust crate'inden (`isi-kaybi-engine`) gelir; Python
tarafinda ikinci bir hesap motoru yoktur.

## Calistirma

```powershell
# Depo kökü
$env:ENV = "development"
$env:ISI_DB_PATH = "<kendi-private-diziniz>\isi.db"
python -m uvicorn backend.app:app --host 127.0.0.1 --port 8080
```

- API kök adresi: `http://127.0.0.1:8080/api/v2`
- Veritabanı: `ISI_DB_PATH` ile gösterilen SQLite dosyası (web dizini dışında)
- `ENV` varsayılanı **production**'dır (fail-closed). `production` iken
  `IK_TOKEN_SECRET` en az 32 karakterli olmalıdır; yoksa/zayifsa sunucu başlatılmaz.
  Yerel geliştirme için `ENV=development` kullanın.
- Ortam değişkenleri için `.env.example` dosyasına bakın:
  - `ENV`, `IK_TOKEN_SECRET`, `IK_DEV_OTP`, `ISI_DB_PATH`
  - `ISI_ENGINE_LIB`: Rust DLL yolu (varsayılan `engine/target/release/isi_kaybi_engine.dll`)
  - `GOOGLE_CLIENT_ID` / `GOOGLE_CLIENT_SECRET` / `GOOGLE_REDIRECT_URI`: opsiyonel OIDC

## Testler

```powershell
python -m pytest backend/tests -q
```

Kapsam (94 test): kayit + KVKK/kosul onayi, 6 haneli OTP (10 dk, 5 deneme,
60 sn resend), Login OTP, dogrulanmamis hesap kurtarma, tek kullanimlik sifre
sifirlama, Google OIDC `email_verified` + pre-hijacking korumasi, enumeration
notr yanitlari, 3 alanli onboarding + firma/MMO 422, tercihler/sifre
degistirme/hesap silme (email_logs anonimlestirme), proje
arama/cogaltma/auto-save/IDOR, 4 bayrakli ilce, Rust koprusu, 8 hizli arac,
HTML rapor mahal Qh, son hesap anlik goruntusu, rehber JSON, bildirim merkezi,
destek talepleri, admin RBAC/bildirim/ozel mail/loglar, 5 mail sablonu,
guvenlik basliklari, chunked 256 KB govde siniri ve fail-closed ENV.

## Mimari

```
backend/
├── app.py          # FastAPI rotalari + guvenlik middleware + statik sunum
├── db.py           # SQLite baglantisi (WAL, foreign_keys) + sema kurulumu
├── security.py     # Argon2id, SHA-256 token/kod, e-posta normalize, hiz siniri
├── rust_bridge.py  # ctypes C ABI koprusu (tek fizik kaynagi)
└── tests/          # pytest paketi
```

## API ozeti

| Alan | U?lar |
|---|---|
| Auth | `register`, `verify-email`, `resend-code`, `login`, `logout`, `me`, `google/start`, `google/callback`, `forgot-password`, `reset-password` |
| Profil | `PUT/POST /profile` (yalniz `full_name` + `profession_group`) |
| Referans | `GET /reference/locations` (548), `GET /reference/materials` (190) |
| Proje | `GET/POST /projects`, `GET/DELETE /projects/{id}` ve mahal/eleman uclari |
| Hesap | `POST /projects/{id}/calculate`, `POST /calc/tool`, `GET /projects/{id}/report` |

Zorunlu uyari her hesap yanitinda, DB anlik goruntusunde ve HTML raporda aynen yer alir:

> Ön hesaplama sonucudur, nihai onay yetkili mühendisin sorumluluğundadır.
