E-commerce sales and customer analytics

Sales analysis.pdf covers the findings, database design and validation.
Open Sales.pbix in Power BI Desktop to filter the results by year or category.
The file includes the data from MySQL. It works offline.

Running the queries in MySQL Workbench

Use MySQL 8.0.16 or later. On a fresh installation, run each file in the
sql folder in the order below. Stop if a script reports an error.

  01_schema.sql     Create ecommerce_analytics and its seven tables.
  02_sample.sql     Insert the sample records.
  03_views.sql      Create the reporting views.
  04_analysis.sql   Calculate sales, product rankings, repeat orders and returns.
  05_checks.sql     Check the totals and list refunds on excluded orders.

If ecommerce_analytics already contains this project, skip the first three
files. The five failure counts in the first result of 05_checks.sql should
be zero. The second result lists 800 cancelled and 157 shipped order lines
with refunds. Both groups are excluded from sales.

The results folder contains the figures used in the report. The repeat
customer query displays the first 25 buyers. The CSV includes all 10,002.

The data folder gives the source, licence and sampling method.
