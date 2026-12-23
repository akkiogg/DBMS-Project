USE ecommerce_analytics;

-- Each check counts discrepancies. Expect zero in all five rows.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW v_checks AS
SELECT 'missing or inconsistent order lines' AS check_name, COUNT(*) failures
FROM orders o LEFT JOIN (
    SELECT order_id, COUNT(*) n, SUM(line_total) amount FROM order_items GROUP BY order_id
) i USING(order_id)
WHERE i.n IS NULL OR o.item_count <> i.n OR o.order_total <> i.amount
UNION ALL
SELECT 'missing or inconsistent payment amounts', COUNT(*)
FROM orders o LEFT JOIN payments p USING(order_id)
WHERE p.order_id IS NULL OR o.order_total <> p.order_amount
UNION ALL
SELECT 'bad refund dates or amounts', COUNT(*)
FROM `returns` r JOIN order_items i USING(order_item_id) JOIN orders o USING(order_id)
WHERE r.return_date < o.order_date OR r.refund_amount <> i.line_total
UNION ALL
SELECT 'incorrect eligible order count', ABS(CAST((SELECT COUNT(*) FROM orders
 WHERE status IN ('delivered','returned')) AS SIGNED) - CAST((SELECT orders FROM v_overview) AS SIGNED))
UNION ALL
SELECT 'order, category or customer totals differ', COUNT(*) FROM v_overview v WHERE
  v.gross_sales <> (SELECT SUM(order_total) FROM orders WHERE status IN ('delivered','returned'))
  OR v.net_revenue <> (SELECT SUM(net_revenue) FROM v_category_returns)
  OR v.net_revenue <> (SELECT SUM(net_revenue) FROM v_buyers)
  OR v.net_revenue <> v.gross_sales - v.refunds
  OR v.returned_units > v.units;
SELECT * FROM v_checks;

-- Refunds on orders excluded from v_sales
SELECT o.status, COUNT(*) excluded_return_lines, SUM(r.refund_amount) excluded_refunds
FROM `returns` r JOIN order_items i USING(order_item_id) JOIN orders o USING(order_id)
WHERE o.status NOT IN ('delivered','returned') GROUP BY o.status ORDER BY o.status;
