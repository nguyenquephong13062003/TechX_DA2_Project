# TechX – Task 1: Nhận dữ liệu, nghiệp vụ và ý nghĩa dữ liệu

## 1. Nhận dữ liệu

| Hạng mục | Kết quả |
|---|---|
| Nguồn | `Khóa_Học_Quan_Tâm_Courses_of_Interest_Table.xlsx`, 1 sheet |
| Kích thước gốc | 18.978 dòng × 13 cột |
| Phạm vi thời gian | 29/12/2023 → 03/12/2024 |
| Đơn vị dữ liệu | 1 dòng = 1 lead (một lần khách hàng để lại thông tin quan tâm khóa học) |
| Sau làm sạch | 18.976 dòng × 29 cột (`techx_clean.csv` / `.xlsx`) |

### Vấn đề chất lượng phát hiện và cách xử lý

| # | Vấn đề | Quy mô | Xử lý |
|---|---|---|---|
| 1 | Số `0` dùng thay cho giá trị trống | 15.885 ô (tư vấn), 12.769 (chốt), 3.750 (MKT), 1.600 (level)… | Ngày → NULL; phân loại → nhãn “Chưa xác định / Chưa xử lý” |
| 2 | Cột thời gian lẫn chữ và số, kiểu text | 3 cột | Ép kiểu datetime `yyyy/MM/dd HH:mm` |
| 3 | `ID` gộp “Khách hàng-Tư vấn viên” | toàn bộ | Tách theo dấu `-` cuối cùng; 702 dòng thiếu tư vấn viên → “Chưa phân công” |
| 4 | Bản ghi vỡ, lệch cột (STT 7808) | 1 | Xóa |
| 5 | Bản ghi trùng hoàn toàn | 1 | Xóa |
| 6 | Cùng `ID` xuất hiện nhiều lần, khác ngày | 715 dòng / 373 ID | Giữ (lead đăng ký lại), gắn cờ `lead_lap_lai` |
| 7 | Ngày chốt sale sớm hơn ngày tư vấn | 161 | Giữ, gắn cờ `loi_thu_tu_thoi_gian`, không dùng tính thời gian tư vấn → chốt |
| 8 | `hieu_suat` không rõ nghĩa (95% = 0, còn lại giống số ngày kiểu Excel) | — | Bỏ cột |
| 9 | `check_zalo`, `tao_lich_tu_van` gần như hằng số (99,99%) | — | Giữ dạng cờ 0/1, không dùng làm chiều phân tích |
| 10 | Lỗi chính tả `TechX Cetificate`, `unknow` | 16 / 6.508 | Sửa |

## 2. Quy trình nghiệp vụ (suy ra từ dữ liệu)

```
Lead đăng ký quan tâm khóa học (ngay_tao)
   → Marketing chăm sóc: Chăm sóc vòng 1 → vòng 2 | Thu hồi | Điều chuyển   (MKT_xu_ly_data)
   → Tạo lịch & chuyển sang tư vấn (thoi_gian_chuyen_sang_tu_van)
   → Chuyển sang chốt sale (thoi_gian_chuyen_sang_chot_sale)
```

Lưu ý: 5.154 lead có mốc chốt sale nhưng không có mốc tư vấn, nên mốc tư vấn **không phải bước bắt buộc** trước chốt sale. Trạng thái phễu được xác định theo mốc xa nhất mà lead đạt tới.

### Nhu cầu dữ liệu theo bộ phận

| Bộ phận | Câu hỏi họ cần trả lời | Dữ liệu dùng |
|---|---|---|
| Marketing | Khóa nào thu hút nhiều lead? Lead nào chưa được xử lý? Bao nhiêu bị thu hồi? | khoa_hoc, trang_thai_mkt, cam_xuc, ngay_tao |
| Sales / Tư vấn | Tỷ lệ chốt thế nào, ai chốt tốt, mất bao lâu để chốt? | tu_van_vien, da_chot_sale, so_ngay_* |
| Chăm sóc KH | Lead chờ bao lâu chưa được liên hệ? Lead tích cực nào chưa chốt? | ngay_tao, trang_thai_pheu, cam_xuc |
| Ban giám đốc | Xu hướng lead và doanh số theo tháng/quý | thang, quy, da_chot_sale |

## 3. Từ điển dữ liệu (bảng sạch)

| Cột | Ý nghĩa | Loại | Kiểu |
|---|---|---|---|
| lead_id | Khóa chính mới, đánh số theo thời gian | Định danh | INT |
| id_goc | ID gốc “Khách hàng-Tư vấn viên” | Định danh | Text |
| ten_khach_hang | Tên khách hàng | Định tính | Text |
| tu_van_vien | Nhân viên nhận/xử lý lead | Định tính (danh nghĩa) | Text |
| khoa_hoc | Tên khóa học quan tâm (PCIC, Data Analyst, Fukuoka…) | Định tính | Text |
| level_khoa_hoc | Level khóa học (Khóa A–G) | Định tính (thứ bậc) | Text |
| ngay_tao | Thời điểm tạo/nhận lead | Thời gian | DateTime |
| ngay_tu_van | Thời điểm chuyển sang tư vấn | Thời gian | DateTime, NULL nếu chưa |
| ngay_chot_sale | Thời điểm chuyển sang chốt sale | Thời gian | DateTime, NULL nếu chưa |
| nam, quy, thang, tuan_bat_dau | Cột thời gian dẫn xuất | Thời gian | |
| so_ngay_den_tu_van | Số ngày từ tạo lead → tư vấn | Định lượng | Decimal |
| so_ngay_den_chot_sale | Số ngày từ tạo lead → chốt sale | Định lượng | Decimal |
| so_ngay_tu_van_den_chot | Số ngày tư vấn → chốt (chỉ bản ghi hợp lệ) | Định lượng | Decimal |
| da_tu_van / da_chot_sale | Cờ đã đạt mốc | Định lượng (nhị phân) | 0/1 |
| trang_thai_pheu | Chưa tư vấn / Đã tư vấn / Đã chốt sale | Định tính (thứ bậc) | Text |
| trang_thai_mkt | Chăm sóc vòng 1, vòng 2, Thu hồi, Điều chuyển, Chưa xử lý | Định tính | Text |
| nha_mang | Viettel / Vina / Mobi / Khác | Định tính | Text |
| co_zalo, co_lich_tu_van | Có Zalo / có lịch tư vấn | Nhị phân | 0/1 |
| cam_xuc | Cảm xúc từ ghi chú: Tích cực / Tiêu cực / Chưa xác định | Định tính | Text |
| so_lan_dang_ky, lead_lap_lai | Số lần ID xuất hiện / cờ đăng ký lại | Định lượng / nhị phân | INT |
| loi_thu_tu_thoi_gian, ngoai_lai_chot_sale | Cờ chất lượng dữ liệu | Nhị phân | 0/1 |

### Mối quan hệ giữa các thuộc tính và KPI
- `khoa_hoc` ↔ `level_khoa_hoc`: gần như 1–1 (PCIC = Khóa E, Full time = Khóa A, Part time = Khóa B, AI = Khóa G, Data Analyst = Khóa F, Fukuoka = Khóa C, TechX Certificate = Khóa D). Riêng 1.239 lead Data Analyst chưa có level.
- `tu_van_vien` → tỷ lệ chốt: khác biệt rất lớn giữa các nhân viên (0% → 76%), đây là yếu tố tác động mạnh nhất.
- `trang_thai_mkt` → tỷ lệ chốt: lead “Chưa xử lý” chốt 23,6%, thấp hơn nhiều so với “Chăm sóc vòng 1” (35,5%) và chờ lâu hơn (trung vị 35 ngày so với 5 ngày).
- `khoa_hoc` → thời gian chốt: PCIC chốt nhanh (trung vị 5 ngày), Fukuoka chậm (54 ngày).
- `nha_mang`, `cam_xuc`: ảnh hưởng nhỏ; lead nhà mạng “Khác” chốt thấp hơn (25% so với 32–34%).

## 4. KPI

| Nhóm | KPI | Công thức | Mục đích |
|---|---|---|---|
| Marketing | Số lead mới | COUNT(lead) theo kỳ | Quy mô thu hút |
| Marketing | Tỷ lệ lead chưa xử lý | Lead `Chưa xử lý` / tổng | Năng lực xử lý data |
| Marketing | Tỷ lệ thu hồi | Lead `Thu hồi` / tổng | Chất lượng data |
| Sales | Tỷ lệ chuyển sang tư vấn | SUM(da_tu_van) / tổng | Hiệu quả phễu đầu |
| Sales | **Tỷ lệ chốt sale** (KPI chính) | SUM(da_chot_sale) / tổng | Hiệu quả chuyển đổi |
| Sales | Thời gian đến chốt (trung vị) | MEDIAN(so_ngay_den_chot_sale) | Tốc độ bán hàng |
| CSKH | Thời gian đến tư vấn | AVG/MEDIAN(so_ngay_den_tu_van) | Tốc độ phản hồi |
| CSKH | Lead nóng chưa chốt | cam_xuc = Tích cực và chưa chốt | Danh sách ưu tiên gọi lại |
| Nhân sự | Tỷ lệ chốt theo nhân viên | theo tu_van_vien, tối thiểu 100 lead | Đánh giá, coaching |

Liên kết KPI: Lead mới × Tỷ lệ chốt = Số chốt sale. Tỷ lệ chốt chịu tác động của tốc độ xử lý (lead chưa xử lý/chờ lâu chốt kém) và của nhân viên phụ trách.

## 5. Yêu cầu báo cáo

| Báo cáo | Tần suất | Chỉ số |
|---|---|---|
| Vận hành phễu | Hàng tuần | Lead mới, lead chưa xử lý, lead chờ > 7 ngày, lead nóng chưa chốt |
| Hiệu suất kinh doanh | Hàng tháng | Lead, tỷ lệ tư vấn, tỷ lệ chốt, thời gian chốt, MoM; theo khóa học & nhân viên |
| Chiến lược | Hàng quý / theo yêu cầu | Xu hướng theo quý, cơ cấu khóa học, phân tích nhân viên top/bottom, chất lượng data |

## 6. Bộ câu hỏi phân tích (theo ưu tiên)

**Ưu tiên 1 – Cơ bản**
1. Số lead và tỷ lệ chốt theo tháng tăng hay giảm?
2. Khóa học nào có nhiều lead nhất và tỷ lệ chốt cao nhất?
3. Phễu chuyển đổi: bao nhiêu % lead được tư vấn, bao nhiêu % chốt?
4. Thời gian trung bình / trung vị từ tạo lead đến chốt sale là bao lâu?

**Ưu tiên 2 – Chẩn đoán**

5. Nhân viên nào có tỷ lệ chốt cao/thấp nhất, chênh lệch do đâu (khóa học phụ trách, tốc độ xử lý)?
6. Lead “Chưa xử lý” hoặc chờ lâu có tỷ lệ chốt thấp hơn bao nhiêu?
7. Vì sao tỷ lệ chốt giảm mạnh từ tháng 10 sang 11/2024?
8. Nhà mạng hoặc cảm xúc trong ghi chú có liên quan tới khả năng chốt không?

**Ưu tiên 3 – Chuyên sâu / hành động**

9. Yếu tố nào tác động lớn nhất đến tỷ lệ chốt sale (nhân viên, khóa học, tốc độ xử lý)?
10. Nên phân bổ lead cho nhân viên nào để tối đa số chốt?
11. Những lead tích cực nào chưa chốt cần ưu tiên gọi lại tuần này?

Cách cập nhật: sau mỗi kỳ báo cáo tháng, đánh giá lại câu hỏi ưu tiên 2–3 dựa trên kết quả, bổ sung câu hỏi mới nếu có biến động lớn.
