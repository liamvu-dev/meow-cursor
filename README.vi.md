[English](README.md) | **Tiếng Việt**

# Meow Cursor

Một con mèo đen nhỏ sống ở con trỏ chuột trên Mac. Nó đuổi theo
chuột với trần tốc độ riêng, vồ khi click, bám cuộn len khi kéo
thả, cuộn tròn về trước khi scroll, gừ gừ khi lắc chuột nhẹ, hoa
mắt khi xoay vòng quá lâu, và ngồi, liếm lông, nằm, ngủ khi mày
dừng di chuột. Thức dậy cũng cần thời gian: ngẩng đầu, vươn vai,
rồi mới bước những bước đầu còn chậm.

![Mèo chính diện](docs/images/hero.png)
![Mèo góc 3/4](docs/images/three-quarter.png)
![Mèo nhìn nghiêng](docs/images/side.png)

| Scroll: cuộn về trước | Xoay vòng lâu: hoa mắt |
| --- | --- |
| ![Cuộn về trước](docs/images/roll.gif) | ![Hồi phục hoa mắt](docs/images/dizzy.gif) |

Bản fork từ [ang09356684/meow-cursor](https://github.com/ang09356684/meow-cursor)
(MIT) vẽ lại mèo thành một form chibi đen cố định — đầu to tròn,
mắt vòng vàng lớn, tai nón chóp bo ngắn, thân béo, chân cụt, đuôi
dày, viền sticker trắng — và chỉnh lại toàn bộ chuyển động cho
giống thật: delay, gia tốc, phanh, quay người và thức dậy đều có
thời gian chuyển tiếp. Phần tùy biến (tô màu lông, mẫu mèo, mèo
từ ảnh, thanh chỉnh dáng, vòng cổ, import/export) và bản Windows
đã bỏ hẳn: một con mèo, làm cho kỹ. Xem [FORK.md](FORK.md).

## Yêu cầu

- macOS 14 trở lên, Apple Silicon hoặc Intel (bản universal)
- Để build: Xcode command-line tools (`xcode-select --install`)

## Cài đặt

Chưa có bản tải ký sẵn. Build từ source:

```bash
git clone https://github.com/liamvu-dev/meow-cursor.git
cd meow-cursor
scripts/build.sh
cp -R "dist/Meow Cursor.app" /Applications/
open "/Applications/Meow Cursor.app"
```

App ký ad-hoc, chưa notarize. Nếu macOS chặn lần mở đầu, chuột
phải vào app chọn **Open**, hoặc cho phép trong **Cài đặt hệ thống
> Quyền riêng tư & Bảo mật**. Phải để app trong `/Applications`
thì mở khi đăng nhập mới giữ được.

## Mèo làm gì

| Mày | Mèo |
| --- | --- |
| Di chuột | Đi rồi nhảy đuổi theo; mắt nhìn theo chuột, đầu quay chậm hơn |
| Di nhanh | Đuổi với trần tốc độ riêng, quay vòng cung, phanh rồi dừng |
| Click | Vồ điểm click bằng chân gần hơn |
| Ấn giữ kéo | Bám cuộn len ở con trỏ và đẩy theo |
| Scroll | Cuộn về trước qua đầu; xa con trỏ thì lăn về phía con trỏ |
| Lắc nhẹ | Gừ gừ và xoay vòng |
| Xoay vòng liên tục | Hoa mắt, loạng choạng, hồi phục chậm |
| Phím âm lượng | Kêu meo |
| Hệ thống bận | Mắt xoáy |
| Dừng di chuột | Ngồi (4 giây), liếm lông (9 giây), nằm (16 giây), ngủ (25 giây) |
| Di lại | Ngẩng đầu, vươn vai rồi mới đuổi |

Chuột đứng yên thì mèo lùi tới khoảng dừng cố định rồi đứng yên
hẳn, không che điểm click.

## Cài đặt

Mở lại app để hiện cửa sổ cài đặt:

- Cỡ mèo (50%–200%)
- Dấu điểm click: chấm laser, chân mèo, mũi tên hệ thống, hoặc không
- Bật/tắt hiệu ứng; bật/tắt nghỉ khi rảnh
- Ẩn khỏi ảnh chụp, quay màn hình và chia sẻ màn hình
- Mở khi đăng nhập
- Ngôn ngữ giao diện: tiếng Anh hoặc tiếng Việt (hoặc theo hệ thống)
- Nút thử từng động tác, tạm dừng/tiếp tục, thoát

## Quyền riêng tư

Mọi thứ chạy tại máy. Không mạng, không analytics, không tài
khoản. App chỉ đọc vị trí chuột, nút bấm, scroll và thay đổi âm
lượng để vẽ mèo; không ghi phím bấm hay nội dung màn hình. Cài
đặt lưu trong UserDefaults của app. Mèo tự ẩn khi xem video toàn
màn hình và điều khiển từ xa, trả con trỏ thường ở vùng nhập chữ.

## Phát triển

```bash
swift build -c release        # build executable
scripts/build.sh              # .app universal + zip trong dist/
scripts/check.sh chibi        # harness hành vi không giao diện
scripts/icon.sh               # tạo lại assets/AppIcon.icns
scripts/readme.sh             # tạo lại ảnh docs/images
.build/release/CatCursor --preview /tmp/preview   # bảng tư thế
.build/release/CatCursor --sim /tmp/sim           # bảng chuyển động theo kịch bản
```

CI (`.github/workflows/macos.yml`) build bản universal và chạy
harness hành vi mỗi lần push `main`. Lỗi harness đã biết: tay vồ
sau flick nhanh — trần tốc độ và thời gian quay khiến chân không
luôn chạm kịp điểm click. Đó là đánh đổi giống thật có chủ đích.

Ghi chú thiết kế: [docs/fork-chibi-spec.md](docs/fork-chibi-spec.md)
(form) và [docs/fork-motion-realism.md](docs/fork-motion-realism.md)
(thời gian chuyển động và số đo).

## Giấy phép

MIT, xem [LICENSE](LICENSE). Upstream:
[ang09356684/meow-cursor](https://github.com/ang09356684/meow-cursor).
Toàn bộ hình vẽ, thông số rig và shader trong fork này vẽ lại từ
đầu; không chứa artwork mèo của bên thứ ba.
