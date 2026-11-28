# Crate Buddies 3D (Godot 4 Android)

Game 3D *low-poly action-strategy* bergaya retro PS1 (*Team Buddies-inspired*) untuk Android — **Single-Player lawan AI**.

## Cara Bermain
1. **Gerak:** Gunakan *Virtual Joystick* di sisi kiri layar.
2. **Angkat / Taruh Peti (`PETI`):** Ambil peti kuning yang jatuh di arena, bawa ke **Stacking Pad Biru** di dekat markas.
3. **Bangun (`BUILD`):** Ubah tumpukan peti di atas pad menjadi senjata atau pasukan baru:
   - **1 Peti:** Pistol
   - **2 Peti:** Pasukan Baru (AI Buddy) + Pistol, atau **Bazooka** (jika pasukan penuh 4 unit)
   - **3–4 Peti:** Heavy Cannon + Pasukan Baru
4. **Serang (`TEMBAK`):** Tembak pasukan musuh atau hancurkan **Markas Merah** sebelum waktu habis!
5. **Perintah AI Rekan:** Tap tombol `AI: KUMPUL PETI` / `AI: SERANG!` di pojok kiri atas atau tekan `GANTI` untuk berpindah kendali antar anggota tim.

## CI/CD Otomatis
Setiap *push* ke branch `main` otomatis membangun APK Android melalui **Godot 4.3 Headless** di GitHub Actions, menerbitkannya ke **GitHub Releases**, dan mengirim link download ke **Telegram**.
