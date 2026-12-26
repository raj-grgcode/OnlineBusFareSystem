import os
from sqlalchemy import create_engine, Column, Integer, String, Boolean, Float
from sqlalchemy.ext.declarative import declarative_base
from sqlalchemy.orm import sessionmaker

DATABASE_URL = os.environ.get("DATABASE_URL")

engine = create_engine(DATABASE_URL)
SessionLocal = sessionmaker(bind=engine)
Base = declarative_base()


class User(Base):
    __tablename__ = "users"
    id = Column(Integer, primary_key=True, index=True)
    name = Column(String, nullable=False)
    phone = Column(String, nullable=False)
    email = Column(String, unique=True, nullable=False, index=True)
    password_hash = Column(String, nullable=False)
    is_verified = Column(Boolean, default=False)


class Wallet(Base):
    __tablename__ = "wallets"
    device_id = Column(String, primary_key=True, index=True)
    balance = Column(Float, default=0.0)


class RidePass(Base):
    __tablename__ = "ride_passes"
    id = Column(Integer, primary_key=True, index=True)
    device_id = Column(String, index=True, nullable=False)
    company = Column(String, nullable=False)
    rides_remaining = Column(Integer, default=0)


class StudentVerification(Base):
    __tablename__ = "student_verifications"
    device_id = Column(String, primary_key=True, index=True)
    status = Column(String, default="pending")  # pending / approved / rejected
    expiry_date = Column(String, nullable=True)
    image_base64 = Column(String, nullable=True)

class Driver(Base):
    __tablename__ = "drivers"
    id = Column(Integer, primary_key=True, index=True)
    name = Column(String, nullable=False)
    phone = Column(String, unique=True, nullable=False, index=True)
    password_hash = Column(String, nullable=False)
    company = Column(String, nullable=False)
    license_number = Column(String, nullable=False)
    bus_number = Column(String, nullable=False)
    status = Column(String, default="pending")  # pending / approved / rejected
    token = Column(String, nullable=True)
    
def init_db():
    """Creates all tables (users, wallets, ride_passes, student_verifications) if they don't exist."""
    Base.metadata.create_all(bind=engine)
