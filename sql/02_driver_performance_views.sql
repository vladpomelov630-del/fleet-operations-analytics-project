-- ================================================================
-- DRIVER PERFORMANCE VIEWS
-- Run this once your data is fully loaded. Power BI will connect
-- to these two views directly.
-- ================================================================

-- SCORECARD — one row per driver, all-time totals.
-- No status filter baked in on purpose — filter by employment_status
-- interactively in Power BI (slicer) so you can toggle Active/All.
DROP VIEW IF EXISTS driver_scorecard;
DROP VIEW IF EXISTS driver_monthly_trend;
CREATE OR REPLACE VIEW driver_scorecard AS
SELECT
    d.driver_id,
    d.first_name || ' ' || d.last_name || ' (' || d.home_terminal || ' ' || CAST(d.date_of_birth AS TEXT) || ')' AS driver_display_name,
    d.home_terminal,
    d.employment_status,
    d.years_experience,
    SUM(m.trips_completed)                          AS total_trips,
    SUM(m.total_miles)                               AS total_miles,
    ROUND(SUM(m.total_revenue)::numeric, 2)          AS total_revenue,
    ROUND(SUM(m.total_revenue) / NULLIF(SUM(m.total_miles), 0), 2)       AS revenue_per_mile,
    ROUND(SUM(m.total_miles) / NULLIF(SUM(m.total_fuel_gallons), 0), 2)  AS overall_mpg,
    ROUND(
        SUM(m.on_time_delivery_rate * m.trips_completed)
        / NULLIF(SUM(m.trips_completed), 0)
    , 3)                                              AS on_time_rate
FROM drivers d
JOIN driver_monthly_metrics m ON m.driver_id = d.driver_id
GROUP BY d.driver_id, d.first_name, d.last_name, d.home_terminal,
         d.employment_status, d.years_experience;

-- MONTHLY TREND — one row per driver per month, for line charts.
CREATE OR REPLACE VIEW driver_monthly_trend AS
SELECT
    d.driver_id,
    d.first_name || ' ' || d.last_name || ' (' || d.home_terminal || ' ' || CAST(d.date_of_birth AS TEXT) || ')' AS driver_display_name,
    d.home_terminal,
    m.month,
    m.trips_completed,
    m.total_miles,
    ROUND(m.total_revenue::numeric, 2)               AS total_revenue,
    ROUND(m.total_revenue / NULLIF(m.total_miles, 0), 2)  AS revenue_per_mile,
    m.average_mpg,
    m.on_time_delivery_rate,
    m.average_idle_hours
FROM drivers d
JOIN driver_monthly_metrics m ON m.driver_id = d.driver_id;

-- ---------------------------------------------------------------
-- SANITY CHECKS — run these before trusting the numbers in Power BI
-- ---------------------------------------------------------------
SELECT COUNT(*) AS driver_count FROM driver_scorecard;

SELECT MIN(overall_mpg) AS min_mpg, AVG(overall_mpg) AS avg_mpg, MAX(overall_mpg) AS max_mpg,
       MIN(on_time_rate) AS min_otr, AVG(on_time_rate) AS avg_otr, MAX(on_time_rate) AS max_otr,
       MIN(revenue_per_mile) AS min_rpm, AVG(revenue_per_mile) AS avg_rpm, MAX(revenue_per_mile) AS max_rpm
FROM driver_scorecard;
-- Sense-check: overall_mpg should land roughly 5-9 for semi trucks,
-- on_time_rate between 0 and 1. Anything wildly outside that is
-- worth investigating before it hits a dashboard.

SELECT * FROM driver_scorecard ORDER BY revenue_per_mile DESC LIMIT 10;
SELECT * FROM driver_scorecard ORDER BY revenue_per_mile ASC LIMIT 10;
