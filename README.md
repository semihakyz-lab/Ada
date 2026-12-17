# Ada 3.9.2

[Ada’yı indir](https://github.com/semihakyz-lab/Ada/releases/latest/download/Ada-Kur.zip) · [Kurulumda sorun giderme](#kurulumda-sorun-giderme) · [Sürümler](https://github.com/semihakyz-lab/Ada/releases)

macOS 12 ve üzeri için Intel ve Apple Silicon destekli masaüstü adası. Pano, notlar, medya, dosya rafı, ayna, toplantılar ve hızlı işlemler yerel çalışır. [Türkçe sözleşme](Sozlesme.txt) · [Kullanım](Kurulum.txt) · [Güvenlik bildirimi](SECURITY.md)
[3D hava modu ve mimari](Hava-Mimarisi.md)

## Kurulumda sorun giderme

### “Ada Kurulumu 2” açılmadı

“Apple, … kötü amaçlı yazılım içermediğini doğrulayamadı” uyarısı çıkabilir. Kurucu yerel imzalıdır. Apple Developer ID imzası ve noter onayı yoktur. Finder, aynı adlı bir kopya varsa dosya adının sonuna 2 ekleyebilir.

1. **Bitti** düğmesine bas. Dosyanın [resmî sürümler sayfasından](https://github.com/semihakyz-lab/Ada/releases) geldiğini kontrol et. Emin değilsen açma.
2. Kaynağa güveniyorsan **Sistem Ayarları → Gizlilik ve Güvenlik** bölümünü aç. Aşağıdaki **Güvenlik** bölümünde engellenen uygulamanın adını kontrol et.
3. **Yine de Aç** seçeneğine tıkla. Gerekirse Mac parolan veya Touch ID ile onayla. Seçenek yaklaşık bir saat görünür. Görünmüyorsa kurucuyu tekrar açmayı dene ve ayarlara dön.
4. Kurucu açıldığında sözleşmeyi incele ve kabul ediyorsan kurulumu tamamla.

**Uyarı farklıysa dur.** macOS dosyanın zararlı olduğunu, bilgisayarına zarar vereceğini ya da hasarlı olduğunu söylüyorsa bu adımları uygulama. Gatekeeper’ı kapatma. [Apple’ın uygulama güvenliği rehberi](https://support.apple.com/tr-tr/102445)

### Dock ve masaüstü simgelerinde kar birikmiyor

Dock ve Finder için ayrı bir izin yok. Ada, simge konumlarını okumak için **Erişilebilirlik** iznini kullanır. Ekran Kaydı ve Giriş İzleme bu işlem için gerekli değildir.

1. **Sistem Ayarları → Gizlilik ve Güvenlik → Erişilebilirlik** altında **Ada** uygulamasını kontrol et. Kurucuya izin vermen gerekmez. Ada listede yoksa **+** ile kurulu Ada.app dosyasını seç.
2. Ada’yı menü çubuğundan tamamen kapatıp tekrar aç. Güncellemeden sonra izin açık görünse de Ada erişimi kapalı gösteriyorsa listede eski kopya olup olmadığını kontrol et. Gerekirse yalnızca eski Ada kaydını kaldırıp kurulu kopyayı yeniden ekle.
3. Tam ekrandan çık, Dock’u görünür yap. **Araçlar → Eğlence modu → Kar** seçeneğini aç ve **Yüzeylerde birikim** ayarını etkinleştir.
4. 3.9.2 ve sonrasında panelin altındaki izin durumuna ve simge sayılarına bak. **Erişilebilirlik açık** görünürken sayaç sıfırsa Ada o ekranda simge konumlarını alamamıştır. Ek izin vermene gerek yok. Görünür simgeler varken sorun sürerse macOS sürümünü ve iki sayacı bildir. Dosya adlarını paylaşmana gerek yok.

## 3.9.2 · Kürek ve simge algılama

Kürek yalnızca ulaştığı kar katmanını iter. Karın eğimi aynı karede dengelenir. Eğlence modu paneli, Erişilebilirlik durumunu ve algılanan simge sayılarını gösterir.

## 3.9.1 · Rüzgâr ve kar birikimi

Araçlar → Eğlence modu → Kar yolunu açıp Yüzeylerde birikim ve İmleçle temizle seçeneklerini etkinleştir. Rüzgârı ters yöne çevirince yeni kar karşı köşeye yığılır. Kenarda yük bir süre ağır kalırsa kar topak hâlinde kopar. Kürek ve çekçek birikimi hareket yönünde iter. Sarkıtları uçtan kırabilirsin.

Simgelerde birikim doğrudan sürümde macOS’un Erişilebilirlik izniyle bildirdiği Dock ve masaüstü simgelerinde çalışır. Tam ekranda efektler durur.

## 3.9.0 · İmzalı güncelleme

Doğrudan sürümde menü çubuğundaki Ada simgesinden **Güncellemeleri denetle…** seçeneğini kullan. GitHub sorgusu ve indirme için ayrı onay istenir. Ada imzalı sürüm bilgisini, ZIP özetini, kurucunun kod imzasını ve kimliğini denetler. Doğrulama başarılıysa kurucu açılır ve Ada kapanır. Kurulumu kullanıcı tamamlar. Mağaza sürümü bu kodu içermez. [Yayın ve imzalama](Release/README.md)

## 3.8.1

Kulaklık bildirimi, yüzen ada ve çentikte aynı merkezden iki yana genişler. Ekranın kenarına yakın konumlarda pencere ekrana sığacak kadar içeri kayar.

## 3.8

**Hareket ve bildirimler** · Bir pano kaydı, odak süresinin bitmesi veya AirPods bağlantısı Ada’nın genişliğini ve içeriğini değiştirir. Kopyalanan içerik bildirimde gösterilmez. Ada kendi olaylarını kullanır. Başka uygulamaların Bildirim Merkezi mesajlarını okumaz.

**Medya** · Albüm görseline tıklayarak plak ve kaset arasında geçiş yap. Müzik uygulamasında yerel kapak varsa kullanılır. Dalga biçimi ilerlemeyi gösteren dekoratif bir desendir. Dinlenen ses analiz edilmez. Müzik veya Spotify üzerinde Sözler ile UTF-8 zamanlı LRC dosyası seç. Sözler etkin olduğu sürece seçilmiş oynatıcının bilgileri periyodik okunur. Başka bir parçaya geçince sözler kapanır.

**Renk** · Pano → Büyüteç ekranın tek karesini belleğe alır. Tıkla veya Esc ile iptal et. Büyüteç açıldığında varsayılan seçim yöntemi olur. Tercihler → Gizlilik ile kapatabilirsin. Kart beş ton ve oturumdaki son sekiz rengi gösterir. Kontrast puanları normal boyuttaki siyah ve beyaz metin için WCAG AA 4,5 ve AAA 7 eşiklerine dayanır. Renk adları yaklaşık değerlerdir.

**Araçlar → Ada’ya sor** · Gemini ile soru sormak ve Türkçeye çevirmek için kendi API anahtarını her gönderimde gir. Her istek bağımsızdır. Anahtar ve sohbet diske yazılmaz. Aynı bölümden masaüstündeki saat ve hava kartını ayrı ayrı açabilirsin. Hava kartı onayladığın şehrin tahminini kullanır.

## 3.7

Pano → Renk seçici ve renk çemberi, örneklenen rengi imlecin yanındaki geçici kartta gösterir. HEX, RGB, HSL, CMYK ve SwiftUI seçenekleri aynı örneği dönüştürür. Pano geçmişindeki HEX kartlarında **Kodlar** düğmesi bulunur. Bu işlem ek ağ isteği veya ayrı renk arşivi oluşturmaz. Seçilen kodlar, pano geçmişi açıksa normal pano kurallarına tabidir.

Kar ve yağmur, pencere genişliği boyunca birikir ve kenarlardan dökülür. İmleçle temizlenen yerler kısa süre boş kalır. Kar, donan yağmur ve kırağı modlarında sarkıtların boyu yerel birikime bağlıdır.

## Kurulum ve çember menü

Ada-Kur.zip içindeki **Ada Kurulumu.app** uygulamasını aç. Sözleşme onayından sonra kurucu uygulamayı doğrular ve varsa eski sürümü yedekler. Yerel imzalı paketlerde macOS açılışı engelleyebilir.

| Kısayol | Çember |
| --- | --- |
| ⌃⌥C | HEX, RGB, CMYK, HSL, SwiftUI |
| ⌃⌥B | Etkin ve kilitsiz panodaki son 5 kayıt |
| ⌃⌥A | Hızlı işlemler ve sabitlenmiş Kısayollar |

Çember ek bir klavye izleme izni istemez. Tercihler → Kısayollar üzerinden her genel kısayolu değiştirebilir, devre dışı bırakabilir veya varsayılana döndürebilirsin. Esc ve ⌘1–9 menü içi sabit tuşlardır.

## Oturum açma ve güncelleme

Doğrudan sürüm ilk çalıştırmada giriş öğesi kaydını bir kez dener. Menü çubuğundaki Ada → Oturum açıldığında başlat seçeneği sistemdeki gerçek durumu gösterir. Sistem Ayarları’ndan kapatılan kayıt kendiliğinden yenilenmez.

Sözleşme aynıysa kurucu yeniden onay istemez. Yeni kurulumda sözleşme onayı isteğe bağlı izinlerden ayrıdır. Yerel imza güncellemeyle değişebilir. macOS izin sürekliliği için sürümleri aynı Developer ID ekibi ve aynı paket kimliğiyle imzalayın. İzinler yalnızca macOS tarafından verilebilir.

## Gizlilik ve ağ

Telemetri, reklam ve geliştirici sunucusuna otomatik raporlama yok. Temiz kurulumda Ada kendi internet isteklerini onaya kadar başlatmaz. Hava durumunu onayladıysan sonraki açılışlarda bu tercih korunur. Tercihler → Gizlilik bölümünden kapatabilirsin. Uygulama isteklerini Little Snitch veya LuLu ile gözlemleyebilirsin.

| İşlev | Ne zaman | Hedef ve kapsam |
| --- | --- | --- |
| Hava durumu | Şehir onayında, sonraki açılışlarda ve 30 dakikada bir | api.open-meteo.com, sabit şehir koordinatları ve hava alanları |
| Güncelleme | İstek ve ayrı indirme onayı | api.github.com, github.com, release-assets.githubusercontent.com |
| Döviz | Her yenilemede ayrı onay | www.ecb.europa.eu, günlük referans tablosu |
| Ada’ya sor | Her gönderimde ayrı onay | generativelanguage.googleapis.com, yazılan metin ve kullanıcının API anahtarı |
| Harici işlemler | Kullanıcı başlatınca | Toplantı, AirDrop, script, Kısayol ve medya uygulamalarının kendi veri ve ağ davranışları olabilir |

HTTPS servisleri istemcinin IP adresini görebilir. Not, pano ve görüntü içerikleri bu servislere eklenmez. İstemci geçici oturum kullanır. Yalnızca GitHub paketlerinin release-assets.githubusercontent.com adresine HTTPS yönlendirmesine izin verilir. [Open-Meteo](https://open-meteo.com/) verileri CC BY 4.0 kapsamındadır. [Avrupa Merkez Bankası](https://www.ecb.europa.eu/) kurları referans amaçlıdır.

## İzin matrisi

| Yetki | Amaç ve tetikleme |
| --- | --- |
| Pano | Aktif anahtarı açıkken yeni kopyaları izler. Kapatıldığında geçmiş gizlenir. |
| Anahtar Zinciri | Yerel AES-256-GCM anahtarını korur. Eşzamanlama kapalıdır. |
| Erişilebilirlik | Seçilen pencere işlemleri, Eject ve sistem medya komutları |
| Ekran Kaydı | HEX büyüteci için tek kare. İstekle seçilen bölgeyi yakalama. İsteğe bağlı kontrast ayarı açıkken menünün arkasında iki saniyede bir küçük bir alanı örnekleme |
| Renk seçici | Sistem damlalığının döndürdüğü rengi kopyalama |
| Kamera | Ayna açıkken canlı önizleme |
| Takvim | Bağlanınca yaklaşan toplantıları bulma |
| Bluetooth | Etkinleştirildiğinde kulaklık bilgileri. Doğrudan sürümde ayrıca onaylarsan yakındaki Bluetooth yayınlarını sürekli tarar. Yaklaşık kutu yüzdesi eşleştirilmiş cihazı doğrulamaz. Tarayıcı kimlik veya yayın kaydetmez. |
| Otomasyon | Açık oynatıcıları ve etkin tarayıcı sekmesindeki medyayı sorgulama ve denetleme |
| Dosyalar | Sürüklenen veya açıkça seçilen dosyaları işleme |

Gizli, geçici, otomatik ve tanınan parola yöneticisi işaretleri okunmadan önce filtrelenir. İşaretsiz sırlar kaydedilebilir. Varsayılan geçmiş bellekte, notlar şifrelidir. 30 dakika seçeneği sabitler dahil her kaydı ve notu son düzenleme zamanına göre temizler. Uygulama kapalıysa kontrol sonraki açılıştadır. Eski şifresiz dosyaların yedekleri ayrıca yönetilmelidir.

## Derleme

Bu dizini GitHub deposunun kökü olarak kullan. macOS’te Xcode, Python 3 ve testler için Node.js gerekir.

```bash
bash build.command Direct
bash Installer/build.sh
bash build.command Store
```

Direct tam sürümdür. Store ayrı uygulama kimliğiyle App Sandbox kullanır. APP_STORE hem Swift hem Objective-C kaynaklarında pencere yönetimi, Eject, SkyLight, otomasyon ve harici komutları dışarıda bırakır. Mağaza adayında medya uygulamasına geçiş, dosyadan yerel OCR ve kulaklık bağlantısı desteklenir. Sistem medya tuşları, alan yakalama ve sistem raporuna dayalı pil ölçümü doğrudan sürümdedir. Apple incelemesi yapılmadı.

Yerel derleme varsayılan olarak geçici imzalıdır. Doğrudan dağıtımda ADA_IDENTITY değişkenine Developer ID Application kimliğini, ADA_NOTARY_PROFILE değişkenine Anahtar Zinciri’ndeki notarytool profil adını ver. Derleme Hardened Runtime ile imzalar, onay sonucunu kontrol eder ve bileti iliştirir. Kimlik bilgilerini repoya koyma. Mağaza dağıtımı ayrıca takım kimliği, uygun profil ve App Store Connect incelemesi gerektirir.

GitHub Actions iş akışı iki paketi temiz macOS ortamında derler ve her kaynak revizyonu için ZIP ile SHA-256 çıktıları üretir. İş akışının çalışması için bu dizin GitHub’a yüklenmeli ve Actions etkin olmalıdır. CI çıktıları Apple noter onaylı dağıtım paketi değildir.

## Lisans

Ada kaynak kodu [MIT](LICENSE). Lucide simgelerinin [lisans bildirimi](Lucide-LICENSE.txt) ayrıca geçerlidir.

Ada 3.5 kullanım notları
-----------------------
• ⏏ Ada’yı gizler veya gösterir. Tuşları Tercihler → Kısayollar bölümünde değiştirebilirsin.
• Ada açıkken ⌘K ile Araçlar ve Pano arasında geçiş yapabilirsin.
• Özel komutlar, kendi seçtiğin dosyalarla toplu işlemler yapmanı sağlar. Tercihler → Genel → Özel komutlar bölümünden eklediğin dosyalar Araçlar → Otomasyonlar altında görünür. Çalıştırmadan önce Ada onayını ister.
• Hava durumu için tercihlerde şehir seçip Open-Meteo erişimini onayla. Gündüz, gece ve yağış animasyonları son alınan hava verisine göre değişir. Sıcaklığa tıklayarak şehir, rüzgâr ve güncelleme saatini görebilirsin. Birikim görsel bir efekttir. Sistem ayarlarında Hareketi Azalt seçeneği desteklenir.
• Dosyaları Ada’ya sürükle. Solda bırakırsan rafta kalır. Sağda bırakırsan AirDrop alıcısını macOS üzerinden seçersin. Birden fazla dosyayı raftan birlikte paylaşabilirsin.

Eğlence modu
------------
Tercihler → Genel → Eğlence modu ilk kurulumda kapalıdır. Açtığında varsayılan Güncel hava seçeneği, onayladığın şehrin son verisini kullanır. Şehir yoksa bir şehir ya da 12 hazır efektten birini seç. Hazır efektler çevrimdışı çalışır ve Ada’daki gerçek hava bilgisini değiştirmez. Efektler Ada’nın yer aldığı ekranı kaplar. Hareketi Azalt açıkken görüntü sabittir.

Kar yağarken fareyi durdurursan imlecin üstünde kar birikir. Pencerenin üst kenarını fareyle süpürerek karı temizleyebilir veya pencereyi hızlıca sağa sola sallayarak biriken karı dökebilirsin.

Dosyayı Ada’ya sürükleyip soldaki Rafa bırak. AirDrop için sağdaki alana bırakıp macOS penceresinden alıcıyı seç. Dosya rafta da kalır.

Araçlar → Eğlence modu üzerinden açıp kapatabilir, efekt ve yoğunluk seçebilir veya Birikimleri temizle düğmesini kullanabilirsin. Fareyle üzerinden geçmek veya basılı sürüklemek birikimi süpürür. Fare tıklamaları uygulamalara iletilir. Doğrudan sürüm, mevcut Erişilebilirlik izniyle Dock simgelerinin sınırlarını da kullanır. İzin yoksa pencere efektleri çalışmaya devam eder.

3.5 · Kar küreme
Araçlar → Eğlence modu → Kar seç. Rüzgâr ve fizik panelinde Yüzeylerde birikim ve İmleçle temizle açıkken imleci pencerenin veya simgenin üst kenarında gezdir. Küreme aracı otomatik belirir. Karı temizlemek için fareye basman gerekmez. Görünen Finder masaüstü ve Dock simgeleri için macOS’in mevcut Erişilebilirlik izni kullanılır. Tam ekranda hava efekti duraklar ve masaüstüne dönünce yeniden başlar.

### 3.5.1 · Finder ile dosya bırakma

Ada, sürükleme sırasında sabit panelini gizler. Etkin masaüstünde görünen iki kartı doğrudan AppKit çizer. İmleç bir hedefe girdiğinde “Bırakmaya hazır” durumunu NSDraggingDestination belirler. Yakınlık denetimi yalnızca pencereyi açar. Dosyalar sadece performDragOperation veya kullanıcının onayladığı dosya seçiciden alınır. AirDrop için alıcıyı macOS üzerinden sen seçersin.

Tests/DragDestinationTests.m macOS üzerinde iki kartı, hareketle hedef değiştirmeyi, eski Finder dosya listelerini ve geçersiz veriyi sınar. Tests/ShelfUI.py dosya seçme, tekli ve toplu paylaşma komutlarını denetler. Bu testler gerçek Finder aktarımını ve kablosuz paylaşımı kapsamaz.

3.6 · Dış çerçeve ve Dock
Araçlar → Eğlence modu → Rüzgâr ve fizik yolunu aç. Kar, Yağmur, Kırağı veya Sonbahar seç. “İmleçle temizle” açıkken dış kenara yaklaş. İmleci tıklamadan gezdirerek birikimi temizle. Pencere içi her zaman korumalıdır. Simgelere özel efektler macOS’in sunduğu sınır bilgisine bağlıdır.

3.6.1 · Eğlence modu paneli
Panelin içindeki × düğmesi pencereyi kapatır. Panel odaktayken Esc veya ⌘W de kullanabilirsin. Araçlar → Eğlence modu → Rüzgâr ve fizik seçeneğine yeniden tıklamak da paneli kapatır. Efekt seçimin korunur. Efektleri durdurmak için Eğlence modu anahtarını kapat. Paneli başlığından sürükleyebilirsin.
