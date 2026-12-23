USE ecommerce_analytics;

-- A delivered order can still have a refund on one of its items.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW v_sales AS
SELECT o.order_id, o.order_date, o.customer_id, c.region, c.segment,
       i.order_item_id, i.product_id, p.brand, p.subcategory, k.category_name,
       i.quantity, i.line_total AS gross_sales,
       IF(r.return_id IS NULL,0,i.quantity) AS returned_units,
       COALESCE(r.refund_amount,0.00) AS refunds,
       i.line_total - COALESCE(r.refund_amount,0.00) AS net_revenue,
       r.return_date, r.reason
FROM orders o
JOIN customers c ON c.customer_id = o.customer_id
JOIN order_items i ON i.order_id = o.order_id
JOIN products p ON p.product_id = i.product_id
JOIN categories k ON k.category_id = p.category_id
LEFT JOIN `returns` r ON r.order_item_id = i.order_item_id
WHERE o.status IN ('delivered','returned');

-- Count fully refunded orders when calculating average order value.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW v_order_sales AS
SELECT order_id, order_date, customer_id,
       SUM(quantity) units, SUM(returned_units) returned_units,
       SUM(gross_sales) gross_sales, SUM(refunds) refunds, SUM(net_revenue) net_revenue
FROM v_sales
GROUP BY order_id, order_date, customer_id;

CREATE OR REPLACE SQL SECURITY INVOKER VIEW v_monthly AS
WITH RECURSIVE bounds AS (
    SELECT CAST(DATE_FORMAT(MIN(order_date),'%Y-%m-01') AS DATE) first_month,
           CAST(DATE_FORMAT(MAX(order_date),'%Y-%m-01') AS DATE) last_month
    FROM orders WHERE status IN ('delivered','returned')
), calendar AS (
    SELECT first_month AS month_start, last_month FROM bounds WHERE first_month IS NOT NULL
    UNION ALL
    SELECT month_start + INTERVAL 1 MONTH, last_month FROM calendar WHERE month_start < last_month
), totals AS (
    SELECT CAST(DATE_FORMAT(order_date,'%Y-%m-01') AS DATE) month_start, COUNT(*) orders,
           SUM(gross_sales) gross_sales, SUM(refunds) refunds, SUM(net_revenue) net_revenue
    FROM v_order_sales GROUP BY 1
), filled AS (
    SELECT d.month_start, COALESCE(t.orders,0) orders, COALESCE(t.gross_sales,0) gross_sales,
           COALESCE(t.refunds,0) refunds, COALESCE(t.net_revenue,0) net_revenue
    FROM calendar d LEFT JOIN totals t USING(month_start)
), trend AS (
    SELECT f.*, LAG(net_revenue) OVER (ORDER BY month_start) previous_revenue FROM filled f
)
SELECT month_start, orders, gross_sales, refunds, net_revenue,
       ROUND(gross_sales / NULLIF(orders,0),2) aov,
       ROUND(100 * (net_revenue-previous_revenue)/NULLIF(previous_revenue,0),2) mom_pct
FROM trend;

CREATE OR REPLACE SQL SECURITY INVOKER VIEW v_buyers AS
SELECT customer_id, COUNT(*) order_count, MIN(order_date) first_order, MAX(order_date) last_order,
       SUM(gross_sales) gross_sales, SUM(net_revenue) net_revenue,
       ROUND(AVG(gross_sales),2) aov
FROM v_order_sales GROUP BY customer_id;

CREATE OR REPLACE SQL SECURITY INVOKER VIEW v_products AS
SELECT product_id, category_name, subcategory, brand, SUM(quantity) units,
       SUM(returned_units) returned_units, SUM(gross_sales) gross_sales,
       SUM(refunds) refunds, SUM(net_revenue) net_revenue,
       ROUND(100*SUM(returned_units)/NULLIF(SUM(quantity),0),2) return_pct
FROM v_sales GROUP BY product_id, category_name, subcategory, brand;

CREATE OR REPLACE SQL SECURITY INVOKER VIEW v_category_returns AS
SELECT category_name, SUM(quantity) units, SUM(returned_units) returned_units,
       SUM(gross_sales) gross_sales, SUM(refunds) refunds, SUM(net_revenue) net_revenue,
       ROUND(100*SUM(returned_units)/NULLIF(SUM(quantity),0),2) return_pct,
       ROUND(100*SUM(refunds)/NULLIF(SUM(gross_sales),0),2) refund_value_pct
FROM v_sales GROUP BY category_name;

CREATE OR REPLACE SQL SECURITY INVOKER VIEW v_overview AS
SELECT COUNT(*) orders, COUNT(DISTINCT customer_id) buyers,
       SUM(units) units, SUM(returned_units) returned_units,
       SUM(gross_sales) gross_sales, SUM(refunds) refunds, SUM(net_revenue) net_revenue,
       ROUND(AVG(gross_sales),2) aov, ROUND(100*SUM(returned_units)/NULLIF(SUM(units),0),2) return_pct
FROM v_order_sales;
