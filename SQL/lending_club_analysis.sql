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
