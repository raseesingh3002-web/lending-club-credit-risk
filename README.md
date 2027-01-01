# Lending Club Credit Risk Analysis

**Does a lender earn more when it takes more risk?** I studied 2.26 million Lending Club loans to find out, and to see which grades the lender should approve.

**Tools:** Python (pandas), MySQL, Power BI

## Short answer

**No, more risk did not always bring more profit.**

- **3-year loans:** grade B makes the most profit, whereas grades E, F and G lost money after the lender's extra cost.
- **5-year loans:** every grade except A made a profit, but after grade C the profit stays almost the same while more loans fail. So grade C is the best balance.

Each cell shows the decision, the **profit on every \$100 after the extra cost**, and the default rate.

| Grade | 3-year loans: profit after \$6 extra cost | 5-year loans: profit after \$10 extra cost |
|---|---|---|
| A | **Approve:** \$1.13 profit, default 5% | **Charge more:** \$0.62 loss, default 8% |
| B | **Approve first:** \$2.83 profit, default 11% | **Approve:** \$4.06 profit, default 16% |
| C | **Approve:** \$2.41 profit, default 18% | **Approve first:** \$8.40 profit, default 22% |
| D | **Approve with care:** \$1.72 profit, default 23% | **Approve with care:** \$7.86 profit, default 27% |
| E | **Only if DTI is below 20:** \$0.09 loss overall, default 29% | **Approve with care:** \$9.13 profit, default 31% |
| F | **Refuse or charge more:** \$1.61 loss, default 33% | **Lend less:** \$8.15 profit, default 36% |
| G | **Refuse or charge more:** \$4.06 loss, default 39% | **Lend less:** \$8.45 profit, default 37% |

**What the words mean:**

- **Grade:** the risk rating given to the borrower, based mainly on their credit history and past repayment behaviour. A is the safest and G is the riskiest.
- **Default:** the borrower stopped repaying, and the loan was written off.
- **DTI (debt-to-income ratio):** the share of monthly income that goes to debt payments.
- **Extra cost:** interest on borrowed money, staff, office and technology.


**Why \$2 a year for the extra cost?** The dataset has no cost column, so this is my assumption, compared with real bank figures. In 2015, US banks spent about \$3 a year for every \$100 of loans and other assets: \$0.33 on funding and \$2.66 on running costs ([FDIC, 2015](https://www.fdic.gov/analysis/quarterly-banking-profile/qbp/2015dec/qbp.pdf)). Borrowers repay every month, so on average only a little more than half of the loan is still unpaid. That gives about \$1.65 a year for every \$100 lent, and I rounded it up to \$2 to be careful.

![Dashboard page 1: risk and gain by grade](Dashboards/page1_risk_vs_gain.png)


## Recommendations

**3-year loans**

- **Approve grade D too, but with care.** Approving A, B, C and D makes about \$158 million profit after the extra cost, whereas approving only A, B and C makes \$143 million. But the default rate also rises from 11.7% to 13.2% when we include grade D along with A, B and C.
- **Be cautious with grade E borrowers whose DTI is 20 or more.** If this money had gone to grade B, the lender could have earned about \$6.5 million more, if enough B borrowers were available.

**5-year loans**

- **Approve grade C first.** It makes the biggest total profit, about \$28.6 million after the extra cost. Grade E makes \$0.73 more on every \$100, but 31% of its loans fail, whereas only 22% fail in grade C.
- **Charge grade A a little more.** It loses \$0.62 on every \$100, because its interest doesn't fully cover the extra cost of a longer loan.
- **Lend less to F and G.** More than 1 in 3 of these loans fail, and they earn about the same as grade C.

![Dashboard page 2: which grades to approve](Dashboards/page2_approve_grades.png)


## Data

**Source:** [Lending Club loans, 2007 to 2018 (Kaggle)](https://www.kaggle.com/datasets/wordsforthewise/lending-club). Lending Club was a US online lending platform.

| Step | Loans |
|---|---|
| All loans after cleaning | 2,260,668 |
| Remove loans that were still running | -912,609 |
| Finished loans | 1,348,059 |
| Remove newer loans that hadn't reached their end date | -671,757 |
| **Matured loans used for the results** | **676,302** |

**Why only matured loans?**

A **finished loan** is a loan that is over, either fully paid or failed, even if it ended early. A **matured loan** is a finished loan whose full term was also over by 2018, when the data ends. So I kept 3-year loans given up to 2015 and 5-year loans given up to 2013.

At first, I used all finished loans from 2007 to 2018. The default rate was 19.98%, and grades E, F and G seemed to lose money even before the extra cost. But this was not fair to the newer loans: the ones that failed early were already counted, while many good loans were still being repaid, so they were missing.

With matured loans only, the default rate is 14.87%, and no grade lost money before the extra cost.


## What I did

**1. Python (pandas): cleaning and first look**

- Checked 151 columns and kept the 26 that describe the loan, the borrower, the risk and the result.
- Cleaned 2.26 million loans: removed 33 blank rows, fixed dates, and treated impossible values (such as an income of 0) as missing.
- Calculated the loss and gain for every loan, and made groups for income, DTI and FICO (credit score).

**2. MySQL: answering business questions**

- Loaded all loans into MySQL, and checked that the row count and total loss matched Python.
- Answered 9 questions using CTEs, window functions, a view and a join:

| # | Question | Main skill |
|---|---|---|
| 1 | Where did the money go, and how risky was each grade? | GROUP BY |
| 2 | Which loan purposes fail more than average? | HAVING, CTE |
| 3 | How much did each grade and term earn? | CTE |
| 4 | How much money comes back after a loan fails? | Calculations by group |
| 5 | Which grades cause most of the loss: size or risk? | Running total |
| 6 | Which 3 states are the riskiest in each grade? | DENSE_RANK |
| 7 | Did loans get riskier every year? | LAG |
| 8 | What if the risky grade E money had gone to grade B? | CROSS JOIN |
| 9 | What is left after the lender's extra cost? | JOIN |

**3. Power BI: a 2-page dashboard**

- **Page 1:** did more risk bring more gain?
- **Page 2:** which grades should the lender approve? The user can choose grades and change the extra cost with a slider.
- Checked that the numbers match the SQL results.


## Limits

- **The extra cost is assumed.** The real cost may be different for each lender and each grade. The slider in the dashboard lets you test other values.

- **Compare grades within the same loan term.** 3-year loans cover 2007 to 2015, but 5-year loans only go up to 2013 and earn interest for longer. So a higher profit doesn't prove that 5-year loans are better.

- **Some groups are small.** For example, grade G has only 683 three-year loans, so its numbers are less certain.

- **These are US loans from 2007 to 2015.** The numbers may be different today or in another country, but the same method can be used with any lender's own data.



## Files and how to run

| Folder | What is inside |
|---|---|
| **Notebooks** | 01 cleaning, 02 exploration, 03 loading the data into MySQL |
| **SQL** | The 9 questions, with a plain-language result under each one |
| **Dashboards** | The Power BI file and pictures of both pages |

1. Download the accepted loans file from [Kaggle](https://www.kaggle.com/datasets/wordsforthewise/lending-club), and save it as **accepted.csv** in a folder called **Data**. It is too big for GitHub.

2. Install the Python packages listed in **requirements.txt**.

3. Create a MySQL database, and a **.env** file with DB_USER, DB_PASSWORD, DB_HOST and DB_NAME.

4. Run the notebooks in order: 01, 02, 03.

5. Run **lending_club_analysis.sql** from the SQL folder.

6. Open **lending_club_dashboard.pbix** from the Dashboards folder in Power BI Desktop.