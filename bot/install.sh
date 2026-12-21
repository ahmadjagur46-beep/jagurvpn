#!/bin/bash
clear
apt update -y && apt upgrade -y
apt install python3 python3-pip git -y
apt-get install libjpeg-dev zlib1g-dev -y

if [ ! -d "/etc/dobot" ]; then
  git clone https://github.com/ahmadjagur46-beep/dobot.git /etc/dobot
fi
cd /etc/dobot
pip3 install -r requirements.txt

clear
read -e -p "[*] Input Bot Token (dari @BotFather): " bottoken
read -e -p "[*] Input ID Telegram admin (angka): " admin
read -e -p "[*] Input Domain VPS: " domain

cat > /etc/dobot/kyt/var.txt <<END
BOT_TOKEN = "${bottoken}"
ADMIN = "${admin}"
DOMAIN = "${domain}"
END

cat > /etc/systemd/system/dobot.service <<END
[Unit]
Description=Dobot VPN Panel Bot
After=network.target

[Service]
WorkingDirectory=/etc/dobot
ExecStart=/usr/bin/python3 -m kyt
Restart=always

[Install]
WantedBy=multi-user.target
END

systemctl daemon-reload
systemctl enable dobot
systemctl restart dobot

echo -e "Sukses install bot. Cek status: systemctl status dobot"
