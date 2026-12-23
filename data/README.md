# Data source

[Free Synthetic E-commerce Twin](https://huggingface.co/datasets/HariJha/FreeEcommerceTwin14M) was published by HariJha on Hugging Face. The dataset credits Zia Data Labs. The sample and derived results use the [CC BY-NC 4.0 licence](https://creativecommons.org/licenses/by-nc/4.0/). The [source revision](https://huggingface.co/datasets/HariJha/FreeEcommerceTwin14M/tree/84b6d69e3fc3b52565886a04bcfcb482cf97a232) fixes the input files used for this project.

## Sampling and changes

The sample keeps the 50,000 customer IDs ending in 01, 21, 41, 61 or 81, along with all their orders, items and returns. Selecting customers keeps their purchase histories together. The results describe this systematic 5% sample of synthetic accounts. ID order could affect how representative it is.

The catalogue contains all 50,000 products. The six category names form a separate table. Each payment row takes its method and amount from the order. The source gives no payment settlement date.

Amounts use two decimal places. The source gives no currency code. Each refund matches an order, product and item, and equals the full line amount. The calculation therefore treats all units on that line as returned. Only delivered and returned orders contribute to sales.

The prepared records are in [02_sample.sql](../sql/02_sample.sql).
