# OciDeck — Kullanım kılavuzu

> **Stichting LibreKAT** · 2026-11-30

OciDeck ile sunular ve belgeler oluşturun. Tarayıcıda başlayın veya yerel proje klasörleriyle çalışmak için masaüstü uygulamasını yükleyin.

## OciDeck’i açma veya yükleme

### Tarayıcı

[OciDeck’i tarayıcıda açın](https://ocideck.librekat.nl/). Kurulum gerekmez. Sekmeyi kapatmadan önce çalışmanızı indirin. Tarayıcıya isteğe bağlı kaydedilen sunu kopyası, site verileri temizlenirse kaybolabilir.

### Windows

1. Windows x64 yükleyicisi `ocideck-windows-x64-setup-<version>.exe` dosyasını [OciDeck sürümlerinden](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest) indirin.
2. Yükleyiciyi çalıştırın ve OciDeck’i Başlat menüsünden açın. Yönetici yetkiniz yoksa kendi hesabınız için yüklemeyi seçin. SmartScreen dosyanın imzasız olduğunu bildirirse sürüm notlarındaki doğrulama adımlarını izleyin. Kurallar yüklemeyi engelliyorsa yöneticinize başvurun.
3. Güncellemek için OciDeck’i kapatıp yeni yükleyiciyi çalıştırın. Taşınabilir ZIP dosyasını açıp `OciDeck/ocideck.exe` dosyasını da çalıştırabilirsiniz.

### macOS

1. macOS ZIP dosyasını [OciDeck sürümlerinden](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest) indirin. Uygulama imzalıdır ve Apple tarafından onaylanmıştır. macOS 12 veya üzeri gerekir. Apple Silicon ve Intel desteklenir.
2. ZIP dosyasını açın, `OciDeck.app` dosyasını Uygulamalar klasörüne taşıyın ve açın. Güncellemek için uygulamayı kapatın ve yeni kopyayla değiştirin.
3. Apple Silicon’da [OciDeck’in Homebrew deposunu](https://pawprint.vigilis.online/LibreKAT/homebrew-ocideck) da kullanabilirsiniz.

### Linux

[OciDeck sürümlerinden](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest) 64 bit x86 paketi seçin.

- **Debian 13, Ubuntu veya Linux Mint.** `.deb` dosyasını paket yöneticisiyle yükleyin. Debian 13 için ayrı arşivi kullanın.
- **Fedora veya openSUSE.** `.rpm` dosyasını paket yöneticisiyle yükleyin.
- **Diğer dağıtımlar.** AppImage dosyasına çalıştırma izni verip açın. Flatpak ve taşınabilir arşiv adımları sürüm notlarında bulunur.
- Güncellemek için yeni paketi yükleyin veya taşınabilir dosyayı değiştirin. Çalışmanızı uygulama klasörünün dışında saklayın.

## Sunu veya belge oluşturma ya da açma

1. Başlangıç ekranında **Yeni sunum** veya **Yeni belge** seçin. Markdown dosyası (`.md`) veya OciDeck paketi (`.ocideck`) için **Aç...** seçeneğini kullanın.
2. Bir slayt ekleyip başlık, liste veya resim gibi bir tür seçin. Belgeyi görsel düzenleyicide yazabilir veya Markdown kaynağını düzenleyebilirsiniz.
3. Windows ve Linux’ta `Ctrl+S`, Mac’te `Cmd+S` ile kaydedin. Tarayıcıda indirilen dosyayı saklayın. Bilgisayarda proje klasörünü medya dosyalarıyla birlikte tutun.

## Sunma, dışa aktarma veya paylaşma

- **Sunum yapma** seçeneğini kullanın, ok tuşlarıyla ilerleyin ve `Esc` ile çıkın. Wayland kullanan Linux’ta geçerli pencerede sunun. Ayrı ekran için çevrimdışı HTML çıktısını o ekrandaki tarayıcıda açın.
- **Dışa aktar** seçeneğini kullanın. Sabit düzen için PDF, tarayıcı için HTML veya medya içeren düzenlenebilir çalışma için `.ocideck` seçin.
- Gizlilik denetiminin sonuçlarını ve paylaşacağınız kopyayı inceleyin. Gizlenmiş verilerle dışa aktardığınızda özgün bilgiler kaynakta kalır. Tarayıcı metni denetler. İnsanların yer aldığı fotoğrafları kendiniz inceleyin.
- Kuruluşunuz OciServe kullanıyorsa dosyalarını başlangıç ekranından açın. Davet ve paylaşım bağlantıları için size gelen talimatları izleyin.

## OciDeck’i daha kolay kullanma

- **Ayarlar**, ardından **Genel** bölümünden arayüz dilini seçebilir ve arayüz metnini %200’e kadar büyütebilirsiniz.
- Kılavuzda sözcük bulmak için arama düğmesini, okuma boyutunu değiştirmek için metin boyutu düğmelerini kullanın.
- Resimlere anlamlı alternatif metin ekleyin. Yardımcı teknolojiler için HTML çıktısında metin alternatifini seçin ve dosyayı kontrol edin.

## Daha fazla yardım

- [Klavye kısayolları](SHORTCUTS.md)
- [Erişilebilirlik özellikleri ve sınırları](ACCESSIBILITY.md)
- [Yaygın sorunları giderme](TROUBLESHOOTING_GUIDE.md)
- [Kayıt ve transkripsiyon ayarları](TRANSCRIPTION_SETUP.md)
- [İngilizce ve Felemenkçe ayrıntılı başvuru kılavuzu](USER_GUIDE.md)
