from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from database import engine, Base, SessionLocal
import models
from routers import users, processing
from datetime import datetime
import os

# Create static asset folders for highlight videos and outputs
os.makedirs("./static/highlights", exist_ok=True)
os.makedirs("./static/outputs", exist_ok=True)
os.makedirs("./uploads", exist_ok=True)

# Initialize MS SQL Server tables in FootballDB
try:
    Base.metadata.create_all(bind=engine)
    print("[OK] Database tables initialized successfully in FootballDB (MS SQL Server)")
except Exception as e:
    print(f"[ERROR] Error creating tables: {e}")

app = FastAPI(
    title="FootyAI FastAPI Backend",
    description="Python FastAPI backend integrated with trained YOLO + Event Detector models and FootballDB MS SQL Server",
    version="1.0.0"
)

# Enable CORS for React JS frontend
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Serve generated highlight videos and annotated output videos statically
app.mount("/static", StaticFiles(directory="static"), name="static")

# Include Routers
app.include_router(users.router)
app.include_router(processing.router)


@app.on_event("startup")
def seed_data():
    db = SessionLocal()
    try:
        # Seed default demo user if not exists
        user = db.query(models.User).filter(models.User.email == "demo@footyai.com").first()
        if not user:
            user = models.User(
                username="demo_user",
                email="demo@footyai.com",
                password="password123"
            )
            db.add(user)
            db.commit()

    except Exception as e:
        print(f"Error seeding initial data: {e}")
    finally:
        db.close()


@app.get("/")
def read_root():
    return {
        "status": "online",
        "service": "FootyAI FastAPI Backend",
        "database": "MS SQL Server (FootballDB)",
        "docs": "/docs"
    }
