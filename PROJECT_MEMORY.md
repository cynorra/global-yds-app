# Proje Hafızası (Project Memory & Architecture Ledger)
## Global English Exam Hub (IELTS TOEIC TOEFL English Prep)

* **Son Güncelleme:** 1 Aralık 2026
* **Güncel Sürüm:** `v2.4.4` (`versionCode 29`, `versionName "2.4.4"`)
* **Paket Kimliği (Application ID):** `com.cynorra.vocabmaster.app`
* **GitHub Deposu:** [https://github.com/cynorra/global-yds-app](https://github.com/cynorra/global-yds-app) (Public)
* **SDK Seviyeleri:** `minSdk 24`, `targetSdk 36`, `compileSdk 36`, `buildToolsVersion 36.0.0`, `Java 17`

---

## 1. Google Play Mağaza & ASO Kimliği

* **Global / Varsayılan Başlık (30 Karakter):**  
  `IELTS TOEIC TOEFL English Prep`
* **Türkiye Mağazası Başlığı (28 Karakter):**  
  `İngilizce Sınav: YDS & IELTS`
* **Strateji:** "VocabMaster" marka adı aramalarda hacim kaplamaması için başlıklardan kaldırıldı; yerine küresel ölçekte arama hacmi en yüksek sınav anahtar kelimeleri yerleştirildi.

---

## 2. Güvenlik, Kimlik Doğrulama & SHA-1 Bilgileri

Google Cloud Console ve Firebase Console üzerinde uygulanan güvenlik kısıtlamaları:
* **Paket Adı:** `com.cynorra.vocabmaster.app`
* **Debug (Geliştirici / Emülatör) SHA-1:**
  ```text
  EC:89:BF:70:2E:CE:2F:27:C0:99:72:3D:09:E9:F5:5C:25:7A:CF:E2
  ```
* **Debug SHA-256:**
  ```text
  F7:9A:B3:A7:62:02:A6:8B:52:5F:B4:74:9B:E3:0E:C2:1C:6F:B1:A5:C4:AC:9E:3C:D5:31:0A:73:C9:23:58:18
  ```
* **Canlı / Play Store (Play App Signing) SHA-1:**
  * Google Play Console > Kurulum (Setup) > Uygulama İmzalama (App Signing) sayfasından alınır.
* **Mevcut OAuth İstemci Hash (`google-services.json`):**
  ```text
  84:24:73:48:5A:72:2D:0C:F9:4A:DE:CD:90:25:DE:35:09:67:D5:79
  ```
* **Güvenlik Sertleştirmeleri:**
  * API anahtarı Google Cloud Console üzerinde **Android apps** (yukarıdaki SHA-1 ve paket adı) ile kısıtlandı.
  * API yetkileri yalnızca Firebase servislerine (Cloud Firestore, Firebase Auth, Remote Config) sınırlandırıldı.
  * `.gitignore` dosyasına `*.jks`, `*.keystore`, `*.key`, `*.p12`, `*.pem`, `*.pfx`, `.env*` eklendi.
  * `tools/add_words.ps1` artık proje sahibinin `gcloud` girişini kullanıyor (`-Exam` zorunlu); API anahtarı veya uygulama hesabı şifresi istemiyor.
  * **Firestore kuralları (yayında, 30 Kasım 2026):** sınavlar, `word_bank`, `grammar_topics`, `reading_passages` uygulamadan yazılamaz. Çeviri önbellekleri (`words`, `grammar_explanations`, `exam_titles`) yalnızca beklenen biçimde yeni kayıt kabul eder. Yayın: `firebase deploy --only firestore:rules --project global-yds-app`

---

## 3. Desteklenen 10 Küresel Sınav & Modül Mimarisi

Uygulama baştan uca 10 sınavı destekler:
1. **TOEIC** (~7M aday) - İş İngilizcesi & YDS formatına en yakın sınav
2. **IELTS** (~3.5-4M aday) - Akademik & Genel Göçmenlik
3. **TOEFL** (~2.5-3M aday) - Akademik Amerikan İngilizcesi
4. **Cambridge** (~5.5-6M aday) - B2 First, C1 Advanced, C2 Proficiency
5. **SAT / ACT** (~2M aday) - Eleştirel Okuma ve Analiz
6. **PTE Academic** (~1.5-2M aday) - Hızlı Bilgisayar Tabanlı
7. **DET (Duolingo English Test)** (~1.5-2M aday) - Uyarlamalı Online Sınav
8. **EIKEN** (~3.5-4M aday) - Japonya Resmi İngilizce Sınavı
9. **GRE / GMAT** (~500K aday) - İleri Seviye Kelime & Mantık
10. **YDS / YÖKDİL** (~400K aday) - Türkiye Akademik & Kamu Sınavları

### Modül Entegrasyonları:
* **`ExamType.kt`:** Tüm 10 sınav + `ALL` enum tipi.
* **Ana Ekran (`HomeFragment.java` & `HomeExamCardAdapter.kt`):** Sınav seçim carousel'ı ve aday sayıları yerelleştirilmiş formatta (`exam_candidates_format`).
* **Sınavlar Ekranı (`ExamFragment.java` & `fragment_exam.xml`):** 10 sınav için özel çip filtreleme.
* **Kelimeler Ekranı (`VocabularyFragment.java` & `fragment_vocabulary.xml`):** 10 sınav kategorisine göre kelime bankası filtreleme.
* **Okuma Parçaları (`ReadingPassage.kt` & `ReadingAdapter.kt`):** Sınav rozeti (`tvPassageBadge`) ve hedef sınav filtreleme.
* **Gramer Konuları (`GrammarTopic.kt` & `GrammarAdapter.kt`):** Sınav rozeti (`tvGrammarBadge`).
* **Soru Bankası & Tohum Veri (`FirebaseExamRepositoryImpl.kt`):** Tüm sınav tipleri için gerçekçi soru havuzları.

---

## 4. CI/CD & Derleme Otomasyonu (GitHub Actions)

* **İş Akışı Dosyası:** `.github/workflows/release-aab.yml`
* **Tetikleyici:** `v*.*.*` tag'i push edildiğinde otomatik başlar.
* **Üretilen Çıktılar:**
  1. `app-release.aab` (Google Play Store için imzalı Android App Bundle)
  2. `app-release.apk` (Doğrudan cihazlara kurulabilir imzalı APK)
* **Otomatik GitHub Release:** Tag bazında otomatik release oluşturulur ve her iki dosya eklenir.
* **Not:** `release-aab.yml` yalnızca etiket veya elle tetikleme ile çalışır; `main` push'u derleme yapmaz.
* **İmzalama Değişkenleri (GitHub Secrets):**
  * `RELEASE_KEYSTORE_BASE64`
  * `RELEASE_KEYSTORE_PASSWORD`
  * `RELEASE_KEY_ALIAS`
  * `RELEASE_KEY_PASSWORD`

---

## 5. Kritik Hata Çözümleri & Dikkat Edilecekler (Troubleshooting)

1. **GitHub Actions Runner JVM Hatası:**
   * `gradle.properties` içine Windows'a özel `-Djava.io.tmpdir=D:/gradle_cache/tmp` ASLA yazılmamalıdır; Linux runner'ları çökertir.
2. **Java - Kotlin SAM Interface Uyumsuzluğu:**
   * Java'dan çağrılan Kotlin listener'ları `(ExamType) -> Unit` yerine `fun interface OnHomeExamClickListener` olarak tanımlanmalıdır.
3. **XML `tools:text` Namespace Hatası (`AttributePrefixUnbound`):**
   * Herhangi bir XML layout dosyasına `tools:text` eklendiğinde en üst kapsayıcıya mutlaka `xmlns:tools="http://schemas.android.com/tools"` eklenmelidir.
4. **Veri Modeli Varsayılan Değerleri:**
   * `Word.kt` içinde `turkishMeaning: String = ""` varsayılan değer verilerek birim testlerde ve tohum verilerde esneklik sağlandı.

---

## 6. Günlük İçerik Otomasyonu

* **İş akışı:** `.github/workflows/daily-content.yml` — her gün 00:07 UTC (yedek 06:37 UTC), elle de tetiklenebilir.
* **Ne yapar:** `tools/daily_content/word_queue.txt` listesinden 3 kelime ekler (`word_bank` + `words/tr/items`) ve günün sınavını (10 soru) oluşturur. Aynı gün tekrar çalışırsa bir şey eklemez.
* **Kimlik:** Anahtarsız (Workload Identity Federation), `daily-content@global-yds-app.iam.gserviceaccount.com`, yalnızca bu deponun `main` dalı.
* **Kelime ekleme:** Listeye `SINAV|Kelime|Türkçe anlam|Örnek cümle` satırı ekleyip push et. 15 kelimenin altına düşünce iş bilerek hata verir (30 Kasım 2026: 147 kelime kaldı).
* **Kontrol:** `python tools/daily_content/publish.py --check`
* **Durum:** Elle çalıştırmalar başarılı (`word_bank` 50 → 53). İlk zamanlanmış çalışma henüz doğrulanmadı.

## 7. Reklam Birimleri (AdMob, uygulama `ca-app-pub-4674211063760769~7607691537`)

| Yer | Birim (`ca-app-pub-4674211063760769/…`) |
| --- | --- |
| Keşfet (banner) | `8537283689` |
| Kelimeler (banner) | `9819730713` |
| Sınavlar (banner) | `4302525200` |
| Liderler (banner) | `7193567372` |
| Profil (banner) | `9032107702` |
| Sınav sonrası (geçiş) | `8929560181` |

* Eski ortak banner `7667547079` artık kullanılmıyor.
* Banner alt menüden 12 dp boşluk ve ayırıcı çizgiyle ayrılır (yanlışlıkla tıklama riski). Testte reklamlara tıklanmaz.

## 8. Açık İşler (1 Aralık 2026)

* v2.4.4 cihazda denenmedi ve Play'e yüklenmedi.
* İlk zamanlanmış günlük iş çalışması kontrol edilecek.
* `word_queue.txt` içindeki kelime ve anlamlar gözden geçirilecek.
* Liderlik tablosunda artık yalnızca gerçek kullanıcılar var; skor yoksa boş durum yazısı gösterilir.
