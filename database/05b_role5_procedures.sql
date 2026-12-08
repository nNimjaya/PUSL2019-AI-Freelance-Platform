-- PUSL2019: Information Management and Retrieval (IMR)
-- Role 5 SQL Part 3: Stored Procedures (sp_GenerateRevenueReport & sp_AssignFreelancerToProject)
-- File: database/05b_role5_procedures.sql
-- Matches numbering style of 05a_projects_procedures.sql

IF OBJECT_ID('dbo.sp_GenerateRevenueReport', 'P') IS NOT NULL
    DROP PROCEDURE dbo.sp_GenerateRevenueReport;
GO

CREATE PROCEDURE dbo.sp_GenerateRevenueReport
    @StartDate DATE = NULL,
    @EndDate DATE = NULL
AS
BEGIN
    SET NOCOUNT ON;

    -- Default to a wide window if dates are left blank in the UI or test run
    SET @StartDate = ISNULL(@StartDate, '2020-01-01');
    SET @EndDate   = ISNULL(@EndDate, '2099-12-31');

    BEGIN TRY
        IF @StartDate > @EndDate
        BEGIN
            RAISERROR('Start date cannot be later than end date.', 16, 1);
            RETURN;
        END

        SELECT
            CAST(pay.PaidAt AS DATE) AS PaymentDate,
            p.Title AS ProjectTitle,
            f.FullName AS FreelancerName,
            pay.AmountPaid,
            dbo.fn_CalculatePlatformFee(pay.AmountPaid, DEFAULT) AS PlatformFee,
            CAST(pay.AmountPaid - dbo.fn_CalculatePlatformFee(pay.AmountPaid, DEFAULT) AS DECIMAL(10, 2)) AS FreelancerPayout
        FROM dbo.Payments pay
        INNER JOIN dbo.Project_Assignments pa
            ON pay.AssignmentID = pa.AssignmentID
        INNER JOIN dbo.Projects p
            ON pa.ProjectID = p.ProjectID
        INNER JOIN dbo.Freelancers f
            ON pa.FreelancerID = f.FreelancerID
        WHERE CAST(pay.PaidAt AS DATE) BETWEEN @StartDate AND @EndDate
        ORDER BY PaymentDate DESC, pay.PaymentID DESC;
    END TRY
    BEGIN CATCH
        THROW;
    END CATCH
END;
GO

IF OBJECT_ID('dbo.sp_AssignFreelancerToProject', 'P') IS NOT NULL
    DROP PROCEDURE dbo.sp_AssignFreelancerToProject;
GO

CREATE PROCEDURE dbo.sp_AssignFreelancerToProject
    @ProjectID INT,
    @FreelancerID INT,
    @ProposalID INT = NULL,
    @AgreedAmount DECIMAL(10, 2)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF NOT EXISTS (SELECT 1 FROM dbo.Projects WHERE ProjectID = @ProjectID)
        BEGIN
            RAISERROR('Selected project does not exist.', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END

        IF NOT EXISTS (SELECT 1 FROM dbo.Freelancers WHERE FreelancerID = @FreelancerID)
        BEGIN
            RAISERROR('Selected freelancer does not exist.', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END

        IF @AgreedAmount IS NULL OR @AgreedAmount <= 0
        BEGIN
            RAISERROR('Agreed amount must be greater than zero.', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END

        INSERT INTO dbo.Project_Assignments (ProjectID, FreelancerID, ProposalID, AgreedAmount, Status)
        VALUES (@ProjectID, @FreelancerID, @ProposalID, @AgreedAmount, 'Active');

        -- Keep project status in sync
        UPDATE dbo.Projects
        SET Status = 'In Progress'
        WHERE ProjectID = @ProjectID;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

-- Sample execution for Section 3 screenshots
EXEC dbo.sp_GenerateRevenueReport @StartDate = '2025-01-01', @EndDate = '2026-12-31';
GO
