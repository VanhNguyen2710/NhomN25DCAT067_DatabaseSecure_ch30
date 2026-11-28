-- =====================================================================
-- VÍ DỤ PHÂN QUYỀN ĐƠN GIẢN (SQL Server 2016 SP1+): 1 bảng, 2 người dùng
--   ketoan   : được xem và sửa lương
--   nhanvien : chỉ được xem tên, phòng
-- Chạy độc lập. SSMS: F5. File XÓA và tạo lại database Ch30_DonGian.
-- EXECUTE AS USER = 'x': đóng vai user x.  REVERT: quay lại admin.
-- Dòng lỗi đỏ ở chỗ ghi "-- LỖI" là CỐ Ý.
-- =====================================================================
SET NOEXEC OFF;
SET NOCOUNT ON;
GO
USE master;
GO
IF DB_ID(N'Ch30_DonGian') IS NOT NULL
BEGIN
    ALTER DATABASE Ch30_DonGian SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE Ch30_DonGian;
END;
GO
CREATE DATABASE Ch30_DonGian;
GO
USE Ch30_DonGian;
GO
IF DB_NAME() <> N'Ch30_DonGian' SET NOEXEC ON;
GO
CREATE TABLE nhan_vien (
    id     int PRIMARY KEY,
    ho_ten nvarchar(50),
    phong  nvarchar(50),
    luong  int
);
INSERT INTO nhan_vien VALUES
    (1, N'An',   N'Kinh doanh', 15000000),
    (2, N'Bình', N'Kỹ thuật',   20000000),
    (3, N'Chi',  N'Kế toán',    18000000);

CREATE USER ketoan   WITHOUT LOGIN;
CREATE USER nhanvien WITHOUT LOGIN;
SELECT * FROM nhan_vien;
GO

PRINT N'===== BƯỚC 1: Tài khoản mới chưa có quyền gì =====';
EXECUTE AS USER = 'nhanvien';
GO
SELECT * FROM nhan_vien;                                -- LỖI: chưa có quyền
GO
REVERT;
GO

PRINT N'===== BƯỚC 2: Dùng VIEW để giấu cột lương =====';
GO
CREATE VIEW danh_sach AS SELECT id, ho_ten, phong FROM dbo.nhan_vien;
GO
GRANT SELECT ON danh_sach TO nhanvien;
EXECUTE AS USER = 'nhanvien';
GO
SELECT * FROM danh_sach;                                -- OK
GO
SELECT luong FROM nhan_vien;                            -- LỖI: không đọc được bảng gốc
GO
REVERT;
GO

PRINT N'===== BƯỚC 3: Kế toán được xem, và chỉ được sửa cột lương =====';
GRANT SELECT ON nhan_vien TO ketoan;
GRANT UPDATE ON nhan_vien (luong) TO ketoan;
EXECUTE AS USER = 'ketoan';
GO
UPDATE nhan_vien SET luong = 22000000 WHERE id = 2;     -- OK
SELECT * FROM nhan_vien;
GO
UPDATE nhan_vien SET ho_ten = N'Hacker' WHERE id = 2;   -- LỖI: không được sửa tên
GO
DELETE FROM nhan_vien WHERE id = 1;                     -- LỖI: không được xóa
GO
REVERT;
GO

PRINT N'===== BƯỚC 4: Kế toán nghỉ việc, thu hồi quyền =====';
REVOKE SELECT, UPDATE ON nhan_vien FROM ketoan;
EXECUTE AS USER = 'ketoan';
GO
SELECT * FROM nhan_vien;                                -- LỖI: đã mất quyền
GO
REVERT;
GO
SET NOEXEC OFF;
GO
