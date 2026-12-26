"""Ozel markali e-posta motoru (5 sablon).

Sablonlar: register_verify, login_otp, password_reset, welcome, admin_custom.

- SMTP ortam degiskenleri varsa gercek gonderim yapilir.
- Yoksa DEV onizleme: icerik doner, durum `dev_preview` olarak loglanir.
- Her gonderim (basarili/basarisiz/onizleme) `email_logs` tablosuna yazilir.
- Guvenlik/OTP sablonlarina pazarlama icerigi enjekte edilemez.
"""

from __future__ import annotations

import os
import smtplib
import sqlite3
import uuid
from dataclasses import dataclass
from email.message import EmailMessage
from typing import Any

from . import db

TEMPLATE_KEYS = (
    "register_verify",
    "login_otp",
    "password_reset",
    "welcome",
    "admin_custom",
)
SECURITY_TEMPLATES = {"register_verify", "login_otp", "password_reset"}

BRAND = "Isı Kaybı"
PAPER = "#F5F1EA"
INK = "#221D15"
COPPER = "#96450A"
MUTED = "#5C5445"
BORDER = "#E9E3D7"

SUBJECTS = {
    "register_verify": "E-posta adresini doğrula",
    "login_otp": "Giriş doğrulama kodun",
    "password_reset": "Şifre sıfırlama kodun",
    "welcome": "Isı Kaybı'na hoş geldin",
    "admin_custom": "Isı Kaybı duyurusu",
}


@dataclass
class MailResult:
    template_key: str
    recipient: str
    status: str
    subject: str
    html: str
    text: str
    provider_ref: str | None = None
    error: str | None = None


def _layout(title: str, intro: str, body_html: str, footer: str = "") -> str:
    return f"""<!doctype html>
<html lang="tr"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title}</title></head>
<body style="margin:0;padding:24px;background:{PAPER};font-family:'Segoe UI',Arial,sans-serif;color:{INK}">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0">
<tr><td align="center">
<table role="presentation" width="100%" style="max-width:560px;background:#FFFFFF;border:1px solid {BORDER};border-radius:16px;padding:32px">
<tr><td>
<p style="margin:0 0 8px;font-size:12px;letter-spacing:.08em;text-transform:uppercase;color:{COPPER};font-weight:600">{BRAND}</p>
<h1 style="margin:0 0 16px;font-size:24px;line-height:1.25">{title}</h1>
<p style="margin:0 0 20px;font-size:15px;line-height:1.6;color:{MUTED}">{intro}</p>
{body_html}
<p style="margin:24px 0 0;font-size:12px;line-height:1.5;color:{MUTED}">{footer}</p>
</td></tr></table>
<p style="max-width:560px;margin:16px auto 0;font-size:11px;line-height:1.5;color:{MUTED};text-align:center">
Ön hesaplama sonucudur, nihai onay yetkili mühendisin sorumluluğundadır.
</p>
</td></tr></table>
</body></html>"""


def _code_block(code: str) -> str:
    digits = "".join(
        f'<span style="display:inline-block;width:44px;height:56px;line-height:56px;'
        f'margin-right:6px;border:1px solid {BORDER};border-radius:12px;'
        f'text-align:center;font-size:26px;font-weight:700;font-family:Consolas,monospace">{d}</span>'
        for d in code
    )
    return (
        f'<div style="margin:8px 0 20px">{digits}</div>'
        f'<p style="margin:0;font-size:13px;color:{MUTED}">Kod 10 dakika geçerlidir. '
        "Bu kodu kimseyle paylaşma; ekip üyelerimiz senden kod istemez.</p>"
    )


def render(template_key: str, *, code: str | None = None, name: str | None = None,
           subject: str | None = None, body_html: str | None = None,
           body_text: str | None = None, device: str | None = None) -> MailResult:
    if template_key not in TEMPLATE_KEYS:
        raise ValueError(f"Bilinmeyen sablon: {template_key}")

    if template_key == "register_verify":
        html = _layout("E-posta adresini doğrula",
                       "Kayıt işlemini tamamlamak için aşağıdaki 6 haneli kodu gir.",
                       _code_block(code or ""))
        text = f"E-posta doğrulama kodun: {code}\nKod 10 dakika geçerlidir."
        subj = SUBJECTS[template_key]
    elif template_key == "login_otp":
        where = device or "bilinmeyen cihaz"
        html = _layout("Giriş doğrulama kodun",
                       "Hesabına giriş yapmak için aşağıdaki kodu gir.",
                       _code_block(code or "") +
                       f'<p style="margin:16px 0 0;font-size:13px;color:{MUTED}">'
                       f"İstek: {where}. Bu girişi sen yapmadıysan şifreni değiştir.</p>")
        text = f"Giriş doğrulama kodun: {code}\nIstek: {where}\nKod 10 dakika gecerlidir."
        subj = SUBJECTS[template_key]
    elif template_key == "password_reset":
        html = _layout("Şifre sıfırlama kodun",
                       "Şifreni yenilemek için aşağıdaki kodu gir.",
                       _code_block(code or "") +
                       f'<p style="margin:16px 0 0;font-size:13px;color:{MUTED}">'
                       "Bu isteği sen yapmadıysan bu e-postayı yok say; şifren değişmez.</p>")
        text = f"Sifre sifirlama kodun: {code}\nKod 10 dakika gecerlidir."
        subj = SUBJECTS[template_key]
    elif template_key == "welcome":
        who = name or "merhaba"
        html = _layout("Hoş geldin",
                       f"{who}, hesabın hazır. İlk projeni oluşturup ısı kaybı hesabına başlayabilirsin.",
                       f'<ul style="margin:0;padding-left:20px;font-size:14px;line-height:1.7;color:{MUTED}">'
                       "<li>Konumu seç, mahalleri ve yapı elemanlarını gir.</li>"
                       "<li>Radyatör, boru ve kazan önerilerini tek ekranda gör.</li>"
                       "<li>Tek tıkla yazdırılabilir rapor al.</li></ul>",
                       "Bu e-posta işlemsel bir bilgilendirmedir.")
        text = f"Hos geldin {who}. Hesabin hazir; ilk projeni olusturabilirsin."
        subj = SUBJECTS[template_key]
    else:  # admin_custom
        if not subject or not body_html:
            raise ValueError("admin_custom icin subject ve body_html zorunludur.")
        subj = subject
        html = _layout(subject, "", body_html,
                       "Bu duyuru, bildirim tercihlerinden duyuru e-postalarını açtığın için gönderildi. "
                       "Tercihini profil ayarlarından değiştirebilirsin.")
        text = body_text or _strip_tags(body_html)
    return MailResult(template_key=template_key, recipient="", status="dev_preview",
                      subject=subj, html=html, text=text)


def _strip_tags(value: str) -> str:
    import re
    return re.sub(r"<[^>]+>", "", value).strip()


def _smtp_config() -> dict[str, Any] | None:
    host = os.environ.get("SMTP_HOST")
    if not host:
        return None
    return {
        "host": host,
        "port": int(os.environ.get("SMTP_PORT", "587")),
        "user": os.environ.get("SMTP_USER"),
        "password": os.environ.get("SMTP_PASSWORD"),
        "from": os.environ.get("SMTP_FROM", "no-reply@example.invalid"),
        "use_tls": os.environ.get("SMTP_TLS", "1") != "0",
    }


def send(
    conn: sqlite3.Connection,
    template_key: str,
    recipient: str,
    *,
    user_id: str | None = None,
    sent_by_admin_id: str | None = None,
    **kwargs: Any,
) -> MailResult:
    result = render(template_key, **kwargs)
    result.recipient = recipient
    config = _smtp_config()

    if config is None:
        result.status = "dev_preview"
    else:
        try:
            message = EmailMessage()
            message["From"] = config["from"]
            message["To"] = recipient
            message["Subject"] = result.subject
            message.set_content(result.text)
            message.add_alternative(result.html, subtype="html")
            with smtplib.SMTP(config["host"], config["port"], timeout=15) as client:
                if config["use_tls"]:
                    client.starttls()
                if config["user"] and config["password"]:
                    client.login(config["user"], config["password"])
                client.send_message(message)
            result.status = "sent"
            result.provider_ref = f"smtp:{config['host']}"
        except Exception as exc:  # pragma: no cover - gercek SMTP hatasi
            result.status = "failed"
            result.error = str(exc)

    conn.execute(
        "INSERT INTO email_logs (id, user_id, recipient_email, template_name, subject, "
        "status, provider_ref, error_message, sent_by_admin_id, created_at) "
        "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
        (
            f"eml_{uuid.uuid4()}",
            user_id,
            recipient,
            template_key,
            result.subject,
            result.status,
            result.provider_ref,
            result.error,
            sent_by_admin_id,
            db.utcnow(),
        ),
    )
    return result
