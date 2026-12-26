# JAGUR VPN — ALL-IN-ONE INSTALLER

Installer VPN Tunnel (SSH WS/SSL, VMESS/VLESS/TROJAN) + Bot Telegram dalam 1 script.
Semua konfigurasi sudah versi JAGUR × BOCIM VPN — tinggal jalanin, gak perlu setting manual.

## Fitur
- ✅ SSL gabung 1 port 443 (tls-demux): SSH WS + VMESS/VLESS/TROJAN WS
- ✅ Xray 24.11.30 (stabil) + config 2-file (menu aman, akun gak ilang)
- ✅ SSH: OpenSSH 2269 (admin) + Dropbear 109, banner BOCIM VPN
- ✅ Fail2ban + logclean otomatis
- ✅ Bot Telegram @jagurcel_bot (menu panel, auto bersih chat)
- ✅ SlowDNS (dnstt) siap pasang di port 53

## Cara Install (VPS baru, Ubuntu 24.04)
```
bash <(curl -sL raw.githubusercontent.com/ahmadjagur46-beep/jagurvpn/main/install-all.sh)
```
1. Masukkan domain VPS + email (domain harus sudah mengarah ke IP VPS)
2. Jawab pertanyaan installer dasar (kalau ditanya reboot → jawab `n`)
3. Sisanya otomatis: tuning + sertifikat + services
4. Kalau mau bot telegram, jawab `y` → isi token bot + ID admin

## Login & Port
| Layanan | Port |
|---|---|
| SSL/WS (semua protokol) | 443 |
| SSH WS | 80 |
| Dropbear | 109 |
| OpenSSH (admin) | 2269 |
| SlowDNS | 53 (UDP, opsional) |

## Menu
Ketik `menu` di terminal VPS untuk bikin/hapus akun.

---
Powered by **BOCIM VPN** × **JAGUR VPN**
