# TechX – Hướng dẫn dựng file Power BI (.pbix)

Bạn tự tạo file `.pbix` trong Power BI Desktop theo các bước dưới đây, mất khoảng 30–45 phút. Mọi công thức đã viết sẵn để bạn dán vào.

## Bước 1 – Nạp dữ liệu (chọn 1 trong 3 cách)

| Cách | Khi nào dùng | Làm gì |
|---|---|---|
| **A. Power Query làm sạch từ file thô** (phù hợp nhất với Task 2) | Muốn thể hiện kỹ năng làm sạch bằng Power BI | Get Data → Blank Query → Advanced Editor → dán `PowerQuery_LamSach.m` → sửa `FilePath` → đặt tên query `leads` |
| B. File sạch từ Python | Nhanh nhất | Get Data → Excel → `techx_clean.xlsx` → sheet `leads` |
| C. SQL Server | Muốn nối với Task 3 | Get Data → SQL Server → `localhost` / `TechX_CRM` → chọn `vw_fact_leads`, `vw_dim_date` |

Kiểm tra kiểu cột trong Power Query: `ngay_tao`, `ngay_tu_van`, `ngay_chot_sale` là **Date/Time**; các cột `so_ngay_*` là **Decimal**; các cờ `da_*`, `co_*` là **Whole Number**.

## Bước 2 – Bảng lịch & quan hệ

Modeling → New Table:

```DAX
Dim_Date =
ADDCOLUMNS (
    CALENDAR ( DATE ( 2023, 12, 1 ), DATE ( 2024, 12, 31 ) ),
    "Nam", YEAR ( [Date] ),
    "Quy", "Q" & QUARTER ( [Date] ),
    "Thang", FORMAT ( [Date], "yyyy-MM" ),
    "ThangSo", MONTH ( [Date] ),
    "TuanBatDau", [Date] - WEEKDAY ( [Date], 2 ) + 1
)
```

- Nếu dùng cách C, đã có `vw_dim_date`, bỏ qua bảng trên.
- Model view: nối `Dim_Date[Date]` (1) → `leads[ngay]` (*). Nếu dùng file Python (cách B), thêm cột `ngay = DATEVALUE(leads[ngay_tao])` trước.
- Đánh dấu `Dim_Date` là Date table (Table tools → Mark as date table).

## Bước 3 – Measures (tạo bảng rỗng `_Measures` rồi thêm từng measure)

```DAX
Tong Lead = COUNTROWS ( leads )
Khach Hang Duy Nhat = DISTINCTCOUNT ( leads[id_goc] )
So Tu Van = SUM ( leads[da_tu_van] )
So Chot Sale = SUM ( leads[da_chot_sale] )
Ty Le Tu Van = DIVIDE ( [So Tu Van], [Tong Lead] )
Ty Le Chot Sale = DIVIDE ( [So Chot Sale], [Tong Lead] )
TB Ngay Den Tu Van = AVERAGE ( leads[so_ngay_den_tu_van] )
TB Ngay Den Chot = AVERAGE ( leads[so_ngay_den_chot_sale] )
Trung Vi Ngay Den Chot = MEDIAN ( leads[so_ngay_den_chot_sale] )
TB Ngay Tu Van Den Chot = AVERAGE ( leads[so_ngay_tu_van_den_chot] )
Lead Thu Hoi = CALCULATE ( [Tong Lead], leads[trang_thai_mkt] = "Thu hồi" )
Ty Le Thu Hoi = DIVIDE ( [Lead Thu Hoi], [Tong Lead] )
Lead Chua Xu Ly = CALCULATE ( [Tong Lead], leads[trang_thai_mkt] = "Chưa xử lý" )
Lead Nong Chua Chot =
    CALCULATE ( [Tong Lead], leads[cam_xuc] = "Tích cực", leads[da_chot_sale] = 0 )

Lead Thang Truoc = CALCULATE ( [Tong Lead], DATEADD ( Dim_Date[Date], -1, MONTH ) )
Tang Truong Lead MoM = DIVIDE ( [Tong Lead] - [Lead Thang Truoc], [Lead Thang Truoc] )
Ty Le Chot Thang Truoc = CALCULATE ( [Ty Le Chot Sale], DATEADD ( Dim_Date[Date], -1, MONTH ) )
Chenh Lech Ty Le Chot MoM = [Ty Le Chot Sale] - [Ty Le Chot Thang Truoc]
Lead Luy Ke Nam = TOTALYTD ( [Tong Lead], Dim_Date[Date] )

Ty Le Chot TB Toan Cong Ty =
    CALCULATE ( [Ty Le Chot Sale], REMOVEFILTERS ( leads[tu_van_vien] ) )
Xep Hang Nhan Vien =
    IF ( [Tong Lead] >= 100,
         RANKX ( FILTER ( ALL ( leads[tu_van_vien] ), [Tong Lead] >= 100 ),
                 [Ty Le Chot Sale], , DESC ) )
```

Định dạng các measure `Ty Le …`, `Tang Truong …`, `Chenh Lech …` là **Percentage, 1 chữ số thập phân**.

## Bước 4 – Bố cục dashboard (3 trang)

**Trang 1 – Tổng quan**
- 5 thẻ KPI: Tong Lead · Ty Le Tu Van · Ty Le Chot Sale · Trung Vi Ngay Den Chot · Lead Nong Chua Chot
- Biểu đồ cột + đường: trục X `Dim_Date[Thang]`, cột = Tong Lead, đường = Ty Le Chot Sale
- Funnel: `trang_thai_pheu` (Chưa tư vấn → Đã tư vấn → Đã chốt sale)
- Slicer: Thang, khoa_hoc, nha_mang

**Trang 2 – Khóa học & Nguồn**
- Bar ngang: khoa_hoc theo Tong Lead, tooltip Ty Le Chot Sale
- Matrix: khoa_hoc × level_khoa_hoc, giá trị Tong Lead & Ty Le Chot Sale (conditional formatting)
- Box/Column: Trung Vi Ngay Den Chot theo khoa_hoc
- Donut: nha_mang; Stacked bar: cam_xuc × trang_thai_pheu

**Trang 3 – Hiệu suất nhân viên**
- Table: tu_van_vien, Tong Lead, So Chot Sale, Ty Le Chot Sale, TB Ngay Den Chot, Ty Le Thu Hoi, Xep Hang Nhan Vien (lọc Tong Lead ≥ 100)
- Scatter: X = Tong Lead, Y = Ty Le Chot Sale, chi tiết = tu_van_vien; thêm Constant line = Ty Le Chot TB Toan Cong Ty
- Stacked column: trang_thai_mkt theo tháng

## Bước 5 – Lưu
File → Save As → `TechX_Dashboard.pbix`. Nếu muốn nộp gọn: File → Export → Power BI template (`.pbit`).
