import streamlit as st
import os
from dotenv import load_dotenv
from tavily import TavilyClient

load_dotenv()

st.title("Live News Search")
st.caption("Powered by Tavily — real-time web search")

api_key = os.getenv("TAVILY_API_KEY")
if not api_key:
    st.error("Missing TAVILY_API_KEY. Add it to your .env file.")
    st.stop()

client = TavilyClient(api_key=api_key)
query = st.text_input("Search for news", placeholder="AI, climate change, Python...")

if query:
    with st.spinner("Searching the web..."):
        response = client.search(query, max_results=6)

    for result in response["results"]:
        st.subheader(result["title"])
        st.caption(result["url"])
        st.write(result["content"][:300] + "...")
        st.divider()
