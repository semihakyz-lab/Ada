# Ada 3.9.2 · Dış çerçeve ve Dock

Araçlar → Eğlence modu → Rüzgâr ve fizik paneli sağ üstte açılır. Dört hızlı seçim modu doğrudan açar. Güncel hava ve önceki efektler Hava menüsünde kalır. “Yüzeylerde birikim” ve “İmleçle temizle” ayrı kaydedilir. İç çalışma alanı her iki ayardan bağımsız olarak korunur.

| Mod | Dış yüzey | İmlecin yanındaki araç |
|---|---|---|
| Kar | Kavisli üst birikim, kopan uçlar ve altta buz sarkıtları | Kürek |
| Yağmur ve fırtına | Sıçrama, su çizgisi ve kenarda akan damla | Çekçek |
| Buz ve kırağı | Kristal çizgileri, buz şeridi ve sarkıtlar | Kazıyıcı |
| Sonbahar | Yağmurla savrulan ve kenarlarda kalan yapraklar | Fırça |

## İçerik koruması

1. DesktopWeather, fare olaylarını geçiren ana NSPanel’i normal uygulama seviyesinin bir kademe altına koyar. Uygulama pencereleri önde kaldığından pencere hareketi sırasında da normal opak içerikler yağışı örter.
2. WeatherColliders, CGWindowListCopyWindowInfo ile görünür pencerelerin dış sınırlarını arka planda alır. Aynı ekranın sol üst köşesi ortak başlangıçtır. Ada kendi NSPanel sınırını ekler. WebKit düğme taraması ve öndeki uygulamanın AX alt öğelerini inceleyen yol kaldırılmıştır.
3. ExteriorMask, her pencerenin üst ve alt çizgisinde yatay dilim oluşturur. Her dilimde kapalı aralıkların birleşimini çıkarır. Aynı bölgeyi iki kez kapatmak boşluk açmaz. DryWorkspace, sonuçla Metal ve Core Animation katmanlarının ortak kapsayıcısını maskeler. Geçerli ilk pencere listesine kadar görüntü gizlidir. Saydam pencere maskesi son alınan ölçüme dayanır. Sürüklerken geometri ölçümü sıklaştırılır.
4. Pencere içi ve ekran tabanı için eski kimlikler fizik motoruna verilse bile elenir. Pencere üst kenarı tüm parçacık derinliklerini yakalar. Kar profili kenar yarıçapı tahminine göre incelir. Pencerelerde 14 puana, simgelerde genişliğin yüzde 22’sine kadar kavis kullanılır.
5. Alt Dock için sistemin bildirdiği Dock penceresi, bu bulunamazsa görünen simgelerin zarfı kullanılır. DockCaps üstten 64 puan genişletilmiş şeritte çizim yapar, çalışma pencerelerinin üstünü tekrar maskeler. DockGeometry ve FinderIcons doğrudan sürümde mevcut Erişilebilirlik izniyle simge boyutlarını alır. İzin yoksa veya macOS simgeyi sunmazsa o simgeye özel birikim hesaplanamaz. Bu mod kendi başına izin istemez. Ekran görüntüsü, dosya adı, metin ve kart içeriği okunmaz.

## Fizik ve çizim

- WeatherShader ve WeatherMetal, Metal hesaplama çekirdeğini ve örneklenmiş üçgen ağları kullanır. SwiftUI panelindeki şiddet ve rüzgâr ayarı simülasyonu besler. Kar sırtları yüzey profillerinden oluşturulur. Yağmurda yansıma, uzama ve kırılma yaklaşık olarak gölgelendirilir.
- ExteriorTrim yan ve alt yüzeylerdeki nem, kırağı ve temizlenmiş aralıkları günceller. AutumnLeaves perspektifli Core Animation yapraklarını rüzgâr ve yerçekimiyle taşır. Yapraklar, kristal ayrıntılar ve araçlar Core Animation ile katmanlı olarak çizilir.
- WeatherTool, sistem imlecinin yanında perspektifli parçalarla çizilir. Tıklamalar alttaki uygulamaya gider. WeatherLedge.clearSweep, iki imleç örneği arasındaki doğru parçasına en yakın noktayı bulur. Kar ve suyun kesit alanını hesaplayıp hareket yönüne dağıtır. Yarıçap karda ve buzda 29, yağmurda 36, yapraklarda 42 puandır. Temizlenen örnekler 3,2 saniye yeni birikim kabul etmez.
- Tam ekranda sahne durur. Hareketi Azalt açıkken sabit görünüm kullanılır. Düşük güçte Metal hedefi 30 Hz, normal kullanımda ekran hızına göre 60–120 Hz’dir. 200.000 parçacık tampon sınırıdır. Gerçek parçacık sayısı çözünürlük, yoğunluk ve GPU süresine göre değişir. Metal başlatılamazsa Core Animation devrede kalır.

## Denetim

Tests/WeatherGeometryTests.swift örtüşen pencereleri, eski iç öğelerin reddini, Dock sınırlarını ve köşe geometrisini doğrular. Tests/WeatherPhysicsTests.swift çarpışma ve imleç hareketini kapsar. Tests/ToolsUI.py arayüz seçeneklerini ve iç bölge taramasının kaldırılmasını kontrol eder. Gerçek hızın ölçümü için Mac üzerinde Instruments → Metal System Trace kullanılır. Özellikle yarı saydam pencerelerin hareketi, otomatik gizlenen Dock, simge büyütme ve tam ekran geçişleri donanımda ayrıca kontrol edilmelidir.

## 3.7 birikim modeli

WeatherLedge, fiziksel yüzey başına yükseklik ve temizleme süresi tutar. Her isabet şiddetle orantılı yük ekler. Merkezden uzaklaştıkça katkı doğrusal azalır. Gölgede kalan veya temizlendikten sonra bekleyen sütunlardan yük aktarılmaz. Metal yoğun fırtınada görsel ayrıntı için eklediği parçacıkları birikim örneğinden ayırır. Böylece en yüksek ayarda dolum hızı aniden katlanmaz.

İki yönlü tarama, eğim sınırını aşan komşu sütunları aynı karede birleştirir ve toplam kesit alanını koruyarak bir rampa oluşturur. Temizlenen yüzey yeni yağışa kısa süre kapalı kalsa da yerçekimi işlemeye devam eder. Eşik kar için sütun genişliğinin 0,48 katı, su için 0,155 katıdır. Su iki açık uçta 5 puanlık eşiği geçince dökülür. Karın kopma eşiği yüzeye ve önceki kopmalara göre değişir. Ortada sabit yükseklik sınırı yoktur. Toplam yük, yağış ve dökülme dengelendiğinde durağanlaşabilir. Ekran dışında kalan kısım görünmez. GPU çarpışma yüzeyleri en fazla 2 puan farklı komşu yükseklikleri birleştirerek yukarıdan aşağı sıralar. Kar topakları saniyede 280 puanlık son hıza kadar ivmelenir. Su ve buz daha hızlı düşer.

IceCluster, pencere kimliğinden tekrarlanabilir aralıklar, boylar, eğimler ve büyüme hızları üretir. Kısa sarkıtlar 8–18, orta boylar 20–38, ana sarkıtlar 40–70 puana kadar büyür. Ana sarkıtların tabanı 5–10 puandır. ExteriorTrim yerel yükü örnekler ve hedef boya zamanla yaklaşır. İmleçle temizlenen yerler 3,2 saniye bekler. Bu değerler macOS mantıksal ekran birimleridir.

## Rüzgâr, temas ve kopma

Ekran düzlemindeki yaklaşık model, otomatik modda mevcut hava verisindeki rüzgârın yatay bileşenini kullanır. Pozitif hız sağa, negatif hız sola gider. Rüzgârı karşılayan köşede kar tanelerinin çarpma noktaları dar bir alanda toplanır. Hız arttıkça üst tabakadaki gevşek taneler sürüklenir. Küçük simgelere ulaşan ön plan yağışı ayrı örneklenir.

Üstteki engelle aradaki boşluk dolunca yük açık tarafa kayar. Pencere ve simgeler macOS’un verdiği dikdörtgenlerle ve tahminî köşe yarıçaplarıyla temsil edilir. Gerçek simge pikselleri okunmaz. Metal gölgelendirmesi yüzey eğimini, temas gölgesini ve kristal dokusunu kullanır.

Karın uçtaki birkaç sütununun ortalama yükü eşiği yeterince uzun süre aşınca tabakanın bir bölümü kopar. Kürek ve çekçek kenardan aşan yükü düşürür. Buzun temas edilen noktanın altındaki parçası dönerek düşer. Altta bir yüzeye çarpan parça, kesit alanını yeni sütunun genişliğine göre aktarır. Ekrandan çıkan parçalar simülasyondan ayrılır. Bu davranışlar görsel amaçlıdır. Fiziksel ölçüm için kalibre edilmemiştir.
