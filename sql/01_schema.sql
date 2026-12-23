-- Run once on a server without an ecommerce_analytics database.
CREATE DATABASE ecommerce_analytics CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE ecommerce_analytics;

CREATE TABLE customers (
  customer_id CHAR(9) PRIMARY KEY,
  signup_date DATE NOT NULL,
  region VARCHAR(32) NOT NULL,
  segment VARCHAR(24) NOT NULL
) ENGINE=InnoDB;

CREATE TABLE categories (
  category_id SMALLINT UNSIGNED PRIMARY KEY,
  category_name VARCHAR(50) NOT NULL UNIQUE
) ENGINE=InnoDB;

CREATE TABLE products (
  product_id CHAR(9) PRIMARY KEY,
  category_id SMALLINT UNSIGNED NOT NULL,
  subcategory VARCHAR(40) NOT NULL,
  brand VARCHAR(40) NOT NULL,
  list_price DECIMAL(13,2) NOT NULL CHECK (list_price >= 0),
  FOREIGN KEY (category_id) REFERENCES categories(category_id)
) ENGINE=InnoDB;

CREATE TABLE orders (
  order_id CHAR(12) PRIMARY KEY,
  customer_id CHAR(9) NOT NULL,
  order_date DATE NOT NULL,
  status VARCHAR(16) NOT NULL CHECK (status IN ('delivered','returned','shipped','cancelled','placed')),
  item_count SMALLINT UNSIGNED NOT NULL CHECK (item_count > 0),
  order_total DECIMAL(13,2) NOT NULL CHECK (order_total >= 0),
  FOREIGN KEY (customer_id) REFERENCES customers(customer_id),
  KEY ix_customer_history (customer_id,order_date,order_id),
  KEY ix_order_date (order_date,status)
) ENGINE=InnoDB;

CREATE TABLE order_items (
  order_item_id VARCHAR(40) PRIMARY KEY,
  order_id CHAR(12) NOT NULL,
  product_id CHAR(9) NOT NULL,
  quantity SMALLINT UNSIGNED NOT NULL CHECK (quantity > 0),
  unit_price DECIMAL(13,2) NOT NULL CHECK (unit_price >= 0),
  line_total DECIMAL(15,2) GENERATED ALWAYS AS (quantity * unit_price) STORED,
  FOREIGN KEY (order_id) REFERENCES orders(order_id),
  FOREIGN KEY (product_id) REFERENCES products(product_id)
) ENGINE=InnoDB;

-- The order records the payment method chosen at checkout.
CREATE TABLE payments (
  order_id CHAR(12) PRIMARY KEY,
  payment_method VARCHAR(24) NOT NULL,
  order_amount DECIMAL(13,2) NOT NULL CHECK (order_amount >= 0),
  FOREIGN KEY (order_id) REFERENCES orders(order_id)
) ENGINE=InnoDB;

-- Each order item has at most one refund in this sample.
CREATE TABLE `returns` (
  return_id VARCHAR(40) PRIMARY KEY,
  order_item_id VARCHAR(40) NOT NULL UNIQUE,
  return_date DATE NOT NULL,
  reason VARCHAR(80) NOT NULL,
  refund_amount DECIMAL(13,2) NOT NULL CHECK (refund_amount >= 0),
  FOREIGN KEY (order_item_id) REFERENCES order_items(order_item_id)
) ENGINE=InnoDB;
