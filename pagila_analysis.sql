/*
Project: Pagila Rental Database Analysis
Author: Oluwadunsin Bridget Adeleke
Course: ALY 6420, Northeastern University (Mid-Course Project)
Date: November 2026
*/


-- Q1: Which 10 customers generated the most rental revenue, and how many rentals did each complete?

SELECT c.customer_id,
       c.first_name,
       c.last_name,
       SUM(p.amount) AS total_revenue,
       COUNT(DISTINCT CASE WHEN r.return_date IS NOT NULL
                           THEN r.rental_id END) AS completed_rentals                        
FROM customer c
JOIN rental r
    ON c.customer_id = r.customer_id
LEFT JOIN payment p
    ON r.rental_id = p.rental_id
GROUP BY c.customer_id, c.first_name, c.last_name
ORDER BY total_revenue DESC NULLS LAST
LIMIT 10;


-- DESIGN DECISION: I joined payment to rental on rental_id so each payment matches
-- only one rental, which keeps SUM(amount) from being inflated by fan-out; a direct
-- sum of the top customer's payments (358.12) confirmed the total.
-- I treated a completed rental as one with a return_date, so I counted with
-- COUNT(DISTINCT CASE WHEN return_date IS NOT NULL THEN rental_id END), which
-- excluded one unreturned rental each for four of the top 10 customers.
-- I chose this over filtering with WHERE return_date IS NOT NULL, because that
-- filter would also drop the payments for unreturned rentals and understate revenue.
-- NULLS LAST stops customers with no payments from sorting above real spenders,
-- and the 11th customer (311.11) is below the 10th (311.18), so LIMIT 10 does not
-- cut a tie. 




-- Q2: What percentage of films in each rating category have never been rented?

WITH film_rental_status AS (
    SELECT f.film_id,
           f.rating,
           CASE WHEN COUNT(r.rental_id) = 0 THEN 'Never rented'
                ELSE 'Rented'
           END AS rental_status
    FROM film f
    LEFT JOIN inventory i
        ON f.film_id = i.film_id
    LEFT JOIN rental r
        ON i.inventory_id = r.inventory_id
    GROUP BY f.film_id, f.rating
)
SELECT rating,
       COUNT(*) AS total_films,
       COUNT(CASE WHEN rental_status = 'Never rented' THEN 1 END) AS never_rented,
       ROUND(100.0 * COUNT(CASE WHEN rental_status = 'Never rented' THEN 1 END)
             / COUNT(*), 2) AS pct_never_rented
FROM film_rental_status
GROUP BY rating
ORDER BY pct_never_rented DESC;


-- DESIGN DECISION: I used a CTE to give each film one status first, because a
-- single query checking for NULL rentals would wrongly flag a popular film as
-- never rented whenever one of its copies had not been rented.
-- I used LEFT JOINs instead of INNER JOINs so films with no inventory copies stay
-- in the result; a separate check found 42 such films, which matches the 42 never
-- rented, so the only unrented films are ones the store never stocked.
-- The CASE inside COUNT has no ELSE because COUNT counts 0 as a non-NULL value,
-- and 100.0 forces decimal division so small percentages are not rounded down to 0.




-- Q3: For each film category, show the total rental revenue and its share of overall revenue as a percentage.

WITH category_counts AS (
    SELECT film_id,
           COUNT(*) AS num_categories
    FROM film_category
    GROUP BY film_id
)
SELECT c.name AS category,
       ROUND(SUM(p.amount / cc.num_categories), 2) AS category_revenue,
       ROUND(100.0 * SUM(p.amount / cc.num_categories)
             / SUM(SUM(p.amount / cc.num_categories)) OVER (), 2) AS pct_of_total
FROM payment p
JOIN rental r
    ON p.rental_id = r.rental_id
JOIN inventory i
    ON r.inventory_id = i.inventory_id
JOIN film_category fc
    ON i.film_id = fc.film_id
JOIN category c
    ON fc.category_id = c.category_id
JOIN category_counts cc
    ON i.film_id = cc.film_id
GROUP BY c.name
ORDER BY category_revenue DESC;

       
-- DESIGN DECISION: In this Pagila, film_category has 2,367 rows for 1,000 films,
-- so crediting each payment in full to every category inflated total revenue to
-- 405,100.72, while a direct SUM(amount) on the payment table returned 170,962.39.
-- I rejected that approach and used a CTE to count each film's categories, then
-- split each payment evenly across them, so the category totals add back to
-- 170,962.39 and the percentages are true shares of actual revenue.
-- I used SUM(SUM(...)) OVER () for the grand total instead of a separate scalar
-- subquery, because the window function adds up the grouped category rows in the
-- same query without collapsing them.




-- Q4: Identify customers who rented from at least five different film categories. List the customer name and distinct category count.

SELECT c.first_name,
       c.last_name,
       COUNT(DISTINCT fc.category_id) AS category_count
FROM customer c
JOIN rental r
    ON c.customer_id = r.customer_id
JOIN inventory i
    ON r.inventory_id = i.inventory_id
JOIN film_category fc
    ON i.film_id = fc.film_id
GROUP BY c.customer_id, c.first_name, c.last_name
HAVING COUNT(DISTINCT fc.category_id) >= 5
ORDER BY category_count DESC, c.last_name, c.first_name, c.customer_id;

-- DESIGN DECISION: I used COUNT(DISTINCT fc.category_id) rather than COUNT(*),
-- because COUNT(*) would count rentals, so a customer who rented five Action films
-- would wrongly pass with only one category.
-- A check showed film_category has 2,367 rows for 1,000 films, so many films belong
-- to several categories; renting such a film counts toward each of its categories,
-- and DISTINCT still counts each category only once per customer.
-- The filter is in HAVING, not WHERE, because WHERE runs before grouping and cannot
-- see the count; I grouped by customer_id so two customers with the same name are
-- not merged, and added it as the last ORDER BY tie-breaker so customers with the
-- same count and name always appear in the same order.
-- The query returned 986 customers, with counts from 5 to 16, which shows that
-- five categories is a low bar for this store's customers.


/*
EXPLAIN ANALYZE output for the Q4 query above:

Sort  (cost=14981.38..14982.22 rows=333 width=25) (actual time=168.168..168.214 rows=986.00 loops=1)
  Sort Key: (count(DISTINCT fc.category_id)) DESC, c.last_name, c.first_name, c.customer_id
  Sort Method: quicksort  Memory: 71kB
  Buffers: shared hit=3126 read=646 dirtied=15
  ->  GroupAggregate  (cost=5440.72..14967.43 rows=333 width=25) (actual time=69.876..167.686 rows=986.00 loops=1)
        Group Key: c.customer_id
        Filter: (count(DISTINCT fc.category_id) >= 5)
        Rows Removed by Filter: 11
        Buffers: shared hit=3120 read=646 dirtied=15
        ->  Incremental Sort  (cost=5440.72..14342.43 rows=122504 width=21) (actual time=69.606..156.641 rows=122666.00 loops=1)
              Sort Key: c.customer_id, fc.category_id
              Presorted Key: c.customer_id
              Full-sort Groups: 900  Sort Method: quicksort  Average Memory: 27kB  Peak Memory: 27kB
              Pre-sorted Groups: 851  Sort Method: quicksort  Average Memory: 31kB  Peak Memory: 31kB
              Buffers: shared hit=3120 read=646 dirtied=15
              ->  Nested Loop  (cost=5433.36..8541.40 rows=122504 width=21) (actual time=68.757..126.180 rows=122666.00 loops=1)
                    Buffers: shared hit=3120 read=646 dirtied=15
                    ->  Merge Join  (cost=5433.07..6285.76 rows=51805 width=21) (actual time=68.664..94.574 rows=51805.00 loops=1)
                          Merge Cond: (c.customer_id = r.customer_id)
                          Buffers: shared hit=254 read=637 dirtied=15
                          ->  Index Scan using customer_pkey on customer c  (cost=0.28..73.43 rows=999 width=17) (actual time=0.009..11.539 rows=999.00 loops=1)
                                Index Searches: 1
                                Buffers: shared hit=254 read=18 dirtied=15
                          ->  Sort  (cost=5432.77..5562.29 rows=51805 width=8) (actual time=68.648..76.029 rows=51805.00 loops=1)
                                Sort Key: r.customer_id
                                Sort Method: quicksort  Memory: 2751kB
                                Buffers: shared read=619
                                ->  Hash Join  (cost=133.07..1376.23 rows=51805 width=8) (actual time=6.183..61.932 rows=51805.00 loops=1)
                                      Hash Cond: (r.inventory_id = i.inventory_id)
                                      Buffers: shared read=619
                                      ->  Seq Scan on rental r  (cost=0.00..1107.05 rows=51805 width=8) (actual time=0.809..46.477 rows=51805.00 loops=1)
                                            Buffers: shared read=589
                                      ->  Hash  (cost=75.81..75.81 rows=4581 width=8) (actual time=5.345..5.346 rows=4581.00 loops=1)
                                            Buckets: 8192  Batches: 1  Memory Usage: 243kB
                                            Buffers: shared read=30
                                            ->  Seq Scan on inventory i  (cost=0.00..75.81 rows=4581 width=8) (actual time=0.541..4.843 rows=4581.00 loops=1)
                                                  Buffers: shared read=30
                    ->  Memoize  (cost=0.29..0.34 rows=2 width=8) (actual time=0.000..0.000 rows=2.37 loops=51805)
                          Cache Key: i.film_id
                          Cache Mode: logical
                          Hits: 50847  Misses: 958  Evictions: 0  Overflows: 0  Memory Usage: 153kB
                          Buffers: shared hit=2866 read=9
                          ->  Index Only Scan using film_category_pkey on film_category fc  (cost=0.28..0.33 rows=2 width=8) (actual time=0.001..0.002 rows=2.37 loops=958)
                                Index Cond: (film_id = i.film_id)
                                Heap Fetches: 0
                                Index Searches: 958
                                Buffers: shared hit=2866 read=9
Planning:
  Buffers: shared hit=340 read=50 dirtied=16
Planning Time: 40.261 ms
Execution Time: 168.599 ms
*/

-- EXPLAIN ANALYZE annotation: The slowest step is the Seq Scan on rental, where
-- PostgreSQL read all 51,805 rental rows one by one, taking about 46.5 ms of the
-- 168.6 ms total; the top line shows 168.2 ms only because each line's time
-- includes all the steps beneath it.
-- The query needs every rental, so PostgreSQL read them all from disk and then had
-- to sort them by customer_id before it could match each rental to its customer.
-- If the rental table were 100 times larger, about 5.2 million rows, that sort
-- would be too big to do in memory and would have to be done on disk, which is
-- much slower.
-- To fix this, I would add an index on rental (customer_id, inventory_id), which
-- keeps the rentals already in customer order, so PostgreSQL could read them in
-- that order and skip the sorting step entirely.




-- Q6: For each actor, calculate the average rental rate of films they appeared in. Return only those above the overall film average.

SELECT a.first_name,
       a.last_name,
       ROUND(AVG(f.rental_rate), 2) AS avg_rental_rate
FROM actor a
JOIN film_actor fa
    ON a.actor_id = fa.actor_id
JOIN film f
    ON fa.film_id = f.film_id
GROUP BY a.actor_id, a.first_name, a.last_name
HAVING AVG(f.rental_rate) > (SELECT AVG(rental_rate)
                             FROM film)
ORDER BY avg_rental_rate DESC, a.last_name, a.first_name, a.actor_id;

-- DESIGN DECISION: I used a scalar subquery in HAVING rather than a CTE, because
-- the overall average is one value used once, so a subquery keeps it next to the
-- comparison without adding a separate named step.
-- The subquery averages the film table on its own (2.98) instead of the joined
-- rows, because in the joined rows a film with a large cast would be counted once
-- per actor and pull the overall average toward those films.
-- HAVING compares the unrounded average, and ROUND is used only for display, so an
-- actor just above 2.98 is not lost to rounding; a check also confirmed film_actor
-- has 5,462 rows and 5,462 distinct actor-film pairs, so no film is double-counted.
-- The query returned 98 actors, from Gene Hopkins at 3.81 down to several at 2.99; 
-- ties are ordered by last name, first name and actor_id so they always appear in the same order.



-- Q8: For each customer, show their most recent rental date and the number of days since that rental (as of query execution).


SELECT c.customer_id,
       c.first_name,
       c.last_name,
       MAX(r.rental_date) AS last_rental_date,
       CURRENT_DATE - MAX(r.rental_date)::date AS days_since_last_rental
FROM customer c
LEFT JOIN rental r
    ON c.customer_id = r.customer_id
GROUP BY c.customer_id, c.first_name, c.last_name
ORDER BY days_since_last_rental DESC NULLS LAST, c.last_name, c.first_name, c.customer_id;


-- DESIGN DECISION: I used a LEFT JOIN instead of an INNER JOIN because the question
-- asks for every customer, and the result kept all 999, including 2 customers with
-- no rentals who show NULL in both date columns and are sorted last with NULLS LAST;
-- customers with the same number of days are ordered by last name, first name and
-- customer_id so the order never changes between runs.
-- I subtracted MAX(rental_date)::date from CURRENT_DATE rather than using AGE(),
-- because AGE returns an interval in years, months and days, while the question asks
-- for a single number of days.
-- SHOW TIMEZONE returned GMT, so CURRENT_DATE and ::date use the same clock even
-- though DBeaver displays times at -07:00, which is why a rental shown late on
-- July 27 counts as July 28.
-- Run on November 7, 2026, the results ranged from 380 days (Kimberly Kovacs) to
-- 102 days, and these values will grow each day the query is run.




-- Q9: Which five stores had the highest rental revenue in the most recently recorded month of data?

WITH ranked_stores AS (
    SELECT i.store_id,
           SUM(p.amount) AS store_revenue,
           RANK() OVER (ORDER BY SUM(p.amount) DESC) AS revenue_rank
    FROM payment p
    JOIN rental r
        ON p.rental_id = r.rental_id
    JOIN inventory i
        ON r.inventory_id = i.inventory_id
    WHERE DATE_TRUNC('month', p.payment_date) = (SELECT DATE_TRUNC('month', MAX(payment_date))
                                                 FROM payment)
    GROUP BY i.store_id
)
SELECT store_id,
       store_revenue,
       revenue_rank
FROM ranked_stores
WHERE revenue_rank <= 5
ORDER BY revenue_rank, store_id;


-- DESIGN DECISION: I isolated the latest month with a subquery on MAX(payment_date)
-- instead of hard-coding July 2026, so the query still finds the newest month if
-- more data is added; that month is partial because the last payment is July 28.
-- I used RANK() instead of LIMIT 5 so tied stores would share a rank, with store_id
-- as a tie-breaker in the final ORDER BY; the ranking sits in a CTE because window
-- functions are calculated after WHERE, so revenue_rank does not exist yet when
-- WHERE runs and can only be filtered in an outer query.
-- Only 2 rows are returned: the store table has 500 stores, but a check showed only
-- stores 1 and 2 hold inventory, so no other store can earn rental revenue.
-- Store 2 earned 1,248.81 and store 1 earned 1,161.07, and their sum matches a
-- direct July 2026 payment total of 2,409.88, so no payment was lost in the joins.




-- Q10: Find film categories where the average replacement cost of films exceeds the overall average replacement cost by more than 10%.

SELECT c.name AS category,
       ROUND(AVG(f.replacement_cost), 2) AS avg_replacement_cost,
       ROUND(100.0 * (AVG(f.replacement_cost) / (SELECT AVG(replacement_cost)
                                                 FROM film) - 1), 2) AS pct_above_overall
FROM category c
JOIN film_category fc
    ON c.category_id = fc.category_id
JOIN film f
    ON fc.film_id = f.film_id
GROUP BY c.category_id, c.name
HAVING AVG(f.replacement_cost) > 1.10 * (SELECT AVG(replacement_cost)
                                         FROM film)
ORDER BY avg_replacement_cost DESC;

-- DESIGN DECISION: The cut-off is the overall average replacement cost (19.98) plus
-- 10%, which is 21.9824; I used a subquery to work it out instead of typing 21.98
-- into the query, because the rounded number would let a category just under the
-- true cut-off qualify, and I used > because the question says "more than" 10%.
-- The overall average is taken from film alone so each film counts once, while
-- films listed in several categories count toward each of their categories,
-- because they genuinely belong to each one.
-- The query returns 0 rows: a check without the HAVING filter showed every category
-- within about 3.3% of the overall average of 19.98, with Classics highest at 20.63
-- (3.23% above), well short of the 21.98 needed.
-- An empty result is the correct answer here, and the pct_above_overall column
-- would show how far each category exceeds the average if any qualified.






