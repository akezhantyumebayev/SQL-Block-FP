CREATE DATABASE Customer_tranactions;
UPDATE customer SET Gender = NULL WHERE Gender = '';
UPDATE customer SET Age = NULL WHERE Age = '';
ALTER TABLE customer MODIFY Age INT NULL;

SELECT * FROM customer;

CREATE TABLE Transactions
(date_new DATE,
Id_check INT,
ID_client INT,
Count_products DECIMAL(10,3),
Sum_payment DECIMAL(10,2));

SHOW VARIABLES LIKE 'secure_file_priv';

LOAD DATA INFILE "C:\\ProgramData\\MySQL\\MySQL Server 8.0\\Uploads\\transactions.csv"
INTO TABLE Transactions
FIELDS TERMINATED BY ','
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

SELECT * FROM transactions;

# 1. Список клиентов с непрерывной историей за год, то есть каждый месяц на регулярной основе без пропусков за указанный годовой период, средний чек за период с 01.06.2015 по 01.06.2016, 
# средняя сумма покупок за месяц, количество всех операций по клиенту за период
SELECT ID_client,
COUNT(Id_check) AS total_operations,
SUM(Sum_payment) / COUNT(Id_check) AS avg_check,
SUM(Sum_payment) / 12 AS avg_monthly_spent
FROM transactions
WHERE date_new BETWEEN '2015-06-01' AND '2016-06-01'
GROUP BY ID_client
HAVING COUNT(DISTINCT DATE_FORMAT(date_new, '%Y-%m')) = 12;

# 2. Информация в разрезе месяцев:
	# a) средняя сумма чека в месяц, b) среднее количество операций в месяц, c) среднее количество клиентов, которые совершали операции
SELECT DATE_FORMAT(date_new, '%Y-%m') AS month,
AVG(Sum_payment) AS avg_check_month,
COUNT(Id_check) / COUNT(DISTINCT ID_client) AS avg_ops_per_client,
COUNT(DISTINCT ID_client) AS unique_clients
FROM transactions
WHERE date_new BETWEEN '2015-06-01' AND '2016-06-01'
GROUP BY month;

	# d) долю от общего количества операций за год и долю в месяц от общей суммы операций
SELECT DATE_FORMAT(t.date_new, '%Y-%m') AS month,
COUNT(t.Id_check) / total.total_ops AS share_of_ops,
SUM(t.Sum_payment) / total.total_sum AS share_of_sum
FROM transactions t
JOIN (
    SELECT COUNT(*) AS total_ops, SUM(Sum_payment) AS total_sum 
    FROM transactions 
    WHERE date_new BETWEEN '2015-06-01' AND '2016-06-01'
) total 
WHERE t.date_new BETWEEN '2015-06-01' AND '2016-06-01'
GROUP BY month, total.total_ops, total.total_sum;
    
    # e) вывести % соотношение M/F/NA в каждом месяце с их долей затрат
SELECT DATE_FORMAT(t.date_new, '%Y-%m') AS month, c.Gender,
COUNT(DISTINCT t.ID_client) * 100.0 / SUM(COUNT(DISTINCT t.ID_client)) OVER(PARTITION BY DATE_FORMAT(t.date_new, '%Y-%m')) AS pct_clients,
SUM(t.Sum_payment) * 100.0 / SUM(SUM(t.Sum_payment)) OVER(PARTITION BY DATE_FORMAT(t.date_new, '%Y-%m')) AS pct_spent
FROM transactions t
LEFT JOIN customer c 
ON t.ID_client = c.ID_client
WHERE t.date_new BETWEEN '2015-06-01' AND '2016-06-01'
GROUP BY month, c.Gender;

# 3. Возрастные группы клиентов с шагом 10 лет и отдельно клиентов, у которых нет данной информации, с параметрами сумма и количество операций за весь период, 
# и поквартально - средние показатели и %.
	WITH age_groups AS (
    SELECT t.*,
        CASE 
            WHEN c.Age IS NULL THEN 'No Data'
            ELSE CONCAT(FLOOR(c.Age / 10) * 10, '-', FLOOR(c.Age / 10) * 10 + 9)
        END as age_range
    FROM transactions t
    LEFT JOIN customer c ON t.Id_client = c.Id_client
    WHERE t.date_new BETWEEN '2015-06-01' AND '2016-06-01'
),
total_metrics AS (
    SELECT SUM(Sum_payment) as grand_total_sum, COUNT(Id_check) as grand_total_ops FROM age_groups
)
SELECT a.age_range,
QUARTER(a.date_new) as quarter,
YEAR(a.date_new) as year,
SUM(a.Sum_payment) as sum_per_period,
COUNT(a.Id_check) as ops_per_period,
AVG(a.Sum_payment) as avg_check,
SUM(a.Sum_payment) / (SELECT grand_total_sum FROM total_metrics) * 100 as sum_share_total_pct
FROM age_groups a
GROUP BY age_range, year, quarter
ORDER BY age_range, year, quarter;
