# GDC V5.0 RC — Phát hành và rollback

Nền tảng V4.9: commit 354004815dc07024f24a28b264e6004a5da85481. RC dùng cùng Supabase, không migration mới.

## Điều kiện nghiệm thu
- GitHub Pages thành công; index.html V4.0 giữ SHA 6354ce1a5256a8abbb028dbba32b23ecce41fb40.
- Kiểm tra đăng nhập mới, email xác thực/khôi phục qua Auth V4.1, yêu cầu chỉnh sửa hồ sơ và HPF khởi tạo trên tài khoản thử.
- Kiểm tra quyền Admin/BTC/trọng tài/thành viên, RLS liên tài khoản, đơn/đôi, trùng lịch, Tournament và Team Challenge.
- Live Score hai điện thoại thật: xung đột phiên bản, yêu cầu trùng, kết thúc, từ chối/mở lại, duyệt một lần, đối chiếu HPF.
- Tài chính: khoản phải thu, thanh toán từng phần, chặn thu vượt, hủy chứng từ, báo cáo riêng tư và CSV; chỉ dùng môi trường thử hoặc dữ liệu thử được cô lập.
- QR, Academy, Analytics, Smart Coach, cài đặt/cập nhật PWA Android/iOS và ngoại tuyến.
- Rà soát Security Definer, bảo vệ mật khẩu rò rỉ, xác minh sao lưu và phương án phục hồi. Không chuyển trang chính trước khi nghiệm thu đạt.

## Rollback
Trước công bố: mở cloud-v49-preview.html hoặc trang chính V4.0; không xóa dữ liệu. Gỡ biểu tượng RC nếu cần. Sau khi công bố trong tương lai: khôi phục chính xác index.html từ commit trước công bố bằng commit mới (không force push), kiểm tra Actions và URL chính. Rollback DB là quy trình riêng; phải có bản sao lưu, xem xét dữ liệu phát sinh và được phê duyệt. Không đảo migration tùy tiện. RC không tạo bản sao lưu DB.

## Kết quả kế thừa
13/13 kiểm thử quyền và đọc dữ liệu máy chủ ở lượt chuẩn bị trước. 22/22 bảng RLS; 11/11 RPC thiết yếu kiểm tra quyền; 0 quyền bảng/RPC GDC ẩn danh; không phát hiện sai cấu trúc trận, ledger và thu vượt trong các kiểm tra đã thực hiện. Live Score chưa có bản ghi khi kiểm tra; chưa chứng minh đồng bộ thật. Chưa nghiệm thu đầy đủ thao tác ghi hoặc thiết bị thực tế.
