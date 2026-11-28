-- =====================================================================
-- 02_rbac_mac_rls_demo.sql: RBAC, MAC, LABEL SECURITY, Người 2 (SQL Server 2016 SP1+)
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
-- ################ PHẦN A: RBAC ################
PRINT N'===== A1: Vai trò và phân cấp vai trò =====';
CREATE ROLE employee_role;
CREATE ROLE manager_role;
CREATE USER u_nhanvien    WITHOUT LOGIN;
CREATE USER u_truongphong WITHOUT LOGIN;
GRANT SELECT ON company.department TO employee_role;
GRANT SELECT ON company.employee (ssn, name, dno) TO employee_role;
GRANT SELECT ON company.employee (salary) TO manager_role;
GRANT UPDATE ON company.employee (salary) TO manager_role;
ALTER ROLE employee_role ADD MEMBER manager_role;       -- trưởng phòng kế thừa nhân viên
ALTER ROLE employee_role ADD MEMBER u_nhanvien;
ALTER ROLE manager_role  ADD MEMBER u_truongphong;
EXECUTE AS USER = 'u_nhanvien';
GO
SELECT ssn, name, dno FROM company.employee;            -- OK
GO
SELECT name, salary FROM company.employee;              -- LỖI: không được xem lương
GO
REVERT;
GO
EXECUTE AS USER = 'u_truongphong';
GO
UPDATE company.employee SET salary = salary * 1.1 WHERE ssn = '453453453';
SELECT d.dname, e.name, e.salary
FROM company.employee e JOIN company.department d ON e.dno = d.dnumber;
GO
REVERT;
GO
PRINT N'===== A2: Chuyển việc chỉ cần đổi vai trò =====';
ALTER ROLE manager_role  DROP MEMBER u_truongphong;
ALTER ROLE employee_role ADD  MEMBER u_truongphong;
EXECUTE AS USER = 'u_truongphong';
GO
SELECT name, salary FROM company.employee;              -- LỖI: hết quyền xem lương
GO
REVERT;
GO

-- ################ PHẦN B: MAC ĐA MỨC, Hình 30.2 (U=1, C=2, S=3, TS=4) ################
CREATE TABLE dbo.emp_mls (
    id        int IDENTITY PRIMARY KEY,
    name      varchar(20),   c_name    int NOT NULL,
    salary    decimal(10,0), c_salary  int NOT NULL,
    jobperf   varchar(20),   c_jobperf int NOT NULL,
    tc AS (CASE WHEN c_name >= c_salary AND c_name >= c_jobperf THEN c_name
                WHEN c_salary >= c_jobperf THEN c_salary
                ELSE c_jobperf END)
);
INSERT INTO dbo.emp_mls VALUES ('Smith',1,40000,2,'Fair',3), ('Brown',2,80000,3,'Good',2);
CREATE TABLE dbo.mls_clearance (username sysname PRIMARY KEY, clearance int NOT NULL);
INSERT INTO dbo.mls_clearance VALUES ('mls_s',3), ('mls_c',2), ('mls_u',1);
CREATE USER mls_s WITHOUT LOGIN;
CREATE USER mls_c WITHOUT LOGIN;
CREATE USER mls_u WITHOUT LOGIN;
GO
-- FILTERING: giá trị cao hơn clearance hiện NULL
CREATE VIEW dbo.emp_mls_view AS
SELECT DISTINCT
    e.name,
    CHOOSE(e.c_name, 'U','C','S','TS') AS c1,
    CASE WHEN e.c_salary <= me.clearance THEN e.salary END AS salary,
    CHOOSE(x.c2, 'U','C','S','TS') AS c2,
    CASE WHEN e.c_jobperf <= me.clearance THEN e.jobperf END AS job_performance,
    CHOOSE(x.c3, 'U','C','S','TS') AS c3,
    CHOOSE(y.tc, 'U','C','S','TS') AS tc
FROM dbo.emp_mls e
JOIN dbo.mls_clearance me ON me.username = USER_NAME() AND e.c_name <= me.clearance
CROSS APPLY (SELECT
    CASE WHEN e.c_salary  <= me.clearance THEN e.c_salary  ELSE me.clearance END AS c2,
    CASE WHEN e.c_jobperf <= me.clearance THEN e.c_jobperf ELSE me.clearance END AS c3) x
CROSS APPLY (SELECT CASE WHEN e.tc <= me.clearance THEN e.tc ELSE me.clearance END AS tc) y
WHERE e.tc <= me.clearance
   OR NOT EXISTS (SELECT 1 FROM dbo.emp_mls o WHERE o.name = e.name AND o.tc <= me.clearance);
GO
-- Sửa giá trị mình không được thấy thì tạo POLYINSTANTIATION
CREATE PROCEDURE dbo.mls_update @name varchar(20), @attr varchar(10), @value varchar(20)
AS
BEGIN
    SET NOCOUNT ON;
    IF @attr NOT IN ('salary','jobperf')
        THROW 50001, N'Thuộc tính phải là salary hoặc jobperf', 1;

    DECLARE @me int = (SELECT clearance FROM dbo.mls_clearance WHERE username = USER_NAME());
    DECLARE @id int, @cls int;
    SELECT TOP 1 @id = id, @cls = CASE @attr WHEN 'salary' THEN c_salary ELSE c_jobperf END
    FROM dbo.emp_mls
    WHERE name = @name AND c_name <= @me
    ORDER BY CASE WHEN tc <= @me THEN 0 ELSE 1 END, tc DESC;

    IF @id IS NULL THROW 50002, N'Không tìm thấy nhân viên', 1;
    IF @cls < @me  THROW 50003, N'*-property: không được ghi xuống mức thấp hơn', 1;
    IF @cls = @me
    BEGIN
        IF @attr = 'salary' UPDATE dbo.emp_mls SET salary  = CAST(@value AS decimal(10,0)) WHERE id = @id;
        ELSE                UPDATE dbo.emp_mls SET jobperf = @value WHERE id = @id;
        RETURN;
    END;

    INSERT INTO dbo.emp_mls (name, c_name, salary, c_salary, jobperf, c_jobperf)
    SELECT name, c_name,
        CASE WHEN @attr = 'salary'  THEN TRY_CAST(@value AS decimal(10,0)) WHEN c_salary <= @me THEN salary END,
        CASE WHEN @attr = 'salary'  OR c_salary  > @me THEN @me ELSE c_salary  END,
        CASE WHEN @attr = 'jobperf' THEN @value WHEN c_jobperf <= @me THEN jobperf END,
        CASE WHEN @attr = 'jobperf' OR c_jobperf > @me THEN @me ELSE c_jobperf END
    FROM dbo.emp_mls WHERE id = @id;
    PRINT N'POLYINSTANTIATION: đã tạo bộ mới ở mức của người dùng';
END;
GO
GRANT SELECT  ON dbo.emp_mls_view TO mls_s, mls_c, mls_u;
GRANT EXECUTE ON dbo.mls_update   TO mls_s, mls_c, mls_u;
GO
PRINT N'===== B1: Mức S, C, U thấy 3 kết quả khác nhau (Hình 30.2 a, b, c) =====';
EXECUTE AS USER = 'mls_s'; SELECT * FROM dbo.emp_mls_view; REVERT;
EXECUTE AS USER = 'mls_c'; SELECT * FROM dbo.emp_mls_view; REVERT;
EXECUTE AS USER = 'mls_u'; SELECT * FROM dbo.emp_mls_view; REVERT;
GO
EXECUTE AS USER = 'mls_s';
GO
SELECT * FROM dbo.emp_mls;                              -- LỖI: không đọc được bảng gốc
GO
REVERT;
GO
PRINT N'===== B2: Mức C sửa đánh giá của Smith (Hình 30.2 d) =====';
EXECUTE AS USER = 'mls_c';
EXEC dbo.mls_update 'Smith', 'jobperf', 'Excellent';
SELECT * FROM dbo.emp_mls_view;
REVERT;
EXECUTE AS USER = 'mls_s'; SELECT * FROM dbo.emp_mls_view; REVERT;
GO
PRINT N'===== B3: Bài tập 30.34, mức U sửa lương Smith =====';
EXECUTE AS USER = 'mls_u';
EXEC dbo.mls_update 'Smith', 'salary', '50000';
SELECT * FROM dbo.emp_mls_view;
REVERT;
GO

-- ################ PHẦN C: ROW-LEVEL SECURITY, Hình 30.5 (U=1, C=2, S=3, HS=4) ################
-- SQL Server không có kiểu mảng nên mỗi compartment là một cột bit.
CREATE TABLE dbo.lbl_doc (
    id       int PRIMARY KEY,
    noi_dung nvarchar(80),
    lvl      int NOT NULL,
    chem     bit NOT NULL,
    fin      bit NOT NULL,
    grp      varchar(10) NULL
);
INSERT INTO dbo.lbl_doc VALUES
    (1, N'Row 1: hóa chất + tài chính',        3,1,1,'WR'),
    (2, N'Row 2: doanh số bí mật WR_SAL',      4,0,1,'WR_SAL'),
    (3, N'Row 3: báo cáo tài chính công khai', 1,0,1,NULL),
    (4, N'Row 4: chi phí bán hàng WR_SAL',     2,0,1,'WR_SAL');
CREATE TABLE dbo.lbl_user (
    username sysname PRIMARY KEY, max_lvl int, min_lvl int, chem bit, fin bit
);
INSERT INTO dbo.lbl_user VALUES ('lbl_user1',4,2,0,1), ('lbl_user2',3,2,0,1);
CREATE TABLE dbo.lbl_group (username sysname, grp varchar(10), PRIMARY KEY (username, grp));
INSERT INTO dbo.lbl_group VALUES ('lbl_user1','WR'), ('lbl_user1','WR_SAL'), ('lbl_user2','WR_SAL');
CREATE USER lbl_user1 WITHOUT LOGIN;
CREATE USER lbl_user2 WITHOUT LOGIN;
GRANT SELECT, INSERT ON dbo.lbl_doc TO lbl_user1, lbl_user2;
GO
-- RLS của SQL Server áp dụng cả với admin, nên phải cho db_owner đi qua một cách tường minh.
CREATE FUNCTION dbo.fn_doc_read (@lvl int, @chem bit, @fin bit, @grp varchar(10))
RETURNS TABLE WITH SCHEMABINDING AS
RETURN SELECT 1 AS ok
WHERE IS_ROLEMEMBER('db_owner') = 1
   OR EXISTS (
        SELECT 1 FROM dbo.lbl_user u
        WHERE u.username = USER_NAME() AND @lvl <= u.max_lvl
          AND (@chem = 0 OR u.chem = 1) AND (@fin = 0 OR u.fin = 1)
          AND (@grp IS NULL OR EXISTS (
                SELECT 1 FROM dbo.lbl_group g WHERE g.username = u.username AND g.grp = @grp)));
GO
CREATE FUNCTION dbo.fn_doc_write (@lvl int, @chem bit, @fin bit)
RETURNS TABLE WITH SCHEMABINDING AS
RETURN SELECT 1 AS ok
WHERE IS_ROLEMEMBER('db_owner') = 1
   OR EXISTS (
        SELECT 1 FROM dbo.lbl_user u
        WHERE u.username = USER_NAME() AND @lvl BETWEEN u.min_lvl AND u.max_lvl
          AND (@chem = 0 OR u.chem = 1) AND (@fin = 0 OR u.fin = 1));
GO
CREATE SECURITY POLICY dbo.doc_policy
    ADD FILTER PREDICATE dbo.fn_doc_read(lvl, chem, fin, grp) ON dbo.lbl_doc,
    ADD BLOCK  PREDICATE dbo.fn_doc_write(lvl, chem, fin) ON dbo.lbl_doc AFTER INSERT
    WITH (STATE = ON);
GO
PRINT N'===== C1: User 1 thấy dòng 2,3,4; User 2 thấy dòng 3,4 =====';
EXECUTE AS USER = 'lbl_user1'; SELECT id, noi_dung FROM dbo.lbl_doc; REVERT;
EXECUTE AS USER = 'lbl_user2'; SELECT id, noi_dung FROM dbo.lbl_doc; REVERT;
GO
PRINT N'===== C2: Quy tắc ghi =====';
EXECUTE AS USER = 'lbl_user2';
GO
INSERT INTO dbo.lbl_doc VALUES (5, N'Ghi mức C',  2,0,1,'WR_SAL');   -- OK
GO
INSERT INTO dbo.lbl_doc VALUES (6, N'Ghi mức U',  1,0,1,NULL);       -- LỖI: ghi xuống
GO
INSERT INTO dbo.lbl_doc VALUES (7, N'Ghi mức HS', 4,0,1,'WR_SAL');   -- LỖI: vượt quyền
GO
REVERT;
GO
SET NOEXEC OFF;
GO
