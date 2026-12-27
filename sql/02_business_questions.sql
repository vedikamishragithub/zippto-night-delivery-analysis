USE zippto;
-- Q01
SELECT COUNT(*) AS delivered_orders FROM orders;
-- Q02
SELECT o.city, ROUND(SUM(o.gmv - COALESCE(r.refund,0)),2) AS net_gmv,
       RANK() OVER (ORDER BY SUM(o.gmv - COALESCE(r.refund,0)) DESC) AS city_rank
FROM orders o
LEFT JOIN (SELECT order_id, SUM(refund_gmv) AS refund FROM refunds GROUP BY order_id) r ON r.order_id=o.order_id
WHERE o.since_launch=1 GROUP BY o.city ORDER BY city_rank;
-- Q03
SELECT ROUND(100*AVG(period='night'),2) AS night_share_pct FROM orders WHERE since_launch=1;
-- Q04
SELECT period, ROUND(AVG(gmv),2) AS aov FROM orders WHERE since_launch=1 GROUP BY period;
-- Q05
SELECT period, ROUND(100*AVG(delivered_minutes<=promised_minutes),2) AS on_time_pct
FROM orders WHERE since_launch=1 GROUP BY period;
-- Q06
WITH nights AS (SELECT DATEDIFF(DATE(MAX(created_ist)),'2026-09-28')+1 AS n FROM orders),
fixed AS (SELECT (SELECT COUNT(*) FROM stores WHERE night_enabled LIKE 'True%') * n * 2300 AS cost FROM nights),
v AS (SELECT o.period, COUNT(*) AS orders,
        SUM(0.22*(o.gmv-o.discount) + o.delivery_fee - rc.rider_cost_per_order - 7) AS margin
      FROM orders o JOIN rider_cost rc ON rc.hour=HOUR(o.created_ist)
      WHERE o.since_launch=1 GROUP BY o.period)
SELECT period, ROUND((margin - CASE WHEN period='night' THEN cost ELSE 0 END)/orders,2) AS cm_per_order
FROM v CROSS JOIN fixed;
-- Q07
WITH nights AS (SELECT DATEDIFF(DATE(MAX(created_ist)),'2026-09-28')+1 AS n FROM orders),
fixed AS (SELECT city, COUNT(*) * MAX(n) * 2300 AS cost FROM stores CROSS JOIN nights
          WHERE night_enabled LIKE 'True%' GROUP BY city)
SELECT o.city, ROUND((SUM(0.22*(o.gmv-o.discount) + o.delivery_fee - rc.rider_cost_per_order - 7) - MAX(f.cost))/COUNT(*),2) AS night_cm_per_order
FROM orders o JOIN rider_cost rc ON rc.hour=HOUR(o.created_ist) JOIN fixed f ON f.city=o.city
WHERE o.since_launch=1 AND o.period='night' GROUP BY o.city ORDER BY night_cm_per_order;
-- Q08
SELECT ROUND(100*AVG(c>=2),2) AS night_repeat_pct
FROM (SELECT customer_id, COUNT(*) AS c FROM orders WHERE since_launch=1 AND period='night' GROUP BY customer_id) t;
-- Q09
SELECT o.period, ROUND(100*SUM(COALESCE(r.refund,0))/SUM(o.gmv),2) AS refund_rate_pct
FROM orders o
LEFT JOIN (SELECT order_id, SUM(refund_gmv) AS refund FROM refunds GROUP BY order_id) r ON r.order_id=o.order_id
WHERE o.since_launch=1 GROUP BY o.period;
-- Q10
SELECT (SELECT COUNT(*) FROM std_orders) - (SELECT COUNT(*) FROM dedup_orders) AS duplicate_rows_removed;
-- Q11
SELECT COUNT(*) AS utc_rows FROM raw_orders WHERE created_at LIKE '%Z';
-- Q12
WITH g AS (
  SELECT e.experiment_group, COUNT(DISTINCT e.customer_id) AS users, COUNT(o.order_id) AS night_orders
  FROM experiment e LEFT JOIN orders o
    ON o.customer_id=e.customer_id AND o.since_launch=1 AND o.period='night'
  GROUP BY e.experiment_group)
SELECT experiment_group, users, night_orders, ROUND(night_orders/users,4) AS per_user,
  ROUND(100*((night_orders/users) / MAX(CASE WHEN experiment_group='control' THEN night_orders/users END) OVER () - 1),2) AS lift_pct
FROM g;
