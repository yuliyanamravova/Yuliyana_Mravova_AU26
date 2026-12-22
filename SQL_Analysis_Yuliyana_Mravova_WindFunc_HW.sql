
--Task 1
/*Create a query to produce a sales report highlighting the top customers 
with the highest sales across different sales channels. 
This report should list the top 5 customers for each channel. 
Additionally, calculate a key performance indicator (KPI) called 'sales_percentage,' 
which represents the percentage of a customer's sales relative to the total sales within their respective channel.
Please format the columns as follows:
	-Display the total sales amount with two decimal places
	-Display the sales percentage with four decimal places and include the percent sign (%) at the end
	-Display the result for each channel in descending order of sales*/


/*Why this approach was chosen:
 	 -Two-stage aggregation via CTEs: First, I aggregated total sales per 
     (channel_id, cust_id) using standard GROUP BY. This reduces the large 
     fact table ('sales') to one row per customer-channel pair before 
     applying window functions, avoiding row-level window scans.
     -Window functions without frames: 
     	- SUM(customer_sales) OVER (PARTITION BY channel_id) calculates total 
       channel sales across all rows in that partition without needing an 
       explicit ROWS/RANGE frame.
     	- RANK() OVER (PARTITION BY channel_id ORDER BY customer_sales DESC) 
       assigns ranks per channel. Tied sales amounts appear together, making 
       RANK() or DENSE_RANK() appropriate for handling ties cleanly.
  	 -Formatting: TO_CHAR(..., 'FM999999990.00') and 'FM990.0000 %' produce 
     exact decimal precision and the trailing '%' sign matching the report.
*/
WITH customer_channel_sales AS (
    SELECT 
        ch.channel_id,
        ch.channel_desc,
        c.cust_id,
        c.cust_last_name,
        c.cust_first_name,
        SUM(s.amount_sold) AS raw_amount_sold
    FROM sh.sales s
    JOIN sh.channels ch 
        ON s.channel_id = ch.channel_id
    JOIN sh.customers c 
        ON s.cust_id = c.cust_id
    GROUP BY 
        ch.channel_id,
        ch.channel_desc,
        c.cust_id,
        c.cust_last_name,
        c.cust_first_name
),
ranked_sales AS (
    SELECT 
        channel_id,
        channel_desc,
        cust_last_name,
        cust_first_name,
        raw_amount_sold,
        -- Partition by unique channel_id to get accurate channel total
        SUM(raw_amount_sold) OVER (PARTITION BY channel_id) AS channel_total_sales,
        -- Rank customers within each unique channel_id
        RANK() OVER (
            PARTITION BY channel_id 
            ORDER BY raw_amount_sold DESC
        ) AS sales_rank
    FROM customer_channel_sales
)
SELECT 
    channel_desc,
    cust_last_name,
    cust_first_name,
    TO_CHAR(raw_amount_sold, 'FM999999990.00') AS amount_sold,
    TO_CHAR((raw_amount_sold / channel_total_sales) * 100, 'FM990.0000') || ' %' AS sales_percentage
FROM ranked_sales
WHERE sales_rank <= 5
ORDER BY 
    channel_desc ASC, 
    raw_amount_sold DESC;

/*
channel_desc|cust_last_name|cust_first_name|amount_sold|sales_percentage|
------------+--------------+---------------+-----------+----------------+
Direct Sales|Grimshaw      |Sasha          |63496.17   |0.1097 %        |
Direct Sales|Alden         |Ramsay         |63388.19   |0.1095 %        |
Direct Sales|Underhill     |Royal          |60549.33   |0.1046 %        |
Direct Sales|Handsome      |Hester         |59739.43   |0.1032 %        |
Direct Sales|Rice          |Dora           |59097.59   |0.1021 %        |
Internet    |Crocker       |Roxanne        |30326.44   |0.2213 %        |
Internet    |Lehman        |Rose           |28854.49   |0.2105 %        |
Internet    |Bakerman      |Marvel         |27979.93   |0.2041 %        |
Internet    |Lavin         |Roderica       |26616.98   |0.1942 %        |
Internet    |Adams         |Ronald         |25241.64   |0.1842 %        |
Partners    |Valentino     |Yolanda        |41597.37   |0.1579 %        |
Partners    |Polk          |Mitchel        |40846.99   |0.1550 %        |
Partners    |Katz          |Lolita         |38517.61   |0.1462 %        |
Partners    |Rice          |Dora           |37346.53   |0.1418 %        |
Partners    |Eppling       |Tesia          |37096.78   |0.1408 %        |
Tele Sales  |Prabu         |Madison        |1211.93    |0.4368 %        |
Tele Sales  |Dowd          |Haley          |1211.93    |0.4368 %        |
Tele Sales  |Cackett       |Hankil         |1191.93    |0.4296 %        |
Tele Sales  |Zwolinsky     |Joshua         |1184.94    |0.4271 %        |
Tele Sales  |Cackett       |Dylan          |1184.94    |0.4271 %        |
*/

--Task 2
/*Create a query to retrieve data for a report that displays the total sales 
for all products in the Photo category in the Asian region for the year 2000. 
Calculate the overall report total and name it 'YEAR_SUM'
Display the sales amount with two decimal places
Display the result in descending order of 'YEAR_SUM'
For this report, consider exploring the use of the crosstab function. */


/*Why this approach was chosen:
 	 -tablefunc extension & crosstab(): PostgreSQL's crosstab(text source_sql, 
     text category_sql) is ideal for pivoting row-based quarterly data 
   	 into fixed columns. Using the two-parameter version of crosstab 
     ensures that even if a product has no sales in a given quarter, the values align to the 
     correct quarter columns rather than shifting left.
  	 -Filtering inside the source query: Filtering for prod_category = 'Photo', 
     country_region = 'Asia', and calendar_year = 2000 before pivoting keeps 
     the intermediate dataset small and fast.
	 -Calculating YEAR_SUM & Formatting: Because crosstab returns NULL for 
     missing quarters, COALESCE(q1, 0) + COALESCE(q2, 0) + COALESCE(q3, 0) + 
     COALESCE(q4, 0) accurately computes the annual total while allowing 
     individual quarterly columns to remain blank/NULL when no sales occurred, 
     matching the sample report.
*/

CREATE EXTENSION IF NOT EXISTS tablefunc;

SELECT 
    p.prod_name AS product_name,
    TO_CHAR(ct.q1, 'FM999999990.00') AS q1,
    TO_CHAR(ct.q2, 'FM999999990.00') AS q2,
    TO_CHAR(ct.q3, 'FM999999990.00') AS q3,
    TO_CHAR(ct.q4, 'FM999999990.00') AS q4,
    TO_CHAR(
        COALESCE(ct.q1, 0) + COALESCE(ct.q2, 0) + COALESCE(ct.q3, 0) + COALESCE(ct.q4, 0),
        'FM999999990.00'
    ) AS year_sum
FROM crosstab(
    $$
    SELECT 
        p.prod_id,
        t.calendar_quarter_number AS quarter,
        SUM(s.amount_sold)::numeric AS total_sales
    FROM sh.sales s
    JOIN sh.products p 
        ON s.prod_id = p.prod_id
    JOIN sh.customers c 
        ON s.cust_id = c.cust_id
    JOIN sh.countries co 
        ON c.country_id = co.country_id
    JOIN sh.times t 
        ON s.time_id = t.time_id
    WHERE p.prod_category = 'Photo'
      AND co.country_region = 'Asia'
      AND t.calendar_year = 2000
    GROUP BY 
        p.prod_id, 
        t.calendar_quarter_number
    ORDER BY 
        p.prod_id, 
        t.calendar_quarter_number
    $$,
    $$ VALUES (1), (2), (3), (4) $$
) AS ct (
    prod_id INTEGER,
    q1 NUMERIC,
    q2 NUMERIC,
    q3 NUMERIC,
    q4 NUMERIC
)
JOIN sh.products p 
    ON ct.prod_id = p.prod_id
ORDER BY 
    (COALESCE(ct.q1, 0) + COALESCE(ct.q2, 0) + COALESCE(ct.q3, 0) + COALESCE(ct.q4, 0)) DESC;

/*
product_name                          |q1      |q2      |q3      |q4      |year_sum |
--------------------------------------+--------+--------+--------+--------+---------+
5MP Telephoto Digital Camera          |59316.93|49263.98|66824.15|48023.23|223428.29|
Mini DV Camcorder with 3.5" Swivel LCD|38906.62|33616.55|31594.03|27518.43|131635.63|
128MB Memory Card                     |4612.78 |5676.00 |6132.89 |4306.62 |20728.29 |
S27273M Extended Use w/l Phone Batt.  |3738.45 |4626.90 |5325.66 |4250.84 |17941.85 |
256MB Memory Card                     |3674.92 |4767.09 |4047.26 |4048.31 |16537.58 |
Model K8822S Cordless Phone Battery   |3006.22 |3486.51 |3634.27 |2970.77 |13097.77 |
Model C9827B Cordless Phone Battery   |1842.12 |2095.61 |2760.21 |1997.94 |8695.88  |
Model K3822L Cordless Phone Battery   |1504.95 |2117.23 |2155.38 |1698.81 |7476.37  |
Model C93822D Wireless Phone Battery  |1689.30 |1994.39 |1839.96 |1676.60 |7200.25  |
64MB Memory Card                      |1589.58 |259.18  |        |        |1848.76  |
*/

/*Task 3
Create a query to generate a sales report for customers ranked in the top 300 based on total 
sales in the years 1998, 1999, and 2001. The report should be categorized based on sales channels, 
and separate calculations should be performed for each channel.
Retrieve customers who ranked among the top 300 in sales for the years 1998, 1999, and 2001
Categorize the customers based on their sales channels
Perform separate calculations for each sales channel
Include in the report only purchases made on the channel specified
Format the column so that total sales are displayed with two decimal places
*/

/*Why this approach was chosen:
	 -Yearly ranking per channel via RANK(): The requirement specifies retrieving 
     customers who ranked among the top 300 in sales for 1998, 1999, and 2001, 
     categorized and calculated separately per sales channel (including only 
     purchases made on each specific channel). Using RANK() OVER (PARTITION BY 
     channel_id, calendar_year ORDER BY SUM(amount_sold) DESC) evaluates each 
     channel-year combination independently without window frames.
     -Finding customers who qualified in ALL three years: Filtering for 
     yearly_rank <= 300 and then grouping by (channel_id, cust_id) with 
     HAVING COUNT(DISTINCT calendar_year) = 3 guarantees that only customers 
     who placed in the top 300 in 1998 AND 1999 AND 2001 on that specific 
     channel are kept.
  	 -Summing across the three years: Summing the yearly channel sales in that 
     same HAVING block directly yields each qualifying customer's total 
     sales across 1998, 1999, and 2001 for that channel without a second scan 
     of the sales table.
*/

WITH yearly_channel_ranks AS (
    SELECT 
        s.channel_id,
        s.cust_id,
        t.calendar_year,
        SUM(s.amount_sold) AS yearly_sales,
        RANK() OVER (
            PARTITION BY s.channel_id, t.calendar_year 
            ORDER BY SUM(s.amount_sold) DESC
        ) AS sales_rank
    FROM sh.sales s
    JOIN sh.times t 
        ON s.time_id = t.time_id
    WHERE t.calendar_year IN (1998, 1999, 2001)
    GROUP BY 
        s.channel_id, 
        s.cust_id, 
        t.calendar_year
),
qualified_customers AS (
    SELECT 
        channel_id,
        cust_id,
        SUM(yearly_sales) AS total_sales
    FROM yearly_channel_ranks
    WHERE sales_rank <= 300
    GROUP BY 
        channel_id, 
        cust_id
    -- Must be in the top 300 in all 3 target years for that channel
    HAVING COUNT(DISTINCT calendar_year) = 3
)
SELECT 
    ch.channel_desc,
    c.cust_id,
    c.cust_last_name,
    c.cust_first_name,
    TO_CHAR(qc.total_sales, 'FM999999990.00') AS amount_sold
FROM qualified_customers qc
JOIN sh.channels ch 
    ON qc.channel_id = ch.channel_id
JOIN sh.customers c 
    ON qc.cust_id = c.cust_id
ORDER BY 
    ch.channel_desc ASC, 
    qc.total_sales DESC;

/*
channel_desc|cust_id|cust_last_name|cust_first_name|amount_sold|
------------+-------+--------------+---------------+-----------+
Direct Sales|  25939|Kane          |Meredith       |45980.58   |
Internet    |  13983|Bakker        |Brady          |20437.22   |
Internet    |   3843|Wong          |Regan          |18432.17   |
Internet    |  10113|Jeffreys      |Ethan          |18164.95   |
Internet    |   4713|Smeed         |Randal         |17921.44   |
Internet    |   6555|Rill          |Rosanna        |17338.00   |
Internet    |  47174|Landolt       |Dina           |16156.83   |
Internet    |   9492|Hardy         |Baylen         |15790.00   |
Internet    |   8583|Jeffreys      |August         |14766.15   |
Internet    |   1203|Parkinson     |Gavin          |14593.66   |
Internet    |   3319|Welk          |Brandy         |12261.47   |
Internet    |   9701|Early         |Gilda          |12153.28   |
Partners    |  25939|Kane          |Meredith       |34705.24   |
*/


/*Task 4
Create a query to generate a sales report for January 2000, February 2000, and March 2000 
specifically for the Europe and Americas regions.
Display the result by months and by product category in alphabetical order.*/

/*Why this approach was chosen:
    -Conditional aggregation (FILTER / CASE) vs. crosstab: Because the target 
     columns ('Americas SALES' and 'Europe SALES') are a fixed, known pair of 
     regions, conditional aggregation using SUM(amount_sold) FILTER (WHERE ...) 
     is cleaner, standard ANSI SQL, and avoids extra extension dependencies 
     while preserving exact alphabetical ordering by month and category.
	-Formatting & Ordering: In the sample output, sales amounts are rounded 
     to whole integers with comma thousands separators ('FM999,999,990'). 
     Ordering by t.calendar_month_desc ASC, p.prod_category ASC guarantees 
     chronological month order ('2000-01', '2000-02', '2000-03') and 
     alphabetical product category order within each month.
*/

SELECT 
    t.calendar_month_desc,
    p.prod_category,
    TO_CHAR(
        SUM(s.amount_sold) FILTER (WHERE co.country_region = 'Americas'),
        'FM999,999,990'
    ) AS "Americas SALES",
    TO_CHAR(
        SUM(s.amount_sold) FILTER (WHERE co.country_region = 'Europe'),
        'FM999,999,990'
    ) AS "Europe SALES"
FROM sh.sales s
JOIN sh.times t 
    ON s.time_id = t.time_id
JOIN sh.products p 
    ON s.prod_id = p.prod_id
JOIN sh.customers c 
    ON s.cust_id = c.cust_id
JOIN sh.countries co 
    ON c.country_id = co.country_id
WHERE t.calendar_month_desc IN ('2000-01', '2000-02', '2000-03')
  AND co.country_region IN ('Americas', 'Europe')
GROUP BY 
    t.calendar_month_desc, 
    p.prod_category
ORDER BY 
    t.calendar_month_desc ASC, 
    p.prod_category ASC;

/*
calendar_month_desc|prod_category              |Americas SALES|Europe SALES|
-------------------+---------------------------+--------------+------------+
2000-01            |Electronics                |143,563       |83,253      |
2000-01            |Hardware                   |234,355       |138,095     |
2000-01            |Peripherals and Accessories|389,510       |193,649     |
2000-01            |Photo                      |161,929       |99,208      |
2000-01            |Software/Other             |184,635       |86,683      |
2000-02            |Electronics                |147,114       |69,554      |
2000-02            |Hardware                   |282,085       |155,943     |
2000-02            |Peripherals and Accessories|393,219       |173,961     |
2000-02            |Photo                      |208,524       |124,978     |
2000-02            |Software/Other             |191,309       |80,411      |
2000-03            |Electronics                |158,924       |89,409      |
2000-03            |Hardware                   |264,484       |98,950      |
2000-03            |Peripherals and Accessories|282,861       |136,546     |
2000-03            |Photo                      |206,368       |103,662     |
2000-03            |Software/Other             |198,048       |84,831      |
*/