# Trucking Fleet Analytics — Driver Performance

A full analytics pipeline for a (synthetic) trucking company, built end-to-end: raw CSV extracts → a normalized PostgreSQL database → a SQL semantic layer → an interactive Power BI dashboard.

This repo covers the first of 8 planned analytical use cases defined for the project: **driver performance** — on-time delivery rate, fuel efficiency (MPG), and revenue per mile, at both a per-driver and a fleet-trend level.

## Architecture

![Pipeline](diagrams/pipeline.png)

Fourteen source tables (drivers, trucks, trailers, customers, facilities, routes, loads, trips, fuel purchases, maintenance records, delivery events, safety incidents, plus two aggregate tables) are loaded into PostgreSQL, cleaned, and constrained with foreign keys. A thin layer of SQL views sits on top as the semantic layer Power BI connects to — the report never queries raw tables directly.

![Entity-relationship diagram](diagrams/erd.png)

## Tech stack

- **PostgreSQL** — schema design, foreign keys, indexing
- **SQL** — data cleaning, view-based semantic layer
- **DBeaver / psql** — data loading and querying
- **Power BI Desktop** — interactive reporting

## Repo structure

```
sql/
  01_schema_and_load.sql            table definitions, CSV load, foreign keys, indexes
  02_driver_performance_views.sql   driver_scorecard & driver_monthly_trend views
diagrams/
  erd.png                       entity-relationship diagram
  pipeline.png                  data flow, CSV → Postgres → views → Power BI
screenshots/
  driver_performance_dashboard.png
  driver_performance_filtered_by_driver.png
  driver_performance_filtered_by_year.png
Driver_Performance_Visualization.pbix      the Power BI report file
```

## The dashboard

![Driver performance dashboard](screenshots/driver_performance_dashboard.png)

Four KPI cards (Avg On-Time Rate, Avg MPG, Avg Revenue per Mile, Avg Monthly Miles) give a fleet-wide baseline before drilling into any individual driver.

Two views feed the report, each answering a different kind of question:

| View | Grain | Used for |
|---|---|---|
| `driver_scorecard` | one row per driver (all-time) | ranking/comparing drivers — tables, bar charts |
| `driver_monthly_trend` | one row per driver per month | trend lines — is performance improving or slipping over time |

The report is fully interactive — clicking a driver in the table filters the trend charts to just that driver, and a Year slicer isolates a single year on the trend visuals:

![Filtered to the driver with the worst on-time rate](screenshots/driver_performance_filtered_by_driver.png)
![Filtered to a single year](screenshots/driver_performance_filtered_by_year.png)

(Note: the scorecard table and the revenue-vs-miles scatter plot are built on `driver_scorecard`, which has no date field, so they intentionally don't respond to the Year filter — they always reflect all-time totals.)

## Key finding: a domain-knowledge data-quality check

The most useful finding in this project wasn't a chart — it was checking the data against a real-world constraint. US commercial drivers are capped by FMCSA hours-of-service rules at roughly 60 hours/7 days or 70 hours/8 days of on-duty time, which puts a hard ceiling on realistic monthly mileage around 16,000–18,500 miles.

This dataset's monthly mileage tells a different story: values range from 3,310 to 57,954 miles/month, with a **median of 26,409** — meaning more than half the fleet is logging mileage that would not be legally possible. MPG and revenue-per-mile, by contrast, land in realistic ranges, suggesting the mileage field specifically was generated without a real-world constraint, rather than the whole dataset being unreliable.

## Data quality: other challenges & how they were handled

The rest of the messiest, most instructive part of this project — getting the data into a trustworthy state:

- **Orphaned foreign keys.** Some `trips`/`fuel_purchases`/`safety_incidents` rows referenced a `driver_id` or `truck_id` that didn't exist in the dimension tables. Rather than silently dropping those rows or letting the `ALTER TABLE ADD CONSTRAINT` step fail outright, missing values were first backfilled by cross-referencing related fact tables (e.g. recovering a trip's driver from its associated fuel purchase), then any still-unresolved rows were routed to an explicit `UNKNOWN_DRV` / `UNKNOWN_TRK` / `UNKNOWN_TRL` placeholder record — keeping the row (and its revenue/mileage) in the dataset instead of quietly losing it, while making the gap visible and queryable rather than hidden.
- **Driver identity ambiguity.** The active-driver count (`124` unique `driver_id`s with no termination date) didn't match the unique-name count (`106`). Rather than assuming either "duplicate people" or "coincidental name overlap," this was resolved by checking whether same-name drivers also shared a `date_of_birth` (which can't change) — the deciding signal for whether two rows are the same real person or two different people who happen to share a name.
- **Cross-tool CSV loading bugs.** Hit three distinct failure modes loading the same data through different tools: `psql`'s `\copy` meta-command doesn't exist over DBeaver's JDBC connection; server-side `COPY FROM` can fail on Windows if the Postgres service account lacks OS-level read access to the file path; and DBeaver's own GUI import wizard mis-parsed a fractional-second timestamp column. Each needed a different fix rather than one blanket solution — the timestamp column, specifically, was reloaded through actual `psql`, which parses ISO timestamps of any precision natively.

## Known limitations

- This dataset is synthetically generated, and has noticeably lower variance across drivers than a real fleet would — on-time rates and revenue-per-mile cluster in a fairly narrow band. That caps how dramatic any single "top driver" finding can look; the same pipeline and dashboard would tell a richer story on real operational data.
- `delivery_events.scheduled_datetime` / `actual_datetime` are currently stored as `TEXT` rather than `TIMESTAMP` (a workaround for a GUI import bug — see above) — worth a follow-up migration.

## Next steps

- Extend the same pattern (view → Power BI) to the remaining 7 analytical use cases: route profitability, fleet utilization, maintenance cost, fuel efficiency, customer revenue, safety incident rates, seasonality.
- Consider layering more realistic variance/correlation into the synthetic data (e.g. tying MPG to truck age, on-time rate to route distance) to make the "insights" more representative of a real fleet.

## Data source

Synthetic trucking/logistics dataset sourced from Kaggle: **[ADD: exact dataset name and URL here]**

## Reproducing this locally

1. `createdb logistics`
2. Run `sql/01_schema_and_load.sql` to create the schema and load the 14 source CSVs (see in-file notes for `psql` vs. DBeaver import instructions)
3. Run `sql/02_driver_performance_views.sql` to build the semantic-layer views
4. Open `Driver_Performance_Visualization.pbix` in Power BI Desktop and point the PostgreSQL connector (`Get Data → PostgreSQL database`) at your local `logistics` database
