-- =====================================================================
-- 04_encryption_demo.sql — MÃ HÓA DỮ LIỆU TRONG CSDL (Người 4)
-- Mục 30.7: mã hóa đối xứng (AES), băm mật khẩu, message digest.
-- Dùng extension pgcrypto (có sẵn trong bộ cài PostgreSQL chuẩn).
--
-- Chạy SAU 00_setup.sql:  psql -U postgres -d secdemo -f 04_encryption_demo.sql
-- Phần RSA (khóa công khai) và chữ ký số xem file demo_rsa/rsa_demo.py
-- =====================================================================

\set ON_ERROR_STOP off
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- ---------------------------------------------------------------------
\echo ''
\echo '================ BƯỚC 1: Lưu lương dạng BẢN RÕ (plaintext) => ai lấy được file/bản backup là đọc được ================'
SELECT ssn, name, salary FROM employee LIMIT 3;

-- ---------------------------------------------------------------------
\echo ''
\echo '================ BƯỚC 2: Mã hóa cột lương bằng AES-256 (khóa đối xứng) ================'
CREATE TABLE employee_secure (
    ssn        char(9) PRIMARY KEY,
    name       varchar(40),
    salary_enc bytea              -- CIPHERTEXT
);

-- Trong thực tế khóa KHÔNG được viết thẳng vào code mà lấy từ nơi quản lý khóa (key vault).
\set khoa 'Khoa-Bi-Mat-Cua-Nhom-2026'

INSERT INTO employee_secure
SELECT ssn, name,
       pgp_sym_encrypt(salary::text, :'khoa', 'cipher-algo=aes256')
FROM employee;

\echo '--- Kẻ trộm đọc được bảng nhưng KHÔNG có khóa: chỉ thấy chuỗi byte vô nghĩa'
SELECT ssn, name, substr(encode(salary_enc, 'hex'), 1, 48) || '...' AS salary_enc
FROM employee_secure LIMIT 3;

\echo '--- Người có khóa ĐÚNG giải mã được'
SELECT ssn, name, pgp_sym_decrypt(salary_enc, :'khoa')::numeric AS salary
FROM employee_secure LIMIT 3;

\echo '--- Dùng khóa SAI => lỗi "Wrong key or corrupt data"'
SELECT pgp_sym_decrypt(salary_enc, 'doan-bua') FROM employee_secure LIMIT 1;

\echo '--- Cùng 1 giá trị, mã hóa 2 lần ra 2 ciphertext KHÁC nhau (có salt ngẫu nhiên)'
SELECT encode(pgp_sym_encrypt('30000', :'khoa'), 'hex') = encode(pgp_sym_encrypt('30000', :'khoa'), 'hex')
       AS "hai ciphertext giống nhau?";

-- ---------------------------------------------------------------------
\echo ''
\echo '================ BƯỚC 3: Lưu MẬT KHẨU đúng cách: BĂM + SALT, không mã hóa 2 chiều ================'
\echo '(Mục 30.1.4: bảng AccountNumber/Password phải được bảo vệ)'
CREATE TABLE app_account (
    username text PRIMARY KEY,
    pw_hash  text
);
INSERT INTO app_account VALUES
  ('jake',  crypt('jakespasswd', gen_salt('bf'))),
  ('alice', crypt('jakespasswd', gen_salt('bf')));   -- cùng mật khẩu với jake

\echo '--- Cùng mật khẩu nhưng 2 hash khác nhau nhờ salt; không thể "giải mã" ngược lại'
SELECT username, pw_hash FROM app_account;

\echo '--- Kiểm tra đăng nhập: băm mật khẩu nhập vào với cùng salt rồi so sánh'
SELECT username, (pw_hash = crypt('jakespasswd', pw_hash)) AS dung_mat_khau FROM app_account WHERE username = 'jake';
SELECT username, (pw_hash = crypt('sai-mat-khau', pw_hash)) AS dung_mat_khau FROM app_account WHERE username = 'jake';

-- ---------------------------------------------------------------------
\echo ''
\echo '================ BƯỚC 4: Message digest: phát hiện dữ liệu bị sửa (nền tảng của chữ ký số) ================'
SELECT encode(digest('Chuyen 100 USD cho Bob', 'sha256'), 'hex') AS digest_goc;
SELECT encode(digest('Chuyen 900 USD cho Bob', 'sha256'), 'hex') AS digest_bi_sua;
\echo '>>> Chỉ đổi 1 ký tự mà digest đổi hoàn toàn. Chữ ký số = digest được mã hóa bằng KHÓA RIÊNG'
\echo '>>> của người ký (xem rsa_demo.py).'
