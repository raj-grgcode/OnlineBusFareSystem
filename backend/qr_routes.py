from fastapi import APIRouter
from pydantic import BaseModel
from database import SessionLocal, Wallet, RidePass
from utils import route_distance_km, calculate_fare, ROUTE_COMPANY
router = APIRouter()

# ---- Trip tracking (still in-memory - transient by nature) ----
open_trips: dict[str, dict] = {}        # device_id -> {route_id, board_lat, board_lng}
pending_exits: dict[str, dict] = {}     # device_id -> {distance_km, fare, company}


class QrScanRequest(BaseModel):
    device_id: str
    route_id: str
    lat: float
    lng: float


@router.post("/qr/scan")
async def qr_scan(req: QrScanRequest):
    """
    Called every time a passenger scans the bus QR.
    First scan = board. Second scan = calculates trip details and
    returns payment OPTIONS (wallet vs pass) without deducting anything yet —
    the app then calls /qr/confirm_exit with the passenger's choice.
    """
    existing_trip = open_trips.get(req.device_id)

    if existing_trip is None:
        # ---- BOARDING ----
        open_trips[req.device_id] = {
            "route_id": req.route_id,
            "board_lat": req.lat,
            "board_lng": req.lng,
        }
        return {
            "event": "boarded",
            "message": "Trip started. Scan again when you get off.",
        }

    else:
        # ---- EXIT: calculate, but don't deduct yet ----
        distance = route_distance_km(
            existing_trip["route_id"],
            existing_trip["board_lat"], existing_trip["board_lng"],
            req.lat, req.lng,
        )
        fare = calculate_fare(distance)
        company = ROUTE_COMPANY.get(existing_trip["route_id"])

        db = SessionLocal()
        wallet = db.query(Wallet).filter(Wallet.device_id == req.device_id).first()
        ride_pass = (
            db.query(RidePass)
            .filter(RidePass.device_id == req.device_id, RidePass.company == company)
            .first()
        ) if company else None
        db.close()

        wallet_balance = wallet.balance if wallet else 0.0
        rides_remaining = ride_pass.rides_remaining if ride_pass else 0

        pending_exits[req.device_id] = {
            "distance_km": round(distance, 2),
            "fare": fare,
            "company": company,
        }
        del open_trips[req.device_id]

        return {
            "event": "exit_pending",
            "distance_km": round(distance, 2),
            "wallet_fare": fare,
            "wallet_balance": wallet_balance,
            "company": company,
            "pass_rides_remaining": rides_remaining,
            "pass_available": rides_remaining > 0,
        }


class ConfirmExitRequest(BaseModel):
    device_id: str
    method: str  # "wallet" or "pass"


@router.post("/qr/confirm_exit")
async def confirm_exit(req: ConfirmExitRequest):
    pending = pending_exits.get(req.device_id)
    if pending is None:
        return {"success": False, "message": "No pending trip to confirm"}

    company = pending["company"]
    fare = pending["fare"]
    distance = pending["distance_km"]

    if req.method == "pass":
        db = SessionLocal()
        ride_pass = (
            db.query(RidePass)
            .filter(RidePass.device_id == req.device_id, RidePass.company == company)
            .first()
        )
        if not ride_pass or ride_pass.rides_remaining <= 0:
            db.close()
            return {"success": False, "message": "No pass rides remaining"}

        ride_pass.rides_remaining -= 1
        db.commit()
        remaining = ride_pass.rides_remaining
        db.close()

        del pending_exits[req.device_id]
        return {
            "success": True,
            "method": "pass",
            "distance_km": distance,
            "rides_remaining": remaining,
            "message": f"Trip complete using pass. {remaining} rides left.",
        }
    else:
        db = SessionLocal()
        wallet = db.query(Wallet).filter(Wallet.device_id == req.device_id).first()
        balance = wallet.balance if wallet else 0.0

        if balance < fare:
            db.close()
            return {"success": False, "message": "Insufficient wallet balance. Please load money."}

        if wallet:
            wallet.balance -= fare
        else:
            wallet = Wallet(device_id=req.device_id, balance=-fare)
            db.add(wallet)
        db.commit()
        new_balance = wallet.balance
        db.close()

        del pending_exits[req.device_id]
        return {
            "success": True,
            "method": "wallet",
            "distance_km": distance,
            "fare": fare,
            "balance": new_balance,
            "message": f"Trip complete. NPR {fare} deducted from wallet.",
        }
