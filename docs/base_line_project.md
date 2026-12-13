# Baseline Project — Folksart IAM

Diperbarui: **16 Oktober 2026 · koreksi provisioning, dashboard tuned dan edit user DSN2**.

Dokumen ini membedakan **aktif di UI**, **simulasi lokal**, dan **belum terintegrasi**. DSN2 menjadi referensi struktur dan pola interaksi; visualnya dinormalisasi ke Inter dan token Humane Governance. Halaman lain menormalisasi font/warna; provisioning mempunyai override lokal Plus Jakarta Sans/Material Symbols/slate sesuai permintaan mengikuti referensi 1:1.

## 1. Acuan dan sumber aktif

| Sumber | Peran |
|---|---|
| Humane Governance (rujukan awal; berkas arsip DSN awal saat ini tidak tersedia di workspace) | Filosofi dan referensi token desain awal. |
| [DSN2](design/folksart-dsn2/) dan [review DSN2](design/review_folksart_dsn2.md) | Handoff HTML/PNG, perluasan template, serta keputusan normalisasi. Enam PNG ekspor masih gagal; tidak ditimpa oleh implementasi. |
| [AppColors](../lib/core/theme/app_colors.dart) / [AppTheme](../lib/core/theme/app_theme.dart) | Warna, typography, tema tombol/input/card yang aktif. |
| [AppMotion](../lib/core/theme/app_motion.dart) / [DashboardTransitionPage](../lib/core/router/dashboard_transition_page.dart) | Durasi, akses reduced motion, transisi route blur/fade. |
| [Governance widgets](../lib/core/widgets/governance_widgets.dart) | Page container, heading, card, metrics, form section, status badge, drawer, feedback, demo notice. |
| [AppRouter](../lib/core/router/app_router.dart) / [DashboardShell](../lib/features/dashboard/presentation/dashboard_shell.dart) | Route, sidebar desktop, dan drawer navigasi mobile. |
| [IdentityWorkspace](../lib/features/identities/data/identity_workspace.dart) | State/data demo in-memory, identity, draft, session count, event. Bukan repository backend. |
| [HOWTO spec-driven](design/HOWTO-SPEC-DRIVEN.md) | Panduan handoff dan rencana teknis; status aktif mengikuti source dan dokumen ini. |

Implementasi runtime menggunakan **Flutter/Dart + Material 3 + GoRouter**. CSS/Tailwind pada HTML adalah handoff desain, bukan stylesheet yang mengatur widget Flutter. Untuk perubahan berikutnya, ubah komponen bersama lebih dahulu agar layar tidak mengulang token dan motion masing-masing.

## 2. Identitas visual dan token

Konsep: **Humane Governance** — profesional, mudah dibaca, latar terang, ruang cukup, aksi biru, dan label status yang jelas.

### Warna aktif

| Token `AppColors` | Nilai |
|---|---|
| `background` | `#F9FAFB` |
| `surface` | `#F9F9FF` |
| `surfaceContainerLowest` | `#FFFFFF` |
| `surfaceContainerLow` | `#F1F3FF` |
| `surfaceContainer` | `#E9EDFF` |
| `surfaceContainerHigh` | `#E1E8FD` |
| `surfaceContainerHighest` / `surfaceVariant` | `#DCE2F7` |
| `primary` | `#004AC6` |
| `primaryContainer` | `#2563EB` |
| `onPrimary` | `#FFFFFF` |
| `onSurface` | `#141B2B` |
| `onSurfaceVariant` | `#434655` |
| `secondary` | `#505F76` |
| `secondaryContainer` | `#D0E1FB` |
| `outline` / `outlineVariant` | `#737686` / `#C3C6D7` |
| `success` | `#047857` |
| `warning` | `#B45309` |
| `info` | `#1D4ED8` |
| `disabled` | `#94A3B8` |
| `surfaceMuted` / `outlineSubtle` | `#F8FAFC` / `#E2E8F0` — surface/border compact directory dan sidebar. |
| `error` / `errorContainer` | `#BA1A1A` / `#FFDAD6` |
| `onErrorContainer` | `#93000A` |

`onSecondaryContainer` pada ColorScheme memakai `onSurface`, agar teks pilihan di latar biru muda tetap gelap dan terbaca.

`StatusBadge` memetakan Active/Approved/Success → success; Pending/Suspended/Warning → warning; Banned/Revoked/Rejected → error; Deactivated → secondary; label lain → info. Label tetap ditampilkan sehingga status tidak bergantung pada warna. Status identity, sesi, dan audit tetap merupakan konsep yang berbeda meskipun memakai komponen badge bersama.

### Tipografi

Font **Inter dibundel** di [assets/fonts/Inter.ttf](../assets/fonts/Inter.ttf), dengan lisensi [SIL OFL](../assets/fonts/OFL.txt). Tema tidak lagi mengambil font saat runtime melalui Google Fonts. Weight 400/500/600/700 didaftarkan pada `pubspec.yaml`.

| Token | Flutter TextTheme | Ukuran | Weight | Line-height |
|---|---|---:|---:|---:|
| `headline-xl` | `displayLarge` | 36 | 700 | 1.2 |
| `headline-lg` | `displayMedium` | 30 | 600 | 1.3 |
| `headline-md` | `displaySmall` | 24 | 600 | 1.4 |
| `body-lg` | `bodyLarge` | 18 | 400 | 1.6 |
| `body-md` | `bodyMedium` | 16 | 400 | 1.5 |
| `label-md` | `labelLarge` | 14 | 500 | 1.4 |
| `label-sm` | `labelSmall` | 12 | 600 | 1.2 |

Varian compact pada UI administratif memakai teks konten sekitar 13–14, metadata 11–12, judul section 18–20 logical px. Ini override lokal yang disengaja, bukan penurunan ukuran body global. Letter-spacing Flutter 0.02/0.05 yang masih ada di tema tidak sama dengan 0.02em/0.05em pada referensi; kesetaraannya belum dinormalisasi.

### Spacing dan bentuk

- Ritme dasar desain 8 px, dengan langkah kecil 4 px. Referensi DESIGN.md: xs 4, sm 12, md 24, lg 48, xl 80; gutter 24 dan margin 32.
- `GovernancePage`: padding 32; menjadi 20 pada layar <700. Directory menggunakan 32 atau 16 pada layar <700.
- `GovernanceCard`: padding default 24, radius **16**, border tonal, shadow lembut. Toolbar dan pagination umumnya 16.
- Tombol utama: radius **8**, biru, putih, elevation 0, minimum size **`Size(0,48)`**. Ini menggantikan `Size.fromHeight(48)` untuk menghindari lebar infinity pada Row.
- Tombol sekunder: OutlinedButton global radius **8**, minimum tinggi 44, border `outlineVariant`.
- Input: putih, radius **8**, border `outlineVariant`; fokus primary **2 px**, padding 16 horizontal / 12 vertikal.
- Toggle sidebar: visual 28 × 28, ikon 16. Ini pengecualian desktop yang mengikuti pilihan UI sebelumnya, bukan ukuran standar seluruh kontrol.
- Ikon runtime: `Icons.*`/Material Icons. HTML DSN2 memakai Material Symbols; bentuk tidak selalu identik.

## 3. Baseline motion aktif

Sumber durasi: `AppMotion`. `AppMotion.duration(context, value)` mengembalikan nol ketika reduced motion aktif.

| Interaksi | Nilai / implementasi |
|---|---|
| Route dashboard | **600 ms masuk/keluar**; `DashboardTransitionPage`. |
| Fade masuk | `Interval(0.15,1, curve: Curves.easeInOutCubic)`; jeda awal ±90 ms. |
| Blur route | Backdrop sigma **8 × 8**; overlay background alpha `0.1 + 0.9 * fade.value`. |
| Setelah route selesai | Background solid, blur dilepas. Shell memakai `NoTransitionPage`, sehingga sidebar tetap diam. |
| Sidebar resize + toggle | **240 ms**, `easeInOutCubic`. |
| Custom batch menu | **180 ms**, `PopupMenuButton.popUpAnimationStyle`; menu kontrol Material lainnya dapat memakai animasi bawaan. |
| Draft drawer | **300 ms** slide dari kanan; backdrop berada di tempat, blur naik sampai sigma **2**, scrim hitam sampai **35%**. |
| Feedback snackbar | **300 ms** masuk/keluar melalui `snackBarAnimationStyle`; tampil 3500 ms, bisa ditutup. |
| Session list change | **250 ms**, AnimatedSwitcher + SizeTransition + FadeTransition. |
| Reduced motion | Route tanpa fade/blur, durasi resize/menu/drawer/snackbar/list nol. Drawer masih mempunyai backdrop statis untuk memisahkan modal. |

Blur route dan blur drawer adalah dua pola terpisah. Jangan menambahkan transisi route 600 ms pada filter, field, atau popover. Toast simpan mengikuti hasil operasi lokal; tidak memakai timer palsu untuk mengklaim API berhasil.

Template route baru dalam shell:

```dart
GoRoute(
  path: '/new-page',
  pageBuilder: (context, state) => DashboardTransitionPage(
    key: state.pageKey,
    child: const NewPage(),
  ),
),
```

`NewPage` merupakan placeholder. Halaman autentikasi masih memakai route builder biasa; helper blur bukan animasi global seluruh aplikasi.

## 4. Overlay dan komponen bersama

| Komponen | Perilaku aktif |
|---|---|
| `GovernancePage` | Scroll vertikal + container terpusat, max 1440 default; audit max 1600. |
| `PageHeading` | Judul/subjudul + action wrap; actions turun ke bawah pada lebar konten <1050. |
| `ResponsiveMetrics` | Empat kolom ≥1000, dua kolom ≥540, satu kolom di bawahnya. |
| `GovernanceCard` / `FormSection` | Kartu standar dan section form dengan ikon, judul, deskripsi. |
| `StatusBadge` / `MetricCard` | Status semantik dan ringkasan data lokal. |
| `showGovernanceDrawer` | RawDialogRoute, panel kanan max **510 px**, menyesuaikan viewport; close via tombol, Escape, atau backdrop. Focus traversal closed-loop, request focus pada route. |
| `showFeedback` | Snackbar floating dengan close button, warna error bila diperlukan. |
| `DemoNotice` | Menjelaskan bahwa data tersimpan hanya untuk sesi demo. |
| Batch dropdown | Anchored menu; hanya aktif setelah seleksi, dengan label jumlah item. Bukan route baru dan tidak memburamkan seluruh halaman. |

Jika implementasi membutuhkan state loading/error/partial success dari API, tambahkan pada komponen/state fitur; status tersebut belum disimulasikan sebagai panggilan jaringan palsu.

## 5. Sidebar dan proporsi konten

**Desktop ≥760 px:** sidebar **256 / 80 px**, animasi 240 ms, tombol bulat di tepi kanan tengah vertikal, chevron 16. Mode ringkas mempertahankan ikon, tooltip, dan penanda aktif. State collapse bertahan selama shell hidup; tidak persisten lintas refresh atau route di luar shell.

**Mobile <760 px:** AppBar + drawer navigasi 256 px. Navigasi menutup drawer; konten tidak lagi dipaksa berada di samping sidebar desktop. Menu identity aktif juga pada route detail/edit/audit identity.

Dashboard dan Identities masih memakai `IdentitiesDirectoryPage` yang sama. Belum ada route dashboard statistik terpisah.

### Directory DSN2 tuned aktif

Sumber: [user_management_dashboard_tuned/code.html](design/folksart-dsn2/user_management_dashboard_tuned/code.html). Struktur compact menjadi override lokal; tema form/edit tidak diubah menjadi compact.

- Container konten terpusat max **1440**, padding 32 desktop / 16 pada layar <700; satu scroll vertikal mengikuti tinggi tabel. Kartu tidak dipaksa memenuhi tinggi viewport atau fixed height 720.
- Breadcrumb dan heading **24**; deskripsi 14. Header actions **36 px**, font 12, ikon 16: Batch Actions, **Export CSV**, Provision Identity. Actions turun pada lebar konten <1200.
- Empat KPI: Total Identities, Active Sessions, **Pending KYC**, Suspended / Banned. Radius 12, padding 16, nilai 24, ikon box 40; detail/badge inline. Semua angka dihitung dari workspace lokal, bukan mock 248/312/14/5. Request KYC memperbarui status Pending lokal sekaligus event.
- Toolbar padding 14, field 36: search + shortcut **Cmd/Ctrl+K**, All Types, All Statuses, All Roles, More Filters. Search mencakup name/email/id/username/UID. Toolbar ditumpuk saat ruang <1100. Reset tersedia ketika filter aktif.
- More Filters membuka dialog Organization, MFA preference, KYC status; perubahan diterapkan lewat Apply Filters, Cancel membatalkan. Type memetakan INTERNAL → Internal Staff; EXTERNAL Contractor/Admin → External Contractor; EXTERNAL Guest/Retail → Guest Access.
- Tabel memenuhi konten dengan minimum **1120** agar metadata dan aksi tetap terbaca; horizontal scroll di bawahnya. Header **40**, row **90**. Kolom Identity flex **3**, Role & Access Scope flex **2.5**; Status **130**, Active Devices **180**, Last Active **160**, Actions **140**; checkbox column tambahan.
- Identity memakai avatar 38, nama 12, email 11; Sarah dan David memakai aset portrait lokal, initials untuk lainnya. Role menampilkan sublabel akses. Status pill mempunyai dot atau ikon block. Device cell menampilkan counter desktop/mobile atau No active devices / Revoked, berikut quota/access blocked. Last Active menampilkan timestamp/IP/region atau catatan lifecycle dari fixture lokal.
- Tiga action row berukuran **32**, ikon 18: view/edit/more. Header Actions dan grup ikon sama-sama rata kiri pada area tetap **96 px**, dengan batas kiri header sejajar tombol pertama, sejajar antarbaris dan saat sidebar collapse. Edit Deactivated dinonaktifkan sesuai referensi; profil dan audit tetap tersedia. Nama/role dapat diurutkan melalui heading.
- Collapse memperbesar kolom flex sampai batas container; pada viewport 1600, tabel bertambah **160 px** dari 1278 ke 1438 (termasuk border luar 2 px). Tidak memaksa lebar melewati max 1440.
- Footer mengikuti baris terakhir: summary + rows-per-page **10/25/50** di kiri; Prev, tombol nomor halaman aktif, ellipsis bila perlu, Next di kanan. Nomor/jumlah halaman mengikuti data aktual; pagination menjadi wrap pada lebar kecil.
- Batch lokal: end sessions, suspend, assign Merchant Admin, request KYC. Suspend/end sessions meminta konfirmasi. Menu batch tetap memakai motion 180 ms.
- Export CSV mengunduh `folksart-identities.csv` di web (Blob + object URL sementara, UTF-8 BOM dan escaping CSV). Platform non-web memakai clipboard dengan feedback yang sesuai. Ekspor berisi seluruh hasil filter, bukan hanya page aktif.
- Sidebar mempertahankan collapse **256/80**, toggle edge tengah dan motion **240 ms**. Brand admin shield 36, ikon navigasi 19, badge jumlah identity aktual, kartu Pro Enterprise dan Help/Logout mengikuti gaya compact. Manage Subscription hanya membuka preview plan lokal, belum billing.

## 6. Template halaman dan route aktif

| Route | Template / perilaku |
|---|---|
| `/` | Landing: hero, ilustrasi workspace berbasis widget, SSO/KYC/Multi-device cards, CTA/footer. Ilustrasi menggantikan ketergantungan pada gambar hero ekspor. |
| `/login` | Form login awal; masih berpindah langsung ke dashboard tanpa validasi backend. SSO belum terhubung. |
| `/register` | Satu auth shell konsisten: **Account → Security → Profile**. Validasi email/required field/password matching; preferensi MFA; data form sementara. |
| `/verify-email?email=...` | OTP 6 digit responsif; preview kode **123456**; selesai kembali ke login. Tidak mengirim email atau membuat akun nyata. |
| `/forgot-password` | Form/state recovery awal; operasi pengiriman email belum terhubung. |
| `/dashboard`, `/identities` | Directory dengan state/filter/seleksi lokal. |
| `/identities/new` | Template provisioning DSN2 lengkap: tiga section bernomor, classification cards, avatar, empat identifier, KYC, tenant/app, role tiers/RBAC, credential mode, reset/MFA/quota, sticky manifest + posture/checks/CTA/FAQ, draft drawer. Mendukung query `?draft=<id>`. |
| `/identities/:id` | Detail identity: profile, role/scope, device count, demo session revoke, lifecycle, link edit/audit. |
| `/identities/:id/edit` | Template edit khusus DSN2: profil/organisasi/role di kiri, status/klasifikasi/metadata/danger zone di kanan. Field phone, pilihan app scopes, lifecycle radio cards, persona, session flush, dan staged deactivation memakai state lokal. Validasi email/username duplikat dan format phone E.164; Cancel/breadcrumb mengonfirmasi perubahan. |
| `/identities/:id/audit` | Timeline event per identity + JSON payload inspector. |
| `/audit` | Event demo seluruh directory, filter pencarian/status, copy JSON. |
| `/roles` | Tier cards, matrix lengkap termasuk System Configuration, search, copy CSV, custom role draft yang mewarisi template. Draft role berlaku selama halaman hidup. |
| `/notifications` | Filter kategori, priority alerts, Today/Yesterday, dismiss/read lokal dan aksi ke audit/KYC. State read/dismiss berlaku selama halaman hidup. |
| `/profile` | Halaman profil pengguna awal; tetap terpisah dari detail identity ber-ID. Belum dimigrasikan penuh ke template DSN2. |
| `/kyc` | Di luar shell; timeline, error state, dashed document area, guidance, preview selfie/completion dengan dokumen demo. Tidak memilih file atau mengakses kamera. |

Provisioning memakai grid 8:4 pada viewport ≥1024 dan lebar konten ≥700, lalu stack; personal/access detail >900, audit inspector >1100, KYC >1000. Ini breakpoint komponen yang eksplisit, belum satu sistem grid 12/4 yang mencakup semua layar lama.

### Template provisioning DSN2

Sumber [provision_new_identity/code.html](design/folksart-dsn2/provision_new_identity/code.html); implementasi [IdentityFormPage](../lib/features/identities/presentation/identity_form_page.dart). Halaman ini khusus provisioning; edit memakai template terpisah.

- Override lokal **Plus Jakarta Sans** 400/500/600/700 dan **Material Symbols Outlined** (`FILL=0, wght=400, GRAD=0, opsz=20`, subset statis24 glyph) dibundel beserta lisensi. Halaman lain tetap Inter. Background #F8FAFC, primary #2563EB, ink #0F172A, muted #94A3B8, border #E2E8F0 mengikuti handoff.
- Main max 1440 termasuk padding 32 desktop (inner max 1376); mobile padding 24. Grid 12 kolom/gap32 diterjemahkan tepat: aside `(innerWidth - 64)/3`, left sisa; antar-section 24. Card radius16, padding28 desktop /24 mobile; sidebar manifest padding24, FAQ20. Aside sticky top24 dan berhenti pada batas bawah kolom utama berdasarkan ukuran render, tanpa batas offset hardcoded.
- Header breadcrumb Governance → Identities Directory → Provision New Identity, judul24, cluster badge, deskripsi12, Bulk CSV Import dan Drafts actual count.
- Section1: Classification & Multi-Identifiers; INTERNAL/EXTERNAL radio cards + tags; seed avatar/regenerate/upload/clear; Full Legal Name, Canonical Username, Primary Work Email, Security Phone dengan country selector; KYC toggle.
- Section2: Tenant & Role Mapping; tenant dropdown, Primary Client Application; tiga role cards (Super Administrator, Organization Admin, Financial Analyst); preview 14/42/5 granted scopes mengikuti role lokal.
- Section3: Security & Session Rules; mode temporary/manual, Force Password Change, Mandatory MFA, quota1–5. Manual menambah passphrase sementara; password tidak ditaruh dalam record/draft dan dihapus saat save/draft/resume.
- Manifest: accent gradient6, avatar56 + nama/email/UID, classification/tier/tenant tiles, skor posture demo reaktif, progress8, empat pre-flight checks, audit notice, Provision & Dispatch Credentials, Save Draft, Cancel; FAQ terpisah.
- Default fixture Aditya Nugraha mengikuti handoff; UID tetap dinamis. Jumlah draft/identity dan pre-flight uniqueness mengikuti state lokal. Technical claims pada desain adalah ilustrasi; notice demo menjelaskan tidak ada HSM/email/SMS dispatch/sertifikasi produksi.
- Bulk CSV Import membaca file lokal max1MB, kolom name/email/username wajib, phone opsional; preview konfirmasi menyimpan draft, tanpa membuat akun otomatis. Upload avatar web menerima PNG/JPEG/WebP max2MB dan menyimpan bytes di memori; Clear Image mengembalikan initials. Non-web picker belum tersedia.
- Perubahan visual yang dipertahankan dari sesi: shared sidebar tambahan menu/collapse dan jumlah aktual, motion600ms; draft drawer tetap300ms. Dokumentasi kesesuaian serta batas verifikasi di [review provisioning](design/provision_new_identity_implementation_review.md).

### Template edit user DSN2

Sumber: [edit_user/code.html](design/folksart-dsn2/edit_user/code.html); implementasi: [IdentityEditPage](../lib/features/identities/presentation/identity_edit_page.dart). Template ini terpisah dari provisioning agar panel preview tidak menggantikan kontrol edit.

- Container max **1280**, grid **8:4** dengan gap **32** pada lebar konten ≥1000; stack di bawahnya. Profil memakai dua kolom field pada lebar section ≥600. Scope aplikasi tiga kolom pada lebar area ≥650.
- Breadcrumb → judul + UID → Cancel / Save Changes. Action turun pada konten <1100. Save mempertahankan halaman dan memberi feedback.
- Kiri: Basic Profile Information (avatar, name, username + available, email, phone, department); Organization & Multi-Tenant Affiliation (tenant dan checkbox `global`, `arthapay-app`, `merchant-portal`); Role & Permissions Assignment (primary role, inherited demo policy badge, cache notice).
- Kanan: Account Status (Active/Suspended/Banned/Deactivated); User Classification (INTERNAL/EXTERNAL, created/last active/MFA/password age); Security & Danger Zone (Force Session Flush dan Soft-Delete/Deactivate Account).
- Kartu edit mengikuti radius **12**, padding **32** utama / **24** aside dan mobile, shadow ringan tanpa border; input lavender `surfaceContainerLow`, radius 8, fokus primary. Ini override template edit, bukan perubahan kartu/input global. Heading utama 30, section 24 (aside 22), field 16, label 14, helper 12. Tombol header radius 12, tinggi minimum 48.
- Portrait Sarah disalin dari aset referensi ke bundle lokal; kamera membuka pilihan portrait/initials demo. Upload file belum tersedia. Data metadata dan 42 inherited policies adalah fixture demo.
- Perubahan menggunakan snapshot terpisah; Cancel tidak memutasi record. App scopes disalin mendalam saat snapshot/draft. EXTERNAL menonaktifkan global scope serta membatasi root tenant/system admin.
- Force Session Flush dijalankan saat Save; Deactivate meminta konfirmasi lalu memilih status Deactivated, baru diterapkan saat Save. Tidak mengklaim revokasi token/Redis sungguhan. Key per identity memastikan perpindahan user membentuk state form baru.

Register tidak menyalin tiga layout/font berbeda dari DSN2. Avatar upload lokal tersedia pada provisioning web. TOTP enrollment, password strength/policy produksi, dan upload dokumen KYC sungguhan belum aktif. Validasi minimum password 8 karakter hanya demonstrasi UI; bukan keputusan kebijakan backend.

## 7. State, batas implementasi, dan kontrak data

**Aktif lokal:** `IdentityWorkspace` ChangeNotifier menyimpan contoh identity, snapshot draft, kuota/sesi, dan event. Provisioning/edit mengubah store; UI directory/detail/audit membaca state yang sama. Draft tidak menyimpan password. Save menjaga device count tidak melewati quota; status nonaktif mengosongkan demo sessions.

**Tidak persisten:** refresh mengembalikan data awal. Draft tidak tersimpan di Redis/local storage. Register tidak menulis akun ke workspace/backend. Event JSON adalah aktivitas demo, bukan immutable/compliance ledger. Export directory CSV mengunduh file di web dan memakai clipboard pada platform non-web; copy matrix/JSON tetap clipboard.

**Belum terintegrasi:** API auth/identity/RBAC, session revocation nyata, invitation/email/OTP nyata, presigned upload, kamera/biometrik, audit streaming/crypto proof, storage permanen, serta otorisasi server. BLoC, Dio, Freezed, secure storage dan local_auth masih dependency/rencana, bukan jaminan integrasi berjalan. Jangan menyalin klaim JWT/Redis/HSM/WORM/compliance dari teks mock desain menjadi kontrak backend.

Menu Security Settings/API Keys/Help serta beberapa interaksi layar lama masih placeholder. Penambahan fitur backend harus mengikuti spesifikasi backend yang disepakati, bukan inferensi dari copy UI.

## 8. Pemetaan HTML/CSS ke Flutter

Handoff memakai Tailwind CDN, plugin forms/container-queries, token `theme.extend`, utility classes, dan sebagian JavaScript demonstrasi. Framework runtime tetap Flutter.

| HTML/CSS | Flutter |
|---|---|
| Flex row/column | `Row` / `Column` |
| Flex growth | `Expanded` / `Flexible` |
| Max width / ruang tersedia | `ConstrainedBox` / `LayoutBuilder` |
| Gap/padding/margin | `SizedBox`, `Padding`, `EdgeInsets` |
| Radius, border, shadow | `BoxDecoration` dan tema komponen |
| Fade / backdrop blur | `FadeTransition` / `BackdropFilter` |
| Resize / slide | `AnimatedContainer`, `AnimatedPositioned`, `SlideTransition` |
| Toast | `showFeedback` / `ScaffoldMessenger` |
| Drawer | `showGovernanceDrawer` / modal route |

Contoh token CSS untuk handoff, **bukan stylesheet runtime**:

```css
:root {
  --background: #f9fafb;
  --surface: #ffffff;
  --text: #141b2b;
  --action: #2563eb;
  --success: #047857;
  --warning: #b45309;
  --radius-control: 8px;
  --radius-card: 16px;
  --gutter: 24px;
  --page-duration: 600ms;
  --sidebar-duration: 240ms;
  --drawer-duration: 300ms;
  --feedback-duration: 300ms;
  --micro-duration: 180ms;
}
```

Perbedaan ekspor tetap dicatat: Plus Jakarta Sans/Public Sans dinormalisasi ke Inter; slate/gray diselaraskan ke token aktif; nama `rounded-xl` tidak menjamin ukuran sama antarfile; `animate-in slide-in-from-right` di HTML tidak otomatis tersedia tanpa plugin. Durasi dan efek Flutter mengikuti komponen aktif, bukan keberadaan nama class HTML.

Preview lokal port8767 disajikan dari build web terbaru untuk review; rebuild diperlukan setelah perubahan source. Untuk development, hentikan server preview terlebih dahulu sebelum menjalankan `flutter run` pada port yang sama.

## 9. Validasi dan cara menjalankan

```bash
flutter pub get
flutter analyze
flutter test
flutter run -d chrome --web-hostname 127.0.0.1 --web-port 8767
flutter build web
```

- Build release: `build/web`; perlu build ulang sesudah source berubah. Port adalah pilihan development, bukan konfigurasi hosting produksi.
- `test/dashboard_transition_test.dart`: blur selama perpindahan, latar akhir, reduced motion.
- `test/dashboard_sidebar_test.dart`: collapse/expand, navigasi ikon, state shell, pertambahan proporsi tabel.
- `test/dsn2_flows_test.dart`: data/draft consistency; render desktop/mobile serta edit user full-height, sidebar collapse, dan panel bawah; validasi phone, scope/session save, cancel tanpa mutasi, persona restriction, staged deactivation dan perpindahan identity; drawer/Escape; search/detail, filter lanjutan, Cmd/Ctrl+K, batch KYC, CSV hasil filter dan pagination; register; provisioning/save.
- `test/widget_test.dart`: landing → register.
- Render capture opsional: `flutter test --dart-define=FOLKSART_CAPTURE=true`; PNG hasil render Flutter disimpan di `storage/dsn2-preview-2026-10-16/`. Inter dan Material Icons dimuat pada test capture. Ini render widget, bukan rekaman browser/frame-rate benchmark.

Catatan dan preview berada di `storage/` yang diabaikan Git. Source aplikasi, font beserta lisensi, tes permanen, serta dokumen ini adalah deliverable. Tidak ada staging/commit otomatis.
