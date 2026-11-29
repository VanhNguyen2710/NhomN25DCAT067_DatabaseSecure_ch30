-- =====================================================================
-- 03_statistical_demo.sql: STATISTICAL DATABASE SECURITY (Nguoi 3)
-- SQL Server 2016 SP1+ / SSMS. Chay sau 00_setup.sql (ban SQL Server).
-- CSDL: Ch30_SecDemo. Khong xoa CSDL hay sua du lieu person.
-- Chay F5 toan file, hoac chay tung khoi GO theo thu tu.
-- Cac thong bao tu choi o buoc 1 va 3 la ket qua mong doi.
-- =====================================================================
SET NOEXEC OFF;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO
USE Ch30_SecDemo;
GO
IF DB_NAME() <> N'Ch30_SecDemo'
   OR OBJECT_ID(N'dbo.person', N'U') IS NULL
   OR DATABASE_PRINCIPAL_ID(N'analyst') IS NULL
BEGIN
    RAISERROR(N'Chưa có dữ liệu hoặc user analyst. Chạy 00_setup.sql bản SQL Server trước.', 16, 1);
    SET NOEXEC ON;
END;
GO

-- V1: chỉ trả COUNT, SUM, AVG; NULL nghĩa là không lọc theo tiêu chí đó.
CREATE OR ALTER FUNCTION dbo.stat_v1
(
    @sex char(1), @degree varchar(10), @city varchar(30), @state varchar(20)
)
RETURNS TABLE
AS
RETURN
(
    SELECT COUNT(*) AS so_nguoi,
           CAST(SUM(income) AS decimal(19,2)) AS tong,
           CAST(ROUND(AVG(income), 0) AS decimal(19,0)) AS trung_binh
    FROM dbo.person
    WHERE (@sex IS NULL OR sex = @sex)
      AND (@degree IS NULL OR last_degree = @degree)
      AND (@city IS NULL OR city = @city)
      AND (@state IS NULL OR state = @state)
);
GO

-- V2: dùng procedure vì SQL Server không cho THROW trong UDF.
CREATE OR ALTER PROCEDURE dbo.stat_v2
    @sex char(1), @degree varchar(10), @city varchar(30), @state varchar(20)
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @n int, @tong decimal(19,2), @tb decimal(19,0);
    SELECT @n = so_nguoi, @tong = tong, @tb = trung_binh
    FROM dbo.stat_v1(@sex, @degree, @city, @state);
    IF @n < 3
        THROW 50010, N'Từ chối: tập kết quả có ít hơn 3 người (K = 3).', 1;
    SELECT @n AS so_nguoi, @tong AS tong, @tb AS trung_binh;
END;
GO

-- V3: ngưỡng K = 3 và nhiễu ngẫu nhiên khoảng +/-5%, làm tròn hàng trăm.
CREATE OR ALTER PROCEDURE dbo.stat_v3_noise
    @sex char(1), @degree varchar(10), @city varchar(30), @state varchar(20)
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @n int, @tong decimal(19,2), @nhieu decimal(19,2);
    DECLARE @f decimal(9,8) = CONVERT(decimal(9,8), 0.95 + RAND() * 0.10);
    SELECT @n = so_nguoi, @tong = tong
    FROM dbo.stat_v1(@sex, @degree, @city, @state);
    IF @n < 3
        THROW 50010, N'Từ chối: tập kết quả có ít hơn 3 người (K = 3).', 1;
    SET @nhieu = ROUND(@tong * @f, -2);
    SELECT @n AS so_nguoi, @nhieu AS tong,
           CAST(ROUND(@nhieu / @n, -2) AS decimal(19,0)) AS trung_binh;
END;
GO

-- BƯỚC 1: analyst không được đọc từng dòng, chỉ được hỏi thống kê.
PRINT N'===== BƯỚC 1: Chỉ được truy vấn thống kê =====';
DENY SELECT ON OBJECT::dbo.person TO analyst;
GRANT SELECT ON OBJECT::dbo.stat_v1 TO analyst;
REVOKE EXECUTE ON OBJECT::dbo.stat_v2 FROM analyst;
REVOKE EXECUTE ON OBJECT::dbo.stat_v3_noise FROM analyst;
EXECUTE AS USER = 'analyst';
BEGIN TRY
    -- Dùng batch con để bắt được lỗi từ chối quyền, rồi tiếp tục demo.
    EXEC sys.sp_executesql N'SELECT name, income FROM dbo.person;';
END TRY
BEGIN CATCH
    PRINT N'Bị từ chối (dự kiến): ' + ERROR_MESSAGE();
END CATCH;
SELECT * FROM dbo.stat_v1(NULL, NULL, NULL, 'Texas');
SELECT * FROM dbo.stat_v1('F', 'Ph.D.', NULL, 'Texas');
REVERT;
GO

-- BƯỚC 2: suy diễn thu nhập của Jane Smith từ tập chỉ có một người.
PRINT N'===== BƯỚC 2: Tấn công suy diễn =====';
EXECUTE AS USER = 'analyst';
SELECT so_nguoi FROM dbo.stat_v1('F', 'Ph.D.', 'Bellaire', 'Texas');
SELECT trung_binh AS [Thu nhập Jane Smith]
FROM dbo.stat_v1('F', 'Ph.D.', 'Bellaire', 'Texas');
REVERT;
GO

-- BƯỚC 3: chuyển sang V2; thu hồi quyền truy cập V1 để không đi vòng qua bản vá.
PRINT N'===== BƯỚC 3: Ngưỡng tối thiểu K = 3 =====';
REVOKE SELECT ON OBJECT::dbo.stat_v1 FROM analyst;
GRANT EXECUTE ON OBJECT::dbo.stat_v2 TO analyst;
EXECUTE AS USER = 'analyst';
BEGIN TRY
    EXEC dbo.stat_v2 'F', 'Ph.D.', 'Bellaire', 'Texas'; -- Bị từ chối: 1 người
END TRY
BEGIN CATCH
    PRINT N'Bị từ chối (dự kiến): ' + ERROR_MESSAGE();
END CATCH;
EXEC dbo.stat_v2 NULL, NULL, 'Bellaire', 'Texas'; -- OK: 5 người
REVERT;
GO

-- BƯỚC 4: vượt ngưỡng bằng phép trừ trên dữ liệu giả lập.
-- Texas (7 người) - Houston (3 người) - Dallas (3 người) = Jane (1 người).
PRINT N'===== BƯỚC 4: Vượt ngưỡng bằng phép trừ =====';
DECLARE @t TABLE (n int, tong decimal(19,2), tb decimal(19,0));
DECLARE @nt int, @nh int, @nd int;
DECLARE @texas decimal(19,2), @houston decimal(19,2), @dallas decimal(19,2);
EXECUTE AS USER = 'analyst';
BEGIN TRY
    INSERT INTO @t EXEC dbo.stat_v2 'F', 'Ph.D.', NULL, 'Texas';
    SELECT @nt = n, @texas = tong FROM @t;
    DELETE FROM @t;
    INSERT INTO @t EXEC dbo.stat_v2 'F', 'Ph.D.', 'Houston', 'Texas';
    SELECT @nh = n, @houston = tong FROM @t;
    DELETE FROM @t;
    INSERT INTO @t EXEC dbo.stat_v2 'F', 'Ph.D.', 'Dallas', 'Texas';
    SELECT @nd = n, @dallas = tong FROM @t;
    SELECT @nt AS n_texas, @nh AS n_houston, @nd AS n_dallas,
           @texas AS tong_texas, @houston AS tong_houston, @dallas AS tong_dallas,
           @texas - @houston - @dallas AS [Thu nhập Jane Smith suy ra];
END TRY
BEGIN CATCH
    REVERT;
    THROW;
END CATCH;
REVERT;
GO

-- BƯỚC 5: chuyển sang V3, thu hồi quyền gọi V2.
-- Nhiễu đơn giản chỉ minh họa đánh đổi bảo mật/độ chính xác.
-- Đây KHÔNG phải bảo đảm differential privacy: truy vấn lặp lại có thể giảm tác dụng nhiễu.
PRINT N'===== BƯỚC 5: Thêm nhiễu vào số liệu thống kê =====';
REVOKE EXECUTE ON OBJECT::dbo.stat_v2 FROM analyst;
GRANT EXECUTE ON OBJECT::dbo.stat_v3_noise TO analyst;
DECLARE @t TABLE (n int, tong decimal(19,2), tb decimal(19,0));
DECLARE @texas decimal(19,2), @houston decimal(19,2), @dallas decimal(19,2);
EXECUTE AS USER = 'analyst';
BEGIN TRY
    INSERT INTO @t EXEC dbo.stat_v3_noise 'F', 'Ph.D.', NULL, 'Texas';
    SELECT @texas = tong FROM @t;
    DELETE FROM @t;
    INSERT INTO @t EXEC dbo.stat_v3_noise 'F', 'Ph.D.', 'Houston', 'Texas';
    SELECT @houston = tong FROM @t;
    DELETE FROM @t;
    INSERT INTO @t EXEC dbo.stat_v3_noise 'F', 'Ph.D.', 'Dallas', 'Texas';
    SELECT @dallas = tong FROM @t;
    SELECT @texas - @houston - @dallas AS [Kết quả suy ra có nhiễu];
    EXEC dbo.stat_v3_noise NULL, NULL, NULL, 'Texas';
    EXEC dbo.stat_v3_noise NULL, NULL, NULL, 'Texas';
END TRY
BEGIN CATCH
    REVERT;
    THROW;
END CATCH;
REVERT;
GO

-- ADMIN: đối chiếu giá trị thật (98000 nếu dữ liệu 00_setup không đổi).
PRINT N'===== Đối chiếu với dữ liệu thật (admin) =====';
SELECT name, income FROM dbo.person WHERE name = 'Jane Smith';
SET NOEXEC OFF;
GO
