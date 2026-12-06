# %% [markdown]
# # TechX – Task 2: Xử lý và làm sạch dữ liệu bằng Python
#
# **Đầu vào:** `Khoa_hoc_quan_tam.xlsx` (bảng Courses of Interest, 18.978 dòng × 13 cột)
#
# **Đầu ra:**
# - `techx_clean.csv` (UTF‑8, dùng cho SQL Server `BULK INSERT`)
# - `techx_clean.xlsx` (dùng cho Power BI / Excel)
# - `data_quality_log.csv` (nhật ký các bước xử lý, số dòng bị ảnh hưởng)
#
# Mỗi bước bên dưới ghi kèm thao tác **Power Query tương đương** (theo danh mục 30 kỹ thuật của Task 2).

# %%
import re
import numpy as np
import pandas as pd

RAW_PATH = "Khoa_hoc_quan_tam.xlsx"   # đổi đường dẫn nếu cần
OUT_CSV = "techx_clean.csv"
OUT_XLSX = "techx_clean.xlsx"

pd.set_option("display.max_columns", 50)
raw = pd.read_excel(RAW_PATH)
df = raw.copy()
log = []

def note(step, detail, rows):
    log.append({"buoc": step, "mo_ta": detail, "so_dong_anh_huong": int(rows)})
    print(f"[{step}] {detail}: {rows}")

print(df.shape)
df.head()

# %% [markdown]
# ## 1. Khám phá nhanh: kiểu dữ liệu, giá trị thiếu, giá trị đặc biệt
# Dữ liệu không có ô rỗng (NaN) nhưng **dùng số `0` thay cho “không có dữ liệu”** ở hầu hết các cột.

# %%
print(df.dtypes)
zero_cnt = (df.drop(columns=["STT", "hieu_suat"]).astype(str) == "0").sum()
zero_cnt[zero_cnt > 0]

# %% [markdown]
# ## 2. Loại bỏ bản ghi lỗi lệch cột
# Bản ghi STT 7807–7808 bị vỡ thành 2 dòng: dòng 7808 có `ngay_tao = "Facebook"`, `quan_tam_khoa_hoc = "Thu hồi"`, `thoi_gian_chuyen_sang_tu_van = "Khóa F"`.
# Dòng này không cứu được → xóa. *(Power Query: Change Type → Remove Errors)*

# %%
bad_date = pd.to_datetime(df["ngay_tao"], format="%Y/%m/%d %H:%M", errors="coerce").isna()
note("2", "Xóa dòng lệch cột (ngay_tao không phải ngày)", bad_date.sum())
df = df[~bad_date].copy()

# %% [markdown]
# ## 3. Loại bỏ bản sao hoàn toàn
# So sánh mọi cột trừ `STT`. *(Power Query: Remove Duplicates)*

# %%
dup_full = df.drop(columns="STT").duplicated()
note("3", "Xóa bản ghi trùng hoàn toàn", dup_full.sum())
df = df[~dup_full].copy()

# %% [markdown]
# ## 4. Loại bỏ khoảng trắng thừa trong văn bản
# *(Power Query: Transform → Format → Trim / Clean)*

# %%
obj_cols = df.select_dtypes(include=["object", "string"]).columns
for c in obj_cols:
    df[c] = df[c].apply(lambda v: re.sub(r"\s+", " ", v).strip() if isinstance(v, str) else v)

# %% [markdown]
# ## 5. Tách cột `ID` thành Tên khách hàng và Tư vấn viên
# `ID` có dạng `Tên khách hàng-Tên tư vấn viên`. Một số tên khách hàng chứa dấu `-`, nên tách theo **dấu `-` cuối cùng**.
# *(Power Query: Split Column → By Delimiter → Right‑most delimiter)*

# %%
parts = df["ID"].astype(str).str.rsplit("-", n=1, expand=True)
df["ten_khach_hang"] = parts[0].str.strip()
df["tu_van_vien"] = parts[1].fillna("").str.strip()
no_staff = df["tu_van_vien"].eq("")
note("5", "Dòng không có tên tư vấn viên → 'Chưa phân công'", no_staff.sum())
df.loc[no_staff, "tu_van_vien"] = "Chưa phân công"
df.loc[df["ten_khach_hang"].eq(""), "ten_khach_hang"] = "Không rõ"

# %% [markdown]
# ## 6. Chuyển đổi kiểu ngày giờ
# Ba cột thời gian lẫn số `0` và chuỗi `yyyy/mm/dd HH:MM` → chuyển `0` thành rỗng (NULL) rồi ép kiểu datetime.
# *(Power Query: Replace Values 0 → null, Change Type → Date/Time)*

# %%
date_map = {
    "ngay_tao": "ngay_tao",
    "thoi_gian_chuyen_sang_tu_van": "ngay_tu_van",
    "thoi_gian_chuyen_sang_chot_sale": "ngay_chot_sale",
}
for src, dst in date_map.items():
    s = df[src].replace(0, np.nan)
    df[dst] = pd.to_datetime(s, format="%Y/%m/%d %H:%M", errors="coerce")
    note("6", f"{src}: số dòng NULL (chưa phát sinh)", df[dst].isna().sum())

# %% [markdown]
# ## 7. Chuẩn hóa giá trị phân loại
# - `0` → nhãn rõ nghĩa (`Chưa xác định`, `Chưa xử lý`…)
# - Sửa chính tả: `TechX Cetificate` → `TechX Certificate`
# - `sentimatic`: `tich_cuc` → `Tích cực`, `tieu_cuc` → `Tiêu cực`, `unknow` → `Chưa xác định`
# - `check_zalo`, `tao_lich_tu_van` → cờ 1/0
# *(Power Query: Replace Values / Add Conditional Column)*

# %%
def zero_to(series, label):
    return series.where(~series.astype(str).eq("0"), label)

df["khoa_hoc"] = zero_to(df["quan_tam_khoa_hoc"], "Chưa xác định").replace(
    {"TechX Cetificate": "TechX Certificate"})
df["level_khoa_hoc"] = zero_to(df["quan_tam_khoa_hoc_1"], "Chưa xác định")
df["trang_thai_mkt"] = zero_to(df["MKT_xu_ly_data"], "Chưa xử lý")
df["nha_mang"] = zero_to(df["nha_mang"], "Khác")
df["cam_xuc"] = df["sentimatic"].map(
    {"tich_cuc": "Tích cực", "tieu_cuc": "Tiêu cực", "unknow": "Chưa xác định"}).fillna("Chưa xác định")
df["co_zalo"] = df["check_zalo"].eq("Xem Zalo").astype(int)
df["co_lich_tu_van"] = df["tao_lich_tu_van"].eq("Tạo lịch tư vấn").astype(int)

for c in ["khoa_hoc", "level_khoa_hoc", "trang_thai_mkt", "nha_mang", "cam_xuc"]:
    print(c, df[c].value_counts().to_dict())

# %% [markdown]
# ## 8. Thêm cột tính toán (thời gian & phễu chuyển đổi)
# - `so_ngay_den_tu_van`, `so_ngay_den_chot_sale`: số ngày (thập phân) từ lúc tạo lead
# - `so_ngay_tu_van_den_chot`: chỉ tính khi có cả 2 mốc và chốt sau tư vấn
# - `trang_thai_pheu`: **Đã chốt sale** > **Đã tư vấn** > **Chưa tư vấn**
# - `loi_thu_tu_thoi_gian` = 1 khi ngày chốt sale < ngày tư vấn (lỗi nhập liệu, giữ dòng nhưng không dùng cho thời gian tư vấn → chốt)
# *(Power Query: Add Custom Column / Add Conditional Column)*

# %%
day = lambda td: (td.dt.total_seconds() / 86400).round(2)
df["so_ngay_den_tu_van"] = day(df["ngay_tu_van"] - df["ngay_tao"])
df["so_ngay_den_chot_sale"] = day(df["ngay_chot_sale"] - df["ngay_tao"])
tv_cs = day(df["ngay_chot_sale"] - df["ngay_tu_van"])
df["loi_thu_tu_thoi_gian"] = (tv_cs < 0).astype(int)
note("8", "Chốt sale trước ngày tư vấn (gắn cờ lỗi)", df["loi_thu_tu_thoi_gian"].sum())
df["so_ngay_tu_van_den_chot"] = tv_cs.where(tv_cs >= 0)

df["da_tu_van"] = df["ngay_tu_van"].notna().astype(int)
df["da_chot_sale"] = df["ngay_chot_sale"].notna().astype(int)
df["trang_thai_pheu"] = np.select(
    [df["da_chot_sale"].eq(1), df["da_tu_van"].eq(1)],
    ["Đã chốt sale", "Đã tư vấn"], default="Chưa tư vấn")

# Cột thời gian phục vụ báo cáo
df["nam"] = df["ngay_tao"].dt.year
df["thang"] = df["ngay_tao"].dt.to_period("M").astype(str)
df["quy"] = df["ngay_tao"].dt.to_period("Q").astype(str)
df["tuan_bat_dau"] = (df["ngay_tao"] - pd.to_timedelta(df["ngay_tao"].dt.weekday, unit="D")).dt.normalize()

# %% [markdown]
# ## 9. Khách hàng lặp lại / quan tâm nhiều khóa
# 373 `ID` xuất hiện nhiều lần nhưng khác ngày tạo → coi là **lead đăng ký lại**, giữ nguyên và gắn cờ.

# %%
df["so_lan_dang_ky"] = df.groupby("ID")["ID"].transform("size")
df["lead_lap_lai"] = (df["so_lan_dang_ky"] > 1).astype(int)
note("9", "Dòng thuộc khách hàng đăng ký nhiều lần", df["lead_lap_lai"].sum())

# %% [markdown]
# ## 10. Ngoại lai thời gian
# Kiểm tra phân phối số ngày theo IQR; **không xóa** (thời gian dài là hành vi thật), chỉ gắn cờ để báo cáo có thể lọc.
# *(Python: `clip()` nếu muốn giới hạn; Power BI: lọc theo cờ)*

# %%
q1, q3 = df["so_ngay_den_chot_sale"].quantile([.25, .75])
upper = q3 + 1.5 * (q3 - q1)
df["ngoai_lai_chot_sale"] = (df["so_ngay_den_chot_sale"] > upper).astype(int)
note("10", f"Ngoại lai thời gian chốt sale (> {upper:.1f} ngày)", df["ngoai_lai_chot_sale"].sum())
df[["so_ngay_den_tu_van", "so_ngay_den_chot_sale", "so_ngay_tu_van_den_chot"]].describe().round(1)

# %% [markdown]
# ## 11. Loại bỏ cột không cần thiết & sắp xếp
# - `hieu_suat`: chưa rõ ý nghĩa (phần lớn = 0, còn lại trông như số ngày kiểu Excel) → bỏ theo yêu cầu
# - Cột gốc đã được thay bằng cột chuẩn hóa → bỏ
# *(Power Query: Remove Columns / Reorder)*

# %%
keep = ["STT", "ID", "ten_khach_hang", "tu_van_vien", "khoa_hoc", "level_khoa_hoc",
        "ngay_tao", "ngay_tu_van", "ngay_chot_sale", "nam", "quy", "thang", "tuan_bat_dau",
        "so_ngay_den_tu_van", "so_ngay_den_chot_sale", "so_ngay_tu_van_den_chot",
        "da_tu_van", "da_chot_sale", "trang_thai_pheu", "trang_thai_mkt", "nha_mang",
        "co_zalo", "co_lich_tu_van", "cam_xuc", "so_lan_dang_ky", "lead_lap_lai",
        "loi_thu_tu_thoi_gian", "ngoai_lai_chot_sale"]
clean = df[keep].sort_values("ngay_tao").reset_index(drop=True)
clean.insert(0, "lead_id", range(1, len(clean) + 1))
clean = clean.rename(columns={"STT": "stt_goc", "ID": "id_goc"})
print(clean.shape)
clean.head()

# %% [markdown]
# ## 12. Kiểm tra chất lượng sau làm sạch & xuất file

# %%
assert clean["ngay_tao"].notna().all()
assert clean["lead_id"].is_unique
assert not clean.drop(columns=["lead_id", "stt_goc"]).duplicated().any()
assert (clean["so_ngay_den_tu_van"].dropna() >= 0).all()

out = clean.copy()
for c in ["ngay_tao", "ngay_tu_van", "ngay_chot_sale"]:
    out[c] = out[c].dt.strftime("%Y-%m-%d %H:%M:%S")
out["tuan_bat_dau"] = out["tuan_bat_dau"].dt.strftime("%Y-%m-%d")
out.to_csv(OUT_CSV, index=False, encoding="utf-8")
clean.to_excel(OUT_XLSX, index=False, sheet_name="leads")
pd.DataFrame(log).to_csv("data_quality_log.csv", index=False, encoding="utf-8-sig")
print(f"Raw: {len(raw)} dòng → Clean: {len(clean)} dòng, {clean.shape[1]} cột")
pd.DataFrame(log)

# %% [markdown]
# ## 13. Tổng quan nhanh sau làm sạch (đầu vào cho Task 1 & dashboard)

# %%
summary = {
    "Tổng lead": len(clean),
    "Khách hàng duy nhất (ID)": clean["id_goc"].nunique(),
    "Tỷ lệ đã tư vấn (%)": round(clean["da_tu_van"].mean() * 100, 1),
    "Tỷ lệ chốt sale (%)": round(clean["da_chot_sale"].mean() * 100, 1),
    "Median ngày tạo → chốt": clean["so_ngay_den_chot_sale"].median(),
    "Số tư vấn viên": clean["tu_van_vien"].nunique(),
}
summary

# %%
(clean.groupby("thang").agg(so_lead=("lead_id", "count"), chot=("da_chot_sale", "sum"))
      .assign(ty_le_chot=lambda d: (d.chot / d.so_lead * 100).round(1)))
