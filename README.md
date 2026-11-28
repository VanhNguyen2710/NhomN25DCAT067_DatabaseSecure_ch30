# Bài tập nhóm Cơ sở dữ liệu — Chương 30

Đề tài Phần 2: **Bảo mật cơ sở dữ liệu (Database Security — Chương 30)**.

## Thành viên

| Họ và tên | Mã sinh viên |
|---|---|
| Nguyễn Vũ Anh | N25DCAT067 |
| Nguyễn Trường Hải | N25DCAT075 |
| Nguyễn Duy Khang | N25DCAT083 |
| Nguyễn Minh Tuấn | N25DCAT119 |

Giảng viên hướng dẫn: **Nguyễn Thị Tuyết Hải**.

## Nội dung nộp bài

- `p1_sql.docx`: Phần 1 — ERD, mô hình quan hệ, chuẩn hóa đến BCNF, cài đặt SQL Server, dữ liệu mẫu và truy vấn.
- `phan_1/QLDA_P1.sql`: mã T-SQL độc lập để tạo CSDL, thêm dữ liệu và chạy các truy vấn Phần 1.
- `BaoCao_DatabaseSecurity_Ch30.docx`: báo cáo Phần 2 — Chương 30.
- `ppt_sql_ch30.pptx`: slide thuyết trình Chương 30.
- `sql_demo/ch30_sqlserver`: demo chính dành cho SQL Server 2016 SP1 trở lên.
- `sql_demo/ch30_postgresql`: phiên bản demo dự phòng cho PostgreSQL.
- `demo_python/sqli/sqli_demo.py`: demo SQL injection và truy vấn tham số hóa.
- `demo_python/rsa/rsa_demo.py`: demo RSA và chữ ký số bằng các số nhỏ để minh họa.

## Cách chạy nhanh

### Phần 1 — SQL Server

Mở `phan_1/QLDA_P1.sql` bằng SQL Server Management Studio và chạy toàn bộ file. Script sẽ tạo lại database `QLDA_P1`, thêm dữ liệu và thực hiện 12 truy vấn mẫu.

### Chương 30 — SQL Server

Trong SSMS, chạy theo thứ tự:

1. `sql_demo/ch30_sqlserver/00_setup.sql`
2. `01_dac_demo.sql`
3. `02_rbac_mac_rls_demo.sql`
4. `03_statistical_demo.sql`
5. `04_encryption_demo.sql`

Có thể chạy `demo_don_gian.sql` nếu chỉ cần minh họa phân quyền ngắn. Một số câu lệnh được chú thích `LỖI` cố ý tạo lỗi để chứng minh quyền truy cập bị từ chối.

### Demo SQL injection

```bash
python demo_python/sqli/sqli_demo.py
```

Sau đó mở `http://127.0.0.1:8000`. Ứng dụng cố ý có lỗ hổng và chỉ lắng nghe trên máy cục bộ; không triển khai lên Internet.

### Demo RSA

```bash
python demo_python/rsa/rsa_demo.py
```

## Lưu ý

- Các tài khoản, mật khẩu, khóa mã hóa, số điện thoại và dữ liệu cá nhân trong mã nguồn đều là dữ liệu giả phục vụ demo.
- Các script thiết lập có thể xóa và tạo lại database demo; chỉ chạy trong môi trường thực hành.
- Tài liệu tham khảo chính: *Fundamentals of Database Systems*, Elmasri & Navathe, ấn bản thứ 7, Chương 30.
