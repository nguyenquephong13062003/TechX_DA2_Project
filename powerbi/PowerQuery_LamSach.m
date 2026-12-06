// =====================================================================
// TechX – Task 2 (phiên bản Power BI) | Power Query M làm sạch dữ liệu thô
// Cách dùng: Power BI Desktop → Get Data → Blank Query → Advanced Editor
//            → dán toàn bộ đoạn này → đổi FilePath → Done → đặt tên query: leads
// Kết quả giống notebook Python (18.976 dòng).
// =====================================================================
let
    FilePath = "C:\TechX\Khoa_hoc_quan_tam.xlsx",

    // 1. Nhận dữ liệu
    Source   = Excel.Workbook(File.Contents(FilePath), true, true),   // true = dòng 1 là tiêu đề
    Promoted = Source{[Item = "Sheet1", Kind = "Sheet"]}[Data],

    // 2. Trim khoảng trắng thừa ở mọi cột văn bản            (Trim)
    TextCols = {"ID","quan_tam_khoa_hoc","ngay_tao","tao_lich_tu_van","thoi_gian_chuyen_sang_tu_van",
                "thoi_gian_chuyen_sang_chot_sale","MKT_xu_ly_data","nha_mang","check_zalo",
                "quan_tam_khoa_hoc_1","sentimatic"},
    AsText   = Table.TransformColumnTypes(Promoted, List.Transform(TextCols, each {_, type text})),
    Trimmed  = Table.TransformColumns(AsText, List.Transform(TextCols, each {_, Text.Trim, type text})),

    // 3. Replace Values: "0" → null ở các cột thời gian      (Replace Values)
    DateSrc  = {"ngay_tao","thoi_gian_chuyen_sang_tu_van","thoi_gian_chuyen_sang_chot_sale"},
    ZeroNull = Table.ReplaceValue(Trimmed, "0", null, Replacer.ReplaceValue, DateSrc),

    // 4. Change Type sang DateTime (định dạng yyyy/MM/dd HH:mm) + Remove Errors
    ToDate   = Table.TransformColumns(ZeroNull,
                 List.Transform(DateSrc, (c) => {c, each if _ = null then null
                     else DateTime.FromText(_, [Format = "yyyy/MM/dd HH:mm"]), type nullable datetime})),
    NoErr    = Table.RemoveRowsWithErrors(ToDate, {"ngay_tao"}),          // xóa dòng lệch cột
    ValidRow = Table.SelectRows(NoErr, each [ngay_tao] <> null),

    // 5. Remove Duplicates (mọi cột trừ STT)
    DupCols  = List.RemoveItems(Table.ColumnNames(ValidRow), {"STT"}),
    Dedup    = Table.Distinct(ValidRow, DupCols),

    // 6. Split Column ID theo dấu '-' bên phải cùng          (Split Column)
    Split    = Table.SplitColumn(Table.DuplicateColumn(Dedup, "ID", "ID_copy"), "ID_copy",
                 Splitter.SplitTextByEachDelimiter({"-"}, QuoteStyle.None, true),
                 {"ten_khach_hang", "tu_van_vien"}),
    FixStaff = Table.TransformColumns(Split, {
                 {"ten_khach_hang", each if _ = null or Text.Trim(_) = "" then "Không rõ" else Text.Trim(_), type text},
                 {"tu_van_vien",    each if _ = null or Text.Trim(_) = "" then "Chưa phân công" else Text.Trim(_), type text}}),

    // 7. Chuẩn hóa giá trị phân loại                          (Replace Values / Conditional Column)
    Std = Table.TransformColumns(FixStaff, {
        {"quan_tam_khoa_hoc",   each if _ = "0" then "Chưa xác định"
                                     else if _ = "TechX Cetificate" then "TechX Certificate" else _, type text},
        {"quan_tam_khoa_hoc_1", each if _ = "0" then "Chưa xác định" else _, type text},
        {"MKT_xu_ly_data",      each if _ = "0" then "Chưa xử lý" else _, type text},
        {"nha_mang",            each if _ = "0" then "Khác" else _, type text},
        {"sentimatic",          each if _ = "tich_cuc" then "Tích cực"
                                     else if _ = "tieu_cuc" then "Tiêu cực" else "Chưa xác định", type text}}),
    Renamed = Table.RenameColumns(Std, {
        {"ID","id_goc"}, {"STT","stt_goc"}, {"quan_tam_khoa_hoc","khoa_hoc"}, {"quan_tam_khoa_hoc_1","level_khoa_hoc"},
        {"MKT_xu_ly_data","trang_thai_mkt"}, {"sentimatic","cam_xuc"},
        {"thoi_gian_chuyen_sang_tu_van","ngay_tu_van"}, {"thoi_gian_chuyen_sang_chot_sale","ngay_chot_sale"}}),

    // 8. Cột cờ và cột tính toán                              (Add Custom/Conditional Column)
    Flags = Table.AddColumn(Table.AddColumn(Renamed,
              "co_zalo", each if [check_zalo] = "Xem Zalo" then 1 else 0, Int64.Type),
              "co_lich_tu_van", each if [tao_lich_tu_van] = "Tạo lịch tư vấn" then 1 else 0, Int64.Type),
    Days = (a as nullable datetime, b as nullable datetime) as nullable number =>
              if a = null or b = null then null else Number.Round(Duration.TotalDays(b - a), 2),
    C1 = Table.AddColumn(Flags, "so_ngay_den_tu_van",    each Days([ngay_tao], [ngay_tu_van]), type nullable number),
    C2 = Table.AddColumn(C1,    "so_ngay_den_chot_sale", each Days([ngay_tao], [ngay_chot_sale]), type nullable number),
    C3 = Table.AddColumn(C2,    "tv_cs_tmp",             each Days([ngay_tu_van], [ngay_chot_sale]), type nullable number),
    C4 = Table.AddColumn(C3,    "loi_thu_tu_thoi_gian",  each if [tv_cs_tmp] <> null and [tv_cs_tmp] < 0 then 1 else 0, Int64.Type),
    C5 = Table.AddColumn(C4,    "so_ngay_tu_van_den_chot", each if [tv_cs_tmp] <> null and [tv_cs_tmp] >= 0 then [tv_cs_tmp] else null, type nullable number),
    C6 = Table.AddColumn(C5,    "da_tu_van",    each if [ngay_tu_van]    <> null then 1 else 0, Int64.Type),
    C7 = Table.AddColumn(C6,    "da_chot_sale", each if [ngay_chot_sale] <> null then 1 else 0, Int64.Type),
    C8 = Table.AddColumn(C7,    "trang_thai_pheu", each if [da_chot_sale] = 1 then "Đã chốt sale"
                                                   else if [da_tu_van] = 1 then "Đã tư vấn" else "Chưa tư vấn", type text),
    C9 = Table.AddColumn(C8,    "ngay", each DateTime.Date([ngay_tao]), type date),

    // 9. Group By đếm số lần đăng ký của mỗi ID rồi Merge lại   (Group By + Merge Queries)
    Cnt    = Table.Group(C9, {"id_goc"}, {{"so_lan_dang_ky", each Table.RowCount(_), Int64.Type}}),
    Merged = Table.ExpandTableColumn(Table.NestedJoin(C9, {"id_goc"}, Cnt, {"id_goc"}, "cnt", JoinKind.LeftOuter),
                                     "cnt", {"so_lan_dang_ky"}),
    Repeat = Table.AddColumn(Merged, "lead_lap_lai", each if [so_lan_dang_ky] > 1 then 1 else 0, Int64.Type),

    // 10. Remove Columns không cần (hieu_suat chưa rõ nghĩa, cột gốc đã thay thế)
    Removed = Table.RemoveColumns(Repeat, {"hieu_suat", "tv_cs_tmp", "check_zalo", "tao_lich_tu_van"}),
    Typed   = Table.TransformColumnTypes(Removed, {{"stt_goc", Int64.Type}}),
    Sorted  = Table.Sort(Typed, {{"ngay_tao", Order.Ascending}}),
    Result  = Table.AddIndexColumn(Sorted, "lead_id", 1, 1, Int64.Type)
in
    Result
