# Agilent APAC Sales Case Study

**Author:** Ashish Choudhary

**Repo:** https://github.com/ashishchoudhary1618-png/agilent-apac-sales-case-study

A sales analytics case study for Agilent Technologies in Asia Pacific. It covers growth opportunities, sales coverage, advanced analytics and daily automated alerts for sales reps.

**Live dashboards (Tableau Public):** https://public.tableau.com/app/profile/ashish.choudhary6098/vizzes

---

## What's inside

| Folder | Contents |
|---|---|
| `1_data_generation/` | `Agilent_APAC_All_Data.ipynb` builds the APAC sales dataset (9 tables) and loads it into PostgreSQL |
| `1_data_generation/data/` | The 9 generated tables as CSV files, to explore the data without running anything |
| `2_sql/` | `01_add_lead_lost_reason.sql` adds a reason to disqualified leads; `master_view.sql` creates `v_sales_master`, one row per lead (lead → deal → order) |
| `3_tableau/` | Screenshots of the dashboards |
| `4_automation/` | `daily_alerts.ipynb` refreshes the view, runs data checks and emails each rep a daily summary and action list |
| `5_presentation/` | Case study presentation (PDF) |

## Tools

Python (pandas, SQLAlchemy) · PostgreSQL · Tableau · Jupyter · cron · Gmail SMTP

## Data model

- **Tables:** territories, market_by_postcode, sales_reps, products, product_specialists, customers, leads, opportunities, sales
- **`v_sales_master`:** one row per lead, joined to its deal and orders, with customer, territory, rep and market potential. White-space postcodes (labs with no customer) are added as extra rows.
- **Fiscal year:** November to October

## How to rebuild

1. Create a PostgreSQL database called `apac`.
2. Open `1_data_generation/Agilent_APAC_All_Data.ipynb`, set your database user and password in `DB_URL`, and run all cells.
   It builds the tables, runs `2_sql/01_add_lead_lost_reason.sql`, then `2_sql/master_view.sql`.
3. Connect Tableau to `v_sales_master`.

Expected result: 6,145 leads, 2,672 opportunities, 6,592 sales lines, $91.4M revenue, and `v_sales_master` with 6,166 rows.

## Daily alerts

`4_automation/daily_alerts.ipynb` runs every morning at 8:30 with cron:

```bash
30 8 * * * cd "<project folder>/4_automation" && python -m jupyter nbconvert --to notebook --execute daily_alerts.ipynb --output last_run.ipynb >> cron_log.txt 2>&1
```

It refreshes the view, checks data quality, and emails each rep their numbers and top 10 actions (open opportunities, recent lost and partial deals). With `TEST_MODE = True` all emails go to one test address.

To send email, create a Gmail app password and save it in `gmail_password.txt` next to the notebook. This file is excluded from the repo.
