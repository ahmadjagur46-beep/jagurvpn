# JAGURVPN V2 — Cara Pasang di VPS Baru

Installer v2 = config **identik 100%** dengan VPS produksi (43.156.140.230).
Satu klik, semua langsung jalan. **Tinggal ubah DNS, gak ada ribet-ribet lagi.**

## Peta Port (hasil akhir)
| Port | Fungsi |
|---|---|
| 443 | TLS demux: SSH direct SSL + SSH WS + vmess/vless/trojan WS+TLS + gRPC |
| 80 | SSH WS non-SSL (bug host) |
| 700 | SSH WS SSL (stunnel) |
| 444 / 8444 / 8881 / 990 | stunnel SSL / dropbear SSL / cadangan / ovpn SSL |
| 22 | SSH admin (OpenSSH) |
| 109 | dropbear (SSH user) |
| 18443 / 18444 | nginx internal (WS / gRPC) |
| 1194 | OpenVPN |
| 8080 / 8443 | NoobzVpn |

## Cara Pasang (VPS baru Ubuntu 24.04)

```bash
# 1. Masuk VPS sebagai root
apt update -y && apt install -y git

# 2. Clone repo
git clone https://github.com/ahmadjagur46-beep/jagurvpn.git
cd jagurvpn

# 3. Jalankan installer utama (pilih opsi default, tunggu selesai ~30 menit)
nohup bash setup.sh > /root/setup.log 2>&1 &
tail -f /root/setup.log   # kalau ada dialog, isi sesuai petunjuk

# 4. UBAH DNS: A record  vpn.jagurvpn.my.id  ->  IP VPS baru (di Cloudflare)

# 5. Jalankan overlay v2 (config produksi + cert SSL otomatis)
bash v2/install.sh
```

Selesai! Cek `STATUS` di layar — semua harus `active`. Lalu:

```bash
menu    # bikin akun SSH/VMESS/VLESS/TROJAN
```

## Catatan Penting
- **Langkah 4 harus sebelum langkah 5** — cert SSL dikeluarkan via certbot, butuh DNS sudah menunjuk ke IP VPS.
- **Jangan jalankan setup.sh dua kali** — bisa merusak config.
- Banner konek (di HTTP Custom "Server Message") sudah termasuk: `YEAYYY KONEK GANNN!! - Powered by BOCIM VPN x JAGUR VPN`.
- Xray versi 24.11.30 disertakan di `v2/files/usr/local/bin/xray` (versi baru 26.x transport gRPC-nya rusak).
- SSH admin: tetap pakai port 22 + password dari provider sampai lu ganti sendiri. Fail2ban sudah aktif (maxretry 4, ban 2 jam).
- Ganti IP VPS? **Cuma ubah DNS**, lalu `certbot renew --force-renewal` + `systemctl restart xray tls-demux nginx`.

## Isi folder v2
- `install.sh` — overlay otomatis (salin config, cert, systemd, banner, fail2ban)
- `files/` — snapshot config produksi (path identik dengan VPS)
- `MANIFEST.md` — daftar file + unit systemd + peta port
