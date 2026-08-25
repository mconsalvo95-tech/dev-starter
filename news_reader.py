import streamlit as st
import json

st.title("News Reader")
st.caption("Browsing local news archive")

with open("news.json", "r") as f:
    articles = json.load(f)

search = st.text_input("Search articles", placeholder="Try: AI, Python, GitHub...")

if search:
    filtered = [a for a in articles if search.lower() in a["title"].lower() or search.lower() in a["summary"].lower()]
else:
    filtered = articles

st.write(f"Showing {len(filtered)} articles")

for article in filtered:
    st.subheader(article["title"])
    st.caption(f"{article['date']} · {article['category']} · {article['source']}")
    st.write(article["summary"])
    st.divider()
