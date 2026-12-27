import pandas as pd, streamlit as st
st.set_page_config(page_title="Zippto Night Owl", layout="wide")

@st.cache_data
def load():
    d = pd.read_csv("app_data.csv.gz", parse_dates=["date"])
    d["band"] = pd.cut(d.hour, [-1,3,9,15,21,23], labels=["00-04","04-10","10-16","16-22","22-24"]).astype(str)
    d["cm"] = d.cm_variable - d.store_cost
    return d

d = load()
st.title("Zippto Night Owl: does night delivery pay?")
def pick(label, col):
    options = sorted(d[col].unique())
    chosen = st.sidebar.multiselect(label, options, placeholder="All")
    return d[col].isin(chosen or options)
mask = pick("City","city") & pick("Hour band (IST)","band") & pick("Experiment group","group")
lo, hi = st.sidebar.slider("Week (9 = night launch)", 1, int(d.week.max()), (9, int(d.week.max())))
x = d[mask & d.week.between(lo, hi)]
if x.empty:
    st.info("No orders match these filters."); st.stop()

c = st.columns(6)
c[0].metric("Orders", f"{len(x):,}")
c[1].metric("GMV", f"₹{x.gmv.sum()/1e7:.2f} cr")
c[2].metric("AOV", f"₹{x.gmv.mean():.0f}")
c[3].metric("Margin per order", f"₹{x.cm.sum()/len(x):.2f}")
c[4].metric("Repeat rate", f"{(x.cust.value_counts()>=2).mean():.1%}")
c[5].metric("On-time", f"{x.on_time.mean():.1%}")
st.caption("Margin = 22% of (GMV − discount) + fee − rider − packaging − night store cost. For a group filter, store cost is split by order share.")

def table(by):
    g = x.groupby(by).agg(orders=("gmv","size"), gmv=("gmv","sum"), aov=("gmv","mean"), margin=("cm","sum"), on_time=("on_time","mean"))
    g["margin_per_order"] = g.margin / g.orders
    g["on_time"] *= 100
    return g.round(2)

a, b = st.columns(2)
a.subheader("Margin per order by hour band"); a.bar_chart(table("band").margin_per_order)
b.subheader("Margin per order by city"); b.bar_chart(table("city").margin_per_order)
a.subheader("Orders by week"); a.line_chart(x.groupby("week").size())
b.subheader("Margin per order by week"); b.line_chart(table("week").margin_per_order)

st.subheader("Drill-down: city to store")
city = st.selectbox("City", sorted(x.city.unique()))
x = x[x.city == city]
st.dataframe(table("store_id"), width="stretch")
st.subheader("Experiment groups in this city")
st.dataframe(table("group"), width="stretch")
