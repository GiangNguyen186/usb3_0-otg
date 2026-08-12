#!/bin/sh
# install_gadget_serial_autostart.sh - i.MX8MP FRDM
# Gom 3 buoc thu cong trong docs/01-device-mode-g-serial-com7.md
# thanh 1 script chay 1 lan duy nhat. Chay tu terminal DEBUG UART.

set -e
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

echo "=== Buoc 1: Khai bao module tu nap ==="
cp "$SCRIPT_DIR/systemd/g_serial.conf" /etc/modules-load.d/g_serial.conf

echo "=== Buoc 2: Cai systemd service ==="
cp "$SCRIPT_DIR/systemd/load-g-serial.service" /etc/systemd/system/load-g-serial.service

echo "=== Buoc 3: Kich hoat cac service ==="
systemctl daemon-reload
systemctl enable load-g-serial.service
systemctl enable serial-getty@ttyGS0.service

echo ""
echo "Xong. Reboot de kiem tra:"
echo "  reboot"
echo "Sau khi boot xong (~10-15s), mo COM7 tren laptop, nhan Enter -> phai thay login prompt."
