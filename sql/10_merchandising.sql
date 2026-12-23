-- Run after 03_views.sql. Adds views only.
USE ecommerce_analytics;

-- ABC (Pareto) classes: A = products making up the first 80% of net revenue,
-- B = the next 15%, C = the rest. Products with no eligible sales are not listed.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW v_product_abc AS
WITH ranked AS (
  SELECT p.*,
         SUM(net_revenue) OVER (ORDER BY net_revenue DESC, product_id
                                ROWS UNBOUNDED PRECEDING) AS running_revenue,
         SUM(net_revenue) OVER () AS total_revenue
  FROM v_products p
)
SELECT product_id, category_name, subcategory, brand, units, net_revenue, return_pct,
       ROUND(100 * running_revenue / NULLIF(total_revenue,0),2) AS cumulative_pct,
       CASE WHEN running_revenue - net_revenue < 0.80 * total_revenue THEN 'A'
            WHEN running_revenue - net_revenue < 0.95 * total_revenue THEN 'B'
            ELSE 'C' END AS abc_class
FROM ranked;

-- Categories bought together in one order.
-- Lift above 1 means the pair occurs more often than chance would suggest.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW v_category_pairs AS
WITH basket AS (
  SELECT DISTINCT order_id, category_name FROM v_sales
), singles AS (
  SELECT category_name, COUNT(*) AS orders FROM basket GROUP BY category_name
), total AS (
  SELECT COUNT(DISTINCT order_id) AS orders FROM basket
)
SELECT a.category_name AS category_a, b.category_name AS category_b,
       COUNT(*) AS orders_together,
       ROUND(100 * COUNT(*) / t.orders,2) AS support_pct,
       ROUND(COUNT(*) * t.orders / (sa.orders * sb.orders),2) AS lift
FROM basket a
JOIN basket b ON b.order_id = a.order_id AND a.category_name < b.category_name
JOIN singles sa ON sa.category_name = a.category_name
JOIN singles sb ON sb.category_name = b.category_name
CROSS JOIN total t
GROUP BY a.category_name, b.category_name, t.orders, sa.orders, sb.orders;
