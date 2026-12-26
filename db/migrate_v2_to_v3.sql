-- ============================================================================
-- Isı Kaybı ve Tesisat Uygulaması — v2 -> v3 Yükseltme Betiği
-- Hedef   : user_version = 2 olan veritabanlarını user_version = 3'e taşır.
-- Kullanım: sqlite3 isi_kaybi_v2.db < migrate_v2_to_v3.sql
--           (veya Python: conn.executescript(open(...).read()))
--
-- Güvenlik kuralları:
--   * Yalnız EKLEME/YENİDEN ADLANDIRMA/DÖNÜŞTÜRME; kullanıcı/proje verisi
--     silinmez. Yalnızca işlevi otp_codes'a devredilen iki eski tablo düşürülür
--     ve satırları ÖNCE otp_codes'a taşınır.
--   * Çalıştırmadan önce dosya yedeği alın (kopya almak yeterli):
--     Copy-Item isi_kaybi_v2.db isi_kaybi_v2.db.bak
--   * Betik sonundaki user_version damgası 3 olur; tekrar çalıştırma FK/UNIQUE
--     hatası verir (kolon zaten var) — yani tek seferliktir, sessiz çift
--     çalıştırma yapmaz.
-- ============================================================================

BEGIN TRANSACTION;

-- 1) users: tercih, rol, KVKK onay ve kullanım tipi alanları -----------------
-- ALTER TABLE ADD COLUMN NOT NULL DEFAULT sabit değeri mevcut satırlara yazar.
ALTER TABLE users ADD COLUMN usage_type TEXT
    CHECK (usage_type IS NULL OR usage_type IN ('Ticari', 'Bireysel'));
ALTER TABLE users ADD COLUMN role TEXT NOT NULL DEFAULT 'user'
    CHECK (role IN ('user', 'admin'));
ALTER TABLE users ADD COLUMN theme_preference TEXT NOT NULL DEFAULT 'system'
    CHECK (theme_preference IN ('light', 'dark', 'system'));
ALTER TABLE users ADD COLUMN terms_accepted_at TEXT;
ALTER TABLE users ADD COLUMN terms_version TEXT;
ALTER TABLE users ADD COLUMN email_marketing_opt_in INTEGER NOT NULL DEFAULT 0
    CHECK (email_marketing_opt_in IN (0, 1));
ALTER TABLE users ADD COLUMN in_app_notifications_enabled INTEGER NOT NULL DEFAULT 1
    CHECK (in_app_notifications_enabled IN (0, 1));
-- NOT: company / chamber_no bilinçli olarak YOK (KVKK + ürün kırmızı çizgisi).

CREATE INDEX IF NOT EXISTS idx_users_role ON users (role);

-- 2) sessions: cihaz/ağ bilgisi ----------------------------------------------
-- v2'deki device_label v3'te device_info adını alır (veri korunur).
ALTER TABLE sessions RENAME COLUMN device_label TO device_info;
ALTER TABLE sessions ADD COLUMN ip_address TEXT;

-- 3) otp_codes: iki eski tek-kullanım tablosunun birleşimi --------------------
CREATE TABLE otp_codes (
    id             TEXT PRIMARY KEY,
    user_id        TEXT NOT NULL
                   REFERENCES users (id) ON DELETE CASCADE,
    purpose        TEXT NOT NULL
                   CHECK (purpose IN ('register_verify', 'login_otp', 'password_reset')),
    code_hash      TEXT NOT NULL UNIQUE
                   CHECK (length(code_hash) = 64),
    created_at     TEXT NOT NULL,
    expires_at     TEXT NOT NULL,
    used_at        TEXT,
    invalidated_at TEXT,
    attempt_count  INTEGER NOT NULL DEFAULT 0
                   CHECK (attempt_count BETWEEN 0 AND 5),
    sent_ip        TEXT,
    user_agent     TEXT,
    CHECK (expires_at > created_at)
);

-- Eski kayıt doğrulama kodları (v2 email_verifications) -> purpose='register_verify'
-- v2 deneme üst sınırı 10'du; v3 kuralı 5 — sayım 5'e kenetlenir (MIN).
INSERT INTO otp_codes (id, user_id, purpose, code_hash, created_at, expires_at,
                       used_at, attempt_count)
SELECT id, user_id, 'register_verify', code_hash, created_at, expires_at,
       used_at, MIN(attempts, 5)
  FROM email_verifications;

-- Eski şifre sıfırlama kodları (v2 password_reset_tokens) -> purpose='password_reset'
INSERT INTO otp_codes (id, user_id, purpose, code_hash, created_at, expires_at,
                       used_at, attempt_count)
SELECT id, user_id, 'password_reset', token_hash, created_at, expires_at,
       used_at, MIN(attempt_count, 5)
  FROM password_reset_tokens;

CREATE INDEX idx_otp_user_purpose ON otp_codes (user_id, purpose, created_at DESC);
CREATE INDEX idx_otp_sent_ip      ON otp_codes (sent_ip, created_at DESC);
CREATE INDEX idx_otp_expiry       ON otp_codes (expires_at);

DROP TABLE email_verifications;
DROP TABLE password_reset_tokens;

-- 4) notifications — uygulama içi bildirim + kritik banner --------------------
CREATE TABLE notifications (
    id                   TEXT PRIMARY KEY,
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
    expires_at           TEXT,
    target_scope         TEXT NOT NULL DEFAULT 'user'
                         CHECK (target_scope IN ('all', 'segment', 'user')),
    created_at           TEXT NOT NULL
);

CREATE INDEX idx_notifications_user_unread
    ON notifications (user_id, is_read, created_at DESC);
CREATE INDEX idx_notifications_critical
    ON notifications (created_at DESC) WHERE priority = 'critical_banner';

-- 5) support_tickets — Destek / Hata Bildir -----------------------------------
CREATE TABLE support_tickets (
    id          TEXT PRIMARY KEY,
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

CREATE INDEX idx_tickets_status_created
    ON support_tickets (status, created_at DESC);
CREATE INDEX idx_tickets_user ON support_tickets (user_id);

-- 6) email_logs — gönderim denetim izi (hesap silinse de kalır) ---------------
CREATE TABLE email_logs (
    id               TEXT PRIMARY KEY,
    user_id          TEXT REFERENCES users (id) ON DELETE SET NULL,
    recipient_email  TEXT NOT NULL,
    template_name    TEXT NOT NULL
                     CHECK (template_name IN ('register_verify', 'login_otp',
                                              'password_reset', 'welcome',
                                              'admin_custom')),
    subject          TEXT NOT NULL,
    status           TEXT NOT NULL DEFAULT 'sent'
                     CHECK (status IN ('sent', 'failed', 'dev_preview')),
    provider_ref     TEXT,
    error_message    TEXT,
    sent_by_admin_id TEXT REFERENCES users (id) ON DELETE SET NULL,
    created_at       TEXT NOT NULL
);

CREATE INDEX idx_email_logs_created  ON email_logs (created_at DESC);
CREATE INDEX idx_email_logs_template ON email_logs (template_name, created_at DESC);
CREATE INDEX idx_email_logs_user     ON email_logs (user_id);

-- 7) projects auto-save: API updated_at tazelemezse tetikleyici tazeler -------
CREATE TRIGGER trg_projects_touch
AFTER UPDATE ON projects
FOR EACH ROW
WHEN NEW.updated_at = OLD.updated_at
BEGIN
    UPDATE projects
       SET updated_at = strftime('%Y-%m-%dT%H:%M:%SZ', 'now')
     WHERE id = NEW.id;
END;

-- 8) Sürüm damgası -------------------------------------------------------------
PRAGMA user_version = 3;

COMMIT;
