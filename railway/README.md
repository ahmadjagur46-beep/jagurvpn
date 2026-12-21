# Railway VPN Experiment — stunnel / sshws TLS / sshws non-TLS

Eksperimen menjalankan SSH tunneling di Railway (container ephemeral, tanpa systemd,
tanpa iptables) dengan 3 jalur:

| Jalur | Port container | Mode | Client |
|---|---|---|---|
| sshws non-TLS | 80 | WebSocket | ws://host:port |
| sshws TLS | 8443 | WebSocket + TLS | wss://host:port |
| stunnel (TLS langsung) | 443 | TLS (tanpa HTTP upgrade) | TLS/SSL tunnel |

## Cara kerja (tahan restart)
Container Railway **ephemeral**: filesystem reset tiap restart/redeploy.
Solusinya:
1. `railway/bootstrap-railway.sh` di-download dan dijalankan sebagai **Start Command**
   Railway — mendownload `ws-ssh.py` dari repo ini, bikin cert self-signed,
   dan menyalakan ketiga service.
2. Railway **Settings → Deploy → Start Command**:
```
bash -c "wget -qO /tmp/bootstrap.sh https://raw.githubusercontent.com/ahmadjagur46-beep/jagurvpn/main/railway/bootstrap-railway.sh && bash /tmp/bootstrap.sh && exec /usr/sbin/sshd -D -p 2222 -o PermitRootLogin=yes -o PasswordAuthentication=yes"
```
   (Ganti `sshd -D -p 2222 ...` sesuai cmdline asli container lu — lihat `/proc/1/cmdline`.)

## Akses dari luar
Railway cuma kasih **1 TCP proxy per service** (Settings → Networking → TCP Proxy).
Arahkan internal port TCP proxy ke:
- `80`   → sshws non-TLS
- `8443` → sshws TLS
- `443`  → stunnel/TLS langsung

## Tes dari dalam container
```
python3 /opt/ws-ssh.py ...   # lihat log: /var/log/ws80.log, ws8443.log, ws443.log
```

## Catatan
- Tanpa volume, semua file (config, cert) hilang tiap redeploy.
  Untuk permanen, tambah Railway Volume dan mount ke `/etc/ssl/vpn`.
- `ws-ssh.py` adalah versi Python 3 dari `ws-stunnel`/`ws-ovpn`/`ws-dropbear`
  bawaan script SCT (versi aslinya Python 2, gak jalan di Python 3.10 Railway).
