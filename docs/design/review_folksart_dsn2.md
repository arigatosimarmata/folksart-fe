# Review DSN2 terhadap Baseline Folksart

Tanggal: **16 Oktober 2026**. Acuan: [base_line_project.md](../base_line_project.md).

## Kesimpulan

**Baseline perlu diperluas jika DSN2 akan diimplementasikan, tetapi fondasinya tidak perlu diganti seluruhnya.** Pertahankan Flutter/Material 3, Inter, token warna aktif, transisi route 600 ms dengan blur, sidebar collapse 256/80 px, dan prinsip konten mengikuti ruang sidebar. Tambahkan standar untuk overlay, feedback, tabel administratif yang lebih kompleks, form bertahap, serta halaman detail/audit.

DSN2 belum konsisten sebagai design system tunggal. Mengikuti setiap ekspor secara literal akan menghasilkan tiga font, beberapa skema warna, layout register yang berubah antarstep, dan sidebar yang kehilangan perilaku collapse yang sudah disepakati.

Dokumen ini merekam **review sebelum implementasi**. Tindak lanjut pada 16 Oktober 2026: UI DSN2 telah dinormalisasi dan diterapkan; lihat [baseline terbaru](../base_line_project.md) untuk fitur UI aktif, perilaku demo lokal, dan integrasi yang masih tertunda. Usulan pada review ini tidak otomatis berarti integrasi backend telah selesai.

## 1. Cakupan dan kualitas bahan

Ditinjau: **18 `code.html`**, ringkasan desain DSN2, seluruh **12 PNG valid**, dan baseline proyek. HTML dibaca untuk token, layout, breakpoint, transisi, serta script interaksi. Tidak menjalankan ulang aplikasi atau menguji perilaku HTML di browser; screenshot statis tidak membuktikan kelancaran animasi.

Enam file bernama `screen.png` bukan gambar: isinya hanya `<FIFE Image failed to fetch>`.

| Folder | Dasar review |
|---|---|
| `edit_user` | HTML; PNG gagal diekspor. |
| `edit_user_sarah_jenkins_external_persona` | HTML; PNG gagal diekspor. |
| `provision_new_identity` | HTML; PNG gagal diekspor. |
| `role_management` | HTML; PNG gagal diekspor. |
| `user_details_view` | HTML; PNG gagal diekspor. |
| `user_management_dashboard_tuned` | HTML; PNG gagal diekspor. Varian dropdown menyediakan screenshot konteks dashboard. |

Lengkapi ulang keenam aset sebelum menjadikannya target perbandingan visual final. Ringkasan DSN2 masih menyebut ekosistem 10 layar; jumlah ekspor sebenarnya 18 layar/state, bukan 18 route yang wajib dibuat terpisah.

## 2. Matriks dampak terhadap baseline

| Area | Baseline aktif | Temuan DSN2 | Keputusan yang disarankan |
|---|---|---|---|
| Framework | Flutter/Dart, Material 3 | HTML/Tailwind dengan script lokal | **Tetap.** HTML menjadi handoff ke widget; tidak perlu migrasi framework atau menambah Tailwind ke runtime. |
| Font | Inter | Inter; Plus Jakarta Sans pada dashboard/provisioning; Public Sans pada register step 2–3 | **Tetap Inter.** Perubahan font global hanya layak sebagai keputusan brand terpisah, bukan efek samping implementasi layar. |
| Warna dasar | Background `#F9FAFB`, text `#141B2B`, action `#2563EB` | Sebagian memakai token Humane Governance; dashboard memakai `#F8FAFC`/slate; register memakai gray | **Normalisasi ke token aktif.** Tambahkan success/warning/info/disabled yang terpusat. |
| Tipografi/kepadatan | Body 16/18; label 12/14 | Banyak metadata 10–13 px, kontrol kecil, tampilan administratif lebih padat | **Tambahkan varian compact**, jangan mengecilkan seluruh body/global theme. |
| Radius/border/shadow | Kontrol 8; kartu 16; border tonal | Radius 8/12/16 dan shadow beragam | **Perjelas per jenis komponen:** kontrol, badge, card, popover, drawer. Jangan memetakan nama utility tanpa membaca config. |
| Motion route | Fade + blur 600 ms, delay masuk ±90 ms | Tidak ada spesifikasi router yang menggantikan baseline; kebanyakan efek hover/overlay lokal | **Tetap.** Jangan menggunakan durasi route untuk dropdown, toast, atau setiap perpindahan field. |
| Sidebar | 256/80 px, resize 240 ms, toggle tengah tepi | Banyak sidebar `w-64` statis; sebagian disembunyikan pada mobile | **Tetap collapse/expand.** Tambahkan pola navigasi mobile; menu yang hilang pada HTML tidak otomatis dihapus dari aplikasi. |
| Container halaman | Layout mengikuti area utama, beberapa max-width lokal | Dashboard/provisioning 1440; detail/edit `max-w-7xl`; audit 1600 | **Tambahkan varian lebar halaman.** Tetap hitung dari ruang konten setelah sidebar, dengan batas lebar yang eksplisit per template. |
| Tabel identities | 5 kolom; flex Identity/Role; status/time/actions fixed | Checkbox seleksi, 6 kolom data termasuk Active Devices, KPI, filter, batch action, rows-per-page | **Perlu versi tabel lanjutan.** Rasio/width lama tidak dapat disalin utuh setelah kolom bertambah. |
| Form | Register step 1 dan beberapa form statis | Wizard register, provisioning, edit persona, preview identity, draft | **Tambahkan template form/state bersama** dan definisi urutan step yang konsisten. |
| Detail/audit | Profil generik; audit masih menu placeholder | Detail identity, sesi perangkat, payload inspector, event timeline | **Tambahkan template dan routing kontekstual**, tidak perlu menjadikannya bagian tema warna global. |

## 3. Motion: apa yang berubah dan apa yang tetap

Pertahankan route transition yang sudah dipilih pengguna: **600 ms**, `easeInOutCubic`, interval masuk 0.15–1, blur sigma 8, overlay alpha 0.1 → 1, tanpa fade/blur saat reduced motion aktif. Sidebar tetap **240 ms** dan tidak ikut bergerak saat route konten berganti.

DSN2 menambahkan jenis interaksi yang belum tercakup baseline motion:

| Interaksi | Bukti desain | Usulan tambahan baseline; belum aktif |
|---|---|---|
| Draft drawer | [HTML drawer](folksart-dsn2/provision_new_identity_saved_drafts_drawer/code.html): panel kanan max 510 px, overlay slate 45%, blur CSS 2 px, `duration-300` | Slide drawer sekitar **300 ms**, scrim fade, content tetap diam. Reduced motion tanpa slide. Lebar dibatasi viewport; jangan memakai blur route 8 sebagai default drawer. |
| Dropdown batch | [HTML dropdown](folksart-dsn2/user_management_dashboard_batch_actions_dropdown_open/code.html): menu dekat tombol Batch Actions | Popover anchored dengan fade singkat **150–200 ms** sebagai usulan. Tidak perlu blur seluruh halaman; dukung outside click, Escape, dan keyboard. |
| Toast simpan | [HTML edit](folksart-dsn2/edit_user/code.html): `transition-all duration-300`, muncul setelah timer simulasi 800 ms, hilang 3500 ms kemudian | Entrance/exit **300 ms** dapat diadopsi. Tampilkan sukses setelah operasi benar-benar berhasil; timer 800 ms bukan kontrak API. |
| Hapus sesi dari daftar | [HTML detail](folksart-dsn2/user_details_view/code.html): opacity turun dan translateY -6 px, **250 ms** | Tambahkan pola list exit sekitar **250 ms**, setelah revoke berhasil atau dengan mekanisme optimistic update/rollback yang jelas. |
| Hover/focus | `duration-150`, `duration-200`, `transition-colors`, `transition-shadow` | Kelompokkan microinteraction **150–200 ms**; nilai ini usulan normalisasi, bukan nilai yang eksplisit di seluruh ekspor. |
| Loading/progress | `animate-spin`, `animate-pulse`, `animate-ping`, progress fill 500 ms | Animasi loading hanya selama operasi aktif; hindari pulse permanen untuk seluruh badge Active. Hormati reduced motion. |

**Keterbatasan ekspor motion:** drawer memakai `animate-in slide-in-from-right`, tetapi HTML hanya memuat Tailwind CDN dengan plugin forms/container-queries; tidak terlihat definisi/plugin animasi untuk kelas tersebut. Script drawer mengganti kelas `hidden`, sehingga animasi buka/tutup halus belum terbukti dari kode ekspor. Perlakukan 300 ms slide sebagai intent desain yang harus diimplementasikan eksplisit di Flutter.

Blur pada navbar, scrim drawer, dan transisi route memiliki tujuan berbeda. Jangan menggabungkan semua blur sebagai satu token global, karena kekuatan blur dan area yang terkena berbeda.

## 4. Review layar dan template

| Layar/state DSN2 | Review dan dampak |
|---|---|
| `landing_page` | Masih sejalan dengan Humane Governance: hero, SSO/KYC, Multi-device Control. Kelengkapan section adalah pekerjaan halaman, bukan perubahan baseline. PNG masih serif meskipun config menyebut Inter; link font Inter tidak terlihat pada head HTML ini. |
| `login_page` | Struktur cocok dengan baseline auth card 440 px. Tetap tema Inter. Warning device-limit perlu mengikuti state aktual, bukan selalu muncul. |
| `forgot_password` | Dua panel merepresentasikan input/success; pertahankan urutan state yang masuk akal. Tidak mengharuskan dua state aktif bersamaan pada produk. |
| `email_validation` | OTP 6 digit dengan kelompok 3–3, field responsif dan mesh terang. Tambahkan pola OTP reusable; verifikasi ukuran pada mobile, bukan menyalin lebar field desktop. PNG tersedia tetapi bagian bawah layar terpotong. |
| `kyc_verification` | Timeline/status + upload dan guidance lebih lengkap. HTML sudah menyediakan stack menjadi kolom pada lebar kecil. Kebutuhan connector, dashed upload, dan error state merupakan template KYC. |
| `register_user` | Step 1: **Basic Info → Security → Profile**, centered card. Cocok sebagai awal wizard, tetapi perlu diselaraskan dengan dua ekspor step berikutnya. |
| `register_user_security_step_2` | Menggunakan Public Sans, layout split card, label **Profile → Security → Verify**. Urutan ini bertentangan dengan step 1/3. Password strength/MFA menambah form state; aturan password harus berasal dari kebijakan autentikasi yang disepakati. |
| `register_user_profile_step_3` | Public Sans, full-page split layout, label **Account → Security → Profile**, upload avatar/job/department. Alur sama sebaiknya memakai satu font, satu auth shell, dan satu penamaan step. |
| `user_management_dashboard_tuned` | Lebih kaya: breadcrumb, empat KPI, filter, Active Devices, empat status/row, rows-per-page. Jadikan template directory lanjutan. Dashboard dan Identities saat ini widget yang sama; DSN2 belum menyediakan layar statistik dashboard terpisah sebagai route yang jelas. |
| `user_management_dashboard_batch_actions_dropdown_open` | Merupakan state directory dengan dua item terpilih, bukan halaman baru. Perlu selection model, indikator jumlah, batch result, dan perbedaan aksi yang berdampak pada sesi/status/role. |
| `provision_new_identity` | Menambah klasifikasi, tenant/app/role, aturan sesi, dan live identity preview. HTML menampilkan beberapa bagian step dalam satu halaman; jangan menganggap otomatis wizard satu panel per langkah. Script preview nama/email/kuota hanya binding lokal. |
| `provision_new_identity_saved_drafts_drawer` | Perlu komponen drawer bersama dan lifecycle draft. Status autosave, penyimpanan, expiry, resume, export, dan discard belum dibuktikan oleh script open/close. |
| `user_details_view` | Konteks identity lengkap: informasi personal, KYC, role/scope, perangkat/sesi, audit. Gunakan halaman detail ber-ID; berbeda fungsi dari menu profil pengguna yang sedang login. |
| `edit_user` | Form section + right-side context + feedback toast. Perlu validasi, unsaved changes, error/success, dan state penyimpanan. Simulasi timer bukan integrasi database/session store. |
| `edit_user_sarah_jenkins_external_persona` | Varian edit untuk EXTERNAL, dengan tenant/app/sub-role yang berbeda. Lebih baik satu template dan aturan field berbasis persona daripada dua halaman hardcoded untuk Sarah. |
| `user_audit_trail_sarah_jenkins` | Template data padat: KPI, filter waktu/kategori, timeline, payload inspector, informasi geo/device. Inspector perlu mode stacked/tab pada viewport kecil; bukan alasan memperlebar semua halaman menjadi 1600 px. |
| `role_management` | Masih tier cards + permission matrix. Lengkapi System Configuration; matrix tetap scrollable. Sticky/glass header dan scrollbar adalah detail template, bukan pengganti transisi route. |
| `notification_center` | Tetap priority alerts dan timeline. Pertahankan Today/Yesterday dan aksi kontekstual; screenshot menandai Audit Logs meskipun halaman notification, sehingga active navigation harus berdasarkan route aplikasi. |

## 5. Masalah yang perlu diselesaikan sebelum implementasi menyeluruh

### A. Konsistensi desain

1. **Tiga font:** summary DSN2 menyatakan Inter, tetapi ekspor dashboard/provisioning memakai Plus Jakarta Sans dan register 2–3 memakai Public Sans. Rekomendasi: tetap Inter di semua kelompok.
2. **Register tidak satu rangkaian visual:** centered card → split card → full split screen, beserta tiga versi label step. Usulan label: **Account/Basic Info → Security → Profile**, lalu email verification sebagai state terpisah sesuai route yang sudah ada; ini usulan, bukan keputusan produk yang telah aktif.
3. **Batas lebar bercampur:** perlukan `standard`, `wide`, dan `form` page container dengan aturan desktop/mobile yang terdokumentasi. Batas max-width hanya berlaku jika ada ruang; collapse tetap memberi manfaat sampai batas tersebut tercapai.
4. **Status belum seragam:** Active biru pada baseline lokal vs hijau pada DSN2, ditambah Suspended, Banned, Deactivated, Pending, Elevated, Revoked. Pisahkan status identity, status sesi, dan severity audit; samakan warna lewat token semantik.
5. **Kontrol terlalu kecil jika disalin literal:** metadata 9–11 px serta action button 32 px perlu ditinjau untuk keterbacaan/hit target. Ikon visual kecil boleh memakai area klik lebih besar. Pertahankan pengecualian toggle 28 px sebagai keputusan UI yang sudah dicatat, bukan standar semua kontrol.

### B. Struktur fitur dan isi

- Bentuk shell/breadcrumb/header yang reusable. Ekspor menyalin sidebar dan footer subscription ke banyak layar; implementasi Flutter cukup memakai shell bersama dan mempertahankan collapse.
- Tabel baru memiliki checkbox + kolom perangkat; tambahkan konfigurasi kolom/seleksi/pagination/filter. Jangan menambahkan kolom ke skema lama tanpa menghitung ulang minimum width dan flex.
- Definisikan state loading/empty/error/selection/disabled/partial success untuk directory, batch operations, draft, dan form. Screenshot dominan success/populated belum mencakup semuanya.
- Isi mock menyebut JWT claims, opaque tokens, Redis, PostgreSQL, schema isolation, HSM, WORM, dan compliance. Sebagian berbeda pendekatan atau belum terverifikasi. Desain UI bukan sumber kontrak backend; sinkronkan dengan spesifikasi backend sebelum dijadikan perilaku aplikasi.
- Simplifikasi copy operasional seperti “Redis Flush” menjadi hasil aksi yang dipahami pengguna, misalnya “Terminate Active Sessions”. Detail teknis bisa berada di inspector untuk admin yang memang membutuhkannya.

## 6. Perubahan yang disarankan pada base_line_project.md

Jika DSN2 diterima sebagai target berikutnya, tambahkan bagian berikut dengan status **target implementasi**, lalu pindahkan menjadi **aktif** hanya setelah source dan verifikasi selesai:

| Bagian baseline | Tambahan yang diperlukan |
|---|---|
| Token visual | Success/warning/info/disabled; varian compact untuk metadata administratif; radius/elevation per komponen. |
| Motion | Drawer 300 ms, feedback toast 300 ms, list exit 250 ms, microinteraction 150–200 ms; reduced motion untuk semuanya. Route 600 ms dan sidebar 240 ms tetap. |
| Overlay | Anchored dropdown vs modal drawer; scrim/blur terpisah; Escape/outside click, focus trap/restore untuk drawer dan focus navigation untuk menu. |
| Layout | Page container standard/wide/form, responsive header/filter bar, template master–detail; shell tetap mengikuti 256/80 sidebar. |
| Tabel | Checkbox/batch selection, Active Devices, kolom baru, filter, rows-per-page, loading/empty/error dan batch partial result. |
| Form | Shared stepper/auth shell, FormSection, persona/tenant dependent fields, draft state, inline validation, unsaved changes, save feedback. |
| Routing | Rencana route kontekstual detail/edit/audit/provisioning; dropdown/drawer tetap state UI. Jangan mengganti profile current-user dengan detail identity tertentu. |
| Sumber desain | Nyatakan DSN2 sebagai ekstensi yang dinormalisasi ke token aktif; daftar pengecualian font/spacing/warna yang ditolak atau disepakati. |
| Verifikasi | Resize sidebar pada tabel yang lebih kompleks, keyboard/focus overlay, alur register, persona form, state draft, feedback sukses/gagal, dan reduced motion. |

Contoh **rencana**, belum route aktif: `/identities/new`, `/identities/:id`, `/identities/:id/edit`, `/identities/:id/audit`. Gunakan `DashboardTransitionPage` untuk route konten baru di shell; drawer dan dropdown mempunyai controller/transisi lokal.

## 7. Urutan penerapan

1. Perbaiki enam screenshot ekspor dan sepakati satu font serta step register.
2. Tambahkan spesifikasi target untuk semantic tokens, compact components, page containers, dan motion overlay.
3. Implementasikan directory lanjutan sambil mempertahankan collapse dan proporsi tabel.
4. Implementasikan detail/edit/provisioning, kemudian draft drawer dan audit inspector memakai komponen bersama.
5. Hubungkan state/data ke kontrak backend yang benar; verifikasi feedback, keyboard, responsive layout, dan reduced motion.
6. Perbarui label **aktif** pada baseline setelah perilaku benar-benar tersedia.

**Keputusan review:** adopsi pola dan kelengkapan DSN2; normalisasi visualnya ke fondasi proyek. Baseline membutuhkan penambahan template/komponen dan kategori motion, sementara transisi route dan sidebar yang sudah dipilih tetap dipertahankan.
