# BroadHTPN

Tweak bàn phím kiểu **nổi mềm tối** (dark neumorphism) cho iOS 15–16, rootless (Dopamine).

- Mỗi phím có bóng tối và bóng sáng nên trông nổi lên khỏi nền
- Khi nhấn, phím lún xuống
- Nền bàn phím đổi sang màu `#2B2E35`, tắt lớp blur mặc định

## Tải bản build

Vào tab **Actions**, chọn lần build mới nhất, rồi tải artifact `BroadHTPN` (bên trong là file `.deb`).

## Tự build

```sh
make package FINALPACKAGE=1
```

## Tuỳ chỉnh

Sửa các hằng số ở đầu file `Tweak.x`: màu, `kRadius`, `kOffset`, `kBlur`, `kInsetX`, `kInsetY`.
