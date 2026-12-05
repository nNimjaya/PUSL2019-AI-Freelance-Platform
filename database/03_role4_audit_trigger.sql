/*
   Role 4 - Proposals & Assignments Module
*/

USE AI_Freelance_DB;
GO

CREATE OR ALTER TRIGGER trg_AuditProjectChanges
ON Projects
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO Project_Audit_Log (
        ProjectID,
        OldStatus,
        NewStatus,
        OldBudget,
        NewBudget,
        ChangedAt
    )
    SELECT
        i.ProjectID,
        d.Status,
        i.Status,
        d.Budget,
        i.Budget,
        GETDATE()
    FROM inserted i
    INNER JOIN deleted d
        ON i.ProjectID = d.ProjectID
    WHERE ISNULL(d.Status, '') <> ISNULL(i.Status, '')
       OR ISNULL(d.Budget, 0)  <> ISNULL(i.Budget, 0);
END;
GO