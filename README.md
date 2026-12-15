# G.D.C Pickleball Club — Ứng dụng Quản lý Câu lạc bộ (PWA)

Bộ cài đặt hoàn chỉnh để xuất bản trực tiếp lên **GitHub Pages** và cài đặt như ứng dụng di động (PWA) trên iPhone & Android.

## Thành phần bộ cài
- `index.html` — Toàn bộ ứng dụng quản lý thành viên, quỹ CLB, ghép cặp đơn/đôi, gửi/duyệt điểm số, bảng xếp hạng điểm trình, vinh danh MVP Tuần/Tháng/Năm và đồng bộ đa thiết bị **Supabase**.
- `manifest.json` — Khai báo ứng dụng PWA với tên **G.D.C** và biểu tượng CLB.
- `sw.js` — Service Worker hỗ trợ cài đặt ứng dụng gốc trên điện thoại và tải nhanh.
- `icon-192.png`, `icon-512.png` — Bộ biểu tượng nhận diện G.D.C có viền đệm an toàn chuẩn màn hình chính iOS/Android.
- `og-image.png` — Ảnh xem trước chuẩn 1200×630 hiển thị logo G.D.C khi chia sẻ đường link qua Zalo, Facebook, Messenger.
- `.nojekyll` — Tắt Jekyll để GitHub Pages phát hành file tĩnh ngay lập tức.

## Hướng dẫn xuất bản lên GitHub Pages (3 bước)
1. Tạo một repository mới trên GitHub (chế độ **Public**), ví dụ `gdc-club`.
2. Giải nén toàn bộ file trong bộ cài này và tải lên nhánh `main` (thư mục gốc của repository).
3. Vào **Settings → Pages → Build and deployment**, chọn **Source: Deploy from a branch**, **Branch: main / (root)** rồi bấm **Save**. Sau 1–2 phút, truy cập link `https://<username>.github.io/<ten-repo>/` trên điện thoại để sử dụng và cài đặt lên màn hình chính.

## Tài khoản quản trị mặc định
- **Tên đăng nhập:** `admin`
- **Mật khẩu:** `66668888` *(có thể đổi ngay trong mục Cài đặt sau khi đăng nhập)*

## Lưu ý hiển thị ảnh khi gửi link trên Zalo
- Để Zalo hiển thị logo ổn định nhất, hãy mở `index.html` và thay `./og-image.png` bằng đường dẫn đầy đủ `https://<username>.github.io/<ten-repo>/og-image.png`.
- Nếu Zalo vẫn lưu ảnh xem trước cũ, hãy thêm `?v=2` vào cuối link khi gửi (ví dụ `https://<username>.github.io/<ten-repo>/?v=2`).
