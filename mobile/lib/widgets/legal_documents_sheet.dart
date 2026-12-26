import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../theme/app_tokens.dart';

class _LegalSection {
  const _LegalSection(this.heading, this.paragraphs, {this.isPart = false});

  final String heading;
  final List<String> paragraphs;
  final bool isPart;
}

/// Tek birleşik metin: Bölüm A Kullanım Sözleşmesi + Bölüm B KVKK Aydınlatma
/// Metni. Kullanıcı onayı bu tek metin üzerinden alınır (sürüm:
/// [AppConfig.activeTermsVersion]).
const List<_LegalSection> _documentSections = [
  _LegalSection('BÖLÜM A — KULLANIM SÖZLEŞMESİ', [], isPart: true),
  _LegalSection(
    '1. Taraflar ve Konu',
    [
      'İşbu Kullanım Sözleşmesi ("Sözleşme"), [ŞİRKET/ŞAHIS ÜNVANI — yer tutucu] ("Hizmet Sağlayıcı") tarafından sunulan Isı Kaybı web/mobil uygulamasını ("Uygulama") kullanan kişi ("Kullanıcı") arasındaki hak ve yükümlülükleri düzenler. Bu metnin B Bölümü\'ndeki KVKK Aydınlatma Metni, Sözleşme\'nin ayrılmaz parçasıdır. Kayıt olurken bu metni onaylamanız gerekir; onaylamadan hesap oluşturamazsınız.',
    ],
  ),
  _LegalSection(
    '2. Hizmetin Niteliği',
    [
      '• Uygulama, bina ısı kaybı, radyatör, boru çapı, basınç kaybı, pompa ve yerden ısıtma gibi konularda ön hesaplama yapan ücretsiz bir araçtır.',
      '• Tüm hesaplamalar TS 825, TS 2164, EN 442, TS EN 1264 gibi standartların kabul parametrelerine göre uygulama içindeki tek hesaplama motorunca yapılır.',
      '• ÖNEMLİ: Uygulama sonuçları mühendislik projesi yerine geçmez. Her ekran ve raporda yer aldığı üzere: "${AppConfig.disclaimer}" Uygulama çıktılarına dayanarak yaptığınız uygulamalardan doğan sonuçlardan Hizmet Sağlayıcı sorumluluk kabul etmez; nihai proje onayı yetkili mühendise aittir.',
      '• Uyarılı iklim verilerinde (ör. Kahta, Bozcaada, Kuşadası, Yunak) uygulama sizden açık onay ister; bu uyarılar gizlenemez.',
    ],
  ),
  _LegalSection(
    '3. Hesap ve Yükümlülükleriniz',
    [
      '1. Gerçek ve doğru e-posta ile kayıt olmanız; şifrenizi kimseyle paylaşmamanız gerekir.',
      '2. Hesabınızda yapılan işlemlerden siz sorumlusunuz.',
      '3. Proje adı ve not alanlarına üçüncü kişilere ait kişisel veri veya hukuka aykırı içerik yazamazsınız; bu alanlardaki içerikten siz sorumlusunuz.',
      '4. Uygulamayı hukuka aykırı amaçlarla, otomatik erişim araçlarıyla (bot, kazıma) veya başkalarının hesabına yetkisiz erişim amacıyla kullanamazsınız.',
      '5. Güvenlik bildirimleri (doğrulama, şifre sıfırlama) kapatılamaz; yalnızca isteğe bağlı duyuru maillerini kapatabilirsiniz.',
    ],
  ),
  _LegalSection(
    '4. Verileriniz ve Fikri Haklar',
    [
      '• Proje içeriklerinizin mülkiyeti size aittir; hesabınızı sildiğinizde projeleriniz de silinir.',
      '• Kişisel verilerinizin işlenmesi bu metnin B Bölümü\'nde yer alan KVKK Aydınlatma Metni çerçevesinde yürür.',
      '• Uygulamanın yazılımı, arayüzü ve hesaplama motoru Hizmet Sağlayıcıya aittir; kopyalanamaz, tersine derlenemez, ticari olarak dağıtılamaz.',
    ],
  ),
  _LegalSection(
    '5. Hizmetin Sunumu ve Değişiklikler',
    [
      '• Uygulama "olduğu gibi" ve ücretsiz sunulur; kesintisiz çalışma taahhüdü verilmez.',
      '• Metinde maddi değişiklik yapılırsa (kapsam, sorumluluk, veri işleme) sürüm büyütülür (ör. v2.0-…) ve uygulamada yeniden onayınız istenir; onaylamadan önce değişiklikleri metin ekranından okuyabilirsiniz. Küçük yazım düzeltmelerinde yeni onay istenmez, güncel metin uygulama içinde erişilebilir kalır.',
      '• Hesabınızı Profil → Ayarlar → "Hesabı Sil" adımından ("HESABIMI SIL" yazıp şifrenizi girerek) dilediğiniz zaman kapatabilirsiniz.',
    ],
  ),
  _LegalSection(
    '6. Sorumluluğun Sınırları',
    [
      'Yasal olarak zorunlu olduğu haller saklı kalmak kaydıyla, Hizmet Sağlayıcı; hesaplamaların kullanımından, veri kaybından (makul yedekleme ve güvenlik önlemlerini alma yükümlülüğü saklı) ve üçüncü tarafların hizmetlerinden (Google ile giriş, e-posta gönderimi) doğan dolaylı zararlardan, kendisine ağır kusur atfedilemedikçe sorumlu tutulamaz.',
    ],
  ),
  _LegalSection(
    '7. Uyuşmazlık ve Uygulanacak Hukuk',
    [
      'Bu Sözleşme\'ye Türkiye Cumhuriyeti hukuku uygulanır. Uyuşmazlıklarda [YETKİLİ MAHKEME/İL — yer tutucu] mahkemeleri yetkilidir. Tüketici işlemlerinde yasal başvuru yollarınız saklıdır.',
    ],
  ),
  _LegalSection(
    '8. İletişim',
    [
      'Sözleşmeye ve kişisel veri başvurularınıza ilişkin iletişim: [İLETİŞİM E-POSTASI — yer tutucu].',
    ],
  ),
  _LegalSection('BÖLÜM B — KVKK AYDINLATMA METNİ', [], isPart: true),
  _LegalSection(
    '9. Veri Sorumlusu',
    [
      'Kişisel verileriniz, 6698 sayılı KVKK m.10 uyarınca veri sorumlusu [ŞİRKET/ŞAHIS ÜNVANI — yer tutucu] tarafından aşağıda belirtilen amaçlar ve hukuki sebeplerle işlenmektedir.',
      '• Kayıtlı adres: [KAYITLI ADRES — yer tutucu]\n• İletişim e-postası: [İLETİŞİM E-POSTASI — yer tutucu]\n• Telefon: [TELEFON — isteğe bağlı yer tutucu]\n• MERSİS / Vergi No: [MERSİS/VERGİ NO — isteğe bağlı yer tutucu]',
    ],
  ),
  _LegalSection(
    '10. İşlenen Kişisel Veriler',
    [
      'Yalnızca uygulamanın çalışması için gerekli en az veri işlenir (minimizasyon ilkesi):',
      '• Kimlik ve iletişim: E-posta adresi, isim soyisim.\n• Hesap tercihleri: Kullanım tipi (bireysel/ticari), meslek grubu, tema tercihi, bildirim ve duyuru tercihleri.\n• Sözleşme ve ispat kayıtları: Onaylanan metin sürümü ve onay zamanı, pazarlama izni tercihi.\n• Bağlantı ve güvenlik verileri: Oturum cihaz etiketi ve IP bilgisi, tek kullanımlık doğrulama kodu gönderim kaydı.\n• İçerik verileri: Oluşturduğunuz proje/mahal/eleman kayıtları, destek talebi metinleri, uygulama içi bildirim içerikleri.\n• İşlem kayıtları: Güvenlik amaçlı e-posta gönderim kayıtları (alıcı, konu, zaman).',
      'Hassas veri, T.C. kimlik numarası, doğum tarihi, telefon ve firma/MMO sicil bilgisi istenmez ve işlenmez.',
    ],
  ),
  _LegalSection(
    '11. İşleme Amaçları ve Hukuki Sebepleri (KVKK m.5)',
    [
      '• Hesap açma, giriş, doğrulama (OTP), ısı kaybı/radyatör ön hesaplamalarının saklanması ve zorunlu güvenlik bildirimleri: Sözleşmenin kurulması ve ifası (m.5/2-c).',
      '• Hesap güvenliği, destek talepleri, yasal yükümlülükler ve ispat: Hukuki yükümlülük ve veri güvenliği (m.5/2-ç, m.12).',
      '• Ürün duyuru ve tanıtım e-postaları (yalnızca ayrı onay verirseniz): Açık rıza (m.5/1) — Profil → Ayarlar üzerinden dilediğiniz an geri alabilirsiniz.',
    ],
  ),
  _LegalSection(
    '12. Aktarım ve Çerez Politikası',
    [
      '• Google LLC (ABD): Google ile giriş kullanırsanız tanımlayıcı (sub), e-posta, ad ve fotoğraf bağlantısı alınır; biz Google\'a veri göndermeyiz.',
      '• E-posta gönderim (SMTP) sağlayıcısı: E-posta adresiniz ve şablon içeriği işleyen sıfatıyla (m.12/5 sözleşmeli) aktarılır.',
      '• Yetkili kamu kurum ve kuruluşları: Yasal yükümlülük halinde (Türkiye).',
      'Analitik, reklam veya izleme aracı kullanılmaz. Mobil uygulamada oturum bilgisi cihazınızın güvenli deposunda saklanır.',
    ],
  ),
  _LegalSection(
    '13. Toplama Yöntemi ve Saklama Süreleri',
    [
      'Veriler kayıt/giriş ekranları, uygulama içi işlemler ve Google ile giriş hizmeti üzerinden otomatik yollarla toplanır.',
      '• Hesap ve proje verileri: Hesabınızı silene kadar saklanır.\n• Onay kaydı (terms_version, onay zamanı): Yasal zamanaşımı süreleri boyunca ispat amacıyla saklanır.\n• Hesap silme: "HESABIMI SIL" onayı ve şifre doğrulaması sonrası hesap, proje ve içerik verileri silinir, güvenlik logları anonimleştirilir.',
    ],
  ),
  _LegalSection(
    '14. KVKK m.11 Kapsamındaki Haklarınız',
    [
      'Kişisel verilerinizin işlenip işlenmediğini öğrenme, işlenmişse bilgi isteme, işlenme amacını ve aktarıldığı üçüncü kişileri bilme, eksik veya yanlış işlenmişse düzeltilmesini isteme, m.7 kapsamında silinmesini/yok edilmesini isteme ve zarara uğramanız halinde giderilmesini talep etme haklarına sahipsiniz.',
      'Başvuru yolu: [İLETİŞİM E-POSTASI — yer tutucu] adresine yazılı olarak başvurabilirsiniz. Başvurular en geç 30 gün içinde ücretsiz sonuçlandırılır. Ayrıca Kişisel Verileri Koruma Kurumu\'na (kvkk.gov.tr) şikâyet hakkınız saklıdır.',
    ],
  ),
  _LegalSection(
    '15. Proje İçeriğiniz Hakkında Not',
    [
      'Proje adı ve not alanlarına müşteri veya üçüncü kişilere ait kişisel veri yazarsanız, bu veriler bakımından veri sorumlusu siz olursunuz; hesabınızı sildiğinizde bu kayıtlar da silinir.',
    ],
  ),
  _LegalSection(
    'Sürüm Kaydı',
    [
      'Bu metin sürüm olarak ${AppConfig.activeTermsVersion} ile etiketlenir ve kayıt onay kaydınızla (terms_accepted_at) ilişkilendirilerek arşivlenir.',
    ],
  ),
];

Future<void> showLegalDocumentSheet(
  BuildContext context, {
  VoidCallback? onAccept,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => _LegalDocumentSheet(onAccept: onAccept),
  );
}

class _LegalDocumentSheet extends StatelessWidget {
  const _LegalDocumentSheet({this.onAccept});

  final VoidCallback? onAccept;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return FractionallySizedBox(
      heightFactor: 0.9,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Kullanım Sözleşmesi ve KVKK Aydınlatma Metni',
                        key: const Key('legal_sheet_title'),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Sürüm ${AppConfig.activeTermsVersion} · Taslak önizleme',
                        key: const Key('legal_sheet_version'),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: t.textSecondary,
                            ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: const Key('legal_sheet_close_icon'),
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                  tooltip: 'Kapat',
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: t.warnBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: t.warnBorder),
              ),
              child: Text(
                'Bu metin yerel önizleme taslağıdır. Yayın öncesi veri sorumlusu ve iletişim yer tutucuları doldurulup hukuk onayından geçirilecektir.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: t.warnText,
                    ),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView.separated(
                key: const Key('legal_sheet_list'),
                itemCount: _documentSections.length,
                separatorBuilder: (_, _) => const SizedBox(height: 14),
                itemBuilder: (context, index) {
                  final sec = _documentSections[index];
                  if (sec.isPart) {
                    return Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: t.surface2,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: t.border),
                      ),
                      child: Text(
                        sec.heading,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sec.heading,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      for (final p in sec.paragraphs)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            p,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: const Key('legal_sheet_close_btn'),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Kapat'),
                  ),
                ),
                if (onAccept != null) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      key: const Key('legal_sheet_accept_btn'),
                      onPressed: () {
                        onAccept!();
                        Navigator.of(context).pop();
                      },
                      child: const Text('Okudum, onayla'),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
