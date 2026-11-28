-- Phần 1: Thiết kế và truy vấn CSDL quản lý dự án trên SQL Server
-- Script tạo lại database QLDA_P1. Chỉ chạy trong môi trường thực hành.

USE master;
GO
IF DB_ID(N'QLDA_P1') IS NOT NULL
BEGIN
    ALTER DATABASE QLDA_P1 SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE QLDA_P1;
END;
GO
CREATE DATABASE QLDA_P1;
GO
USE QLDA_P1;
GO

CREATE TABLE DEPARTMENT (
    Dnumber int          NOT NULL,
    Dname   nvarchar(30) NOT NULL,
    CONSTRAINT PK_DEPARTMENT PRIMARY KEY (Dnumber),
    CONSTRAINT UQ_DEPARTMENT_Dname UNIQUE (Dname)
);

CREATE TABLE EMPLOYEE (
    SSN    char(9)       NOT NULL,
    Name   nvarchar(50)  NOT NULL,
    Salary decimal(12,2) NOT NULL,
    Dno    int           NOT NULL,
    CONSTRAINT PK_EMPLOYEE PRIMARY KEY (SSN),
    CONSTRAINT CK_EMPLOYEE_Salary CHECK (Salary > 0),
    CONSTRAINT FK_EMPLOYEE_DEPARTMENT FOREIGN KEY (Dno)
        REFERENCES DEPARTMENT (Dnumber)
);

CREATE TABLE PROJECT (
    Pnumber int          NOT NULL,
    Pname   nvarchar(50) NOT NULL,
    CONSTRAINT PK_PROJECT PRIMARY KEY (Pnumber),
    CONSTRAINT UQ_PROJECT_Pname UNIQUE (Pname)
);

CREATE TABLE WORKS_ON (
    SSN     char(9)      NOT NULL,
    Pnumber int          NOT NULL,
    Hours   decimal(4,1) NOT NULL,
    CONSTRAINT PK_WORKS_ON PRIMARY KEY (SSN, Pnumber),
    CONSTRAINT CK_WORKS_ON_Hours CHECK (Hours > 0 AND Hours <= 60),
    CONSTRAINT FK_WORKS_ON_EMPLOYEE FOREIGN KEY (SSN) REFERENCES EMPLOYEE (SSN),
    CONSTRAINT FK_WORKS_ON_PROJECT FOREIGN KEY (Pnumber) REFERENCES PROJECT (Pnumber)
);
GO

INSERT INTO DEPARTMENT (Dnumber, Dname) VALUES
    (1, N'Ban Giám đốc'), (4, N'Hành chính'), (5, N'Nghiên cứu');

INSERT INTO EMPLOYEE (SSN, Name, Salary, Dno) VALUES
    ('888665555', N'Nguyễn Văn Bình', 55000, 1),
    ('987654321', N'Trần Thị Lan',    43000, 4),
    ('987987987', N'Lê Văn Cường',    25000, 4),
    ('999887777', N'Phạm Thị Dung',   25000, 4),
    ('123456789', N'Hoàng Văn Em',    30000, 5),
    ('333445555', N'Vũ Thị Phương',   40000, 5),
    ('453453453', N'Đỗ Văn Giang',    25000, 5),
    ('666884444', N'Bùi Thị Hạnh',    38000, 5);

INSERT INTO PROJECT (Pnumber, Pname) VALUES
    (1, N'Sản phẩm X'), (2, N'Sản phẩm Y'), (3, N'Sản phẩm Z'),
    (10, N'Tin học hóa'), (20, N'Tái cơ cấu'), (30, N'Phúc lợi');

INSERT INTO WORKS_ON (SSN, Pnumber, Hours) VALUES
    ('123456789', 1, 32.5), ('123456789', 2, 7.5), ('666884444', 3, 40.0),
    ('453453453', 1, 20.0), ('453453453', 2, 20.0),
    ('333445555', 2, 10.0), ('333445555', 3, 10.0),
    ('333445555', 10, 10.0), ('333445555', 20, 10.0),
    ('999887777', 30, 30.0), ('999887777', 10, 10.0),
    ('987987987', 10, 35.0), ('987987987', 30, 5.0),
    ('987654321', 30, 20.0), ('987654321', 20, 15.0);
GO

-- Q1. Nhân viên có lương trên 30000, giảm dần theo lương.
SELECT SSN, Name, Salary
FROM EMPLOYEE
WHERE Salary > 30000
ORDER BY Salary DESC;

-- Q2. Nhân viên kèm tên phòng ban.
SELECT E.SSN, E.Name, D.Dname
FROM EMPLOYEE E
JOIN DEPARTMENT D ON D.Dnumber = E.Dno;

-- Q3. Ai làm dự án nào, bao nhiêu giờ.
SELECT E.Name, P.Pname, W.Hours
FROM WORKS_ON W
JOIN EMPLOYEE E ON E.SSN = W.SSN
JOIN PROJECT P ON P.Pnumber = W.Pnumber;

-- Q4. Số nhân viên, tổng lương và lương trung bình theo phòng.
SELECT D.Dname, COUNT(*) AS so_nv,
       SUM(E.Salary) AS tong_luong, AVG(E.Salary) AS luong_tb
FROM DEPARTMENT D
JOIN EMPLOYEE E ON E.Dno = D.Dnumber
GROUP BY D.Dname;

-- Q5. Số người và tổng giờ của mỗi dự án.
SELECT P.Pnumber, P.Pname, COUNT(W.SSN) AS so_nguoi,
       ISNULL(SUM(W.Hours), 0) AS tong_gio
FROM PROJECT P
LEFT JOIN WORKS_ON W ON W.Pnumber = P.Pnumber
GROUP BY P.Pnumber, P.Pname;

-- Q6. Dự án có từ ba người tham gia.
SELECT P.Pname, COUNT(*) AS so_nguoi
FROM PROJECT P
JOIN WORKS_ON W ON W.Pnumber = P.Pnumber
GROUP BY P.Pname
HAVING COUNT(*) >= 3;

-- Q7. Nhân viên chưa tham gia dự án.
SELECT E.SSN, E.Name
FROM EMPLOYEE E
LEFT JOIN WORKS_ON W ON W.SSN = E.SSN
WHERE W.SSN IS NULL;

-- Q8. Nhân viên có lương cao hơn trung bình phòng mình.
SELECT E.Name, E.Salary, E.Dno
FROM EMPLOYEE E
WHERE E.Salary > (
    SELECT AVG(E2.Salary) FROM EMPLOYEE E2 WHERE E2.Dno = E.Dno
);

-- Q9. Nhân viên làm dự án Sản phẩm X.
SELECT Name
FROM EMPLOYEE
WHERE SSN IN (
    SELECT W.SSN
    FROM WORKS_ON W
    JOIN PROJECT P ON P.Pnumber = W.Pnumber
    WHERE P.Pname = N'Sản phẩm X'
);

-- Q10. Nhân viên làm tất cả dự án mà Hoàng Văn Em làm.
SELECT E.Name
FROM EMPLOYEE E
WHERE E.SSN <> '123456789'
  AND NOT EXISTS (
      SELECT W1.Pnumber FROM WORKS_ON W1 WHERE W1.SSN = '123456789'
      EXCEPT
      SELECT W2.Pnumber FROM WORKS_ON W2 WHERE W2.SSN = E.SSN
  );

-- Q11. Phòng có tổng giờ làm dự án cao nhất.
SELECT TOP 1 WITH TIES D.Dname, SUM(W.Hours) AS tong_gio
FROM DEPARTMENT D
JOIN EMPLOYEE E ON E.Dno = D.Dnumber
JOIN WORKS_ON W ON W.SSN = E.SSN
GROUP BY D.Dname
ORDER BY SUM(W.Hours) DESC;

-- Q12. Tăng 10% lương cho người làm dự án Tin học hóa trên 30 giờ.
UPDATE E
SET E.Salary = E.Salary * 1.10
FROM EMPLOYEE E
JOIN WORKS_ON W ON W.SSN = E.SSN
JOIN PROJECT P ON P.Pnumber = W.Pnumber
WHERE P.Pname = N'Tin học hóa' AND W.Hours > 30;

SELECT SSN, Name, Salary FROM EMPLOYEE WHERE SSN = '987987987';
GO
