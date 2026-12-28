#!/bin/bash
# JAGUR VPN - boot health check (jalan otomatis tiap VPS nyala)
# Pastikan semua layanan tunnel hidup permanen walau habis reboot.
sleep 5

# 1. folder pid stunnel (tmpfs hilang tiap reboot)
mkdir -p /var/run/stunnel4
chmod 755 /var/run/stunnel4

# 2. tunggu network & restart semua layanan inti
systemctl restart stunnel-jagur 2>/dev/null
systemctl restart ws-nontls 2>/dev/null

# 3. pastikan tls-demux pegang port 443 (bukan nginx)
sleep 3
HOLDER=$(ss -lntp 2>/dev/null | grep ":443 " | grep -oE "nginx|tls-demux|python3" | head -1)
if [ "$HOLDER" != "python3" ] && [ "$HOLDER" != "tls-demux" ]; then
  systemctl restart tls-demux
  sleep 3
fi
if ! ss -lntp 2>/dev/null | grep -q ":443 "; then
  systemctl restart nginx
  systemctl restart tls-demux
fi

# 4. pastikan xray & bot hidup
systemctl is-active xray >/dev/null || systemctl restart xray
systemctl is-active dobot >/dev/null || systemctl restart dobot

# 5. sertifikat: salin terbaru ke /etc/xray/certs bila ada
DOMAIN=$(cat /etc/xray/domain 2>/dev/null)
if [ -n "$DOMAIN" ] && [ -f "/etc/letsencrypt/live/${DOMAIN}/fullchain.pem" ]; then
  cp -f "/etc/letsencrypt/live/${DOMAIN}/fullchain.pem" /etc/xray/certs/fullchain.pem
  cp -f "/etc/letsencrypt/live/${DOMAIN}/privkey.pem" /etc/xray/certs/privkey.pem
  chown -R root:xray /etc/xray/certs
  chmod 640 /etc/xray/certs/*
  cp -f /etc/xray/certs/fullchain.pem /etc/xray/xray.crt 2>/dev/null
  cp -f /etc/xray/certs/privkey.pem /etc/xray/xray.key 2>/dev/null
fi
exit 0
