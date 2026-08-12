# Devicetree Overlay cho USB3 OTG Serial - i.MX8MP FRDM (khong dung vao source NXP)

## Buoc 0 - Dieu kien tien quyet: DTB goc phai co "symbols" (-@)

Day la buoc BAT BUOC va thuong bi bo sot. Neu file `imx8mp-frdm-os08a20.dtb`
NXP/Yocto dua cho ban duoc bien dich KHONG co co `-@`, overlay se khong
the resolve duoc `&usb3_phy0`, `&i2c3`... (loi luc `fdt apply`, khong
phai loi luc build overlay).

Kiem tra nhanh DTB hien tai da co symbols chua (khong can build gi ca):
```bash
fdtdump imx8mp-frdm-os08a20.dtb 2>/dev/null | grep -q "__symbols__" \
  && echo "DA CO symbols" || echo "CHUA CO symbols - can them buoc duoi"
```
(neu may khong co `fdtdump`, cai `device-tree-compiler`: `sudo apt install device-tree-compiler`)

**Neu chua co**, them vao file bbappend trong CHINH user layer cua ban
(khong dung vao recipe kernel goc cua NXP) - vi du
`meta-mylayer/recipes-kernel/linux/linux-imx_%.bbappend`:
```
inherit kernel-devicetree
KERNEL_DTC_FLAGS += "-@"
```
(mot so ban Yocto cu hon dung ten bien `DEVICETREE_FLAGS` thay vi
`KERNEL_DTC_FLAGS` - neu build khong nhan bien tren, thu doi ten.)
Day la CHI 2 dong trong layer cua ban, khong dong nao dung vao source
NXP. Build lai kernel (`bitbake virtual/kernel -c compile -f && bitbake virtual/kernel -c deploy -f`)
va kiem tra lai buoc tren.

## Buoc 1 - Bien dich overlay thanh .dtbo

```bash
dtc -@ -I dts -O dtb -o imx8mp-frdm-usb-otg-drp-overlay.dtbo imx8mp-frdm-usb-otg-drp-overlay.dts
```
Neu bao loi thieu header `dt-bindings/usb/pd.h`, tro dtc vao thu muc
include cua kernel source (thay <kernel_src> bang duong dan that):
```bash
dtc -@ -I dts -O dtb \
  -i <kernel_src>/include \
  -o imx8mp-frdm-usb-otg-drp-overlay.dtbo imx8mp-frdm-usb-otg-drp-overlay.dts
```

Chep file `.dtbo` nay len phan vung FAT32 cung cho voi `imx8mp-frdm-os08a20.dtb`.

> Neu chi can ep cung Device-only (khong can DRP), dung
> `imx8mp-frdm-usb-otg-force-peripheral.dts` thay the - bien dich va ap
> dung tuong tu, doi ten file cho khop.

## Buoc 2 - Ap overlay: thu Cach A truoc, khong duoc thi dung Cach B

### Cach A (sach nhat - chi sua file text, khong dung U-Boot env)

Kiem tra xem co file `extlinux.conf` khong (thuong o `mmc 2:1:/extlinux/extlinux.conf`
hoac tren phan vung rootfs `/boot/extlinux/extlinux.conf`):
```
u-boot=> fatls mmc 2:1 extlinux
```
Neu co, mo file do (tren Linux, hoac doc bang U-Boot `fatload` + `md`),
tim dong `FDT ...` roi them ngay ben duoi:
```
FDTOVERLAYS imx8mp-frdm-usb-serial.dtbo
```
(khong phan biet hoa/thuong: `fdtoverlays` cung duoc). Khoi dong lai -
neu U-Boot bao `Ignoring unknown command: fdtoverlays` trong log boot,
nghia la ban U-Boot NXP dang dung khong bat tinh nang nay -> chuyen
sang Cach B.

### Cach B (du phong - luon hoat dong neu U-Boot ho tro lenh `fdt`)

Them vao U-Boot env mot buoc ap overlay TRUOC khi Linux boot, tuong tu
cach minh da lam voi `bootm7` truoc do:
```
u-boot=> setenv apply_usb_overlay 'fatload mmc 2:1 ${fdtoverlay_addr_r} imx8mp-frdm-usb-otg-drp-overlay.dtbo; fdt addr ${fdt_addr_r}; fdt resize 8192; fdt apply ${fdtoverlay_addr_r}'
```
Luu y: `${fdtoverlay_addr_r}` va `${fdt_addr_r}` phai la bien co san
trong env cua ban (kieu tu `printenv fdt_addr_r`) - neu chua co, dat
tam mot dia chi DDR trong (vi du 0x46000000) cho `fdtoverlay_addr_r`.

Ghep vao dung ngay TRUOC buoc Linux thuc su boot - tuc la truoc
`distro_bootcmd`, vi luc do fdt goc da duoc distro_bootcmd load vao
`fdt_addr_r` nhung CHUA boot:
```
u-boot=> setenv olddefault "$bootcmd"
u-boot=> setenv bootcmd 'run bootm7; run apply_usb_overlay; run olddefault'
```
(neu ban da lam buoc bootm7 truoc do, chi can chen them `run apply_usb_overlay`
vao giua, khong can setenv olddefault lai tu dau).

**Rui ro can luu y**: mot so ban distro_bootcmd tu LOAD LAI fdt ngay
truoc khi boot (ghi de len ban da vua patch). Neu sau khi lam Cach B
ma thay USB OTG khong hoat dong nhung khong co loi gi hien ra, kha
nang cao la truong hop nay - luc do bat buoc phai dung Cach A hoac
sua truc tiep 1 dong trong script boot (khong con cach nao khac ma
khong dung vao logic boot).

## Buoc 3 - Kiem tra sau khi Linux boot

```bash
dmesg | grep -i "ptn5110\|dwc3\|typec"
ls /sys/class/typec/        # phai thay port0 neu PTN5110 nhan dien duoc
```
Neu co ket qua hop ly, overlay da ap dung thanh cong. Buoc tiep theo
tuy che do ban chon (xem README.md o thu muc goc, muc "Quyet dinh
kien truc"):
  - Che do TINH (COM7 co dinh): `scripts/install_gadget_serial_autostart.sh`
  - Che do DONG (doi vai tro tuy luc): `scripts/usb_role_switch.sh`,
    roi `scripts/setup_usb_mass_storage_gadget.sh` hoac
    `scripts/mount_phone_mtp.sh` tuy chieu can dung.
