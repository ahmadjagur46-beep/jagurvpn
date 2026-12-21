#!/bin/bash
# bootstrap-railway.sh
# Satu script buat nyalain semua service VPN eksperimen di Railway.
# Container Railway ephemeral (filesystem reset tiap restart), jadi script ini
# mendownload apa yang diperlukan dari GitHub dan menyalakan semuanya.
# Aman dijalankan berulang (idempotent).
#
# Cara pakai: jadi Start Command Railway, mis.
#   bash <(wget -qO- https://raw.githubusercontent.com/ahmadjagur46-beep/jagurvpn/main/railway/bootstrap-railway.sh)
# atau simpan sebagai /opt/bootstrap.sh lalu jalanin saat start.

set -u
REPO="https://raw.githubusercontent.com/ahmadjagur46-beep/jagurvpn/main/railway"
LOG="/var/log/bootstrap-railway.log"
mkdir -p /etc/ssl/vpn

echo "[$(date)] bootstrap start" >> "$LOG"

# 1. Ambil ws-ssh.py (download ke temp lalu mv — kalau langsung tulis ke file
#    yang lagi di-execute, Linux nolak dengan ETXTBSY)
mkdir -p /opt
wget -qO /opt/ws-ssh.py.new "$REPO/ws-ssh.py" && mv -f /opt/ws-ssh.py.new /opt/ws-ssh.py || echo "gagal download ws-ssh.py" >> "$LOG"
chmod +x /opt/ws-ssh.py 2>/dev/null

# 2. Cert TLS (self-signed, 10 tahun)
if [ ! -f /etc/ssl/vpn/cert.pem ] || [ ! -f /etc/ssl/vpn/key.pem ]; then
  openssl req -x509 -newkey rsa:2048 -nodes \
    -keyout /etc/ssl/vpn/key.pem -out /etc/ssl/vpn/cert.pem \
    -days 3650 -subj "/CN=sakura.proxy.rlwy.net" 2>/dev/null
  chmod 600 /etc/ssl/vpn/key.pem
fi

# 3. Matikan instance lama (biar gak dobel)
pkill -f "ws-ssh.py -p 80 " 2>/dev/null
pkill -f "ws-ssh.py -p 8443 " 2>/dev/null
pkill -f "ws-ssh.py -p 443 " 2>/dev/null
sleep 1

# 4. Start service:
#    - 80    : sshws non-TLS   (ws  -> sshd 2222)
#    - 8443  : sshws TLS       (wss -> sshd 2222)
#    - 443   : TLS langsung    (pengganti stunnel)
nohup python3 /opt/ws-ssh.py -p 80   --target 127.0.0.1:2222 >> /var/log/ws80.log 2>&1 &
nohup python3 /opt/ws-ssh.py -p 8443 --tls --target 127.0.0.1:2222 >> /var/log/ws8443.log 2>&1 &
nohup python3 /opt/ws-ssh.py -p 443  --tls --no-ws --target 127.0.0.1:2222 >> /var/log/ws443.log 2>&1 &
sleep 1

echo "[$(date)] bootstrap done: $(ps aux | grep -c 'ws-ssh.py')" >> "$LOG"
