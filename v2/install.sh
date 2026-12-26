#!/bin/bash
# =============================================================
#  JAGURVPN V2 — Post-setup overlay
#  Jalankan SETELAH setup.sh selesai, SETELAH DNS sudah diarahkan
#  ke IP VPS ini. Semua config = persis VPS produksi 43.156.140.230.
#
#  Pakai: bash v2/install.sh
# =============================================================
set -e
DOMAIN="vpn.jagurvpn.my.id"
DIR="$(cd "$(dirname "$0")" && pwd)"
F="$DIR/files"

echo "[1/9] Salin config overlay ke system..."
cp -a "$F/usr/local/bin/." /usr/local/bin/
chmod +x /usr/local/bin/tls-demux.py /usr/local/bin/ws-proxy3.py /usr/local/bin/xray-run.sh
cp -a "$F/etc/." /etc/

echo "[2/9] Pastikan paket pendukung..."
export DEBIAN_FRONTEND=noninteractive
apt-get install -y -qq nginx fail2ban stunnel4 python3 curl nc openssl >/dev/null 2>&1 || true

echo "[3/9] Samakan config xray menu <-> runtime..."
mkdir -p /etc/xray /usr/local/etc/xray /etc/xray/certs
[ -f /etc/xray/config.json ] || cp /usr/local/etc/xray/config.json /etc/xray/config.json
chmod g+w /usr/local/etc/xray/config.json

echo "[4/9] Sertifikat SSL $DOMAIN (butuh DNS sudah mengarah ke IP ini)..."
if [ ! -s /etc/xray/certs/fullchain.pem ]; then
  systemctl stop nginx tls-demux 2>/dev/null || true
  apt-get install -y -qq certbot >/dev/null 2>&1 || true
  certbot certonly --standalone -d "$DOMAIN" --non-interactive --agree-tos -m admin@$DOMAIN || {
    echo "!! certbot gagal — pastikan DNS $DOMAIN sudah mengarah ke IP VPS ini, lalu jalankan ulang install.sh"; exit 1; }
  cp -L /etc/letsencrypt/live/$DOMAIN/fullchain.pem /etc/xray/certs/
  cp -L /etc/letsencrypt/live/$DOMAIN/privkey.pem /etc/xray/certs/
  chown -R root:xray /etc/xray/certs 2>/dev/null || chmod 644 /etc/xray/certs/*
fi
sed -i "s#/etc/letsencrypt/live/$DOMAIN/#/etc/xray/certs/#g" /etc/nginx/conf.d/xray.conf 2>/dev/null || true

echo "[5/9] Pasang unit systemd..."
systemctl daemon-reload
for u in tls-demux ws-nontls ws-stunnel ws-ovpn stunnel-jagur limitvless limitvmess limittrojan limitshadowsocks; do
  [ -f /etc/systemd/system/$u.service ] && systemctl enable $u 2>/dev/null || true
done

echo "[6/9] Nginx: port 18443 plain + 18444 ssl (gRPC)..."
nginx -t 2>/dev/null || true
systemctl enable nginx 2>/dev/null || true

echo "[7/9] Banner + dropbear..."
grep -q "DROPBEAR_EXTRA_ARGS" /etc/default/dropbear || echo 'DROPBEAR_EXTRA_ARGS="-b /etc/dropbear/banner"' >> /etc/default/dropbear

echo "[8/9] Fail2ban hardening..."
systemctl enable fail2ban 2>/dev/null || true

echo "[9/9] Restart semua layanan..."
systemctl restart xray tls-demux ws-nontls ws-stunnel ws-ovpn stunnel-jagur dropbear nginx fail2ban 2>/dev/null || true
sleep 2

echo ""
echo "=== STATUS ==="
for u in xray tls-demux ws-nontls ws-stunnel ws-ovpn stunnel-jagur dropbear nginx fail2ban; do
  printf "%-16s %s\n" "$u" "$(systemctl is-active $u 2>/dev/null)"
done
echo ""
echo "CEK CEPAT:"
printf "SSH raw 443 : "; (printf "SSH-2.0-test\r\n"; sleep 1) | timeout 3 nc 127.0.0.1 443 2>/dev/null | head -c 21; echo ""
printf "Banner file : "; head -c 30 /etc/dropbear/banner | tr -d '\n'; echo ""
echo ""
echo "SELESAI! Jalankan 'menu' untuk bikin akun. Jangan lupa:"
echo " - ubah DNS A record $DOMAIN -> IP VPS ini SEBELUM install"
echo " - jangan jalankan setup.sh dua kali"
