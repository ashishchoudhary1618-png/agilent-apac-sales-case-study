-- 01_add_lead_lost_reason.sql
-- Adds a reason to every disqualified lead.
-- Run this after the data notebook has loaded the tables, and before master_view.sql.
-- Safe to run more than once: it gives the same result every time.

-- 1. Add the column (skipped if it already exists)
ALTER TABLE leads ADD COLUMN IF NOT EXISTS disqualified_reason TEXT;

-- 2. Fill it: only disqualified leads get a reason, spread by lead number
UPDATE leads
SET disqualified_reason =
    CASE
        WHEN lead_status <> 'Disqualified' THEN NULL
        WHEN CAST(SUBSTRING(lead_id, 2) AS INT) % 100 < 30 THEN 'No budget'
        WHEN CAST(SUBSTRING(lead_id, 2) AS INT) % 100 < 55 THEN 'Already using competitor'
        WHEN CAST(SUBSTRING(lead_id, 2) AS INT) % 100 < 80 THEN 'No response'
        WHEN CAST(SUBSTRING(lead_id, 2) AS INT) % 100 < 92 THEN 'Not a fit for our products'
        ELSE 'Duplicate / invalid lead'
    END;

-- 3. Check: leads per reason
SELECT disqualified_reason, COUNT(*) AS leads
FROM leads
GROUP BY disqualified_reason
ORDER BY leads DESC;
