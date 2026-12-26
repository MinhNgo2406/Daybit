# Daybit 1.2

An offline habit tracker for iPhone. Check off a habit from the Home Screen and review weekly patterns in English or Vietnamese.

**SwiftUI · WidgetKit · App Intents · iOS 17+**

<img src="Screenshots/en-Home.png" width="31%" alt="Today with three of four habits complete"> <img src="Screenshots/en-Activity.png" width="31%" alt="Activity by week"> <img src="Screenshots/en-History.png" width="31%" alt="Seven-day statistics">

## How schedule changes work

Changing a habit from Mondays to Wednesdays should leave last week's results intact. [Shared.swift](Shared.swift) keeps the date each schedule takes effect, so the app and [widget](Widget.swift) can use the same history.

Open `Daybit.xcodeproj` in Xcode, select **Daybit** and an iPhone simulator, then press **⌘R**. Run `sh Tests/check.sh` to check scheduling, streaks, and reminders.

## Hướng dẫn tiếng Việt

Ứng dụng theo dõi thói quen ngoại tuyến cho iPhone chạy iOS 17 trở lên. Giao diện theo ngôn ngữ và chế độ sáng hoặc tối của hệ thống. Hỗ trợ tiếng Việt và tiếng Anh.

### Bốn tab chính

- **Hôm nay** hiển thị tiến độ và các nhóm Cả ngày, Buổi sáng, Buổi chiều, Buổi tối. Khi thêm hoặc sửa thói quen, mở **Cá nhân hóa** để chọn biểu tượng, màu, buổi và ghi chú. Nhấn nút sửa trên thanh công cụ rồi kéo để đổi thứ tự trong nhóm. Khung giờ chỉ dùng để nhóm việc, giờ nhắc được chọn riêng.
- **Hoạt động** hiển thị từng tuần của năm. Vuốt ngang, đổi năm, chọn một ô hoặc lọc theo thói quen. Hai chỉ số chuỗi tính trên toàn bộ lịch sử của bộ lọc. Nút xuất mở bản xem trước có tên thói quen và biểu đồ để bạn quyết định chia sẻ.
- **Thống kê** tổng hợp 7 hoặc 30 ngày và cho phép mở chi tiết từng ngày.
- **Cài đặt** cho phép chọn giao diện sáng, tối hoặc theo hệ thống và màu biểu đồ.

### Dùng thử trên máy Mac

Mở Daybit.xcodeproj trong Xcode. Chọn Daybit và một iPhone Simulator rồi nhấn ⌘R. Không cần đăng nhập trong ứng dụng. Dữ liệu thử tự động tách riêng khỏi nhật ký của bạn.

### Một vòng sử dụng

1. Chạm **Thêm thói quen**, nhập tên, chọn ít nhất một ngày và lưu. Các ngày được chọn có dấu ✓.
2. Chạm vào tên để hoàn thành. Chạm lại để bỏ dấu. Dùng nút **…** để sửa.
3. Nút danh sách trên cùng bên phải hiển thị cả những thói quen không có lịch hôm nay.
4. **Thống kê** hiển thị 7 hoặc 30 ngày gần nhất, tính cả hôm nay. Chạm một ngày để xem từng việc. Mỗi ngày có lịch đóng góp cùng trọng số vào điểm trung bình.
5. Trên biểu đồ 16 tuần, mỗi cột là một tuần từ thứ Hai đến Chủ nhật. Ô nhạt nhất là ngày không có lịch, xám đậm là chưa hoàn thành việc nào, màu càng đậm thì tỷ lệ hoàn thành càng cao.
6. Chuỗi tăng khi hoàn thành tất cả việc trong ngày. Hôm nay chưa xong vẫn hiển thị chuỗi tới hôm qua. Ngày không có lịch ngắt chuỗi.
7. Đổi lịch hoặc ngừng theo dõi áp dụng từ hôm nay. Lịch sử trước đó vẫn giữ nguyên. Đổi tên cập nhật tên hiển thị cả trong lịch sử.

### Widget và lời nhắc

Thêm Daybit từ thư viện tiện ích trên màn hình chính. Cỡ nhỏ hiển thị biểu đồ. Cỡ vừa và lớn cho phép đánh dấu các việc còn lại. Để bỏ dấu, mở app. iOS có thể cập nhật widget chậm hơn màn hình ứng dụng.

Bật **Nhắc theo lịch** trong màn hình sửa và cho phép thông báo. App xếp tối đa 64 lần nhắc sắp tới cho tất cả thói quen và bổ sung khi bạn mở lại app hoặc đánh dấu. Nếu từ chối quyền, hãy bật thông báo cho Daybit trong Cài đặt rồi mở lại app.

### Dữ liệu

Nhật ký nằm trong vùng lưu trữ chung của app và widget trên thiết bị. Chưa có đồng bộ giữa thiết bị. Xóa ứng dụng có thể làm mất dữ liệu. Nhật ký cũ từ UserDefaults được đọc khi chưa có tệp dữ liệu mới.

### Kiểm tra

Chạy `sh Tests/check.sh` từ thư mục dự án để kiểm tra lịch, chuỗi, ngày nhuận, điểm, lưu và đọc dữ liệu, thứ tự lời nhắc. Dùng ⌘U trong Xcode để chạy DaybitUITests. Các ảnh trong bài kiểm thử giao diện dùng thói quen minh họa.
