# Isı Kaybı V2 · cPanel mobil API kurulum adayı

Bu arşivde web sitesi, kullanıcılar, mevcut veritabanı, şifre veya Android uygulaması yoktur.
`frontend/guide_content.json` yalnızca rehber verisidir. Fizik motoru Linux x86_64 için derlenen Rust kütüphanesidir.

## Özel kurulum
1. Boş olduğu doğrulanmış, yalnız API'ye ayrılmış alt alan adı ve bağımsız belge kökü kullanın.
   DNS ve HTTPS sertifikasını doğrulayın. Mevcut bir siteyi veya yönlendirmeyi değiştirmeyin.
   Kabul testleri bitene kadar erişimi sunucu tarafında test ekibiyle sınırlayın.
2. Linux x86_64, glibc 2.28 veya üstü, Python 3.12, Passenger WSGI,
   yerel diskte SQLite WAL, `.so` yükleme izni ve dışarıya SMTP/HTTPS bağlantısı gerekir.
   `public_html` ve diğer alan adlarının belge kökleri dışında, örneğin `~/isi-api` kullanın.
   ZIP'i web'e açık dizine yüklemeyin. Özel dizinler yalnız hesap sahibine açık olmalıdır (0700).
3. cPanel → Python Uygulamasını Kur: Python 3.12, uygulama kökü `isi-api`, URL seçilen
   alt alan adının kökü (ek yol yok), başlatma dosyası `passenger_wsgi.py`, giriş noktası `application`.
   Oluşan örnek uygulamayı yayında bırakmayın. Arşivi yeni özel uygulama köküne açın.
   Önceden var olan uygulamaların dosyalarını değiştirmeyin.
4. Sanal ortamda `python -m pip install -r requirements.txt` çalıştırın ya da panelde
   aynı dosyayla pip kurulumunu kullanın. Sadece ilk kurulumda `python init_empty.py`
   çalıştırın (panelde Python betiği çalıştırma seçeneği de kullanılabilir).
   Betik yeni `~/isi-private/isi.db` oluşturur; mevcut dizini değiştirmez.
   Çıktıdaki tam yolu `ISI_DB_PATH` olarak kullanın. Mevcut veri aktarımı bu paketin kapsamında değildir.
5. Ortam değişkenlerini panelin özel yapılandırmasına girin. Gizli değerleri ZIP'e,
   sohbete, web dizinine veya uygulama günlüklerine koymayın.
   - `ENV=production`, `IK_DEV_OTP=0`, `IK_API_HOST` (yalın alan adı), `ISI_DB_PATH` (tam yol).
   - `IK_TOKEN_SECRET`: güvenli üretilmiş, kalıcı, en az 32 karakterlik rastgele değer.
   - `SMTP_HOST`, `SMTP_PORT=587`, `SMTP_TLS=1` (STARTTLS), `SMTP_USER`, `SMTP_PASSWORD`, `SMTP_FROM`.
   - `GOOGLE_CLIENT_ID`, `GOOGLE_CLIENT_SECRET`. Google'da izinli yönlendirme adresi:
     `https://<alan-adı>/api/v2/auth/google/callback`. Sunucu bu değeri `IK_API_HOST` üzerinden üretir.
6. Passenger'ın HTTPS için `wsgi.url_scheme=https` ilettiğini doğrulayın.
   Uygulama hız sınırları süreç içi olduğundan tek süreç ve ayrıca sunucuda ortak istek sınırı kullanın.
   Sunucuya gelen istemci IP'sini güvenilir proxy belirlemelidir. Uygulamayı yeniden başlatın.

## Yayın öncesi koşullar
- Oturumsuz `/api/v2/auth/me` ve `/api/v2/projects` → 401. `/` ve `/openapi.json` → 404.
  Gerçek kayıt, e-posta doğrulama, giriş OTP, şifre yenileme, proje izolasyonu, Rust hesabı ve PDF'yi test edin.
- Google'ın mevcut başarılı dönüşü web köküne gider. API paketinde web kökü yoktur.
  Mobil oturum aktarımını ve açık sözleşme onayını tamamlamadan Google girişini çalışır saymayın.
- Sözleşme/KVKK yer tutucuları, hukuki onay, mobil Google akışı, sürüm imzası ve cihaz testi
  tamamlanmadan halka açmayın. Mobil derleme parametresi: `--dart-define=API_BASE_URL=https://<alan-adı>`.
- Güncellemeden önce SQLite çevrim içi yedeği alın ve geri yüklemeyi sınayın.
  Hata halinde erişimi kapatın, Passenger uygulamasını durdurun, önceki özel sürüm ve ayarlarına dönün.
  WAL açıkken yalnız `.db` dosyasını kopyalamayın. Veri dizinini silmeyin, ilk kurulum betiğini tekrarlamayın.
