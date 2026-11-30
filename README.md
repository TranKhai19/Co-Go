<p align="center">
  <img src="code/assets/images/logo/co_go_logo_square.png" width="110" height="110" alt="Stork Hunting Logo" style="border-radius: 22px;" />
</p>

<h1 align="center">🦅 Stork Hunting</h1>

<p align="center">
  <b>Tựa game khám phá khuôn viên Đại học Duy Tân theo tọa độ GPS 3D (Location-Based Game)</b><br/>
  <i>Sản phẩm dự thi Bảng C — Cuộc thi Sáng tạo cùng AI 2026 (Mã hồ sơ: C-001)</i>
</p>

<p align="center">
  <a href="https://co-go-dtu.vercel.app"><img src="https://img.shields.io/badge/Play_Online-co--go--dtu.vercel.app-C81E2B?style=for-the-badge&logo=vercel&logoColor=white" alt="Play Online" /></a>
  <img src="https://img.shields.io/badge/Flutter-3.x-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter" />
  <img src="https://img.shields.io/badge/MapLibre-3D_Buildings-396CB2?style=for-the-badge" alt="MapLibre 3D" />
  <img src="https://img.shields.io/badge/Supabase-PostGIS_Realtime-3ECF8E?style=for-the-badge&logo=supabase&logoColor=white" alt="Supabase" />
  <img src="https://img.shields.io/badge/Tests-25%2F25_Passed-22C55E?style=for-the-badge" alt="Tests" />
</p>

---

## 📖 Giới thiệu

**Stork Hunting** là tựa game di động & web dựa trên vị trí thực tế (Location-Based Service – LBS) dành riêng cho sinh viên **Đại học Duy Tân (Đà Nẵng)**. Người chơi hóa thân thành sinh viên gương mẫu tuần tra 2 cơ sở thực tế (**03 & K7/25 Quang Trung** và **120 Hoàng Minh Thảo – Hòa Khánh Nam**), sử dụng **Bản đồ 3D + La bàn 360° + Radar 5m** để truy tìm và thu phục các loài "Cò học đường" tinh nghịch bằng **Bộ phóng Lưới Năng Lượng DTU** nguyên bản, tích lũy EXP, mở khóa Bộ sưu tập 10 loài Cò, leo Bảng xếp hạng thời gian thực và đổi Voucher/quà tặng thật bằng mã QR.

---

## ✨ Tính năng nổi bật

- **🗺️ Bản đồ 3D khớp 100% khung tòa nhà thực tế:** Dựng khối 3D đa lớp (đế sảnh, thân tầng, mái đỏ thương hiệu DTU) khớp đúng đa giác OpenStreetMap tại **Khu A–G, Căn tin, Cổng bảo vệ** (120 Hoàng Minh Thảo) và **03 & K7/25 Quang Trung**, kết hợp tường kính Geofence 3D và la bàn xoay 360°.
- **🛡️ Đa giác Geofencing & Chống giả lập GPS:** Kiểm tra điểm trong đa giác khuôn viên (Ray-Casting, dung sai 5m), khóa miền email `@dtu.edu.vn` / `@duytan.edu.vn` qua Google OAuth và phát hiện Mock Location.
- **🎯 Mini-game Phóng Lưới 2D 60fps & AI Hành vi (`CoBehavior`):**
  - Thiết kế **Bộ phóng Lưới Năng Lượng DTU** hoàn toàn nguyên bản (không sử dụng tài sản bản quyền bên thứ ba).
  - 4 loài Cò cốt lõi với tỷ lệ xuất hiện chuẩn **50% / 30% / 15% / 5%**: *Cò Tân Sinh Viên* (10 EXP), *Cò Điểm Danh Hộ* (25 EXP), *Cò Chạy Điểm* (60 EXP) và Boss *Cò Thi Hộ* (200 EXP, rải sương mù công thức toán học & vùng vẫy *Rage Thrash*).
  - Cơ chế 3–5 lượt phóng lưới, căn vòng *Nice / Great / Perfect*, pha giằng co tạo chuỗi **Combo** và bắt Cò cạnh tranh nguyên tử (Atomic Claim + Realtime).
- **🏆 Sổ tay 10 loài Cò, Nhiệm vụ, Bảng xếp hạng & Voucher QR:** Đổi thưởng trà sữa, in ấn, quà lưu niệm bằng mã QR xác thực tại Căn-tin / Văn phòng Đoàn.

---

## 📂 Cấu trúc kho lưu trữ

```text
Co-Go/
├── code/                                               # Toàn bộ mã nguồn Flutter + Supabase
│   ├── lib/                                            # Core, Data, Riverpod Providers, UI & 3D Map Engine
│   ├── assets/                                         # Bộ sprite 4 loài Cò, mascot, logo & ảnh nền
│   ├── supabase/                                       # SQL Migrations (PostGIS, RPC, RLS)
│   ├── test/                                           # 25 Unit & Widget Tests tự động
│   └── pubspec.yaml                                    # Khai báo thư viện dự án
│
└── Handout/                                            # Hồ sơ nộp thi Bảng C (Mã hồ sơ C-001)
    ├── 01_Ho_So_Mo_Ta_San_Pham_Mau3_C-001.pdf          # Hồ sơ Mẫu 3 (6 trang ≤ 12 trang)
    ├── 01_Ho_So_Mo_Ta_San_Pham_Mau3_C-001.docx         # Bản Word gốc Mẫu 3
    ├── 02_Video_Thuyet_Trinh_Demo/
    │   ├── Stork_Hunting_Demo.mp4                      # Video demo Full HD 1080p + Voice Nam (1m33s)
    │   └── Link_Video_Demo.pdf                         # Thông tin & đường dẫn video
    ├── 03_Prompt_Log_Day_Du.pdf                        # System Prompt & Prompt Log đầy đủ
    ├── 04_Ban_Ke_Khai_Cong_Cu_AI_Va_Cong_Nghe.pdf      # Kê khai AI, mô hình, SDK, Dataset & API
    ├── 05_Ban_Game_Choi_Duoc_Va_Huong_Dan.pdf          # Link chơi trực tuyến & hướng dẫn chi tiết
    └── 06_Bang_Ke_Tai_Nguyen_Asset_Va_Ban_Quyen.pdf    # Bảng kê Asset (AI vs tự làm) & Giấy phép
```

---

## 🚀 Chạy dự án & Kiểm thử nhanh

```bash
# 1. Di chuyển vào thư mục mã nguồn
cd code

# 2. Cài đặt dependencies
flutter pub get

# 3. Kiểm tra phân tích tĩnh & chạy 25 bài kiểm thử tự động
flutter analyze
flutter test

# 4. Chạy trên trình duyệt Chrome (hoặc thiết bị Android/iOS)
flutter run -d chrome
```

🌐 **Trải nghiệm trực tuyến ngay:** [https://co-go-dtu.vercel.app](https://co-go-dtu.vercel.app)

---

## 👥 Đội thi dự thi Bảng C (Mã hồ sơ: C-001)

| STT | Họ và tên | MSSV | Lớp | Khoa / Đơn vị |
| :---: | :--- | :---: | :---: | :--- |
| 1 | **Khải Trần Duy** *(Đội trưởng)* | `32311570033` | K32MCS1 | LCĐ Khoa Khoa học Máy tính |
| 2 | **Phan Ánh** | `30214633804` | 30TMT1 | LCĐ Khoa Kỹ thuật Mạng máy tính & Truyền thông |
| 3 | **Phan Gia Khiêm** | `31211157432` | K31CMU-TPM4 | LCĐ Khoa Công nghệ phần mềm Việt - Mỹ (CMU) |
| 4 | **Trần Trương Tấn Dũng** | `31211144558` | K31CMU-TPM4 | LCĐ Khoa Công nghệ phần mềm Việt - Mỹ (CMU) |
| 5 | **Nguyễn Trần Thị Phương Linh** | `31201562103` | K31CMU-TPM4 | LCĐ Khoa Công nghệ phần mềm Việt - Mỹ (CMU) |

---

## 📄 Giấy phép

Mã nguồn dự án được phát hành theo giấy phép **MIT License** — Thuộc sở hữu nhóm sinh viên dự thi Đại học Duy Tân.
