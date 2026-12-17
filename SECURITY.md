# Güvenlik politikası

En güncel 3.x sürümü için bildirimleri değerlendiriyoruz. Daha eski sürümlerde yerel arşivler şifresiz olabilir.

## Özel bildirim

GitHub deposunda **Security → Advisories → Report a vulnerability** üzerinden özel bildirim aç. Bu seçenek etkin değilse bakım sorumlusunun GitHub profilindeki özel iletişim kanalını kullan. Bu kanallar yoksa herkese açık bir konuda yalnızca özel bildirim kanalının etkinleştirilmesini iste. Açığın ayrıntılarını orada yayımlama.

Sürüm, macOS sürümü, dağıtım türü, gerekli izinler, beklenen ve gerçekleşen davranış ile yapay veriler kullanarak tekrarlama adımlarını ekle. Gerçek pano içeriği, parola, erişim anahtarı, kişisel ekran görüntüsü veya arşiv gönderme. Düzeltme ve yayımlama takvimi için bakım sorumlusuyla özel kanalda anlaş.

## Bakım sorumluları

Depo yayımlanırken özel bildirimleri etkinleştir. Sürüm paketleriyle birlikte SHA-256 değerlerini, kaynak revizyonunu, imza ve noter durumunu yayımla. Pull request işlerinde dağıtım anahtarlarını kullanma. Hassas verileri örnek dosyalara veya CI günlüklerine ekleme.

## Sürüm güvenliği

Uygulama içi dağıtımda [imzalı yayın sürecini](Release/README.md) kullan. Yalnızca GitHub sürüm metninde bulunan bir özete güvenme. İmza uyuşmazlığında kurulumu durdur. Anahtar sızıntısı şüphesinde yayınları durdur ve doğrulanmış ayrı bir kanaldan yeni anahtarlı sürüm dağıt.
