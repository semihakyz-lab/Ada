# Ada 3.9 — Proje mimarisi

| Dosya | Sorumluluk |
| --- | --- |
| Native/App/IslandCoordinator.swift | NSPanel yaşam döngüsü, görünürlük, geçici uyanma ve uygulama köprüsü |
| Native/Windows/Placement.swift | Ekran ve konum sınırları |
| Native/Preferences/PositionSettings.swift | Ekran seçimi, hizalama ve kalıcı konum |
| Native/Preferences/LoginItem.swift | Oturum açılışında başlatma |
| Native/Appearance/VisibilityAnimator.swift | Gizleme ve gösterme animasyonu |
| Native/Productivity/CMYK.swift | Pano renk dönüşümü |
| Native/Input/EjectKeyManager.swift | Tek Eject dinleyicisi, klavye kısayolu ve kayıt görünümü |
| Native/Appearance/LiquidGlassView.swift | Görünüm modeli, AppKit bulanıklığı ve SwiftUI optik katmanları |
| Native/Windows/WindowTilingManager.swift | AX pencereleri, sürükleme, hayalet önizleme ve düzen geri alma |
| Native/Windows/Layout.swift | Ekran koordinatlarından bağımsız yerleşim hesabı |
| Native/Preferences/PreferencesView.swift | Kısayol, gizleme, görünüm ve pencere ayarları |
| Native/Productivity | Hızlı işlemler ve otomasyonlar |
| main.m, *.inc, Views.h | Ada'nın mevcut AppKit paneli, pano, kamera, medya, ses ve raf hizmetleri |
| ui.html, modules.*, prepare.py | Mevcut WebKit arayüzü ve önizleme üretimi |
| Tests | Düzen ve davranış testleri |

## Olay sahipliği

Swift katmanı ana iş parçacığında tek bir koordinatör kullanır. Sürüklenen dosyalara raf, konumu gerçekten değişmiş harici pencerelere yerleşim yöneticisi bakar. Kısayol kaydı sırasında genel kısayol çalışmaz. Kullanıcının gizleme tercihi ile geçici uyanma ayrı tutulur. Pencere önizlemesi fare olaylarını almaz. Pencere, kamera ve ses servislerinin erişim izinlerini macOS yönetir.

## Mac üzerinde derleme

Xcode 15.4 ve macOS 14.5 SDK ile hedef macOS 12.0 olarak ayarlandı. Mevcut uygulama Objective-C ve WebKit kullanır. Yeni özellikler Swift 5 ve SwiftUI ile derlenir. Ek paket yöneticisi gerekmez. Yeni görünüm, WebKit'in arkasındaki NSHostingView üzerinden çizilir.

```bash
cd Ada
python3 prepare.py
./build.command
```

Paketle birlikte önceden üretilen Ada.html geldiğinden web kaynaklarını değiştirmediysen Python adımı isteğe bağlıdır. build.command iki mimariyi birleştirir ve yerel imza uygular. Dağıtım için Apple Developer ID ve noter onayı ayrıca gereklidir.

## Bağlantı ve testler

AdaInstall, NSPanel referansını ve AdaPin işlevini Swift tarafına geçirir. AdaCommand dar kapsamlı komutları iletir. NotificationCenter üzerinden arayüze geri bildirim gönderilir. Hızlı işlemler için QuickTools.swift ve Exchange.swift, hesaplama için solve.js kullanılır. Ekrandaki koordinatlar mantıksal puandır.

```bash
swiftc Native/Windows/Layout.swift Tests/LayoutTests.swift -o /tmp/AdaLayoutTests
/tmp/AdaLayoutTests
node Tests/CalculationTests.cjs
```

Tests/Pencere-Onizleme.html bağımsız bir simülasyondur. Gerçek pencere taşıma için macOS’te Erişilebilirlik izni ve uygun AX penceresi gerekir. Donanımda denenecekler aşağıdadır.

1. İzinli ve izinsiz Eject, klavye kısayolu çakışması, ayarlar kapatılırken kayıt iptali.
2. Gizli durumdan geçici AirPods ve dosya rafı uyanması, kapanınca geri gizlenme.
3. Çentikli ve çentiksiz ana ekran değişimi, hareket ve saydamlığı azaltma.
4. İki Finder penceresi ve farklı uygulamalarla sürükleme, üç sütun, kaydetme ve geri alma.
5. Zamanlı ve kalıcı uyku engellerinin birbirini etkilememesi, OCR ve pipet çıktısı.

```sh
swiftc Native/Windows/Placement.swift Native/Productivity/CMYK.swift Tests/PositionColorTests.swift -o /tmp/ada-position-tests
/tmp/ada-position-tests
```

## Masaüstü geçişleri

ScreenLayer.inc yükleme sırasında SkyLight işlevlerini arar. Ada yalnızca kendi oluşturduğu katmanı yönetir. AdaPin, pencerenin katman üyeliğini SLSCopySpacesForWindows ile kontrol eder. Ada 3.0 bağımsız katman düzeyini 400 olarak ayarlar. Önce 0xF sorgusuyla hedef üyeliğini doğrular. Ardından 0x7 sorgusundan dönen diğer masaüstü üyeliklerini kaldırır ve iki sorguyu yineler. Kilit, ekran koruyucu ve pasif oturum bildirimlerinde katmanı gizler. Kilit açıldığında, ekran değişiminde ve iki saniyelik bakım döngüsünde üyeliği yeniden denetler. Sonuç kodları SpacePolicy.h içindedir. Standart AppKit davranışı için standardSpaces tercihinin açık olması gerekir. Çalışma anında kullanılabilirlik ve imzalar macOS sürümlerine göre değişebilir.

Gerçek Mac'te doğrulama

1. İki masaüstü ile iki tam ekran uygulama aç. Konum bölümündeki katman durumunu kaydet.
2. İki yönde de yarım kaydırıp bekle ve geri dön. Ardından geçişleri tamamla. Ada'nın merkezini ekran kenarlarına göre ve görünürlüğünü geçiş boyunca kontrol et.
3. Ada gizliyken geçiş yap. Yalnızca etkinleştirilmişse ortam ışığı görünmeli. Ada'yı tekrar gösterip aynı hareketleri dene.
4. Harici ekranı seçip tekrarla. Uyku sonrası, menü açıp kapandıktan ve ekran görüntüsü aldıktan sonra da katman durumunu kontrol et.
5. Option ile standart modda açıp karşılaştır.

```sh
cc -std=c11 Tests/SpacePolicyTests.c -o /tmp/ada-space-tests && /tmp/ada-space-tests
```
