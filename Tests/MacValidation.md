# Ada için gerçek Mac doğrulaması

Bu liste henüz çalıştırılmamış cihaz testlerini kapsar. Denemelerde kişisel dosya ve takvim kullanmayın. İzin veritabanını sıfırlamayın.

## Kurulum ve erişim

1. Test hesabında macOS sürümünü, açık Ada kopyasının gerçek yolunu, sürümünü, paket kimliğini ve imzasını kaydedin. Kullanıcı ve sistem Uygulamalar klasörlerini kontrol edin.
2. Önceki pakette Ekran Kaydı ve Erişilebilirlik erişimini doğrulayın. Ada’dan çıkıp aynı konuma güncelleyin. Sözleşme değişmediyse tekrar onay istemediğini kontrol edin. Eski ve yeni imza gereksinimini karşılaştırın.
3. Araçlar → Ekran kaydı üzerinden izin açıkken kaynak seçimini açın. Deneme penceresini seçip kaydedin, duraklatın ve bitirin. Belgeler → Ada → Ekran kaydı altında dosyayı oynatın. Verilerini yönet sayfası açılmamalı.
4. Ayrı bir test hesabında ekran erişimini reddedin. Yalnızca Ekran ve Sistem Sesi Kaydı açıklaması görünmeli. Sistem Ayarları’ndan dönünce durumu tekrar kontrol edin. macOS yeniden başlatma isterse Ada’yı yeniden açın.
5. Ayrı bir yerel deneme takviminde boş 24 saat, ardından bir saat sonrasına Meet, Zoom ve Teams bağlantıları olan etkinlikleri ayrı ayrı deneyin. Tam erişim, yalnız yazma, kapalı takvim ve okunabilir takvim olmaması durumlarını karşılaştırın. Test bitince yalnız deneme etkinliklerini kaldırın.

## Pencereler ve performans

- İkinci ekranı ana ekranın soluna taşıyın. Küçültülmüş ve tam ekran pencerelerle birlikte üç normal pencere açın. Bu ekranda Yerleşim üzerinden üç sütun seçin. İlk pencereyi sağa bırakın. Diğer iki pencerenin konumunu ve sırasını koruduğunu doğrulayın. Düzeni değiştirin ve ikinci pencereyi sürüklerken Esc tuşuna basın. İlk pencere yerinde kalmalı, ikinci pencere sürükleme öncesindeki yerine dönmelidir.
- Aynı işlemi bir pencereyi kapatarak ve minimum genişliği hedef alandan büyük bir pencereyle deneyin. Uyarıyı ve geri dönüşü kontrol edin.
- Aynı çözünürlükte, aynı açık uygulamalar ve ayarlarla iki sürümde Instruments üzerinden SwiftUI ve Time Profiler kaydı alın. Menüden Tercihler’i açıp ilk yanıt veren kareyi ölçün. Genel, Görünüm, Kısayollar ve Gizlilik arasında on tur geçin. Tercihler’i on kez kapatıp açın. Son kapanıştan 30 saniye sonra CPU, fiziksel bellek, canlı pencere ve zamanlayıcı sayılarını karşılaştırın.
- Uyanık Tut açık ve kapalıyken pmset -g assertions çıktısında Ada’nın PreventUserIdleDisplaySleep engelini kontrol edin. Odak turu ve elle uykuya geçişi ayrıca sınayın.
- AirPods, medya, iki bildirim boyutu ve menüyü önce çentik, sonra yüzen temada açıp kapatın. Hareketi Azalt açık ve kapalıyken üst kenarı, alt köşeleri ve geçişi yarıda kestiğinizde kalan maskeyi inceleyin.

## Dil ve yerleşim

- Sistem dili desteklenmediğinde İngilizceyi doğrulayın. Genel bölümünde sekiz dili sırayla seçin. Ada’yı yeniden açıp menü, kılavuz, kayıt, takvim, VoiceOver etiketleri ve kısa yol çemberini kontrol edin. Pano metni ve dosya adları aynen kalmalı.
- Üç sütunu doldurun ve AXPosition ile AXSize değerlerini kaydedin. Soldaki pencerenin x konumuna genişliğini ekleyince ortadaki pencerenin x konumu çıkmalı. Aynı işlemi sağ kenarda ve farklı ölçekli ikinci ekranda yineleyin. Gölge ve köşe piksellerini ölçüme katmayın.
- Kaynak kökünde python3 prepare.py ve python3 Tests/Languages.py ile web görünümünü sınayın. Playwright ve Chromium gerekir. Simülasyon için swiftc Native/Windows/Mosaic.swift Tests/GuideFixture.swift -o /tmp/guide ve /tmp/guide > /tmp/frames ardından python3 Tests/GuideUI.py /tmp/frames çalıştırın.
