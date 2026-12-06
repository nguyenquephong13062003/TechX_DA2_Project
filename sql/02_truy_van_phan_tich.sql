/* =====================================================================
   TechX – Task 3 | 02. Bộ 50 truy vấn phân tích (SQL Server 2022+)
   Bảng: dbo.leads (tạo bởi 01_tao_bang_va_import.sql)

   QUY ƯỚC ÁNH XẠ (dữ liệu thực tế không có một số cột mà đề bài nhắc tới):
   ┌──────────────────────────────┬────────────────────────────────────────────┐
   │ Khái niệm trong đề bài        │ Cột dùng thay thế                          │
   ├──────────────────────────────┼────────────────────────────────────────────┤
   │ Khách hàng                    │ ten_khach_hang (+ id_goc để định danh)     │
   │ Người nhận / NV marketing /   │ tu_van_vien (phần sau dấu '-' của ID)      │
   │   nhân viên tư vấn            │                                            │
   │ Ngày tạo / ngày nhận dữ liệu  │ ngay_tao                                   │
   │ Lịch tư vấn được tạo          │ ngay_tu_van                                │
   │ Nguồn Data                    │ khoa_hoc  (chương trình sinh ra lead)       │
   │ Kênh đăng ký                  │ nha_mang  (kênh liên lạc của lead)          │
   │ Trạng thái                    │ trang_thai_pheu (Chưa tư vấn/Đã tư vấn/     │
   │                               │   Đã chốt sale) + trang_thai_mkt           │
   │ "Đang xử lý"                  │ trang_thai_mkt IN (Chăm sóc vòng 1, 2)     │
   │ "Đã hoàn tất"                 │ trang_thai_pheu = 'Đã chốt sale'           │
   │ Ghi chú Marketing             │ cam_xuc (đánh giá cảm xúc từ ghi chú)      │
   │ Hiệu suất                     │ tỷ lệ chốt sale = SUM(da_chot_sale)/COUNT  │
   │ Facebook_ID                   │ KHÔNG CÓ – thay bằng "thiếu kênh liên hệ"  │
   └──────────────────────────────┴────────────────────────────────────────────┘
   "Hôm nay" = ngày tạo lead mới nhất trong dữ liệu (03/12/2024), để các truy vấn
   "7 ngày gần nhất / tháng này / quý này" có kết quả. Muốn dùng ngày thực tế:
   SET @HomNay = CAST(GETDATE() AS DATE).
   Chạy cả file một lần (không có GO ở giữa) để biến @HomNay dùng được ở mọi câu.
   ===================================================================== */
USE TechX_CRM;
SET DATEFIRST 1;  -- tuần bắt đầu thứ Hai

DECLARE @HomNay      DATE = (SELECT CAST(MAX(ngay_tao) AS DATE) FROM dbo.leads);
DECLARE @DauThang    DATE = DATEFROMPARTS(YEAR(@HomNay), MONTH(@HomNay), 1);
DECLARE @DauThangTruoc DATE = DATEADD(MONTH, -1, @DauThang);
DECLARE @DauQuy      DATE = DATEADD(QUARTER, DATEDIFF(QUARTER, 0, @HomNay), 0);
DECLARE @DauTuanNay  DATE = DATEADD(DAY, 1 - DATEPART(WEEKDAY, @HomNay), @HomNay);

/* =====================================================================
   NHÓM 1. KHÁCH HÀNG VÀ KHÓA HỌC
   ===================================================================== */

-- 1.1 Danh sách khách hàng cùng thông tin khóa học quan tâm
SELECT lead_id, ten_khach_hang, khoa_hoc, level_khoa_hoc, ngay_tao, trang_thai_pheu
FROM dbo.leads
ORDER BY ngay_tao DESC;

-- 1.2 Tổng số khách hàng theo từng khóa học (lead và khách hàng duy nhất)
SELECT khoa_hoc,
       COUNT(*)               AS so_lead,
       COUNT(DISTINCT id_goc) AS so_khach_hang,
       CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,2)) AS ty_trong_pct
FROM dbo.leads
GROUP BY khoa_hoc
ORDER BY so_lead DESC;

-- 1.3 Khách hàng không có Facebook_ID
--     (Không có cột Facebook_ID → liệt kê lead thiếu thông tin kênh liên hệ:
--      nhà mạng không xác định HOẶC không có Zalo)
SELECT lead_id, ten_khach_hang, nha_mang, co_zalo, ngay_tao
FROM dbo.leads
WHERE nha_mang = N'Khác' OR co_zalo = 0;

-- 1.4 Khách hàng quan tâm nhiều hơn một khóa học
SELECT id_goc, ten_khach_hang,
       COUNT(DISTINCT khoa_hoc)                      AS so_khoa_quan_tam,
       STRING_AGG(khoa_hoc, N', ') WITHIN GROUP (ORDER BY khoa_hoc) AS danh_sach_khoa
FROM (SELECT DISTINCT id_goc, ten_khach_hang, khoa_hoc FROM dbo.leads) t
GROUP BY id_goc, ten_khach_hang
HAVING COUNT(DISTINCT khoa_hoc) > 1
ORDER BY so_khoa_quan_tam DESC;

-- 1.5 Khách hàng theo từng nhà mạng
SELECT nha_mang, COUNT(*) AS so_lead,
       CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,2)) AS ty_trong_pct
FROM dbo.leads
GROUP BY nha_mang
ORDER BY so_lead DESC;

-- 1.6 Khách hàng có sử dụng Zalo để tư vấn
SELECT lead_id, ten_khach_hang, tu_van_vien, khoa_hoc, ngay_tao
FROM dbo.leads
WHERE co_zalo = 1;

-- 1.7 Khách hàng đăng ký qua các kênh khác nhau theo từng tháng (kênh = nha_mang)
SELECT thang,
       SUM(CASE WHEN nha_mang = N'Viettel' THEN 1 ELSE 0 END) AS Viettel,
       SUM(CASE WHEN nha_mang = N'Vina'    THEN 1 ELSE 0 END) AS Vina,
       SUM(CASE WHEN nha_mang = N'Mobi'    THEN 1 ELSE 0 END) AS Mobi,
       SUM(CASE WHEN nha_mang = N'Khác'    THEN 1 ELSE 0 END) AS Khac,
       COUNT(*) AS tong
FROM dbo.leads
GROUP BY thang
ORDER BY thang;

-- 1.8 Danh sách khách hàng cùng ngày tạo dữ liệu và người nhận
SELECT lead_id, ten_khach_hang, ngay_tao, tu_van_vien AS nguoi_nhan
FROM dbo.leads
ORDER BY ngay_tao DESC;

-- 1.9 Khách hàng chưa có ghi chú marketing (cảm xúc chưa xác định)
SELECT lead_id, ten_khach_hang, tu_van_vien, trang_thai_mkt, ngay_tao
FROM dbo.leads
WHERE cam_xuc = N'Chưa xác định';

-- 1.10 Khách hàng được tạo trong vòng 7 ngày gần nhất
SELECT lead_id, ten_khach_hang, khoa_hoc, tu_van_vien, ngay_tao
FROM dbo.leads
WHERE ngay_tao >= DATEADD(DAY, -6, @HomNay)
ORDER BY ngay_tao DESC;

/* =====================================================================
   NHÓM 2. NGUỒN DỮ LIỆU VÀ KÊNH ĐĂNG KÝ
   (Nguồn Data = khoa_hoc, Kênh đăng ký = nha_mang)
   ===================================================================== */

-- 2.1 Số khách hàng từ từng Nguồn Data theo tháng
SELECT thang, khoa_hoc AS nguon_data, COUNT(*) AS so_lead
FROM dbo.leads
GROUP BY thang, khoa_hoc
ORDER BY thang, so_lead DESC;

-- 2.2 Tỷ lệ khách hàng theo từng Kênh đăng ký
SELECT nha_mang AS kenh_dang_ky, COUNT(*) AS so_lead,
       CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,2)) AS ty_le_pct
FROM dbo.leads
GROUP BY nha_mang
ORDER BY so_lead DESC;

-- 2.3 Nguồn dữ liệu KHÔNG tạo ra khách hàng nào trong tháng trước
SELECT DISTINCT n.khoa_hoc AS nguon_data
FROM dbo.leads n
WHERE NOT EXISTS (
    SELECT 1 FROM dbo.leads l
    WHERE l.khoa_hoc = n.khoa_hoc
      AND l.ngay_tao >= @DauThangTruoc AND l.ngay_tao < @DauThang);

-- 2.4 Số khách hàng theo tuần nhận dữ liệu từ từng kênh
SELECT tuan_bat_dau, nha_mang AS kenh_dang_ky, COUNT(*) AS so_lead
FROM dbo.leads
GROUP BY tuan_bat_dau, nha_mang
ORDER BY tuan_bat_dau, kenh_dang_ky;

-- 2.5 Kênh đăng ký có tỷ lệ chuyển sang tư vấn cao nhất
SELECT nha_mang AS kenh_dang_ky, COUNT(*) AS so_lead, SUM(da_tu_van) AS so_tu_van,
       CAST(100.0 * SUM(da_tu_van) / COUNT(*) AS DECIMAL(5,2)) AS ty_le_tu_van_pct
FROM dbo.leads
GROUP BY nha_mang
ORDER BY ty_le_tu_van_pct DESC;

-- 2.6 So sánh số khách hàng giữa các kênh trong quý hiện tại và quý trước
SELECT nha_mang AS kenh_dang_ky,
       SUM(CASE WHEN ngay_tao >= @DauQuy THEN 1 ELSE 0 END) AS quy_hien_tai,
       SUM(CASE WHEN ngay_tao >= DATEADD(QUARTER, -1, @DauQuy) AND ngay_tao < @DauQuy THEN 1 ELSE 0 END) AS quy_truoc
FROM dbo.leads
GROUP BY nha_mang
ORDER BY quy_hien_tai DESC;

-- 2.7 Tổng hợp khách hàng theo năm dựa trên nguồn và kênh
SELECT nam, khoa_hoc AS nguon_data, nha_mang AS kenh_dang_ky,
       COUNT(*) AS so_lead, SUM(da_chot_sale) AS so_chot
FROM dbo.leads
GROUP BY nam, khoa_hoc, nha_mang
ORDER BY nam, so_lead DESC;

-- 2.8 Nguồn dữ liệu có hiệu suất (tỷ lệ chốt) dưới mức trung bình chung
WITH nguon AS (
    SELECT khoa_hoc, COUNT(*) AS so_lead,
           1.0 * SUM(da_chot_sale) / COUNT(*) AS ty_le_chot
    FROM dbo.leads GROUP BY khoa_hoc
)
SELECT khoa_hoc AS nguon_data, so_lead,
       CAST(100 * ty_le_chot AS DECIMAL(5,2)) AS ty_le_chot_pct,
       CAST(100 * (SELECT 1.0 * SUM(da_chot_sale) / COUNT(*) FROM dbo.leads) AS DECIMAL(5,2)) AS trung_binh_pct
FROM nguon
WHERE ty_le_chot < (SELECT 1.0 * SUM(da_chot_sale) / COUNT(*) FROM dbo.leads)
ORDER BY ty_le_chot;

-- 2.9 Phân bổ khách hàng theo kênh đăng ký theo tuần (% trong tuần)
SELECT tuan_bat_dau, nha_mang AS kenh_dang_ky, COUNT(*) AS so_lead,
       CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY tuan_bat_dau) AS DECIMAL(5,2)) AS ty_trong_tuan_pct
FROM dbo.leads
GROUP BY tuan_bat_dau, nha_mang
ORDER BY tuan_bat_dau, so_lead DESC;

-- 2.10 Khách hàng từ một kênh cụ thể có trạng thái "Đang xử lý"
DECLARE @Kenh NVARCHAR(20) = N'Viettel';
SELECT lead_id, ten_khach_hang, tu_van_vien, trang_thai_mkt, ngay_tao
FROM dbo.leads
WHERE nha_mang = @Kenh
  AND trang_thai_mkt IN (N'Chăm sóc vòng 1', N'Chăm sóc vòng 2')
  AND da_chot_sale = 0;

/* =====================================================================
   NHÓM 3. HIỆU SUẤT TƯ VẤN VÀ CHỐT SALE
   ===================================================================== */

-- 3.1 Thời gian trung bình từ tư vấn sang chốt sale (bỏ bản ghi lỗi thứ tự thời gian)
SELECT COUNT(*) AS so_ban_ghi,
       CAST(AVG(so_ngay_tu_van_den_chot) AS DECIMAL(6,2)) AS tb_ngay,
       (SELECT DISTINCT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY so_ngay_tu_van_den_chot) OVER ()
        FROM dbo.leads WHERE so_ngay_tu_van_den_chot IS NOT NULL) AS trung_vi_ngay
FROM dbo.leads
WHERE so_ngay_tu_van_den_chot IS NOT NULL;

-- 3.2 Khách hàng chốt sale thành công trong vòng 30 ngày kể từ khi tạo
SELECT lead_id, ten_khach_hang, khoa_hoc, tu_van_vien, ngay_tao, ngay_chot_sale, so_ngay_den_chot_sale
FROM dbo.leads
WHERE da_chot_sale = 1 AND so_ngay_den_chot_sale <= 30
ORDER BY so_ngay_den_chot_sale;

-- 3.3 So sánh hiệu suất nhân viên theo nguồn dữ liệu
SELECT tu_van_vien, khoa_hoc AS nguon_data, COUNT(*) AS so_lead, SUM(da_chot_sale) AS so_chot,
       CAST(100.0 * SUM(da_chot_sale) / COUNT(*) AS DECIMAL(5,2)) AS ty_le_chot_pct
FROM dbo.leads
GROUP BY tu_van_vien, khoa_hoc
HAVING COUNT(*) >= 30
ORDER BY tu_van_vien, ty_le_chot_pct DESC;

-- 3.4 Top 20 khách hàng mất nhiều thời gian chuyển sang tư vấn nhất
SELECT TOP (20) lead_id, ten_khach_hang, tu_van_vien, ngay_tao, ngay_tu_van, so_ngay_den_tu_van
FROM dbo.leads
WHERE so_ngay_den_tu_van IS NOT NULL
ORDER BY so_ngay_den_tu_van DESC;

-- 3.5 Khách hàng có thời gian chốt sale dưới 7 ngày
SELECT lead_id, ten_khach_hang, khoa_hoc, tu_van_vien, so_ngay_den_chot_sale
FROM dbo.leads
WHERE da_chot_sale = 1 AND so_ngay_den_chot_sale < 7
ORDER BY so_ngay_den_chot_sale;

-- 3.6 Hiệu suất trung bình theo từng kênh đăng ký
SELECT nha_mang AS kenh_dang_ky, COUNT(*) AS so_lead,
       CAST(100.0 * SUM(da_tu_van)    / COUNT(*) AS DECIMAL(5,2)) AS ty_le_tu_van_pct,
       CAST(100.0 * SUM(da_chot_sale) / COUNT(*) AS DECIMAL(5,2)) AS ty_le_chot_pct,
       CAST(AVG(so_ngay_den_chot_sale) AS DECIMAL(6,2))          AS tb_ngay_den_chot
FROM dbo.leads
GROUP BY nha_mang
ORDER BY ty_le_chot_pct DESC;

-- 3.7 Top 10 nhân viên có hiệu suất cao nhất (tối thiểu 100 lead)
SELECT TOP (10) tu_van_vien, COUNT(*) AS so_lead, SUM(da_chot_sale) AS so_chot,
       CAST(100.0 * SUM(da_chot_sale) / COUNT(*) AS DECIMAL(5,2)) AS ty_le_chot_pct,
       CAST(AVG(so_ngay_den_chot_sale) AS DECIMAL(6,2)) AS tb_ngay_den_chot
FROM dbo.leads
WHERE tu_van_vien <> N'Chưa phân công'
GROUP BY tu_van_vien
HAVING COUNT(*) >= 100
ORDER BY ty_le_chot_pct DESC;

-- 3.8 Khác biệt thời gian chốt sale theo từng khóa học
SELECT DISTINCT khoa_hoc,
       COUNT(*) OVER (PARTITION BY khoa_hoc) AS so_chot,
       CAST(AVG(so_ngay_den_chot_sale) OVER (PARTITION BY khoa_hoc) AS DECIMAL(6,2)) AS tb_ngay,
       CAST(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY so_ngay_den_chot_sale)
            OVER (PARTITION BY khoa_hoc) AS DECIMAL(6,2)) AS trung_vi_ngay,
       MIN(so_ngay_den_chot_sale) OVER (PARTITION BY khoa_hoc) AS min_ngay,
       MAX(so_ngay_den_chot_sale) OVER (PARTITION BY khoa_hoc) AS max_ngay
FROM dbo.leads
WHERE da_chot_sale = 1
ORDER BY tb_ngay;

-- 3.9 Tỷ lệ chốt sale thành công theo từng Nguồn Data
SELECT khoa_hoc AS nguon_data, COUNT(*) AS so_lead, SUM(da_chot_sale) AS so_chot,
       CAST(100.0 * SUM(da_chot_sale) / COUNT(*) AS DECIMAL(5,2)) AS ty_le_chot_pct
FROM dbo.leads
GROUP BY khoa_hoc
ORDER BY ty_le_chot_pct DESC;

-- 3.10 Khách hàng chuyển trạng thái thành công (chốt sale) trong 7 ngày qua
SELECT lead_id, ten_khach_hang, tu_van_vien, khoa_hoc, ngay_chot_sale
FROM dbo.leads
WHERE ngay_chot_sale >= DATEADD(DAY, -6, @HomNay)
  AND ngay_chot_sale <  DATEADD(DAY, 1, @HomNay)
ORDER BY ngay_chot_sale DESC;

/* =====================================================================
   NHÓM 4. TỔNG HỢP THEO THỜI GIAN VÀ TRẠNG THÁI
   ===================================================================== */

-- 4.1 Số khách hàng tạo theo tháng và trạng thái (dạng pivot)
SELECT thang,
       SUM(CASE WHEN trang_thai_pheu = N'Chưa tư vấn'  THEN 1 ELSE 0 END) AS chua_tu_van,
       SUM(CASE WHEN trang_thai_pheu = N'Đã tư vấn'    THEN 1 ELSE 0 END) AS da_tu_van,
       SUM(CASE WHEN trang_thai_pheu = N'Đã chốt sale' THEN 1 ELSE 0 END) AS da_chot_sale,
       COUNT(*) AS tong
FROM dbo.leads
GROUP BY thang
ORDER BY thang;

-- 4.2 Lượng khách hàng theo tuần và trạng thái
SELECT tuan_bat_dau, trang_thai_pheu, COUNT(*) AS so_lead
FROM dbo.leads
GROUP BY tuan_bat_dau, trang_thai_pheu
ORDER BY tuan_bat_dau, trang_thai_pheu;

-- 4.3 Khách hàng nhận dữ liệu trong tháng hiện tại
SELECT lead_id, ten_khach_hang, khoa_hoc, tu_van_vien, ngay_tao
FROM dbo.leads
WHERE ngay_tao >= @DauThang AND ngay_tao < DATEADD(MONTH, 1, @DauThang);

-- 4.4 Khách hàng có lịch tư vấn được tạo trong 24 giờ qua
--     (tính từ thời điểm tư vấn muộn nhất trong dữ liệu)
DECLARE @MocTuVan DATETIME2(0) = (SELECT MAX(ngay_tu_van) FROM dbo.leads);
SELECT lead_id, ten_khach_hang, tu_van_vien, ngay_tu_van
FROM dbo.leads
WHERE ngay_tu_van > DATEADD(HOUR, -24, @MocTuVan);

-- 4.5 Khách hàng có trạng thái "Đã hoàn tất" (đã chốt sale)
SELECT lead_id, ten_khach_hang, khoa_hoc, tu_van_vien, ngay_chot_sale
FROM dbo.leads
WHERE trang_thai_pheu = N'Đã chốt sale';

-- 4.6 Tỷ lệ khách hàng theo trạng thái trong từng tuần
SELECT tuan_bat_dau, trang_thai_pheu, COUNT(*) AS so_lead,
       CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY tuan_bat_dau) AS DECIMAL(5,2)) AS ty_le_pct
FROM dbo.leads
GROUP BY tuan_bat_dau, trang_thai_pheu
ORDER BY tuan_bat_dau, trang_thai_pheu;

-- 4.7 Số khách hàng theo trạng thái và hiệu suất của nhân viên
SELECT tu_van_vien,
       SUM(CASE WHEN trang_thai_pheu = N'Chưa tư vấn'  THEN 1 ELSE 0 END) AS chua_tu_van,
       SUM(CASE WHEN trang_thai_pheu = N'Đã tư vấn'    THEN 1 ELSE 0 END) AS da_tu_van,
       SUM(CASE WHEN trang_thai_pheu = N'Đã chốt sale' THEN 1 ELSE 0 END) AS da_chot_sale,
       COUNT(*) AS tong,
       CAST(100.0 * SUM(da_chot_sale) / COUNT(*) AS DECIMAL(5,2)) AS ty_le_chot_pct
FROM dbo.leads
GROUP BY tu_van_vien
ORDER BY tong DESC;

-- 4.8 Top 20 khách hàng ở trạng thái chờ lâu nhất (chưa tư vấn, chưa bị thu hồi)
SELECT TOP (20) lead_id, ten_khach_hang, tu_van_vien, trang_thai_mkt, ngay_tao,
       DATEDIFF(DAY, ngay_tao, @HomNay) AS so_ngay_cho
FROM dbo.leads
WHERE trang_thai_pheu = N'Chưa tư vấn' AND trang_thai_mkt <> N'Thu hồi'
ORDER BY so_ngay_cho DESC;

-- 4.9 Khách hàng đã tư vấn nhưng chưa chốt sale
SELECT lead_id, ten_khach_hang, tu_van_vien, khoa_hoc, ngay_tu_van,
       DATEDIFF(DAY, ngay_tu_van, @HomNay) AS so_ngay_tu_khi_tu_van
FROM dbo.leads
WHERE da_tu_van = 1 AND da_chot_sale = 0
ORDER BY so_ngay_tu_khi_tu_van DESC;

-- 4.10 Số khách hàng theo trạng thái mỗi ngày trong 7 ngày qua
SELECT CAST(ngay_tao AS DATE) AS ngay, trang_thai_pheu, COUNT(*) AS so_lead
FROM dbo.leads
WHERE ngay_tao >= DATEADD(DAY, -6, @HomNay)
GROUP BY CAST(ngay_tao AS DATE), trang_thai_pheu
ORDER BY ngay, trang_thai_pheu;

/* =====================================================================
   NHÓM 5. THÔNG TIN TƯ VẤN VÀ MARKETING
   ===================================================================== */

-- 5.1 Khách hàng được tư vấn trong từng tuần
SELECT DATEADD(DAY, 1 - DATEPART(WEEKDAY, ngay_tu_van), CAST(ngay_tu_van AS DATE)) AS tuan_tu_van,
       COUNT(*) AS so_khach_tu_van
FROM dbo.leads
WHERE ngay_tu_van IS NOT NULL
GROUP BY DATEADD(DAY, 1 - DATEPART(WEEKDAY, ngay_tu_van), CAST(ngay_tu_van AS DATE))
ORDER BY tuan_tu_van;

-- 5.2 Khách hàng có ghi chú marketing (đã đánh giá cảm xúc) trong 30 ngày gần đây
SELECT lead_id, ten_khach_hang, cam_xuc, trang_thai_mkt, ngay_tao
FROM dbo.leads
WHERE cam_xuc <> N'Chưa xác định'
  AND ngay_tao >= DATEADD(DAY, -29, @HomNay)
ORDER BY ngay_tao DESC;

-- 5.3 Khách hàng có thông tin tư vấn chưa hoàn tất
--     (đã có lịch tư vấn nhưng chưa có ngày tư vấn và chưa chốt)
SELECT lead_id, ten_khach_hang, tu_van_vien, trang_thai_mkt, ngay_tao
FROM dbo.leads
WHERE co_lich_tu_van = 1 AND da_tu_van = 0 AND da_chot_sale = 0;

-- 5.4 Khách hàng có lịch tư vấn cập nhật lần cuối trong tháng này
SELECT lead_id, ten_khach_hang, tu_van_vien,
       COALESCE(ngay_chot_sale, ngay_tu_van) AS lan_cap_nhat_cuoi
FROM dbo.leads
WHERE COALESCE(ngay_chot_sale, ngay_tu_van) >= @DauThang;

-- 5.5 Thời gian trung bình từ khi nhận dữ liệu đến khi tư vấn (theo tháng nhận)
SELECT thang, COUNT(so_ngay_den_tu_van) AS so_khach_tu_van,
       CAST(AVG(so_ngay_den_tu_van) AS DECIMAL(6,2)) AS tb_ngay_den_tu_van
FROM dbo.leads
GROUP BY thang
ORDER BY thang;

-- 5.6 Khách hàng được marketing xử lý trong từng tháng (theo trạng thái MKT)
SELECT thang,
       SUM(CASE WHEN trang_thai_mkt = N'Chăm sóc vòng 1' THEN 1 ELSE 0 END) AS cham_soc_v1,
       SUM(CASE WHEN trang_thai_mkt = N'Chăm sóc vòng 2' THEN 1 ELSE 0 END) AS cham_soc_v2,
       SUM(CASE WHEN trang_thai_mkt = N'Thu hồi'         THEN 1 ELSE 0 END) AS thu_hoi,
       SUM(CASE WHEN trang_thai_mkt = N'Điều chuyển'     THEN 1 ELSE 0 END) AS dieu_chuyen,
       SUM(CASE WHEN trang_thai_mkt = N'Chưa xử lý'      THEN 1 ELSE 0 END) AS chua_xu_ly
FROM dbo.leads
GROUP BY thang
ORDER BY thang;

-- 5.7 Danh sách khách hàng với đầy đủ thông tin marketing và trạng thái tư vấn
SELECT lead_id, ten_khach_hang, tu_van_vien, khoa_hoc, level_khoa_hoc, nha_mang,
       co_zalo, trang_thai_mkt, cam_xuc, trang_thai_pheu, ngay_tao, ngay_tu_van, ngay_chot_sale
FROM dbo.leads;

-- 5.8 Khách hàng có ghi chú quan trọng từ marketing
--     (Tích cực nhưng chưa chốt = cơ hội nóng cần ưu tiên gọi lại)
SELECT lead_id, ten_khach_hang, tu_van_vien, khoa_hoc, trang_thai_mkt, ngay_tao
FROM dbo.leads
WHERE cam_xuc = N'Tích cực' AND da_chot_sale = 0
ORDER BY ngay_tao DESC;

-- 5.9 Khách hàng đang chờ marketing xử lý
SELECT lead_id, ten_khach_hang, tu_van_vien, khoa_hoc, ngay_tao,
       DATEDIFF(DAY, ngay_tao, @HomNay) AS so_ngay_cho
FROM dbo.leads
WHERE trang_thai_mkt = N'Chưa xử lý' AND da_chot_sale = 0
ORDER BY so_ngay_cho DESC;

-- 5.10 Khác biệt hiệu suất marketing giữa các nhân viên xử lý dữ liệu
WITH nv AS (
    SELECT tu_van_vien, COUNT(*) AS so_lead,
           1.0 * SUM(da_chot_sale) / COUNT(*) AS ty_le_chot,
           AVG(so_ngay_den_chot_sale)         AS tb_ngay_chot,
           1.0 * SUM(CASE WHEN trang_thai_mkt = N'Thu hồi' THEN 1 ELSE 0 END) / COUNT(*) AS ty_le_thu_hoi
    FROM dbo.leads
    WHERE tu_van_vien <> N'Chưa phân công'
    GROUP BY tu_van_vien
    HAVING COUNT(*) >= 100
)
SELECT tu_van_vien, so_lead,
       CAST(100 * ty_le_chot    AS DECIMAL(5,2)) AS ty_le_chot_pct,
       CAST(100 * ty_le_thu_hoi AS DECIMAL(5,2)) AS ty_le_thu_hoi_pct,
       CAST(tb_ngay_chot AS DECIMAL(6,2))        AS tb_ngay_chot,
       CAST(100 * (ty_le_chot - AVG(ty_le_chot) OVER ()) AS DECIMAL(5,2)) AS chenh_lech_vs_tb_pct,
       RANK() OVER (ORDER BY ty_le_chot DESC)    AS xep_hang
FROM nv
ORDER BY xep_hang;
