import streamlit as st

st.title("Simple Calculator")

num1 = st.number_input("First number", value=0.0)
num2 = st.number_input("Second number", value=0.0)
op = st.selectbox("Operation", ["+", "-", "*", "/"])

if st.button("Calculate"):
    if op == "+":
        result = num1 + num2
    elif op == "-":
        result = num1 - num2
    elif op == "*":
        result = num1 * num2
    elif op == "/" and num2 != 0:
        result = num1 / num2
    elif op == "/" and num2 == 0:
        st.error("Can't divide by zero")
        result = None

    if result is not None:
        st.write(f"Result: {result}")
