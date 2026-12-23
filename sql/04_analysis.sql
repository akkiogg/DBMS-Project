USE ecommerce_analytics;

-- 1. Monthly revenue after refunds, grouped by purchase date
SELECT * FROM v_monthly ORDER BY month_start;

-- 2. Top ten products by revenue and by units sold
SELECT product_id, brand, subcategory, category_name, net_revenue, units, return_pct
FROM v_products ORDER BY net_revenue DESC, product_id LIMIT 10;
SELECT product_id, category_name, units, net_revenue
FROM v_products ORDER BY units DESC, product_id LIMIT 10;

-- 3. Buyers with at least two orders
SELECT COUNT(*) AS buyers, SUM(order_count >= 2) AS repeat_customers,
       ROUND(100 * SUM(order_count >= 2) / NULLIF(COUNT(*),0),2) AS repeat_pct
FROM v_buyers;
SELECT * FROM v_buyers WHERE order_count >= 2
ORDER BY order_count DESC, net_revenue DESC, customer_id LIMIT 25;

-- 4. Average order value and sales totals
SELECT * FROM v_overview;

-- 5. Returns by category and reason
SELECT * FROM v_category_returns ORDER BY return_pct DESC, category_name;
SELECT reason, COUNT(*) AS returned_lines, SUM(returned_units) returned_units, SUM(refunds) refund_amount
FROM v_sales WHERE reason IS NOT NULL GROUP BY reason ORDER BY returned_units DESC, reason;

-- 6. Top three revenue ranks in each category, including ties
WITH ranked AS (
  SELECT product_id, category_name, net_revenue, units,
         DENSE_RANK() OVER (PARTITION BY category_name ORDER BY net_revenue DESC) AS category_rank
  FROM v_products
)
SELECT * FROM ranked WHERE category_rank <= 3 ORDER BY category_name, category_rank, product_id;

-- 7. Sales by payment method
SELECT p.payment_method, COUNT(*) AS orders, SUM(p.order_amount) gross_sales,
       SUM(s.net_revenue) net_revenue, ROUND(AVG(p.order_amount),2) aov
FROM payments p JOIN v_order_sales s USING(order_id)
GROUP BY p.payment_method ORDER BY net_revenue DESC;

-- 8. Days between orders from the same buyer
WITH purchases AS (
  SELECT customer_id, order_id, order_date, LAG(order_date) OVER
      (PARTITION BY customer_id ORDER BY order_date,order_id) AS previous_date
  FROM orders WHERE status IN ('returned','delivered')
)
SELECT DATEDIFF(order_date, previous_date) AS days_between, COUNT(*) AS purchases
FROM purchases WHERE previous_date IS NOT NULL GROUP BY 1 ORDER BY 1;

-- 9. Query plan for a buyer's order history
EXPLAIN SELECT order_id, order_date FROM orders WHERE customer_id='C00000001'
ORDER BY order_date, order_id;
