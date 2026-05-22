#!/bin/bash
# ============================================================
#  ZiVPN UDP Module Installer - AMD x64
#  Pembuat Asli : arfa
#  Dimodifikasi : runpreview
#  Versi        : 1.4.9
# ============================================================

# --- Warna ---
RED='\033[1;31m'
GREEN='\033[1;32m'
YELLOW='\033[1;33m'
CYAN='\033[1;36m'
WHITE='\033[1;37m'
RESET='\033[0m'

# ============================================================
# [1] CEK ROOT
# ============================================================
if [[ $EUID -ne 0 ]]; then
    echo -e "${RED}[ERROR] Script harus dijalankan sebagai root!${RESET}"
    echo -e "${YELLOW}Gunakan: sudo bash $0${RESET}"
    exit 1
fi

# ============================================================
# [2] UPDATE & UPGRADE SERVER
# ============================================================
echo -e "${CYAN}[INFO] Memperbarui paket server...${RESET}"
apt-get update -y && apt-get upgrade -y
echo -e "${GREEN}[OK] Server berhasil diperbarui.${RESET}"

# ============================================================
# [3] HENTIKAN SERVICE LAMA (jika ada)
# ============================================================
echo -e "${CYAN}[INFO] Menghentikan layanan ZiVPN lama (jika berjalan)...${RESET}"
systemctl stop zivpn.service 2>/dev/null
echo -e "${GREEN}[OK] Layanan lama dihentikan.${RESET}"

# ============================================================
# [4] UNDUH BINARY ZIVPN
# ============================================================
echo -e "${CYAN}[INFO] Mengunduh binary ZiVPN UDP...${RESET}"
if wget -q "https://github.com/zahidbd2/udp-zivpn/releases/download/udp-zivpn_1.4.9/udp-zivpn-linux-amd64" \
    -O /usr/local/bin/zivpn; then
    chmod +x /usr/local/bin/zivpn
    echo -e "${GREEN}[OK] Binary ZiVPN berhasil diunduh.${RESET}"
else
    echo -e "${RED}[ERROR] Gagal mengunduh binary ZiVPN. Periksa koneksi internet!${RESET}"
    exit 1
fi

# ============================================================
# [5] BUAT DIREKTORI & UNDUH CONFIG
# ============================================================
echo -e "${CYAN}[INFO] Membuat direktori konfigurasi...${RESET}"
mkdir -p /etc/zivpn
mkdir -p /etc/zivpn/backups

echo -e "${CYAN}[INFO] Mengunduh file konfigurasi default...${RESET}"
if wget -q "https://raw.githubusercontent.com/runpreview/udp-histerya2/main/config.json" \
    -O /etc/zivpn/config.json; then
    echo -e "${GREEN}[OK] File konfigurasi berhasil diunduh.${RESET}"
else
    echo -e "${RED}[ERROR] Gagal mengunduh file konfigurasi!${RESET}"
    exit 1
fi

# ============================================================
# [6] BUAT SERTIFIKAT SSL (Self-Signed)
# ============================================================
echo -e "${CYAN}[INFO] Membuat sertifikat SSL self-signed...${RESET}"
openssl req -new -newkey rsa:4096 -days 365 -nodes -x509 \
    -subj "/C=US/ST=California/L=Los Angeles/O=Example Corp/OU=IT Department/CN=zivpn" \
    -keyout "/etc/zivpn/zivpn.key" \
    -out "/etc/zivpn/zivpn.crt" 2>/dev/null

if [[ -f /etc/zivpn/zivpn.key && -f /etc/zivpn/zivpn.crt ]]; then
    echo -e "${GREEN}[OK] Sertifikat SSL berhasil dibuat.${RESET}"
else
    echo -e "${RED}[ERROR] Gagal membuat sertifikat SSL!${RESET}"
    exit 1
fi

# ============================================================
# [7] OPTIMALKAN BUFFER JARINGAN
# ============================================================
echo -e "${CYAN}[INFO] Mengoptimalkan buffer jaringan (UDP performance)...${RESET}"
sysctl -w net.core.rmem_max=16777216 >/dev/null 2>&1
sysctl -w net.core.wmem_max=16777216 >/dev/null 2>&1
# Simpan agar persisten setelah reboot
grep -qxF 'net.core.rmem_max=16777216' /etc/sysctl.conf || echo 'net.core.rmem_max=16777216' >> /etc/sysctl.conf
grep -qxF 'net.core.wmem_max=16777216' /etc/sysctl.conf || echo 'net.core.wmem_max=16777216' >> /etc/sysctl.conf
echo -e "${GREEN}[OK] Buffer jaringan berhasil dioptimalkan.${RESET}"

# ============================================================
# [8] BUAT FILE SYSTEMD SERVICE
# ============================================================
echo -e "${CYAN}[INFO] Membuat file layanan systemd...${RESET}"
cat <<EOF > /etc/systemd/system/zivpn.service
[Unit]
Description=ZiVPN - Server VPN UDP
After=network.target

[Service]
Type=simple
User=root
WorkingDirectory=/etc/zivpn
ExecStart=/usr/local/bin/zivpn server -c /etc/zivpn/config.json
Restart=always
RestartSec=3
Environment=ZIVPN_LOG_LEVEL=info
CapabilityBoundingSet=CAP_NET_ADMIN CAP_NET_BIND_SERVICE CAP_NET_RAW
AmbientCapabilities=CAP_NET_ADMIN CAP_NET_BIND_SERVICE CAP_NET_RAW
NoNewPrivileges=true

[Install]
WantedBy=multi-user.target
EOF
echo -e "${GREEN}[OK] File layanan systemd berhasil dibuat.${RESET}"

# ============================================================
# [9] INPUT PASSWORD ZIVPN
# ============================================================
echo ""
echo -e "${RED}──────────────────────────────────────────${RESET}"
echo -e "${CYAN}         KONFIGURASI PASSWORD ZIVPN       ${RESET}"
echo -e "${RED}──────────────────────────────────────────${RESET}"
echo -e "${WHITE} Masukkan password yang ingin digunakan.${RESET}"
echo -e "${YELLOW} Pisahkan beberapa password dengan koma.${RESET}"
echo -e "${YELLOW} Contoh: password1,password2,password3${RESET}"
echo -e "${YELLOW} (Tekan Enter untuk menggunakan default: 'zi')${RESET}"
echo -e "${RED}──────────────────────────────────────────${RESET}"
read -rp " Password : " input_config

if [[ -n "$input_config" ]]; then
    # Pisahkan input berdasarkan koma
    IFS=',' read -r -a config_array <<< "$input_config"

    # Hapus spasi di awal/akhir setiap elemen
    cleaned_array=()
    for item in "${config_array[@]}"; do
        trimmed="${item#"${item%%[![:space:]]*}"}"
        trimmed="${trimmed%"${trimmed##*[![:space:]]}"}"
        if [[ -n "$trimmed" ]]; then
            cleaned_array+=("$trimmed")
        fi
    done

    # Minimal harus ada 1 password valid
    if [[ ${#cleaned_array[@]} -eq 0 ]]; then
        echo -e "${YELLOW}[PERINGATAN] Tidak ada password valid. Menggunakan default 'zi'.${RESET}"
        cleaned_array=("zi")
    fi
else
    cleaned_array=("zi")
fi

# Buat string JSON array dari password yang diinput
json_array=$(printf '"%s",' "${cleaned_array[@]}" | sed 's/,$//')
new_config_str="\"config\": [${json_array}]"

# Update config.json
sed -i -E "s|\"config\": ?\[[^]]*\]|${new_config_str}|g" /etc/zivpn/config.json

echo -e "${GREEN}[OK] Password berhasil dikonfigurasi: ${cleaned_array[*]}${RESET}"

# ============================================================
# [10] AKTIFKAN & JALANKAN SERVICE
# ============================================================
echo -e "${CYAN}[INFO] Mengaktifkan dan menjalankan layanan ZiVPN...${RESET}"
systemctl daemon-reload
systemctl enable zivpn.service
systemctl start zivpn.service

# Verifikasi service berjalan
sleep 2
if systemctl is-active --quiet zivpn.service; then
    echo -e "${GREEN}[OK] Layanan ZiVPN berhasil berjalan.${RESET}"
else
    echo -e "${RED}[ERROR] Layanan ZiVPN gagal berjalan. Cek log: journalctl -xe -u zivpn${RESET}"
    exit 1
fi

# ============================================================
# [11] KONFIGURASI IPTABLES & UFW (Port Forwarding UDP)
# ============================================================
echo -e "${CYAN}[INFO] Mengkonfigurasi firewall dan port forwarding...${RESET}"

# Deteksi interface jaringan utama secara otomatis
NET_IFACE=$(ip -4 route ls | grep default | grep -Po '(?<=dev )(\S+)' | head -1)

if [[ -z "$NET_IFACE" ]]; then
    echo -e "${RED}[ERROR] Gagal mendeteksi interface jaringan! Konfigurasi iptables dilewati.${RESET}"
else
    iptables -t nat -A PREROUTING \
        -i "$NET_IFACE" \
        -p udp --dport 500:19999 \
        -j DNAT --to-destination :5667
    echo -e "${GREEN}[OK] Port forwarding UDP 500-19999 → 5667 berhasil dikonfigurasi.${RESET}"
fi

# Buka port di UFW
ufw allow 6000:19999/udp >/dev/null 2>&1
ufw allow 5667/udp >/dev/null 2>&1
echo -e "${GREEN}[OK] Port UFW berhasil dibuka.${RESET}"

# ============================================================
# [12] BERSIHKAN FILE SEMENTARA
# ============================================================
rm -f zi2.* 2>/dev/null

# ============================================================
# [13] SELESAI — TAMPILKAN RINGKASAN
# ============================================================
IP=$(curl -s4 --max-time 5 icanhazip.com 2>/dev/null \
  || curl -s4 --max-time 5 ifconfig.me 2>/dev/null \
  || echo "N/A")

echo ""
echo -e "${RED}══════════════════════════════════════════${RESET}"
echo -e "${GREEN}      ZIVPN BERHASIL DIINSTALL!           ${RESET}"
echo -e "${RED}══════════════════════════════════════════${RESET}"
echo -e "${WHITE} IP Server    :${CYAN} $IP${RESET}"
echo -e "${WHITE} Port UDP     :${CYAN} 6000 - 19999${RESET}"
echo -e "${WHITE} Port Lokal   :${CYAN} 5667${RESET}"
echo -e "${WHITE} Password     :${CYAN} ${cleaned_array[*]}${RESET}"
echo -e "${WHITE} Config File  :${CYAN} /etc/zivpn/config.json${RESET}"
echo -e "${WHITE} SSL Key      :${CYAN} /etc/zivpn/zivpn.key${RESET}"
echo -e "${WHITE} SSL Cert     :${CYAN} /etc/zivpn/zivpn.crt${RESET}"
echo -e "${RED}══════════════════════════════════════════${RESET}"
echo -e "${YELLOW} Untuk mengelola password, jalankan:${RESET}"
echo -e "${CYAN} bash zivpn-manager.sh${RESET}"
echo -e "${RED}══════════════════════════════════════════${RESET}"
