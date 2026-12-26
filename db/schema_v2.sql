-- ============================================================================
-- Isı Kaybı ve Tesisat Uygulaması — V2 SQLite Şeması (v3 sözleşmesi)
-- Sürüm   : 3  (PRAGMA user_version = 3)
-- Motor   : SQLite WAL modu; her bağlantıda PRAGMA foreign_keys = ON
--           (bağlantı kurucusu uygular; bu dosya yalnızca DDL içerir).
-- Yükseltme: mevcut user_version=2 veritabanları v2/db/migrate_v2_to_v3.sql
--            ile veri kaybı olmadan bu sürüme taşınır.
-- Doğrulama: v2/db/verify_schema_v2.py (FAZ A taze şema + FAZ B migrasyon).
--
-- Kesin Ürün Kuralları (specs/pasted-text*.txt + kanal kırmızı çizgileri):
--   * Onboarding zorunlu 3 alan: full_name + usage_type (Ticari/Bireysel) +
--     profession_group (6 değer). Firma adı (company) ve MMO Sicil No
--     (chamber_no) KESİNLİKLE saklanmaz — sütun YOKTUR; doğrulama betiği
--     users sütun kümesini birebir minimal listeyle denetler.
--   * Misafir girişi yok; oturumlar sessions, OTP'ler tek otp_codes tablosunda.
--   * Ham şifre/OTP saklanmaz: password_hash = Argon2id, code_hash/token_hash
--     = SHA-256 hex özeti (64 karakter CHECK'i).
--   * E-posta uygulama katmanında Unicode-aware küçük harfe normalize edilir
--     (SQLite lower() Türkçe 'İ'yi çevirmez).
--   * email_logs kullanıcı silinsa da kalır (ON DELETE SET NULL, denetim izi);
--     diğer her şey CASCADE ile silinir (KVKK Hesabı Sil).
--
-- Teknik not: SQLite 3.50.4 derlemesinde tablo düzeyli CHECK kısıtları kolon
-- tanımlarından SONRA gelmelidir; tüm tablo düzeyli CHECK'ler sonda yazılır.
-- ============================================================================

PRAGMA foreign_keys = ON;

-- ---------------------------------------------------------------------------
-- users — tek kimlik tablosu. Google-only hesap: password_hash NULL +
-- oauth_accounts kaydı. role yalnız 'user'|'admin' (RBAC kontrol paneli).
-- NOT: marketing_opt_in varsayılanı görev tanımındaki sözleşmedir (1);
-- KVKK açık rıza yorumu değişirse DEFAULT 0'a çekmek tek migrasyondur.
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS users (
    id                            TEXT PRIMARY KEY,        -- "usr_<uuid>"
    email                         TEXT NOT NULL UNIQUE
                                  CHECK (email LIKE '%_@_%._%' AND length(email) <= 254),
    email_verified                INTEGER NOT NULL DEFAULT 0
                                  CHECK (email_verified IN (0, 1)),
    password_hash                 TEXT,                    -- Argon2id; Google-only: NULL
    full_name                     TEXT                     -- onboarding alanı 1
                                  CHECK (full_name IS NULL OR
                                         length(full_name) BETWEEN 2 AND 80),
    usage_type                    TEXT                     -- onboarding alanı 2
                                  CHECK (usage_type IS NULL OR
                                         usage_type IN ('Ticari', 'Bireysel')),
    profession_group              TEXT                     -- onboarding alanı 3
                                  CHECK (profession_group IS NULL OR profession_group IN
                                    ('Makina Mühendisi',
                                     'Tesisat Ustası / Tekniker',
                                     'Mimar / İnşaat',
                                     'Firma / Taahhüt',
                                     'Öğrenci / Akademik',
                                     'Diğer')),
    role                          TEXT NOT NULL DEFAULT 'user'
                                  CHECK (role IN ('user', 'admin')),
    theme_preference              TEXT NOT NULL DEFAULT 'system'
                                  CHECK (theme_preference IN ('light', 'dark', 'system')),
    terms_accepted_at             TEXT,                    -- KVKK/Koşul onay anı (ISO-8601)
    terms_version                 TEXT,                    -- onaylanan metin sürümü ("v1.0-2026-12")
    email_marketing_opt_in        INTEGER NOT NULL DEFAULT 0
                                  CHECK (email_marketing_opt_in IN (0, 1)),
    in_app_notifications_enabled  INTEGER NOT NULL DEFAULT 1
                                  CHECK (in_app_notifications_enabled IN (0, 1)),
    onboarding_completed          INTEGER NOT NULL DEFAULT 0
                                  CHECK (onboarding_completed IN (0, 1)),
    created_at                    TEXT NOT NULL,           -- ISO-8601 UTC
    updated_at                    TEXT NOT NULL            -- ISO-8601 UTC
);

CREATE INDEX IF NOT EXISTS idx_users_email ON users (email);
CREATE INDEX IF NOT EXISTS idx_users_role  ON users (role);

-- ---------------------------------------------------------------------------
-- oauth_accounts — dış sağlayıcı bağları (MVP: yalnızca Google OIDC `sub`).
-- Google hesap eşleştirme bu UNIQUE üzerine kurulur; aynı sub tek hesaba bağlanır.
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS oauth_accounts (
    id               TEXT PRIMARY KEY,                     -- "oau_<uuid>"
    provider         TEXT NOT NULL CHECK (provider = 'google'),
    provider_user_id TEXT NOT NULL,                        -- Google `sub` claim
    user_id          TEXT NOT NULL
                     REFERENCES users (id) ON DELETE CASCADE,
    created_at       TEXT NOT NULL,
    UNIQUE (provider, provider_user_id)
);

CREATE INDEX IF NOT EXISTS idx_oauth_user_id ON oauth_accounts (user_id);

-- ---------------------------------------------------------------------------
-- sessions — refresh token oturumları (rotasyon + "tüm cihazlardan çıkış").
-- token_hash ham token DEĞİL, SHA-256 hex özetidir.
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS sessions (
    id              TEXT PRIMARY KEY,                      -- "ses_<uuid>"
    user_id         TEXT NOT NULL
                    REFERENCES users (id) ON DELETE CASCADE,
    token_hash      TEXT NOT NULL UNIQUE
                    CHECK (length(token_hash) = 64),
    device_info     TEXT,                                  -- "Chrome / Windows" gibi
    ip_address      TEXT,
    created_at      TEXT NOT NULL,
    expires_at      TEXT NOT NULL,
    last_used_at    TEXT,
    revoked_at      TEXT,
    replaced_by_id  TEXT REFERENCES sessions (id) ON DELETE SET NULL,
    CHECK (expires_at > created_at)
);

CREATE INDEX IF NOT EXISTS idx_sessions_user_id    ON sessions (user_id, expires_at DESC);
CREATE INDEX IF NOT EXISTS idx_sessions_token_hash ON sessions (token_hash);

-- ---------------------------------------------------------------------------
-- otp_codes — ORTAK tek kullanımlık kod tablosu (kayıt / login OTP / sıfırlama)
-- Kurallar: 5-10 dk süre (expires_at), max 5 deneme (attempt_count CHECK),
-- resend rate-limit sorguları (user_id, purpose, created_at) ve
-- (sent_ip, created_at) indekslerinden hızlıca okunur.
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS otp_codes (
    id             TEXT PRIMARY KEY,                       -- "otp_<uuid>"
    user_id        TEXT NOT NULL
                   REFERENCES users (id) ON DELETE CASCADE,
    purpose        TEXT NOT NULL
                   CHECK (purpose IN ('register_verify', 'login_otp', 'password_reset')),
    code_hash      TEXT NOT NULL UNIQUE
                   CHECK (length(code_hash) = 64),         -- SHA-256 hex (6 haneli kodun özeti)
    created_at     TEXT NOT NULL,
    expires_at     TEXT NOT NULL,
    used_at        TEXT,
    invalidated_at TEXT,                                   -- 5. hatada / resend'de iptal
    attempt_count  INTEGER NOT NULL DEFAULT 0
                   CHECK (attempt_count BETWEEN 0 AND 5),
    sent_ip        TEXT,
    user_agent     TEXT,
    CHECK (expires_at > created_at)
);

CREATE INDEX IF NOT EXISTS idx_otp_user_purpose
    ON otp_codes (user_id, purpose, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_otp_sent_ip
    ON otp_codes (sent_ip, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_otp_expiry
    ON otp_codes (expires_at);

-- ---------------------------------------------------------------------------
-- notifications — uygulama içi bildirimler + kritik admin banner'ı.
-- target_scope gönderim hedefinin denetim kaydıdır (all|segment|user);
-- kullanıcı bazlı teslim satır olarak kullanıcıya yazılır.
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS notifications (
    id                   TEXT PRIMARY KEY,                 -- "ntf_<uuid>"
    user_id              TEXT NOT NULL
                         REFERENCES users (id) ON DELETE CASCADE,
    created_by_admin_id  TEXT REFERENCES users (id) ON DELETE SET NULL,
    title                TEXT NOT NULL CHECK (length(trim(title)) > 0),
    body                 TEXT NOT NULL,
    priority             TEXT NOT NULL DEFAULT 'normal'
                         CHECK (priority IN ('normal', 'critical_banner')),
    action_url           TEXT,
    is_read              INTEGER NOT NULL DEFAULT 0 CHECK (is_read IN (0, 1)),
    read_at              TEXT,
    expires_at           TEXT,                             -- NULL = süresiz
    target_scope         TEXT NOT NULL DEFAULT 'user'
                         CHECK (target_scope IN ('all', 'segment', 'user')),
    created_at           TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_notifications_user_unread
    ON notifications (user_id, is_read, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_notifications_critical
    ON notifications (created_at DESC) WHERE priority = 'critical_banner';

-- ---------------------------------------------------------------------------
-- support_tickets — Destek / Hata Bildir formu (admin paneline düşer).
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS support_tickets (
    id          TEXT PRIMARY KEY,                          -- "tkt_<uuid>"
    user_id     TEXT NOT NULL
                REFERENCES users (id) ON DELETE CASCADE,
    category    TEXT NOT NULL
                CHECK (category IN ('bug', 'support', 'feature', 'other')),
    subject     TEXT NOT NULL
                CHECK (length(trim(subject)) > 0 AND length(subject) <= 200),
    message     TEXT NOT NULL CHECK (length(trim(message)) > 0),
    status      TEXT NOT NULL DEFAULT 'open'
                CHECK (status IN ('open', 'in_progress', 'resolved', 'closed')),
    admin_note  TEXT,
    created_at  TEXT NOT NULL,
    updated_at  TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_tickets_status_created
    ON support_tickets (status, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_tickets_user ON support_tickets (user_id);

-- ---------------------------------------------------------------------------
-- email_logs — her e-posta gönderiminin denetim izi (5 şablon + DEV önizleme).
-- user_id ON DELETE SET NULL: hesap silinsa bile log kalır (KVKK saklama
-- yükümlülüğü / misafir kullanımı yok); kişisel içerik subject'te tutulmaz.
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS email_logs (
    id               TEXT PRIMARY KEY,                     -- "eml_<uuid>"
    user_id          TEXT REFERENCES users (id) ON DELETE SET NULL,
    recipient_email  TEXT NOT NULL,
    template_name    TEXT NOT NULL
                     CHECK (template_name IN ('register_verify', 'login_otp',
                                              'password_reset', 'welcome',
                                              'admin_custom')),
    subject          TEXT NOT NULL,
    status           TEXT NOT NULL DEFAULT 'sent'
                     CHECK (status IN ('sent', 'failed', 'dev_preview')),
    provider_ref     TEXT,                                 -- SMTP/API sağlayıcı kimliği
    error_message    TEXT,
    sent_by_admin_id TEXT REFERENCES users (id) ON DELETE SET NULL,
    created_at       TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_email_logs_created
    ON email_logs (created_at DESC);
CREATE INDEX IF NOT EXISTS idx_email_logs_template
    ON email_logs (template_name, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_email_logs_user ON email_logs (user_id);

-- ---------------------------------------------------------------------------
-- projects — kullanıcıya bağlı projeler (IDOR: user_id NOT NULL).
-- Yeni kullanıcıya hiçbir satır tohumlanmaz (temiz boş başlangıç).
-- updated_at auto-save imzasıdır; API tazelemezse tetikleyici tazeler.
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS projects (
    id                        TEXT PRIMARY KEY,            -- "prj_<uuid>"
    user_id                   TEXT NOT NULL
                              REFERENCES users (id) ON DELETE CASCADE,
    name                      TEXT NOT NULL CHECK (length(trim(name)) > 0),
    province                  TEXT,
    district                  TEXT,
    settlement_name           TEXT,
    design_temp_c             REAL,
    windy_region              INTEGER NOT NULL DEFAULT 0 CHECK (windy_region IN (0, 1)),
    operation_mode            INTEGER CHECK (operation_mode IS NULL OR operation_mode IN (1, 2, 3)),  -- TS 2164 Çiz. 3.8
    total_floors              INTEGER CHECK (total_floors IS NULL OR total_floors >= 1),
    regime                    TEXT NOT NULL DEFAULT '75/65/20',
    unit                      TEXT NOT NULL DEFAULT 'W'
                              CHECK (unit IN ('W', 'kW', 'kcal/h')),
    settlement_override_note  TEXT,                        -- şüpheli ilçe mühendis onayı
    created_at                TEXT NOT NULL,
    updated_at                TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_projects_user_updated
    ON projects (user_id, updated_at DESC);

CREATE TRIGGER IF NOT EXISTS trg_projects_touch
AFTER UPDATE ON projects
FOR EACH ROW
WHEN NEW.updated_at = OLD.updated_at
BEGIN
    UPDATE projects
       SET updated_at = strftime('%Y-%m-%dT%H:%M:%SZ', 'now')
     WHERE id = NEW.id;
END;

-- ---------------------------------------------------------------------------
-- rooms — mahaller (Şartname §9 "Room")
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS rooms (
    id                       TEXT PRIMARY KEY,             -- "rm_<uuid>"
    project_id               TEXT NOT NULL
                             REFERENCES projects (id) ON DELETE CASCADE,
    name                     TEXT NOT NULL CHECK (length(trim(name)) > 0),
    floor_no                 INTEGER,
    indoor_temp_c            REAL,
    area_m2                  REAL CHECK (area_m2 IS NULL OR area_m2 > 0),
    height_m                 REAL CHECK (height_m IS NULL OR height_m > 0),
    orientation              TEXT,
    corner_two_window_walls  INTEGER NOT NULL DEFAULT 0 CHECK (corner_two_window_walls IN (0, 1)),
    building_exposure        TEXT,
    building_layout          TEXT,
    radiator_pref_json       TEXT
);

CREATE INDEX IF NOT EXISTS idx_rooms_project_id ON rooms (project_id);

-- ---------------------------------------------------------------------------
-- building_elements — yapı elemanları (Çizelge 3.2: DD İD Ta Dö TP ÇP ÇCP İK DK BK)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS building_elements (
    id                TEXT PRIMARY KEY,                    -- "el_<uuid>"
    room_id           TEXT NOT NULL
                      REFERENCES rooms (id) ON DELETE CASCADE,
    symbol            TEXT NOT NULL
                      CHECK (symbol IN ('DD','İD','Ta','Dö','TP','ÇP','ÇCP','İK','DK','BK')),
    orientation       TEXT,
    gross_area_m2     REAL NOT NULL CHECK (gross_area_m2 >= 0),
    deducted_area_m2  REAL NOT NULL DEFAULT 0 CHECK (deducted_area_m2 >= 0),
    k_kcal_m2h_c      REAL CHECK (k_kcal_m2h_c IS NULL OR k_kcal_m2h_c >= 0),
    u_w_m2k           REAL CHECK (u_w_m2k IS NULL OR u_w_m2k >= 0),
    adjacent_temp_c   REAL,
    infiltration_json TEXT,
    layers_json       TEXT,
    -- Rust motorunun INVALID_NET_AREA (422) kararıyla birebir: motorun
    -- reddedeceği satır DB'ye hiç giremez. Tablo CHECK'i sonda (3.50.4).
    CHECK (gross_area_m2 > deducted_area_m2)
);

CREATE INDEX IF NOT EXISTS idx_elements_room_id ON building_elements (room_id);

-- ---------------------------------------------------------------------------
-- calculation_snapshots — Rust motoru sonuç anlık görüntüleri
-- disclaimer ZORUNLU ve boş olamaz (kapatılamaz mühendislik uyarısı).
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS calculation_snapshots (
    id                  TEXT PRIMARY KEY,                  -- "snap_<uuid>"
    project_id          TEXT NOT NULL
                        REFERENCES projects (id) ON DELETE CASCADE,
    result_json         TEXT NOT NULL,                     -- motorun serde JSON çıktısı (aynen)
    total_heat_load_w   REAL,
    bom_json            TEXT,                              -- metraj (BOM)
    disclaimer          TEXT NOT NULL CHECK (length(trim(disclaimer)) > 0),
    calculated_at       TEXT NOT NULL,
    created_at          TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_snapshots_project_calculated
    ON calculation_snapshots (project_id, calculated_at DESC);

-- Şema sürümü damgası (v3)
PRAGMA user_version = 3;
