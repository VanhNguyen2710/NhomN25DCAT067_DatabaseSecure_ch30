-- =====================================================================
-- 01_dac_demo.sql — DISCRETIONARY ACCESS CONTROL (Người 1)
-- Tái hiện ví dụ mục 30.2.5 trong sách: GRANT / REVOKE / WITH GRANT OPTION /
-- thu hồi dây chuyền / dùng VIEW để giới hạn quyền / quyền UPDATE theo cột.
--
-- Chạy:  psql -U postgres -d secdemo -f 01_dac_demo.sql
-- Khi demo trực tiếp: nên chạy TỪNG BƯỚC trong psql/pgAdmin để giải thích.
-- Script KHÔNG dừng khi gặp lỗi: các lỗi "permission denied" là CỐ Ý,
-- chúng chính là thứ cần cho người nghe thấy.
--
-- Mẹo: SET ROLE x  = "đóng vai" user x (superuser được phép làm vậy)
--      RESET ROLE  = quay về postgres
-- =====================================================================

\set ON_ERROR_STOP off
\echo ''
\echo '================ BƯỚC 0: A1 là owner của EMPLOYEE, DEPARTMENT ================'
SELECT tablename, tableowner FROM pg_tables WHERE tablename IN ('employee','department');

-- ---------------------------------------------------------------------
\echo ''
\echo '================ BƯỚC 1: A2 chưa có quyền gì => bị từ chối ================'
SET ROLE a2;
SELECT * FROM employee;                          -- LỖI: permission denied
RESET ROLE;

-- ---------------------------------------------------------------------
\echo ''
\echo '================ BƯỚC 2: A1 cấp INSERT, DELETE cho A2 (KHÔNG có grant option) ================'
SET ROLE a1;
GRANT INSERT, DELETE ON employee, department TO a2;
RESET ROLE;

SET ROLE a2;
INSERT INTO employee VALUES ('111111111','Test User','2000-01-01','HCM','M',1000,5);  -- OK
DELETE FROM employee WHERE ssn = '111111111';    -- LỖI! DELETE có WHERE cần quyền SELECT trên cột ssn
\echo '>>> Chú ý: DELETE ... WHERE cần quyền đọc cột trong WHERE => A2 chỉ có DELETE thì chưa đủ.'
GRANT INSERT ON employee TO a4;                  -- A2 không có GRANT OPTION => WARNING: no privileges were granted
RESET ROLE;
-- dọn dòng test
DELETE FROM employee WHERE ssn = '111111111';

-- ---------------------------------------------------------------------
\echo ''
\echo '================ BƯỚC 3: A1 cấp SELECT cho A3 WITH GRANT OPTION ================'
SET ROLE a1;
GRANT SELECT ON employee, department TO a3 WITH GRANT OPTION;
RESET ROLE;

\echo '--- A3 lan truyền tiếp quyền SELECT trên EMPLOYEE cho A4 (không kèm grant option)'
SET ROLE a3;
GRANT SELECT ON employee TO a4;
RESET ROLE;

SET ROLE a4;
SELECT ssn, name, salary FROM employee LIMIT 3;  -- OK: A4 đọc được
GRANT SELECT ON employee TO a2;                  -- A4 không có grant option => WARNING
RESET ROLE;

\echo '--- Xem "cây cấp quyền": ai cấp (grantor) cho ai (grantee)'
SELECT grantor, grantee, privilege_type, is_grantable
FROM information_schema.table_privileges
WHERE table_name = 'employee' AND grantee IN ('a2','a3','a4')
ORDER BY grantee, privilege_type;

-- ---------------------------------------------------------------------
\echo ''
\echo '================ BƯỚC 4: A1 thu hồi SELECT của A3 => thu hồi DÂY CHUYỀN ================'
SET ROLE a1;
REVOKE SELECT ON employee FROM a3;               -- LỖI: dependent privileges exist (vì A4 nhận quyền từ A3)
\echo '>>> PostgreSQL bắt ta nói rõ: có muốn thu hồi luôn quyền mà A3 đã cấp tiếp hay không.'
REVOKE SELECT ON employee FROM a3 CASCADE;       -- thu hồi của A3 VÀ của A4
RESET ROLE;

SET ROLE a4;
SELECT ssn, name FROM employee;                  -- LỖI: A4 cũng mất quyền (sách: "automatically revoke ... from A4")
RESET ROLE;

-- ---------------------------------------------------------------------
\echo ''
\echo '================ BƯỚC 5: Dùng VIEW để giới hạn cột và dòng (mục 30.2.2) ================'
SET ROLE a1;
CREATE VIEW a3employee AS
    SELECT name, bdate, address
    FROM employee
    WHERE dno = 5;
GRANT SELECT ON a3employee TO a3 WITH GRANT OPTION;
RESET ROLE;

SET ROLE a3;
SELECT * FROM a3employee;                        -- OK: chỉ 3 cột, chỉ phòng 5
SELECT salary FROM employee;                     -- LỖI: không đọc được bảng gốc
RESET ROLE;

-- ---------------------------------------------------------------------
\echo ''
\echo '================ BƯỚC 6: Quyền UPDATE chỉ trên cột Salary ================'
SET ROLE a1;
GRANT UPDATE (salary) ON employee TO a4;
GRANT SELECT (ssn)    ON employee TO a4;  -- PostgreSQL cần quyền đọc cột dùng trong WHERE
RESET ROLE;

SET ROLE a4;
UPDATE employee SET salary = 31000 WHERE ssn = '123456789';     -- OK
UPDATE employee SET address = 'Hacked' WHERE ssn = '123456789'; -- LỖI: không có quyền trên cột address
RESET ROLE;

SELECT ssn, name, salary, address FROM employee WHERE ssn = '123456789';

-- ---------------------------------------------------------------------
\echo ''
\echo '================ TỔNG KẾT: bảng phân quyền hiện tại ================'
\dp employee
\dp a3employee
\echo ''
\echo 'Lưu ý khi giảng: giới hạn lan truyền ngang/dọc (30.2.6) KHÔNG có trong SQL'
\echo 'và không DBMS phổ biến nào hỗ trợ => chỉ trình bày trên slide.'
