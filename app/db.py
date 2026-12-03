import os
import mssql_python

SERVER = os.getenv("MSSQL_SERVER", "localhost\\SQLEXPRESS")
DATABASE = os.getenv("MSSQL_DATABASE", "AI_Freelance_DB")

def get_connection():
    conn_str = (
        f"SERVER={SERVER};"
        f"DATABASE={DATABASE};"
        "Trusted_Connection=yes;"
        "TrustServerCertificate=yes;"
    )
    return mssql_python.connect(conn_str)