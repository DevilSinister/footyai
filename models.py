from sqlalchemy import Column, Integer, String, Float, DateTime, ForeignKey
from sqlalchemy.orm import relationship
from datetime import datetime
from database import Base

class User(Base):
    __tablename__ = "users"

    user_id = Column("user_id", Integer, primary_key=True, index=True, autoincrement=True)
    username = Column("username", String(100), nullable=False)
    email = Column("email", String(150), unique=True, nullable=False, index=True)
    password = Column("password", String(255), nullable=False)

    matches = relationship("Match", back_populates="user")
    logs = relationship("UserLog", back_populates="user")


class Team(Base):
    __tablename__ = "teams"

    team_id = Column("team_id", Integer, primary_key=True, index=True, autoincrement=True)
    team_name = Column("team_name", String(100), nullable=False)

    players = relationship("Player", back_populates="team")
    plays = relationship("Play", back_populates="team")


class Player(Base):
    __tablename__ = "players"

    player_id = Column("player_id", Integer, primary_key=True, index=True, autoincrement=True)
    name = Column("name", String(100), nullable=False)
    jersey_no = Column("jersey_no", Integer, nullable=True)
    team_id = Column("team_id", Integer, ForeignKey("teams.team_id"), nullable=True)

    team = relationship("Team", back_populates="players")
    occur_bys = relationship("OccurBy", back_populates="player")


class Match(Base):
    __tablename__ = "matches"

    match_id = Column("match_id", Integer, primary_key=True, index=True, autoincrement=True)
    match_date = Column("match_date", DateTime, default=datetime.utcnow)
    location = Column("location", String(200), nullable=True)
    user_id = Column("user_id", Integer, ForeignKey("users.user_id"), nullable=True)

    user = relationship("User", back_populates="matches")
    plays = relationship("Play", back_populates="match", cascade="all, delete-orphan")


class Play(Base):
    __tablename__ = "plays"

    play_id = Column("play_id", Integer, primary_key=True, index=True, autoincrement=True)
    team_id = Column("team_id", Integer, ForeignKey("teams.team_id"), nullable=True)
    match_id = Column("match_id", Integer, ForeignKey("matches.match_id"), nullable=True)
    score = Column("score", Integer, default=0)

    team = relationship("Team", back_populates="plays")
    match = relationship("Match", back_populates="plays")
    occur_bys = relationship("OccurBy", back_populates="play")


class Event(Base):
    __tablename__ = "events"

    event_id = Column("event_id", Integer, primary_key=True, index=True, autoincrement=True)
    event_type = Column("event_type", String(50), nullable=False)
    event_name = Column("event_name", String(150), nullable=True)
    description = Column("description", String(500), nullable=True)
    video_path = Column("video_path", String(500), nullable=True)

    occur_bys = relationship("OccurBy", back_populates="event")


class OccurBy(Base):
    __tablename__ = "occur_by"

    occur_id = Column("occur_id", Integer, primary_key=True, index=True, autoincrement=True)
    event_id = Column("event_id", Integer, ForeignKey("events.event_id"), nullable=True)
    play_id = Column("play_id", Integer, ForeignKey("plays.play_id"), nullable=True)
    player_id = Column("player_id", Integer, ForeignKey("players.player_id"), nullable=True)
    start_time = Column("start_time", Float, nullable=True)
    end_time = Column("end_time", Float, nullable=True)

    event = relationship("Event", back_populates="occur_bys")
    play = relationship("Play", back_populates="occur_bys")
    player = relationship("Player", back_populates="occur_bys")


class UserLog(Base):
    __tablename__ = "user_logs"

    log_id = Column("log_id", Integer, primary_key=True, index=True, autoincrement=True)
    user_id = Column("user_id", Integer, ForeignKey("users.user_id"), nullable=False)
    action = Column("action", String(50), nullable=False)
    timestamp = Column("timestamp", DateTime, default=datetime.utcnow)
    ip_address = Column("ip_address", String(50), nullable=True)

    user = relationship("User", back_populates="logs")
