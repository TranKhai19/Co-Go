# 🦅 Cò GO (Co-Go) - Bắt Cò DTU

<p align="center">
  <img src="web/icons/Icon-192.png" width="100" height="100" alt="Co-Go DTU Icon" style="border-radius: 20px;" />
</p>

<p align="center">
  <b>Tựa game GPS tương tác thực tế (Location-based Game) độc đáo dành riêng cho sinh viên Đại học Duy Tân (DTU).</b><br>
  <i>Lấy cảm hứng từ phong cách Pokémon GO kết hợp cùng văn hóa sinh viên hài hước, vui nhộn!</i>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white" alt="Flutter" />
  <img src="https://img.shields.io/badge/Dart-3.x-0175C2?logo=dart&logoColor=white" alt="Dart" />
  <img src="https://img.shields.io/badge/State_Management-Riverpod-blueviolet" alt="Riverpod" />
  <img src="https://img.shields.io/badge/Database-Supabase-3ECF8E?logo=supabase&logoColor=white" alt="Supabase" />
  <img src="https://img.shields.io/badge/License-MIT-green" alt="License" />
</p>

---

## 📖 Giới Thiệu Dự Án

**Cò GO (Bắt Cò DTU)** là ứng dụng trò chơi di động dựa trên vị trí địa lý thực tế (Location-based Gameplay) trong khuôn viên các cơ sở trường **Đại học Duy Tân (Đà Nẵng)**. 

Người chơi hóa thân thành sinh viên gương mẫu, cầm điện thoại đi tuần tra khuôn viên trường, sử dụng radar quét để tìm kiếm và "thu phục" các loại **Cò** đang lượn lờ chèo kéo: từ *Cò Tân Sinh Viên*, *Cò Chạy Điểm*, *Cò Thi Hộ* cho đến "Trùm cuối" *Cò Chúa Nợ Môn*. Thu phục Cò để tích lũy thành tích và đổi lấy các phần quà thực tế tại Căn-tin và Văn phòng Đoàn trường!

---

## ✨ Tính Năng Nổi Bật

### 1. 🗺️ Bản Đồ & Radar Thời Gian Thực
- Bản đồ vector chi tiết cao dựa trên nền tảng **CartoDB Voyager** & **FlutterMap**.
- Sóng radar tỏa xung (Dynamic Radar Pulse Animation) lan tỏa liên tục trong bán kính **25m** quanh người chơi để phát hiện Cò ở cự ly gần.
- Đổi camera mượt mà, định vị chính xác vị trí của người chơi theo GPS thực tế.

### 2. 📍 Hỗ Trợ Đa Cơ Sở DTU (Multi-Campus Geofencing)
Tự động nhận diện và thiết lập rào chắn địa lý (Geofence bán kính 250m) tại các cơ sở đào tạo chính của Đại học Duy Tân:
- **Cơ sở 03 Quang Trung**, P. Hải Châu 1, Q. Hải Châu, Đà Nẵng *(Tòa nhà trung tâm)*.
- **Cơ sở 120 Hoàng Minh Thảo**, P. Hòa Khánh Nam, Q. Liên Chiểu, Đà Nẵng *(Khu phức hợp thể thao & giảng đường lớn)*.
- Tự động cảnh báo và khóa chức năng bắt nếu người chơi vượt ra ngoài phạm vi trường học, khuyến khích sinh viên đến trường tương tác trực tiếp.

### 3. 🎯 Mini-Game Bắt Cò 2D Tương Tác
- Khi tiến vào phạm vi 25m của một chú Cò, người chơi mở màn hình săn bắt mini-game 2D.
- Mỗi loại Cò sở hữu chỉ số vật lý riêng biệt:
  - 🐣 **Cò Tân Sinh Viên**: Dễ bắt (Tỷ lệ 85%, di chuyển chậm).
  - 💸 **Cò Chạy Điểm**: Nhanh nhẹn, bay lượn khó đoán (Tỷ lệ 55%).
  - 🕶️ **Cò Thi Hộ**: Cực kỳ khôn khéo, né tránh siêu tốc (Tỷ lệ 35%).
  - 👑 **Cò Chúa Nợ Môn (Boss)**: Trùm cuối xuất hiện ở sảnh trung tâm, đòi hỏi phản xạ cao (Tỷ lệ 20%).

### 4. 🎁 Kho Quà & Thành Tích Sinh Viên
- Hệ thống đổi quà theo mốc thành tích bắt Cò:
  - 🧋 **3 Cò**: Đổi 1 ly trà sữa trân châu miễn phí tại Căn-tin trường.
  - 📄 **7 Cò**: Voucher giảm 50% in ấn tài liệu bài giảng.
  - 🔑 **15 Cò**: Móc khóa lưu niệm độc quyền "Bắt Cò DTU Limited".
- Tự động sinh mã QR nhận quà để quét xác thực tại quầy.

### 5. 🛡️ Hệ Thống Chống Gian Lận (Anti-Cheat)
- Tích hợp kiểm tra giả lập GPS (`Mock Location Detection`). Người chơi bật các ứng dụng fake GPS trên điện thoại sẽ bị vô hiệu hóa tính năng bắt Cò nhằm đảm bảo tính công bằng.

### 6. 🛠️ Bộ Giả Lập Vị Trí Dành Cho Dev/Tester
- Menu giả lập vị trí (`DebugLocationSheet`) tích hợp sẵn:
  - Chọn nhanh giữa **03 Quang Trung** và **120 Hoàng Minh Thảo**.
  - Teleport tức thì đến các điểm nóng: *Cổng chính, Căn-tin, Thư viện, Giảng đường, Boss Arena*.
  - Thử nghiệm trạng thái Geofence vi phạm (>250m) và kiểm tra Anti-Cheat Fake GPS chỉ với 1 chạm.

---

## 🏗️ Kiến Trúc Công Nghệ

```
lib/
├── core/
│   ├── config/          # Cấu hình App, Supabase, danh sách cơ sở DTU
│   ├── constants/       # Mã màu thương hiệu DTU (GameColors)
│   └── utils/           # Công thức tính khoảng cách Haversine & Geofence (GeoUtils)
├── data/
│   ├── models/          # Data Models (CoType, ActiveSpawn, RewardMilestone, UserProfile)
│   └── repositories/    # Xử lý dữ liệu Spawns, Rewards, Supabase fallback
├── logic/
│   └── providers/       # Quản lý State bằng Riverpod (Location, Spawn, Reward, Auth)
└── presentation/
    ├── screens/
    │   ├── map/         # Bản đồ chính, Radar pulse, Geofence banner, CoMarker
    │   ├── catch/       # Mini-game 2D bắt Cò
    │   └── rewards/     # Kho quà tặng & Dialog QR Claim
    └── widgets/         # DebugLocationSheet (Bộ giả lập Tester)
```

---

## 🚀 Hướng Dẫn Cài Đặt & Chạy Ứng Dụng

### 1. Yêu Cầu Tiên Quyết
- Đã cài đặt **Flutter SDK** (phiên bản `>= 3.0.0`).
- Android Studio / VS Code và thiết bị Android/iOS hoặc máy ảo (Emulator).
- Đã bật quyền truy cập vị trí (GPS) trên thiết bị.

### 2. Cài Đặt Dự Án

```bash
# Clone repository
git clone https://github.com/TranKhai19/Co-Go.git

# Di chuyển vào thư mục dự án
cd Co-Go

# Tải các dependencies
flutter pub get
```

### 3. Chạy Kiểm Thử Tự Động (Unit & Widget Tests)

Dự án đã được tích hợp bộ kiểm thử đầy đủ kiểm tra khoảng cách Geofence, tọa độ các cơ sở DTU, tỷ lệ bắt của Cò và logic đổi thưởng:

```bash
flutter test
```

### 4. Khởi Chạy Ứng Dụng

```bash
# Chạy trên thiết bị kết nối hoặc emulator
flutter run
```

> **Mẹo kiểm thử nhanh:** Nếu không thể đến trực tiếp trường, bạn có thể nhấn vào biểu tượng **`Cài đặt vị trí / Tune`** ở góc dưới bên phải bản đồ để chọn ngay vị trí tại cơ sở **03 Quang Trung** hoặc **120 Hoàng Minh Thảo** để trải nghiệm!

---

## 👥 Đóng Góp & Phát Triển

Mọi đóng góp (Pull Request, Báo lỗi, Góp ý tính năng mới) đều rất được hoan nghênh:
1. Fork dự án
2. Tạo nhánh tính năng (`git checkout -b feature/tinh-nang-moi`)
3. Commit thay đổi (`git commit -m 'feat: Thêm tính năng mới'`)
4. Push lên nhánh (`git push origin feature/tinh-nang-moi`)
5. Mở Pull Request

---

## 📄 Bản Quyền (License)

Dự án được phân phối dưới giấy phép [MIT License](LICENSE).
Thuộc sở hữu cộng đồng phát triển sinh viên DTU.
