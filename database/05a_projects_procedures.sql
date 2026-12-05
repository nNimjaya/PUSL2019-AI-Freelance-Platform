/*
   ROLE 3 - Stored Procedures (Part 1)

   Hey guys remember to run AFTER 01_schema_ddl.sql and 02a_core_sample_data.sql.
   Merge into 05_stored_procedures.sql when the team assembles the final file.
   Used by: app/routers/projects.py */
USE AI_Freelance_DB;
GO

IF OBJECT_ID('dbo.sp_RegisterProject', 'P') IS NOT NULL
    DROP PROCEDURE dbo.sp_RegisterProject;
GO

CREATE PROCEDURE dbo.sp_RegisterProject
    @ClientID     INT,
    @Title        VARCHAR(150),
    @Description  VARCHAR(1000),
    @Budget       DECIMAL(12,2),
    @Deadline     DATE,
    @SkillList    VARCHAR(MAX) = NULL,
    @NewProjectID INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- Input validation before opening a transaction
    IF NOT EXISTS (SELECT 1 FROM Clients WHERE ClientID = @ClientID)
    BEGIN
        RAISERROR('ClientID %d does not exist.', 16, 1, @ClientID);
        RETURN;
    END

    IF @Title IS NULL OR LTRIM(RTRIM(@Title)) = ''
    BEGIN
        RAISERROR('Project title is required.', 16, 1);
        RETURN;
    END

    IF @Budget IS NULL OR @Budget <= 0
    BEGIN
        RAISERROR('Budget must be greater than 0.', 16, 1);
        RETURN;
    END

    IF @Deadline IS NULL OR @Deadline < CAST(GETDATE() AS DATE)
    BEGIN
        RAISERROR('Deadline must be today or a future date.', 16, 1);
        RETURN;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        -- 1) Insert the main project record
        INSERT INTO Projects (ClientID, Title, Description, Budget, Deadline, Status)
        VALUES (@ClientID, LTRIM(RTRIM(@Title)), LTRIM(RTRIM(@Description)), @Budget, @Deadline, 'Open');

        SET @NewProjectID = SCOPE_IDENTITY();

        -- 2) Parse @SkillList and insert required skills (if provided)
        IF @SkillList IS NOT NULL AND LTRIM(RTRIM(@SkillList)) <> ''
        BEGIN
            INSERT INTO Project_Required_Skills (ProjectID, SkillID, MinProficiency)
            SELECT DISTINCT
                @NewProjectID,
                TRY_CAST(
                    CASE
                        WHEN p.ColonPos > 0 THEN LEFT(t.Token, p.ColonPos - 1)
                        ELSE t.Token
                    END AS INT
                ) AS SkillID,
                CASE
                    WHEN p.ColonPos > 0 THEN LTRIM(RTRIM(SUBSTRING(t.Token, p.ColonPos + 1, 50)))
                    ELSE 'Intermediate'
                END AS MinProficiency
            FROM STRING_SPLIT(@SkillList, ',') s
            CROSS APPLY (SELECT LTRIM(RTRIM(s.value)) AS Token) t
            CROSS APPLY (SELECT CHARINDEX(':', t.Token) AS ColonPos) p
            WHERE t.Token <> '';
        END

        COMMIT TRANSACTION;

        -- Return the created ProjectID so FastAPI can read it directly
        SELECT @NewProjectID AS NewProjectID;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

/* ---------------------------------------------------------------------
   SP 2: dbo.sp_MatchFreelancersBySkill
   Finds active freelancers whose skills meet or exceed the project's
   required MinProficiency (Beginner < Intermediate < Expert), ordered by
   matched skill count, verification status, average rating, and rate.
   --------------------------------------------------------------------- */
IF OBJECT_ID('dbo.sp_MatchFreelancersBySkill', 'P') IS NOT NULL
    DROP PROCEDURE dbo.sp_MatchFreelancersBySkill;
GO

CREATE PROCEDURE dbo.sp_MatchFreelancersBySkill
    @ProjectID     INT,
    @OnlyAvailable BIT = 1,
    @OnlyVerified  BIT = 0
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM Projects WHERE ProjectID = @ProjectID)
    BEGIN
        RAISERROR('ProjectID %d does not exist.', 16, 1, @ProjectID);
        RETURN;
    END

    ;WITH RequiredSkills AS (
        SELECT
            prs.SkillID,
            CASE prs.MinProficiency
                WHEN 'Beginner'     THEN 1
                WHEN 'Intermediate' THEN 2
                WHEN 'Expert'       THEN 3
            END AS MinRank
        FROM Project_Required_Skills prs
        WHERE prs.ProjectID = @ProjectID
    ),
    TotalReq AS (
        SELECT COUNT(*) AS TotalRequiredSkills FROM RequiredSkills
    ),
    FreelancerRatings AS (
        SELECT
            FreelancerID,
            CAST(AVG(CAST(Rating AS DECIMAL(3,2))) AS DECIMAL(3,2)) AS AvgRating,
            COUNT(*) AS ReviewCount
        FROM Reviews
        GROUP BY FreelancerID
    ),
    MatchedSkills AS (
        SELECT
            fs.FreelancerID,
            fs.SkillID,
            k.SkillName,
            fs.ProficiencyLevel
        FROM Freelancer_Skills fs
        INNER JOIN RequiredSkills rs ON fs.SkillID = rs.SkillID
        INNER JOIN AI_Skills k       ON fs.SkillID = k.SkillID
        WHERE (
            CASE fs.ProficiencyLevel
                WHEN 'Beginner'     THEN 1
                WHEN 'Intermediate' THEN 2
                WHEN 'Expert'       THEN 3
            END
        ) >= rs.MinRank
    )
    SELECT
        f.FreelancerID,
        f.FullName,
        f.Email,
        f.HourlyRate,
        f.ExperienceYears,
        f.AvailabilityStatus,
        f.IsVerified,
        COUNT(ms.SkillID) AS MatchedSkillCount,
        tr.TotalRequiredSkills,
        CAST(
            CASE
                WHEN tr.TotalRequiredSkills = 0 THEN 0.00
                ELSE (COUNT(ms.SkillID) * 100.0) / tr.TotalRequiredSkills
            END AS DECIMAL(5,2)
        ) AS MatchPercentage,
        ISNULL(fr.AvgRating, 0.00) AS AvgRating,
        ISNULL(fr.ReviewCount, 0)  AS ReviewCount,
        STRING_AGG(ms.SkillName + ' (' + ms.ProficiencyLevel + ')', ', ') AS MatchedSkills
    FROM Freelancers f
    INNER JOIN MatchedSkills ms     ON f.FreelancerID = ms.FreelancerID
    CROSS JOIN TotalReq tr
    LEFT JOIN FreelancerRatings fr  ON f.FreelancerID = fr.FreelancerID
    WHERE f.AvailabilityStatus <> 'Inactive'
      AND (@OnlyAvailable = 0 OR f.AvailabilityStatus = 'Available')
      AND (@OnlyVerified  = 0 OR f.IsVerified = 1)
    GROUP BY
        f.FreelancerID,
        f.FullName,
        f.Email,
        f.HourlyRate,
        f.ExperienceYears,
        f.AvailabilityStatus,
        f.IsVerified,
        tr.TotalRequiredSkills,
        fr.AvgRating,
        fr.ReviewCount
    ORDER BY
        MatchedSkillCount DESC,
        f.IsVerified DESC,
        AvgRating DESC,
        f.HourlyRate ASC;
END;
GO

/* ---------------------------- TEST SCRIPT ----------------------------
   Keep commented out so full-database rebuilds stay clean.
   To test in SSMS: highlight ONLY the lines inside this block and press F5.

-- 1) Register a test project requiring Predictive Modeling (Expert) & RAG Agents (Intermediate)
DECLARE @CreatedID INT;
EXEC dbo.sp_RegisterProject
    @ClientID     = 1,
    @Title        = 'Customer Churn & RAG Support Copilot',
    @Description  = 'Build a churn predictor paired with a RAG assistant for support teams.',
    @Budget       = 4500.00,
    @Deadline     = '2027-02-15',
    @SkillList    = '1:Expert,9:Intermediate',
    @NewProjectID = @CreatedID OUTPUT;

-- 2) Match available freelancers against the newly created project
EXEC dbo.sp_MatchFreelancersBySkill
    @ProjectID     = @CreatedID,
    @OnlyAvailable = 1,
    @OnlyVerified  = 0;

-- 3) Match including Busy freelancers too
EXEC dbo.sp_MatchFreelancersBySkill
    @ProjectID     = @CreatedID,
    @OnlyAvailable = 0,
    @OnlyVerified  = 0;
   --------------------------------------------------------------------- */