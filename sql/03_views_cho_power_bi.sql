/* =====================================================================
   TechX – Task 3 | 03. View tổng hợp để kết nối Power BI
   Power BI → Get Data → SQL Server → database TechX_CRM → chọn các view vw_*
   ===================================================================== */
USE TechX_CRM;
GO

-- Bảng sự kiện chính cho dashboard (chỉ các cột cần dùng)
CREATE OR ALTER VIEW dbo.vw_fact_leads AS
SELECT lead_id, id_goc, ten_khach_hang, tu_van_vien, khoa_hoc, level_khoa_hoc,
       ngay_tao, CAST(ngay_tao AS DATE) AS ngay, ngay_tu_van, ngay_chot_sale,
       nam, quy, thang, tuan_bat_dau,
       so_ngay_den_tu_van, so_ngay_den_chot_sale, so_ngay_tu_van_den_chot,
       da_tu_van, da_chot_sale, trang_thai_pheu, trang_thai_mkt,
       nha_mang, co_zalo, cam_xuc, lead_lap_lai, loi_thu_tu_thoi_gian, ngoai_lai_chot_sale
FROM dbo.leads;
GO

-- KPI theo tháng
CREATE OR ALTER VIEW dbo.vw_kpi_thang AS
SELECT thang,
       COUNT(*)                                                  AS so_lead,
       SUM(da_tu_van)                                            AS so_tu_van,
       SUM(da_chot_sale)                                         AS so_chot,
       CAST(100.0 * SUM(da_tu_van)    / COUNT(*) AS DECIMAL(5,2)) AS ty_le_tu_van_pct,
       CAST(100.0 * SUM(da_chot_sale) / COUNT(*) AS DECIMAL(5,2)) AS ty_le_chot_pct,
       CAST(AVG(so_ngay_den_chot_sale) AS DECIMAL(6,2))          AS tb_ngay_den_chot
FROM dbo.leads
GROUP BY thang;
GO

-- Hiệu suất nhân viên
CREATE OR ALTER VIEW dbo.vw_hieu_suat_nhan_vien AS
SELECT tu_van_vien,
       COUNT(*)                                                  AS so_lead,
       SUM(da_chot_sale)                                         AS so_chot,
       CAST(100.0 * SUM(da_chot_sale) / COUNT(*) AS DECIMAL(5,2)) AS ty_le_chot_pct,
       CAST(AVG(so_ngay_den_chot_sale) AS DECIMAL(6,2))          AS tb_ngay_den_chot,
       SUM(CASE WHEN trang_thai_mkt = N'Thu hồi' THEN 1 ELSE 0 END) AS so_thu_hoi
FROM dbo.leads
GROUP BY tu_van_vien;
GO

-- Khóa học × trạng thái phễu
CREATE OR ALTER VIEW dbo.vw_khoa_hoc_pheu AS
SELECT khoa_hoc, level_khoa_hoc, trang_thai_pheu, COUNT(*) AS so_lead
FROM dbo.leads
GROUP BY khoa_hoc, level_khoa_hoc, trang_thai_pheu;
GO

-- Bảng lịch (Date dimension) cho time intelligence
CREATE OR ALTER VIEW dbo.vw_dim_date AS
WITH bien AS (
    SELECT CAST(MIN(ngay_tao) AS DATE) AS ngay_dau,
           DATEDIFF(DAY, MIN(ngay_tao), MAX(ngay_tao)) AS so_ngay
    FROM dbo.leads
), d AS (
    SELECT DATEADD(DAY, s.value, b.ngay_dau) AS ngay
    FROM bien b
    CROSS APPLY GENERATE_SERIES(0, b.so_ngay) s   -- SQL Server 2022+
)
SELECT ngay,
       YEAR(ngay)                     AS nam,
       DATEPART(QUARTER, ngay)        AS quy,
       MONTH(ngay)                    AS thang_so,
       FORMAT(ngay, 'yyyy-MM')        AS thang,
       DATEPART(ISO_WEEK, ngay)       AS tuan_iso,
       DATENAME(WEEKDAY, ngay)        AS thu
FROM d;
GO
