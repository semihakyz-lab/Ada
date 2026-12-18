# Ada güncellemesi yayımlama

Doğrudan sürüm yalnızca semihakyz-lab/Ada deposunun son kararlı GitHub Release kaydını okur. Menüdeki denetim ve indirme ayrı onay alır. Mağaza sürümüne güncelleyici derlenmez.

## GitHub yayın biçimi

Başlıkta Ada, seriye ait yer adı ve sürüm numarasını kullan. 3.9 serisi Bozcaada, 4.0 serisi Gökçeada adını taşır. Küçük düzeltmelerde adı değiştirme. Sürüm açıklamasına, README’ye veya kurulum rehberine değişiklik özeti ekleme. Otomatik sürüm notlarını kapalı tut. İndirme, kurulum ve güvenlik bilgilerini koru. İmza satırını GitHub sayfasında gizlemek için ayrı satırlara sırasıyla `<!--`, eksiksiz `ADA1` kaydı ve `-->` yaz.

## İmzalama

1. Ana uygulama ve kurucu için hem üç bölümlü sürüm hem de sayısal yapı numarasını artır. Etiketi aynı kaynak revizyonuna bağla.
2. macOS üzerinde `bash build.command Direct` ve `bash Installer/build.sh` çalıştır. Apple imzası ve noter işlemi için README içindeki yönergeleri kullan.
3. Dağıtım sahibinin güvenilir makinesinde Python 3 ve cryptography ile `python3 Release/sign.py Ada-Kur.zip` çalıştır. Çıktıdaki ADA1 satırını tek satır halinde sürüm açıklamasına ekle.
4. GitHub Releases üzerinde etiketi örneğin `v3.9.0`, dosya adını tam olarak `Ada-Kur.zip` yap. Taslağı, imzayı ve SHA-256 değerini kontrol ettikten sonra kararlı yayın olarak paylaş. İmzadan sonra ZIP'i yeniden paketleme.

İmza Ed25519 ile UTF-8 olarak kodlanan `ADA1 YAPI SÜRÜM SHA256` metnine atılır. Yalnızca açık anahtar uygulamaya girer. Özel PEM dosyası varsayılan olarak kullanıcının ev klasöründe `.local/share/ada-signing/release.pem` yolundadır. Farklı bir konum için ADA_SIGN_KEY kullanılır. Dosya yalnızca sahibi tarafından okunabilmelidir. Şifreli bir çevrimdışı yedeğini koru. Depoya, CI günlüklerine, sürüm eklerine veya sohbetlere koyma.

Bağımsız çatallar yeni anahtar oluşturmak için `python3 Release/sign.py --initialize` kullanabilir. ReleasePolicy içindeki açık anahtarı ve depoyu kendi yayınlarına göre değiştirmelidir. Yeni anahtarı eski uygulamalar tanımaz. Anahtar kaybında güvenilir bir kanaldan yeni sürümü elle dağıtmak gerekir.

## Güven sınırları

İlk kurulumun kaynağını bağımsız doğrula. Güncelleme imzası Apple Developer ID ve noter onayından ayrıdır. GitHub hesabına erişen biri imzalama anahtarı olmadan yeni bir paketi mevcut istemcilere kurduramaz, ancak denetimi engelleyebilir veya geçerli eski bir yayını gösterebilir. Ada, yüklü sürümden düşük ya da aynı sürüme geçmez. İndirme ve kurulum için macOS üzerinde uçtan uca test yap.
