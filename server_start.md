# Starting the Footy AI Backend Server

The modern Footy AI FastAPI backend (v2.0.0) is located in the `football_summary` project folder, not in the `footyai` frontend repository.

### Quick Start (Powershell)

To start the server, you need to run `uvicorn` using the virtual environment in the `football_summary` directory. You can do this with the following commands:

```powershell
# 1. Navigate to the correct backend directory
cd D:\Projects\football_summary

# 2. Activate the virtual environment
.\.venv\Scripts\Activate.ps1

# 3. Start the FastAPI server
uvicorn backend.app:app --host 0.0.0.0 --port 8000 --reload
```

### Alternative One-Liner (Powershell)

If you prefer to start it without activating the virtual environment interactively:

```powershell
cd D:\Projects\football_summary; & .\.venv\Scripts\python.exe -m uvicorn backend.app:app --host 0.0.0.0 --port 8000 --reload
```

### Important Notes

- **Endpoints:** Once running, the server is available at `http://localhost:8000`. It serves both the Web UI (at the root `/`) and the API for the Flutter app.
- **Flutter App Connection:** If you are running the Flutter app via an Android emulator, it will automatically route to `http://10.0.2.2:8000` (which loops back to your host machine's port 8000).
- **Legacy Backends:** Do not use `D:\Projects\footyai\main.py` (v1.0.0) or the `DataBase API` (C# ASP.NET). They are deprecated and kept only for reference.
