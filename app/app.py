"""Sales dashboard that reads live from the ecommerce_analytics database."""
import os

import altair as alt
import pandas as pd
import streamlit as st
from sqlalchemy import create_engine, text
from sqlalchemy.engine import URL

BLUE, ORANGE, GREY = "#1f4e79", "#a34700", "#b9bec6"

st.set_page_config(page_title="E-commerce analytics", layout="wide")


@st.cache_resource
def engine():
    url = URL.create(
        "mysql+pymysql",
        username=os.getenv("MYSQL_USER", "root"),
        password=os.getenv("MYSQL_PASSWORD", ""),
        host=os.getenv("MYSQL_HOST", "127.0.0.1"),
        port=int(os.getenv("MYSQL_PORT", "3306")),
        database=os.getenv("MYSQL_DATABASE", "ecommerce_analytics"),
    )
    return create_engine(url, pool_pre_ping=True)


@st.cache_data(ttl=600, show_spinner="Querying MySQL...")
def query(sql, **params):
    with engine().connect() as conn:
        df = pd.read_sql(text(sql), conn, params=params)
    # MySQL DECIMAL columns arrive as Python objects; make them numeric.
    for col in df.columns:
        if df[col].dtype == object:
            try:
                df[col] = pd.to_numeric(df[col])
            except (ValueError, TypeError):
                pass
    return df


try:
    limits = query("SELECT MIN(order_date) lo, MAX(order_date) hi FROM v_order_sales")
    categories = query("SELECT category_name FROM categories ORDER BY 1")["category_name"].tolist()
except Exception as error:
    st.error("Could not read the database. Check that MySQL is running, the SQL scripts "
             "have been run, and MYSQL_PASSWORD is set.")
    st.code(str(error))
    st.stop()

first, last = limits.lo[0], limits.hi[0]

st.title("E-commerce sales and customers")
st.caption(f"Synthetic data, 5% customer sample. Orders from {first:%d %b %Y} to {last:%d %b %Y}. "
           "Amounts have no currency in the source.")

with st.sidebar:
    st.header("Filters")
    dates = st.date_input("Order date", (first, last), min_value=first, max_value=last)
    category = st.selectbox("Category", ["All categories"] + categories)
    st.caption("Filters apply to Sales, Products and Returns.")

if len(dates) != 2:
    st.info("Choose an end date.")
    st.stop()

WHERE = "order_date BETWEEN :start AND :end AND (:cat IS NULL OR category_name = :cat)"
args = dict(start=dates[0], end=dates[1],
            cat=None if category == "All categories" else category)

sales_tab, product_tab, customer_tab, return_tab, quality_tab = st.tabs(
    ["Sales", "Products", "Customers", "Returns", "Data checks"])

with sales_tab:
    k = query(f"""SELECT COUNT(DISTINCT order_id) orders, SUM(net_revenue) net,
                  SUM(gross_sales)/COUNT(DISTINCT order_id) aov,
                  100*SUM(returned_units)/SUM(quantity) ret FROM v_sales WHERE {WHERE}""", **args).iloc[0]
    if not k.orders:
        st.info("No sales match these filters.")
    else:
        a, b, c, d = st.columns(4)
        a.metric("Net revenue", f"{k.net:,.0f}")
        b.metric("Orders", f"{k.orders:,.0f}")
        c.metric("Average order value", f"{k.aov:,.2f}")
        d.metric("Units returned", f"{k.ret:.1f}%")

        # Revenue per day keeps part months comparable with full ones.
        m = query(f"""SELECT CAST(DATE_FORMAT(order_date,'%Y-%m-01') AS DATE) month,
                      SUM(net_revenue) revenue FROM v_sales WHERE {WHERE}
                      GROUP BY 1 ORDER BY 1""", **args)
        m["month"] = pd.to_datetime(m["month"])
        start = m["month"].clip(lower=pd.Timestamp(dates[0]))
        end = (m["month"] + pd.offsets.MonthEnd(0)).clip(upper=pd.Timestamp(dates[1]))
        m["days"] = (end - start).dt.days + 1
        m["per_day"] = m["revenue"] / m["days"]
        st.subheader("Net revenue per day, by month")
        st.altair_chart(alt.Chart(m).mark_line(color=BLUE, point=True).encode(
            x=alt.X("month:T", title=None),
            y=alt.Y("per_day:Q", title="Revenue per day"),
            tooltip=[alt.Tooltip("month:T", format="%b %Y"),
                     alt.Tooltip("per_day:Q", format=",.0f", title="Per day"),
                     alt.Tooltip("revenue:Q", format=",.0f", title="Month total"),
                     alt.Tooltip("days:Q", title="Days counted")]), width="stretch")

with product_tab:
    p = query(f"""SELECT product_id, category_name, subcategory, brand, SUM(quantity) units,
                  SUM(net_revenue) net_revenue, 100*SUM(returned_units)/SUM(quantity) return_pct
                  FROM v_sales WHERE {WHERE}
                  GROUP BY product_id, category_name, subcategory, brand
                  ORDER BY net_revenue DESC, product_id""", **args)
    if p.empty:
        st.info("No sales match these filters.")
    else:
        share = p.net_revenue.cumsum() / p.net_revenue.sum()
        needed = int((share < 0.8).sum()) + 1
        st.metric("Products making up 80% of revenue", f"{needed:,} of {len(p):,}")
        st.subheader("Top 20 by net revenue")
        st.dataframe(p.head(20), hide_index=True, width="stretch", column_config={
            "net_revenue": st.column_config.NumberColumn("Net revenue", format="%.2f"),
            "return_pct": st.column_config.NumberColumn("Returned %", format="%.1f")})
        st.download_button("Download all products (CSV)", p.to_csv(index=False), "products.csv")
    st.subheader("Categories bought together")
    st.caption("All dates and categories. Lift near 1 means no real link.")
    st.dataframe(query("SELECT * FROM v_category_pairs ORDER BY lift DESC"),
                 hide_index=True, width="stretch")

with customer_tab:
    st.caption("All dates and categories.")
    rfm = query("SELECT * FROM v_customer_rfm")
    seg = rfm.groupby("rfm_segment", as_index=False).agg(
        buyers=("customer_id", "count"), revenue=("net_revenue", "sum"))
    st.subheader("Customer segments by revenue")
    st.altair_chart(alt.Chart(seg).mark_bar(color=BLUE).encode(
        x=alt.X("revenue:Q", title="Net revenue"),
        y=alt.Y("rfm_segment:N", sort="-x", title=None),
        tooltip=["rfm_segment", alt.Tooltip("buyers:Q", format=","),
                 alt.Tooltip("revenue:Q", format=",.0f")]), width="stretch")
    at_risk = rfm[rfm.rfm_segment == "At risk"].sort_values("net_revenue", ascending=False)
    st.download_button(f"Download {len(at_risk):,} at-risk customers (CSV)",
                       at_risk.to_csv(index=False), "at_risk_customers.csv")

    st.subheader("Retention by first-purchase month")
    st.caption("Last 12 cohorts. The latest month of data is incomplete, so its cells read low.")
    co = query("""SELECT DATE_FORMAT(cohort_month,'%Y-%m') cohort, months_since, retention_pct,
                  active_buyers, cohort_size FROM v_cohort_retention
                  WHERE months_since BETWEEN 1 AND 11 AND cohort_month >=
                  (SELECT MAX(cohort_month) FROM v_cohort_retention) - INTERVAL 12 MONTH""")
    base = alt.Chart(co).encode(x=alt.X("months_since:O", title="Months after first order"),
                                y=alt.Y("cohort:O", title=None))
    st.altair_chart(
        base.mark_rect().encode(
            color=alt.Color("retention_pct:Q", title="% returned", scale=alt.Scale(scheme="blues")),
            tooltip=["cohort", "months_since", "retention_pct", "active_buyers", "cohort_size"])
        + base.mark_text(fontSize=11).encode(
            text=alt.Text("retention_pct:Q", format=".0f"),
            color=alt.condition("datum.retention_pct > 9", alt.value("white"), alt.value("#111"))),
        width="stretch")

with return_tab:
    r = query(f"""SELECT category_name, 100*SUM(returned_units)/SUM(quantity) return_pct,
                  SUM(refunds) refunds FROM v_sales WHERE {WHERE} GROUP BY 1""", **args)
    if r.empty:
        st.info("No sales match these filters.")
    else:
        st.subheader("Share of units returned")
        worst = r.return_pct.max()
        st.altair_chart(alt.Chart(r).mark_bar().encode(
            x=alt.X("return_pct:Q", title="Returned %"),
            y=alt.Y("category_name:N", sort="-x", title=None),
            color=alt.condition(f"datum.return_pct >= {worst}", alt.value(ORANGE), alt.value(GREY)),
            tooltip=["category_name", alt.Tooltip("return_pct:Q", format=".2f"),
                     alt.Tooltip("refunds:Q", format=",.0f")]), width="stretch")
        st.subheader("Units returned by reason")
        reasons = query(f"""SELECT category_name, reason, SUM(returned_units) units FROM v_sales
                            WHERE reason IS NOT NULL AND {WHERE} GROUP BY 1,2""", **args)
        if reasons.empty:
            st.info("No returns in this selection.")
        else:
            st.dataframe(reasons.pivot(index="reason", columns="category_name", values="units").fillna(0),
                         width="stretch")

with quality_tab:
    checks = query("SELECT * FROM v_checks")
    if (checks.failures == 0).all():
        st.success("All reconciliation checks pass.")
    else:
        st.error("At least one check failed. Do not rely on the figures until it is fixed.")
    st.dataframe(checks, hide_index=True, width="stretch")
