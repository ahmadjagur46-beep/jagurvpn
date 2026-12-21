#!/bin/bash
# Setup rclone Google Drive untuk fitur backup/restore
apt install -y rclone

echo "=== Setup rclone remote 'dr' ==="
echo "Ikuti langkah berikut:"
echo "  n) New remote  → nama: dr"
echo "  pilih: drive"
echo "  client_id: ENTER (kosong)"
echo "  client_secret: ENTER (kosong)"
echo "  scope: pilih 1 (full access)"
echo "  root_folder_id: ENTER"
echo "  service_account_file: ENTER"
echo "  auto config? ketik n (No, karena VPS headless)"
echo "  → akan muncul link. Buka di browser, login Google, izinkan."
echo "  → copy kode verifikasi, paste kembali ke terminal."
echo "  team drive? n"
echo "  y) Yes this is OK  →  q) Quit config"
echo ""
rclone config
echo ""
echo "=== Test ==="
rclone lsd dr: 2>&1 | head -5
echo "Selesai. Kalau muncul daftar folder Drive, backup/restore siap dipakai."
