# OciDeck — Panduan pengguna

> **Stichting LibreKAT** · 2026-11-30

Gunakan OciDeck untuk membuat presentasi dan dokumen. Mulai di peramban atau instal aplikasi desktop untuk bekerja dengan folder proyek lokal.

## Membuka atau menginstal OciDeck

### Peramban

[Buka OciDeck di peramban](https://ocideck.librekat.nl/). Anda tidak perlu menginstal apa pun. Unduh pekerjaan sebelum menutup tab. Salinan presentasi di peramban bersifat opsional dan dapat hilang jika data situs dihapus.

### Windows

1. Unduh penginstal Windows x64 `ocideck-windows-x64-setup-<version>.exe` dari [rilis OciDeck](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest).
2. Jalankan penginstal dan buka OciDeck dari menu Mulai. Tanpa hak administrator, pilih instalasi untuk akun Anda. Jika SmartScreen memperingatkan bahwa berkas tidak ditandatangani, ikuti langkah verifikasi di catatan rilis. Jika kebijakan memblokir instalasi, hubungi administrator.
3. Untuk memperbarui, tutup OciDeck dan jalankan penginstal baru. Untuk versi portabel, ekstrak ZIP dan buka `OciDeck/ocideck.exe`.

### macOS

1. Unduh ZIP macOS dari [rilis OciDeck](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest). Aplikasi ditandatangani dan dinotarisasi oleh Apple. Aplikasi memerlukan macOS 12 atau yang lebih baru dan mendukung Apple Silicon serta Intel.
2. Ekstrak ZIP, pindahkan `OciDeck.app` ke folder Applications, lalu buka. Untuk memperbarui, tutup OciDeck dan ganti aplikasi dengan salinan baru.
3. Di Apple Silicon, Anda juga bisa memakai [tap Homebrew OciDeck](https://pawprint.vigilis.online/LibreKAT/homebrew-ocideck).

### Linux

Pilih paket x86 64-bit dari [rilis OciDeck](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest).

- **Debian 13, Ubuntu, atau Linux Mint.** Instal `.deb` dengan pengelola paket. Untuk Debian 13, gunakan arsip khusus Debian 13.
- **Fedora atau openSUSE.** Instal `.rpm` dengan pengelola paket.
- **Distribusi lain.** Beri AppImage izin eksekusi lalu buka. Langkah penggunaan Flatpak dan arsip portabel tersedia di catatan rilis.
- Untuk memperbarui, instal paket baru atau ganti unduhan portabel. Simpan pekerjaan di luar folder aplikasi.

## Membuat atau membuka presentasi atau dokumen

1. Di layar awal, pilih **Presentasi baru** atau **Dokumen baru**. Gunakan **Buka...** untuk berkas Markdown (`.md`) atau paket OciDeck (`.ocideck`).
2. Tambahkan slide dan pilih jenis, misalnya judul, daftar, atau gambar. Untuk dokumen, tulis di editor visual atau sunting sumber Markdown.
3. Simpan dengan `Ctrl+S` di Windows dan Linux atau `Cmd+S` di Mac. Di peramban, simpan berkas yang diunduh. Di desktop, pertahankan seluruh folder proyek beserta medianya.

## Menyajikan, mengekspor, atau berbagi

- Pilih **Mempresentasikan**, gunakan tombol panah, lalu keluar dengan `Esc`. Di Linux dengan Wayland, gunakan jendela yang aktif. Untuk layar terpisah, buka hasil ekspor HTML luring di peramban pada layar tersebut.
- Pilih **Ekspor**. Gunakan PDF untuk tata letak tetap, HTML untuk peramban, atau `.ocideck` untuk membagikan pekerjaan yang dapat disunting beserta medianya.
- Tinjau hasil pemeriksaan privasi dan salinan yang akan dibagikan. Hasil ekspor dengan data disamarkan tetap menyimpan data asli pada sumber. Pemeriksaan peramban memindai teks. Periksa sendiri foto yang menampilkan orang.
- Jika organisasi Anda memakai OciServe, buka berkasnya dari layar awal. Untuk undangan atau tautan berbagi, ikuti petunjuk yang Anda terima.

## Menyesuaikan OciDeck dengan kebutuhan Anda

- Buka **Pengaturan**, lalu **Umum**, untuk memilih bahasa antarmuka dan memperbesar teks sampai 200%.
- Gunakan tombol pencarian dan pengaturan ukuran teks di panduan ini.
- Tambahkan teks alternatif yang bermakna pada gambar. Untuk pembaca yang menggunakan teknologi bantu, pilih alternatif teks saat mengekspor HTML dan periksa hasilnya.

## Bantuan selengkapnya

- [Pintasan papan ketik](SHORTCUTS.md)
- [Fitur dan batasan aksesibilitas](ACCESSIBILITY.md)
- [Mengatasi masalah umum](TROUBLESHOOTING_GUIDE.md)
- [Menyiapkan perekaman dan transkripsi](TRANSCRIPTION_SETUP.md)
- [Referensi terperinci dalam bahasa Inggris dan Belanda](USER_GUIDE.md)
