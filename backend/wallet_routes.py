from fastapi import APIRouter
from pydantic import BaseModel
from database import SessionLocal, Wallet, RidePass
from utils import PRICE_PER_RIDE

router = APIRouter()


@router.get("/wallet/{device_id}")
async def get_wallet(device_id: str):
    db = SessionLocal()
    wallet = db.query(Wallet).filter(Wallet.device_id == device_id).first()
    db.close()
    return {"balance": wallet.balance if wallet else 0.0}


class LoadMoneyRequest(BaseModel):
    device_id: str
    amount: float


@router.post("/wallet/load")
async def load_wallet(req: LoadMoneyRequest):
    """
    Manually add money to wallet - stand-in until a real payment
    gateway is fully wired in.
    """
    db = SessionLocal()
    wallet = db.query(Wallet).filter(Wallet.device_id == req.device_id).first()
    if wallet:
        wallet.balance += req.amount
    else:
        wallet = Wallet(device_id=req.device_id, balance=req.amount)
        db.add(wallet)
    db.commit()
    balance = wallet.balance
    db.close()
    return {"balance": balance}


# ---- Ride pass endpoints (per-company passes) ----

class BuyPassRequest(BaseModel):
    device_id: str
    company: str
    rides: int


@router.post("/pass/buy")
async def buy_pass(req: BuyPassRequest):
    """
    Buys a bundle of `rides` ride-credits for a specific company,
    at NPR 20/ride, deducted from wallet. Only usable on that company's buses.
    """
    if req.rides <= 0:
        return {"success": False, "message": "Invalid ride count"}

    cost = req.rides * PRICE_PER_RIDE
    db = SessionLocal()

    wallet = db.query(Wallet).filter(Wallet.device_id == req.device_id).first()
    balance = wallet.balance if wallet else 0.0

    if balance < cost:
        db.close()
        return {
            "success": False,
            "message": "Insufficient wallet balance",
            "wallet_balance": balance,
            "cost": cost,
        }

    if wallet:
        wallet.balance -= cost
    else:
        wallet = Wallet(device_id=req.device_id, balance=-cost)
        db.add(wallet)

    existing_pass = (
        db.query(RidePass)
        .filter(RidePass.device_id == req.device_id, RidePass.company == req.company)
        .first()
    )
    if existing_pass:
        existing_pass.rides_remaining += req.rides
        rides_remaining = existing_pass.rides_remaining
    else:
        new_pass = RidePass(device_id=req.device_id, company=req.company, rides_remaining=req.rides)
        db.add(new_pass)
        rides_remaining = req.rides

    db.commit()
    new_balance = wallet.balance
    db.close()

    return {
        "success": True,
        "message": f"Pass purchased: {req.rides} rides for {req.company}",
        "rides_remaining": rides_remaining,
        "wallet_balance": new_balance,
    }


@router.get("/pass/{device_id}")
async def get_passes(device_id: str):
    db = SessionLocal()
    passes = db.query(RidePass).filter(RidePass.device_id == device_id).all()
    db.close()
    return {"passes": {p.company: p.rides_remaining for p in passes}}
