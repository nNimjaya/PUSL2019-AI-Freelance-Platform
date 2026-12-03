USE AI_Freelance_DB;
GO

CREATE TRIGGER trg_UpdateProjectStatusOnAssignment
ON Project_Assignments
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE p
    SET p.Status = 'In Progress'
    FROM Projects p
    INNER JOIN inserted i ON p.ProjectID = i.ProjectID;

    UPDATE pr
    SET pr.ProposalStatus = CASE 
        WHEN pr.ProposalID = i.ProposalID THEN 'Accepted'
        ELSE 'Rejected'
    END
    FROM Proposals pr
    INNER JOIN inserted i ON pr.ProjectID = i.ProjectID
    WHERE pr.ProposalStatus = 'Pending';
END;
GO

CREATE TRIGGER trg_ValidateAndSyncPayment
ON Payments
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1
        FROM Project_Assignments pa
        INNER JOIN (
            SELECT AssignmentID, SUM(AmountPaid) AS TotalPaid
            FROM Payments
            WHERE AssignmentID IN (SELECT DISTINCT AssignmentID FROM inserted)
            GROUP BY AssignmentID
        ) pay ON pa.AssignmentID = pay.AssignmentID
        WHERE pay.TotalPaid > pa.AgreedAmount
    )
    BEGIN
        RAISERROR ('Total payments cannot exceed the agreed project amount.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END

    UPDATE pa
    SET pa.PaymentStatus = CASE 
        WHEN pay.TotalPaid >= pa.AgreedAmount THEN 'Paid'
        ELSE 'Partial'
    END
    FROM Project_Assignments pa
    INNER JOIN (
        SELECT AssignmentID, SUM(AmountPaid) AS TotalPaid
        FROM Payments
        WHERE AssignmentID IN (SELECT DISTINCT AssignmentID FROM inserted)
        GROUP BY AssignmentID
    ) pay ON pa.AssignmentID = pay.AssignmentID;
END;
GO