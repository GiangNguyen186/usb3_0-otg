# CẤU HÌNH USB MASS STORAGE GADGET VÀ KHẮC PHỤC XUNG ĐỘT UDC — Chế độ ĐỘNG

> **Đây là tài liệu cho Chế độ ĐỘNG.** Nếu board đang chạy Chế độ TĨNH (`docs/01`,
> `g_serial` auto-start), **bắt buộc** `sh scripts/disable_gadget_serial_autostart.sh`
> trước khi làm bất kỳ bước nào dưới đây — lý do giải thích ở Mục 1-2.

## 0. Hai kịch bản khi ghép nối với thiết bị DRP (điện thoại)

Khi board nối với 1 thiết bị Dual-Role thật (điện thoại), có 2 hướng hoàn toàn khác nhau,
đều đã kiểm thử — chọn đúng hướng theo nhu cầu:

### Kịch bản A: Board = Host, Điện thoại = Device

Board quản lý bus và cấp nguồn; điện thoại là thiết bị ngoại vi. Khi cắm cáp C-to-C, điện
thoại kích hoạt cơ chế bảo mật hệ thống, hiện menu 3 lựa chọn: **Chỉ sạc / Truyền tệp (MTP) /
Truyền ảnh (PTP)**. Cần chọn **Truyền tệp** thì board mới đọc được bộ nhớ trong điện thoại.
Phía board cần cài `libmtp` + `simple-mtpfs` để mount được (xem `scripts/mount_phone_mtp.sh`
và ép vai trò bằng `./scripts/usb_role_switch.sh host` — cơ chế `port_type` đầy đủ ở `docs/03`).

### Kịch bản B: Điện thoại = Host, Board = Device (nội dung chính của tài liệu này)

Cổng Type-C của board được cấu hình về **Sink/Device**, khoác lớp giả lập **USB Mass Storage
Gadget**. Điện thoại giữ vai Host, cấp nguồn và quản lý ổ đĩa. Điện thoại nhận diện file ảnh
đĩa của board như 1 ổ USB Flash chuẩn FAT32, hiện thông báo *"Ổ đĩa USB đã kết nối — Chạm để
ngắt kết nối an toàn"*. Đây là kịch bản dùng để truyền file `Datapath.docx` từ điện thoại vào
board, mô tả chi tiết từ Mục 3 trở đi.

## 1. Sự cố ban đầu

Khi lần đầu thử cấu hình Kịch bản B trên board đã chạy Chế độ TĨNH (`docs/01`), gặp 2 lỗi:

- Lệnh bind UDC (`echo <udc_name> > UDC`) liên tục trả về `Device or resource busy`.
- Lệnh gỡ `modprobe -r g_serial` (hoặc `rmmod g_serial`) **bị treo ở trạng thái D
  (uninitializable sleep)** — không phản hồi, kể cả `Ctrl+C` cũng không ngắt được (đặc trưng
  của D-state: chỉ ngắt được bằng tín hiệu ngắt được, mà tiến trình đang chờ ngắt phần cứng
  thì không nhận loại tín hiệu đó).

## 2. Phân tích nguyên nhân gốc rễ

1. **`g_serial` chiếm UDC độc quyền ngay từ lúc boot** — do chính cấu hình auto-start đã cài
   ở `docs/01`/`scripts/install_gadget_serial_autostart.sh` (`/etc/modules-load.d/g_serial.conf`
   + `load-g-serial.service`). Đây không phải bug — đây là **hệ quả tất yếu** của việc 2 cơ
   chế (module driver cũ `g_serial` và ConfigFS gadget mới) đều tranh giành đúng 1 UDC vật lý
   duy nhất trên board.
2. **UDC Core từ chối bind gadget thứ 2** khi đã có 1 gadget giữ trước (`UDC had already
   started`) → ConfigFS gadget mới luôn bị từ chối với `Device or resource busy`.
3. **D-state khi gỡ đột ngột**: nếu tại thời điểm gỡ, cổng đang có tín hiệu kết nối vật lý
   hoặc driver đang giữ luồng chờ ngắt từ DWC3, `rmmod`/`modprobe -r` sẽ treo vô thời hạn
   thay vì trả lỗi ngay — đây chính là lý do **luôn phải rút cáp/Eject phía đối tác trước khi
   gỡ gadget trên board**, không phải ngược lại.

## 3. Khắc phục — vô hiệu hoá Chế độ TĨNH trước khi dùng Chế độ ĐỘNG

```bash
systemctl stop load-g-serial.service
systemctl disable load-g-serial.service
rm -f /etc/modules-load.d/g_serial.conf
sed -i '/g_serial/d' /etc/modules 2>/dev/null
reboot
```
(đóng gói sẵn trong `scripts/disable_gadget_serial_autostart.sh`)

Kiểm tra sạch sau khi boot lại:
```bash
lsmod | grep g_serial                          # ky vong: khong co output
cat /sys/class/udc/*/function 2>/dev/null       # ky vong: dong trong
```

## 4. Cấu hình Mass Storage Gadget (đã kiểm chứng thực tế)

VID/PID và tên gadget dưới đây đã được xác nhận hoạt động thật trên board (khác với bản nháp
ban đầu dùng VID Linux Foundation — dùng đúng bản này):

```bash
#!/bin/sh
# 1. File anh dia ao (1GB, tao 1 lan)
if [ ! -f /root/usb_share.img ]; then
    dd if=/dev/zero of=/root/usb_share.img bs=1M count=1000
    mkfs.vfat /root/usb_share.img
fi

# 2. Ep Type-C ve Sink (Device) - dung port_type, xem docs/03
echo sink > /sys/class/typec/port0/port_type

# 3. Khoi tao gadget ConfigFS
mkdir -p /sys/kernel/config/usb_gadget/g1
cd /sys/kernel/config/usb_gadget/g1

echo 0x05c6 > idVendor
echo 0xf000 > idProduct

mkdir -p strings/0x409
echo "NXP" > strings/0x409/manufacturer
echo "iMX8MP Mass Storage" > strings/0x409/product
echo "123456789" > strings/0x409/serialnumber

mkdir -p configs/c.1/strings/0x409
echo "Conf 1" > configs/c.1/strings/0x409/configuration

mkdir -p functions/mass_storage.usb0
echo /root/usb_share.img > functions/mass_storage.usb0/lun.0/file
echo 1 > functions/mass_storage.usb0/lun.0/removable

ln -s functions/mass_storage.usb0 configs/c.1/

# 4. Bind UDC - dung ten UDC that su tren board (kiem tra bang ls /sys/class/udc/)
echo "$(ls /sys/class/udc | head -n1)" > UDC

echo "Gadget g1 bound successfully!"
```

## 5. Quy trình truyền file `Datapath.docx` từ điện thoại vào `~/transfer` (đầy đủ)

### Bước 0 — Chuẩn bị sạch (qua cổng DEBUG)

```bash
mkdir -p ~/transfer
cat /sys/class/typec/port0/port_type
ls /sys/class/udc/
```

### Bước 1 — Bật OTG trên điện thoại TRƯỚC khi cắm dây

Riêng với **HyperOS (Xiaomi)**: OTG mặc định **tắt**, và công tắc **bị khoá/mờ đi khi có bất
kỳ dây USB nào đang cắm** (kể cả dây sạc) — không thể bật sau khi đã cắm dây. Thứ tự bắt buộc:
rút hết dây → **Cài đặt → Cài đặt thêm → OTG → bật** → cắm dây trong vòng 10 phút (công tắc
tự tắt lại nếu không dùng, để tiết kiệm pin).

### Bước 2 — Chạy script gadget trên board, rồi cắm cáp

```bash
sh scripts/setup_usb_mass_storage_gadget.sh
```
Cắm Type-C↔Type-C: board → cổng USB3.0 OTG, điện thoại → cổng Type-C.

### Bước 3 — Xác nhận (qua DEBUG)

```bash
dmesg | tail -10
cat /sys/class/typec/port0/data_role     # ky vong: host [device]
```

### Bước 4 — Trên điện thoại

Mở **Files** → xuất hiện mục "Ổ đĩa USB"/"Bộ nhớ USB" → về **Bộ nhớ trong** → `Download` →
`Zalo` → Copy `Datapath.docx` → dán vào mục Ổ đĩa USB vừa hiện.

### Bước 5 — Ngắt kết nối an toàn TRÊN ĐIỆN THOẠI trước (bắt buộc)

Bấm **Eject/Ngắt kết nối an toàn** trong Files **trước khi đụng vào board** — bỏ qua bước
này là nguyên nhân trực tiếp gây treo D-state đã mô tả ở Mục 1-2.

### Bước 6 — Gỡ gadget và lấy file ra (qua DEBUG)

```bash
sync
echo '' > /sys/kernel/config/usb_gadget/g1/UDC
mkdir -p /mnt/usb_test
mount -o loop /root/usb_share.img /mnt/usb_test
ls -la /mnt/usb_test
cp /mnt/usb_test/Datapath.docx ~/transfer/
umount /mnt/usb_test
ls -la ~/transfer/
```

## 6. Bài học rút ra

- **Thứ tự tháo gỡ luôn là: đối tác Eject/rút cáp trước → board gỡ gadget sau.** Đảo ngược
  thứ tự là nguyên nhân phổ biến nhất gây treo lệnh.
- **`preferred_role`/`port_type` có thể "trôi" khỏi giá trị đã ép** sau nhiều lần cắm/rút
  thật trong 1 phiên test — luôn `cat port_type` + `ls /sys/class/udc/` xác nhận lại trạng
  thái trước khi chạy script gadget tiếp theo, đừng tin vào lần ép trước đó còn hiệu lực.
- Chế độ TĨNH và Chế độ ĐỘNG không dùng chung được trên cùng 1 lần boot — xem bảng quyết định
  ở `README.md` gốc trước khi bắt đầu bất kỳ phiên làm việc nào.
