-- Run after 06, 07 and 08. Every row should show failures = 0.
USE ecommerce_analytics;

SELECT 'RFM rows or revenue differ from buyers' AS check_name,
       (SELECT COUNT(*) FROM v_customer_rfm) <> (SELECT buyers FROM v_overview)
    OR (SELECT SUM(net_revenue) FROM v_customer_rfm) <> (SELECT net_revenue FROM v_overview) AS failures
UNION ALL
SELECT 'cohort sizes differ from buyers',
       (SELECT SUM(cohort_size) FROM v_cohort_retention WHERE months_since = 0)
       <> (SELECT buyers FROM v_overview)
UNION ALL
SELECT 'month 0 retention is not 100%',
       (SELECT COUNT(*) FROM v_cohort_retention WHERE months_since = 0 AND retention_pct <> 100)
UNION ALL
SELECT 'adjusted monthly revenue differs',
       (SELECT SUM(net_revenue) FROM v_monthly_adjusted) <> (SELECT net_revenue FROM v_overview)
UNION ALL
SELECT 'return reason units differ',
       (SELECT SUM(returned_units) FROM v_return_reasons) <> (SELECT returned_units FROM v_overview);

-- Procedure: the full date range should match v_overview.
CALL sp_sales_report('1000-01-01','9999-12-31',NULL);
SELECT orders, buyers, gross_sales, refunds, net_revenue, aov, return_pct FROM v_overview;

-- Triggers: both changes below must be refused. Nothing is saved.
DROP PROCEDURE IF EXISTS sp_test_return_rules;
DELIMITER $$
CREATE PROCEDURE sp_test_return_rules()
BEGIN
  DECLARE refused INT DEFAULT 0;
  DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' SET refused = refused + 1;
  START TRANSACTION;
  UPDATE `returns` SET return_date = '1000-01-01' ORDER BY return_id LIMIT 1;
  UPDATE `returns` SET refund_amount = 99999999999.99 ORDER BY return_id LIMIT 1;
  ROLLBACK;
  SELECT 'invalid refunds accepted' AS check_name, 2 - refused AS failures;
END$$
DELIMITER ;
CALL sp_test_return_rules();
DROP PROCEDURE sp_test_return_rules;
