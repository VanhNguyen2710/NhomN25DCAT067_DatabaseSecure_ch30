-- =====================================================================
-- 04_encryption_demo.sql: MÃ HÓA, Người 4 (SQL Server 2016 SP1+)
-- Chạy SAU 00_setup.sql. SSMS: F5, hoặc bôi đen chạy từng bước.
-- Dòng lỗi đỏ ở chỗ ghi "-- LỖI" là CỐ Ý.
-- EXECUTE AS USER = 'x': đóng vai user x.  REVERT: quay lại admin.
-- =====================================================================
SET NOEXEC OFF;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO
USE Ch30_SecDemo;
GO
IF DB_NAME() <> N'Ch30_SecDemo'
BEGIN
    RAISERROR(N'Chưa có database Ch30_SecDemo. Hãy chạy 00_setup.sql trước.', 16, 1);
    SET NOEXEC ON;
END;
GO
PRINT N'===== BƯỚC 1: Mã hóa cột lương bằng AES-256 =====';
-- Các mật khẩu dưới đây chỉ là giá trị mẫu cho demo.
CREATE SYMMETRIC KEY KhoaLuong WITH ALGORITHM = AES_256
    ENCRYPTION BY PASSWORD = 'Demo#Khoa_Luong_2026!';
CREATE TABLE dbo.employee_secure (ssn char(9) PRIMARY KEY, name varchar(40), salary_enc varbinary(256));
GO
OPEN SYMMETRIC KEY KhoaLuong DECRYPTION BY PASSWORD = 'Demo#Khoa_Luong_2026!';
INSERT INTO dbo.employee_secure
SELECT ssn, name, ENCRYPTBYKEY(KEY_GUID('KhoaLuong'), CONVERT(varchar(20), salary))
FROM company.employee;
CLOSE SYMMETRIC KEY KhoaLuong;
GO
PRINT N'===== BƯỚC 2: Chưa mở khóa thì giải mã ra NULL =====';
SELECT TOP 3 name, salary_enc, CONVERT(varchar(20), DECRYPTBYKEY(salary_enc)) AS salary
FROM dbo.employee_secure;
GO
OPEN SYMMETRIC KEY KhoaLuong DECRYPTION BY PASSWORD = 'Doan#Bua_12345!';   -- LỖI: sai khóa
GO
PRINT N'===== BƯỚC 3: Khóa đúng thì đọc được =====';
OPEN SYMMETRIC KEY KhoaLuong DECRYPTION BY PASSWORD = 'Demo#Khoa_Luong_2026!';
SELECT TOP 3 name, CONVERT(varchar(20), DECRYPTBYKEY(salary_enc)) AS salary FROM dbo.employee_secure;
CLOSE SYMMETRIC KEY KhoaLuong;
GO
PRINT N'===== BƯỚC 4: Mật khẩu: băm + salt =====';
-- Minh họa khái niệm. Ứng dụng thật nên dùng bcrypt hoặc Argon2.
CREATE TABLE dbo.app_account (username varchar(20) PRIMARY KEY, salt varbinary(16), pw_hash varbinary(32));
DECLARE @s1 varbinary(16) = CRYPT_GEN_RANDOM(16), @s2 varbinary(16) = CRYPT_GEN_RANDOM(16);
DECLARE @pw varbinary(100) = CAST('jakespasswd' AS varbinary(100));
INSERT INTO dbo.app_account VALUES
    ('jake',  @s1, HASHBYTES('SHA2_256', @s1 + @pw)),
    ('alice', @s2, HASHBYTES('SHA2_256', @s2 + @pw));
SELECT * FROM dbo.app_account;                          -- cùng mật khẩu, khác hash
SELECT username,
       CASE WHEN pw_hash = HASHBYTES('SHA2_256', salt + @pw) THEN N'Đúng' ELSE N'Sai' END AS kiem_tra
FROM dbo.app_account;
GO
PRINT N'===== BƯỚC 5: Chữ ký số: ký bằng khóa riêng, kiểm tra bằng khóa công khai =====';
CREATE CERTIFICATE ChungChiDemo
    ENCRYPTION BY PASSWORD = 'Demo#Chung_Chi_2026!'
    WITH SUBJECT = 'Ch30 demo';
GO
DECLARE @msg varchar(100) = 'Chuyen 100 USD cho Bob', @gia varchar(100) = 'Chuyen 900 USD cho Bob';
DECLARE @sig varbinary(8000) = SIGNBYCERT(CERT_ID('ChungChiDemo'), @msg, N'Demo#Chung_Chi_2026!');
SELECT VERIFYSIGNEDBYCERT(CERT_ID('ChungChiDemo'), @msg, @sig) AS [Văn bản gốc = 1],
       VERIFYSIGNEDBYCERT(CERT_ID('ChungChiDemo'), @gia, @sig) AS [Văn bản bị sửa = 0];
SET NOEXEC OFF;
GO
