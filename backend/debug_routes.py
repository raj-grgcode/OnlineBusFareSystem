from fastapi import APIRouter
from database import SessionLocal, User, Wallet, RidePass

router = APIRouter()


@router.get("/admin/debug/all")
async def debug_all():
    """
    Quick way to inspect database contents without needing psql/DBeaver.
    NOTE: this endpoint has no authentication - remove or protect before
    any real/production use, since it exposes all user emails and balances.
    """
    db = SessionLocal()
    users = db.query(User).all()
    wallets = db.query(Wallet).all()
    passes = db.query(RidePass).all()
    db.close()
    return {
        "users": [{"name": u.name, "email": u.email, "phone": u.phone} for u in users],
        "wallets": [{"device_id": w.device_id, "balance": w.balance} for w in wallets],
        "ride_passes": [
            {"device_id": p.device_id, "company": p.company, "rides_remaining": p.rides_remaining}
            for p in passes
        ],
    }
