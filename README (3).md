# Facebook Ads Performance Analysis | Snowflake, SQL, Power BI

**Business question:** across 1,143 Facebook ads, where is the budget turning into approved conversions efficiently, and where is it being wasted?

**Answer in one line:** campaign 1178 takes about 95% of spend but costs about 10x more per approved conversion than campaign 916, and costs climb steeply with audience age. Women aged 45–49 in that campaign are the costliest segment.

![Dashboard](dashboard.png)

---

## Tools

| Step | Tool |
|---|---|
| Storage, modelling and analysis | Snowflake (warehouse, database, schema, table, view) |
| Queries | SQL: aggregations, window functions (`RATIO_TO_REPORT`, `ROW_NUMBER`), `QUALIFY`, `HAVING` |
| Dashboard | Power BI, connected directly to Snowflake, with DAX measures |

## Dataset

- Source: Kaggle, *Sales Conversion Optimization* (`KAG_conversion_data.csv`). Add the link to the Kaggle page here.
- 1,143 rows, one per ad, across 3 campaigns; audience by age (30–49), gender and 40 interest codes.
- Columns: impressions, clicks, spend, total conversions (enquiries) and approved conversions (purchases).
- The currency of spend is not stated in the source, so figures are shown as spend units.

## Process

1. **Set up Snowflake:** an X-Small warehouse with 60-second auto-suspend to control credit use, plus a database, schema and typed table.
2. **Loaded the CSV.** The first load failed with *"duplicated column names '916'"*. The cause was the file's old Mac line endings (CR only), which made Snowflake read the whole file as a single header line. I converted the line endings to LF and reloaded all 1,143 rows.
3. **Profiled the data:** no missing values or duplicate ads; clicks never exceed impressions; approved conversions never exceed total conversions.
4. **Analysed in SQL** ([analysis.sql](analysis.sql)): KPIs overall, then by campaign, age, gender × age and interest, plus the most efficient ad per campaign.
5. **Built a reporting view** (`v_ad_metrics`) and connected Power BI to it.
6. **Built the dashboard** with DAX measures (`Overall CPA = DIVIDE([Total Spend], [Approved Conversions])`), so that ratios are calculated from totals for every filter.

## Metric decisions

- **CPA = spend ÷ approved conversions** is the main efficiency metric. The data has no revenue, so ROAS can't be calculated.
- **Ratios from totals, not averages of per-ad ratios.** Averaging per-ad CPA would weight a 1.43-spend ad the same as a 165-spend ad. For two such ads, the average is 42.1 against a true CPA of 55.7.
- **No conversion rate per click.** 218 ads have more conversions than clicks, because Facebook also counts view-through conversions. Conversions ÷ clicks would exceed 100%.
- **Zero-spend ads kept but handled safely.** 207 ads had no clicks or spend. `NULLIF` in SQL and `DIVIDE` in DAX return blank instead of failing or showing a misleading 0.
- **Minimum spend of 500 for interest rankings**, so that a small interest with one lucky conversion doesn't top the list.

## Key findings

| # | Finding | Evidence |
|---|---|---|
| 1 | Budget is concentrated in the least efficient campaign | Campaign 1178: ~95% of spend, CPA ~64. Campaign 936: CPA ~16. Campaign 916: CPA ~6. |
| 2 | Cost per approved conversion rises with age | CPA ~31 (30–34) → ~54 (35–39) → ~68 (40–44) → ~100 (45–49) |
| 3 | Women click more but cost more per conversion | CTR 0.021% (F) vs 0.014% (M); CPA ~70 (F) vs ~41 (M) |
| 4 | The costliest segment is the biggest spender in campaign 1178 | Women 45–49: ~11,985 spent at CPA ~138, compared with ~31 for men 30–34 |
| 5 | Interest targeting varies about 4x in efficiency | Best interests (2, 65, 101, 21): CPA ~27–31. Worst (27, 109, 105): CPA ~96–108; interest 27 alone spent ~5,176. |

**Overall:** ~58,705 spent, 1,079 approved conversions, CPA ~54.4, CTR 0.018%.

## Recommendations (to test, not guaranteed)

1. Move part of campaign 1178's budget from women aged 45–49 towards 30–34 audiences, and track CPA week over week.
2. Reduce spend on the costliest interests (27, 105, 109) and scale up the efficient ones (2, 65, 101, 21).
3. Test a larger budget for campaign 916. It is the most efficient, but its spend was small (~150), so its CPA may rise at scale.

## Limitations

- No revenue data, so no ROAS or profit view.
- No dates, so no trends or seasonality.
- Interest codes are anonymised, so findings name codes, not topics.
- Conversions include view-throughs, which credit ads that people saw but didn't click.

## Files

| File | Contents |
|---|---|
| `analysis.sql` | Snowflake setup, table, all analysis queries and the reporting view |
| `dashboard.png` | Screenshot of the Power BI dashboard |
| `Facebook_Ads_Dashboard.pbix` | Power BI file (optional) |
