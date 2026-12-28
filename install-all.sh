#!/bin/bash
# ============================================================
#  INSTALL ALL-IN-ONE : JAGUR VPN TUNNEL + BOT TELEGRAM
#  Repo   : github.com/ahmadjagur46-beep/jagurvpn
#  1) jalankan installer dasar (setup.sh) - jawab pertanyaannya
#  2) pasang overlay tuning (tls-demux 443, xray 24.11.30,
#     banner, fail2ban, logclean) otomatis
#  3) pasang bot telegram dobot (opsional)
# ============================================================
set -u
cd "$(dirname "$0")"

echo "╔══════════════════════════════════════╗"
echo "║   JAGUR VPN - INSTALL ALL IN ONE     ║"
echo "║   Tunnel VPN + Bot Telegram          ║"
echo "╚══════════════════════════════════════╝"
echo
read -rp "Domain VPS (mis. vpn.jagurvpn.my.id): " DOMAIN
[ -z "$DOMAIN" ] && DOMAIN="vpn.jagurvpn.my.id"
read -rp "Email untuk sertifikat Let's Encrypt: " EMAIL
[ -z "$EMAIL" ] && EMAIL="admin@${DOMAIN#*.}"

# ---------- FASE 1: installer dasar (interaktif) ----------
echo
echo ">> [1/3] Menjalankan installer dasar jagurvpn (setup.sh)"
echo ">> Jawab pertanyaannya seperti biasa."
echo ">> PENTING: kalau ditanya REBOOT sekarang? jawab: n"
echo
bash setup.sh

# ---------- FASE 2: overlay tuning ----------
echo
echo ">> [2/3] Menerapkan overlay tuning JAGUR..."

# 2a. xray versi 24.11.30 (26+ grpc rusak)
XRAY_VER="24.11.30"
echo ">> Menurunkan xray ke ${XRAY_VER}..."
cd /tmp
wget -qO xray.zip "https://github.com/XTLS/Xray-core/releases/download/v${XRAY_VER}/Xray-linux-64.zip"
if [ -s xray.zip ]; then
  unzip -oq xray.zip xray -d /usr/local/bin-new 2>/dev/null || {
    apt-get install -y unzip >/dev/null 2>&1
    unzip -oq xray.zip xray -d /usr/local/bin-new
  }
  mv -f /usr/local/bin-new/xray /usr/local/bin/xray
  rm -rf /usr/local/bin-new xray.zip
else
  echo "[!] download xray gagal, pakai versi bawaan installer"
fi
cd "$(dirname "$0")"

# 2b. copy file overlay
cp overlay-vpn/bin/xray-run.sh     /usr/local/bin/ && chmod +x /usr/local/bin/xray-run.sh
cp overlay-vpn/bin/tls-demux.py    /usr/local/bin/ && chmod +x /usr/local/bin/tls-demux.py
cp overlay-vpn/bin/log-dedup.py    /usr/local/sbin/ && chmod +x /usr/local/sbin/log-dedup.py
cp -r overlay-vpn/systemd/xray.service.d /etc/systemd/system/ 2>/dev/null
cp overlay-vpn/systemd/tls-demux.service /etc/systemd/system/
cp overlay-vpn/systemd/ws-nontls.service /etc/systemd/system/ 2>/dev/null
cp overlay-vpn/nginx/xray.conf /etc/nginx/conf.d/xray.conf

# 2c. sertifikat -> /etc/xray/certs (biar xray bisa baca)
mkdir -p /etc/xray/certs
if [ -f "/etc/letsencrypt/live/${DOMAIN}/fullchain.pem" ]; then
  cp -f "/etc/letsencrypt/live/${DOMAIN}/fullchain.pem" /etc/xray/certs/
  cp -f "/etc/letsencrypt/live/${DOMAIN}/privkey.pem"   /etc/xray/certs/
else
  echo ">> Menerbitkan sertifikat via certbot..."
  systemctl stop nginx 2>/dev/null
  certbot certonly --standalone -d "$DOMAIN" -m "$EMAIL" --agree-tos -n 2>/dev/null \
    || certbot --nginx -d "$DOMAIN" -m "$EMAIL" --agree-tos -n 2>/dev/null
  systemctl start nginx 2>/dev/null
  [ -f "/etc/letsencrypt/live/${DOMAIN}/fullchain.pem" ] && {
    cp -f "/etc/letsencrypt/live/${DOMAIN}/fullchain.pem" /etc/xray/certs/
    cp -f "/etc/letsencrypt/live/${DOMAIN}/privkey.pem"   /etc/xray/certs/
  }
fi
chown -R root:xray /etc/xray/certs 2>/dev/null
chmod 640 /etc/xray/certs/* 2>/dev/null

# 2d. config xray: domain & cert path
cp overlay-vpn/xray/config.json /etc/xray/config.json
sed -i "s/vpn.jagurvpn.my.id/${DOMAIN}/g" /etc/xray/config.json
echo "$DOMAIN" > /etc/xray/domain
echo "$DOMAIN" > /etc/xray/dns

# 2e. tls-demux: cert path
sed -i 's#^CERT = .*#CERT = "/etc/xray/certs/fullchain.pem"#; s#^KEY = .*#KEY = "/etc/xray/certs/privkey.pem"#' /usr/local/bin/tls-demux.py

# 2f. banner dropbear
[ -f overlay-vpn/etc/banner ] && cp overlay-vpn/etc/banner /etc/dropbear/banner
grep -q "\-b /etc/dropbear/banner" /etc/default/dropbear 2>/dev/null || \
  sed -i 's|^DROPBEAR_ARGS=.*|DROPBEAR_ARGS="-b /etc/dropbear/banner"|' /etc/default/dropbear 2>/dev/null

# 2g. fail2ban
cp -r overlay-vpn/fail2ban/jail.d/* /etc/fail2ban/jail.d/ 2>/dev/null
systemctl restart fail2ban 2>/dev/null

# 2h. cron logclean + dedup
cp overlay-vpn/cron/logclean /etc/cron.d/logclean 2>/dev/null && chmod 644 /etc/cron.d/logclean

# 2i. nginx & services
nginx -t 2>/dev/null && systemctl restart nginx
systemctl daemon-reload
systemctl enable --now ws-nontls 2>/dev/null
systemctl enable --now tls-demux
systemctl restart xray

sleep 2
echo ">> Status layanan:"
for s in nginx xray tls-demux ws-nontls; do
  printf "   %-12s : %s\n" "$s" "$(systemctl is-active $s 2>/dev/null)"
done

# ---------- FASE 3: bot telegram (opsional) ----------
echo
read -rp ">> [3/3] Pasang bot telegram dobot sekarang? (y/n): " PASANGBOT
if [[ "$PASANGBOT" =~ ^[Yy] ]]; then
  apt install -y git python3-pip >/dev/null 2>&1
  rm -rf /etc/dobot
  git clone -q https://github.com/ahmadjagur46-beep/dobot.git /etc/dobot
  pip3 install --break-system-packages --ignore-installed -r /etc/dobot/requirements.txt
  read -rp "Bot Token (dari @BotFather): " bottoken
  read -rp "ID Telegram admin (angka): " admin
  cat > /etc/dobot/kyt/var.txt <<END
BOT_TOKEN = "${bottoken}"
ADMIN = "${admin}"
DOMAIN = "${DOMAIN}"
END
  cat > /etc/systemd/system/dobot.service <<END
[Unit]
Description=Dobot VPN Panel Bot
After=network.target

[Service]
WorkingDirectory=/etc/dobot
ExecStart=/usr/bin/python3 -m kyt
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
END
  rm -f /etc/dobot/*.session /etc/dobot/*.session-journal
  rm -rf /etc/dobot/kyt/modules/__pycache__
  systemctl daemon-reload
  systemctl enable --now dobot
  sleep 3
  echo "   dobot : $(systemctl is-active dobot)"
fi

echo
echo "╔══════════════════════════════════════╗"
echo "║   INSTALL SELESAI - JAGUR VPN        ║"
echo "╚══════════════════════════════════════╝"
echo " Tunnel  : SSL 443 (tls-demux) | WS 80 | SSH 109/2269"
echo " Domain  : ${DOMAIN}"
echo " Menu    : ketik 'menu' di terminal VPS"

# ---------- FASE 4: command ganti-domain ----------
install -m 755 overlay-vpn/bin/ganti-domain /usr/bin/ganti-domain
echo ">> command ganti-domain terpasang: jalankan ganti-domain domainbaru.com di terminal"

# ---------- FASE 5: SYSTEM MENU versi JAGUR ----------
[ -f /usr/bin/m-system.vendor ] || cp /usr/bin/m-system /usr/bin/m-system.vendor
install -m 755 overlay-vpn/bin/m-system /usr/bin/m-system
install -m 755 overlay-vpn/bin/ganti-domain /usr/bin/ganti-domain
echo ">> SYSTEM MENU diganti versi JAGUR (semua opsi berfungsi)"

# ---------- FASE 6: auto-heal abis reboot ----------
install -m 755 overlay-vpn/bin/jagur-bootcheck.sh /usr/local/bin/
cp -f overlay-vpn/systemd/jagur-bootcheck.service /etc/systemd/system/
cat > /etc/tmpfiles.d/stunnel4.conf <<E2
d /run/stunnel4 0755 root root -
E2
systemd-tmpfiles --create /etc/tmpfiles.d/stunnel4.conf
systemctl daemon-reload; systemctl enable jagur-bootcheck stunnel-jagur tls-demux ws-nontls >/dev/null 2>&1
echo ">> auto-heal pasca-reboot terpasang"
