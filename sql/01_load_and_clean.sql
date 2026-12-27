-- Zippto Night Owl | MySQL 8 | run from the project root:
--   mysql --local-infile=1 -u root -p < sql/01_load_and_clean.sql
DROP DATABASE IF EXISTS zippto;
CREATE DATABASE zippto CHARACTER SET utf8mb4;
USE zippto;

CREATE TABLE raw_orders (
  order_id VARCHAR(20), customer_id VARCHAR(20), store_id VARCHAR(10), rider_id VARCHAR(10),
  city VARCHAR(30), created_at VARCHAR(25), source_system VARCHAR(15), status VARCHAR(12),
  gmv DECIMAL(10,2), discount DECIMAL(10,2), delivery_fee DECIMAL(8,2), promo_code VARCHAR(15),
  promised_minutes INT, delivered_minutes VARCHAR(10), is_test VARCHAR(6));
CREATE TABLE stores (store_id VARCHAR(10) PRIMARY KEY, city VARCHAR(20), night_enabled VARCHAR(6));
CREATE TABLE experiment (customer_id VARCHAR(20) PRIMARY KEY, experiment_group VARCHAR(20), assigned_at DATE);
CREATE TABLE rider_cost (hour INT PRIMARY KEY, rider_cost_per_order DECIMAL(8,2));

LOAD DATA LOCAL INFILE 'data/orders.csv' INTO TABLE raw_orders FIELDS TERMINATED BY ',' LINES TERMINATED BY '\n' IGNORE 1 LINES;
LOAD DATA LOCAL INFILE 'data/stores.csv' INTO TABLE stores FIELDS TERMINATED BY ',' LINES TERMINATED BY '\n' IGNORE 1 LINES;
LOAD DATA LOCAL INFILE 'data/experiment_assignment.csv' INTO TABLE experiment FIELDS TERMINATED BY ',' LINES TERMINATED BY '\n' IGNORE 1 LINES;
LOAD DATA LOCAL INFILE 'data/cost_rider_by_hour.csv' INTO TABLE rider_cost FIELDS TERMINATED BY ',' LINES TERMINATED BY '\n' IGNORE 1 LINES;

-- Step 1: one IST timestamp, one city spelling, refunds keyed to their parent order
CREATE TABLE std_orders AS
SELECT REPLACE(order_id,'-R','') AS order_id, customer_id, store_id,
  CASE WHEN LOWER(TRIM(city)) IN ('mumbai','bombay') THEN 'Mumbai'
       WHEN LOWER(TRIM(city)) IN ('bengaluru','bangalore','blr') THEN 'Bengaluru'
       WHEN LOWER(TRIM(city)) IN ('gurugram','gurgaon') THEN 'Gurugram'
       WHEN LOWER(TRIM(city)) IN ('hyderabad','hyd') THEN 'Hyderabad' END AS city,
  CASE WHEN created_at LIKE '%Z'
       THEN DATE_ADD(CAST(REPLACE(REPLACE(created_at,'T',' '),'Z','') AS DATETIME), INTERVAL 330 MINUTE)
       ELSE CAST(created_at AS DATETIME) END AS created_ist,
  status, gmv, discount, delivery_fee, promised_minutes,
  CAST(NULLIF(delivered_minutes,'') AS DECIMAL(6,1)) AS delivered_minutes,
  TRIM(TRAILING '\r' FROM is_test) AS is_test
FROM raw_orders;

-- Step 2: de-duplicate (copies match only after step 1)
CREATE TABLE dedup_orders AS SELECT DISTINCT * FROM std_orders;

-- Step 3: delivered, non-test orders
CREATE TABLE orders AS
SELECT order_id, customer_id, store_id, city, created_ist, gmv, discount, delivery_fee,
  promised_minutes, delivered_minutes,
  CASE WHEN HOUR(created_ist) < 4 THEN 'night' ELSE 'day' END AS period,
  CASE WHEN created_ist >= '2026-09-28' THEN 1 ELSE 0 END AS since_launch
FROM dedup_orders WHERE status='DELIVERED' AND is_test='False';
ALTER TABLE orders ADD PRIMARY KEY (order_id), ADD INDEX (customer_id);

-- Refunds take the parent order's period and city
CREATE TABLE refunds AS
SELECT o.order_id, o.city, o.period, o.since_launch, -r.gmv AS refund_gmv
FROM dedup_orders r JOIN orders o ON o.order_id=r.order_id
WHERE r.status='REFUNDED';
ALTER TABLE refunds ADD INDEX (order_id);
