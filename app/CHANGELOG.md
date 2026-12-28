# Changelog fiBOnanci

## v1.1.4 (2026-12-28)

Pembaruan **Dashboard V2**, **Streak Hemat** berbasis snapshot harian dan heatmap, animasi serta navigasi inline pada **Audit Kesehatan Finansial**, pohon kategori dengan aksi inline, dikte suara pada kolom catatan, perbaikan deteksi **DANA**, isolasi proses listener Android (`:listener`) agar hemat RAM saat idle, serta penyempurnaan UX harian.

### Fitur Baru
- **Dashboard Redesign V2** — Menggabungkan *Safe-to-Spend* bulanan dan kuota harian ke kartu hero dengan busur Fibonacci, indikator *Daily Pace*, dan badge streak saat aktif. Menambahkan panel *Total Kekayaan & Progres Tagihan*, kartu *Arus Kas Hari Ini* dengan pita rasio dan legenda Top-3 kategori interaktif, strip *Split Bill* satu baris, tombol pencarian inline di sebelah judul *Riwayat*, serta ilustrasi *empty state* monoline. Seluruh transaksi hari ini tampil tanpa batas pratinjau 5 kartu.
- **Heatmap & Pengerasan Streak Hemat** — Menambahkan heatmap bergaya GitHub untuk riwayat streak serta `DailyBudgetSnapshotStore` agar batas anggaran harian historis tidak berubah surut. Streak kini dihitung dari hari selesai, langsung reset saat melewati batas hari ini, dan konsisten mengikuti rekening operasional lintas Dashboard, Kalender, Notifikasi, dan Kartu Bagikan.
- **Dikte Suara di Kolom Catatan** — Menambahkan tombol mikrofon inline pada kolom catatan (tambah/edit transaksi, edit inbox notifikasi, dan pelunasan split bill) agar catatan bisa diisi lewat suara tanpa selalu mengetik.
- **Aksi Snackbar & Pengaman Keluar Aplikasi** — Mengetuk snackbar *Notifikasi Otomatis Tercatat!* kini langsung membuka modal Kotak Masuk Notifikasi. Keluar dari aplikasi di layar utama memerlukan dua kali tekan/swipe *Back* dalam 2 detik (sub-halaman Pengaturan tetap kembali ke menu utama terlebih dulu).

### Peningkatan
- **Audit Kesehatan Finansial Interaktif & Inline** — Menambahkan animasi masuk dan animasi bar (menghormati *Reduce Motion*), interaksi ketuk pada ring orbital dan bar proporsi saldo/kantong untuk melihat penjelasan tiap metrik, serta memindahkan aksi (*Cek Tagihan*, *Detail Kantong*, *Tambah Kantong*, *Safe-to-Spend*) ke navigasi inline tanpa menumpuk modal baru.
- **Pohon Kategori Inline** — Mengetuk node kategori di Pengaturan kini membuka tombol *Edit* dan *Hapus* langsung di bawah node tersebut lengkap dengan nama penuh (tidak lagi terpaku jauh di bawah pohon).
- **Kebijakan Hide Balance Lebih Praktis** — Nominal transaksi harian individu pada tumpukan kartu kini tetap terbaca saat *Hide Balance* aktif, sementara saldo utama, saldo rekening/kantong, piutang, dan arus kas/laporan agregat tetap disembunyikan.
- **Total Dinamis di Riwayat Pengeluaran** — Angka pemasukan dan pengeluaran di header *Riwayat Pengeluaran* kini menyesuaikan tab/filter aktif, serta menampilkan total satu bulan saat hari terpilih tidak memiliki transaksi.

### Perbaikan
- **Deteksi Notifikasi DANA & Isolasi Proses `:listener`** — Menyelaraskan `syncAllowedPackages` saat menambah rekening tanpa memilih preset (mencegah *dynamic whitelist* basi membuang notif DANA sebelum masuk parser), melonggarkan filter struk *DANA Cicil* dan transfer dengan footer promo/keamanan, serta memisahkan `FibonanciNotificationListener` dan `NotificationQueueProvider` ke proses Android `:listener` (SQLite terenkripsi `AndroidKeyStore` dengan migrasi otomatis dari `SharedPreferences` lama) agar tidak menahan `FlutterEngine` saat idle.
- **Urutan Pemilih Kategori Stabil** — Memperbaiki bug kategori yang selalu berpindah ke posisi pertama saat dipilih dari tampilan *Semua* pada form transaksi.

---

## v1.1.3 (2026-12-23)

Pembaruan tampilan **Dashboard** dengan carousel *Masuk / Keluar / Split Bill* interaktif di atas *Riwayat Transaksi*, kontrol header morphing 3 titik, deteksi model & provider AI otomatis, vault keamanan native iOS, serta perbaikan konsistensi Light Mode dan efek blur modal.

### Fitur Baru
- **Carousel Masuk / Keluar / Split Bill di Dashboard** — Kartu *Masuk* dan *Keluar* kini tampil berdampingan dalam satu layar di atas *Riwayat Transaksi* tanpa dot indicator, dengan kartu *Split Bill* mengintip di sisi kanan saat ada piutang aktif. Kartu *Keluar* dilengkapi grafik batang Top-3 kategori interaktif (ketuk batang untuk menyorot nominal & persentase). Mengetuk *Masuk*/*Keluar* membuka **Laporan Keuangan** layar penuh, dan mengetuk *Split Bill* membuka daftar serta pelunasan secara inline tanpa menumpuk modal baru.
- **Kontrol Aksi Header Morphing 3 Titik** — Bar aksi di header Dashboard disederhanakan menjadi 3 titik minimalis (tanpa card wrapper) yang membesar sementara selama 5 detik saat disentuh atau ada notifikasi masuk, lengkap dengan shortcut sembunyikan nominal dan animasi perpindahan titik notifikasi ke titik terakhir saat mengecil.
- **Deteksi Otomatis Provider & Model Tanya AI** — Mengenali provider dari prefiks API key (`gsk_`, `xai-`, `sk-or-`, `AIza`, `sk-proj-`) dan mengambil daftar model chat tersedia langsung dari endpoint provider dengan pencarian serta opsi input manual.
- **Vault Keamanan Native iOS** — Menambahkan `IosSecurityVault` di `AppDelegate.swift` berbasis Keychain, enkripsi CryptoKit AES-GCM (`ENC_V1`), dan `LocalAuthentication` untuk penyimpanan kunci database serta kredensial aman di iOS.

### Perbaikan
- **Konsistensi Light Mode & Keterbacaan** — Menyesuaikan warna aksen Light Mode agar lebih nyaman di mata serta memperbaiki kontras tombol dan label pada *Split Bill*, kolom nominal (`Rp`), dan bar input *Tanya AI*.
- **Efek Blur Status Bar & Android Edge-to-Edge** — Menyeragamkan progressive blur transparan pada modal (*Detail Rekening*, *Detail Tagihan*, *Detail Kantong*, *Riwayat*, *Tanya AI*, *Split Bill*) dan menambahkan konfigurasi edge-to-edge transparan di Android.
- **Tumpukan Kartu Riwayat & Label Total Kekayaan** — Mengembalikan perilaku scroll bertumpuk pada kartu riwayat di Dashboard agar seragam dengan layar *Riwayat Transaksi*, mengubah label folder sebelah *Safe to Spend* menjadi **Total Kekayaan**, serta memindahkan akses *Split Bill* agar hanya tampil di Dashboard (dihapus dari tab *Rekening*).
- **Form Rekening Baru & Overflow Split Bill** — Tombol `+` pada Dashboard kosong kini langsung membuka form *Tambah Rekening* dengan umpan balik pesan error bila gagal, serta memperbaiki overflow tombol aksi pada form pelunasan *Split Bill*.

---

## v1.1.2 (2026-12-19)

Pembaruan akurasi **Split Bill**, **Daily Pace** yang turun langsung mengikuti pengeluaran hari ini, **Tanya AI** khusus cloud API multi-provider (tanpa LLM lokal), pembelajaran kategori offline untuk input **Voice/OCR** beserta **23 kategori default**, **Efek Blur** status bar transparan, dan penyelarasan penuh lokalisasi ID/EN.

### Fitur Baru
- **Tanya AI Multi-Provider Cloud API** — Model LLM lokal (MediaPipe `.task`/`.bin`, `LocalLlmHelper.kt`) dihapus sepenuhnya agar ukuran aplikasi lebih ringan dan jawaban jauh lebih akurat. Kini mendukung **Google Gemini**, **Grok (xAI)**, **OpenAI**, **OpenRouter**, **Groq**, **DeepSeek**, dan endpoint **Custom HTTPS OpenAI-compatible** dengan ID model fleksibel, penyimpanan API key terenkripsi Keystore, dan migrasi pengaturan lama otomatis.
- **Pembelajaran Kategori Offline (Voice/OCR)** — Input suara dan struk belajar otomatis dari catatan transaksi sebelumnya sehingga kategori buatan sendiri langsung dikenali pada pencatatan berikutnya (100% offline, tanpa cloud AI). Dilengkapi pencocokan batas kata Unicode agar tidak salah cocok (mis. `kursus` tidak cocok ke `rs`, `kostum` ke `kos`, atau `botol` ke `tol`), dan input tak dikenal menampilkan *Pilih kategori* alih-alih diam-diam masuk ke *Makanan & Minuman*.
- **23 Kategori Default Dunia Nyata** — Daftar kategori awal diperluas dari 11 menjadi 23 (16 pengeluaran + 6 pemasukan + 1 transfer) dengan tambahan *Kopi & Kafe*, *Rumah & Kos*, *Cicilan & Utang*, *Travel & Liburan*, *Olahraga & Kebugaran*, *Perawatan & Kecantikan*, *Keluarga & Anak*, *Donasi & Sosial*, *Hewan Peliharaan*, *Usaha & Penjualan*, *Hadiah & Cashback*, dan *Pendapatan Lainnya*. Upgrade pengguna lama bersifat idempoten (`insertOrIgnore`) tanpa menimpa nama yang diubah atau memunculkan kembali kategori yang sudah dihapus.
- **Efek Blur Status Bar Progresif** — Tampilan edge-to-edge dengan status bar transparan dan opsi **Efek Blur** di Pengaturan.

### Perbaikan
- **Akurasi Saldo & Pelacakan Split Bill** — Memisahkan total tagihan dari nominal riil yang keluar dari rekening (`actualWalletDebit`) dengan toggle **Bayar langsung** per teman dan koreksi nominal bayar saat ada pembulatan/selisih. Pelunasan **Impas / Dibayarin** tidak lagi dihitung sebagai arus keluar pada Detail Rekening, riwayat induk menampilkan badge `Split · X/Y lunas`, detail transaksi menampilkan rekening tujuan pelunasan (termasuk di luar jendela 120 hari), dan form pelunasan default ke rekening asal transaksi.
- **Daily Pace Turun Real-Time** — Nominal kartu *Daily Pace* di Dashboard dan modalnya langsung berkurang mengikuti pengeluaran hari ini tanpa double-counting dari saldo awal hari.

### Peningkatan
- **Posisi Ringkasan Masuk/Keluar di Homepage** — Strip ringkasan harian dipindahkan ke bagian bawah tumpukan kartu riwayat transaksi di Dashboard agar tampilan lebih lega.
- **Lokalisasi Penuh ID/EN** — Seluruh teks fitur baru (Voice 1-tap, pemilih ikon kategori, pengaturan & header Tanya AI, Split Bill, Detail Rekening, dan strip homepage) dipindahkan ke `app_id.arb` / `app_en.arb`, termasuk pemformatan tanggal adaptif (`id_ID` / `en_US`) serta nama kategori kustom/ubah-nama yang tetap dipertahankan apa adanya.

---

## v1.1.1 (2026-12-16)

Pembaruan UX harian untuk Tanya AI, input Voice/OCR instan, tata letak ringkasan masuk/keluar yang lebih rapi, dan kartu Piutang Belum Lunas yang ringkas.

### Perbaikan
- **Tanya AI Membaca Arus Kas & Saldo Nyata** — Ringkasan saldo, rincian arus masuk/keluar per rekening, laju belanja harian (`BOROS`/`HEMAT`), top pengeluaran beserta frekuensi, transaksi terbesar, dan daftar tagihan/cicilan aktif kini disisipkan langsung ke konteks pertanyaan (termasuk di blok `user` untuk Local LLM) agar AI tidak lagi menjawab tidak punya akses saldo.
- **Template Cepat Tanya AI Berbasis Angka** — Menekan *Evaluasi bulan ini*, *Cek kebocoran*, atau *Audit tagihan* kini mengirim instruksi analisis terstruktur berbasis data nyata sambil menjaga label gelembung chat tetap ringkas (termasuk saat menekan *Coba Lagi*).
- **Form Input Tanya AI Langsung Bersih** — Teks pertanyaan langsung dikosongkan begitu dikirim; jika terjadi error, pertanyaan tetap tersimpan di gelembung chat dengan tombol *Coba Lagi*.
- **Voice & OCR Kembali Instan (Tier 1)** — Input suara dan pemindaian struk kini selalu diproses langsung oleh parser offline Tier 1 (< 5 ms) tanpa menunggu LLM lokal; model AI/Gemini difokuskan untuk fitur **Tanya AI**.

### Peningkatan
- **Pengaturan Ganti Nama ke Tanya AI** — Label menu *AI Smart Voice* di Pengaturan diperbarui menjadi **Tanya AI** / **Ask AI** beserta keterangan yang sesuai fungsi aslinya.
- **Ringkasan `+` / `-` Lebih Bersih & Menyatu** — Menghapus ikon titik di samping nominal masuk/keluar, menggabungkan strip langsung ke header Riwayat (menggantikan baris *Total Pengeluaran* & menghapus duplikat di atas deck), memasukkannya ke dalam kartu grafik **Detail Rekening**, serta merapatkan jaraknya di Dashboard.
- **Card Expand Piutang Belum Lunas** — Daftar piutang split bill di Dashboard dan Rekening kini dibungkus kartu ringkas yang menampilkan jumlah orang & total nominal, dan bisa di-tap untuk membuka atau menutup detail baris.

---

## v1.1.0 (2026-12-15)

Pembaruan ini mengunci tampilan kartu Tagihan & Langganan agar tidak berubah-ubah, merapikan unduhan pembaruan APK tanpa file duplikat di folder Download, serta menyempurnakan stabilitas AI lokal, pengaturan live, backup SAF, dan navigasi Laporan Keuangan.

### Perbaikan
- **Tampilan Kartu Tagihan & Langganan Tetap (Schema v11)** — Warna, pola, dan badge setiap kartu kini tersimpan permanen saat dibuat (`card_theme_index`) dengan migrasi otomatis untuk data lama dan backup. Membuat tagihan/cicilan baru, mengedit tanggal/nominal/nama, membayar, memfilter, atau menghapus kartu lain tidak lagi menggeser tampilan kartu yang sudah ada.
- **Pembaruan Aplikasi Tanpa File Duplikat di Download** — APK pembaruan kini diunduh ke folder privat aplikasi, memakai ulang unduhan versi yang sama yang sudah selesai, membersihkan APK lama/sudah terpasang secara otomatis di Android 10+, dan menghilangkan notifikasi unduhan yang tertinggal setelah selesai.
- **AI Lokal Lebih Stabil (CPU Fallback)** — Menambahkan fallback otomatis ke backend CPU saat GPU/OpenCL gagal, reset konteks bersih setelah streaming dibatalkan, batas token ditingkatkan ke 1280 (Tanya AI 1024), dan detail error ditampilkan lebih jelas di layar chat.
- **Backup & Ekspor Android via SAF** — Penyimpanan file backup kini memakai *Storage Access Framework* bawaan Android sehingga tidak memerlukan izin penyimpanan manual, dengan pesan error yang lebih jelas bila proses gagal.

### Peningkatan
- **Pengaturan AI & Suara Simpan Otomatis** — Menghapus tombol Simpan terpisah; perubahan toggle, model, dan API key (dengan debounce) langsung tersimpan otomatis, dan status AI otomatis nonaktif jika konfigurasi belum lengkap.
- **Navigasi Laporan Keuangan Inline** — Membuka **Tanya AI** dan **Riwayat** dari **Laporan Keuangan** kini bergeser langsung di dalam satu layar tanpa menumpuk modal baru.

---

## v1.0.9 (2026-12-15)

Pembaruan fokus pada pengalaman harian yang lebih mulus: Tanya AI model chat, Split Bill & barter yang matang, ringkasan masuk/keluar langsung terlihat, serta perbaikan akurasi AI lokal, suara, dan OCR.

### Fitur Baru
- **Tanya AI Bergaya Chat** — Tampilan Konsultasi AI sekarang mendukung riwayat percakapan multi-turn dalam sheet yang bisa ditarik ke layar penuh, format teks rapi (tebal & poin), tombol Kirim langsung dari keyboard, tombol **Stop** saat streaming, **Salin** jawaban, **Coba lagi** saat gagal, **Obrolan baru**, serta auto-scroll otomatis.
- **Edit Transaksi ke Split Bill** — Transaksi pengeluaran biasa (termasuk hasil *notification parser*) kini bisa langsung diubah menjadi Split Bill dari layar Edit Transaksi. Porsi yang sudah ditandai **Lunas** tetap dipertahankan tanpa menggeser saldo rekening.
- **Pelunasan Impas / Dibayarin (Barter)** — Mode baru di samping *Uang Balik* untuk kasus teman mengganti talangan dengan membayarin makan. Saldo rekening tidak berubah, piutang lunas, dan pengeluaran tetap tercatat akurat tanpa menambah pemasukan.
- **Ringkasan Masuk / Keluar Langsung Terlihat** — Baris ringkas `+pemasukan` dan `-pengeluaran` kini tampil langsung di **Aktivitas Keuangan** (mengikuti tanggal atau filter), **Riwayat Hari Ini** di Dashboard, serta akumulasi **30 hari terakhir** tepat di atas grafik **Detail Rekening** tanpa perlu menekan grafik.

### Perbaikan
- **UX Split Bill Lebih Nyaman** — Area sentuh tombol hapus (`X`) diperbesar ke 40x40 dan tombol salin/lunas ke 38x38; ditambahkan tombol 1-tap `Sisa`, quick-add chip teman terakhir, indikator pembagi `(÷N)`, retensi fokus keyboard setelah menambah teman, serta perbaikan nominal kustom agar tidak bergeser saat baris dihapus.
- **AI Lokal (Qwen 2.5) untuk Suara & Tanya AI** — Prompt memakai format chat Qwen dengan alias rekening/kategori pendek (`w0`/`c0`) dan batas token dinaikkan ke 1024 agar respons tidak terpotong; ditambahkan dukungan manifest `libOpenCL` opsional, indikator loading dan pesan error inline, serta kode error yang lebih jelas saat inferensi gagal.
- **Animasi Halaman AI Smart Voice** — Menghilangkan glitch animasi ganda saat membuka pengaturan AI lokal.
- **Pengenalan Bank Indonesia via Suara** — Memperluas kamus alias Tier-1 ke seluruh 25 preset dan bank/e-wallet/paylater populer di Indonesia (termasuk **Bank Jago** beserta variasi salah dengar seperti `"bang jago"`, `"djago"`, `"kantong jago"`).
- **Pembacaan Nominal OCR Lebih Akurat** — Memprioritaskan baris `Total` lalu `Nominal`, mengabaikan angka `Saldo` / `Biaya Admin` / nomor referensi, serta menyatukan digit terpisah spasi tunggal pada struk thermal (misalnya `12 500` menjadi `12500`).

---

## v1.0.8 (2026-12-15)

Pembaruan besar untuk membuat pencatatan harian jauh lebih cepat, laporan lebih akurat, dan keamanan data di perangkat makin kokoh.

### Fitur Baru
- **Input Suara 1-Tap & Rekening Default** — Selesai bicara tidak lagi langsung membuka form penuh. Muncul ringkasan ringkas di layar yang sama (ketuk nominal untuk ubah cepat, ketuk kategori atau rekening untuk koreksi langsung, lalu 1 ketuk **Simpan**). Rekening default bisa diatur per profil (misalnya *Kas Tunai*) dan selalu ditampilkan jelas dengan label `default`.
- **Transfer via Suara Lebih Cerdas & Aman** — Mendukung kata `"tf"` dan kalimat parsial (contoh: `"tf ke seabank 100rb"`). Transfer tidak pernah memakai rekening default maupun menebak rekening lain secara diam-diam — tombol **Simpan** baru aktif setelah rekening asal dan tujuan lengkap.
- **Alias Suara Bank Indonesia Lebih Luas** — Lebih tahan terhadap salah dengar mikrofon Android (seperti `"be ce a"`, `"b c a"`, `"si bank"`, `"sibeng"`, `"go pe"`, `"so pi pey"`, `"li fin"`, dan `"be es i"`), serta membedakan belanja yang dibayar via transfer (`"beli kopi bayar tf bca 20rb"`) dari transfer antar rekening.
- **Split Bill & Piutang Talangan** — Catat patungan (*Bagi Rata* atau *Kustom*), pantau piutang yang belum lunas, kirim pengingat lewat WhatsApp, dan catat pelunasan tanpa menggelembungkan pengeluaran atau pemasukan asli.
- **Tanya AI (Asisten Keuangan)** — Dapatkan analisis dan saran finansial ringkas berbasis angka nyata dari datamu sendiri, tersedia lewat API Gemini atau model AI lokal di perangkat (Indonesia & Inggris).
- **Diagnosa Pendengar Notifikasi** — Halaman baru di Pengaturan untuk melihat status izin, koneksi listener, optimasi baterai, jumlah antrean notifikasi tertunda, serta tombol *rebind* cepat.
- **Pengaturan Lebih Bersih & Terstruktur** — Sub-halaman terpisah untuk keamanan & enkripsi, tema, bahasa, sembunyikan saldo, refresh rate, serta daftar bank & e-wallet yang didukung.

### Perbaikan
- **Notifikasi & Deduplikasi Lebih Akurat** — Mencegah pencatatan ganda saat tagihan sudah masuk lewat notifikasi bank, merapikan pencocokan 25+ bank/e-wallet (termasuk notifikasi email bank), dan menjaga draf di Inbox tidak hilang jika penyimpanan gagal.
- **Akurasi Laporan, Safe-to-Spend & Kantong** — Perhitungan sisa aman, arus kas, kalender hemat, dan skor kesehatan finansial kini mengecualikan transfer internal, mutasi kantong, reimbursement, dan data terhapus dengan rapi; penghapusan kantong serta pengembalian saldo berjalan konsisten dan aman.
- **Streak Hemat Tetap Utuh di Atas 120 Hari** — Perhitungan *streak* tetap menelusuri riwayat lebih lama secara bertahap tanpa membebani memori.
- **Input Nominal Rupiah Lebih Nyaman** — Posisi kursor tetap terjaga saat mengedit angka di tengah, menolak digit berlebih, dan aman dari nilai tidak valid.
- **Backup, Impor & Pembaruan Aplikasi** — Ekspor cadangan kini menyertakan data piutang/split bill secara utuh, impor memvalidasi file dengan ketat sebelum memulihkan data, dan unduhan pembaruan APK memverifikasi integritas file lebih baik.
- **Stabilitas Startup & Tampilan Gambar** — Layanan notifikasi lokal kini siap sebelum auto-deduct langganan berjalan, dan gambar profil atau celengan yang hilang tidak lagi menyebabkan error maupun lag saat menggulir.

### Peningkatan Performa & Keamanan
- **Database Lebih Cepat & Hemat Memori (Schema v10)** — Menambahkan 6 indeks komposit SQLite dan jendela memori 120 hari dengan pemuatan riwayat lama otomatis saat dibutuhkan, sehingga aplikasi tetap gesit walau transaksi sudah ribuan.
- **Perlindungan Data & Privasi Lebih Ketat** — Enkripsi database & cadangan diperkuat (format backup `v2`), unduhan model AI lokal terverifikasi SHA-256 dan aman dari tautan berbahaya, penyimpanan preferensi memakai penulisan atomik, serta startup membuka database lebih ringan tanpa memblokir tampilan.
