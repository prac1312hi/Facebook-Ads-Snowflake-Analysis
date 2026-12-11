-- =====================================================================
-- Facebook Ads Performance Analysis (Snowflake)
-- Author: Prachi Jain
-- Dataset: Kaggle "Sales Conversion Optimization" (KAG_conversion_data.csv)
-- Goal: find where ad budget converts efficiently and where it is wasted
-- =====================================================================


-- ---------------------------------------------------------------------
-- 0. Setup: compute warehouse, database, schema
-- ---------------------------------------------------------------------
CREATE WAREHOUSE IF NOT EXISTS learn_wh
  WAREHOUSE_SIZE = 'XSMALL' AUTO_SUSPEND = 60 AUTO_RESUME = TRUE;  -- smallest size, sleeps after 60s idle
USE WAREHOUSE learn_wh;

CREATE DATABASE IF NOT EXISTS media_db;
CREATE SCHEMA IF NOT EXISTS media_db.campaigns;
USE SCHEMA media_db.campaigns;


-- ---------------------------------------------------------------------
-- 1. Table for the raw ad data (one row per ad)
--    Loaded through Snowsight: Catalog > Explorer > FB_ADS > Load Data,
--    header = "First line contains header".
--    Note: the original CSV used CR-only (old Mac) line endings, which made
--    Snowflake read the whole file as one header line. Converted to LF first.
-- ---------------------------------------------------------------------
CREATE OR REPLACE TABLE media_db.campaigns.fb_ads (
  ad_id               INT,
  xyz_campaign_id     INT,
  fb_campaign_id      INT,
  age                 VARCHAR,
  gender              VARCHAR,
  interest            INT,
  impressions         INT,
  clicks              INT,
  spent               NUMBER(10,2),
  total_conversion    INT,
  approved_conversion INT
);

-- Load check: expect 1143 rows
SELECT COUNT(*) FROM fb_ads;


-- ---------------------------------------------------------------------
-- 2. Overall KPIs
--    NULLIF avoids divide-by-zero: 207 ads had 0 clicks and 0 spend.
--    Ratios are computed from totals (SUM / SUM), never by averaging per-ad ratios.
-- ---------------------------------------------------------------------
SELECT SUM(impressions)                                          AS impressions,
       SUM(clicks)                                               AS clicks,
       SUM(spent)                                                AS spend,
       SUM(approved_conversion)                                  AS approved_conv,
       ROUND(SUM(clicks) / NULLIF(SUM(impressions),0) * 100, 4)  AS ctr_pct,
       ROUND(SUM(spent)  / NULLIF(SUM(clicks),0), 2)             AS cpc,
       ROUND(SUM(spent)  / NULLIF(SUM(impressions),0) * 1000, 3) AS cpm,
       ROUND(SUM(spent)  / NULLIF(SUM(approved_conversion),0), 2) AS cpa
FROM fb_ads;


-- ---------------------------------------------------------------------
-- 3. By campaign: where does the budget go, and is it efficient?
--    RATIO_TO_REPORT gives each campaign's share of total spend.
-- ---------------------------------------------------------------------
SELECT xyz_campaign_id                                           AS campaign,
       COUNT(*)                                                  AS ads,
       SUM(spent)                                                AS spend,
       ROUND(RATIO_TO_REPORT(SUM(spent)) OVER () * 100, 1)       AS spend_share_pct,
       SUM(approved_conversion)                                  AS approved_conv,
       ROUND(SUM(clicks) / NULLIF(SUM(impressions),0) * 100, 4)  AS ctr_pct,
       ROUND(SUM(spent)  / NULLIF(SUM(clicks),0), 2)             AS cpc,
       ROUND(SUM(spent)  / NULLIF(SUM(approved_conversion),0), 2) AS cpa
FROM fb_ads
GROUP BY 1
ORDER BY cpa;


-- ---------------------------------------------------------------------
-- 4. By age: which audience converts most cheaply?
-- ---------------------------------------------------------------------
SELECT age,
       SUM(spent)                                                AS spend,
       SUM(approved_conversion)                                  AS approved_conv,
       ROUND(SUM(clicks) / NULLIF(SUM(impressions),0) * 100, 4)  AS ctr_pct,
       ROUND(SUM(spent)  / NULLIF(SUM(approved_conversion),0), 2) AS cpa
FROM fb_ads
GROUP BY 1
ORDER BY 1;


-- ---------------------------------------------------------------------
-- 5. Age x gender inside the largest campaign (1178)
-- ---------------------------------------------------------------------
SELECT age, gender,
       SUM(spent)                                                AS spend,
       SUM(approved_conversion)                                  AS approved_conv,
       ROUND(SUM(spent) / NULLIF(SUM(approved_conversion),0), 2) AS cpa
FROM fb_ads
WHERE xyz_campaign_id = 1178
GROUP BY 1, 2
ORDER BY cpa DESC;


-- ---------------------------------------------------------------------
-- 6. Interests: 10 cheapest audiences with meaningful spend
--    HAVING spend >= 500 stops a tiny interest with one lucky conversion
--    from topping the list. Use ORDER BY cpa DESC for the 10 costliest.
-- ---------------------------------------------------------------------
SELECT interest,
       SUM(spent)                                                AS spend,
       SUM(approved_conversion)                                  AS approved_conv,
       ROUND(SUM(spent) / NULLIF(SUM(approved_conversion),0), 2) AS cpa
FROM fb_ads
GROUP BY 1
HAVING SUM(spent) >= 500 AND SUM(approved_conversion) > 0
ORDER BY cpa
LIMIT 10;


-- ---------------------------------------------------------------------
-- 7. Most efficient ad in each campaign (Snowflake QUALIFY)
-- ---------------------------------------------------------------------
SELECT xyz_campaign_id AS campaign, ad_id, age, gender, interest,
       spent, approved_conversion,
       ROUND(spent / NULLIF(approved_conversion,0), 2) AS cpa
FROM fb_ads
WHERE approved_conversion > 0 AND spent > 0
QUALIFY ROW_NUMBER() OVER (PARTITION BY xyz_campaign_id
                           ORDER BY spent / approved_conversion) = 1;


-- ---------------------------------------------------------------------
-- 8. Reporting view used by the Power BI dashboard
--    Per-ad ratios are kept for row-level inspection only; the dashboard
--    recalculates CPA, CTR and CPC as DAX measures from totals.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_ad_metrics AS
SELECT *,
       ROUND(clicks / NULLIF(impressions,0) * 100, 4)   AS ctr_pct,
       ROUND(spent  / NULLIF(clicks,0), 2)              AS cpc,
       ROUND(spent  / NULLIF(impressions,0) * 1000, 3)  AS cpm,
       ROUND(spent  / NULLIF(approved_conversion,0), 2) AS cpa
FROM fb_ads;
