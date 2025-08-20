
/*
    Database: PersonalFinanceDB
    Description: SQL Server schema for a personal finance manager
    Author: ChatGPT
    Date: 2025-08-19
*/

-- Create Database (optional: comment out if you already created it)
IF DB_ID(N'PersonalFinanceDB') IS NULL
BEGIN
    CREATE DATABASE PersonalFinanceDB;
END
GO

USE PersonalFinanceDB;
GO

-- Schemas
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'pfm')
    EXEC('CREATE SCHEMA pfm AUTHORIZATION dbo;');
GO

-- Tables
IF OBJECT_ID('pfm.Users','U') IS NOT NULL DROP TABLE pfm.Users;
IF OBJECT_ID('pfm.Categories','U') IS NOT NULL DROP TABLE pfm.Categories;
IF OBJECT_ID('pfm.Transactions','U') IS NOT NULL DROP TABLE pfm.Transactions;
GO

CREATE TABLE pfm.Users (
    UserId          INT IDENTITY(1,1) PRIMARY KEY,
    Username        NVARCHAR(100) NOT NULL UNIQUE,
    FullName        NVARCHAR(200) NOT NULL,
    Email           NVARCHAR(320) NULL,
    CreatedAt       DATETIME2(0) NOT NULL CONSTRAINT DF_Users_CreatedAt DEFAULT (SYSUTCDATETIME()),
    IsActive        BIT NOT NULL CONSTRAINT DF_Users_IsActive DEFAULT (1)
);
GO

CREATE TABLE pfm.Categories (
    CategoryId      INT IDENTITY(1,1) PRIMARY KEY,
    UserId          INT NOT NULL,
    Name            NVARCHAR(150) NOT NULL,
    Type            CHAR(1) NOT NULL, -- 'I' Income, 'E' Expense
    IsArchived      BIT NOT NULL CONSTRAINT DF_Categories_IsArchived DEFAULT (0),
    CreatedAt       DATETIME2(0) NOT NULL CONSTRAINT DF_Categories_CreatedAt DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT UQ_Categories_User_Name UNIQUE(UserId, Name),
    CONSTRAINT CK_Categories_Type CHECK (Type IN ('I','E')),
    CONSTRAINT FK_Categories_Users FOREIGN KEY (UserId) REFERENCES pfm.Users(UserId) ON DELETE CASCADE
);
GO

CREATE TABLE pfm.Transactions (
    TransactionId   BIGINT IDENTITY(1,1) PRIMARY KEY,
    UserId          INT NOT NULL,
    CategoryId      INT NOT NULL,
    Amount          DECIMAL(18,2) NOT NULL, -- positive numbers
    TxnDate         DATE NOT NULL,
    Notes           NVARCHAR(500) NULL,
    CreatedAt       DATETIME2(0) NOT NULL CONSTRAINT DF_Transactions_CreatedAt DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT CK_Transactions_Amount CHECK (Amount >= 0),
    CONSTRAINT FK_Transactions_Users FOREIGN KEY (UserId) REFERENCES pfm.Users(UserId) ON DELETE CASCADE,
    CONSTRAINT FK_Transactions_Categories FOREIGN KEY (CategoryId) REFERENCES pfm.Categories(CategoryId) ON DELETE CASCADE
);
GO

-- Indexes
CREATE INDEX IX_Categories_UserId ON pfm.Categories(UserId);
CREATE INDEX IX_Transactions_UserId_TxnDate ON pfm.Transactions(UserId, TxnDate);
CREATE INDEX IX_Transactions_CategoryId ON pfm.Transactions(CategoryId);
GO

-- Views
IF OBJECT_ID('pfm.vwMonthlySummary','V') IS NOT NULL DROP VIEW pfm.vwMonthlySummary;
GO
CREATE VIEW pfm.vwMonthlySummary
AS
SELECT 
    t.UserId,
    YEAR(t.TxnDate) AS [Year],
    MONTH(t.TxnDate) AS [Month],
    SUM(CASE WHEN c.Type = 'I' THEN t.Amount ELSE 0 END) AS TotalIncome,
    SUM(CASE WHEN c.Type = 'E' THEN t.Amount ELSE 0 END) AS TotalExpense,
    SUM(CASE WHEN c.Type = 'I' THEN t.Amount ELSE -t.Amount END) AS NetBalance
FROM pfm.Transactions t
JOIN pfm.Categories c ON c.CategoryId = t.CategoryId
GROUP BY t.UserId, YEAR(t.TxnDate), MONTH(t.TxnDate);
GO

-- Stored Procedures
IF OBJECT_ID('pfm.usp_AddUser','P') IS NOT NULL DROP PROCEDURE pfm.usp_AddUser;
GO
CREATE PROCEDURE pfm.usp_AddUser
    @Username NVARCHAR(100),
    @FullName NVARCHAR(200),
    @Email NVARCHAR(320) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO pfm.Users (Username, FullName, Email) VALUES (@Username, @FullName, @Email);
    SELECT SCOPE_IDENTITY() AS NewUserId;
END
GO

IF OBJECT_ID('pfm.usp_AddCategory','P') IS NOT NULL DROP PROCEDURE pfm.usp_AddCategory;
GO
CREATE PROCEDURE pfm.usp_AddCategory
    @UserId INT,
    @Name NVARCHAR(150),
    @Type CHAR(1) -- 'I' or 'E'
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO pfm.Categories (UserId, Name, Type)
    VALUES (@UserId, @Name, @Type);
    SELECT SCOPE_IDENTITY() AS NewCategoryId;
END
GO

IF OBJECT_ID('pfm.usp_AddTransaction','P') IS NOT NULL DROP PROCEDURE pfm.usp_AddTransaction;
GO
CREATE PROCEDURE pfm.usp_AddTransaction
    @UserId INT,
    @CategoryId INT,
    @Amount DECIMAL(18,2),
    @TxnDate DATE,
    @Notes NVARCHAR(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO pfm.Transactions (UserId, CategoryId, Amount, TxnDate, Notes)
    VALUES (@UserId, @CategoryId, @Amount, @TxnDate, @Notes);
    SELECT SCOPE_IDENTITY() AS NewTransactionId;
END
GO

IF OBJECT_ID('pfm.usp_GetMonthlyReport','P') IS NOT NULL DROP PROCEDURE pfm.usp_GetMonthlyReport;
GO
CREATE PROCEDURE pfm.usp_GetMonthlyReport
    @UserId INT,
    @Year INT,
    @Month INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT 
        c.Type,
        c.Name AS Category,
        SUM(t.Amount) AS Total
    FROM pfm.Transactions t
    JOIN pfm.Categories c ON c.CategoryId = t.CategoryId
    WHERE t.UserId = @UserId
      AND YEAR(t.TxnDate) = @Year
      AND MONTH(t.TxnDate) = @Month
    GROUP BY c.Type, c.Name
    ORDER BY c.Type, Total DESC;
    
    -- Totals
    SELECT *
    FROM pfm.vwMonthlySummary
    WHERE UserId = @UserId AND [Year] = @Year AND [Month] = @Month;
END
GO

-- Sample Data (optional)
IF NOT EXISTS (SELECT 1 FROM pfm.Users)
BEGIN
    INSERT INTO pfm.Users (Username, FullName, Email) VALUES 
    (N'jdoe', N'John Doe', N'john@example.com'),
    (N'maria', N'María Pérez', N'maria@example.com');

    -- Categories for user 1
    INSERT INTO pfm.Categories (UserId, Name, Type) VALUES
    (1, N'Salario', 'I'),
    (1, N'Freelance', 'I'),
    (1, N'Alquiler', 'E'),
    (1, N'Comida', 'E'),
    (1, N'Transporte', 'E');

    -- Transactions for user 1
    INSERT INTO pfm.Transactions (UserId, CategoryId, Amount, TxnDate, Notes) VALUES
    (1, 1, 1500.00, '2025-08-01', N'Sueldo Agosto'),
    (1, 2, 300.00,  '2025-08-10', N'Proyecto web'),
    (1, 3, 450.00,  '2025-08-05', N'Alquiler'),
    (1, 4, 220.75,  '2025-08-07', N'Supermercado'),
    (1, 5, 60.00,   '2025-08-12', N'Metro y bus');
END
GO
