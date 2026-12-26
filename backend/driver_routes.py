import os
import secrets
from fastapi import APIRouter, Header
from pydantic import BaseModel
from passlib.context import CryptContext
from database import SessionLocal, Driver
from utils import ROUTE_COMPANY

router = APIRouter()
pwd_context = CryptContext(schemes=["bcrypt"], deprecated="auto")


class DriverSignup(BaseModel):
    name: str
    phone: str
    password: str
    company: str
    license_number: str
    bus_number: str


class DriverLogin(BaseModel):
    phone: str
    password: str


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


@router.post("/driver/signup")
async def driver_signup(req: DriverSignup):
    db = SessionLocal()
    d = db.query(Driver).filter(Driver.phone == req.phone).first()
    if d and d.status != "rejected":
        db.close()
        return {"success": False, "message": "Phone already registered"}
    if not d:
        d = Driver(phone=req.phone)
        db.add(d)
    d.name = req.name
    d.password_hash = pwd_context.hash(req.password)
    d.company = req.company
    d.license_number = req.license_number
    d.bus_number = req.bus_number
    d.status = "pending"
    d.token = None
    db.commit()
    db.close()
    return {"success": True, "message": "Submitted. Wait for admin approval."}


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
async def pending_drivers(x_admin_key: str = Header(None)):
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