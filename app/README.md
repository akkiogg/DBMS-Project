# Web dashboard

A Streamlit dashboard over the MySQL views.

1. Run `sql/01` to `03`, `05`, `06` and `10` in MySQL 8.0.16 or later.
2. From the project folder:

```bash
python -m venv .venv
source .venv/Scripts/activate      # Git Bash on Windows; macOS/Linux: .venv/bin/activate
pip install -r app/requirements.txt
export MYSQL_PASSWORD='your-password'   # also MYSQL_USER, MYSQL_HOST, MYSQL_PORT
streamlit run app/app.py
```

Do not commit your password or the `.venv` folder.
