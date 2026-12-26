# Isı Kaybı ve Tesisat · Rehber ve Sık Sorulan Sorular (v2)

**Sürüm:** 1.0 · **Tarih:** 15 Aralık 2026 · **Hazırlayan:** yalın (teknik dokümantasyon)
**Kullanıldığı yer:** Profil → Rehber & Destek
**Hedef okuyucu:** Uygulamayı kullanan makine mühendisi, tesisat teknisyeni ve teknik ofis çalışanı

> **Zorunlu mühendislik sorumluluk uyarısı:**
> *Ön hesaplama sonucudur, nihai onay yetkili mühendisin sorumluluğundadır.*

Bu belge iki işi yapar: uygulamanın nasıl kullanılacağını adım adım anlatır ve hesap sonuçlarını yorumlarken gereken TS 825 / TS 2164 kurallarını özetler. Hesap formüllerinin tamamı `v2/docs/V2_RUST_MOTOR_DOGRULAMA.md` dosyasındadır; burada yalnız kullanıcıyı ilgilendiren sınırlar ve kurallar var.

Arayüzdeki Rehber & Destek sekmesi bu metnin kısa hâlini `v2/frontend/guide_content.json` dosyasından okur. İki dosya aynı içeriği taşır; çelişki görürseniz bu belge esas alınır.

---

## 1. Uygulama Kullanım Kılavuzu

Uygulama beş aşamada çalışır: giriş, ilk kurulum, ana ekran ve hesaplama, profil, yönetici paneli. Yönetici paneli yalnız `admin` yetkisine açıktır; diğer kullanıcılar bu bölümü görmez.

### 1.1 Kayıt ve doğrulama kodu

1. Açılış ekranında **Kayıt Ol** bağlantısına dokunun.
2. E-posta adresinizi ve şifrenizi girin.
3. **Kullanım Koşulları ve KVKK/Gizlilik Politikası** onay kutusunu işaretleyin. Onay olmadan hesap açılmaz.
4. İsterseniz duyuru e-postası kutusunu işaretleyin. Bu kutu **ön seçili değildir**; boş bırakırsanız duyuru maili almazsınız.
5. **Kayıt Ol** düğmesine basın. E-posta adresinize 6 haneli doğrulama kodu gelir.
6. Kodu altı ayrı kutuya girin. Kodu panodan yapıştırırsanız kutular kendiliğinden dolar.
7. Kod doğrulanınca oturum açılır ve ilk kurulum ekranına geçersiniz.

**Google ile Devam Et** düğmesi kayıt ve giriş ekranlarında bulunur. Aynı e-posta ile daha önce hesap açtıysanız çakışma hatası almazsınız; hesaplar güvenli biçimde eşleştirilir.

**Kod gelmezse:** 60 saniyelik geri sayım bitince **Kodu Tekrar Gönder** düğmesi açılır. Kod 10 dakika geçerlidir ve en fazla 5 kez denenebilir. Beşinci hatalı denemede kod iptal olur; yeni kod isteyin. Hesabınız kilitlenmez.

### 1.2 Giriş ve Login OTP

1. E-posta ve şifrenizi girin.
2. Şifre doğruysa doğrudan içeri alınmazsınız. E-posta adresinize **Giriş Doğrulama Kodu** gelir.
3. Kodu girin. Kod doğrulanınca oturum açılır.

Bu ikinci adım bilerek zorunludur. Şifreniz bir başkasının eline geçse bile, e-posta kutunuza erişemeden hesaba giremez.

**Hesabınız henüz doğrulanmadıysa:** Giriş denemesi sizi kilitlemez. Yeni bir doğrulama kodu gönderilir ve doğrulama ekranına yönlendirilirsiniz.

### 1.3 Şifremi unuttum

Sıra sabittir:

```text
E-posta gir (nötr onay mesajı)
   → 6 haneli sıfırlama kodu
      → yeni şifre oluştur (eski oturumlar iptal)
         → ekran kapanır, giriş ekranına dönülür
            → yeni şifre + Login OTP ile giriş
```

E-posta adresinin kayıtlı olup olmadığı ekranda belli edilmez; her durumda aynı mesaj görünür. Şifre sıfırlandığında açık olan tüm oturumlar kapanır ve yeniden giriş istersiniz.

### 1.4 İlk kurulum: üç alan

İlk girişte ana ekrana geçmeden önce üç bilgi istenir:

| Alan | Seçenekler | Kural |
|---|---|---|
| İsim Soyisim | serbest metin | 2–80 karakter |
| Kullanım Tipi | `Ticari` / `Bireysel` | Biri seçilmeli |
| Meslek Bilgisi | 6 seçenek (aşağıda) | Biri seçilmeli |

Meslek seçenekleri: Makina Mühendisi · Tesisat Ustası / Tekniker · Mimar / İnşaat · Firma / Taahhüt · Öğrenci / Akademik · Diğer.

**Firma adı ve MMO sicil no istenmez, saklanmaz.** Bu bilgiler hesap motorunu veya rapor başlığını etkilemez. Üç alanın hepsi sonradan Profil → Kişisel Bilgiler bölümünden güncellenebilir.

İlk kurulum tamamlanınca hoş geldiniz e-postası gelir ve ana ekran açılır. Bu adım bitmeden proje oluşturulamaz.

### 1.5 Yeni Hesap Başlat: Konum → Mahal/Eleman → Sonuç

Ana ekranda **Yeni Hesap Başlat** düğmesine basın. Sihirbaz üç adımdır:

**Adım 1 · Konum**

1. Projeye bir ad verin.
2. İl ve ilçeyi seçin. Liste 548 yerleşim içerir.
3. Dış tasarım sıcaklığı seçilen ilçeden gelir. Dört şüpheli ilçede onay paneli kendiliğinden açılır (§2.1).
4. İşletme modu, bina kat sayısı ve sıcaklık rejimi (varsayılan `75/65/20`) bilgilerini girin.

**Adım 2 · Mahal ve yapı elemanları**

1. Mahal adı ve mahal iç sıcaklığını girin (ör. salon 22 °C).
2. Duvarları, pencereleri, kapıları ve diğer elemanları ekleyin: sembol, yön, brüt alan ve boşluk alanı.
3. Her eleman için K değerini hazır malzeme listesinden veya kendi hesabınızdan girin.
4. Gerekliyse pencere/kapı sızıntı bilgisini ve dükkan hava değişimi modunu ekleyin.
5. **Mahal ekle ve hesapla** düğmesine basın. Sonuç yalnız Rust hesap motorundan gelir.

**Adım 3 · Sonuç ve rapor**

1. Mahal bazında ısı kaybı, radyatör önerisi ve malzeme listesini görün.
2. Toplam yük ve kazan/kombi önerisini kontrol edin.
3. **Rapor** düğmesiyle yazdırılabilir HTML/PDF raporu açın. Rapor sorumluluk uyarısını taşır.
4. Uyarı görünüyorsa sonucu teslim etmeden önce değerleri doğrulayın.

### 1.6 Proje arama, çoğaltma ve otomatik kayıt

- **Arama:** Proje listesindeki arama kutusu ada ve konuma göre filtreler. Sonuçlar yazdıkça daralır.
- **Çoğaltma:** Bir projeyi kopyalayarak benzer binalarda süre kazanın. Mahaller ve elemanlar kopyalanır; yeni proje kendi kimliğiyle açılır.
- **Otomatik kayıt:** Hesaplama ekranındaki değişiklikler taslak olarak kendiliğinden kaydedilir. Ekranda son kayıt saati görünür. Kaydet düğmesine basmayı unutmak veri kaybına yol açmaz.
- **Silme:** Silme işlemi onay ister. Onaylanan silme kalıcıdır; proje, mahaller, elemanlar ve hesap anlık görüntüleri birlikte silinir.
- **Yeni kullanıcı:** İlk girişte sahte veya örnek proje gösterilmez. Boş liste ve **Yeni Hesap Başlat** düğmesi görünür.

Her kullanıcı yalnız kendi projelerini görür ve açar. Başka bir kullanıcının proje kimliğiyle açılan adres "bulunamadı" döner.

### 1.7 Hızlı araçlar

Araçlar sekmesinde sekiz araç vardır. Hepsi aynı Rust motorunu kullanır ve sonuç kartında sorumluluk uyarısı taşır.

| Araç | Ne yapar | Standart |
|---|---|---|
| Yalıtım U değeri | Katmanlı yapı elemanının K ve U değerini hesaplar | TS 825 / TS 2164 |
| Radyatör | Mahal yüküne göre radyatör boyu ve malzeme listesi çıkarır | EN 442 |
| Kazan / kombi | Toplam yüke göre standart kapasite seçer | TS 2164 |
| Boru çapı | Debiye göre çap ve hız kontrolü yapar | M4 |
| Basınç ve pompa | Sürtünme kaybı ve pompa basma yüksekliği hesaplar | Darcy-Weisbach |
| Yerden ısıtma | Boru metrajı, devre sayısı ve kollektör önerir | TS EN 1264 |
| Isı pompası | Bina yüküne göre ön kapasite seçer | M6 |
| Doğalgaz ön hesap | İç tesisat çapı ve basınç kaybını hesaplar | TS 7363, ≤50 mbar |

Araç girişlerinde sıfır veya negatif değerler reddedilir. Örneğin boru iç çapı, viskozite veya yoğunluk sıfır girilirse hesap yapılmaz; açıklamalı hata mesajı görünür.

### 1.8 Tema, bildirim ve hesap yönetimi

Profil ekranında dört bölüm vardır.

**Kişisel Bilgiler:** İsim soyisim, kullanım tipi ve meslek bilgisi düzenlenebilir.

**Ayarlar:**

- **Tema:** Açık, Koyu veya Sistem. Seçim anında uygulanır ve hesabınıza kaydedilir; başka cihazda da geçerli olur.
- **Şifre değiştir:** Mevcut şifre ve yeni şifre istenir. Yeni şifre en az 8 karakter olmalıdır.
- **Tüm cihazlardan çıkış yap:** Açık oturumların hepsi kapanır. Şüpheli bir giriş fark ettiyseniz bunu kullanın ve ardından şifrenizi değiştirin.
- **Bildirim tercihleri:** Uygulama içi bildirimler ve duyuru e-postası ayrı ayrı açılıp kapatılabilir. Güvenlik ve OTP e-postaları kapatılamaz; hesap güvenliğinin parçasıdır.
- **Hesabı Sil:** Onay ekranında `HESABIMI SIL` yazmanız ve şifrenizi girmeniz istenir. İşlem geri alınamaz; hesap, projeler, mahaller ve kayıtlar silinir.

**Rehber & Destek:** Bu belge, TS 825 / TS 2164 özeti ve SSS. Altta **Destek / Hata Bildir** formu vardır; talep yönetici paneline düşer.

**Çıkış Yap:** Oturumu kapatır ve giriş ekranına döndürür.

### 1.9 Bildirimler

Üst bardaki zil, okunmamış bildirim sayısını gösterir. Zile dokununca bildirim merkezi açılır. Tek bir bildirimi okundu işaretleyebilir veya **Tümünü okundu işaretle** düğmesini kullanabilirsiniz. Yönetici kritik duyuru yayınladıysa üst barın altında ince bir uyarı şeridi görünür.

---

## 2. TS 825 / TS 2164 Özet Mühendislik Rehberi

Bu bölüm hesabın mantığını değil, sonucu kullanırken bilmeniz gereken sınırları anlatır.

### 2.1 Dış tasarım sıcaklığı ve dört şüpheli ilçe

Dış tasarım sıcaklığı, ısı kaybının en büyük çarpanıdır. Uygulama bu değeri TS 2164 Ek-2 listesinden alır. Kaynak tabloda dört ilçenin değeri şüpheli basılmıştır; bu kayıtlar `is_flagged` olarak işaretlidir.

| İlçe | İl | Ham değer | Önerilen | Rüzgarlı (öneri) | Güven | Hata |
|---|---|---:|---:|:---:|---|---|
| Kahta | Adıyaman | `9R` (+9 °C) | **−9 °C** | Evet | Yüksek | Eksi işareti düşmüş |
| Bozcaada | Çanakkale | `−15 °C` | **−3 °C** | Evet | Orta | Ada iklimi dışı basım; kıyı için `0 °C` alternatifi |
| Kuşadası | Aydın | `−15 °C` | **−3 °C** | Evet | Orta | Kıyı iklimi dışı basım; kıyı için `0 °C` alternatifi |
| Yunak | Konya | `−2 °C` | **−12 °C** | Hayır | Yüksek | `1` rakamı düşmüş |

**Onay kuralı:** Bu dört ilçeden biri seçildiğinde onay paneli açılır ve ham değer sessizce kullanılmaz. Panel ham değeri ve öneriyi yan yana gösterir.

1. **Önerileni uygula:** Hesap, doğrulanmış öneri sıcaklığı ve öneri rüzgar bayrağıyla yapılır.
2. **Kendi değerini gir:** Yetkili mühendis yerel meteoroloji verisine göre kendi değerini girebilir. Bozcaada ve Kuşadası için `0 °C` kıyı değeri bu yolla seçilir.
3. Onaylanan değer ve gerekçe proje kaydına ve rapora işlenir.

Onay verilmeden hesaplama isteği reddedilir. Ham değerle hesap yapılmaz.

`Tutak` (−22 °C) ve `Bozdoğan` (+3R) kayıtları ikincil gözlemdir; engelleyici bayrak taşımazlar. Bu iki yerde yerel veriyi kontrol etmeniz önerilir.

### 2.2 U/K değeri ve net alan kuralı

Toplam ısı geçiş katsayısı katmanlardan hesaplanır:

```text
1/K = 1/α_iç + Σ(kalınlık / λ) + 1/α_dış
U [W/m²K] = K [kcal/m²h°C] × 1.163
```

Pratik kurallar:

- Katman kalınlığı ve ısı iletkenliği sıfırdan büyük olmalıdır.
- Ara değerler yuvarlanmaz; yuvarlama yalnız gösterimde yapılır. Bu yüzden ekrandaki iki ondalık değerle elle yaptığınız hesap küçük fark gösterebilir.
- **Net alan** = brüt alan − boşluk (pencere/kapı) alanı. Net alan sıfır veya negatifse hesap `INVALID_NET_AREA` hatasıyla durur. Boşluk toplamı brüt alandan büyük olamaz.
- `0 °C` geçerli bir sıcaklıktır. Sıfır değeri "boş" sayılmaz; İzmir gibi `0 °C` kayıtları normal hesaplanır.

### 2.3 EN 442 radyatör: 100 mm yuvarlama ve 2000 mm bölme

Radyatör gücü EN 442 tablolarına göre, seçilen işletme rejiminde (örnek 70/55/20) hesaplanır.

1. Gereken gövde uzunluğu hesaplanır.
2. Uzunluk **100 mm'ye yukarı yuvarlanır**. Örneğin 1342 mm yerine 1400 mm seçilir. Alt sınır 400 mm'dir.
3. Uzunluk **2000 mm'yi geçerse** gövde eşit parçalara bölünür. Parça sayısı kadar vana, dönüş vanası, purjör ve duvar konsolu malzeme listesine yazılır. Tek radyatör gibi bir vana sayılmaz.
4. Parça uzunluğu 1600 mm'ye kadar 2 konsol, üstünde 3 konsol kullanılır.

Örnek: 2800 mm gereken yerde 2 × 1400 mm seçilir; malzeme listesinde 2 vana, 2 dönüş, 2 purjör ve 4 konsol görünür.

### 2.4 Boru çapı ve pompa

**Boru çapı:** Debi ve seçilen malzemeye göre standart çaplar denenir. Hız sınırını (varsayılan 0,8 m/s) sağlayan ilk çap seçilir. Hiçbir çap sınırı sağlamıyorsa uygulama son çapı "uygun" gibi göstermez; `EXCEEDS_MAX_PIPE_CAPACITY` uyarısıyla reddeder. Bu durumda debiyi düşürün veya daha büyük çaplı hat düşünün.

**Basınç kaybı:** Darcy-Weisbach kullanılır.

- Laminer akışta (Re < 2300) sürtünme katsayısı `λ = 64/Re`.
- Türbülanslı akışta Swamee-Jain veya Colebrook-White kullanılır. Eski Excel dosyasındaki `λ = 0.02455` değeri kullanılmaz; aynı örnekte doğru değer yaklaşık `0.0331–0.0336` ve kayıp yaklaşık %35 daha yüksektir.
- Debi sıfırsa kayıp sıfır döner; sıfıra bölme hatası oluşmaz.

**Pompa:** Kritik basınç kaybına emniyet payı eklenir (varsayılan debi %5, basma yüksekliği %10). Önerilen basma yüksekliği bir üst yarım/tam metreye yuvarlanır. Pompa seçimi ön öneridir; gerçek pompa eğrisi ve sistem debisi projede doğrulanmalıdır.

### 2.5 Yerden ısıtma

TS EN 1264 esas alınır. Girdiler: alan, boru aralığı (ör. 15 cm), boru tipi (ör. 16×2) ve en uzun devre boyu.

- Toplam boru uzunluğu = alan × (100 / aralık) × (1 + pay).
- Devre sayısı = toplam uzunluk / en uzun devre boyu, yukarı yuvarlanır.
- Ortalama devre boyu ve kollektör ağız sayısı buna göre çıkar.

Örnek: 120 m² alan, 15 cm aralık, 16×2 boru → yaklaşık 880 m boru, 10 devre, 10 ağızlı kollektör. Döşeme yapısı, şap kalınlığı ve ısı kaybı hesabı ayrıca doğrulanmalıdır.

### 2.6 Doğalgaz ön hesap (≤50 mbar)

- Kapsam **≤50 mbar** alçak basınç iç tesisattır. 50 mbar üstü istek `PRESSURE_OUT_OF_SCOPE_MVP` hatasıyla reddedilir.
- Basınç kaybı TS 7363 Renouard yaklaşımıyla (katsayı 23200) hesaplanır.
- Hız üst sınırı 6 m/s'dir. Sınırı aşan çap uygun sayılmaz.
- Sonuç kartında ek uyarı bulunur: bu ön hesap, dağıtım şirketi onaylı iç tesisat projesi yerine geçmez.

### 2.7 Zorunlu uyarı ve rapor sınırı

> **Ön hesaplama sonucudur, nihai onay yetkili mühendisin sorumluluğundadır.**

Bu metin tüm hesap ekranlarında, araç sonuç kartlarında ve yazdırılabilir raporda kapatılamaz biçimde yer alır. Raporda yer alır ve yazdırma çıktısında gizlenmez.

Rapor; TS 825 ve TS 2164 referans alınarak hazırlanmış **ön hesaplama** çıktısıdır. Yapı ruhsatı ve uygulama projeleri, odasına kayıtlı yetkili mühendis tarafından hazırlanmış, imzalı ve denetlenmiş proje olmak zorundadır. Bu rapor imza, müelliflik veya onay yerine geçmez.

---

## 3. Sık Sorulan Sorular

### 1. Girişte neden ayrıca kod (Login OTP) istiyor?

Şifre tek başına yeterli koruma değildir. Şifreniz çalınsa bile kod e-posta kutunuza geldiği için hesaba giremezsiniz. Bu adım her e-posta girişinde zorunludur ve kapatılamaz.

### 2. Doğrulama kodu gelmezse ne yapmalıyım?

Önce spam/gereksiz klasörüne bakın. 60 saniye sonra **Kodu Tekrar Gönder** düğmesi açılır. Kodu 10 dakika içinde girin. Beş hatalı denemeden sonra kod iptal olur; yeni kod isteyin. Hesabınız kilitlenmez.

### 3. Şifremi unuttum, hangi sırayı izlemeliyim?

E-posta girin, gelen 6 haneli kodu doğrulayın, yeni şifrenizi oluşturun. Ekran kapanıp giriş sayfasına döner. Yeni şifre ve Login OTP ile giriş yapın. Şifre sıfırlanınca eski oturumların hepsi kapanır.

### 4. Firma adı ve MMO sicil no neden istenmiyor?

Bu bilgiler hesap için gerekli değildir ve kişisel veri yükünü artırır. Uygulama firma adı, MMO sicil no veya varsayılan il istemez; saklamaz. İl seçimi her projede ayrıca yapılır. Rapor da bu bilgiler olmadan üretilir.

### 5. Dört ilçe uyarısı nedir?

`Kahta`, `Bozcaada`, `Kuşadası` ve `Yunak` kayıtları kaynak TS 2164 Ek-2 tablosunda hatalı basılmıştır. Örneğin Kahta `+9 °C` görünür; doğrusu `−9 °C`'dir. Uygulama ham değeri sessizce kullanmaz, onay paneli açar ve doğrulanmış öneriyi sunar. Onay vermeden hesap yapılmaz.

### 6. Bozcaada ve Kuşadası'nda −3 °C mi, 0 °C mi kullanmalıyım?

İkisi de savunulabilir. `−3 °C` emniyetli varsayılandır ve il merkeziyle uyumludur. Kıyıya çok yakın, ılıman bir noktada `0 °C` kullanabilirsiniz. Karar, projenin rakımı ve yerel meteoroloji verisiyle yetkili mühendise aittir. Seçtiğiniz değer rapora işlenir.

### 7. Verdiğim alanlar hatalıysa ne olur?

Boşluk alanı brüt alandan büyükse hesap `INVALID_NET_AREA` hatasıyla durur. Negatif veya sıfır kalınlık, çap, yoğunluk gibi değerler reddedilir. Hata mesajı hangi alanın sorunlu olduğunu söyler; hesap yarım sonuç üretmez.

### 8. Radyatör neden 100 mm'ye yuvarlanıyor, 2000 mm üstü neden bölünüyor?

Standart radyatör boyları 100 mm adımlarla üretilir; yukarı yuvarlama kapasitenin altında kalmamak içindir. 2000 mm üstü tek gövde taşımada ve montajda sorun çıkarır, ayrıca vana/purjör dengesi bozulur. Bu yüzden gövde parçalara bölünür ve malzeme listesi parça sayısıyla çarpılır.

### 9. Sonucu doğrudan ruhsat projesinde kullanabilir miyim?

Hayır. Uygulama ön hesaplama üretir. Yapı ruhsatı ve uygulama projesi, odasına kayıtlı yetkili makine mühendisinin hazırladığı, imzaladığı ve denetimden geçen proje olmalıdır. Rapor imza veya onay yerine geçmez.

### 10. Verilerim nerede tutuluyor, hesabımı silersem ne olur?

Veriler hesabınıza bağlı olarak uygulamanın veritabanında tutulur; her kullanıcı yalnız kendi kayıtlarını görür. **Hesabı Sil** işleminde `HESABIMI SIL` yazıp şifrenizi onaylarsınız. Hesap, projeler, mahaller ve hesaplar kalıcı olarak silinir. E-posta gönderim kayıtları kişiyi tanımlamayacak biçimde anonimleştirilir. İşlem geri alınamaz.

### 11. Duyuru e-postalarını kapatabilir miyim?

Evet. Profil → Ayarlar → Bildirim tercihlerinden duyuru e-postasını kapatabilirsiniz. Kayıt, giriş ve şifre sıfırlama e-postaları güvenlik için zorunludur ve kapatılamaz.

### 12. Google ile giriş çalışmıyor, ne yapmalıyım?

Google girişi hizmet yapılandırmasına bağlıdır. Yapılandırılmadığında uygulama açık bir hata mesajı gösterir ve sahte oturum açmaz. Bu sırada e-posta ve şifreyle giriş yapabilirsiniz. Sorun sürerse Destek / Hata Bildir formundan bildirin.

### 13. Aynı projeyi başka bir bina için nasıl kullanırım?

Proje listesinde **Çoğalt** ile kopya oluşturun. Mahaller ve elemanlar kopyalanır. Yeni projede konumu ve ölçüleri değiştirin. Özgün proje olduğu gibi kalır.

### 14. Çalışmamı kaydetmeyi unuttum, ne oldu?

Hesaplama ekranındaki değişiklikler otomatik taslak olarak kaydedilir. Ekranda son kayıt saati görünür. Yine de büyük değişikliklerden sonra sonucu bir kez hesaplayıp raporu almanız önerilir.

### 15. Hızlı araçlardaki sonuç proje hesabıyla neden küçük fark gösteriyor?

Hızlı araçlar tek bir hesabı örnek varsayımlarla yapar; proje hesabı mahal, yön, kat ve sızıntı verilerini birlikte işler. Fark normaldir. Nihai değer için proje hesabını kullanın.

### 16. Hata bildirimi nereye gidiyor?

Profil → Rehber & Destek → Destek / Hata Bildir formuyla gönderdiğiniz talep yönetici kontrol paneline düşer. Konu, başlık ve mesaj alanlarını doldurmanız yeterlidir.

---

## 4. Arayüz İçeriği (`guide_content.json`) ile Eşleşme

`v2/frontend/guide_content.json` dosyası şu anahtarları taşır:

| Anahtar | İçerik | Bu belgedeki karşılığı |
|---|---|---|
| `guide_sections` | Başlık ve kısa gövde metni olan bölümler | §1 |
| `ts_summary` | Başlık ve kısa açıklama satırları | §2 |
| `faq` | `q` / `a` çiftleri | §3 |
| `disclaimer` | Zorunlu uyarı metni | Kapak ve §2.7 |

Arayüz `guide_sections` varsa onu, yoksa `usage_guide` alanını okur. Her bölüm `title` ve `body` alanıyla çizilir; `steps` dizisi zengin gösterim için hazırdır ama zorunlu değildir. Metinler bu belgeden kısaltılarak üretildi; ayrıntılı adımlar burada kalır.

---

## 5. Bu Belgede Uygulanan Beceri Kararları

**`unslop-text`** (profil `docs`, seviye `standard`)

- Metin Türkçe olduğu için İngilizce slop puanı eşik olarak kullanılmadı; cümleler işlevine göre yazıldı.
- Her adım tek eylem, emir kipi ve sıralı numarayla verildi.
- Uyarılar ilgili adımdan önce yazıldı (ör. onaysız hesap yapılamaz kuralı §2.1'de).
- Sayılar, süreler, hata kodları ve standart adları kaynaktan aynen korundu; hiçbir değer yuvarlanmadı veya uydurulmadı.
- Doğrulanmamış veya hukukçu onayı bekleyen konular kesin dille yazılmadı; §6'da ayrıldı.

**`verification-before-completion`**

- `guide_content.json` Python `json.load` ile okundu; anahtar ve tip kontrolleri çalıştırıldı (§6).
- Belgedeki sayısal sınırlar (10 dakika, 5 deneme, 60 saniye, 50 mbar, 100 mm, 2000 mm, 1.163) kaynak dosyalardan karşılaştırıldı.
- Uç nokta ve ekran adları `v2/backend/app.py` ile `v2/frontend/app.js` dosyalarından okundu; tahmin edilmedi.
- Doğrulanmayan noktalar aşağıda açıkça listelendi.

---

## 6. Doğrulama Kaydı ve Açık Noktalar

Doğrulananlar:

- JSON geçerliliği: `python -c "import json; json.load(open(...))"` → hata yok.
- Anahtarlar: `guide_sections`, `ts_summary`, `faq`, `disclaimer` mevcut.
- SSS sayısı: 16 (istenen en az 10).
- Uyarı metni birebir: `Ön hesaplama sonucudur, nihai onay yetkili mühendisin sorumluluğundadır.`
- Hesap sınırları ve hata kodları `V2_RUST_MOTOR_DOGRULAMA.md` ile uyumlu.
- Ekran akışı `v2/specs/pasted-text.txt` ve `v2/specs/pasted-text-2.txt` ile uyumlu.

Açık noktalar:

| Konu | Durum | Kim doğrulamalı |
|---|---|---|
| Google girişi | Gerçek OAuth anahtarları yok; yapılandırılmazsa hata döner | Yönetici |
| E-posta gönderimi | Geliştirme ortamında önizleme modu; gerçek SMTP yok | Yönetici |
| Rapor dipnotu ve KVKK metinleri | Hukukçu onayı bekliyor | Hukukçu |
| Doğalgaz tebliği sürüm bilgisi | Teyit edilmedi | Hukukçu / mühendis |
| Bozcaada ve Kuşadası kıyı değeri | Proje bazlı mühendis kararı | Yetkili mühendis |
| Arayüzde canlı rehber | `guide_content.json` dosyadan okunuyor; sunucu `/api/v2/guide/content` hâlâ kısa sabit içerik döndürüyor | Geliştirici |
| Rapor mahal satırı | HTML raporda mahal ısı kaybı `0 W` görünüyor (`Qh_W` / `qh_w` alan uyumsuzluğu); düzeltme Dalga 3 işi | Geliştirici |

---

*Ön hesaplama sonucudur, nihai onay yetkili mühendisin sorumluluğundadır.*
