#!/bin/sh
# setup_usb_mass_storage_gadget.sh - i.MX8MP FRDM - Che do DONG
#
# Dung khi: DIEN THOAI lam Host, BOARD lam Device (Kich ban B trong
# docs/04) - de phone tu nhan dien board nhu 1 o USB thuong, duyet/copy
# file qua file manager san co tren phone.
#
# KHAC voi setup_usb_serial_gadget_configfs_alt.sh o cho: function la
# "mass_storage" thay vi "acm" - phone se thay 1 O DIA, khong phai 1
# cong serial.
#
# BAT BUOC TRUOC KHI CHAY: neu board dang o Che do TINH (g_serial
# auto-start tu docs/01), phai chay truoc:
#   sh disable_gadget_serial_autostart.sh
# Neu bo qua, buoc bind UDC o cuoi script se bao "Device or resource
# busy" - xem nguyen nhan day du trong docs/04.
#
# VID/PID va ten gadget (g1) da duoc XAC MINH hoat dong thuc te tren
# board - xem docs/04, khong dung bo VID Linux Foundation nhu ban nhap
# truoc do nua.
#
# QUAN TRONG - AN TOAN DU LIEU:
#   Mac dinh script tao 1 FILE ANH DIA RIENG (khong dung truc tiep
#   /dev/mmcblk*) - de tranh nguy co dung 2 noi cung luc (board dang
#   mount local + phone dang mount qua USB) gay hong filesystem. Neu
#   muon chia se thu muc thuc su tren board, phai copy file vao/ra file
#   anh nay, KHONG dung truc tiep /dev/mmcblk1 khi con dang mount o local.

set -e

BACKING_FILE="/root/usb_share.img"
BACKING_SIZE_MB=1000
CONFIGFS=/sys/kernel/config
GADGET_NAME=g1
GADGET=$CONFIGFS/usb_gadget/$GADGET_NAME

echo "=== 1. Tao file anh dia (neu chua co) ==="
if [ ! -f "$BACKING_FILE" ]; then
	dd if=/dev/zero of="$BACKING_FILE" bs=1M count=$BACKING_SIZE_MB
	mkfs.vfat "$BACKING_FILE"
	echo "Da tao $BACKING_FILE (${BACKING_SIZE_MB}MB, FAT32)"
else
	echo "$BACKING_FILE da ton tai, giu nguyen du lieu cu"
fi

echo "=== 2. Mount configfs (neu chua) ==="
mountpoint -q "$CONFIGFS" || mount -t configfs none "$CONFIGFS"

echo "=== 3. Tao gadget ==="
mkdir -p "$GADGET"
cd "$GADGET"

echo 0x05c6 > idVendor
echo 0xf000 > idProduct
echo 0x0100 > bcdDevice
echo 0x0200 > bcdUSB

mkdir -p strings/0x409
echo "0123456789"     > strings/0x409/serialnumber
echo "FRDM-iMX8MPlus"  > strings/0x409/manufacturer
echo "USB Share Drive" > strings/0x409/product

echo "=== 4. Tao function mass_storage, tro vao file anh dia ==="
mkdir -p functions/mass_storage.usb0
echo 0 > functions/mass_storage.usb0/stall
echo 0 > functions/mass_storage.usb0/lun.0/cdrom
echo 0 > functions/mass_storage.usb0/lun.0/ro
echo 1 > functions/mass_storage.usb0/lun.0/removable
echo "$BACKING_FILE" > functions/mass_storage.usb0/lun.0/file

echo "=== 5. Tao configuration va gan function vao ==="
mkdir -p configs/c.1/strings/0x409
echo "Mass storage config" > configs/c.1/strings/0x409/configuration
echo 250                   > configs/c.1/MaxPower
ln -sf "$GADGET/functions/mass_storage.usb0" "$GADGET/configs/c.1/"

echo "=== 6. Ep board thanh Device qua port_type (khong can rut cam) ==="
if [ -f /sys/class/typec/port0/port_type ]; then
	echo sink > /sys/class/typec/port0/port_type
fi

echo "=== 7. Tim UDC va kich hoat ==="
UDC=$(ls /sys/class/udc 2>/dev/null | head -n1)
if [ -z "$UDC" ]; then
	echo "LOI: khong thay UDC nao trong /sys/class/udc" >&2
	exit 1
fi
echo "$UDC" > UDC

echo ""
echo "Xong. Cam cap Type-C tu board sang dien thoai - file manager tren"
echo "phone se thay 1 O DIA moi (chinh la $BACKING_FILE)."
echo ""
echo "De sua noi dung tu PHIA BOARD (khi khong cam vao phone):"
echo "  mount -o loop $BACKING_FILE /mnt && ... && umount /mnt"
echo ""
echo "GO GADGET:"
echo "  echo '' > $GADGET/UDC"
echo "  rm $GADGET/configs/c.1/mass_storage.usb0"
