-- Run after 03_views.sql.
USE ecommerce_analytics;

DROP PROCEDURE IF EXISTS sp_sales_report;
DELIMITER $$
-- Sales totals for a date range. Pass NULL as the category for all categories.
-- Example: CALL sp_sales_report('2026-01-01','2026-06-30','Apparel');
CREATE PROCEDURE sp_sales_report(IN p_from DATE, IN p_to DATE, IN p_category VARCHAR(50))
SQL SECURITY INVOKER
READS SQL DATA
BEGIN
  IF p_from IS NULL OR p_to IS NULL OR p_from > p_to THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Provide a start date on or before the end date';
  END IF;
  IF p_category IS NOT NULL AND
     NOT EXISTS (SELECT 1 FROM categories WHERE category_name = p_category) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Unknown category';
  END IF;

  SELECT COUNT(DISTINCT order_id) AS orders,
         COUNT(DISTINCT customer_id) AS buyers,
         COALESCE(SUM(gross_sales),0) AS gross_sales,
         COALESCE(SUM(refunds),0) AS refunds,
         COALESCE(SUM(net_revenue),0) AS net_revenue,
         ROUND(SUM(gross_sales) / NULLIF(COUNT(DISTINCT order_id),0),2) AS aov,
         ROUND(100 * SUM(returned_units) / NULLIF(SUM(quantity),0),2) AS return_pct
  FROM v_sales
  WHERE order_date BETWEEN p_from AND p_to
    AND (p_category IS NULL OR category_name = p_category);
END$$
DELIMITER ;
