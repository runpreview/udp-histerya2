#!/bin/bash
# ============================================================
#  ZiVPN JSON Config Manager (Auth Config Mode) - Enhanced
#  ID: PowerMX | Rewritten by: Senior IT Engineer
#  Version: 2.0
# ============================================================

# --- KONFIGURASI ---
CONFIG_FILE="/etc/zivpn/config.json"
BIN_PATH="/usr/local/bin/zivpn"
BACKUP_DIR="/etc/zivpn/backups"

# --- COLORS ---
RED='\033[1;31m'
GREEN='\033[1;32m'
YELLOW='\033[1;33m'
CYAN='\033[1;36m'
WHITE='\033[1;37m'
RESET='\033[0m'

# ============================================================
# [1] ROOT CHECK — Harus dijalankan sebagai root
# ============================================================
if [[ $EUID -ne 0 ]]; then
    echo -e "${RED}[ERROR] Script harus dijalankan sebagai root!${RESET}"
    echo -e "${YELLOW}Gunakan: sudo bash $0${RESET}"
    exit 1
fi

# ============================================================
# [2] CEK DEPENDENSI
# ============================================================
for dep in jq curl; do
    if ! command -v "$dep" &>/dev/null; then
        echo -e "${YELLOW}[INFO] Menginstall dependensi: $dep...${RESET}"
        apt-get update -y && apt-get install -y "$dep"
    fi
done

# ============================================================
# [3] AMBIL IP — Dengan fallback & timeout
# ============================================================
IP=$(curl -s4 --max-time 5 icanhazip.com 2>/dev/null \
  || curl -s4 --max-time 5 ifconfig.me 2>/dev/null \
  || echo "N/A")

# ============================================================
# [4] FUNGSI UTILITAS
# ============================================================

# Validasi config file: exist + valid JSON + ada .auth.config
function validate_config() {
    if [[ ! -f "$CONFIG_FILE" ]]; then
        echo -e "${RED}[ERROR] Config file tidak ditemukan: $CONFIG_FILE${RESET}"
        return 1
    fi
    if ! jq empty "$CONFIG_FILE" 2>/dev/null; then
        echo -e "${RED}[ERROR] Config file corrupt / bukan valid JSON!${RESET}"
        return 1
    fi
    if ! jq -e '.auth.config' "$CONFIG_FILE" >/dev/null 2>&1; then
        echo -e "${RED}[ERROR] Key '.auth.config' tidak ditemukan di config!${RESET}"
        return 1
    fi
    return 0
}

# Backup config sebelum modifikasi
function backup_config() {
    mkdir -p "$BACKUP_DIR"
    local timestamp
    timestamp=$(date +"%Y%m%d_%H%M%S")
    cp "$CONFIG_FILE" "${BACKUP_DIR}/config_${timestamp}.bak"
    ls -t "${BACKUP_DIR}"/config_*.bak 2>/dev/null | tail -n +6 | xargs rm -f
}

# Tulis config dengan validasi hasil & rollback jika gagal
function safe_write_config() {
    local jq_filter="$1"
    local jq_args=("${@:2}")

    backup_config

    jq "${jq_args[@]}" "$jq_filter" "$CONFIG_FILE" > "${CONFIG_FILE}.tmp" 2>/dev/null

    if ! jq empty "${CONFIG_FILE}.tmp" 2>/dev/null; then
        echo -e "${RED}[ERROR] Hasil modifikasi tidak valid. Rollback...${RESET}"
        rm -f "${CONFIG_FILE}.tmp"
        return 1
    fi

    mv "${CONFIG_FILE}.tmp" "$CONFIG_FILE"
    return 0
}

# ============================================================
# [5] MANAJEMEN SERVICE
# ============================================================
function manage_service() {
    local action="$1"
    echo -e "${YELLOW}Melakukan: $action zivpn...${RESET}"
    if systemctl "$action" zivpn 2>/dev/null; then
        echo -e "${GREEN}Layanan zivpn berhasil di-${action}!${RESET}"
    else
        echo -e "${RED}[ERROR] Gagal melakukan $action pada zivpn. Cek: journalctl -xe${RESET}"
    fi
    sleep 2
}

# ============================================================
# [6] INSTALL ZIVPN
# ============================================================
function install_zivpn() {
    bash <(curl -fsSL https://raw.githubusercontent.com/runpreview/udp-histerya2/main/amd64.sh)
}

# ============================================================
# [7] UNINSTALL ZIVPN
# ============================================================
function uninstall_zivpn() {
    clear
    echo -e "${RED}──────────────────────────────────────────${RESET}"
    echo -e "${CYAN}          HAPUS LAYANAN ZIVPN             ${RESET}"
    echo -e "${RED}──────────────────────────────────────────${RESET}"
    echo -e "${YELLOW}[PERINGATAN] Tindakan ini akan menghapus${RESET}"
    echo -e "${YELLOW}semua file, konfigurasi & layanan ZiVPN!${RESET}"
    echo -e "${RED}──────────────────────────────────────────${RESET}"
    read -rp " Ketik 'ya' untuk konfirmasi uninstall: " konfirmasi

    if [[ "$konfirmasi" != "ya" ]]; then
        echo -e "${YELLOW}[INFO] Uninstall dibatalkan.${RESET}"
        sleep 2
        return
    fi

    echo -e "${CYAN}[INFO] Menjalankan proses uninstall...${RESET}"
    bash <(curl -fsSL https://raw.githubusercontent.com/runpreview/udp-histerya2/main/uninstall.sh)
}

# ============================================================
# [8] TAMBAH PASSWORD
# ============================================================
function add_auth_config() {
    clear
    echo -e "${RED}──────────────────────────────────────────${RESET}"
    echo -e "${CYAN}        TAMBAH PASSWORD AUTH CONFIG       ${RESET}"
    echo -e "${RED}──────────────────────────────────────────${RESET}"

    validate_config || { read -p "Tekan Enter..."; return; }

    read -rp " Masukkan Password Baru : " new_pass

    if [[ -z "$new_pass" ]]; then
        echo -e "${RED}[ERROR] Password tidak boleh kosong!${RESET}"
        read -p "Tekan Enter..."; return
    fi

    if safe_write_config \
        '.auth.config = (.auth.config + [$p] | unique)' \
        --arg p "$new_pass"; then
        echo -e "${GREEN}Sukses! Password berhasil ditambahkan.${RESET}"
        systemctl restart zivpn 2>/dev/null
    else
        echo -e "${RED}[ERROR] Gagal menambahkan password. Config tidak diubah.${RESET}"
    fi

    read -p "Tekan Enter..."
}

# ============================================================
# [9] LIHAT SEMUA PASSWORD
# ============================================================
function list_auth_config() {
    clear
    echo -e "${RED}──────────────────────────────────────────${RESET}"
    echo -e "${CYAN}         DAFTAR PASSWORD AUTH CONFIG      ${RESET}"
    echo -e "${RED}──────────────────────────────────────────${RESET}"

    validate_config || { read -p "Tekan Enter..."; return; }

    local count
    count=$(jq '.auth.config | length' "$CONFIG_FILE")

    if [[ "$count" -eq 0 ]]; then
        echo -e "${YELLOW}Auth config masih kosong.${RESET}"
    else
        echo -e "${WHITE}Daftar Password (Total: $count):${RESET}"
        echo ""
        jq -r '.auth.config[]' "$CONFIG_FILE" | nl -s ". "
    fi

    echo -e "${RED}──────────────────────────────────────────${RESET}"
    read -p "Tekan Enter..."
}

# ============================================================
# [10] HAPUS PASSWORD
# ============================================================
function delete_auth_config() {
    clear
    echo -e "${RED}──────────────────────────────────────────${RESET}"
    echo -e "${CYAN}          HAPUS PASSWORD AUTH CONFIG      ${RESET}"
    echo -e "${RED}──────────────────────────────────────────${RESET}"

    validate_config || { read -p "Tekan Enter..."; return; }

    local total
    total=$(jq '.auth.config | length' "$CONFIG_FILE")

    if [[ "$total" -eq 0 ]]; then
        echo -e "${YELLOW}Auth config masih kosong. Tidak ada yang bisa dihapus.${RESET}"
        echo -e "${RED}──────────────────────────────────────────${RESET}"
        read -p "Tekan Enter..."; return
    fi

    echo -e "${WHITE}Daftar Password:${RESET}"
    echo ""
    jq -r '.auth.config[]' "$CONFIG_FILE" | nl -s ". "
    echo -e "${RED}──────────────────────────────────────────${RESET}"

    read -rp " Pilih nomor yang ingin dihapus (1-$total) / 0 untuk batal: " del_num

    if [[ "$del_num" == "0" ]]; then
        return
    fi

    if ! [[ "$del_num" =~ ^[0-9]+$ ]] || \
       [[ "$del_num" -lt 1 ]] || \
       [[ "$del_num" -gt "$total" ]]; then
        echo -e "${RED}[ERROR] Nomor tidak valid!${RESET}"
        read -p "Tekan Enter..."; return
    fi

    local index=$(( del_num - 1 ))
    local del_pass
    del_pass=$(jq -r ".auth.config[$index]" "$CONFIG_FILE")

    if safe_write_config "del(.auth.config[$index])"; then
        echo -e "${GREEN}Password '$del_pass' (Nomor $del_num) berhasil dihapus.${RESET}"
        systemctl restart zivpn 2>/dev/null
    else
        echo -e "${RED}[ERROR] Gagal menghapus password. Config tidak diubah.${RESET}"
    fi

    echo -e "${RED}──────────────────────────────────────────${RESET}"
    read -p "Tekan Enter..."
}

# ============================================================
# [11] MENU UTAMA
# ============================================================
while true; do
    if systemctl is-active --quiet zivpn; then
        STATUS="${GREEN}● RUNNING${RESET}"
    else
        STATUS="${RED}● STOPPED${RESET}"
    fi

    clear
    echo -e "${RED}──────────────────────────────────────────${RESET}"
    echo -e "${YELLOW}   【         ${RED}ZIVPN AUTH MANAGER${YELLOW}         】${RESET}"
    echo -e "${YELLOW} IP Server :${WHITE} $IP${RESET}"
    echo -e "${YELLOW} Status    : ${STATUS}"
    echo -e "${RED}──────────────────────────────────────────${RESET}"
    echo -e "${CYAN} [1]${WHITE} TAMBAH PASSWORD${RESET}"
    echo -e "${CYAN} [2]${WHITE} LIHAT SEMUA PASSWORD${RESET}"
    echo -e "${CYAN} [3]${WHITE} HAPUS PASSWORD${RESET}"
    echo -e "${RED}──${RESET}"
    echo -e "${CYAN} [4]${WHITE} START ZIVPN${RESET}"
    echo -e "${CYAN} [5]${WHITE} STOP ZIVPN${RESET}"
    echo -e "${CYAN} [6]${WHITE} RESTART ZIVPN${RESET}"
    echo -e "${RED}──${RESET}"
    echo -e "${CYAN} [i]${WHITE} INSTALL ZIVPN${RESET}"
    echo -e "${CYAN} [u]${WHITE} UNINSTALL ZIVPN${RESET}"
    echo -e "${RED}──────────────────────────────────────────${RESET}"
    echo -e "${YELLOW} [0]${WHITE} EXIT${RESET}"
    echo -e "${RED}──────────────────────────────────────────${RESET}"
    read -rp " Pilih Opsi: " opt

    case "$opt" in
        1) add_auth_config ;;
        2) list_auth_config ;;
        3) delete_auth_config ;;
        4) manage_service "start" ;;
        5) manage_service "stop" ;;
        6) manage_service "restart" ;;
        i|I) install_zivpn ;;
        u|U) uninstall_zivpn ;;
        0) clear; exit 0 ;;
        *) continue ;;
    esac
done
