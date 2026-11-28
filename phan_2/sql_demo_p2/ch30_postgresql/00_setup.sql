-- =====================================================================
-- 00_setup.sql — CSDL DEMO DÙNG CHUNG (Người 1 phụ trách)
-- Chủ đề: Chapter 30 – Database Security (Elmasri & Navathe, 7th ed.)
--
-- Cách chạy (PostgreSQL 14+), đăng nhập bằng superuser "postgres":
--     psql -U postgres -f 00_setup.sql
-- Script này XÓA và TẠO LẠI database "secdemo" => chạy lại bất cứ lúc nào
-- để đưa demo về trạng thái ban đầu (nên chạy lại trước mỗi buổi tập).
-- =====================================================================

\set ON_ERROR_STOP on

DROP DATABASE IF EXISTS secdemo;
CREATE DATABASE secdemo;
\c secdemo

-- ---------------------------------------------------------------------
-- 1. Các tài khoản (role) dùng trong demo. Role là đối tượng cấp cluster,
--    nên xóa đi tạo lại để mỗi lần chạy đều sạch.
-- ---------------------------------------------------------------------
DO $$
DECLARE r text;
BEGIN
  FOREACH r IN ARRAY ARRAY[
      'a1','a2','a3','a4',                         -- Demo DAC (mục 30.2.5)
      'employee_role','manager_role',              -- Demo RBAC
      'u_nhanvien','u_truongphong',
      'mls_s','mls_c','mls_u',                     -- Demo MAC đa mức (Hình 30.2)
      'lbl_user1','lbl_user2',                     -- Demo label security (Hình 30.5)
      'analyst'                                    -- Demo statistical DB
  ] LOOP
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r) THEN
      EXECUTE format('DROP OWNED BY %I CASCADE', r);
      EXECUTE format('DROP ROLE %I', r);
    END IF;
  END LOOP;
END $$;

-- Mật khẩu ở đây chỉ dùng cho môi trường demo trên máy cá nhân.
CREATE ROLE a1 LOGIN PASSWORD 'demo';
CREATE ROLE a2 LOGIN PASSWORD 'demo';
CREATE ROLE a3 LOGIN PASSWORD 'demo';
CREATE ROLE a4 LOGIN PASSWORD 'demo';

-- Trong sách: GRANT CREATETAB TO A1;
-- PostgreSQL không có CREATETAB; tương đương là cho phép A1 tạo bảng trong schema public.
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
GRANT  CREATE ON SCHEMA public TO a1;

-- ---------------------------------------------------------------------
-- 2. EMPLOYEE và DEPARTMENT (Hình 30.1) — do A1 tạo => A1 là OWNER
-- ---------------------------------------------------------------------
SET ROLE a1;

CREATE TABLE department (
    dname    varchar(30) NOT NULL,
    dnumber  int PRIMARY KEY,
    mgr_ssn  char(9)
);

CREATE TABLE employee (
    ssn      char(9) PRIMARY KEY,
    name     varchar(40) NOT NULL,
    bdate    date,
    address  varchar(60),
    sex      char(1),
    salary   numeric(10,2),
    dno      int REFERENCES department(dnumber)
);

INSERT INTO department VALUES
  ('Research',       5, '333445555'),
  ('Administration', 4, '987654321'),
  ('Headquarters',   1, '888665555');

INSERT INTO employee VALUES
  ('123456789','John Smith',     '1965-01-09','731 Fondren, Houston, TX',  'M', 30000, 5),
  ('333445555','Franklin Wong',  '1955-12-08','638 Voss, Houston, TX',     'M', 40000, 5),
  ('999887777','Alicia Zelaya',  '1968-01-19','3321 Castle, Spring, TX',   'F', 25000, 4),
  ('987654321','Jennifer Wallace','1941-06-20','291 Berry, Bellaire, TX',  'F', 43000, 4),
  ('666884444','Ramesh Narayan', '1962-09-15','975 Fire Oak, Humble, TX',  'M', 38000, 5),
  ('453453453','Joyce English',  '1972-07-31','5631 Rice, Houston, TX',    'F', 25000, 5),
  ('987987987','Ahmad Jabbar',   '1969-03-29','980 Dallas, Houston, TX',   'M', 25000, 4),
  ('888665555','James Borg',     '1937-11-10','450 Stone, Houston, TX',    'M', 55000, 1);

RESET ROLE;

-- ---------------------------------------------------------------------
-- 3. Bảng PERSON (Hình 30.3) cho demo Statistical Database Security.
--    Chủ sở hữu là postgres; user "analyst" KHÔNG được SELECT trực tiếp.
--    Jane Smith là người DUY NHẤT: nữ, Ph.D., sống ở Bellaire, Texas.
-- ---------------------------------------------------------------------
CREATE TABLE person (
    name        varchar(40),
    ssn         char(9) PRIMARY KEY,
    income      numeric(10,2),
    address     varchar(60),
    city        varchar(30),
    state       varchar(20),
    zip         char(5),
    sex         char(1),
    last_degree varchar(10)
);

INSERT INTO person VALUES
  ('Jane Smith',     '100000001', 98000, '12 Maple',    'Bellaire','Texas','77401','F','Ph.D.'),
  ('Tom Baker',      '100000002', 52000, '4 Oak',       'Bellaire','Texas','77401','M','Ph.D.'),
  ('Linda Ray',      '100000003', 61000, '9 Pine',      'Bellaire','Texas','77401','F','M.S.'),
  ('Mary Jones',     '100000004', 47000, '77 Elm',      'Bellaire','Texas','77401','F','B.S.'),
  ('Kevin Hart',     '100000005', 45000, '21 Birch',    'Bellaire','Texas','77401','M','B.S.'),
  ('Anna Lee',       '100000006', 88000, '3 Cedar',     'Houston', 'Texas','77001','F','Ph.D.'),
  ('Rosa Diaz',      '100000007', 91000, '8 Walnut',    'Houston', 'Texas','77002','F','Ph.D.'),
  ('Chen Wei',       '100000008', 85000, '15 Spruce',   'Houston', 'Texas','77003','F','Ph.D.'),
  ('Peter Pan',      '100000009', 39000, '1 Neverland', 'Houston', 'Texas','77004','M','B.S.'),
  ('Sara Connor',    '100000010', 56000, '88 Sky',      'Houston', 'Texas','77005','F','M.S.'),
  ('David Kim',      '100000011', 72000, '6 River',     'Houston', 'Texas','77006','M','M.S.'),
  ('Laura Palmer',   '100000012', 43000, '9 Twin Peaks','Dallas',  'Texas','75001','F','B.S.'),
  ('Mike Ross',      '100000013', 67000, '40 Law St',   'Dallas',  'Texas','75002','M','M.S.'),
  ('Nina Simone',    '100000014', 94000, '5 Jazz Ave',  'Dallas',  'Texas','75003','F','Ph.D.'),
  ('Omar Little',    '100000015', 30000, '12 Corner',   'Dallas',  'Texas','75004','M','B.S.'),
  ('Grace Hopper',   '100000016',102000, '7 Navy Rd',   'Dallas',  'Texas','75005','F','Ph.D.'),
  ('Ada Lovelace',   '100000017', 89000, '2 Engine St', 'Dallas',  'Texas','75006','F','Ph.D.');

-- Tài khoản nhà thống kê: chỉ được gọi hàm thống kê (tạo trong 03_statistical_demo.sql)
CREATE ROLE analyst LOGIN PASSWORD 'demo';
REVOKE ALL ON person FROM PUBLIC;

\echo '>>> Đã tạo xong database secdemo, các bảng department, employee, person và các user a1..a4, analyst.'
