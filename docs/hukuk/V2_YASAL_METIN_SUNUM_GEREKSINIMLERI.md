# Yasal Metin Sunum Gereksinimleri (Geliştirici Notu)

> **Hazırlayan:** `ilke` · **Son güncelleme:** 2026-12-23 · **Görev:** `7337b642`
> **Kullanıcı kararı (seq 3202):** İki ayrı metin YOK — Kullanım Sözleşmesi ve KVKK Aydınlatma Metni **tek birleşik metin** olarak sunulur (Uygulamadaki başlık: "Kullanım Sözleşmesi ve KVKK Aydınlatma Metni", Bölüm A + Bölüm B). Uygulama durumu: `v2/mobile/lib/widgets/legal_documents_sheet.dart` sekmesiz tek akış olarak güncellendi.

## Zorunlu (uygulanmadan kayıt onayı hukuken eksik kalır)

1. **Erişilebilir tek metin:** Kayıt ekranındaki onay satırındaki "Sözleşme metnini oku" bağlantısı, sözleşme + aydınlatmayı içeren **tek kaydırılabilir metni** açar; Bölüm B (aydınlatma) bölümleri eksiksiz kalmalıdır.
2. **Ayrı pazarlama kutusu kuralı (K1, değişmedi):** Duyuru/tanıtım e-postası onayı bu metnin dışında, ayrı ve ön seçili olmayan kutudur; metne gömülemez.
3. **Sürüm eşleşmesi:** Kullanıcıya gösterilen metnin sürümü sunucudaki `ACTIVE_TERMS_VERSION` (`v1.0-2026-12`) ile birebir aynı olmalı.
4. **Yer tutucu yasağı:** Köşeli parantezli yer tutucular doldurulmadan metin üretimde **yayınlanmaz**; taslak uyarı bandı tutucular dolana kadar kalmalıdır.
5. **Arşiv:** Kabul edilen her sürümün tam metni `terms_version` ile eşleşen dosya olarak saklanır (KVKK m.12 ispat).

## İyi uygulama (bloklamayan)

- Profil → Yasal Metinler altında tek kalıcı bağlantı (onay sonrası da erişilebilir) — uygulandı.
- Maddi sürüm değişiminde `reconsent_required` bandı (KVKK raporu V5 kuralı).

## Kaynak dosya

- `v2/docs/hukuk/V2_KULLANICI_SOZLESMESI_VE_KVKK_AYDINLATMA_TASLAK_v1.0-2026-12.md` (eski iki ayrı taslak, birleşik metin kararıyla kaldırıldı)
