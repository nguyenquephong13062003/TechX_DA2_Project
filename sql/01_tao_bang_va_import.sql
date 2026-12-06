/* =====================================================================
   TechX – Task 3 | 01. Tạo database, bảng và import dữ liệu sạch
   SQL Server 2022+
   Đầu vào: techx_clean.csv (xuất từ notebook Task 2, UTF-8, có header)
   ===================================================================== */

IF DB_ID(N'TechX_CRM') IS NULL
    CREATE DATABASE TechX_CRM;
GO
USE TechX_CRM;
GO

DROP TABLE IF EXISTS dbo.leads;
GO

CREATE TABLE dbo.leads (
    lead_id                  INT            NOT NULL PRIMARY KEY,
    stt_goc                  INT            NULL,
    id_goc                   NVARCHAR(255)  NULL,
    ten_khach_hang           NVARCHAR(200)  NULL,
    tu_van_vien              NVARCHAR(100)  NULL,
    khoa_hoc                 NVARCHAR(100)  NULL,
    level_khoa_hoc           NVARCHAR(50)   NULL,
    ngay_tao                 DATETIME2(0)   NOT NULL,   -- ngày nhận/tạo lead
    ngay_tu_van              DATETIME2(0)   NULL,       -- thời điểm chuyển sang tư vấn
    ngay_chot_sale           DATETIME2(0)   NULL,       -- thời điểm chuyển sang chốt sale
    nam                      SMALLINT       NULL,
    quy                      VARCHAR(10)    NULL,
    thang                    CHAR(7)        NULL,       -- yyyy-mm
    tuan_bat_dau             DATE           NULL,       -- thứ Hai của tuần
    so_ngay_den_tu_van       DECIMAL(9,2)   NULL,
    so_ngay_den_chot_sale    DECIMAL(9,2)   NULL,
    so_ngay_tu_van_den_chot  DECIMAL(9,2)   NULL,
    da_tu_van                TINYINT        NOT NULL,
    da_chot_sale             TINYINT        NOT NULL,
    trang_thai_pheu          NVARCHAR(30)   NOT NULL,   -- Chưa tư vấn / Đã tư vấn / Đã chốt sale
    trang_thai_mkt           NVARCHAR(30)   NULL,       -- Chăm sóc vòng 1/2, Thu hồi, Điều chuyển, Chưa xử lý
    nha_mang                 NVARCHAR(20)   NULL,
    co_zalo                  TINYINT        NULL,
    co_lich_tu_van           TINYINT        NULL,
    cam_xuc                  NVARCHAR(20)   NULL,       -- Tích cực / Tiêu cực / Chưa xác định
    so_lan_dang_ky           INT            NULL,
    lead_lap_lai             TINYINT        NULL,
    loi_thu_tu_thoi_gian     TINYINT        NULL,
    ngoai_lai_chot_sale      TINYINT        NULL
);
GO

/* ---- Cách 1: BULK INSERT (đường dẫn là đường dẫn TRÊN MÁY CHỦ SQL Server) ----
   Đổi C:\TechX\techx_clean.csv thành nơi bạn để file.                        */
BULK INSERT dbo.leads
FROM 'C:\TechX\techx_clean.csv'
WITH (
    FORMAT          = 'CSV',
    CODEPAGE        = '65001',     -- UTF-8 để giữ tiếng Việt
    FIRSTROW        = 2,
    FIELDQUOTE      = '"',
    FIELDTERMINATOR = ',',
    ROWTERMINATOR   = '0x0a',
    TABLOCK
);
GO
/* ---- Cách 2 (nếu không có quyền BULK INSERT):
   SSMS → chuột phải database TechX_CRM → Tasks → Import Flat File → chọn techx_clean.csv
   → đặt tên bảng leads (xóa bảng tạo ở trên trước) → kiểm tra kiểu cột như phần CREATE TABLE. */

-- Index phục vụ truy vấn theo thời gian / trạng thái / nhân viên
CREATE INDEX IX_leads_ngay_tao      ON dbo.leads(ngay_tao) INCLUDE (trang_thai_pheu, da_tu_van, da_chot_sale);
CREATE INDEX IX_leads_tu_van_vien   ON dbo.leads(tu_van_vien);
CREATE INDEX IX_leads_khoa_hoc      ON dbo.leads(khoa_hoc);
GO

-- Kiểm tra sau import: kỳ vọng 18.976 dòng, 6.209 chốt sale, 3.092 đã tư vấn
SELECT COUNT(*)                 AS tong_dong,
       SUM(da_tu_van)           AS da_tu_van,
       SUM(da_chot_sale)        AS da_chot_sale,
       MIN(ngay_tao)            AS ngay_dau,
       MAX(ngay_tao)            AS ngay_cuoi,
       COUNT(DISTINCT id_goc)   AS khach_hang_duy_nhat
FROM dbo.leads;
