-- PUSL2019: Information Management and Retrieval (IMR)
-- Role 5 SQL Part 1: User-Defined Functions (UDFs)
-- File: database/04c_role5_udfs.sql
-- Note: Check exact column names in 01_schema_ddl.sql before running in SSMS.

IF OBJECT_ID('dbo.fn_GetFreelancerAvgRating', 'FN') IS NOT NULL
    DROP FUNCTION dbo.fn_GetFreelancerAvgRating;
GO

CREATE FUNCTION dbo.fn_GetFreelancerAvgRating
(
    @FreelancerID INT
)
RETURNS DECIMAL(4, 2)
AS
BEGIN
    DECLARE @AvgRating DECIMAL(4, 2);

    -- Join Reviews -> Project_Assignments to find ratings belonging to this freelancer
    SELECT @AvgRating = CAST(AVG(CAST(r.RatingScore AS DECIMAL(6, 2))) AS DECIMAL(4, 2))
    FROM dbo.Reviews r
    INNER JOIN dbo.Project_Assignments pa
        ON r.AssignmentID = pa.AssignmentID
    WHERE pa.FreelancerID = @FreelancerID
      AND r.RatingScore IS NOT NULL;

    -- Return 0.00 if a freelancer has not received any reviews yet
    RETURN ISNULL(@AvgRating, CAST(0.00 AS DECIMAL(4, 2)));
END;
GO

IF OBJECT_ID('dbo.fn_GetProjectOutstandingBalance', 'FN') IS NOT NULL
    DROP FUNCTION dbo.fn_GetProjectOutstandingBalance;
GO

CREATE FUNCTION dbo.fn_GetProjectOutstandingBalance
(
    @ProjectID INT
)
RETURNS DECIMAL(10, 2)
AS
BEGIN
    DECLARE @AgreedTotal DECIMAL(10, 2) = 0.00;
    DECLARE @PaidTotal DECIMAL(10, 2) = 0.00;
    DECLARE @Balance DECIMAL(10, 2) = 0.00;

    -- Sum agreed amounts across assignments for this project (fallback to Project Budget if none)
    SELECT @AgreedTotal = COALESCE(SUM(pa.AgreedAmount), 0.00)
    FROM dbo.Project_Assignments pa
    WHERE pa.ProjectID = @ProjectID;

    IF @AgreedTotal = 0.00
    BEGIN
        SELECT @AgreedTotal = COALESCE(p.Budget, 0.00)
        FROM dbo.Projects p
        WHERE p.ProjectID = @ProjectID;
    END

    -- Sum completed/recorded payments linked to assignments of this project
    SELECT @PaidTotal = COALESCE(SUM(pay.AmountPaid), 0.00)
    FROM dbo.Payments pay
    INNER JOIN dbo.Project_Assignments pa
        ON pay.AssignmentID = pa.AssignmentID
    WHERE pa.ProjectID = @ProjectID;

    SET @Balance = @AgreedTotal - @PaidTotal;

    -- Never return a negative outstanding balance
    IF @Balance < 0.00
        SET @Balance = 0.00;

    RETURN CAST(@Balance AS DECIMAL(10, 2));
END;
GO

-- Test queries for Role 5 Section 3 screenshots
SELECT
    FreelancerID,
    FullName,
    dbo.fn_GetFreelancerAvgRating(FreelancerID) AS AvgRating
FROM dbo.Freelancers;
GO

SELECT
    ProjectID,
    Title,
    Budget,
    dbo.fn_GetProjectOutstandingBalance(ProjectID) AS OutstandingBalance
FROM dbo.Projects;
GO
