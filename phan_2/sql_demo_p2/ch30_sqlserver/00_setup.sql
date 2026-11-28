-- =====================================================================
-- 00_setup.sql: CSDL DEMO DÙNG CHUNG (SQL Server 2016 SP1+)
-- XÓA và tạo lại database Ch30_SecDemo. Chạy lại trước mỗi lần demo.
-- Các user đều WITHOUT LOGIN: không cần mật khẩu, không cần bật Mixed Mode.
-- =====================================================================
SET NOEXEC OFF;
SET NOCOUNT ON;
GO
USE master;
GO
IF DB_ID(N'Ch30_SecDemo') IS NOT NULL
BEGIN
    ALTER DATABASE Ch30_SecDemo SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE Ch30_SecDemo;
END;
GO
CREATE DATABASE Ch30_SecDemo;
GO
USE Ch30_SecDemo;
GO
IF DB_NAME() <> N'Ch30_SecDemo' SET NOEXEC ON;
GO
CREATE USER a1 WITHOUT LOGIN;
CREATE USER a2 WITHOUT LOGIN;
CREATE USER a3 WITHOUT LOGIN;
CREATE USER a4 WITHOUT LOGIN;
CREATE USER analyst WITHOUT LOGIN;
GRANT CREATE TABLE, CREATE VIEW TO a1;   -- tương đương GRANT CREATETAB TO A1 trong sách
GO
CREATE SCHEMA company AUTHORIZATION a1;  -- giống CREATE SCHEMA ... AUTHORIZATION A1 trong sách
GO
EXECUTE AS USER = 'a1';                  -- A1 tạo bảng nên A1 là owner
GO
CREATE TABLE company.department (
    dname   varchar(30) NOT NULL,
    dnumber int PRIMARY KEY,
    mgr_ssn char(9)
);
CREATE TABLE company.employee (
    ssn     char(9) PRIMARY KEY,
    name    varchar(40) NOT NULL,
    bdate   date,
    address varchar(60),
    sex     char(1),
    salary  decimal(10,2),
    dno     int REFERENCES company.department(dnumber)
);
GO
REVERT;
GO
CREATE TABLE dbo.person (
    name        varchar(40),
    ssn         char(9) PRIMARY KEY,
    income      decimal(10,2),
    address     varchar(60),
    city        varchar(30),
    state       varchar(20),
    zip         char(5),
    sex         char(1),
    last_degree varchar(10)
);
GO
INSERT INTO company.department VALUES
  ('Research',       5, '333445555'),
  ('Administration', 4, '987654321'),
  ('Headquarters',   1, '888665555');
GO
INSERT INTO company.employee VALUES
  ('123456789','John Smith',     '1965-01-09','731 Fondren, Houston, TX',  'M', 30000, 5),
  ('333445555','Franklin Wong',  '1955-12-08','638 Voss, Houston, TX',     'M', 40000, 5),
  ('999887777','Alicia Zelaya',  '1968-01-19','3321 Castle, Spring, TX',   'F', 25000, 4),
  ('987654321','Jennifer Wallace','1941-06-20','291 Berry, Bellaire, TX',  'F', 43000, 4),
  ('666884444','Ramesh Narayan', '1962-09-15','975 Fire Oak, Humble, TX',  'M', 38000, 5),
  ('453453453','Joyce English',  '1972-07-31','5631 Rice, Houston, TX',    'F', 25000, 5),
  ('987987987','Ahmad Jabbar',   '1969-03-29','980 Dallas, Houston, TX',   'M', 25000, 4),
  ('888665555','James Borg',     '1937-11-10','450 Stone, Houston, TX',    'M', 55000, 1);
GO
INSERT INTO dbo.person VALUES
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
GO
PRINT N'Đã tạo xong Ch30_SecDemo.';
SET NOEXEC OFF;
GO
