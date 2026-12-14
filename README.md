# ViolenceDistrict Pro v1.0 (Delta Executor — Mobile & PC)

Script Roblox Luau modular untuk **Violence District** (Survivor + Killer khusus **Myers / The Masked**), siap langsung di-upload ke **GitHub** dan dijalankan lewat 1 baris `loadstring` di Delta Executor.

## Cara Simpan & Jalankan dari GitHub

1. Buat repository baru di GitHub (mis. `violence-district-script`), atau upload file `script.lua` ini ke repo GitHub kamu.
2. Buka `script.lua` di GitHub, klik tombol **Raw**, lalu salin URL-nya.
3. Di **Delta Executor**, jalankan 1 baris berikut:
   ```lua
   loadstring(game:HttpGet("https://raw.githubusercontent.com/<USERNAME>/<REPO>/refs/heads/main/script.lua"))()
   ```

## Fitur Utama

- **Tab `SURVIVOR`:**
  - **Auto Skill Check (Wajib Warna Putih / Great):** Mendeteksi UI Circular (`Rotation`) maupun Linear Bar (`Position.X`), mengunci target pada zona putih (*Great*) dengan kompensasi ping yang bisa diatur (`3.5°` – `9.5°`).
  - **Anti-Slow Vault (Jendela & Pallet):** Meluruskan arah + menjaga momentum sprint saat vault di dekat Jendela/Pallet dan mempercepat animasi vault agar tidak terkena slow vault.
  - **Auto Parry Dagger:** Mendeteksi serangan Killer dalam jarak jangkauan lewat 3 lapis (Animasi ayunan, Suara swing/slash, & Lonjakan kecepatan Lunge), otomatis equip Dagger dari tas & langsung parry.
- **Tab `MYERS` (Khusus Killer Myers / The Masked):**
  - **ESP Survivor + LOS Stalk:** Raycast langsung dari kamera ke tiap Survivor — menandai `[STALK OK]` (hijau terang) jika tidak terhalang tembok vs `[TERHALANG]`.
  - **Auto-Stalk Assist:** Opsional bantu tahan stalk saat melihat Survivor dengan LOS jelas.
  - **Anti-Blind:** Meredam silau flash putih di layar.
  - **ESP Generator & Hook:** Memantau progres Generator untuk patroli dan posisi Hook.
- **Tab `VISUAL` (ESP & Radar):**
  - Highlight + Jarak untuk **Killer/Myers**, **Survivor (+HP%)**, **Generator (+Progres%)**, **Pallet**, **Window**, **Hook**, dan **Exit Gate**.
  - **Fullbright / No Fog** (bisa dimatikan kembali tanpa merusak lighting asli).
  - **Radar Jarak Killer** real-time di bagian atas HUD (`AMAN` / `DEKAT` / `BAHAYA!`).
- **Tab `CONFIG` & Kontrol HUD:**
  - Floating HUD gelap modern + tombol Minimize **`_`** (Floating Bubble, tidak pernah minimize otomatis!) + simpan posisi & Skala HUD (`85% / 100% / 115%`) otomatis ke `ViolenceDistrictPro_Config.json`.
  - Shortcut PC: `F6` Minimize, `F1` ESP, `F2` Auto Skill Check, `F3` Auto Parry, `F4` Fullbright.
  - Tombol **`SCAN GAME & UI`**: 1-klik menyalin nama asli objek Workspace, Tools, dan UI Skill Check di dalam match ke clipboard untuk kalibrasi 100% presisi jika game merilis update.
