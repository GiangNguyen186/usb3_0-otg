Thiết lập và kiểm thử cổng USB 3.0 OTG (Type-C) trên board **NXP i.MX8M Plus LPDDR4 FRDM** hoạt động đủ 4 kịch bản: Board là Device cho Laptop (COM7), Board là Host cho đầu đọc thẻ SD, Board là Host cho điện thoại (MTP), và Board là Device cho điện thoại (Mass Storage).

## ĐỌC TRƯỚC KHI DÙNG — Quyết định kiến trúc quan trọng nhất

Có **1 xung đột cốt lõi** giữa 2 nhóm tính năng trong repo này, bắt buộc phải hiểu trước khi chạy bất kỳ script nào:

> **`g_serial` (module driver cũ, dùng cho COM7) và Gadget ConfigFS (dùng cho Mass Storage/ACM động) tranh giành CÙNG MỘT UDC vật lý.** Nếu `scripts/install_gadget_serial_autostart.sh` đã chạy (biến `g_serial` thành auto-load mỗi lần boot), UDC sẽ **luôn bị `g_serial` giữ trước** — mọi lệnh bind gadget ConfigFS sau đó (`setup_usb_mass_storage_gadget.sh`, `setup_usb_serial_gadget_configfs_alt.sh`) sẽ báo `Device or resource busy`, và lệnh gỡ (`modprobe -r g_serial`) có thể **treo ở trạng thái D-state** nếu gỡ không đúng lúc/đúng thứ tự. Đây chính là nguyên nhân gốc của toàn bộ các lần treo lệnh đã gặp trong quá trình phát triển repo này — xem phân tích đầy đủ tại `docs/04`.

**Chọn 1 trong 2 chế độ vận hành — đừng trộn lẫn:**

||Chế độ TĨNH (COM7 luôn sẵn sàng)|Chế độ ĐỘNG (đổi vai trò tuỳ lúc)|
|---|---|---|
|Phù hợp khi|Chỉ cần board làm cổng debug/serial cố định cho laptop|Cần đổi qua lại Host/Device/Mass Storage/ACM|
|Script cài đặt|`install_gadget_serial_autostart.sh`|**Không** chạy script trên, hoặc chạy `disable_gadget_serial_autostart.sh` trước nếu đã lỡ cài|
|Dùng được `usb_role_switch.sh`?|Đổi được `port_type` nhưng gadget vẫn luôn là `g_serial`|Có — kèm `setup_usb_mass_storage_gadget.sh`/`mount_phone_mtp.sh`|
|Tài liệu|`docs/01`|`docs/03` + `docs/04`|

## Cấu trúc repo

```
usb3_0-otg/
├── README.md                                       <- file nay
├── devicetree/
│   ├── README.md                                    Huong dan build/ap overlay (khong dung vao source NXP)
│   ├── imx8mp-frdm-usb-otg-drp-overlay.dts           Overlay DRP day du (PTN5110 + Type-C, khuyen nghi mac dinh)
│   └── imx8mp-frdm-usb-otg-force-peripheral.dts      Phuong an du phong: ep cung Device-only
├── docs/
│   ├── 01-device-mode-g-serial-com7.md               Che do TINH: g_serial/COM7 - setup + troubleshooting
│   ├── 02-host-mode-sd-card-automount.md             Board = Host, doc the SD qua dau doc USB, auto-mount
│   ├── 03-port-type-role-switching.md                Co che port_type - ep Host/Device khong can PD, test voi dien thoai DRP
│   └── 04-mass-storage-gadget-and-udc-conflict.md     Che do DONG: Board = Device cho dien thoai (Mass Storage) +
│                                                        xung dot UDC voi g_serial + quy trinh truyen file day du
└── scripts/
    ├── usb_role_switch.sh                            Ep Host/Device qua port_type (mac dinh) + --soft (preferred_role)
    ├── install_gadget_serial_autostart.sh             Bat che do TINH (COM7 auto-start moi lan boot)
    ├── disable_gadget_serial_autostart.sh              Tat che do TINH - BAT BUOC truoc khi dung che do DONG
    ├── setup_usb_mass_storage_gadget.sh                Che do DONG: tao gadget Mass Storage (Board = Device cho dien thoai)
    ├── mount_phone_mtp.sh                              Che do DONG: mount dien thoai qua MTP (Board = Host cho dien thoai)
    ├── setup_usb_serial_gadget_configfs_alt.sh          Phuong an thay the ACM qua ConfigFS (doi chieu, khong bat buoc)
    └── systemd/
        ├── g_serial.conf                              /etc/modules-load.d/g_serial.conf
        └── load-g-serial.service                       /etc/systemd/system/load-g-serial.service
```

> File `disable_gadget_serial_autostart.sh` là **file mới**, chưa tồn tại ở phiên bản trước — bổ sung để giải quyết đúng xung đột UDC nêu trên, sẽ tạo khi bạn yêu cầu.

## Kết quả đã xác nhận (tổng hợp toàn bộ 4 kịch bản)

|Kịch bản|Ai là Host|data_role board|Cơ chế xác nhận|Ghi chú|
|---|---|---|---|---|
|Board ↔ Laptop (cáp USB-C↔USB-A)|Laptop|`host [device]`|Điện trở 56kΩ trong cáp legacy|Cố định, không đổi được bằng software — xem `docs/01`|
|Board ↔ Đầu đọc thẻ SD (Type-C↔Type-C)|Board|`[host] device`|Board tự nhận Rp|Tự động, không cần ép — xem `docs/02`|
|Board ↔ Điện thoại, ép `port_type=source`|Board|`[host] device`|Ép thủ công qua `port_type`|Đã kiểm chứng thật với Xiaomi Redmi Note 14 5G — xem `docs/03`|
|Board ↔ Điện thoại, ép `port_type=sink`|Điện thoại|`host [device]`|Ép thủ công qua `port_type`|Cần bật OTG trên điện thoại TRƯỚC khi cắm (HyperOS mặc định tắt) + gỡ `g_serial` trước — xem `docs/04`|

> `port_type` là cơ chế đáng tin cậy nhất đã kiểm chứng để ép vai trò Host/Device — không cần phiên Power Delivery, không phụ thuộc đối tác hợp tác (khác với `data_role`/`power_role`, đã thất bại thật khi thử với laptop — xem `docs/03`).

## Bắt đầu nhanh — theo đúng bảng quyết định ở trên

**Chế độ TĨNH (chỉ cần COM7):**

```bash
sh scripts/install_gadget_serial_autostart.sh
reboot
```

**Chế độ ĐỘNG (cần đổi vai trò):**

```bash
# Neu truoc do da lo cai che do TINH, go truoc:
sh scripts/disable_gadget_serial_autostart.sh

# Ap dung overlay theo devicetree/README.md, roi:
./scripts/usb_role_switch.sh host    # hoac device
```

## Giới hạn quan trọng cần biết trước khi dùng

- **Cáp USB-C→USB-A vào laptop luôn cố định là Device** — điện trở legacy-cable 56kΩ trong đầu cắm quyết định việc này, không phải phần mềm. Xem `docs/01`.
- **Live role-swap qua `data_role`/`power_role` chỉ hoạt động nếu có phiên USB Power Delivery** — hầu hết laptop thường + cáp thường không có. Dùng `port_type` thay thế — xem `docs/03`.
- **`g_serial` auto-start và Gadget ConfigFS không dùng chung được** — xem mục "Quyết định kiến trúc" ở đầu file này và `docs/04`.
- **HyperOS (Xiaomi) mặc định tắt OTG** và tự tắt lại sau 10 phút không dùng — phải bật trong Cài đặt thêm → OTG TRƯỚC khi cắm dây, không thể bật khi dây đã cắm sẵn. Xem `docs/04`.
- Overlay yêu cầu DTB gốc được biên dịch với `-@` (symbols) — xem điều kiện tiên quyết trong `devicetree/README.md`.

## Yêu cầu

- Board: NXP i.MX8M Plus LPDDR4 FRDM (FRDM-IMX8MPLUS)
- OS: NXP i.MX Release Distro 6.6-scarthgap (Yocto)
- Kernel đã bật: `CONFIG_TYPEC=y`, `CONFIG_TYPEC_TCPM=y`, `CONFIG_TYPEC_TCPCI=y`, `CONFIG_USB_ROLE_SWITCH=y`, `CONFIG_USB_GADGET`, `CONFIG_USB_CONFIGFS`, driver `g_serial`