#!/bin/sh
# usb_role_switch.sh - i.MX8MP FRDM - Dieu khien Host/Device qua Type-C
#
# MAC DINH dung port_type - da KIEM CHUNG thuc te voi dien thoai DRP
# that (xem docs/03-port-type-role-switching.md): ep cung loai
# cong o tang Type-C/CC thuan dien hoc, KHONG can phien Power Delivery,
# KHONG phu thuoc doi tac "hop tac". Day la co che dang tin cay nhat
# da xac nhan hoat dong, nen dung lam mac dinh.
#
# Tuy chon --soft dung preferred_role (Try.SRC/Try.SNK) - chi la thien
# huong, van di qua co che toggle Rp/Rd nen co yeu to ngau nhien neu
# doi tac cung la DRP manh. Giu lai de doi chieu/thu nghiem, KHONG
# khuyen nghi lam mac dinh nua.
#
# Luu y ve --soft: phai chay TRUOC khi cam day/thiet bi, roi moi cam
# vao - neu da cam san moi doi preferred_role co the khong co hieu luc
# ngay, phai rut ra cam lai de nego lai tu dau.

set -e

PORT=/sys/class/typec/port0
MODE="port_type"

if [ "$1" = "--soft" ]; then
	MODE="preferred_role"
	shift
fi

ROLE="$1"

if [ -z "$ROLE" ] || { [ "$ROLE" != "host" ] && [ "$ROLE" != "device" ]; }; then
	echo "Dung: $0 [--soft] host|device" >&2
	echo "  (mac dinh dung port_type - ep cung, da kiem chung)" >&2
	echo "  --soft: dung preferred_role - chi thien huong, can cam lai day" >&2
	exit 1
fi

if [ ! -d "$PORT" ]; then
	echo "LOI: khong thay $PORT" >&2
	echo "-> Kiem tra dmesg | grep -i ptn5110 xem TCPC da duoc nhan dien chua." >&2
	exit 1
fi

echo "=== Trang thai truoc khi doi ==="
echo "data_role hien tai: $(cat $PORT/data_role 2>/dev/null || echo 'chua co partner')"
echo "port_type hien tai: $(cat $PORT/port_type 2>/dev/null || echo 'khong doc duoc')"

if [ "$MODE" = "port_type" ]; then
	if [ "$ROLE" = "host" ]; then
		echo "=== EP CUNG port_type = source (Host) ==="
		echo source > "$PORT/port_type"
	else
		echo "=== EP CUNG port_type = sink (Device) ==="
		echo sink > "$PORT/port_type"
	fi
	echo ""
	echo "Da doi xong - lenh nay dong bo (block cho toi khi hoan tat)."
	cat "$PORT/data_role" 2>/dev/null || true
	echo ""
	echo "De tra ve DRP linh hoat (toggle tu do nhu ban dau):"
	echo "  echo dual > $PORT/port_type"
else
	if [ "$ROLE" = "host" ]; then
		echo "=== Thien huong HOST (Try.SRC) ==="
		echo source > "$PORT/preferred_role"
	else
		echo "=== Thien huong DEVICE (Try.SNK) ==="
		echo sink > "$PORT/preferred_role"
	fi
	echo ""
	echo "Da dat preferred_role = $ROLE."
	echo "Neu CHUA cam day: cam vao bay gio, vai tro se ap dung tu dau."
	echo "Neu DA cam day: co the phai rut ra cam lai moi co hieu luc."
fi
