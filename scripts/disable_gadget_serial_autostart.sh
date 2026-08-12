#!/bin/sh
# disable_gadget_serial_autostart.sh - i.MX8MP FRDM
# Doi xung voi install_gadget_serial_autostart.sh - tat Che do TINH
# (g_serial auto-load moi lan boot) truoc khi chuyen sang Che do DONG
# (ConfigFS gadget: Mass Storage, ACM dong...).
#
# BAT BUOC chay script nay TRUOC khi dung bat ky script nao trong nhom
# Che do DONG (setup_usb_mass_storage_gadget.sh,
# setup_usb_serial_gadget_configfs_alt.sh) neu board tung chay
# install_gadget_serial_autostart.sh truoc do - neu khong, buoc bind
# UDC se bao "Device or resource busy". Xem nguyen nhan day du va vi
# du treo D-state trong docs/04-mass-storage-gadget-and-udc-conflict.md.
#
# Chay tu terminal DEBUG UART.

set -e

echo "=== 1. Dung va tat service auto-load g_serial ==="
systemctl stop load-g-serial.service 2>/dev/null || true
systemctl disable load-g-serial.service 2>/dev/null || true

echo "=== 2. Xoa cau hinh auto-load ==="
rm -f /etc/modules-load.d/g_serial.conf
sed -i '/g_serial/d' /etc/modules 2>/dev/null || true

echo "=== 3. Go module g_serial dang chay (neu con) ==="
if lsmod | grep -q g_serial; then
	echo "Dang go g_serial - neu treo qua lau (D-state), xem docs/04" \
	     "de biet cach xu ly (thuong do con thiet bi dang giu ket noi)."
	modprobe -r g_serial
else
	echo "g_serial khong chay san - bo qua buoc nay."
fi

echo ""
echo "Xong. Kiem tra sach truoc khi dung script Che do DONG:"
echo "  lsmod | grep g_serial                       # ky vong: khong co output"
echo "  cat /sys/class/udc/*/function 2>/dev/null    # ky vong: dong trong"
echo ""
echo "Neu 2 lenh tren van con du lieu, reboot roi kiem tra lai:"
echo "  reboot"
