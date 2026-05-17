#!/bin/bash
# ZiVPN JSON Config Manager (Auth Config Mode) - Enhanced
# ID: PowerMX
CONFIG_FILE="/etc/zivpn/config.json"
BIN_PATH="/usr/local/bin/zivpn"
# --- VALIDASI JQ ---
if ! command -v jq &> /dev/null; then
    sudo apt update -y && sudo apt install jq -y
fi
IP=$(curl -s4 icanhazip.com)
# Colors
RED='\033[1;31m'
GREEN='\033[1;32m'
YELLOW='\033[1;33m'
CYAN='\033[1;36m'
WHITE='\033[1;37m'
RESET='\033[0m'
# --- FUNGSI UTAMA ---
function install_zivpn() {
    clear
    echo -e "${CYAN}Menginstall ZiVPN...${RESET}"
    mkdir -p /etc/zivpn
    # Membuat file config default jika belum ada
    if [ ! -f "$CONFIG_FILE" ]; then
        echo '{"auth": {"config": []}}' > "$CONFIG_FILE"
    fi
    # Membuat Systemd Service
    cat <<EOF | sudo tee /etc/systemd/system/zivpn.service > /dev/null
[Unit]
Description=ZiVPN Service
After=network.target
[Service]
Type=simple
ExecStart=$BIN_PATH -config $CONFIG_FILE
Restart=on-failure
[Install]
WantedBy=multi-user.target
EOF
    systemctl daemon-reload
    echo -e "${GREEN}Instalasi Selesai! Pastikan binary zivpn ada di $BIN_PATH${RESET}"
    read -p "Tekan Enter..."
}
function manage_service() {
    action=$1
    echo -e "${YELLOW}Melakukan: $action zivpn...${RESET}"
    systemctl $action zivpn
    echo -e "${GREEN}Layanan zivpn berhasil di-$action!${RESET}"
    sleep 2
}
function add_auth_config(){
    clear
    echo -e "${RED}──────────────────────────────────────────${RESET}"
    echo -e "${CYAN}        ADD PASSWORD TO AUTH CONFIG       ${RESET}"
    echo -e "${RED}──────────────────────────────────────────${RESET}"
    read -p " Masukkan Password Baru : " new_pass
    if [[ -z "$new_pass" ]]; then
        echo -e "${RED}Password tidak boleh kosong!${RESET}"
    else
        sudo jq ".auth.config = (.auth.config + [\"$new_pass\"] | unique)" "$CONFIG_FILE" > "$CONFIG_FILE.tmp" && mv "$CONFIG_FILE.tmp" "$CONFIG_FILE"
        echo -e "${GREEN}Sukses! '$new_pass' ditambahkan.${RESET}"
        systemctl restart zivpn 2>/dev/null
    fi
    read -p "Tekan Enter..."
}
function list_auth_config(){
    clear
    echo -e "${RED}──────────────────────────────────────────${RESET}"
    echo -e "${CYAN}         LIST AUTH CONFIG PASSWORDS       ${RESET}"
    echo -e "${RED}──────────────────────────────────────────${RESET}"
    if [[ -f "$CONFIG_FILE" ]] && jq -e '.auth.config | length > 0' "$CONFIG_FILE" > /dev/null 2>&1; then
        echo -e "${WHITE}Daftar Password:${RESET}"
        jq -r '.auth.config[]' "$CONFIG_FILE" | nl -s ". "
    else
        echo -e "${YELLOW}Auth config masih kosong.${RESET}"
    fi
    echo -e "${RED}──────────────────────────────────────────${RESET}"
    read -p "Tekan Enter..."
}
function delete_auth_config(){
    clear
    echo -e "${RED}──────────────────────────────────────────${RESET}"
    echo -e "${CYAN}          DELETE FROM AUTH CONFIG         ${RESET}"
    echo -e "${RED}──────────────────────────────────────────${RESET}"
    # Cek apakah file config ada dan array tidak kosong
    if [[ -f "$CONFIG_FILE" ]] && jq -e '.auth.config | length > 0' "$CONFIG_FILE" > /dev/null 2>&1; then
        echo -e "${WHITE}Daftar Password:${RESET}"
        # Menampilkan list dengan nomor urut
        jq -r '.auth.config[]' "$CONFIG_FILE" | nl -s ". "
        echo -e "${RED}──────────────────────────────────────────${RESET}"
        # Mengambil jumlah total password
        TOTAL=$(jq '.auth.config | length' "$CONFIG_FILE")
        read -p " Pilih nomor yang ingin dihapus (1-$TOTAL) / 0 untuk batal: " del_num
        # Pilihan batal
        if [[ "$del_num" == "0" ]]; then
            return
        fi
        # Validasi input (harus angka dan sesuai range)
        if ! [[ "$del_num" =~ ^[0-9]+$ ]] || [ "$del_num" -lt 1 ] || [ "$del_num" -gt "$TOTAL" ]; then
            echo -e "${RED}Nomor tidak valid!${RESET}"
        else
            # Array jq dimulai dari 0, jadi nomor input dikurangi 1
            INDEX=$((del_num - 1))
            # Ambil nama password untuk ditampilkan di pesan sukses
            DEL_PASS=$(jq -r ".auth.config[$INDEX]" "$CONFIG_FILE")
            # Hapus item berdasarkan index-nya
            sudo jq "del(.auth.config[$INDEX])" "$CONFIG_FILE" > "$CONFIG_FILE.tmp" && mv "$CONFIG_FILE.tmp" "$CONFIG_FILE"
            echo -e "${GREEN}Password '$DEL_PASS' (Nomor $del_num) berhasil dihapus.${RESET}"
            systemctl restart zivpn 2>/dev/null
        fi
    else
        echo -e "${YELLOW}Auth config masih kosong. Tidak ada yang bisa dihapus.${RESET}"
    fi
    echo -e "${RED}──────────────────────────────────────────${RESET}"
    read -p "Tekan Enter..."
}
# --- MENU UTAMA ---
while true; do
    # Cek Status Service
    if systemctl is-active --quiet zivpn; then
        STATUS="${GREEN}RUNNING${RESET}"
    else
        STATUS="${RED}STOPPED${RESET}"
    fi
    clear
    echo -e "${RED}──────────────────────────────────────────${RESET}"
    echo -e "${YELLOW}   【         ${RED}ZIVPN AUTH MANAGER${YELLOW}
】     ${RESET}"
    echo -e "${YELLOW} IP Server :${WHITE} $IP${RESET} "
    echo -e "${YELLOW} Status    :${STATUS}${RESET} "
    echo -e "${RED}──────────────────────────────────────────${RESET}"
    echo -e "${CYAN} [1]${WHITE} TAMBAH PASSWORD${RESET}"
    echo -e "${CYAN} [2]${WHITE} LIHAT SEMUA PASSWORD${RESET}"
    echo -e "${CYAN} [3]${WHITE} HAPUS PASSWORD${RESET}"
    echo -e "${RED}──${RESET}"
    echo -e "${CYAN} [4]${WHITE} START ZIVPN${RESET}"
    echo -e "${CYAN} [5]${WHITE} STOP ZIVPN${RESET}"
    echo -e "${CYAN} [6]${WHITE} RESTART ZIVPN${RESET}"
    echo -e "${CYAN} [i]${WHITE} INSTALL SERVICE${RESET}"
    echo -e "${RED}──────────────────────────────────────────${RESET}"
    echo -e "${YELLOW} [0]${WHITE} EXIT${RESET}"
    echo -e "${RED}──────────────────────────────────────────${RESET}"
    read -p " Pilih Opsi: " opt
    case $opt in
        1) add_auth_config ;;
        2) list_auth_config ;;
        3) delete_auth_config ;;
        4) manage_service "start" ;;
        5) manage_service "stop" ;;
        6) manage_service "restart" ;;
        i|I) install_zivpn ;;
        0) clear; exit ;;
        *) continue ;;
    esac
done