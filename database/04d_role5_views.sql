-- PUSL2019: Information Management and Retrieval (IMR)
-- Role 5 SQL Part 2: Views (vw_ProjectPaymentSummary & vw_AIServiceRevenueReport)
-- File: database/04d_role5_views.sql
-- Matches numbering style of 04a_fn_CalculatePlatformFee.sql and 04b_role4_views.sql

IF OBJECT_ID('dbo.vw_ProjectPaymentSummary', 'V') IS NOT NULL
    DROP VIEW dbo.vw_ProjectPaymentSummary;
GO

CREATE VIEW dbo.vw_ProjectPaymentSummary
AS
SELECT
    p.ProjectID,
    p.Title AS ProjectTitle,
    c.CompanyName AS ClientName,
    f.FullName AS FreelancerName,
    COALESCE(pa.AgreedAmount, p.Budget) AS AgreedBudget,
    COALESCE(pay_agg.TotalPaid, 0.00) AS TotalPaid,
    dbo.fn_GetProjectOutstandingBalance(p.ProjectID) AS OutstandingBalance,
    CASE
        WHEN COALESCE(pay_agg.TotalPaid, 0.00) <= 0.00 THEN 'Unpaid'
        WHEN dbo.fn_GetProjectOutstandingBalance(p.ProjectID) = 0.00 THEN 'Paid in Full'
        ELSE 'Partially Paid'
    END AS PaymentStatus
FROM dbo.Projects p
INNER JOIN dbo.Clients c
    ON p.ClientID = c.ClientID
LEFT JOIN dbo.Project_Assignments pa
    ON p.ProjectID = pa.ProjectID
LEFT JOIN dbo.Freelancers f
    ON pa.FreelancerID = f.FreelancerID
OUTER APPLY (
    SELECT SUM(pay.AmountPaid) AS TotalPaid
    FROM dbo.Payments pay
    WHERE pay.AssignmentID = pa.AssignmentID
) AS pay_agg;
GO

IF OBJECT_ID('dbo.vw_AIServiceRevenueReport', 'V') IS NOT NULL
    DROP VIEW dbo.vw_AIServiceRevenueReport;
GO

CREATE VIEW dbo.vw_AIServiceRevenueReport
AS
SELECT
    sk.SkillID,
    sk.SkillName,
    sk.DomainCategory,
    COUNT(DISTINCT srv.ServiceID) AS ActiveServiceCount,
    COUNT(DISTINCT pa.AssignmentID) AS CompletedAssignments,
    COALESCE(SUM(pay.AmountPaid), 0.00) AS TotalBilledAmount,
    COALESCE(SUM(dbo.fn_CalculatePlatformFee(pay.AmountPaid, DEFAULT)), 0.00) AS TotalPlatformFee
FROM dbo.AI_Skills sk
LEFT JOIN dbo.AI_Services srv
    ON sk.SkillID = srv.SkillID
LEFT JOIN dbo.Project_Required_Skills prs
    ON sk.SkillID = prs.SkillID
LEFT JOIN dbo.Project_Assignments pa
    ON prs.ProjectID = pa.ProjectID
LEFT JOIN dbo.Payments pay
    ON pa.AssignmentID = pay.AssignmentID
GROUP BY
    sk.SkillID,
    sk.SkillName,
    sk.DomainCategory;
GO

-- Verification queries for screenshots
SELECT * FROM dbo.vw_ProjectPaymentSummary ORDER BY ProjectID;
GO

SELECT * FROM dbo.vw_AIServiceRevenueReport ORDER BY TotalBilledAmount DESC, SkillName;
GO
