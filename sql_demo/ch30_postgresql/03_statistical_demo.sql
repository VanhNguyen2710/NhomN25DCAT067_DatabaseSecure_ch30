-- =====================================================================
-- 03_statistical_demo.sql — STATISTICAL DATABASE SECURITY (Người 3)
-- Mục 30.5: dùng truy vấn thống kê (COUNT, SUM, AVG) để SUY RA dữ liệu cá nhân,
-- rồi chặn bằng ngưỡng kích thước tập kết quả và bằng cách thêm nhiễu.
--
-- Chạy SAU 00_setup.sql:  psql -U postgres -d secdemo -f 03_statistical_demo.sql
-- =====================================================================

\set ON_ERROR_STOP off

-- ---------------------------------------------------------------------
-- PHIÊN BẢN 1 (có lỗ hổng): chỉ trả COUNT, SUM, AVG; không bao giờ trả từng dòng.
-- Tham số NULL = không lọc theo tiêu chí đó.
-- ---------------------------------------------------------------------
CREATE FUNCTION stat_v1(p_sex char(1), p_degree text, p_city text, p_state text,
                        OUT so_nguoi bigint, OUT tong numeric, OUT trung_binh numeric)
LANGUAGE sql STABLE SECURITY DEFINER AS $$
  SELECT count(*), sum(income), round(avg(income), 0)
  FROM person
  WHERE (p_sex    IS NULL OR sex = p_sex)
    AND (p_degree IS NULL OR last_degree = p_degree)
    AND (p_city   IS NULL OR city = p_city)
    AND (p_state  IS NULL OR state = p_state);
$$;

-- ---------------------------------------------------------------------
-- PHIÊN BẢN 2 (đã vá một phần): từ chối nếu tập kết quả có ít hơn K = 3 người
-- ---------------------------------------------------------------------
CREATE FUNCTION stat_v2(p_sex char(1), p_degree text, p_city text, p_state text,
                        OUT so_nguoi bigint, OUT tong numeric, OUT trung_binh numeric)
LANGUAGE plpgsql STABLE SECURITY DEFINER AS $$
DECLARE k CONSTANT int := 3;
BEGIN
  SELECT * INTO so_nguoi, tong, trung_binh FROM stat_v1(p_sex, p_degree, p_city, p_state);
  IF so_nguoi < k THEN
    RAISE EXCEPTION 'Từ chối: tập kết quả chỉ có % người (< %), có nguy cơ lộ thông tin cá nhân',
                    so_nguoi, k;
  END IF;
END $$;

-- ---------------------------------------------------------------------
-- PHIÊN BẢN 3: ngưỡng + NHIỄU ngẫu nhiên khoảng ±5% (làm tròn đến hàng trăm)
-- ---------------------------------------------------------------------
CREATE FUNCTION stat_v3_noise(p_sex char(1), p_degree text, p_city text, p_state text,
                              OUT so_nguoi bigint, OUT tong numeric, OUT trung_binh numeric)
LANGUAGE plpgsql VOLATILE SECURITY DEFINER AS $$
BEGIN
  SELECT * INTO so_nguoi, tong, trung_binh FROM stat_v2(p_sex, p_degree, p_city, p_state);
  tong       := round(tong * (0.95 + random() * 0.10)::numeric, -2);
  trung_binh := round(tong / so_nguoi, -2);
END $$;

REVOKE ALL ON FUNCTION stat_v1, stat_v2, stat_v3_noise FROM PUBLIC;
GRANT EXECUTE ON FUNCTION stat_v1, stat_v2, stat_v3_noise TO analyst;

-- =====================================================================
\echo ''
\echo '================ BƯỚC 1: analyst KHÔNG được xem từng dòng, chỉ được hỏi thống kê ================'
SET ROLE analyst;
SELECT name, income FROM person;                               -- LỖI: permission denied
SELECT * FROM stat_v1(NULL, NULL, NULL, 'Texas');              -- OK: toàn bang Texas
SELECT * FROM stat_v1('F', 'Ph.D.', NULL, 'Texas');            -- OK: nữ có bằng Ph.D.
RESET ROLE;

\echo ''
\echo '================ BƯỚC 2: TẤN CÔNG SUY DIỄN (đúng ví dụ trong sách) ================'
\echo 'Kẻ tấn công biết: Jane Smith là nữ, có bằng Ph.D., sống ở Bellaire, Texas.'
SET ROLE analyst;
\echo '--- Q1: COUNT với điều kiện rất hẹp'
SELECT so_nguoi FROM stat_v1('F', 'Ph.D.', 'Bellaire', 'Texas');          -- = 1 => chỉ có 1 người!
\echo '--- Q2: AVG với cùng điều kiện => CHÍNH LÀ thu nhập của Jane Smith'
SELECT trung_binh AS "thu nhập Jane Smith" FROM stat_v1('F', 'Ph.D.', 'Bellaire', 'Texas');
RESET ROLE;

\echo ''
\echo '================ BƯỚC 3: PHÒNG THỦ 1: ngưỡng tối thiểu K = 3 người ================'
SET ROLE analyst;
SELECT * FROM stat_v2('F', 'Ph.D.', 'Bellaire', 'Texas');      -- LỖI: bị từ chối (1 người)
SELECT * FROM stat_v2(NULL, NULL, 'Bellaire', 'Texas');        -- OK: 5 người
RESET ROLE;

\echo ''
\echo '================ BƯỚC 4: VƯỢT NGƯỠNG bằng phép trừ (tracker attack) ================'
\echo 'Ba câu hỏi, câu nào cũng có ít nhất 3 người nên đều được trả lời:'
\echo '  T  = nữ Ph.D. ở Texas      (7 người)'
\echo '  H  = nữ Ph.D. ở Houston    (3 người)'
\echo '  D  = nữ Ph.D. ở Dallas     (3 người)'
\echo '  => T - H - D = nữ Ph.D. ở Bellaire = đúng 1 người là Jane Smith'
SET ROLE analyst;
SELECT t.so_nguoi AS n_texas, h.so_nguoi AS n_houston, d.so_nguoi AS n_dallas,
       t.tong - h.tong - d.tong AS "thu nhập Jane Smith (suy ra)"
FROM stat_v2('F', 'Ph.D.', NULL,      'Texas') t,
     stat_v2('F', 'Ph.D.', 'Houston', 'Texas') h,
     stat_v2('F', 'Ph.D.', 'Dallas',  'Texas') d;
RESET ROLE;
\echo '>>> Ý chính: chỉ đặt ngưỡng là CHƯA ĐỦ. Sách gợi ý thêm: cấm chuỗi truy vấn lặp lại'
\echo '>>> cùng một tập, thêm nhiễu, phân vùng dữ liệu theo nhóm có kích thước tối thiểu.'

\echo ''
\echo '================ BƯỚC 5: PHÒNG THỦ 2: thêm nhiễu ================'
SET ROLE analyst;
SELECT t.tong - h.tong - d.tong AS "kết quả suy ra (sai lệch)"
FROM stat_v3_noise('F', 'Ph.D.', NULL,      'Texas') t,
     stat_v3_noise('F', 'Ph.D.', 'Houston', 'Texas') h,
     stat_v3_noise('F', 'Ph.D.', 'Dallas',  'Texas') d;
SELECT * FROM stat_v3_noise(NULL, NULL, NULL, 'Texas');        -- chạy lại vài lần: mỗi lần hơi khác
RESET ROLE;
\echo '>>> Đánh đổi: số liệu thống kê kém chính xác hơn (security vs precision, mục 30.1.5).'

\echo ''
\echo '--- Đối chiếu (chỉ superuser xem được): thu nhập thật của Jane Smith'
SELECT name, income FROM person WHERE name = 'Jane Smith';
