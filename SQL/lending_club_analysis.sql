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
ROUND((COUNT(*)/(SELECT COUNT(*) FROM matured_loan)),2)*100 AS loan_share_pct,
ROUND(AVG(loan_amnt),0) AS avg_loan_amount,
ROUND(AVG(defaulted) * 100, 2) AS default_rate_pct
FROM matured_loan
GROUP BY grade
ORDER BY grade;

-- Result : Grades A to C make up about 80% of matured loans. F and G are under 2%
-- but their average loan of A is smaller then G  
-- this means that when a grade G borrower stops playing, the lender can lose more money on that one loan. Grade G borrowers also fail to repay more often, so the lender should be careful about giving them big loans

-- ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

-- Q2: Which Loan purpose have a higher default rate than the overall default rate?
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

-- Result:Small buisness loans are the riskiest, with a 24.77% default rate against the overall 14.87%, so the lender should check these applications more strictly.
-- Debt consolidation is only slightly above average 15.65%, but it has by far the most loans 3,87,026 , so even a small improvement there can prevent many defaults.alter

-- ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

-- Q3: For each grade and loan term (36 or 60 months), how many loans failed, and how much did the lendeer gain on every $100 lent?
SELECT grade,
term,
COUNT(*) AS No_of_loans,
ROUND(AVG(defaulted)*100,2) AS default_rate,
SUM(defaulted) AS Charged_off_loans,
ROUND((SUM(net_gain)/SUM(loan_amnt))*100,2) AS lender_gain
FROM matured_loan
GROUP BY grade , term
ORDER BY grade ,term;

-- Result: No grade lost money , but the lender was not rewarded for taking more risk. On 36 month loans, grade B gave the highest gain $8.83 per $100. From B to G, the default rate rose from 11.21% to 38.80%, while the gain fell to $1.94. 60- month loans show gigher gains, but they are older loans and the money is lent for longer, so the two terms should not be compared directly.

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

-- Result: Grades A to D stay profitable even when the lender's cost of money is %6 per $100 and grade B keeps the most $2.83. Grade G loses maney even at $2. At $6, grades E, F and G all lose money, with E just below zero.
-- So the lender should be most careful with F and G, and watch E when money becomes expensive. 
-- the $2,$4 and $6 costs are assumed values, because the data has no funding cost.alter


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
-- Grade C has the most failed loans and the biggest unpaid amount because it has many loans not because it is the riskiest grade. So it is better to choose borrowers carefully at the start then to deepend on recovery later.

-- -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

-- Q5: If we add up the final losses grade by grade, from the biggest loss to the smallest, how many grades make up most of total loss?
WITH grade_loss AS(
SELECT grade,
ROUND(SUM(loan_amnt)-SUM(total_rec_prncp)-SUM(recoveries)+SUM(collection_recovery_fee),2) AS total_loss
FROM matured_loan 
WHERE defaulted=1
GROUP BY grade)

SELECT grade,
total_loss,
ROUND(SUM(total_loss) OVER(ORDER BY total_loss DESC ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW),2) AS running_total,
ROUND(((SUM(total_loss) OVER(ORDER BY total_loss DESC ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW))/(SUM(total_loss) OVER()))*100,2) AS running_pct
FROM grade_loss
ORDER BY total_loss DESC;


-- Result: Grades C,D and B together make up 74% of the total loss.
-- F and G are the riskiest grades, but they cause only 7% of it.
-- C,D and B lost the most because they have many more loans, not because they are the riskiest. 
-- These grades are still profitable , so the lender should not stop lending to them.alter
-- It should check these borrowers more carefully, because a small imporvement here saves the most. 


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
-- So the lender should limit E loans to borrowers with a dti ratio of 20 or more, or charge them a higher rate.
-- Note: This assumes there were enough extra grade B borrowers of the same quality.
-- It is before funding and running costs.