SELECT * FROM olist_customers_dataset ocd 

SELECT * FROM olist_order_items_dataset 

SELECT * FROM olist_orders_dataset ood 

SELECT * FROM olist_products_dataset opd 


ALTER TABLE olist_customers_dataset RENAME TO customer_olist

SELECT * FROM customer_olist co 

ALTER TABLE olist_order_items_dataset RENAME TO order_items_olist

SELECT * FROM order_items_olist oio 

ALTER TABLE olist_orders_dataset RENAME TO orders_olist

SELECT * FROM orders_olist oo 

ALTER TABLE olist_products_dataset RENAME TO products_olist

SELECT * FROM products_olist po 


/*
1.Soru:
Olist’in aylık toplam gelirini hesaplayın.
Çözüm için Öneri:
Sadece teslim edilen siparişleri (order_status = 'delivered') kullanın. 
Geliri price + freight_value ile hesaplayın ve order_purchase_timestamp’ı ay-yıl bazında gruplandırın 
(DATE_TRUNC('month', ...)). orders ve order_items’ı order_id ile birleştirin. 
*/



SELECT 
	SUM(oio.price + oio.freight_value ) AS total_revenue ,
	DATE_TRUNC('Month', oo.order_purchase_timestamp::timestamp ) AS order_month_start
FROM order_items_olist oio 
JOIN orders_olist oo 
ON oio.order_id = oo.order_id 
WHERE oo.order_status = 'delivered'
GROUP BY DATE_TRUNC('Month', oo.order_purchase_timestamp::timestamp )


/*
2.Soru:
En çok satılan 10 ürün kategorisini bulun.
Çözüm için Öneri:
Sipariş sayısını (order_item_id) ve toplam satış değerini (price * order_item_id) hesaplayın. 
order_items, products ve orders’ı order_id ve product_id ile birleştirin. Sadece teslim edilen siparişleri (order_status = 'delivered') kullanın. 
product_category_name ile gruplandırın ve sipariş sayısına göre sıralayın.
*/

SELECT 
	po.product_category_name ,
	COUNT(oio.order_item_id ) AS order_count,
	SUM(oio.price * oio.order_item_id ) AS total_revenue
FROM order_items_olist oio 
JOIN products_olist po 
ON oio.product_id = po.product_id 
JOIN orders_olist oo 
ON oio.order_id = oo.order_id
GROUP BY po.product_category_name 
ORDER BY order_count DESC 
LIMIT 10;


/*
3.Soru:
Müşterileri toplam harcamalarına göre segmentlere ayırın (>1000 BRL = Premium, 500-1000 BRL = Regular, <500 BRL = Low).
Çözüm için Öneri:
Harcamayı price + freight_value ile hesaplayın. customers, orders ve order_items’ı customer_id ve order_id ile birleştirin.
customer_unique_id ve customer_state ile gruplandırın. Sadece teslim edilen siparişleri (order_status = 'delivered') kullanın. 
*/


SELECT 
	co.customer_unique_id ,
	co.customer_state ,
	SUM(oio.price + oio.freight_value) AS total_spending,
	CASE 
		WHEN SUM(oio.price + oio.freight_value) > 1000 THEN 'Premium'
		WHEN SUM(oio.price + oio.freight_value) BETWEEN 500 AND 1000 THEN 'Regular'
		ELSE 'Low'
	END
	AS BRL
FROM customer_olist co 
JOIN orders_olist oo 
ON co.customer_id = oo.customer_id 
JOIN order_items_olist oio 
ON oo.order_id = oio.order_id 
WHERE oo.order_status = 'delivered'
GROUP BY co.customer_unique_id , co.customer_state 
ORDER BY total_spending DESC 



/*
4.Soru:
Her ürün kategorisi için ortalama sipariş değerini (AOV) hesaplayın.
Çözüm için Öneri:
price + freight_value ile ortalama sip ariş değerini hesaplayın. order_items, orders ve products’ı order_id ve product_id ile birleştirin.
Sadece teslim edilen siparişleri (order_status = 'delivered') kullanın. product_category_name ile gruplandırın.
*/


SELECT 
	po.product_category_name ,
	AVG(oio.price + oio.freight_value) AS AOV       -- round ve ::numeric ile virgulden sonra iki basamak yapilabilir 
FROM order_items_olist oio 
JOIN products_olist po 
ON oio.product_id = po.product_id 
JOIN orders_olist oo 
ON oio.order_id = oo.order_id
WHERE oo.order_status = 'delivered'
GROUP BY po.product_category_name 
ORDER BY aov DESC

/*
5.Soru:
Tekrar alım yapan müşterilerin sayısını ve toplam satışlara katkısını (%) hesaplayın.
Çözüm için Öneri:
customer_unique_id ile sipariş sayısını (COUNT(DISTINCT order_id)) sayın. price + freight_value ile toplam harcamayı hesaplayın. 
customers, orders ve order_items’ı customer_id ve order_id ile birleştirin. 
Sadece teslim edilen siparişleri kullanın. CTE ile tekrar alımları analiz edin.
*/

WITH customer_orders AS (
    SELECT 
        co.customer_unique_id,
        COUNT(DISTINCT oo.order_id) AS order_count
    FROM customer_olist co
    JOIN orders_olist oo 
        ON co.customer_id = oo.customer_id
    WHERE oo.order_status = 'delivered'
    GROUP BY co.customer_unique_id
),
repeat_customers AS (
    SELECT customer_unique_id
    FROM customer_orders
    WHERE order_count > 1
)
SELECT 
    COUNT(DISTINCT co.customer_unique_id) AS repeat_customer_count,
    SUM(oio.price + oio.freight_value) AS repeat_customers_revenue,
    ROUND(
        CAST(SUM(oio.price + oio.freight_value) * 100.0 /
        (SELECT SUM(oio2.price + oio2.freight_value)
         FROM order_items_olist oio2
         JOIN orders_olist oo2 
           ON oio2.order_id = oo2.order_id
         WHERE oo2.order_status = 'delivered') AS numeric),
        2
    ) AS revenue_percentage
FROM customer_olist co
JOIN orders_olist oo 
    ON co.customer_id = oo.customer_id
JOIN order_items_olist oio 
    ON oo.order_id = oio.order_id
WHERE oo.order_status = 'delivered'
  AND co.customer_unique_id IN (SELECT customer_unique_id FROM repeat_customers);

/*
6.Soru:
En yüksek gelir getiren 10 eyaleti bulun.
Çözüm için Öneri:
Müşteri sayısını (customer_unique_id) ve toplam geliri (price + freight_value) hesaplayın. 
customers, orders ve order_items’ı customer_id ve order_id ile birleştirin.
Sadece teslim edilen siparişleri kullanın. customer_state ile gruplandırın.
*/


SELECT 
	co.customer_state,
	COUNT(DISTINCT co.customer_unique_id ) AS number_of_customers, 
	SUM(oio.price + oio.freight_value) AS total_spending
FROM customer_olist co 
JOIN orders_olist oo 
ON co.customer_id = oo.customer_id 
JOIN order_items_olist oio 
ON oo.order_id = oio.order_id 
WHERE oo.order_status = 'delivered'
GROUP BY co.customer_state 

SELECT * FROM products_olist po 

SELECT * FROM orders_olist oo 

SELECT * FROM order_items_olist oio 

SELECT * FROM customer_olist co 


/*
7.Soru:
Kategori bazında ortalama teslimat süresini (gün cinsinden) hesaplayın.
Çözüm için Öneri:
order_purchase_timestamp ile order_delivered_customer_date arasındaki farkı (DATE_PART('day', ...)) kullanın.
 orders, order_items ve products’ı order_id ve product_id ile birleştirin. 
Teslim edilen siparişleri ve null olmayan teslimat tarihlerini (order_delivered_customer_date IS NOT NULL) filtreleyin.
product_category_name ile gruplandırın.
*/

SELECT 
	po.product_category_name ,
	    ROUND(AVG(DATE_PART('day', (oo.order_delivered_customer_date::timestamp - oo.order_purchase_timestamp::timestamp)))::numeric, 2) AS avg_delivery_time
FROM order_items_olist oio  
JOIN orders_olist oo 
ON oio.order_id = oo.order_id 
JOIN products_olist po 
ON oio.product_id = po.product_id 
WHERE oo.order_status = 'delivered'
	AND oo.order_delivered_customer_date IS NOT NULL
	AND oo.order_delivered_customer_date IS NOT NULL 
	AND oo.order_delivered_customer_date != ''
	AND oo.order_purchase_timestamp != ''
GROUP BY po.product_category_name
ORDER BY  avg_delivery_time;

/*
8.Soru:
En yüksek iade oranına sahip ürün kategorilerini bulun.
Çözüm için Öneri:
İptal edilen veya kullanılamayan siparişleri (order_status IN ('canceled', 'unavailable')) kullanın. 
orders, order_items ve products’ı order_id ve product_id ile birleştirin. product_category_name ile gruplandırın. 
İade oranını COUNT(CASE ...) ile hesaplayın.
*/

SELECT 	
	po.product_category_name ,
    COUNT(*) AS total_orders,
    COUNT(CASE WHEN oo.order_status IN ('canceled', 'unavailable') THEN 1 END) AS cancelled_and_unavailable_orders,
    ROUND(
        COUNT(CASE WHEN oo.order_status IN ('canceled', 'unavailable') THEN 1 END)::numeric
        / COUNT(*)::numeric * 100, 2
    ) AS return_rate_percent
FROM orders_olist oo 
JOIN order_items_olist oio 
ON oio.order_id = oo.order_id 
JOIN products_olist po 
ON po.product_id = oio.product_id 
GROUP BY po.product_category_name 
ORDER BY cancelled_and_unavailable_orders DESC 
LIMIT 10;

/*
9.Soru:
En yüksek satış yapan 10 satıcıyı ve kategorilerini bulun.
Çözüm için Öneri:
Toplam geliri (price + freight_value) hesaplayın. 
order_items, products ve orders’ı order_id ve product_id ile birleştirin. 
Teslim edilen siparişleri kullanın. seller_id ve product_category_name ile gruplandırın.
*/


WITH seller_category_revenue AS (
  SELECT 
      oio.seller_id,
      po.product_category_name,
      SUM(oio.price + oio.freight_value) AS total_revenue
  FROM order_items_olist oio
  JOIN orders_olist oo 
      ON oio.order_id = oo.order_id
  JOIN products_olist po 
      ON po.product_id = oio.product_id
  WHERE oo.order_status = 'delivered'
  GROUP BY oio.seller_id, po.product_category_name
)


SELECT 
    seller_id,
    SUM(total_revenue) AS seller_total_revenue
FROM seller_category_revenue
GROUP BY seller_id
ORDER BY seller_total_revenue DESC
LIMIT 10;


/*
10.Soru:
Hafta içi ve hafta sonu sipariş sayılarını ve gelirlerini karşılaştırın.
Çözüm için Öneri:
order_purchase_timestamp’tan EXTRACT(DOW, ...) ile günleri ayırın (0,6 = hafta sonu).
orders ve order_items’ı order_id ile birleştirin. Teslim edilen siparişleri kullanın. 
day_type ile gruplandırın. Geliri price + freight_value ile hesaplayın.
*/


SELECT
    CASE 
        WHEN EXTRACT(DOW FROM oo.order_purchase_timestamp::timestamp) IN (0,6) THEN 'weekend'
        ELSE 'weekday'
    END AS day_type,
    COUNT(*) AS order_count,
    SUM(oio.price + oio.freight_value) AS total_revenue
FROM orders_olist oo
JOIN order_items_olist oio 
    ON oio.order_id = oo.order_id
WHERE oo.order_status = 'delivered'
GROUP BY day_type
ORDER BY day_type;






