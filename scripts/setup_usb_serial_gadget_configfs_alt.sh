#!/bin/sh
# setup_usb_serial_gadget_configfs_alt.sh - i.MX8MP FRDM
#
# LUU Y QUAN TRONG: devicetree (usb3_otg_typec.dtsi) chi BAT phan cung
# controller DWC3 o che do OTG - no chua tao ra "serial" nao ca. Muon
# co giao tiep serial that su, can mot USB Gadget Function (ACM = CDC
# Abstract Control Model, tuc "virtual COM port"). Script nay dung
# ConfigFS - co che chuan, khong can build lai kernel neu kernel da
# bat san CONFIG_USB_CONFIGFS + CONFIG_USB_CONFIGFS_ACM.
#
# KIEM TRA TRUOC KHI CHAY (bat buoc):
#   zcat /proc/config.gz 2>/dev/null | grep CONFIG_USB_CONFIGFS_ACM
#   (neu khong ra "=y" hoac "=m", kernel chua bat gadget ACM - phai
#   bat trong menuconfig va build lai kernel truoc, script nay se
#   khong hoat dong)

set -e

CONFIGFS=/sys/kernel/config
GADGET_NAME=g_serial
GADGET=$CONFIGFS/usb_gadget/$GADGET_NAME

echo "=== 1. Mount configfs (neu chua) ==="
mountpoint -q "$CONFIGFS" || mount -t configfs none "$CONFIGFS"

echo "=== 2. Tao gadget ==="
mkdir -p "$GADGET"
cd "$GADGET"

# VID/PID mac dinh cua Linux Foundation danh cho gadget composite -
# dung de TEST. Neu can VID/PID rieng cho san pham, xin cap qua
# usb.org va thay o day.
echo 0x1d6b > idVendor
echo 0x0104 > idProduct
echo 0x0100 > bcdDevice
echo 0x0200 > bcdUSB

mkdir -p strings/0x409
echo "0123456789"        > strings/0x409/serialnumber
echo "FRDM-iMX8MPlus"    > strings/0x409/manufacturer
echo "USB Serial Gadget" > strings/0x409/product

echo "=== 3. Tao function ACM (virtual COM port) ==="
mkdir -p functions/acm.usb0

echo "=== 4. Tao configuration va gan function vao ==="
mkdir -p configs/c.1/strings/0x409
echo "ACM config" > configs/c.1/strings/0x409/configuration
echo 250          > configs/c.1/MaxPower
ln -sf "$GADGET/functions/acm.usb0" "$GADGET/configs/c.1/"

echo "=== 5. Tim UDC (USB Device Controller) that su tren board ==="
UDC=$(ls /sys/class/udc 2>/dev/null | head -n1)
if [ -z "$UDC" ]; then
	echo "LOI: khong thay UDC nao trong /sys/class/udc" >&2
	echo "-> DWC3 co the chua o che do device/otg, hoac driver chua load." >&2
	exit 1
fi
echo "Dung UDC: $UDC"

echo "=== 6. Kich hoat gadget (gan vao UDC) ==="
echo "$UDC" > UDC

echo ""
echo "Xong. Kiem tra cong serial phia board:"
echo "  ls /dev/ttyGS*        # thuong la /dev/ttyGS0"
echo ""
echo "Phia may tinh host cam vao cong USB3.0 OTG se thay 1 COM port ao"
echo "moi hien len (Linux: /dev/ttyACM0, Windows: COMxx trong Device Manager)."
echo ""
echo "Test nhanh 2 chieu (chay tren board):"
echo "  echo 'hello tu board' > /dev/ttyGS0"
echo "  cat /dev/ttyGS0   # doc du lieu host gui xuong"
echo ""
echo "GO GADGET (khi can go / doi lai cau hinh khac):"
echo "  echo '' > $GADGET/UDC"
echo "  rm $GADGET/configs/c.1/acm.usb0"
echo "  rmdir $GADGET/configs/c.1/strings/0x409 $GADGET/configs/c.1"
echo "  rmdir $GADGET/functions/acm.usb0"
echo "  rmdir $GADGET/strings/0x409"
echo "  rmdir $GADGET"
