#!/bin/zsh
# Streamlit 版。./run_st.sh(http://localhost:8594)
cd "${0:A:h}"
exec uv run --no-project --with-requirements requirements.txt streamlit run app.py "$@"
