USE lending_club;

CREATE OR REPLACE VIEW matured_loan AS
SELECT *,
CASE WHEN status_group='Charged Off' THEN 1 ELSE 0 END AS defaulted
FROM loans
WHERE status_group IN ('Fully Paid','Charged Off')
AND ((term=36 AND issue_year<=2015) OR (term=60 AND issue_year<=2013));

SELECT COUNT(*) FROM matured_loan;

-- Q1: Where did the lender's money go, and how risky was each grade?
SELECT grade,
COUNT(*) AS Number_of_loans,
SUM(loan_amnt) AS Loan_money_given,
ROUND((COUNT(*)/(SELECT COUNT(*) FROM matured_loan))*100,2) AS loan_share_pct,
ROUND(AVG(loan_amnt),0) AS avg_loan_amount,
ROUND(AVG(defaulted) * 100, 2) AS default_rate_pct
FROM matured_loan
GROUP BY grade
ORDER BY grade;

-- Result : Grades A to C make up about 80% of matured loans. F and G are under 2%
-- but the average loan of A is smaller than G  
-- this means that when a grade G borrower stops paying, the lender can lose more money on that one loan. Grade G borrowers also fail to repay more often, so the lender should be careful about giving them big loans

-- ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

-- Q2: Which loan purposes have a higher default rate than the overall default rate?
USE lending_club;

WITH overall AS (
    SELECT AVG(defaulted)*100 AS overall_average
    FROM matured_loan
)
SELECT purpose,
       COUNT(*) AS number_of_loans,
       ROUND(AVG(defaulted)*100, 2) AS default_rate,
       (SELECT ROUND(overall_average, 2) FROM overall) AS overall_average
FROM matured_loan
GROUP BY purpose
HAVING COUNT(*) >= 1000
   AND AVG(defaulted)*100 > (SELECT overall_average FROM overall)
ORDER BY AVG(defaulted) DESC;

-- Result:Small business loans are the riskiest, with a 24.77% default rate against the overall 14.87%, so the lender should check these applications more strictly.
-- Debt consolidation is only slightly above average 15.65%, but it has by far the most loans 387,026 , so even a small improvement there can prevent many defaults.alter

-- ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

-- Q3: For each grade and loan term (36 or 60 months), how many loans failed, and how much did the lender gain on every $100 lent?
SELECT grade,
term,
COUNT(*) AS No_of_loans,
ROUND(AVG(defaulted)*100,2) AS default_rate,
SUM(defaulted) AS Charged_off_loans,
ROUND((SUM(net_gain)/SUM(loan_amnt))*100,2) AS lender_gain
FROM matured_loan
GROUP BY grade , term
ORDER BY grade ,term;

-- Result: No grade lost money before the lender's extra cost , but the lender was not rewarded for taking more risk. On 36 month loans, grade B gave the highest gain $8.83 per $100. From B to G, the default rate rose from 11.21% to 38.80%, while the gain fell to $1.94. 60- month loans show higher gains, but they are older loans and the money is lent for longer, so the two terms should not be compared directly.

-- On 36 months loans, how much gain per $100 is left in each grade if the lender's cost of money is $2, $4 or $6 per $100?

WITH grade_gain AS(
SELECT grade,
ROUND((SUM(net_gain)/SUM(loan_amnt))*100,2) AS gain
FROM matured_loan
WHERE term=36
GROUP BY grade)

SELECT grade,
gain ,
ROUND(gain -2,2) AS left_at_cost_2,
ROUND(gain -4,2) AS left_at_cost_4,
ROUND(gain -6,2) AS  left_at_cost_6
FROM grade_gain
ORDER BY grade;

-- Result: Grades A to D stay profitable even when the lender's cost of money is $6 per $100 and grade B keeps the most $2.83. Grade G loses money even at $2. At $6, grades E, F and G all lose money, with E just below zero.
-- So the lender should be most careful with F and G, and watch E when money becomes expensive. 
-- the $2,$4 and $6 costs are assumed values, because the data has no funding cost.


-- ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

-- Q4: When a loan fails, how much of the lost money does the lender get back in each grade?
SELECT grade,
COUNT(*) as number_of_failed_loans,
ROUND((SUM(loan_amnt)-SUM(total_rec_prncp)),2) AS Unpaid_amount,
ROUND((SUM(recoveries)-SUM(collection_recovery_fee)),2) AS Money_recovered,
ROUND((SUM(recoveries)-SUM(collection_recovery_fee))/(SUM(loan_amnt)-SUM(total_rec_prncp))*100,2) AS recovery_pct
FROM matured_loan
WHERE defaulted=1
GROUP BY grade
ORDER BY grade;

-- Result: When a loan fails, the lender gets back only about 11% of the unpaid money and this is almost the same in every grade. So about $89 of every $100 is lost.
-- Grade C has the most failed loans and the biggest unpaid amount because it has many loans, not because it is the riskiest grade. So it is better to choose borrowers carefully at the start than to depend on recovery later.

-- -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

-- Q5: If we add up the final losses grade by grade, from the biggest loss to the smallest, how many grades make up most of total loss?
WITH grade_loss AS (
SELECT grade,
COUNT(*) AS number_of_loans,
SUM(loss) AS total_loss
FROM matured_loan
GROUP BY grade
)
SELECT grade,
ROUND(total_loss,2) AS total_loss,
ROUND(number_of_loans / SUM(number_of_loans) OVER() * 100,2) AS loan_share_pct,
ROUND(total_loss / SUM(total_loss) OVER() * 100,2) AS loss_share_pct,
ROUND(SUM(total_loss) OVER(ORDER BY total_loss DESC ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW),2) AS running_total,
ROUND(SUM(total_loss) OVER(ORDER BY total_loss DESC ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) / SUM(total_loss) OVER() * 100,2) AS running_pct
FROM grade_loss
ORDER BY grade_loss.total_loss DESC;

-- Result: Grades C, D and B together make up 74% of the total loss.
-- But the reason is different for each grade.
-- B has a big loss mainly because it has the most loans: 32.56% of loans, but only 21.35% of the loss.
-- D has a big loss because its loans are riskier: only 12.88% of loans, but 21.76% of the loss.
-- F and G are the riskiest grades, but they cause only about 7% of the loss, because they have few loans.
-- B, C and D still made money before the lender's extra costs (see Q3), so the lender should not stop lending to them.
-- It should check grade D borrowers more carefully, because a small improvement there can save a lot.

-- --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
-- Q6: In each grade, which 3 states have the highest default rate?
-- (only states with at least 100 matured loans in that grade)
WITH grade_state AS (
SELECT grade,
addr_state,
COUNT(*) AS number_of_loans,
ROUND(AVG(defaulted)*100,2) AS default_rate,
DENSE_RANK() OVER(PARTITION BY grade ORDER BY AVG(defaulted) DESC) AS Rank_inside
FROM matured_loan
GROUP BY grade, addr_state
HAVING COUNT(*) >= 100
)
SELECT grade,
addr_state,
number_of_loans,
default_rate,
Rank_inside
FROM grade_state
WHERE Rank_inside <= 3
ORDER BY grade, Rank_inside;

-- Result: Mississippi (MS) is in the top 3 for three grades: B (15.44%), C (22.04%) and E (34.71%).
-- In each of them, its default rate is above the grade average (see Q1),
-- so borrowers with the same grade failed more often there.
-- B and C are still profitable overall (see Q3), so the lender should not stop lending in Mississippi.
-- It should check these borrowers more carefully, especially in grade E, where the profit is thin.
-- Some groups are small (for example, NE in grade A has 149 loans), so treat this as a warning sign, not proof.

-- ------------------------------------------------------------

-- Q7: In each grade, did loans get riskier from one year to the next?
-- (only 36-month matured loans, so every year is compared on the same type of loan)
WITH riskier_loan AS (
SELECT grade,
issue_year,
COUNT(*) AS number_of_loans,
ROUND(AVG(defaulted)*100,2) AS default_rate_this_year
FROM matured_loan
WHERE term = 36
GROUP BY grade, issue_year
)
SELECT grade,
issue_year,
number_of_loans,
default_rate_this_year,
LAG(default_rate_this_year) OVER(PARTITION BY grade ORDER BY issue_year) AS default_rate_last_year,
ROUND(default_rate_this_year - LAG(default_rate_this_year) OVER(PARTITION BY grade ORDER BY issue_year),2) AS change_in_rate
FROM riskier_loan
ORDER BY grade, issue_year;

-- Result: From 2013 to 2015, the default rate went up in every grade, two years in a row.
-- The weaker the grade, the bigger the rise: A went from 4.56% to 5.42%, C from 15.30% to 19.44% and F from 26.81% to 42.40%. (G is left out here because it had only 15 loans in 2013.)
-- Lending also grew fast: grade C went from 24,693 loans to 77,423.
-- So the same grade meant more risk in 2015 than in 2013.
-- The lender should check its grades every year, and raise the interest rate or tighten the rules when a grade gets riskier, starting with E and F.
-- Note: 2007 to 2009 had few loans, so their big changes are not reliable.

-- ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

-- Q8: What if the lender had not given the risky E loans, and lent the same money to grade B instead?
WITH risky_e AS (
SELECT SUM(loan_amnt) AS money_lent,
SUM(net_gain) AS actual_gain
FROM matured_loan
WHERE grade='E' AND term=36 AND dti>=20),
grade_b AS(
SELECT SUM(net_gain)/SUM(loan_amnt) AS b_rate
FROM matured_loan
WHERE grade='B' AND term=36)
SELECT ROUND(money_lent,2) AS money_lent_to_risky_e,
ROUND(actual_gain,2) AS actual_gain,
ROUND(money_lent*b_rate,2) AS gain_at_b_rate,
ROUND(money_lent*b_rate-actual_gain,2) AS extra_gain
FROM risky_e
CROSS JOIN grade_b;

-- Result: The lender gave $120.1 million to risky E loans and gained only $4.1 million.
-- At grade B's gain rate , the same money would have gained $10.6 million, which is $6.5 million more.
-- So the lender should give fewer E loans to borrowers with a debt-to-income (DTI) ratio of 20 or more, or charge them a higher rate.
-- Note: This assumes there were enough extra grade B borrowers of the same quality.
-- It is before funding and running costs.

-- ---------------------------------------------------------------------------------------------------------------------------------------------

-- Q9:After the lender's extra cost, how much does each grade make on every $100, for each loan term?
-- I have assumed extra cost $6 per $100 for 3-year loans and $10 for 5-year loans, which is $2 a year

DROP TABLE IF EXISTS extra_cost;

CREATE TABLE extra_cost(
term INT PRIMARY KEY,
cost_per_100 DECIMAL(5,2)
);

INSERT INTO extra_cost(term,cost_per_100)
VALUES (36,6),(60,10);

SELECT * FROM extra_cost;

WITH grade_gain AS (
SELECT grade,
term,
SUM(net_gain)/SUM(loan_amnt)*100 AS gain
FROM matured_loan
GROUP BY grade, term
)
SELECT t1.grade,
t1.term,
ROUND(t1.gain,2) AS gain,
t2.cost_per_100,
ROUND(t1.gain-t2.cost_per_100,2) AS gain_after_cost
FROM grade_gain AS t1
JOIN extra_cost AS t2
ON t1.term=t2.term
ORDER BY t1.term, t1.grade;

-- Result: what each grade makes on every $100 after the extra cost, and what the lender should do.
-- (default rates are from Q3)
--
-- 3-YEAR LOANS (extra cost $6)
-- A: Approve. Makes $1.13, default rate 5%
-- B: Approve first. Makes $2.83, default rate 11%
-- C: Approve. Makes $2.41, default rate 18%
-- D: Approve with care. Makes $1.72, default rate 23%
-- E: Approve only if DTI (debt-to-income ratio) is below 20. Overall loses $0.09, default rate 29%
-- F: Refuse or charge more. Loses $1.61, default rate 33%
-- G: Refuse or charge more. Loses $4.06, default rate 39%
--
-- 5-YEAR LOANS (extra cost $10)
-- A: Charge more. Loses $0.62, default rate 8%
-- B: Approve. Makes $4.06, default rate 16%
-- C: Approve first. Makes $8.40, default rate 22%
-- D: Approve with care. Makes $7.86, default rate 27%
-- E: Approve with care. Makes $9.13, default rate 31%
-- F: Lend less. Makes $8.15, default rate 36%
-- G: Lend less. Makes $8.45, default rate 37%
--
-- Why C first and not E on 5-year loans? E makes only $0.73 more, but 31% of its loans fail, against 22% for C.
-- Note: The $6 and $10 costs are assumed ($2 a year), because the dataset has no cost column.
