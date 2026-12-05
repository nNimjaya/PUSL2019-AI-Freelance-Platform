USE AI_Freelance_DB;
GO

CREATE OR ALTER VIEW vw_FreelancerProjectSummary
AS
SELECT
    f.FreelancerID,
    f.FullName AS FreelancerName,
    f.AvailabilityStatus,
    f.IsVerified,
    COUNT(DISTINCT pa.AssignmentID) AS TotalAssignments,
    SUM(CASE WHEN p.Status = 'In Progress' THEN 1 ELSE 0 END) AS ActiveProjects,
    SUM(CASE WHEN p.Status = 'Completed'   THEN 1 ELSE 0 END) AS CompletedProjects,
    COALESCE(SUM(CASE WHEN p.Status = 'Completed' THEN pa.AgreedAmount ELSE 0 END), 0.00) AS CompletedProjectValue,
    COALESCE(pay_agg.TotalPaidReceived, 0.00) AS TotalPaidReceived,
    CAST(AVG(CAST(r.Rating AS DECIMAL(4,2))) AS DECIMAL(4,2)) AS AverageRating,
    COUNT(DISTINCT r.ReviewID) AS ReviewCount
FROM Freelancers f
LEFT JOIN Project_Assignments pa
    ON f.FreelancerID = pa.FreelancerID
LEFT JOIN Projects p
    ON pa.ProjectID = p.ProjectID
LEFT JOIN Reviews r
    ON f.FreelancerID = r.FreelancerID
LEFT JOIN (
    SELECT
        pa2.FreelancerID,
        SUM(pm.AmountPaid - pm.PlatformFee) AS TotalPaidReceived
    FROM Payments pm
    INNER JOIN Project_Assignments pa2 ON pm.AssignmentID = pa2.AssignmentID
    GROUP BY pa2.FreelancerID
) pay_agg
    ON f.FreelancerID = pay_agg.FreelancerID
GROUP BY
    f.FreelancerID,
    f.FullName,
    f.AvailabilityStatus,
    f.IsVerified,
    pay_agg.TotalPaidReceived;
GO

CREATE OR ALTER VIEW vw_ClientProjectSummary
AS
SELECT
    c.ClientID,
    c.FullName AS ClientName,
    COALESCE(c.CompanyName, 'Independent Client') AS CompanyName,
    c.Country,
    COUNT(DISTINCT p.ProjectID) AS TotalProjectsPosted,
    SUM(CASE WHEN p.Status = 'Open'        THEN 1 ELSE 0 END) AS OpenProjects,
    SUM(CASE WHEN p.Status = 'In Progress' THEN 1 ELSE 0 END) AS InProgressProjects,
    SUM(CASE WHEN p.Status = 'Completed'   THEN 1 ELSE 0 END) AS CompletedProjects,
    COUNT(DISTINCT pr.ProposalID) AS TotalProposalsReceived,
    COALESCE(SUM(p.Budget), 0.00) AS TotalBudgetPosted,
    COALESCE(pay_agg.TotalSpent, 0.00) AS TotalAmountPaid
FROM Clients c
LEFT JOIN Projects p
    ON c.ClientID = p.ClientID
LEFT JOIN Proposals pr
    ON p.ProjectID = pr.ProjectID
LEFT JOIN (
    SELECT
        p2.ClientID,
        SUM(pm.AmountPaid) AS TotalSpent
    FROM Payments pm
    INNER JOIN Project_Assignments pa ON pm.AssignmentID = pa.AssignmentID
    INNER JOIN Projects p2 ON pa.ProjectID = p2.ProjectID
    GROUP BY p2.ClientID
) pay_agg
    ON c.ClientID = pay_agg.ClientID
GROUP BY
    c.ClientID,
    c.FullName,
    c.CompanyName,
    c.Country,
    pay_agg.TotalSpent;
GO