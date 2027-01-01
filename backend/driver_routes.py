import os
import re
import time
import secrets
from fastapi import APIRouter, Header
from pydantic import BaseModel
from passlib.context import CryptContext
from database import SessionLocal, Driver
from email_utils import send_otp_email
from utils import ROUTE_COMPANY

router = APIRouter()
pwd_context = CryptContext(schemes=["bcrypt"], deprecated="auto")

pending_drivers: dict[str, dict] = {}  # phone -> details waiting for OTP


class DriverSignup(BaseModel):
    name: str
    phone: str
    email: str
    password: str
    company: str
    license_number: str
    bus_number: str


class DriverOtp(BaseModel):
    phone: str
    otp: str


class DriverLogin(BaseModel):
    phone: str
    password: str


def is_strong(p):
    return (len(p) >= 8 and re.search(r"[A-Z]", p) and re.search(r"[0-9]", p)
            and re.search(r'[!@#$%^&*(),.?":{}|<>_\-]', p))


def is_admin(key):
    expected = os.environ.get("ADMIN_KEY")
    return bool(expected) and key == expected


def driver_can_broadcast(token, route_id):
    """Returns the driver's ID if allowed on this route, otherwise None."""
    if not token:
        return None
    db = SessionLocal()
    d = db.query(Driver).filter(Driver.token == token).first()
    db.close()
    if d and d.status == "approved" and ROUTE_COMPANY.get(route_id) == d.company:
        return str(d.id)
    return None


def phone_taken(phone):
    db = SessionLocal()
    d = db.query(Driver).filter(Driver.phone == phone).first()
    db.close()
    return bool(d and d.status != "rejected")


@router.post("/driver/signup")
async def driver_signup(req: DriverSignup):
    if not re.fullmatch(r"9\d{9}", req.phone):
        return {"success": False, "message": "Enter a valid 10-digit mobile number"}
    if not is_strong(req.password):
        return {"success": False, "message": "Password is too weak"}
    if phone_taken(req.phone):
        return {"success": False, "message": "Phone already registered"}

    otp = str(secrets.randbelow(900000) + 100000)
    data = req.model_dump(exclude={"password", "email"})
    data["password_hash"] = pwd_context.hash(req.password)
    pending_drivers[req.phone] = {
        "otp": otp, "data": data, "expires": time.time() + 600, "tries": 0,
    }
    try:
        send_otp_email(req.email, otp)
    except Exception:
        return {"success": False, "message": "Failed to send OTP"}
    return {"success": True, "message": "OTP sent to your email"}


@router.post("/driver/verify-otp")
async def driver_verify_otp(req: DriverOtp):
    p = pending_drivers.get(req.phone)
    if not p or time.time() > p["expires"] or p["tries"] >= 5:
        return {"success": False, "message": "OTP expired, sign up again"}
    if p["otp"] != req.otp:
        p["tries"] += 1
        return {"success": False, "message": "Incorrect OTP"}

    db = SessionLocal()
    d = db.query(Driver).filter(Driver.phone == req.phone).first()
    if not d:
        d = Driver(phone=req.phone)
        db.add(d)
    for key, value in p["data"].items():
        setattr(d, key, value)
    d.status = "pending"
    d.token = None
    db.commit()
    db.close()
    del pending_drivers[req.phone]
    return {"success": True, "message": "Verified. Wait for admin approval."}


@router.post("/driver/login")
async def driver_login(req: DriverLogin):
    db = SessionLocal()
    d = db.query(Driver).filter(Driver.phone == req.phone).first()
    if not d or not pwd_context.verify(req.password, d.password_hash):
        db.close()
        return {"success": False, "message": "Wrong phone or password"}
    if d.status != "approved":
        status = d.status
        db.close()
        return {"success": False, "message": f"Your account is {status}"}
    d.token = secrets.token_hex(32)
    result = {"success": True, "token": d.token, "company": d.company}
    db.commit()
    db.close()
    return result


@router.get("/admin/drivers/pending")
async def pending_list(x_admin_key: str = Header(None)):
    if not is_admin(x_admin_key):
        return {"success": False, "message": "Wrong admin key"}
    db = SessionLocal()
    rows = db.query(Driver).filter(Driver.status == "pending").all()
    db.close()
    return {"success": True, "drivers": [
        {"id": d.id, "name": d.name, "phone": d.phone, "company": d.company,
         "license_number": d.license_number, "bus_number": d.bus_number}
        for d in rows
    ]}


@router.post("/admin/drivers/{driver_id}/{action}")
async def review_driver(driver_id: int, action: str, x_admin_key: str = Header(None)):
    if not is_admin(x_admin_key):
        return {"success": False, "message": "Wrong admin key"}
    if action not in ("approve", "reject"):
        return {"success": False, "message": "Unknown action"}
    db = SessionLocal()
    d = db.query(Driver).filter(Driver.id == driver_id).first()
    if not d:
        db.close()
        return {"success": False, "message": "Driver not found"}
    d.status = "approved" if action == "approve" else "rejected"
    db.commit()
    db.close()
    return {"success": True}