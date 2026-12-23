-- Run after 01_schema.sql (and after loading data, to keep the load fast).
-- Rejects refunds that a CHECK constraint cannot catch because they need other tables.
USE ecommerce_analytics;

DROP TRIGGER IF EXISTS trg_returns_before_insert;
DROP TRIGGER IF EXISTS trg_returns_before_update;
DROP PROCEDURE IF EXISTS sp_validate_return;

DELIMITER $$
CREATE PROCEDURE sp_validate_return(IN p_item VARCHAR(40), IN p_date DATE, IN p_amount DECIMAL(13,2))
SQL SECURITY INVOKER
READS SQL DATA
BEGIN
  DECLARE v_order_date DATE;
  DECLARE v_line_total DECIMAL(15,2);

  SELECT o.order_date, i.line_total INTO v_order_date, v_line_total
  FROM order_items i JOIN orders o USING(order_id)
  WHERE i.order_item_id = p_item;

  IF p_date < v_order_date THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Return date is before the order date';
  END IF;
  IF p_amount > v_line_total THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Refund is larger than the order line';
  END IF;
END$$

CREATE TRIGGER trg_returns_before_insert BEFORE INSERT ON `returns`
FOR EACH ROW CALL sp_validate_return(NEW.order_item_id, NEW.return_date, NEW.refund_amount)$$

CREATE TRIGGER trg_returns_before_update BEFORE UPDATE ON `returns`
FOR EACH ROW CALL sp_validate_return(NEW.order_item_id, NEW.return_date, NEW.refund_amount)$$
DELIMITER ;
