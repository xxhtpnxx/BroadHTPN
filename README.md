# BroadHTPN

Tweak bàn phím kiểu **máy đánh chữ cổ** (typewriter) cho iOS 15–16, rootless (Dopamine).

- Phím tròn có viền kim loại, thân phím dày, vệt sáng và bóng đổ
- Chữ in hoa font có chân, phím xoá màu đỏ đô
- Khi nhấn, phím lún xuống

## Cài đặt

Vào **Cài đặt > BroadHTPN** để đổi: bật/tắt, màu nền, mặt phím, viền kim loại, thân phím, phím xoá, màu chữ, font, cỡ chữ, khoảng cách, độ dày viền, chiều sâu, độ lún, độ đậm bóng. Đóng rồi mở lại bàn phím để áp dụng.

## Tải bản build

Vào tab **Actions**, chọn lần build mới nhất, rồi tải artifact `BroadHTPN` (bên trong là file `.deb`).

## Tự build

```sh
make package FINALPACKAGE=1
```

