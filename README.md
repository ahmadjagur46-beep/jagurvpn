<h1 align="center"> VPN TUNNELING SCRIPT </h1>

### Install di VPS lu sendiri (Ubuntu 20.04/22.04, Debian 10/11)

```
apt update -y && apt install -y bzip2 gzip wget init coreutils openssl git screen curl jq && wget -q https://raw.githubusercontent.com/ahmadjagur46-beep/jagurvpn/main/setup.sh && chmod +x setup.sh && ./setup.sh
```

### Fitur
- SSH WS / SSH SSL / OHP
- VLESS, VMESS, TROJAN (TLS & non-TLS)
- SlowDNS (dnstt)
- NoobzVPN, UDP Custom
- Bot Telegram (bikin/hapus/list akun dari bot)
- Backup & Restore
- Auto-reboot, cek bandwidth, limiter, trial akun

### Info
- Tanpa cek lisensi IP — jalan di VPS apapun
- Semua service bisa dimanage lewat menu `menu` (login SSH user root)
- Ganti `jagurvpn` di README ini & di file script kalo mau pake username GitHub sendiri:
```
grep -rl "jagurvpn" . | xargs sed -i 's/jagurvpn/username-github-lu/g'
```
