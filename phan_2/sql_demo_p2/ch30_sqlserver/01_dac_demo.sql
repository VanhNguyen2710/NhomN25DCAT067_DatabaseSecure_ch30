-- =====================================================================
-- 01_dac_demo.sql: DISCRETIONARY ACCESS CONTROL, Người 1 (SQL Server 2016 SP1+)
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
PRINT N'===== BƯỚC 1: A2 chưa có quyền gì =====';
EXECUTE AS USER = 'a2';
GO
SELECT * FROM company.employee;                         -- LỖI: chưa có quyền
GO
REVERT;
GO

PRINT N'===== BƯỚC 2: A1 cấp INSERT, DELETE cho A2, không kèm grant option =====';
EXECUTE AS USER = 'a1';
GRANT INSERT, DELETE ON company.employee   TO a2;       -- mỗi lệnh GRANT chỉ nhận 1 bảng
GRANT INSERT, DELETE ON company.department TO a2;
REVERT;
EXECUTE AS USER = 'a2';
GO
INSERT INTO company.employee VALUES ('111111111','Test User','2000-01-01','HCM','M',1000,5);
GO
DELETE FROM company.employee WHERE ssn = '111111111';   -- LỖI: WHERE cần quyền SELECT
GO
GRANT INSERT ON company.employee TO a4;                 -- LỖI: A2 không có grant option
GO
REVERT;
GO
DELETE FROM company.employee WHERE ssn = '111111111';
GO

PRINT N'===== BƯỚC 3: A1 -> A3 (WITH GRANT OPTION) -> A4 =====';
EXECUTE AS USER = 'a1';
GRANT SELECT ON company.employee   TO a3 WITH GRANT OPTION;
GRANT SELECT ON company.department TO a3 WITH GRANT OPTION;
REVERT;
EXECUTE AS USER = 'a3';
GRANT SELECT ON company.employee TO a4;
REVERT;
EXECUTE AS USER = 'a4';
GO
SELECT TOP 3 ssn, name, salary FROM company.employee;   -- OK
GO
REVERT;
GO
-- Cây cấp quyền: ai cấp cho ai
SELECT USER_NAME(grantor_principal_id) AS grantor, USER_NAME(grantee_principal_id) AS grantee,
       permission_name, state_desc
FROM sys.database_permissions
WHERE class = 1 AND major_id = OBJECT_ID('company.employee');
GO

PRINT N'===== BƯỚC 4: Thu hồi dây chuyền =====';
EXECUTE AS USER = 'a1';
GO
REVOKE SELECT ON company.employee FROM a3;              -- LỖI: bắt buộc ghi CASCADE
GO
REVOKE SELECT ON company.employee FROM a3 CASCADE;      -- A3 và A4 cùng mất quyền
GO
REVERT;
GO
EXECUTE AS USER = 'a4';
GO
SELECT ssn, name FROM company.employee;                 -- LỖI: A4 cũng mất quyền
GO
REVERT;
GO

PRINT N'===== BƯỚC 5: VIEW giới hạn cột và dòng =====';
EXECUTE AS USER = 'a1';
GO
CREATE VIEW company.a3employee AS
    SELECT name, bdate, address FROM company.employee WHERE dno = 5;
GO
GRANT SELECT ON company.a3employee TO a3 WITH GRANT OPTION;
GO
REVERT;
GO
EXECUTE AS USER = 'a3';
GO
SELECT * FROM company.a3employee;                       -- OK
GO
SELECT salary FROM company.employee;                    -- LỖI: không đọc được bảng gốc
GO
REVERT;
GO

PRINT N'===== BƯỚC 6: UPDATE chỉ trên cột salary =====';
EXECUTE AS USER = 'a1';
GRANT UPDATE ON company.employee (salary) TO a4;
GRANT SELECT ON company.employee (ssn) TO a4;           -- cần để dùng trong WHERE
REVERT;
EXECUTE AS USER = 'a4';
GO
UPDATE company.employee SET salary = 31000 WHERE ssn = '123456789';     -- OK
GO
UPDATE company.employee SET address = 'Hacked' WHERE ssn = '123456789'; -- LỖI: sai cột
GO
REVERT;
GO
SELECT ssn, name, salary, address FROM company.employee WHERE ssn = '123456789';
SET NOEXEC OFF;
GO
