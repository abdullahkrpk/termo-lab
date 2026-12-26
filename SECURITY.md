# Güvenlik Politikası

TermoLab (Isı Kaybı ve Tesisat Uygulaması) güvenliğini ciddiye alırız.

## Desteklenen sürümler

Depoda geliştirme sürümü bulunur. Üretim ortamında kullanıyorsanız lütfen
`ENV=production` ve güçlü bir `IK_TOKEN_SECRET` kullandığınızdan emin olun.

## Bildirilecek güvenlik sorunları

Güvenlik açığı bulduysanız lütfen açık kaynak depoda bir "Security" uyarısı
açın veya proje bakıcısıyla doğrudan iletişime geçin. Sorunu herkese açık
bir konuda paylaşmayın.

## Ortam sırları

Aşağıdaki değerler asla depoya yazılmaz ve `.env` / cPanel ortam değişkeni
olarak saklanmalıdır:

- `IK_TOKEN_SECRET` — token imzalama anahtarı
- `SMTP_PASSWORD` — e-posta sunucu şifresi
- `GOOGLE_CLIENT_SECRET` — Google OAuth istemci parolası
- `ISI_DB_PATH` — veritabanı dosya yolu (web kökünden dışarıda olmalı)

## Veri temizleme

Yayından önce gerçek kullanıcı verileri (e-posta, ad, şifre hash'i, session
tokenı, OTP kodu, IP adresi, e-posta logu) veritabanından çıkarıldı ve boş
şema ile birlikte sunulmaktadır.

## Sorumluluk reddi

Hesaplama sonuçları ön hesaplama türündedir; nihai onay yetkili mühendisin
sorumluluğundadır.
