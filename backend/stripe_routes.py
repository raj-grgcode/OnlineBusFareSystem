import os
import stripe
from fastapi import APIRouter
from database import SessionLocal, Wallet
from utils import BASE_URL

router = APIRouter()

stripe.api_key = os.environ.get("STRIPE_SECRET_KEY")


@router.get("/stripe/initiate")
async def stripe_initiate(amount: float, device_id: str):
    """
    Creates a Stripe Checkout Session and returns the hosted payment URL.
    device_id is attached as client_reference_id, so Stripe hands it back
    to us on success — no need to remember it ourselves between requests.
    """
    session = stripe.checkout.Session.create(
        payment_method_types=["card"],
        line_items=[{
            "price_data": {
                "currency": "npr",
                "product_data": {"name": "BusAm Wallet Top-Up"},
                "unit_amount": int(amount * 100),
            },
            "quantity": 1,
        }],
        mode="payment",
        client_reference_id=device_id,
        success_url=f"{BASE_URL}/stripe/success?session_id={{CHECKOUT_SESSION_ID}}",
        cancel_url=f"{BASE_URL}/stripe/cancel",
    )

    return {"success": True, "payment_url": session.url}


@router.get("/stripe/success")
async def stripe_success(session_id: str):
    """
    Stripe redirects here after payment. We verify the session status
    directly with Stripe before crediting the wallet.
    """
    session = stripe.checkout.Session.retrieve(session_id)

    if session.payment_status != "paid":
        return {"success": False, "message": "Payment not completed"}

    device_id = session.client_reference_id
    if not device_id:
        return {"success": False, "message": "No device_id attached to this session"}

    credited_amount = session.amount_total / 100  # back to NPR

    db = SessionLocal()
    wallet = db.query(Wallet).filter(Wallet.device_id == device_id).first()
    if wallet:
        wallet.balance += credited_amount
    else:
        wallet = Wallet(device_id=device_id, balance=credited_amount)
        db.add(wallet)
    db.commit()
    db.close()

    return {"success": True, "message": f"NPR {credited_amount} added to wallet"}


@router.get("/stripe/cancel")
async def stripe_cancel():
    return {"success": False, "message": "Payment cancelled"}