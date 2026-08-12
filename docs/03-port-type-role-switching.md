# BÁO CÁO THỬ NGHIỆM: Điều khiển chế độ USB Type-C và đánh giá máy trạng thái (TCPM) trên bo mạch i.MX8MP

**Thiết bị thử nghiệm:**
- **Bo mạch chính:** NXP i.MX8MP (Nền tảng `imx8mp-lpddr4-frdm`, Linux Kernel)
- **Thiết bị ngoại vi:** Điện thoại Android (Xiaomi Redmi Note 14 5G)
- **Kết nối:** Cáp Type-C → Type-C

## 1. Mục đích thử nghiệm

- Kiểm tra khả năng can thiệp và chuyển đổi vai trò USB (Host / Device) của bo mạch i.MX8MP thông qua giao diện `sysfs` (`/sys/class/typec/port0/port_type`).
- Xác minh phản ứng của máy trạng thái quản lý Type-C (TCPM Driver) và bộ điều khiển USB (`dwc3`) trong các kịch bản kết nối thực tế với thiết bị hỗ trợ OTG.

> **Vì sao dùng `port_type` chứ không phải `preferred_role` hay `data_role`:** `data_role`/`power_role` yêu cầu một phiên USB Power Delivery đã thiết lập giữa 2 đầu (xem thất bại thực tế với laptop trong `docs/02`). `preferred_role` chỉ là thiên hướng (bias), vẫn đi qua cơ chế toggle Rp/Rd nên có yếu tố ngẫu nhiên khi đối tác cũng là DRP. `port_type` ép cứng loại cổng ở tầng Type-C/CC thuần điện học — không cần phiên PD, không phụ thuộc đối tác hợp tác. Đây là kết quả thử nghiệm xác nhận thực tế cho lựa chọn này.

## 2. Nhật ký & Kết quả thử nghiệm

### Kịch bản 1: Cấu hình bo mạch làm Host (`Source`) khi điện thoại đã bật OTG

**Trình tự thực hiện:**
1. Bật chủ động tính năng OTG trên điện thoại (để gạt điện thoại về trạng thái DRP/Source sẵn sàng).
2. Kết nối cáp C-to-C giữa điện thoại và bo mạch.
3. Ép cấu hình bo mạch thành `source` (Host/Cấp nguồn) và kiểm tra `data_role`.

**Lệnh và output thực tế:**
```
root@imx8mp-lpddr4-frdm:~# echo source > /sys/class/typec/port0/port_type
root@imx8mp-lpddr4-frdm:~# cat /sys/class/typec/port0/data_role
[host] device
```
**Trạng thái ghi nhận:** `data_role` lật sang `[host]` thành công.

### Kịch bản 2: Cấu hình bo mạch làm Device (`Sink`) khi gỡ kết nối

**Trình tự thực hiện:**
1. Rút cáp USB Type-C khỏi điện thoại (ngắt kết nối vật lý).
2. Ép cấu hình bo mạch thành `sink` (Device/Nhận nguồn) và kiểm tra `data_role`.

**Lệnh và output thực tế:**
```
root@imx8mp-lpddr4-frdm:~# echo sink > /sys/class/typec/port0/port_type
root@imx8mp-lpddr4-frdm:~# cat /sys/class/typec/port0/data_role
host [device]
```
**Trạng thái ghi nhận:** `data_role` lật sang `[device]` thành công.

## 3. Phân tích nguyên lý kỹ thuật

| Kịch bản | Cơ chế phần cứng (CC Pin) | Diễn biến của TCPM & Kernel |
|---|---|---|
| **Kịch bản 1** (`echo source`) | Chip PTN5110 đóng điện trở Rp kéo lên nguồn 3.3V, bật nguồn VBUS = 5V ra cổng C. | Điện thoại nhận diện điện trở Rp từ bo mạch và nhường vai trò, đưa Rd xuống Đất. Quá trình bắt cặp `Attached.SRC` thành công → Driver `dwc3` kích hoạt bộ điều khiển `xhci-hcd` → `data_role` báo `[host]`. |
| **Kịch bản 2** (`echo sink`) | Chip PTN5110 ngắt Rp, gỡ VBUS, đóng điện trở Rd = 5.1kΩ xuống Đất. | Việc rút cáp làm hở mạch CC. Khi ghi `sink`, TCPM đưa máy trạng thái về `Unattached.SNK`. Vì cấu hình cứng bắt buộc chỉ làm Sink, driver USB chuyển mặc định bộ điều khiển `dwc3` sang mode Device/Gadget → `data_role` báo `[device]`. |

## 4. Kết luận

1. **Tính chính xác của driver:** Giao diện `sysfs` của USB Type-C Class trên bo mạch i.MX8MP hoạt động ổn định. Việc ghi thông số vào file `port_type` can thiệp trực tiếp và chính xác vào chip quản lý PTN5110.
2. **Khả năng chuyển đổi vai trò:** Bo mạch có khả năng chủ động chuyển đổi linh hoạt giữa hai vai trò Host và Device khi có sự phối hợp đúng quy trình về mặt phần cứng (đảo điện trở Rp/Rd) và trạng thái kết nối cáp.
3. **So với thử nghiệm trước (`docs/02`, đầu đọc thẻ SD):** kết quả nhất quán — `port_type` là cơ chế đáng tin cậy nhất đã kiểm chứng cho việc ép vai trò Host/Device trên board này, không phụ thuộc loại đối tác (điện thoại DRP hay thiết bị sink thuần).

## 5. Khuyến nghị thực thi

Xem `scripts/usb_role_switch.sh` (đã cập nhật dùng `port_type` làm cơ chế mặc định thay cho `preferred_role`) để tự động hoá 2 lệnh trên thay vì gõ tay.
