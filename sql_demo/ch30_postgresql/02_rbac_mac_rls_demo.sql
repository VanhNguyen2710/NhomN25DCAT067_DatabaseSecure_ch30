-- =====================================================================
-- 02_rbac_mac_rls_demo.sql — RBAC, MAC ĐA MỨC, LABEL / ROW-LEVEL SECURITY (Người 2)
--
--   Phần A: Role-Based Access Control (mục 30.3.2)
--   Phần B: MAC đa mức: filtering + polyinstantiation (mục 30.3, Hình 30.2)
--   Phần C: Label-based / Row-level security giống Oracle (mục 30.3.3, 30.10, Hình 30.5)
--
-- Chạy SAU 00_setup.sql:  psql -U postgres -d secdemo -f 02_rbac_mac_rls_demo.sql
-- Muốn chạy lại từ đầu: chạy lại 00_setup.sql trước.
-- Các lỗi "permission denied" / "violates row-level security policy" là CỐ Ý.
-- =====================================================================

\set ON_ERROR_STOP off

-- #####################################################################
-- PHẦN A — RBAC: cấp quyền cho VAI TRÒ, rồi gán người vào vai trò
-- #####################################################################
\echo ''
\echo '================ A1. Tạo vai trò và phân cấp vai trò (role hierarchy) ================'
CREATE ROLE employee_role NOLOGIN;
CREATE ROLE manager_role  NOLOGIN;

-- Nhân viên: xem danh sách phòng ban + thông tin cơ bản của đồng nghiệp (không xem lương)
GRANT SELECT ON department TO employee_role;
GRANT SELECT (ssn, name, dno) ON employee TO employee_role;

-- Trưởng phòng KẾ THỪA mọi quyền của nhân viên (role cấp trên chứa role cấp dưới)
GRANT employee_role TO manager_role;
-- ... và có thêm quyền xem + sửa lương
GRANT SELECT (salary) ON employee TO manager_role;
GRANT UPDATE (salary) ON employee TO manager_role;

\echo '--- Gán NGƯỜI vào VAI TRÒ'
CREATE ROLE u_nhanvien    LOGIN PASSWORD 'demo';
CREATE ROLE u_truongphong LOGIN PASSWORD 'demo';
GRANT employee_role TO u_nhanvien;
GRANT manager_role  TO u_truongphong;

\echo ''
\echo '================ A2. Nhân viên: xem được tên, KHÔNG xem được lương ================'
SET ROLE u_nhanvien;
SELECT ssn, name, dno FROM employee;          -- OK
SELECT name, salary FROM employee;            -- LỖI: permission denied
RESET ROLE;

\echo ''
\echo '================ A3. Trưởng phòng: kế thừa quyền nhân viên + xem/sửa lương ================'
SET ROLE u_truongphong;
SELECT d.dname, e.name, e.salary              -- department: quyền kế thừa từ employee_role
FROM employee e JOIN department d ON e.dno = d.dnumber
ORDER BY d.dname;
UPDATE employee SET salary = salary * 1.1 WHERE ssn = '453453453';   -- OK
RESET ROLE;

\echo '--- Kiểm tra quan hệ thành viên của role'
SELECT r.rolname AS user_or_role, m.rolname AS thuoc_vai_tro
FROM pg_auth_members am
JOIN pg_roles r ON r.oid = am.member
JOIN pg_roles m ON m.oid = am.roleid
WHERE m.rolname IN ('employee_role','manager_role');

\echo ''
\echo '================ A4. Người chuyển việc: chỉ cần rút VAI TRÒ, không phải thu hồi từng quyền ================'
REVOKE manager_role FROM u_truongphong;
GRANT  employee_role TO u_truongphong;
SET ROLE u_truongphong;
SELECT name, salary FROM employee;            -- LỖI: đã mất quyền xem lương
RESET ROLE;
\echo 'Lưu ý: PostgreSQL không hỗ trợ sẵn mutual exclusion of roles => trình bày trên slide.'


-- #####################################################################
-- PHẦN B — MAC ĐA MỨC (Bell-LaPadula): tái hiện Hình 30.2
-- Mỗi giá trị thuộc tính có một mức mật: U=1 < C=2 < S=3 < TS=4
-- User chỉ thao tác qua VIEW và HÀM tin cậy, không đụng bảng gốc.
-- #####################################################################
\echo ''
\echo '================ B1. Tạo quan hệ đa mức EMPLOYEE(Name,C1,Salary,C2,JobPerformance,C3,TC) ================'

CREATE TABLE emp_mls (
    id        serial PRIMARY KEY,
    name      text, c_name    int,
    salary    numeric, c_salary  int,
    jobperf   text, c_jobperf int,
    tc        int GENERATED ALWAYS AS (GREATEST(c_name, c_salary, c_jobperf)) STORED
);
INSERT INTO emp_mls (name, c_name, salary, c_salary, jobperf, c_jobperf) VALUES
  ('Smith', 1, 40000, 2, 'Fair', 3),     -- Smith U | 40000 C | Fair S | TC = S
  ('Brown', 2, 80000, 3, 'Good', 2);     -- Brown C | 80000 S | Good C | TC = S

-- Mức "clearance" của từng user
CREATE TABLE mls_clearance (username text PRIMARY KEY, clearance int);
CREATE ROLE mls_s LOGIN PASSWORD 'demo';
CREATE ROLE mls_c LOGIN PASSWORD 'demo';
CREATE ROLE mls_u LOGIN PASSWORD 'demo';
INSERT INTO mls_clearance VALUES ('mls_s', 3), ('mls_c', 2), ('mls_u', 1);

-- Đổi số thành nhãn
CREATE FUNCTION lv(int) RETURNS text LANGUAGE sql IMMUTABLE
AS $$ SELECT (ARRAY['U','C','S','TS'])[$1] $$;

-- Ai đang gọi? (khi demo bằng SET ROLE thì lấy role đang "đóng vai";
-- khi đăng nhập trực tiếp thì lấy session_user)
CREATE FUNCTION caller_role() RETURNS text LANGUAGE sql STABLE
AS $$ SELECT CASE WHEN current_setting('role') IN ('none','')
                  THEN session_user::text ELSE current_setting('role') END $$;

CREATE FUNCTION my_clearance() RETURNS int LANGUAGE sql STABLE SECURITY DEFINER
AS $$ SELECT clearance FROM mls_clearance WHERE username = caller_role() $$;

-- VIEW thực hiện FILTERING: giá trị có mức > clearance của user => hiện NULL
-- Đồng thời ẩn bộ mức cao nếu đã có bản polyinstantiation ở mức của user.
CREATE VIEW emp_mls_view AS
WITH me AS (SELECT my_clearance() AS c)
SELECT DISTINCT
    e.name,
    lv(e.c_name)                                                   AS c1,
    CASE WHEN e.c_salary  <= me.c THEN e.salary  END               AS salary,
    lv(LEAST(e.c_salary,  me.c))                                   AS c2,
    CASE WHEN e.c_jobperf <= me.c THEN e.jobperf END               AS job_performance,
    lv(LEAST(e.c_jobperf, me.c))                                   AS c3,
    lv(GREATEST(e.c_name, LEAST(e.c_salary, me.c), LEAST(e.c_jobperf, me.c))) AS tc
FROM emp_mls e, me
WHERE e.c_name <= me.c                                -- phải thấy được khóa (apparent key)
  AND NOT (e.tc > me.c AND EXISTS (                   -- có bản ở mức mình rồi thì ẩn bản bị lọc
        SELECT 1 FROM emp_mls x WHERE x.name = e.name AND x.tc <= me.c));

-- HÀM cập nhật tin cậy: tạo POLYINSTANTIATION khi user sửa giá trị mà họ không thấy
CREATE FUNCTION mls_update(p_name text, p_attr text, p_value text)
RETURNS text LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  me  int := my_clearance();
  r   emp_mls%ROWTYPE;
  cls int;
BEGIN
  SELECT * INTO r FROM emp_mls
  WHERE name = p_name AND c_name <= me
  ORDER BY (tc <= me) DESC, tc DESC LIMIT 1;
  IF NOT FOUND THEN RETURN 'Không tìm thấy ' || p_name; END IF;

  cls := CASE p_attr WHEN 'salary' THEN r.c_salary WHEN 'jobperf' THEN r.c_jobperf END;
  IF cls IS NULL THEN RAISE EXCEPTION 'Thuộc tính phải là salary hoặc jobperf'; END IF;

  IF cls < me THEN
    RAISE EXCEPTION '*-property: user mức % không được GHI XUỐNG giá trị mức %', lv(me), lv(cls);
  ELSIF cls = me THEN
    IF p_attr = 'salary' THEN UPDATE emp_mls SET salary  = p_value::numeric WHERE id = r.id;
    ELSE                      UPDATE emp_mls SET jobperf = p_value          WHERE id = r.id; END IF;
    RETURN 'Cập nhật bình thường (cùng mức ' || lv(me) || ')';
  ELSE
    -- Giá trị thật đang ở mức cao hơn, user không thấy. Từ chối => lộ thông tin (covert channel).
    -- Ghi đè => phá dữ liệu mật. Giải pháp: tạo thêm 1 bộ ở mức của user.
    INSERT INTO emp_mls (name, c_name, salary, c_salary, jobperf, c_jobperf) VALUES (
      r.name, r.c_name,
      CASE WHEN p_attr = 'salary'  THEN p_value::numeric WHEN r.c_salary  <= me THEN r.salary  END,
      CASE WHEN p_attr = 'salary'  THEN me WHEN r.c_salary  <= me THEN r.c_salary  ELSE me END,
      CASE WHEN p_attr = 'jobperf' THEN p_value          WHEN r.c_jobperf <= me THEN r.jobperf END,
      CASE WHEN p_attr = 'jobperf' THEN me WHEN r.c_jobperf <= me THEN r.c_jobperf ELSE me END);
    RETURN 'POLYINSTANTIATION: đã tạo bộ mới của ' || p_name || ' ở mức ' || lv(me);
  END IF;
END $$;

REVOKE ALL ON emp_mls, mls_clearance FROM PUBLIC;
GRANT SELECT  ON emp_mls_view TO mls_s, mls_c, mls_u;
GRANT EXECUTE ON FUNCTION mls_update(text,text,text) TO mls_s, mls_c, mls_u;

\echo ''
\echo '================ B2. Cùng 1 câu SELECT, 3 user thấy 3 kết quả khác nhau ================'
\echo '--- User mức S  (giống Hình 30.2a)'
SET ROLE mls_s;  SELECT * FROM emp_mls_view ORDER BY name;  RESET ROLE;
\echo '--- User mức C  (giống Hình 30.2b): lương Brown và đánh giá Smith thành NULL'
SET ROLE mls_c;  SELECT * FROM emp_mls_view ORDER BY name;  RESET ROLE;
\echo '--- User mức U  (giống Hình 30.2c): chỉ thấy tên Smith'
SET ROLE mls_u;  SELECT * FROM emp_mls_view ORDER BY name;  RESET ROLE;
\echo '--- Không ai được đọc bảng gốc'
SET ROLE mls_s;  SELECT * FROM emp_mls;  RESET ROLE;   -- LỖI

\echo ''
\echo '================ B3. User mức C sửa Job_performance của Smith = Excellent ================'
SET ROLE mls_c;
SELECT mls_update('Smith', 'jobperf', 'Excellent');
SELECT * FROM emp_mls_view ORDER BY name;     -- user C thấy Excellent
RESET ROLE;
\echo '--- User mức S giờ thấy 2 bộ Smith (giống Hình 30.2d) => polyinstantiation'
SET ROLE mls_s;  SELECT * FROM emp_mls_view ORDER BY name, tc;  RESET ROLE;

\echo ''
\echo '================ B4. Bài tập 30.34: user mức U sửa lương Smith = 50000 ================'
SET ROLE mls_u;
SELECT mls_update('Smith', 'salary', '50000');
SELECT * FROM emp_mls_view;
RESET ROLE;
SET ROLE mls_s;  SELECT * FROM emp_mls_view ORDER BY name, tc;  RESET ROLE;


-- #####################################################################
-- PHẦN C — LABEL SECURITY / ROW-LEVEL SECURITY (tái hiện Hình 30.5)
-- Nhãn dữ liệu = LEVEL : COMPARTMENTS : GROUP
-- Level: U=1, C=2, S=3, HS=4
-- Tương đương VPD của Oracle: DBMS tự gắn thêm điều kiện WHERE vào mọi truy vấn.
-- #####################################################################
\echo ''
\echo '================ C1. Bảng có nhãn ở từng dòng ================'
CREATE TABLE lbl_doc (
    id           int PRIMARY KEY,
    noi_dung     text,
    level        int,       -- mức nhạy cảm của dòng
    compartments text[],    -- ngăn: dự án/bộ phận (CHEM, FIN, ...)
    grp          text       -- nhóm sở hữu (WR, WR_SAL, ...); NULL = không giới hạn nhóm
);
INSERT INTO lbl_doc VALUES
  (1, 'Row 1: công thức hóa chất + tài chính', 3, '{CHEM,FIN}', 'WR'),
  (2, 'Row 2: doanh số bí mật vùng WR_SAL',    4, '{FIN}',      'WR_SAL'),
  (3, 'Row 3: báo cáo tài chính công khai',    1, '{FIN}',      NULL),
  (4, 'Row 4: chi phí bán hàng WR_SAL',        2, '{FIN}',      'WR_SAL');

-- Nhãn của user. Nhóm WR bao gồm nhóm con WR_SAL (nhóm phân cấp) => ghi cả hai.
CREATE TABLE lbl_user_label (
    username     text PRIMARY KEY,
    max_level    int,
    min_level    int,     -- mức thấp nhất được phép GHI
    compartments text[],
    groups       text[]
);
CREATE ROLE lbl_user1 LOGIN PASSWORD 'demo';
CREATE ROLE lbl_user2 LOGIN PASSWORD 'demo';
INSERT INTO lbl_user_label VALUES
  ('lbl_user1', 4, 2, '{FIN}', '{WR,WR_SAL}'),   -- HS  FIN : WR
  ('lbl_user2', 3, 2, '{FIN}', '{WR_SAL}');      -- S   FIN : WR_SAL

GRANT SELECT, INSERT ON lbl_doc TO lbl_user1, lbl_user2;
GRANT SELECT ON lbl_user_label TO lbl_user1, lbl_user2;  -- policy cần đọc nhãn của chính user

\echo ''
\echo '================ C2. Bật Row-Level Security + khai báo policy ================'
ALTER TABLE lbl_doc ENABLE ROW LEVEL SECURITY;

-- ĐỌC: level dòng <= max_level user, user có ĐỦ mọi compartment của dòng, user thuộc nhóm của dòng
CREATE POLICY doc_read ON lbl_doc FOR SELECT
USING (EXISTS (
    SELECT 1 FROM lbl_user_label u
    WHERE u.username = current_user
      AND lbl_doc.level <= u.max_level
      AND lbl_doc.compartments <@ u.compartments
      AND (lbl_doc.grp IS NULL OR lbl_doc.grp = ANY (u.groups))));

-- GHI: nhãn dòng mới phải nằm giữa min_level và max_level của user (không ghi xuống quá thấp)
CREATE POLICY doc_write ON lbl_doc FOR INSERT
WITH CHECK (EXISTS (
    SELECT 1 FROM lbl_user_label u
    WHERE u.username = current_user
      AND lbl_doc.level BETWEEN u.min_level AND u.max_level
      AND lbl_doc.compartments <@ u.compartments));

\echo ''
\echo '================ C3. Cùng câu "SELECT * FROM lbl_doc" nhưng kết quả khác nhau ================'
\echo '--- User 1 (HS, FIN, WR): thấy dòng 2, 3, 4. Không thấy dòng 1 vì thiếu compartment CHEM'
SET ROLE lbl_user1;  SELECT id, noi_dung FROM lbl_doc ORDER BY id;  RESET ROLE;
\echo '--- User 2 (S, FIN, WR_SAL): thấy dòng 3, 4. Dòng 2 là HS > S; dòng 1 thiếu CHEM'
SET ROLE lbl_user2;  SELECT id, noi_dung FROM lbl_doc ORDER BY id;  RESET ROLE;
\echo '--- Kể cả cố tình WHERE id = 2 cũng không lấy được'
SET ROLE lbl_user2;  SELECT * FROM lbl_doc WHERE id = 2;  RESET ROLE;

\echo ''
\echo '================ C4. Quy tắc ghi ================'
SET ROLE lbl_user2;
INSERT INTO lbl_doc VALUES (5, 'Ghi ở mức C: hợp lệ',          2, '{FIN}', 'WR_SAL');  -- OK
INSERT INTO lbl_doc VALUES (6, 'Ghi xuống mức U: bị chặn',      1, '{FIN}', NULL);      -- LỖI: thấp hơn min_level
INSERT INTO lbl_doc VALUES (7, 'Ghi mức HS: vượt quyền',        4, '{FIN}', 'WR_SAL');  -- LỖI: cao hơn max_level
RESET ROLE;

\echo '--- Xem query plan: DBMS tự chèn điều kiện của policy vào câu truy vấn (ý tưởng VPD)'
SET ROLE lbl_user2;  EXPLAIN (COSTS OFF) SELECT * FROM lbl_doc;  RESET ROLE;
