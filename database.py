from sqlalchemy import create_engine
from sqlalchemy.ext.declarative import declarative_base
from sqlalchemy.orm import sessionmaker

# Microsoft SQL Server Configuration
SQL_SERVER = ".\\SQLEXPRESS"
SQL_DB = "FootballDB"

# Primary Connection: MS SQL Server via ODBC Driver 17 or 18
SQLALCHEMY_DATABASE_URL = (
    f"mssql+pyodbc://@{SQL_SERVER}/{SQL_DB}"
    "?driver=ODBC+Driver+17+for+SQL+Server&trusted_connection=yes&TrustServerCertificate=yes"
)

try:
    engine = create_engine(SQLALCHEMY_DATABASE_URL, echo=False)
    with engine.connect() as conn:
        pass
    print(f"[OK] Connected to Microsoft SQL Server instance '{SQL_SERVER}', database '{SQL_DB}'")
except Exception as e:
    print(f"[INFO] Primary SQL Server connection attempt ({e}), trying fallback driver")
    try:
        SQLALCHEMY_DATABASE_URL = (
            f"mssql+pyodbc://@{SQL_SERVER}/{SQL_DB}"
            "?driver=SQL+Server&trusted_connection=yes"
        )
        engine = create_engine(SQLALCHEMY_DATABASE_URL, echo=False)
        with engine.connect() as conn:
            pass
        print(f"[OK] Connected to Microsoft SQL Server via fallback driver")
    except Exception as e2:
        print(f"[WARNING] SQL Server connection failed ({e2}), falling back to local SQLite DB")
        SQLALCHEMY_DATABASE_URL = "sqlite:///./footy_ai.db"
        engine = create_engine(SQLALCHEMY_DATABASE_URL, connect_args={"check_same_thread": False})

SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)
Base = declarative_base()

def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()
