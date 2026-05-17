#!/bin/bash
# ============================================================
#  ZiVPN Uninstaller - Penghapus Layanan ZiVPN
#  Modifikasi : PowerMX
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

clear
echo -e "${RED}──────────────────────────────────────────${RESET}"
echo -e "${CYAN}         ZIVPN UNINSTALLER                ${RESET}"
echo -e "${RED}──────────────────────────────────────────${RESET}"
echo -e "${YELLOW}[INFO] Memulai proses penghapusan ZiVPN...${RESET}"
echo ""

# ============================================================
# [2] HENTIKAN & NONAKTIFKAN SERVICE
# ============================================================
echo -e "${CYAN}[INFO] Menghentikan layanan ZiVPN...${RESET}"
systemctl stop zivpn.service 2>/dev/null
systemctl stop zivpn_backfill.service 2>/dev/null

echo -e "${CYAN}[INFO] Menonaktifkan layanan ZiVPN dari autostart...${RESET}"
systemctl disable zivpn.service 2>/dev/null
systemctl disable zivpn_backfill.service 2>/dev/null

# ============================================================
# [3] HAPUS FILE SERVICE SYSTEMD
# ============================================================
echo -e "${CYAN}[INFO] Menghapus file layanan systemd...${RESET}"
rm -f /etc/systemd/system/zivpn.service
rm -f /etc/systemd/system/zivpn_backfill.service
systemctl daemon-reload 2>/dev/null

# ============================================================
# [4] PAKSA HENTIKAN PROSES (jika masih berjalan)
# ============================================================
echo -e "${CYAN}[INFO] Memastikan semua proses ZiVPN dihentikan...${RESET}"
killall zivpn 2>/dev/null

# ============================================================
# [5] HAPUS FILE & DIREKTORI ZIVPN
# ============================================================
echo -e "${CYAN}[INFO] Menghapus file konfigurasi dan binary...${RESET}"
rm -rf /etc/zivpn
rm -f /usr/local/bin/zivpn

# ============================================================
# [6] VERIFIKASI PROSES
# ============================================================
echo ""
echo -e "${CYAN}[INFO] Memeriksa sisa proses ZiVPN...${RESET}"
if pgrep "zivpn" >/dev/null; then
    echo -e "${RED}[PERINGATAN] Proses ZiVPN masih berjalan!${RESET}"
else
    echo -e "${GREEN}[OK] Semua proses ZiVPN telah dihentikan.${RESET}"
fi

# ============================================================
# [7] VERIFIKASI FILE
# ============================================================
echo -e "${CYAN}[INFO] Memeriksa sisa file ZiVPN...${RESET}"
if [[ -e "/usr/local/bin/zivpn" ]]; then
    echo -e "${RED}[PERINGATAN] File binary masih tersisa. Coba hapus manual:${RESET}"
    echo -e "${YELLOW}  rm -f /usr/local/bin/zivpn${RESET}"
else
    echo -e "${GREEN}[OK] Semua file ZiVPN berhasil dihapus.${RESET}"
fi

# ============================================================
# [8] BERSIHKAN CACHE & SWAP
# ============================================================
echo ""
echo -e "${CYAN}[INFO] Membersihkan cache memori dan swap...${RESET}"
echo 3 > /proc/sys/vm/drop_caches
sysctl -w vm.drop_caches=3 >/dev/null 2>&1
swapoff -a && swapon -a
echo -e "${GREEN}[OK] Cache dan swap berhasil dibersihkan.${RESET}"

# ============================================================
# [9] SELESAI
# ============================================================
echo ""
echo -e "${RED}──────────────────────────────────────────${RESET}"
echo -e "${GREEN}   ZIVPN BERHASIL DIHAPUS DARI SERVER!    ${RESET}"
echo -e "${RED}──────────────────────────────────────────${RESET}"
