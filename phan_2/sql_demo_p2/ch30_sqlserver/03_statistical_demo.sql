-- =====================================================================
-- 03_statistical_demo.sql: STATISTICAL DB SECURITY, Người 3 (SQL Server 2016 SP1+)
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
-- V1 có lỗ hổng: chỉ trả COUNT/SUM/AVG. Tham số NULL = không lọc.
CREATE FUNCTION dbo.stat_v1 (@sex char(1), @degree varchar(10), @city varchar(30), @state varchar(20))
RETURNS TABLE AS
RETURN SELECT COUNT(*) AS so_nguoi, SUM(income) AS tong,
              CAST(AVG(income) AS decimal(12,0)) AS trung_binh
       FROM dbo.person
       WHERE (@sex    IS NULL OR sex = @sex)
         AND (@degree IS NULL OR last_degree = @degree)
         AND (@city   IS NULL OR city = @city)
         AND (@state  IS NULL OR state = @state);
GO
-- V2: từ chối tập có ít hơn 3 người
CREATE PROCEDURE dbo.stat_v2 @sex char(1), @degree varchar(10), @city varchar(30), @state varchar(20)
AS
BEGIN
    SET NOCOUNT ON;
    IF (SELECT so_nguoi FROM dbo.stat_v1(@sex, @degree, @city, @state)) < 3
        THROW 50010, N'Từ chối: tập kết quả có ít hơn 3 người', 1;
    SELECT so_nguoi, tong, trung_binh FROM dbo.stat_v1(@sex, @degree, @city, @state);
END;
GO
-- V3: ngưỡng + nhiễu khoảng 5%
CREATE PROCEDURE dbo.stat_v3_noise @sex char(1), @degree varchar(10), @city varchar(30), @state varchar(20)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @n int, @s float, @f float = 0.95 + RAND() * 0.10;
    SELECT @n = so_nguoi, @s = tong FROM dbo.stat_v1(@sex, @degree, @city, @state);
    IF @n < 3 THROW 50010, N'Từ chối: tập kết quả có ít hơn 3 người', 1;
    SELECT @n AS so_nguoi, ROUND(@s * @f, -2) AS tong, ROUND(@s * @f / @n, -2) AS trung_binh;
END;
GO
-- analyst được dùng v1 để minh họa tấn công; hệ thống thật chỉ cấp bản đã vá.
GRANT SELECT  ON dbo.stat_v1 TO analyst;
GRANT EXECUTE ON dbo.stat_v2 TO analyst;
GRANT EXECUTE ON dbo.stat_v3_noise TO analyst;
EXECUTE AS USER = 'analyst';
GO
PRINT N'===== BƯỚC 1: Không được xem từng dòng =====';
GO
SELECT name, income FROM dbo.person;                    -- LỖI: chưa có quyền
GO
PRINT N'===== BƯỚC 2: COUNT = 1 nên AVG chính là thu nhập Jane Smith =====';
SELECT * FROM dbo.stat_v1('F','Ph.D.','Bellaire','Texas');
GO
PRINT N'===== BƯỚC 3: Ngưỡng K = 3 =====';
EXEC dbo.stat_v2 NULL, NULL, 'Bellaire', 'Texas';       -- OK: 5 người
GO
EXEC dbo.stat_v2 'F', 'Ph.D.', 'Bellaire', 'Texas';     -- LỖI: bị từ chối
GO
PRINT N'===== BƯỚC 4: Vượt ngưỡng bằng phép trừ: Texas(7) - Houston(3) - Dallas(3) =====';
DECLARE @t TABLE (n int, tong decimal(14,2), tb decimal(12,0));
DECLARE @texas decimal(14,2), @houston decimal(14,2), @dallas decimal(14,2);
INSERT @t EXEC dbo.stat_v2 'F','Ph.D.',NULL,'Texas';      SELECT @texas   = tong FROM @t; DELETE @t;
INSERT @t EXEC dbo.stat_v2 'F','Ph.D.','Houston','Texas'; SELECT @houston = tong FROM @t; DELETE @t;
INSERT @t EXEC dbo.stat_v2 'F','Ph.D.','Dallas','Texas';  SELECT @dallas  = tong FROM @t;
SELECT @texas - @houston - @dallas AS [Thu nhập Jane Smith suy ra];
GO
PRINT N'===== BƯỚC 5: Thêm nhiễu, chạy 2 lần ra 2 kết quả =====';
EXEC dbo.stat_v3_noise NULL, NULL, NULL, 'Texas';
EXEC dbo.stat_v3_noise NULL, NULL, NULL, 'Texas';
GO
REVERT;
GO
SELECT name, income FROM dbo.person WHERE name = 'Jane Smith';   -- admin đối chiếu
SET NOEXEC OFF;
GO
