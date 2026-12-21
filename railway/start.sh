#!/bin/bash
# Railway start script untuk tunnel SSH:
#   :80   sshws non-TLS   (ws  -> sshd 2222)
#   :8443 sshws TLS       (wss -> sshd 2222)
#   :443  TLS langsung    (pengganti stunnel)
#
# Dipanggil sebagai Railway Start Command. Sengaja dibuat FAIL-SAFE:
# kalau download gagal, sshd tetap dijalankan biar admin SSH gak ke-lockout.
#
# URL file ini di GitHub:
#   https://raw.githubusercontent.com/ahmadjagur46-beep/jagurvpn/main/railway/start.sh

REPO="https://raw.githubusercontent.com/ahmadjagur46-beep/jagurvpn/main/railway"
LOG=/var/log/start.log
mkdir -p /opt /etc/ssl/vpn

say() { echo "[$(date -u +%FT%TZ)] $*"; echo "[$(date -u +%FT%TZ)] $*" >> "$LOG"; }

say "start.sh begin on $(hostname)"

# 0. Pastikan openssh-server + tools ada (image Railway = ubuntu:22.04 polos)
if [ ! -x /usr/sbin/sshd ]; then
  say "installing openssh-server..."
  apt-get update -qq >/dev/null 2>&1
  DEBIAN_FRONTEND=noninteractive apt-get install -y -qq openssh-server >/dev/null 2>&1
  say "openssh-server installed: $(ls -la /usr/sbin/sshd 2>&1)"
fi
mkdir -p /run/sshd

# 1. Ambil ws-ssh.py (retry 3x, tulis .new lalu mv -> hindari ETXTBSY)
for i in 1 2 3; do
  if command -v python3 >/dev/null 2>&1; then
    python3 - <<'PY' && break
import urllib.request, sys
url = "https://raw.githubusercontent.com/ahmadjagur46-beep/jagurvpn/main/railway/ws-ssh.py"
try:
    data = urllib.request.urlopen(url, timeout=20).read()
    if len(data) > 500:
        open("/opt/ws-ssh.py.new", "wb").write(data)
        sys.exit(0)
except Exception as e:
    print("download err:", e)
sys.exit(1)
PY
  elif command -v wget >/dev/null 2>&1; then
    wget -q -T 20 -O /opt/ws-ssh.py.new "$REPO/ws-ssh.py" && [ -s /opt/ws-ssh.py.new ] && break
  elif command -v curl >/dev/null 2>&1; then
    curl -fsS -m 20 -o /opt/ws-ssh.py.new "$REPO/ws-ssh.py" && [ -s /opt/ws-ssh.py.new ] && break
  fi
  say "download ws-ssh.py attempt $i failed"
  sleep 3
done

if [ -s /opt/ws-ssh.py.new ]; then
  mv -f /opt/ws-ssh.py.new /opt/ws-ssh.py
  chmod +x /opt/ws-ssh.py
  say "ws-ssh.py ready"
else
  say "ws-ssh.py NOT downloaded - skip ws services"
fi

# 2. Cert TLS self-signed (10 tahun)
if [ ! -f /etc/ssl/vpn/cert.pem ] || [ ! -f /etc/ssl/vpn/key.pem ]; then
  openssl req -x509 -newkey rsa:2048 -nodes \
    -keyout /etc/ssl/vpn/key.pem -out /etc/ssl/vpn/cert.pem \
    -days 3650 -subj "/CN=railway-vpn" 2>/dev/null
  chmod 600 /etc/ssl/vpn/key.pem
  say "tls cert generated"
fi

# 3. Start service (matikan instance lama dulu)
pkill -f "ws-ssh.py -p 80 " 2>/dev/null
pkill -f "ws-ssh.py -p 8443 " 2>/dev/null
pkill -f "ws-ssh.py -p 443 " 2>/dev/null
sleep 1

if [ -f /opt/ws-ssh.py ]; then
  nohup python3 /opt/ws-ssh.py -p 80   --target 127.0.0.1:2222 >> /var/log/ws80.log  2>&1 &
  nohup python3 /opt/ws-ssh.py -p 8443 --tls --target 127.0.0.1:2222 >> /var/log/ws8443.log 2>&1 &
  nohup python3 /opt/ws-ssh.py -p 443  --tls --no-ws --target 127.0.0.1:2222 >> /var/log/ws443.log 2>&1 &
  sleep 1
fi
say "ws procs: $(ps -eo args | grep -c '^python3 /opt/ws-ssh.py')"

# 4. sshd di foreground -> jadi PID 1, container tetap hidup & SSH admin selalu jalan
say "exec sshd"
exec /usr/sbin/sshd -D -p 2222 -o PermitRootLogin=yes -o PasswordAuthentication=yes
