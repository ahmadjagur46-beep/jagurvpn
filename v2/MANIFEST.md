# V2 Snapshot — Konfigurasi VPN VPS 43.156.140.230 (Ubuntu 24.04)

Diambil: 2026-12-26 via SSH (port 2269). Sumber asli di `/` VPS, disalin ke `v2/files/` dengan path identik.
**Restore: salin isi `files/` ke root VPS (`cp -a files/etc ... /`), `systemctl daemon-reload`, restart unit.**

## Versi
- Xray **24.11.30** (98a72b6, go1.23.3 linux/amd64), binary `/usr/local/bin/xray` (~28 MB, disertakan di `files/usr/local/bin/xray`)

## Unit systemd yang aktif (running)
| Unit | Fungsi | File di snapshot |
|---|---|---|
| tls-demux.service | Demux port 443 (SSH direct + HTTP) | `etc/systemd/system/tls-demux.service` → `python3 /usr/local/bin/tls-demux.py` |
| xray.service (override) | Xray core | `etc/systemd/system/xray.service.d/20-override.conf` → `/usr/local/bin/xray-run.sh` |
| ws-nontls.service | Python proxy 80 → 109 | `etc/systemd/system/ws-nontls.service` → `ws-proxy3.py 80 127.0.0.1:109` |
| ws-stunnel.service | Python proxy 700 → 109 | `etc/systemd/system/ws-stunnel.service` → `ws-proxy3.py 700 127.0.0.1:109` |
| ws-ovpn.service | Python proxy 2086 → 1194 | `etc/systemd/system/ws-ovpn.service` → `ws-proxy3.py 2086 127.0.0.1:1194` |
| stunnel-jagur.service | stunnel4 (444/8444/8881/990) | `etc/systemd/system/stunnel-jagur.service`, `etc/stunnel/stunnel.conf` |
| noobzvpns.service | NoobzVpn port 8080 | `etc/systemd/system/noobzvpns.service` (binary `/usr/bin/noobzvpns`, tidak di-snapshot) |
| limitvless / limitvmess / limittrojan / limitshadowsocks | Limit usage per-akun | `etc/systemd/system/limit*.service` + `etc/xray/limit.*` |
| dropbear.service | SSH port 109 | `etc/default/dropbear`, `etc/dropbear/banner` (tanpa override dir) |
| nginx.service | Reverse proxy ws/grpc | `etc/nginx/conf.d/xray.conf` |
| fail2ban.service | Bruteforce guard | `etc/fail2ban/jail.d/{99-dj-sshd.local,defaults-debian.conf,hard.conf}` |
| ssh.service | SSH admin 2269 | `etc/ssh/sshd_config.d/00-dj-root-customer.conf` (50-cloud-init tidak diambil) |

## Peta port
| Port | Layanan |
|---|---|
| 443 | tls-demux (SSH direct + HTTP/TLS → Xray) |
| 80 | ws-nontls (ws-proxy3 → 109) |
| 2269 | OpenSSH admin |
| 109 | Dropbear |
| 18443 | nginx plain |
| 18444 | nginx SSL gRPC |
| 444 / 8444 / 8881 / 990 | stunnel |
| 2086 | ws-ovpn → 1194 (OpenVPN) |
| 700 | ws-stunnel → 109 |
| 1194 | OpenVPN |
| 8080 / 8443 | NoobzVpn |
| 10085 | Xray API (localhost) |
| 14016+ | Xray inbounds (localhost) |

## Daftar file di `files/`
```
etc/default/dropbear
etc/dropbear/banner
etc/fail2ban/jail.d/99-dj-sshd.local
etc/fail2ban/jail.d/defaults-debian.conf
etc/fail2ban/jail.d/hard.conf
etc/nginx/conf.d/xray.conf
etc/ssh/sshd_config.d/00-dj-root-customer.conf
etc/stunnel/stunnel.conf
etc/systemd/system/limitshadowsocks.service
etc/systemd/system/limittrojan.service
etc/systemd/system/limitvless.service
etc/systemd/system/limitvmess.service
etc/systemd/system/noobzvpns.service
etc/systemd/system/stunnel-jagur.service
etc/systemd/system/tls-demux.service
etc/systemd/system/ws-nontls.service
etc/systemd/system/ws-ovpn.service
etc/systemd/system/ws-stunnel.service
etc/systemd/system/xray.service.d/20-override.conf
etc/limit/{vless,vmess,trojan,shadowsocks}
etc/xray/config.json            # menu anchor #vless/#vmess/#trojan/#shadowsocks utuh
etc/xray/limit.{vless,vmess,trojan,shadowsocks}
usr/local/bin/tls-demux.py
usr/local/bin/ws-proxy3.py
usr/local/bin/xray-run.sh
usr/local/bin/xray              # binary Xray 24.11.30
```

## Yang TIDAK di-snapshot (sengaja)
- `/etc/letsencrypt` (sertifikat TLS)
- `/etc/xray/certs` (private key)
- File berisi password/token

## ⚠️ Perhatian
`etc/xray/config.json` memuat **UUID akun client** (id/password, contoh `59db97c2-…`, `1418f2ed-…`). Bukan private key, tapi kalau repo publik, pertimbangkan di-sanitize atau jadikan repo privat.
