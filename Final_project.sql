CREATE DATABASE Customers_transactions;
UPDATE customers SET Gender = NULL WHERE Gender = "";
UPDATE customers SET Age = NULL WHERE Age = "";
ALTER TABLE customers MODIFY Age INT NULL;

SELECT * FROM customers;

CREATE TABLE Transactions
(date_new DATE,
Id_check INT, 
ID_client INT,
Count_products DECIMAL(10, 3), 
Sum_payment DECIMAL(10, 2));

LOAD DATA INFILE "C:\\ProgramData\\MySQL\\MySQL Server 8.0\\Uploads\\TRANSACTIONS_final.csv"
INTO TABLE Transactions
FIELDS TERMINATED BY ","
LINES TERMINATED BY "\n"
IGNORE 1 ROWS;

SHOW VARIABLES LIKE "secure_file_priv";

SELECT * FROM Transactions;

# 1. Display a list of clients with a continuous history for a year, every month on a regular basis for the specified annual period (01.06.2015 - 01.06.2016).

CREATE TEMPORARY TABLE loyal_clients AS
SELECT ID_client
FROM Transactions
WHERE date_new >= "2015-06-01"
AND date_new < "2016-06-01"
GROUP BY ID_client
HAVING COUNT(DISTINCT DATE_FORMAT(date_new,"%Y-%m")) = 12;

SELECT * FROM loyal_clients;

# 2. Display the average receipt for that period, average purchase amount per month, and the total number of transactions per client during the period.

SELECT
t.ID_client,
AVG(t.check_sum) AS avg_check,
SUM(t.check_sum)/12 AS avg_monthly_spend,
COUNT(*) AS total_operations

FROM (
    SELECT
        Id_check,
        ID_client,
        SUM(Sum_payment) AS check_sum
    FROM Transactions
    GROUP BY Id_check, ID_client
) t

JOIN loyal_clients lc
ON t.ID_client = lc.ID_client

GROUP BY t.ID_client;

# 3. Display the average receipt amount per month.

DROP TEMPORARY TABLE checks;
CREATE TEMPORARY TABLE checks AS
SELECT
    Id_check,
    ID_client,
    DATE(date_new) AS check_date,
    SUM(Sum_payment) AS check_sum
FROM Transactions
GROUP BY Id_check, ID_client, DATE(date_new);

SELECT
DATE_FORMAT(check_date,"%Y-%m") AS month,
AVG(check_sum) AS avg_check_month
FROM checks
GROUP BY month
ORDER BY month;

# 4. The average number of transactions per month. 

SELECT
DATE_FORMAT(check_date,"%Y-%m") AS month,
COUNT(*) AS operations_per_month
FROM checks
GROUP BY month
ORDER BY month;

# 5. The average number of clients who performed transactions. 

SELECT
DATE_FORMAT(check_date,"%Y-%m") AS month,
COUNT(DISTINCT ID_client) AS active_clients
FROM checks
GROUP BY month
ORDER BY month;

# 6. Share of the total number of transactions for the year and the share of the total transaction amount per month. 
# Operations share:

SET @total_operations = (SELECT COUNT(*) FROM checks);
SET @total_revenue = (SELECT SUM(check_sum) FROM checks);

SELECT
    DATE_FORMAT(check_date,"%Y-%m") AS month,
    (COUNT(*) / @total_operations) * 100 AS operations_share
FROM checks
GROUP BY month
ORDER BY month;

# Revenue share:

SELECT
    DATE_FORMAT(check_date,"%Y-%m") AS month,
    (SUM(check_sum) / @total_revenue) * 100 AS revenue_share
FROM checks
GROUP BY month
ORDER BY month;

# 7. Display the M/F/NA ratio in % for each month with their share of expenses. 

SELECT
    DATE_FORMAT(ch.check_date,"%Y-%m") AS month,
    COALESCE(c.Gender,"NA") AS gender,
    COUNT(*) AS operations,
    SUM(ch.check_sum) AS total_spend,
    (COUNT(*) / SUM(COUNT(*)) OVER(PARTITION BY DATE_FORMAT(ch.check_date,"%Y-%m"))) * 100 AS gender_share_percent,
    (SUM(ch.check_sum) / SUM(SUM(ch.check_sum)) OVER(PARTITION BY DATE_FORMAT(ch.check_date,"%Y-%m"))) * 100 AS spend_share_percent
FROM checks ch
LEFT JOIN customers c
ON ch.ID_client = c.Id_client
GROUP BY month, gender
ORDER BY month, gender;

# 8. Client age groups in 10-year increments, including separate sections for clients who do not have this information, 
# with parameters for the amount and number of transactions for the entire period, and quarterly averages and % values. 

SELECT
    CASE
        WHEN c.Age IS NULL THEN "NA"
        WHEN c.Age < 10 THEN "0-9"
        WHEN c.Age BETWEEN 10 AND 19 THEN "10-19"
        WHEN c.Age BETWEEN 20 AND 29 THEN "20-29"
        WHEN c.Age BETWEEN 30 AND 39 THEN "30-39"
        WHEN c.Age BETWEEN 40 AND 49 THEN "40-49"
        WHEN c.Age BETWEEN 50 AND 59 THEN "50-59"
        ELSE "60+"
    END AS age_group,
    COUNT(*) AS operations,
    SUM(ch.check_sum) AS total_sum,
    (COUNT(*) / SUM(COUNT(*)) OVER()) * 100 AS operations_percent,
    (SUM(ch.check_sum) / SUM(SUM(ch.check_sum)) OVER()) * 100 AS revenue_percent
FROM checks ch
LEFT JOIN customers c ON ch.ID_client = c.Id_client
GROUP BY age_group
ORDER BY age_group;

# Quarter:

SELECT
    YEAR(ch.check_date) AS year,
    QUARTER(ch.check_date) AS quarter,
    CASE
        WHEN c.Age IS NULL THEN "NA"
        WHEN c.Age < 10 THEN "0-9"
        WHEN c.Age BETWEEN 10 AND 19 THEN "10-19"
        WHEN c.Age BETWEEN 20 AND 29 THEN "20-29"
        WHEN c.Age BETWEEN 30 AND 39 THEN "30-39"
        WHEN c.Age BETWEEN 40 AND 49 THEN "40-49"
        WHEN c.Age BETWEEN 50 AND 59 THEN "50-59"
        ELSE "60+"
    END AS age_group,
    AVG(ch.check_sum) AS avg_check,
    COUNT(*) AS operations,
    SUM(ch.check_sum) AS total_sum,
    (COUNT(*) / SUM(COUNT(*)) OVER(PARTITION BY YEAR(ch.check_date), QUARTER(ch.check_date))) * 100 AS operations_percent,
    (SUM(ch.check_sum) / SUM(SUM(ch.check_sum)) OVER(PARTITION BY YEAR(ch.check_date), QUARTER(ch.check_date))) * 100 AS revenue_percent
FROM checks ch
LEFT JOIN customers c ON ch.ID_client = c.Id_client
GROUP BY year, quarter, age_group
ORDER BY year, quarter, age_group;