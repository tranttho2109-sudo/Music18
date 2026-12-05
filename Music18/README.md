# Music18 (iOS 6 / armv7)

Tweak biến ứng dụng **Nhạc (`com.apple.mobileipod`)** trên **iPhone 4S chạy iOS 6** sang giao diện **Apple Music iOS 18 Dark Mode**, tối ưu CPU/RAM cho chip A5.

## Tính năng nổi bật (v2.2.2)
- **Apple Music Dark Mode đồng bộ toàn bộ 5 tab** (`DS bài hát`, `Nghệ sỹ`, `Bài hát`, `Album`, `Thêm`), chi tiết Album, Tìm kiếm & màn hình Cấu hình.
- **Màn hình Đang phát (Now Playing)** nền blur động theo ảnh bìa (`vImage`), bìa bo góc nổi, nút Repeat/Shuffle vector, thanh tua & âm lượng mảnh hiện đại.
- **Lyrics Offline + Karaoke LRC (`[mm:ss.xx]`)**: chạm nút `❝❞` góc phải trên hoặc chạm ảnh bìa để bật lời bài hát, tự cuộn & sáng câu đang hát, chạm từng dòng để tua nhạc.
- **Thanh Mini Player nổi & chuyển cảnh 2 chiều mượt 60 FPS**: vuốt lên hoặc chạm để phóng to mượt từ thanh mini lên toàn màn hình; vuốt xuống để thu gọn khớp lại đúng vào thanh mini.
- **Thanh cuộn nhanh giữ-và-kéo** thay cho thanh chữ cái A–Z dọc cũ.

## Build tự động ra `.deb` trên GitHub Actions
1. Tạo 1 repo mới trên GitHub (ví dụ `Music18`).
2. Upload toàn bộ các file trong thư mục `Music18/` (gồm cả `.github/workflows/main.yml`) lên nhánh `main`.
3. Vào tab **Actions** → tải Artifact **`Music18-deb`** → cài `.deb` trên iPhone 4S bằng iFile/Filza *(tự động thay thế `GlassMusic6` cũ nhờ `Conflicts/Replaces`)*.
