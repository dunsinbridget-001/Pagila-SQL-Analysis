# Pagila Rental Database Analysis | PostgreSQL

![Cover image](pagila_cover.png)

## Introduction
This project analyzes the Pagila database, a sample PostgreSQL database for a movie rental business. It contains information on customers, films, film categories, actors, inventory, stores, rentals and payments.

The analysis answers real business questions a rental company would ask: who are our most valuable customers, which film categories earn the most revenue, which stores perform best, and how can our database queries run faster?

## Project Overview
Using PostgreSQL, I wrote queries to answer eight business questions and analyzed the performance of one query. Each query includes comments explaining the design decisions behind it, including checks I ran to confirm the results were accurate.

## Tools & Technologies Used
- PostgreSQL: for querying and analyzing the database
- DBeaver: as the database management tool

## Skills Demonstrated
🔗 Multi-table JOINs (INNER and LEFT JOINs)

🧩 Common Table Expressions (CTEs) & Subqueries

📊 Window Functions (RANK, SUM OVER)

✅ Data Validation & Accuracy Checks

⚡ Query Performance Analysis (EXPLAIN ANALYZE)

## Business Questions & Findings

### Q1. Who are the top 10 customers by rental revenue?
Joined payments to rentals one-to-one so revenue was not inflated, and counted only completed (returned) rentals. A direct check of the top customer's payments (358.12) confirmed the total was accurate.

### Q2. What percentage of films in each rating category have never been rented?
Used a CTE to give each film one status first, so a popular film was not wrongly marked as "never rented" just because one copy hadn't been rented. Found 42 never-rented films, which were exactly the 42 films the stores never stocked.

### Q3. What is each film category's share of total revenue?
**Key insight:** many films belong to more than one category. Crediting each payment fully to every category would have overstated total revenue at **$405,100**, when actual revenue was **$170,962**. I fixed this by splitting each payment evenly across a film's categories, so category totals add back up to the true revenue.

### Q4. Which customers rented from at least five different film categories?
Used COUNT(DISTINCT) so repeat rentals in the same category weren't counted twice. 986 customers qualified, with 5 to 16 categories each, showing that five categories is a low bar for this store's customers.

**Query performance analysis:** I used EXPLAIN ANALYZE on this query. The slowest step was reading all 51,805 rental rows and sorting them by customer. If the table grew 100 times larger, this sort would have to run on disk and slow down significantly. 

**Recommended fix:** an index on rental (customer_id, inventory_id), so rentals are already in customer order and the sort step is skipped.

### Q6. Which actors appear in films with above-average rental rates?
Calculated the overall average (2.98) from the film table alone, so films with large casts did not skew it. 98 actors were above average, led by Gene Hopkins at 3.81.

### Q8. How many days since each customer's most recent rental?
Used a LEFT JOIN so all 999 customers were included, including 2 with no rentals. Results ranged from 102 to 380 days, helping identify customers who may need re-engagement.

### Q9. Which stores earned the most revenue in the latest month?
Found the latest month automatically instead of hard-coding a date, and used RANK() so tied stores would share a rank. Only 2 stores hold inventory, so only 2 earn revenue. Their combined total matched the month's direct payment total exactly, confirming no payments were lost.

### Q10. Which film categories have replacement costs more than 10% above average?
Calculated the exact cut-off (21.98) with a subquery rather than a rounded number. The query correctly returned no categories: the highest, Classics, was only 3.23% above average.

## Conclusion
This project shows that accurate analysis depends on understanding how data is structured, not just writing queries. The most important finding, the category revenue overstatement, shows how easily a simple-looking query can produce a misleading answer, and why every result should be checked against a reliable total.

## Recommendation
- **For the Business:** re-engage customers who haven't rented in a long time, and review which films are worth stocking, since every never-rented film was one never stocked.
- **For Database Teams:** add the recommended index to keep customer queries fast as data grows.
- **For Analysts:** always check for duplicate relationships (like films in multiple categories) before summing revenue.

## Dataset
This analysis uses a course version of the Pagila sample database, a free PostgreSQL practice database for a movie rental business. The original Pagila database is available at https://github.com/devrimgunduz/pagila.

## Files:
- `pagila_analysis.sql`: all queries, with comments explaining each design decision and validation check
