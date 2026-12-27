-- M2: contribution per order by hour band and city since launch
USE zippto;
WITH v AS (
  SELECT CASE WHEN HOUR(created_ist)<4 THEN '00-04' WHEN HOUR(created_ist)<10 THEN '04-10'
              WHEN HOUR(created_ist)<16 THEN '10-16' WHEN HOUR(created_ist)<22 THEN '16-22' ELSE '22-24' END AS band,
    o.city, COUNT(*) AS n, SUM(0.22*(gmv-discount)+delivery_fee-rc.rider_cost_per_order-7) AS cm
  FROM orders o JOIN rider_cost rc ON rc.hour=HOUR(o.created_ist) WHERE since_launch=1 GROUP BY band, o.city),
f AS (SELECT city, COUNT(*)*(SELECT DATEDIFF(DATE(MAX(created_ist)),'2026-09-28')+1 FROM orders)*2300 AS cost
      FROM stores WHERE night_enabled LIKE 'True%' GROUP BY city)
SELECT v.band, v.city, v.n AS orders, ROUND((v.cm - CASE WHEN v.band='00-04' THEN f.cost ELSE 0 END)/v.n,2) AS cm_per_order
FROM v JOIN f ON f.city=v.city ORDER BY v.band, v.city;
