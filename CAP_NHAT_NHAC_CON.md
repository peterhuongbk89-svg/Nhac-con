# NHẮC CON — Giai đoạn 1 và 2

## Giai đoạn 1 — Quy trình và trạng thái nhiệm vụ

- Giữ cấu trúc dữ liệu cũ, tiếp tục đọc được nhiệm vụ đã lưu từ các phiên bản trước.
- Bổ sung trạng thái lưu trữ: `assigned`, `awaitingApproval`, `completed`, `notCompleted`.
- Các nhãn “Sắp tới”, “Đang thực hiện” và “Quá hạn” được tính tự động từ giờ bắt đầu và giờ kết thúc; hết giờ không tự động đánh dấu thất bại.
- Trẻ gửi yêu cầu hoàn thành; nhiệm vụ chuyển sang “Chờ phụ huynh duyệt”.
- Phụ huynh có thể phê duyệt hoặc yêu cầu làm lại kèm lời nhắn. Khi bị yêu cầu làm lại, nhiệm vụ trở lại trạng thái đang thực hiện/quá hạn.
- Phụ huynh có thể đánh dấu “Không hoàn thành”.
- Thời điểm gửi duyệt, duyệt, từ chối và lời nhắn được lưu cùng nhiệm vụ.

## Giai đoạn 2 — Nhắc việc bằng giọng nói trên Android

- Dùng Android `AlarmManager` để lên lịch các mốc nhắc giọng nói: trước giờ bắt đầu 10 phút, đúng giờ bắt đầu, trước giờ kết thúc 5 phút, đúng giờ kết thúc.
- Nếu nhiệm vụ vẫn đang mở sau hạn, nhắc quá hạn theo chu kỳ và số lần do phụ huynh cấu hình riêng cho từng nhiệm vụ.
- Nội dung nhắc quá hạn hỗ trợ các biến `{task}`, `{child}`, `{count}`.
- Gia hạn sẽ hủy mốc cũ, lên lịch lại theo hạn mới và phát câu thông báo gia hạn.
- Gửi yêu cầu duyệt, duyệt, từ chối, xóa hoặc đánh dấu không hoàn thành sẽ điều chỉnh/hủy các mốc nhắc phù hợp.
- Android sử dụng `TextToSpeech` tiếng Việt trong foreground service ngắn hạn; receiver xử lý sự kiện khi ứng dụng không mở. Lịch được lưu để khôi phục sau khi khởi động lại máy.
- Có nút thử giọng nói và nút mở quyền “Báo thức và lời nhắc”.

## Giới hạn và lưu ý kiểm thử

- Đây là bản triển khai Android đầu tiên; chưa có đồng bộ giữa điện thoại phụ huynh và điện thoại của trẻ. Trong bản này, lời nhắc phát trên chính điện thoại đang cài ứng dụng và đang lưu dữ liệu. Ghép nối hai điện thoại thuộc Giai đoạn 3.
- Trên Android 12 trở lên, cần cấp quyền đặc biệt “Báo thức và lời nhắc” để lịch có độ chính xác cao. Nếu không cấp, ứng dụng dùng báo thức không chính xác và Android có thể trì hoãn sự kiện.
- Android, chế độ tiết kiệm pin và phần mềm của từng hãng có thể giới hạn tác vụ nền. Không thể bảo đảm phát đúng tuyệt đối trên mọi điện thoại.
- Cần cài dữ liệu giọng nói tiếng Việt trong Android Text-to-Speech. Nếu chưa có, ứng dụng sẽ hiển thị thông báo dự phòng thay vì đọc sai bằng ngôn ngữ khác.
- Âm thanh đi theo tuyến âm thanh hiện tại của điện thoại; nếu đang kết nối tai nghe/Bluetooth hoặc âm lượng đa phương tiện bằng 0 thì giọng nói có thể không phát qua loa ngoài.
- Khi thông báo bị tắt hoặc hệ điều hành chặn dịch vụ nền, lời nhắc bằng giọng nói có thể không hoạt động như dự kiến.
- Chưa chạy được `flutter analyze`, `flutter test`, hoặc build APK trong môi trường tạo file do không có Flutter SDK. Cần kiểm thử trên Windows/Android Emulator và điện thoại Android thật trước khi dùng hàng ngày.

## Kiểm tra trên Windows có Flutter

Mở thư mục chứa `pubspec.yaml` trong VS Code và chạy lần lượt:

```powershell
flutter pub get
flutter analyze
flutter test
flutter run
```

## Kịch bản thử nghiệm thiết yếu

1. Tạo nhiệm vụ “Học bài”, bắt đầu sau 12 phút, thời lượng 30 phút. Kiểm tra câu nói 10 phút trước giờ bắt đầu, đúng giờ, 5 phút trước giờ kết thúc và đúng giờ kết thúc.
2. Khóa màn hình, đóng ứng dụng, chờ một mốc nhắc; lặp lại trên điện thoại thật.
3. Gia hạn thêm 30 phút và xác nhận mốc kết thúc cũ không còn phát, mốc mới được đọc bằng giọng nói.
4. Đặt nhắc quá hạn mỗi 5 phút, tối đa 2 lần; xác nhận số lần và nội dung tùy chỉnh.
5. Gửi hoàn thành, xác nhận nhắc bị dừng; phụ huynh phê duyệt hoặc yêu cầu làm lại.
6. Khởi động lại điện thoại và kiểm tra lịch nhắc tương lai còn được khôi phục.
