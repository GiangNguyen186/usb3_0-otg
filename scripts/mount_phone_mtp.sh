#!/bin/sh
# mount_phone_mtp.sh - i.MX8MP FRDM
#
# Dung khi: BOARD lam Host, DIEN THOAI lam Device - duyet file tren
# phone tu phia board qua MTP (khong phai Mass Storage - Android hien
# dai gan nhu da bo Mass Storage, dung MTP la chinh).
#
# YEU CAU TRUOC KHI CHAY (bat buoc, script khong tu cai duoc):
#   opkg install libmtp simple-mtpfs
#   (neu chua co trong package feed, phai them vao IMAGE_INSTALL cua
#   image recipe Yocto va build lai - xem ghi chu trong chat)
#
# YEU CAU PHIA DIEN THOAI (thao tac tay, khong tu dong hoa duoc):
#   Android mac dinh la "Charging only" khi cam vao 1 thiet bi la -
#   phai vuot thanh thong bao tren phone, chon "File Transfer" / "MTP"
#   THI moi thay duoc thiet bi o buoc duoi.

set -e

MOUNT_POINT="/mnt/phone_mtp"

if ! command -v simple-mtpfs >/dev/null 2>&1; then
	echo "LOI: chua cai simple-mtpfs. Chay: opkg install libmtp simple-mtpfs" >&2
	exit 1
fi

echo "=== 1. Ep board thanh Host qua port_type ==="
if [ -f /sys/class/typec/port0/port_type ]; then
	echo source > /sys/class/typec/port0/port_type
fi

echo "=== 2. Kiem tra da thay thiet bi MTP chua ==="
sleep 1
if ! lsusb | grep -qi -E "android|mtp"; then
	echo "CANH BAO: chua thay thiet bi MTP trong lsusb." >&2
	echo "-> Kiem tra da chon 'File Transfer'/'MTP' trong thong bao USB tren phone chua." >&2
	lsusb
fi

echo "=== 3. Mount qua FUSE ==="
mkdir -p "$MOUNT_POINT"
simple-mtpfs "$MOUNT_POINT"

echo ""
echo "Da mount tai $MOUNT_POINT (neu khong loi gi phia tren)."
echo "Duyet: ls $MOUNT_POINT"
echo "Copy vao: cp <file> $MOUNT_POINT/<thu_muc_tren_phone>/"
echo ""
echo "GO MOUNT khi xong (bat buoc truoc khi rut cap):"
echo "  fusermount -u $MOUNT_POINT"
