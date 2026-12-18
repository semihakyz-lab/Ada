#!/bin/bash
set -eu
fail() { printf '\n%s\n' "$1" >&2; exit 1; }
[ "$(uname -s)" = Darwin ] || fail "Bu kurucu yalnızca Mac üzerinde çalışır."
version=$(/usr/bin/sw_vers -productVersion)
[ "${version%%.*}" -ge 12 ] || fail "Ada için macOS 12 veya daha yeni bir sürüm gerekli."
cd "$(dirname "$0")"
sourceApp="$PWD/Ada.app"
targetDir="$HOME/Applications"
if [ ! -e "$targetDir/Ada.app" ] && [ -e /Applications/Ada.app ]; then targetDir=/Applications; fi
target="$targetDir/Ada.app"
backup=""
[ -x "$sourceApp/Contents/MacOS/Ada" ] || fail "Ada.app bulunamadı. ZIP dosyasını tamamen açıp kurucuyu aynı klasörden çalıştır."
[ ! -L "$target" ] || fail "Hedef bir bağlantı. Kurulum durduruldu."
if /usr/bin/pgrep -x Ada >/dev/null; then
  fail "Önce Ada ayarlarından Ada’dan çık seçeneğine tıkla. Ardından kurucuyu yeniden aç."
fi
/usr/bin/codesign --verify --strict "$sourceApp" || fail "Ada doğrulanamadı. Kurulum iptal edildi."
terms="$sourceApp/Contents/Resources/Sozlesme.txt"
[ -s "$terms" ] || fail "Sözleşme eksik. Kurulum durduruldu."
/bin/cat "$terms"
printf '\nKurulum ve kullanım koşullarını kabul ediyorsan KABUL yazıp Enter tuşuna bas. Diğer yanıtlar kurulumu iptal eder.\n> '
IFS= read -r agreement || exit 0
if [ "$agreement" != KABUL ]; then
  printf 'Kurulum iptal edildi. Mevcut sürüm korunuyor.\n'
  exit 0
fi
if [ -e "$target" ]; then
  bundle=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$target/Contents/Info.plist")
  [ "$bundle" = local.ada.island ] || fail "Aynı adlı farklı bir uygulama bulundu."
  [ -w "$targetDir" ] || fail "Bu klasörde güncelleme yetkisi yok. Finder üzerinden Ada.app dosyasını güncelle."
  printf 'Eski Ada yedeklenip 2.5 sürümü kurulsun mu? [e/H] '
  read -r answer
  case "$answer" in e|E|evet|Evet) ;; *) exit 0 ;; esac
  backup=$(/usr/bin/mktemp -d "$targetDir/Ada Yedek.XXXXXXXX")
fi
/bin/mkdir -p "$targetDir"
stage=$(/usr/bin/mktemp -d "$targetDir/.Ada-kur.XXXXXXXX")
/usr/bin/ditto "$sourceApp" "$stage/Ada.app"
/usr/bin/codesign --verify --strict "$stage/Ada.app" || fail "Kopya doğrulanamadı. Kurulum durduruldu."
if [ -n "$backup" ]; then
  /bin/mv -n "$target" "$backup/Ada.app"
  printf 'Önceki sürüm %s içinde.\n' "$backup"
fi
if ! /bin/mv -n "$stage/Ada.app" "$targetDir/" || [ -e "$stage/Ada.app" ]; then
  if [ -n "$backup" ] && [ ! -e "$target" ]; then /bin/mv -n "$backup/Ada.app" "$target"; fi
  fail "Kurulum yapılamadı. Hedef klasörü kontrol et."
fi
/bin/rmdir "$stage" || fail "Hedef değişti. Kurulum tamamlanamadı."
printf 'Ada kuruldu. Konum: %s\n' "$target"
/usr/bin/open "$target" --args --terms-4.0.1 || fail "Ada kuruldu ancak açılamadı. Finder üzerinden kullanıcı klasöründeki Uygulamalar bölümüne bak."
