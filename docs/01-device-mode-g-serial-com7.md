# CẤU HÌNH DEVICE TREE & THIẾT LẬP BAN ĐẦU QUA DEBUG UART (KÈM TROUBLESHOOTING)

> **Đây là tài liệu cho Chế độ TĨNH** (COM7 luôn sẵn sàng mỗi lần boot, `g_serial` auto-load).
> Nếu bạn cần đổi qua lại Host/Device/Mass Storage tuỳ lúc (Chế độ ĐỘNG), xem `docs/04` trước
> khi làm theo tài liệu này — 2 chế độ **không dùng chung được** vì cùng tranh giành 1 UDC vật lý.
>
> Mục 3 (Cấu hình Auto-Start) dưới đây có thể thực hiện nhanh bằng
> `scripts/install_gadget_serial_autostart.sh` (gộp sẵn 3 bước) thay vì gõ tay từng lệnh —
> nội dung dưới đây vẫn giữ nguyên dạng chi tiết gốc để tiện đối chiếu khi debug.

## 1. Kiểm tra Device Tree (DTS / DTB) trên Linux Runtime

Trước khi nạp Driver, hệ thống cần xác nhận file `.dtb` đang nạp lúc boot đã bật bộ điều khiển USB 3.0 OTG (`38100000.usb`).

### a. Kiểm tra thuộc tính trên Linux Runtime (sysfs)

Tại terminal Debug UART (`root@imx8mp-lpddr4-frdm:~#`), kiểm tra sự tồn tại của node USB trong Device Tree đang chạy:

Bash

```
ls /sys/firmware/devicetree/base/soc@0/usb@32f10100/usb@38100000
```

> **Kết quả đạt được:** Màn hình xuất hiện các thuộc tính như `dr_mode`, `status`, `usb-role-switch`, `snps,dis-u1-entry-quirk`, `adp-disable`... Chứng tỏ file DTB đã khai báo thành công bộ điều khiển USB.

### b. Cấu hình DTS trên Yocto Source (Phương án ép chế độ Peripheral)

Trong trường hợp IC Type-C không tự chuyển đổi vai trò, trong file `.dts` của Yocto, thuộc tính USB Controller được cấu hình ép làm USB Device:

DTS

```
&usb_dwc3_0 {
    dr_mode = "peripheral"; /* Ép cứng bộ điều khiển làm Slave/Device */
    snps,dis-u1-entry-quirk;
    snps,dis-u2-entry-quirk;
    status = "okay";
};
```

## 2. Các bước thiết lập ban đầu qua cổng Debug UART (`COM4`)

> **LƯU Ý BẮT BUỘC VỀ KẾT NỐI VẬT LÝ (CẮM ĐỒNG THỜI 2 SỢI CÁP):**
> 
> Trong suốt quá trình cấu hình, cần kết nối **đồng thời 2 sợi cáp USB** giữa Bo mạch và Laptop:
> 
> 1. **Cáp USB-UART Debug:** Cắm vào cổng Debug UART trên bo mạch $\rightarrow$ Mở Session trên MobaXterm bằng cổng **`COM4`** để truyền gõ lệnh quản trị Linux.
>     
> 2. **Cáp USB-USB OTG (Type-C):** Cắm từ cổng USB 3.0 OTG trên bo mạch sang cổng USB của Laptop $\rightarrow$ Tạo giao tiếp dữ liệu cổng **`COM7`**.
>     
> 
> **Trạng thái ban đầu:** Màn hình Session **`COM7`** trên MobaXterm lúc này sẽ **hoàn toàn đen thâu, không thể nhập hay xuất bất kỳ ký tự nào**, cho tới khi driver `g_serial` được kích hoạt thành công từ màn hình Debug UART (`COM4`).

### Thực hiện lệnh kích hoạt từ màn hình Debug UART (`COM4`):

1. **Kiểm tra bộ điều khiển USB Device (UDC):**
    
    Tại terminal `COM4`, kiểm tra xem UDC phần cứng đã xuất hiện chưa:
    
    Bash
    
    ```
    ls -la /sys/class/udc/
    ```
    
    _Kết quả xuất hiện:_ `38100000.usb` $\rightarrow$ Bộ điều khiển phần cứng USB đã sẵn sàng.
    
2. **Nạp Driver Gadget Serial (CDC-ACM):**
    
    Tại màn hình `COM4`, chạy lệnh nạp module để kích hoạt luồng truyền dữ liệu qua cáp OTG:
    
    Bash
    
    ```
    modprobe g_serial
    ```
    
    _Kernel xuất log trên `COM4`:_ `g_serial gadget.0: g_serial ready`
    
3. **Xác nhận cổng Serial ảo đã được tạo:**
    
    Bash
    
    ```
    ls -l /dev/ttyGS0
    # Trả về: crw-rw---- 1 root dialout 235, 0 /dev/ttyGS0
    ```
    
    _Lúc này, cổng `COM7` trên Laptop mới chính thức thông tuyến tín hiệu vật lý với cổng `/dev/ttyGS0` trên bo mạch._
    

## 3. Bảng tổng hợp các lỗi thực tế & Cách khắc phục (Troubleshooting)

|**STT**|**Lỗi gặp phải**|**Nguyên nhân gốc rễ (Bản chất)**|**Khắc phục dứt điểm**|
|---|---|---|---|
|**1**|`ls: cannot access '/sys/.../soc@0/usb@38100000/': No such file or directory`|Đường dẫn Device Tree trên Kernel 6.6 Yocto đặt node USB bên trong bus con `usb@32f10100`.|Dùng lệnh `find /sys/firmware/devicetree/base/ -name "*38100000*"` để định vị chính xác vị trí node.|
|**2**|`-sh: /sys/class/usb_role/.../role: Permission denied`|File sysfs của Driver đang để chế độ Read-Only do IC Type-C không bắt tay được điện áp chân CC.|Bỏ qua việc gõ `echo role` thủ công; nạp thẳng `modprobe g_serial` từ `COM4` hoặc sửa `dr_mode = "peripheral"` trong DTS.|
|**3**|MobaXterm không hiện `COM7`; lệnh `cat /sys/class/udc/38100000.usb/state` báo **`not attached`**|Sợi cáp USB Type-C đang dùng là **cáp sạc thuần túy (Charge-only)**, thiếu 2 dây dữ liệu $D+/D-$.|**Thay bằng cáp Type-C truyền dữ liệu chuẩn.** Lập tức UDC chuyển trạng thái và Windows nhận diện phần cứng.|
|**4**|Windows Device Manager thiếu mục `Ports (COM & LPT)`|Windows nhận diện được phần cứng nhưng chưa gán Driver CDC-ACM tự động.|Mở **Device Manager** $\rightarrow$ Chọn `Update Driver` cho `Gadget Serial` $\rightarrow$ Chọn thủ công `Ports (COM & LPT)` $\rightarrow$ `USB Serial Device`.|


# KIỂM THỬ TRUYỀN NHẬN DỮ LIỆU 2 CHIỀU VÀ CẤU HÌNH AUTO-START KHỞI ĐỘNG CÙNG HỆ THỐNG

## 1. Kiểm thử truyền nhận dữ liệu 2 chiều (Debug UART vs USB COM7)

Sau khi Windows nhận diện cổng **`COM7`**, tiến hành mở Session Serial mới trên MobaXterm với cấu hình chuẩn:

- **Serial Port:** `COM7`
    
- **Baud Rate:** `115200` _(Lưu ý: Với USB CDC-ACM ảo, tốc độ truyền thực tế luôn chạy theo băng thông tối đa của bus USB, Baud Rate trong MobaXterm chỉ mang tính tham số giao tiếp)._
    
- **Data Bits / Stop Bits / Parity:** `8 / 1 / None`
    

### a. Kiểm tra truyền từ Bo mạch $\rightarrow$ Laptop (`COM7`)

Tại màn hình **Debug UART**, phát tín hiệu sang cổng USB Serial ảo:

Bash

```
echo "Test hien thi tren COM7" > /dev/ttyGS0
```

> **Kết quả:** Chuỗi ký tự lập tức xuất hiện trên cửa sổ màn hình `COM7` của MobaXterm.

### b. Kiểm tra truyền từ Laptop (`COM7`) $\rightarrow$ Bo mạch

Tại màn hình **Debug UART**, bật chế độ đọc dữ liệu từ cổng:

Bash

```
cat /dev/ttyGS0
```

Sau đó click chuột sang màn hình `COM7` gõ bàn phím bất kỳ.

> **Kết quả:** Các ký tự gõ từ màn hình `COM7` lập tức hiển thị trên terminal Debug UART.

## 2. Khởi tạo Shell Terminal & Xử lý lỗi hiển thị / Job Control

### a. Sự cố ban đầu (Màn hình COM7 đen thâu, không gõ được lệnh)

- **Nguyên nhân:** Lệnh `modprobe g_serial` mới chỉ tạo ra "đường dẫn dữ liệu" `/dev/ttyGS0`, Linux Kernel chưa gán chương trình quản lý đăng nhập (`getty` / Shell) vào thiết bị này.
    

### b. Sự cố phát sinh cảnh báo IOCTL

Khi chạy `getty` thủ công đẩy ra background (`getty -L 115200 ttyGS0 vt100 &`), màn hình hiện prompt `login: root` nhưng xuất hiện cảnh báo:

Plaintext

```
-sh: cannot set terminal process group: Inappropriate ioctl for device
-sh: no job control in this shell
```

- **Nguyên nhân:** Lệnh `getty` thủ công không thiết lập đúng **Controlling Terminal (cTTY)** cho phiên làm việc, dẫn đến việc shell bị vô hiệu hóa tính năng Job Control (không dùng được phím tắt `Ctrl + C`, `Ctrl + Z`...).
    

### c. Giải pháp triệt để qua Systemd

Thay vì chạy `getty` thủ công, sử dụng service chuẩn `serial-getty` của Systemd để quản lý `ttyGS0`:

Bash

```
# 1. Dọn dẹp tiến trình getty chạy thủ công
pkill -9 getty

# 2. Khởi chạy serial-getty chuẩn Systemd
systemctl start serial-getty@ttyGS0.service
```

> **Kết quả:** Đăng nhập `root` thành công trên cổng `COM7`, không còn cảnh báo IOCTL, phím `Ctrl + C` và các lệnh quản lý tiến trình hoạt động hoàn hảo.

## 3. Cấu hình Tự động hóa (Auto-Start) khi Boot & Xử lý lỗi `MoTTY Error 2`

### a. Phân tích lỗi `MoTTY Error 2` khi Reboot

Khi khởi động lại bo mạch, MobaXterm báo lỗi:

`Unable to open connection to COM7 - Opening '\\.\COM7': Error 2: The system cannot find the file specified.`

- **Nguyên nhân:** Trên NXP Linux Yocto 6.6 (Scarthgap), Systemd không tự động nạp driver chỉ với file `/etc/modules` thông thường nếu phần cứng USB Controller cần thời gian khởi tạo muộn hơn Kernel. Khi `g_serial` không tự nạp, cổng `/dev/ttyGS0` không xuất hiện $\rightarrow$ Windows không thấy cổng `COM7`.
    

### b. Quy trình cấu hình Auto-Start dứt điểm (Chỉ thực hiện 1 lần)

Thực hiện 3 bước sau trên terminal Debug UART để đảm bảo `g_serial` và `serial-getty` luôn tự động khởi chạy đúng thứ tự ngay khi bật nguồn:

#### **Bước 1:** Khai báo file nạp module chuẩn Systemd

Bash

```
echo "g_serial" > /etc/modules-load.d/g_serial.conf
```

#### **Bước 2:** Tạo Systemd Service nạp driver đảm bảo đúng thời điểm

Tạo file dịch vụ `/etc/systemd/system/load-g-serial.service`:

Bash

```
cat << 'EOF' > /etc/systemd/system/load-g-serial.service
[Unit]
Description=Auto load USB Gadget Serial Driver
After=multi-user.target

[Service]
Type=oneshot
ExecStart=/sbin/modprobe g_serial

[Install]
WantedBy=multi-user.target
EOF
```

#### **Bước 3:** Kích hoạt các Service khởi động cùng hệ thống

Bash

```
# Nạp lại cấu hình Systemd
systemctl daemon-reload

# Bật service nạp driver g_serial
systemctl enable load-g-serial.service

# Bật service quản lý màn hình đăng nhập Login trên ttyGS0
systemctl enable serial-getty@ttyGS0.service
```

## 4. Kiểm thử tự động hóa toàn diện (Final Reboot Test)

1. Thực hiện khởi động lại toàn bộ bo mạch từ terminal:
    
    Bash
    
    ```
    reboot
    ```
    
2. Đợi bo mạch boot xong (khoảng 10-15 giây). **Không đụng vào cổng Debug UART.**
    
3. Mở Session **`COM7`** trên MobaXterm và nhấn phím **Enter**.
    

> **Kết quả thành công:** Màn hình lập tức xuất hiện giao diện đăng nhập:
> 
> Plaintext
> 
> ```
> NXP i.MX Release Distro 6.6-scarthgap imx8mp-lpddr4-frdm ttyGS0
> imx8mp-lpddr4-frdm login: root
> root@imx8mp-lpddr4-frdm:~# 
> ```
> 
> Hệ thống hoạt động hoàn toàn tự động, ổn định $100\%$ không cần can thiệp thủ công.

