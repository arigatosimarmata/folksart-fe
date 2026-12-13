# Pemeriksaan implementasi — Provision New Identity

Tanggal: 17 Oktober 2026.

Acuan: [HTML provisioning](folksart-dsn2/provision_new_identity/code.html). Implementasi: [IdentityFormPage](../../lib/features/identities/presentation/identity_form_page.dart).

Pemeriksaan menggunakan isi HTML lengkap, render Flutter desktop/mobile, serta pembukaan HTML referensi di Chrome/Edge. Pemuatan aplikasi pada jendela browser pembanding belum berhasil diverifikasi karena jendela berubah saat digunakan; pemeriksaan visual implementasi memakai PNG render Flutter. Checklist keberadaan elemen tidak sama dengan bukti pixel-perfect. Perbedaan yang disengaja dicatat di bawah agar status kesesuaian tidak dilebih-lebihkan.

| Bagian referensi | Implementasi / pemeriksaan |
|---|---|
| Breadcrumb dan header | Governance → Identities Directory → Provision New Identity; headline24, cluster badge, subtitle12, Bulk CSV Import, Drafts. |
| Grid workstation | 12 kolom, span8:4, gap32; rumus aside `(innerWidth - 64)/3`; card radius16, padding28/24. |
| Section1 header | Nomor1, Classification & Multi-Identifiers, subtitle dan Step1of3. |
| Classification | Internal/External cards; radio, ikon, deskripsi, dua tag masing-masing. State memperbarui manifest dan batas tenant/role. |
| Avatar | Seed square64, regenerate24, UUID caption, Upload Corporate Headshot, Clear Image. Upload lokal web max2MB. |
| Identifiers | Full Legal Name, Canonical Username, Primary Work Email beserta domain helper, Security Phone dengan country selector dan satu border bersama. |
| KYC | Toggle dan deskripsi pre-approval, default aktif pada fixture internal. |
| Section2 header | Nomor2, Tenant & Role Mapping, subtitle dan Step2of3. |
| Tenant dan app | Empat tenant, empat application ID, ikon dan helper. Tenant root dibatasi pada internal. |
| Role cards | Super Administrator / Organization Admin / Financial Analyst; ikon, radio, deskripsi, tag Tier0/1/2. Default Org Admin sesuai referensi. |
| RBAC preview | Heading, jumlah scopes rata kanan, lima scope chips dan +9more pada Org Admin; role lain mengubah preview lokal. |
| Section3 header | Nomor3, Security & Session Rules, subtitle dan Step3of3. |
| Credential mode | Generate32-charTemporaryToken / ManualMasterOverride radio cards. Manual mempunyai field passphrase tambahan untuk UI demo. |
| Security toggles | Force Password Change dan Mandatory MFA, default aktif; ikon/deskripsi dan toggle44×24. |
| Device quota | Label/deskripsi, badge5Devices(Max), slider1–5; manifest ikut berubah. |
| Manifest header | Accent gradient6, Live Identity Manifest dan Pre-Dispatch Stage. |
| Manifest profile | Avatar56, nama, email, UID; classification/access tier/tenant tiles. |
| Posture | Default96/100, progress8 dan caption referensi; nilai berubah mengikuti kontrol keamanan, tetap skor ilustratif. |
| Pre-flight | Empat checks; keunikan name/email/username/phone dinilai terhadap workspace lokal. |
| Audit notice | Ikon dan copy HSM/ledger dari handoff; status demo dijelaskan pada notice halaman. |
| CTA | Provision & Dispatch Credentials, Save Draft, Cancel berada di panel kanan. Provision hanya menyimpan record demo, tanpa dispatch nyata. |
| FAQ | Card terpisah, ikon help, teks dan tautan Integrations di dalam paragraf. |
| Sticky | Aside top24 ketika scroll dan berhenti pada batas bawah kolom utama; offset dihitung dari ukuran render. |
| Font dan ikon | Plus Jakarta Sans + Material Symbols Outlined dibundel; local override sesuai HTML. Font simbol dibuat statis pada FILL0/wght400/GRAD0/opsz20 lalu disubset ke24 glyph halaman ini; ini menghindari glyph kosong pada render variable-font subset. |

Ukuran mengikuti Tailwind handoff: page padding32 desktop/24 sempit, gap32 antar-kolom, gap24 antar-section, card radius16, inner panels radius12, field text14/radius12, labels12, helper11, heading16, main title24. Line-height text-xs16, title32 dan padding badge/input diperiksa terhadap utility HTML.

## Perbedaan yang dipertahankan

1. **Sidebar bersama** tetap menggunakan versi yang telah dikustomisasi pada sesi sebelumnya: collapse/expand, menu tambahan, badge jumlah identity aktual, dan copy plan demo. Sidebar tidak disalin ulang dari varian provisioning yang mempunyai spacing/nav berbeda.
2. **Data aktual demo**: UID dibuat dinamis; jumlah draft/identity dan uniqueness mengikuti state. Nilai Drafts(2), UID contoh dan counter248 pada HTML tidak dipalsukan sebagai data runtime.
3. **Notice demo** ditambahkan setelah form agar copy cluster/HSM/ISO/dispatch pada desain tidak dianggap sebagai integrasi produksi. Tidak ada sertifikasi atau validasi HSM nyata.
4. **Responsive sempit** menumpuk field/kartu berdasarkan ruang konten agar tetap terbaca. Ini dapat berbeda dari breakpoint viewport-only pada HTML, terutama tablet dengan sidebar lebar. Navigasi mobile memakai AppBar/drawer yang sudah disepakati.
5. **Interaksi yang tidak ditentukan HTML**: manual passphrase, file import/upload, draft drawer, validasi, discard confirmation dan feedback lokal dilengkapi. Password tidak disimpan dalam draft/record.

Status visual seluruh halaman tidak boleh disebut identik 1:1 tanpa menyebut pengecualian ini. Render browser HTML dan Flutter juga dapat berbeda pada rasterisasi teks/emoji; belum ada klaim skor pixel-diff nol.

## Validasi

Pengujian mencakup render desktop/mobile dan setelah scroll, seluruh section/heading wajib, family font, manifest reaktif, pergantian role/persona/MFA/mode credential, draft/Escape, validasi dan provisioning. Hasil final build/server dicatat dalam `storage/activity-2026-10-17.md` (aktivitas #4). Preview lengkap: `storage/dsn2-preview-2026-10-16/provision-full-1600.png` dan `provision-security-{1600,1024,390}.png`.
