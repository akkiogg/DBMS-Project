-- Run after 03_views.sql. Adds views only; existing objects are not changed.
USE ecommerce_analytics;

-- Monthly trend that stays fair when the data starts or ends mid-month.
-- "As of" is the latest eligible order date, not today's date.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW v_monthly_adjusted AS
WITH bounds AS (
  SELECT MIN(order_date) first_day, MAX(order_date) last_day FROM v_order_sales
), covered AS (
  SELECT m.month_start, m.orders, m.net_revenue,
         DATEDIFF(LEAST(LAST_DAY(m.month_start), b.last_day),
                  GREATEST(m.month_start, b.first_day)) + 1 AS days_covered,
         DAY(LAST_DAY(m.month_start)) AS days_in_month
  FROM v_monthly m CROSS JOIN bounds b
), daily AS (
  SELECT c.*, net_revenue / days_covered AS daily_revenue FROM covered c
)
SELECT month_start, orders, net_revenue, days_covered,
       days_covered < days_in_month AS is_partial,
       ROUND(daily_revenue,2) AS avg_daily_revenue,
       ROUND(100 * (daily_revenue / NULLIF(LAG(daily_revenue) OVER w,0) - 1),2) AS daily_mom_pct,
       ROUND(100 * (daily_revenue / NULLIF(LAG(daily_revenue,12) OVER w,0) - 1),2) AS daily_yoy_pct
FROM daily
WINDOW w AS (ORDER BY month_start);

-- RFM: recency, frequency and monetary value for each buyer.
-- CUME_DIST gives equal values the same score.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW v_customer_rfm AS
WITH base AS (
  SELECT customer_id, order_count, net_revenue,
         DATEDIFF(MAX(last_order) OVER (), last_order) AS recency_days
  FROM v_buyers
), scored AS (
  SELECT b.*,
         CEIL(5 * CUME_DIST() OVER (ORDER BY recency_days DESC)) AS r_score,
         CASE WHEN order_count >= 5 THEN 5 WHEN order_count >= 4 THEN 4
              WHEN order_count >= 3 THEN 3 WHEN order_count >= 2 THEN 2 ELSE 1 END AS f_score,
         CEIL(5 * CUME_DIST() OVER (ORDER BY net_revenue)) AS m_score
  FROM base b
)
SELECT s.*,
       CASE WHEN r_score >= 4 AND f_score >= 3 THEN 'Champions'
            WHEN r_score <= 2 AND f_score >= 3 THEN 'At risk'
            WHEN f_score >= 2 THEN 'Repeat'
            WHEN r_score >= 4 THEN 'New or recent'
            ELSE 'One-time, inactive' END AS rfm_segment
FROM scored s;

-- Share of each first-purchase month that ordered again N months later.
-- Months with no returning buyer appear as 0. The last month may be partial.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW v_cohort_retention AS
WITH RECURSIVE orders_m AS (
  SELECT customer_id, CAST(DATE_FORMAT(order_date,'%Y-%m-01') AS DATE) AS order_month
  FROM v_order_sales
), firsts AS (
  SELECT customer_id, MIN(order_month) AS cohort_month FROM orders_m GROUP BY customer_id
), sizes AS (
  SELECT cohort_month, COUNT(*) AS cohort_size FROM firsts GROUP BY cohort_month
), grid AS (
  SELECT cohort_month, cohort_size, 0 AS months_since,
         (SELECT MAX(order_month) FROM orders_m) AS last_month
  FROM sizes
  UNION ALL
  SELECT cohort_month, cohort_size, months_since + 1, last_month
  FROM grid WHERE cohort_month + INTERVAL (months_since + 1) MONTH <= last_month
), active AS (
  SELECT f.cohort_month, TIMESTAMPDIFF(MONTH, f.cohort_month, o.order_month) AS months_since,
         COUNT(DISTINCT o.customer_id) AS buyers
  FROM orders_m o JOIN firsts f USING(customer_id)
  GROUP BY 1, 2
)
SELECT g.cohort_month, g.months_since, g.cohort_size, COALESCE(a.buyers,0) AS active_buyers,
       ROUND(100 * COALESCE(a.buyers,0) / g.cohort_size,2) AS retention_pct
FROM grid g LEFT JOIN active a USING(cohort_month, months_since);

-- Which return reasons matter in each category.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW v_return_reasons AS
SELECT category_name, reason, SUM(returned_units) AS returned_units, SUM(refunds) AS refunds,
       ROUND(100 * SUM(returned_units) /
             SUM(SUM(returned_units)) OVER (PARTITION BY category_name),2) AS share_of_category_pct
FROM v_sales
WHERE reason IS NOT NULL
GROUP BY category_name, reason;
