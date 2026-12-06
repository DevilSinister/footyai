from pydantic import BaseModel, Field, ConfigDict
from typing import List, Optional
from datetime import datetime

# Auth Schemas
class RegisterRequest(BaseModel):
    Username: Optional[str] = None
    Email: Optional[str] = None
    Password: Optional[str] = None
    fullName: Optional[str] = None
    email: Optional[str] = None
    password: Optional[str] = None

class LoginRequest(BaseModel):
    Email: Optional[str] = None
    Password: Optional[str] = None
    email: Optional[str] = None
    password: Optional[str] = None

class LogoutRequest(BaseModel):
    UserId: Optional[int] = None
    userId: Optional[int] = None

class UserResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    UserId: int
    Username: str
    Email: str

class AuthResponse(BaseModel):
    Success: bool
    Message: str
    User: Optional[UserResponse] = None

class UserLogResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    LogId: int
    UserId: int
    Action: str
    Timestamp: datetime
    IpAddress: Optional[str] = None

# Ingest & Processing Schemas
class MatchDTO(BaseModel):
    MId: Optional[int] = None
    MDate: Optional[datetime] = None
    MLocation: Optional[str] = None
    UserId: Optional[int] = None

class TeamDTO(BaseModel):
    TId: Optional[int] = None
    TName: Optional[str] = None

class PlayDTO(BaseModel):
    PlId: Optional[int] = None
    TID: Optional[int] = None
    Score: Optional[int] = 0

class EventDTO(BaseModel):
    EId: Optional[int] = None
    EventType: Optional[str] = None
    EventName: Optional[str] = None
    Description: Optional[str] = None
    Decription: Optional[str] = None
    ClipPath: Optional[str] = None

class OccurByDTO(BaseModel):
    OId: Optional[int] = None
    EId: Optional[int] = None
    PlId: Optional[int] = None
    PId: Optional[int] = None
    StartTime: Optional[float] = None
    EndTime: Optional[float] = None
    DetectedJerseyNo: Optional[str] = None

class IngestMatchSummaryRequest(BaseModel):
    Match: Optional[MatchDTO] = None
    Teams: Optional[List[TeamDTO]] = []
    Play: Optional[List[PlayDTO]] = []
    Events: Optional[List[EventDTO]] = []
    OccurBy: Optional[List[OccurByDTO]] = []

class IngestResponse(BaseModel):
    success: bool
    message: str
    matchId: Optional[int] = None
