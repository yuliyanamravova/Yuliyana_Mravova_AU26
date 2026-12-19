-- TASK 1
/*Create a query for analyzing the annual sales data for the years 1999 to 2001, focusing on different sales channels and regions: 'Americas,' 'Asia,' and 'Europe.' 
The resulting report should contain the following columns:
	AMOUNT_SOLD: This column should show the total sales amount for each sales channel
	% BY CHANNELS: In this column, we should display the percentage of total sales for each channel (e.g. 100% - total sales for Americas in 1999, 63.64% - percentage of sales for the channel “Direct Sales”)
	% PREVIOUS PERIOD: This column should display the same percentage values as in the '% BY CHANNELS' column but for the previous year
	% DIFF: This column should show the difference between the '% BY CHANNELS' and '% PREVIOUS PERIOD' columns, indicating the change in sales percentage from the previous year.
	The final result should be sorted in ascending order based on three criteria: first by 'country_region,' then by 'calendar_year,' and finally by 'channel_desc'
*/


WITH sales_by_channel AS (
    SELECT
        co.country_region,
        t.calendar_year,
        ch.channel_desc,
        SUM(s.amount_sold) AS amount_sold
    FROM sh.sales s
    JOIN sh.times t ON s.time_id = t.time_id
    JOIN sh.customers cu ON s.cust_id = cu.cust_id
    JOIN sh.countries co ON cu.country_id = co.country_id
    JOIN sh.channels ch ON s.channel_id = ch.channel_id
    WHERE t.calendar_year BETWEEN 1998 AND 2001
      AND co.country_region IN ('Americas', 'Asia', 'Europe')
    GROUP BY
        co.country_region,
        t.calendar_year,
        ch.channel_desc
),
channel_pct AS (
    SELECT
        country_region,
        calendar_year,
        channel_desc,
        amount_sold,
        -- Calculate the share of each channel in the total sales for that region and year
        ROUND(
            (amount_sold / SUM(amount_sold) OVER (PARTITION BY country_region, calendar_year)) * 100,
            2
        ) AS pct_by_channels
    FROM sales_by_channel
),
with_previous_period AS (
    SELECT
        country_region,
        calendar_year,
        channel_desc,
        amount_sold,
        pct_by_channels,
        -- Get the percentage from the previous year for the same region and channel
        LAG(pct_by_channels) OVER (
            PARTITION BY country_region, channel_desc
            ORDER BY calendar_year
        ) AS pct_prev_period
    FROM channel_pct
)
SELECT
    country_region,
    calendar_year,
    channel_desc,
    TO_CHAR(amount_sold, 'FM999,999,999') || ' $' AS amount_sold,
    TO_CHAR(pct_by_channels, 'FM999,990.00') || ' %' AS "% BY CHANNELS",
    TO_CHAR(pct_prev_period, 'FM999,990.00') || ' %' AS "% PREVIOUS PERIOD",
    TO_CHAR(pct_by_channels - pct_prev_period, 'FM999,990.00') || ' %' AS "% DIFF"
FROM with_previous_period
WHERE calendar_year BETWEEN 1999 AND 2001
ORDER BY
    country_region ASC,
    calendar_year ASC,
    channel_desc ASC;


-- TASK 2
/*You need to create a query that meets the following requirements:
	Generate a sales report for the 49th, 50th, and 51st weeks of 1999.
	Include a column named CUM_SUM to display the amounts accumulated during each week.
	Include a column named CENTERED_3_DAY_AVG to show the average sales for the previous, current, and following days using a centered moving average.
		For Monday, calculate the average sales based on the weekend sales (Saturday and Sunday) as well as Monday and Tuesday.
		For Friday, calculate the average sales on Thursday, Friday, and the weekend.
Ensure that your calculations are accurate for the beginning of week 49 and the end of week 51.
*/

WITH daily_sales AS (
    SELECT
        t.calendar_week_number,
        t.time_id,
        TO_CHAR(t.time_id, 'FMDay') AS day_name,
        SUM(s.amount_sold) AS sales
    FROM sh.sales s
    JOIN sh.times t ON s.time_id = t.time_id
    WHERE t.calendar_year = 1999
      AND t.calendar_week_number BETWEEN 48 AND 52
    GROUP BY
        t.calendar_week_number,
        t.time_id,
        TO_CHAR(t.time_id, 'FMDay')
),
sales_calculations AS (
    SELECT
        calendar_week_number,
        time_id,
        day_name,
        sales,
        -- Cumulative sum of sales inside each calendar week
        SUM(sales) OVER (
            PARTITION BY calendar_week_number
            ORDER BY time_id
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS cum_sum,
        -- Centered moving average with special rules for Monday and Friday
        CASE
            -- For Monday: average of Saturday, Sunday, Monday, and Tuesday (2 days before + current + 1 day after)
            WHEN TRIM(day_name) = 'Monday' THEN
                ROUND(
                    AVG(sales) OVER (
                        ORDER BY time_id
                        ROWS BETWEEN 2 PRECEDING AND 1 FOLLOWING
                    ),
                    2
                )
            -- For Friday: average of Thursday, Friday, Saturday, and Sunday (1 day before + current + 2 days after)
            WHEN TRIM(day_name) = 'Friday' THEN
                ROUND(
                    AVG(sales) OVER (
                        ORDER BY time_id
                        ROWS BETWEEN 1 PRECEDING AND 2 FOLLOWING
                    ),
                    2
                )
            -- For all other days: standard 3-day centered average
            ELSE
                ROUND(
                    AVG(sales) OVER (
                        ORDER BY time_id
                        ROWS BETWEEN 1 PRECEDING AND 1 FOLLOWING
                    ),
                    2
                )
        END AS centered_3_day_avg
    FROM daily_sales
)
SELECT
    calendar_week_number,
    time_id,
    day_name,
    ROUND(sales, 2) AS sales,
    ROUND(cum_sum, 2) AS cum_sum,
    centered_3_day_avg
FROM sales_calculations
WHERE calendar_week_number IN (49, 50, 51)
ORDER BY time_id ASC;


-- TASK 3
/*
Please provide 3 instances of utilizing window functions that include a frame clause, using RANGE, ROWS, and GROUPS modes. 
Additionally, explain the reason for choosing a specific frame type for each example. 
This can be presented as a single query or as three distinct queries.
*/


-- Example 1: ROWS mode
-- Calculate a 3-day rolling average of sales per channel in January 2000.
-- I chose ROWS because I want to include a fixed physical number of rows
-- (the previous row, the current row, and the next row), regardless of date gaps.

WITH daily_channel_sales AS (
    SELECT
        ch.channel_desc,
        t.time_id,
        SUM(s.amount_sold) AS daily_sales
    FROM sh.sales s
    JOIN sh.times t ON s.time_id = t.time_id
    JOIN sh.channels ch ON s.channel_id = ch.channel_id
    WHERE t.calendar_year = 2000
      AND t.calendar_month_number = 1
    GROUP BY ch.channel_desc, t.time_id
)
SELECT
    channel_desc,
    time_id,
    daily_sales,
    ROUND(
        AVG(daily_sales) OVER (
            PARTITION BY channel_desc
            ORDER BY time_id
            ROWS BETWEEN 1 PRECEDING AND 1 FOLLOWING
        ),
        2
    ) AS avg_3_rows
FROM daily_channel_sales
ORDER BY channel_desc, time_id;


-- Example 2: RANGE mode
-- Calculate total sales within a 7-day calendar window around each date.
-- I chose RANGE because it works with logical value intervals (dates).
-- If some dates are missing from the table, RANGE still looks strictly at the
-- previous 3 days and next 3 days on the calendar, instead of counting rows.

WITH daily_total_sales AS (
    SELECT
        t.time_id,
        SUM(s.amount_sold) AS daily_sales
    FROM sh.sales s
    JOIN sh.times t ON s.time_id = t.time_id
    WHERE t.calendar_year = 2000
      AND t.calendar_month_number = 1
    GROUP BY t.time_id
)
SELECT
    time_id,
    daily_sales,
    SUM(daily_sales) OVER (
        ORDER BY time_id
        RANGE BETWEEN INTERVAL '3 days' PRECEDING AND INTERVAL '3 days' FOLLOWING
    ) AS sales_7_day_range
FROM daily_total_sales
ORDER BY time_id;


-- Example 3: GROUPS mode
-- Calculate a running total of sales by calendar week number in Q1 2000.
-- I chose GROUPS because multiple rows can have the same week number
-- (ties). GROUPS treats all rows with the same ORDER BY value as one peer group,
-- so we can easily sum the previous week group and the current week group together.


WITH weekly_channel_sales AS (
    SELECT
        t.calendar_week_number,
        ch.channel_desc,
        SUM(s.amount_sold) AS weekly_sales
    FROM sh.sales s
    JOIN sh.times t ON s.time_id = t.time_id
    JOIN sh.channels ch ON s.channel_id = ch.channel_id
    WHERE t.calendar_year = 2000
      AND t.calendar_quarter_number = 1
    GROUP BY t.calendar_week_number, ch.channel_desc
)
SELECT
    calendar_week_number,
    channel_desc,
    weekly_sales,
    SUM(weekly_sales) OVER (
        ORDER BY calendar_week_number
        GROUPS BETWEEN 1 PRECEDING AND CURRENT ROW
    ) AS prev_and_curr_week_total
FROM weekly_channel_sales
ORDER BY calendar_week_number, channel_desc;
