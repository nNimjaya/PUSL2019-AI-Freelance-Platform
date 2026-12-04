/* =====================================================================
   ROLE 2 - UDF 1 : dbo.fn_CalculatePlatformFee
   Tiered platform commission for a payment amount / service price.
       amount <= 1,000          -> 10 %
       1,000 < amount <= 5,000  ->  8 %
       amount  > 5,000          ->  5 %
   Run AFTER 01_schema_ddl.sql. Merge into 04_udfs_views.sql when the
   team assembles the final file.
   Used by: app/routers/freelancers.py (service fee/payout) and can be
   used when inserting into Payments.PlatformFee.
   ===================================================================== */
USE AI_Freelance_DB;
GO

IF OBJECT_ID('dbo.fn_CalculatePlatformFee', 'FN') IS NOT NULL
    DROP FUNCTION dbo.fn_CalculatePlatformFee;
GO

CREATE FUNCTION dbo.fn_CalculatePlatformFee (@Amount DECIMAL(12,2))
RETURNS DECIMAL(10,2)          -- same type as Payments.PlatformFee
AS
BEGIN
    DECLARE @Rate DECIMAL(5,4);

    -- missing or non-positive amounts earn no fee
    IF @Amount IS NULL OR @Amount <= 0
        RETURN 0.00;

    IF @Amount <= 1000
        SET @Rate = 0.10;
    ELSE IF @Amount <= 5000
        SET @Rate = 0.08;
    ELSE
        SET @Rate = 0.05;

    RETURN ROUND(@Amount * @Rate, 2);
END;
GO

/* ---------------------------- TEST SCRIPT ----------------------------
   Screenshot these result grids for Report Section 3.                  */

-- 1) Each pricing tier + invalid input
SELECT dbo.fn_CalculatePlatformFee(800.00)   AS Fee_Tier1_10pct,   -- expect 80.00
       dbo.fn_CalculatePlatformFee(3000.00)  AS Fee_Tier2_8pct,    -- expect 240.00
       dbo.fn_CalculatePlatformFee(9000.00)  AS Fee_Tier3_5pct,    -- expect 450.00
       dbo.fn_CalculatePlatformFee(0.00)     AS Fee_Invalid,       -- expect 0.00
       dbo.fn_CalculatePlatformFee(NULL)     AS Fee_Null;          -- expect 0.00
GO

-- 2) On real data: fee and freelancer payout for every AI service
SELECT s.ServiceID, s.ServiceTitle, s.BasePrice,
       dbo.fn_CalculatePlatformFee(s.BasePrice)                 AS PlatformFee,
       s.BasePrice - dbo.fn_CalculatePlatformFee(s.BasePrice)   AS FreelancerPayout
FROM   AI_Services s;
GO
