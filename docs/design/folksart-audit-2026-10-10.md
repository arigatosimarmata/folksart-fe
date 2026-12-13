# Audit kesesuaian desain Folksart — 10 Oktober 2026

Website lokal **belum sepenuhnya sesuai** dengan desain. Fondasi warna, Inter, hierarki halaman, dan banyak komponen sudah tersedia, tetapi implementasi merupakan penyederhanaan referensi. Ada kerusakan layout desktop dan mobile yang perlu ditangani sebelum penyempurnaan visual.

## Metode dan cakupan

- Membaca `folksart-web-dsn/humane_governance/DESIGN.md`, seluruh 10 `code.html` dan `screen.png`, serta source Flutter terkait.
- Membuat build terbaru dengan `flutter build web`: berhasil. Build mencatat peringatan kompatibilitas wasm; yang diperiksa adalah build JavaScript web.
- Menangkap seluruh 10 route pada ukuran piksel masing-masing PNG referensi, serta seluruh 10 route pada mobile 390 × 844, device scale 1.
- Meninjau screenshot aktual dan kode event handler. Console capture tidak melaporkan JavaScript error; ini tidak membuktikan layout bebas masalah karena build release tidak menampilkan indikator overflow debug.
- Tidak menguji website produksi, backend, WCAG secara menyeluruh, atau seluruh interaksi. Ukuran ekspor PNG tidak selalu sama dengan viewport saat desain dibuat; karena itu tidak memberikan persentase/pixel-match yang dapat menyesatkan.

Preview interaktif: http://127.0.0.1:8765/storage/design-audit-2026-10-10/index.html

Website aktual: http://127.0.0.1:8766/

Screenshot referensi, aktual, mobile, dan metadata capture disimpan di `storage/design-audit-2026-10-10/`. Preview memiliki pilihan layar, perbandingan berdampingan, overlay transparansi, mobile, dan tautan ke route aktual. Server lokal perlu tetap berjalan untuk kedua URL tersebut; HTML dan screenshot juga bisa dibuka langsung dari folder.

## Penilaian per layar

| Layar / route | Yang sesuai | Perbedaan terpenting | Penilaian |
|---|---|---|---|
| Landing `/` | Hero text, CTA utama, SSO/KYC cards, navigasi | Hero image dan Multi-device Control tidak ada; gradient abu-abu gelap; bento grid bertumpuk pada 882 px sementara referensi tetap dua kolom; footer lebih sederhana | Perlu banyak penyesuaian |
| Login `/login` | Warning, identifier/password, visibility toggle, SSO, footer | Kartu dan teks lebih kecil/padat; Google memakai ikon G sederhana; background lebih netral | Struktur mendekati |
| Register `/register` | Tiga step, tiga field, aksen atas biru | Kartu lebih kecil/padat; warna brand berbeda; step hanya tampilan, tombol lanjut kosong | Visual mendekati, alur belum selesai |
| Forgot password `/forgot-password` | Input dan state sukses tersedia; mobile berganti state | Awal desktop menampilkan placeholder developer di panel kanan; footer keamanan dan panah antarstate tidak ada | Sebagian sesuai |
| Email `/verify-email` | Brand, kartu, enam input, verify/resend | Gradient gelap; tanpa separator 3–3; kartu lebih padat; OTP dan resend melebihi area isi pada mobile | Perlu penyesuaian |
| Identities `/identities` | Toolbar, tabel, role/status, pagination | Tiga baris bukan empat; Banned hilang; avatar diganti ikon; semua Last Active sama; header Actions kosong; tabel sempit di tengah kartu yang terlalu tinggi; sidebar mobile permanen | Perbedaan signifikan |
| Roles `/roles` | Tiga tier, counts, lima permission awal | System Configuration beserta dua permission hilang; badge Configurable Merchant dan System Default Retail tidak ada; dekorasi kartu hilang; tombol sekunder pill | Sebagian sesuai |
| Notifications `/notifications` | Dua priority alerts dan Today | Yesterday beserta dua event hilang; connector timeline tidak ada; aksi spesifik menjadi Take Action/Dismiss; filter hanya teks | Sebagian sesuai |
| Profile `/profile` | Breadcrumb, informasi pribadi, security, lifecycle tersedia di source | Nama/jabatan vertikal per huruf pada desktop; badge dan Edit Profile tidak tampil benar; konten terdorong ke bawah; foto diganti ikon | Layout desktop rusak |
| KYC `/kyc` | Status, rejected banner, upload card, guidance | Continue to Selfie tidak terlihat di render desktop; border upload solid; connector timeline tidak ada; dua kolom tetap di mobile | Struktur tersedia, layout/aksi bermasalah |

## Temuan prioritas

### P1 — Layout profil dan tombol utama KYC

Screenshot desktop profil 1600 × 1494 menampilkan nama dan jabatan satu huruf per baris. Di KYC 1600 × 1280, hanya Cancel yang terlihat pada footer card, sedangkan Continue to Selfie tidak terlihat.

Indikasi dari kode: tema global memakai `minimumSize: Size.fromHeight(48)` untuk ElevatedButton. Ukuran ini memiliki lebar infinity. `Edit Profile` dan `Continue to Selfie` ditempatkan di Row tanpa constraint lebar eksplisit. Ini kandidat penyebab kuat constraint/layout rusak; perlu dikonfirmasi saat memperbaiki dengan debug render. Lihat `lib/core/theme/app_theme.dart` bagian elevatedButtonTheme, `user_profile_page.dart` bagian `_ProfileHeader`, dan `kyc_verification_page.dart` bagian `_UploadSection`.

Perbaikan: gunakan ukuran minimum dengan lebar terbatas sesuai konteks; pisahkan header teks dan aksi secara responsif; pastikan nama, badge, dan seluruh CTA dapat terlihat sebelum melakukan pemolesan.

### P1 — Dashboard mobile tidak dapat dipakai dengan baik

Shell mempertahankan sidebar selebar 256 px pada viewport 390 px, menyisakan hanya 134 px sebelum padding konten. Pada screenshot identities, judul, toolbar, tabel, dan pagination terpotong. Roles, notifications, dan profile mengalami masalah serupa. KYC berada di luar shell, tetapi tetap memaksakan dua kolom dan nested Row.

Perbaikan: drawer/navigation mobile, header bertumpuk, kartu satu kolom, dan tabel yang dapat digulir tanpa memotong toolbar. Referensi khusus mobile tidak tersedia, sehingga targetnya keterbacaan dan adaptasi fluid grid dari DESIGN.md.

### P2 — Gradient tidak lagi comfortable light mode

Landing dan email validation terlihat abu-abu gelap, jauh dari mesh/latar terang referensi. Keduanya memakai `RadialGradient` dari warna terang ke `Colors.transparent` pada decoration yang juga menetapkan warna background. Perlu meninjau compositing gradient dan mengganti ujung gradient dengan background opaque atau menaruh gradient sebagai layer terpisah di atas background. Hasil screenshot menjadi dasar temuan; akar compositing masih perlu validasi saat implementasi.

### P2 — Kelengkapan konten desain

Lengkapi hero image dan Multi-device Control pada landing; baris Banned dan timestamp berbeda di identities; System Configuration (Configure Global Security Policies, Manage Platform Billing) di roles; Yesterday (KYC Approved: Nexus Corp, Identity Sync Completed) di notifications. Pertahankan aksi spesifik seperti Review IP Logs dan Manual Review agar tujuan tombol jelas.

### P2 — Alur dan kontrol masih mockup

Source menunjukkan Sign In langsung `context.go('/dashboard')` tanpa pemeriksaan kredensial. Continue to Security, Verify Identity, Resend Code, SSO, provisioning, filter/export, edit role, dan banyak aksi lain memakai callback kosong. Search identities dan search permissions belum memiliki callback/filter data; tab filter notifications hanya Container/Text. Upload KYC adalah Container tanpa pemilih file. Dengan demikian UI belum dapat dinilai sebagai alur produk yang selesai.

Forgot password memang mengubah state lokal setelah Send Recovery Link, tetapi tidak mengirim token. State sukses tidak harus tampil sebelum submit: PNG referensi kemungkinan memperlihatkan dua state sekaligus untuk dokumentasi. Yang perlu dihilangkan adalah placeholder developer, bukan memaksa pesan sukses muncul lebih awal.

### P3 — Konsistensi detail visual

Inter dan mayoritas token utama tersedia. Namun `AppTheme.cardTheme` memasang border dan elevation 0, sementara DESIGN.md mengarahkan kartu tanpa border dan shadow ambient; beberapa HTML referensi sendiri masih memiliki border tipis. OutlinedButton belum punya tema global untuk radius 8 px sehingga sejumlah tombol menjadi pill. Spacing huruf pada label diterapkan sebagai angka 0.02/0.05 logical px, padahal sumber menggunakan em; nilainya tidak setara. Banyak judul/card memiliki ukuran lokal sehingga scale dan kepadatan perlu diselaraskan dengan acuan yang dipilih.

Tabel identities memakai DataTable dengan baris default yang jauh lebih rapat dari screenshot, lebar minimum 1000 tanpa memenuhi lebar parent, dan Expanded untuk card sehingga ruang kosong menjadi besar. Sidebar kehilangan Upgrade Plan dan menambah Notifications/Profile/KYC; ini perubahan informasi navigasi yang perlu diputuskan secara eksplisit, bukan disamakan otomatis.

## Ketidakkonsistenan referensi desain

1. DESIGN.md menetapkan Inter, tetapi PNG landing dan identities terlihat serif. code.html keduanya tetap mendeklarasikan Inter. Gunakan DESIGN.md + code.html untuk tipografi, PNG untuk komposisi; hindari menyalin serif sebagai target tanpa keputusan desain.
2. Token front matter background `#F9F9FF` dan on-surface `#141B2B` berbeda dari uraian `#F9FAFB` dan `#111827`. Implementasi menggabungkan background uraian dengan on-surface token. Tetapkan satu sumber token.
3. DESIGN.md melarang border kartu biasa, sedangkan sejumlah code.html memakai border tipis. Radius kartu standar 16 px pada uraian juga tidak sama dengan sejumlah `rounded-xl` 24 px di referensi HTML.
4. Logo sidebar bervariasi antara shield, FA, dan gambar lain. Notification PNG menandai Audit Logs aktif, sementara implementasi mempunyai menu Notifications aktif yang lebih sesuai dengan halamannya. Ini bukan bug implementasi yang harus ditiru.
5. Jangan menyalin footer tahun 2024 dari PNG sebagai persyaratan; penggunaan 2026 pada aplikasi sesuai tanggal audit.

## Urutan pengerjaan yang disarankan

1. Perbaiki constraint profil/KYC dan responsivitas shell.
2. Perbaiki gradient terang.
3. Lengkapi section, baris, kategori permission, dan timeline yang hilang.
4. Selaraskan spacing, ukuran kartu/tabel, radius, token warna, dan aset setelah acuan desain disepakati.
5. Implementasikan alur register/OTP dan tindakan utama; verifikasi kondisi loading/error/success bersama integrasi data.

Audit ini tidak mengubah source aplikasi. Deliverable: dokumen analisis ini. Working records dan screenshot preview berada di storage yang sudah ditambahkan ke .gitignore. Workspace tidak memiliki metadata Git, sehingga status tracking tidak dapat diperiksa; tidak ada staging/commit.
