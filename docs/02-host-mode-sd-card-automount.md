# BÁO CÁO KỸ THUẬT: KẾT NỐI USB OTG, AUTO-MOUNT VÀ KIỂM TRA HỆ THỐNG LƯU TRỮ TRÊN BO MẠCH I.MX8MP LPDDR4 FRDM

> **Kịch bản: Board = Host, đầu đọc thẻ SD = Device.** Không xung đột với `g_serial`/Chế độ
> TĨNH (`docs/01`) vì ở vai trò Host, DWC3 hoạt động như xHCI host controller — không đụng tới
> UDC/gadget framework. Xung đột UDC chỉ phát sinh khi board ở vai trò Device với gadget
> ConfigFS — xem `docs/04`.

## 1. Tổng Quan Môi Trường Thử Nghiệm

- **Bo mạch thử nghiệm:** NXP i.MX8M Plus LPDDR4 FRDM (`imx8mp-lpddr4-frdm`)
    
      
    
- **Hệ điều hành:** Yocto Linux (Kernel version 6.6)
    
      
    
- **Mục tiêu:**
    
      
    1. Xác nhận khả năng nhận diện và tự động gắn (_auto-mount_) thẻ nhớ SD thông qua đầu đọc USB cắm vào cổng USB OTG (Type-C).
        
          
        
    2. Kiểm tra nội dung phân vùng bằng lệnh `ls`.
        
          
        
    3. Kiểm tra chế độ dữ liệu (_Data Role_) và nguồn điện (_Power Role_) hiện tại của giao tiếp USB OTG.
        
          
        
    4. Phân tích trạng thái bus lưu trữ MMC/eMMC tích hợp trên bo mạch.
        
          
        

## 2. Kết Quả Nhận Diện & Tự Động Mount (USB Mass Storage)

### 2.1 Nhật ký Kernel (`dmesg`) khi cắm thiết bị USB

Khi cắm đầu đọc thẻ nhớ USB vào cổng Type-C, bộ điều khiển `xHCI` đã phát hiện và đăng ký thiết bị ngoại vi thành công:

  

Plaintext

```
[ 228.727717] usb 3-1: new high-speed USB device number 2 using xhci-hcd
[ 228.882376] usb-storage 3-1:1.0: USB Mass Storage device detected
[ 229.911172] sd 0:0:0:0: [sda] 15593472 512-byte logical blocks: (7.98 GB/7.44 GiB)
[ 229.938233]  sda: sda1 sda2
```

- **Kết quả:** Hệ thống nhận diện thiết bị dưới dạng **SCSI Direct-Access Device** với tên ổ đĩa `/dev/sda` (Dung lượng: 7.44 GiB) gồm 2 phân vùng `sda1` và `sda2`.
    
      
    

### 2.2 Điểm Mount tự động (`lsblk`)

Dịch vụ tự động quản lý thiết bị trên Linux (`udev` / `udisks`) đã tạo các điểm mount tại `/run/media/`:

  

|**Tên thiết bị**|**Phân vùng**|**Kích thước**|**Hệ điều hành / Định dạng**|**Đường dẫn Mount tự động (MOUNTPOINTS)**|
|---|---|---|---|---|
|`/dev/sda`|`sda1`|83.2M|FAT32 (Phân vùng Boot)|`/run/media/boot-sda1`|
|`/dev/sda`|`sda2`|3.6G|EXT4 (Phân vùng RootFS)|`/run/media/root-sda2`|

## 3. Duyệt Nội Dung Dữ Liệu Trên Thẻ Nhớ (`ls -la`)

Kiểm tra thư mục `/run/media/boot-sda1` cho thấy phân vùng Boot chứa đầy đủ các file khởi động cần thiết cho bo mạch:

  

Bash

```
root@imx8mp-lpddr4-frdm:~# ls -la /run/media/boot-sda1 | tail -30
```

### Các tệp tin quan trọng ghi nhận được:

1. **Linux Kernel Image:**
    
      
    - `Image` (35,633,664 bytes) — Bản nạp Nhân Linux.
        
          
        
2. **Device Tree Binaries (`.dtb`):**
    
      
    - `imx8mp-frdm.dtb` — File cấu hình phần cứng mặc định.
        
          
        
    - `imx8mp-frdm-rpmsg.dtb` — File cấu hình kích hoạt giao tiếp RPMsg giữa Cortex-A53 và Cortex-M7.
        
          
        
3. **Firmware Zephyr / Cortex-M7:**
    
      
    - `zephyr.bin` (19,656 bytes) — Bản nạp RTOS Zephyr chạy trên lõi Cortex-M7.
        
          
        
    - Các bản demo M7 chính thức từ NXP: `imx8mp_m7_TCM_hello_world.bin`, `imx8mp_m7_TCM_rpmsg_lite_pingpong_rtos_linux_remote.bin`, v.v.
        
          
        
4. **Tệp khôi phục hệ thống tập tin (`FSCK*.REC`):**
    
      
    - Xuất hiện chuỗi file `FSCK0222.REC` $\rightarrow$ `FSCK0232.REC`. Đây là bằng chứng cho thấy trong các lần rút USB trước đó **chưa thực hiện lệnh `umount`**, dẫn đến việc tiện ích `fsck` phải tự động sửa lỗi khôi phục các cluster bị đứt gãy.
        
          
        

## 4. Kiểm Tra Chế Độ Hoạt Động Của Cổng USB OTG (Type-C)

Kiểm tra thông số cấu hình phần cứng qua lớp giao diện `sysfs` của trình quản lý Type-C (TCPM):

  

### 4.1 Kiểm tra Vai trò Dữ liệu (Data Role)

Bash

```
root@imx8mp-lpddr4-frdm:~# cat /sys/class/typec/port0/data_role
[host] device
```

- **Kết quả:** Cổng Type-C đang hoạt động ở chế độ **`Host`** (cho phép đọc dữ liệu từ các thiết bị ngoại vi như USB/Đầu đọc thẻ).
    
      
    

### 4.2 Kiểm tra Vai trò Nguồn điện (Power Role)

Bash

```
root@imx8mp-lpddr4-frdm:~# cat /sys/class/typec/port0/power_role
[source] sink
```

- **Kết quả:** Cổng Type-C đang hoạt động ở chế độ **`Source`** (đóng vai trò cấp nguồn VBUS 5V cho đầu đọc thẻ nhớ cắm ngoài).
    
      
    

### 4.3 Trạng thái USB Gadget Driver

Bash

```
root@imx8mp-lpddr4-frdm:~# dmesg | grep -E -i "typec|dwc3|gadget" | tail -n 20
[  225.764738] g_serial gadget.0: Gadget Serial v2.4
[  225.769498] g_serial gadget.0: g_serial ready
```

- **Nhận xét:** Hệ thống đã đăng ký sẵn driver `g_serial`. Khi người dùng chuyển đổi cáp nối sang Laptop và cấu hình cổng về `device` mode, bo mạch sẽ lập tức đóng vai trò cổng nối tiếp USB (Serial Gadget).
    
      
    

## 5. Phân Tích Các Bộ Điều Khiển Lưu Trữ MMC / eMMC Onboard

Dựa trên lệnh `lsblk` và nhật ký `dmesg`, hệ thống quản lý 3 bộ điều khiển MMC/SDHCI riêng biệt:

  

Plaintext

```
[ 1.440039] mmc2: SDHCI controller on 30b60000.mmc -> eMMC onboard (29.1 GiB)
[ 2.644265] mmc1: SDHCI controller on 30b50000.mmc -> Khe cắm thẻ SD vật lý trên bo
[ 2.767726] mmc0: SDHCI controller on 30b40000.mmc -> Module không dây SDIO (IW612 Wi-Fi/BT)
```

1. **`mmc2` (`/dev/mmcblk2`):**
    
      
    - Bộ nhớ eMMC tích hợp trên bo mạch (Dung lượng 29.1 GiB), hoạt động ở tốc độ cao `HS400 Enhanced strobe`.
        
          
        
    - Phân vùng `mmcblk2p2` đang giữ vai trò là hệ thống tập tin gốc **RootFS (`/`)** của Linux.
        
          
        
2. **`mmc1`:** Khe cắm thẻ nhớ SD trực tiếp trên bo (đang trống).
    
      
    
3. **`mmc0`:** Giao tiếp SDIO kết nối tới chip không dây Wi-Fi/Bluetooth.
    
      
    

## 6. Kết Luận & Khuyến Nghị

1. **Khả năng kết nối:** Cổng USB OTG Type-C trên bo mạch i.MX8MP LPDDR4 FRDM hoạt động hoàn hảo ở chế độ Host (cấp nguồn và nhận diện USB Mass Storage tốc độ cao).
    
      
    
2. **Quy trình dữ liệu:** Hệ thống tự động mount thành công các phân vùng Boot (`FAT32`) và RootFS (`EXT4`) từ USB vào thư mục `/run/media/`.
    
      
    
3. **Khuyến nghị vận hành:**
    
      
    - Xuất hiện nhiều tệp `.REC` trên phân vùng `sda1` cho thấy tình trạng rút USB đột ngột khi chưa xả bộ nhớ đệm.
        
          
        
    - **Bắt buộc** gõ lệnh `umount /run/media/boot-sda1` trước khi ngắt kết nối USB vật lý để bảo toàn dữ liệu file firmware và Kernel Image.