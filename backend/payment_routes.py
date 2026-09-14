import os
import uuid
import httpx
from fastapi import APIRouter, Form
from fastapi.responses import HTMLResponse
from database import SessionLocal, Wallet
from utils import BASE_URL

router = APIRouter()

# ---- Khalti payment integration (KPG-2 Web Checkout, sandbox) ----

KHALTI_SECRET_KEY = os.environ.get("KHALTI_SECRET_KEY")
KHALTI_INITIATE_URL = "https://dev.khalti.com/api/v2/epayment/initiate/"
KHALTI_LOOKUP_URL = "https://dev.khalti.com/api/v2/epayment/lookup/"

pending_khalti_payments: dict[str, str] = {}  # pidx -> device_id


@router.get("/khalti/initiate")
async def khalti_initiate(amount: float, device_id: str):
    purchase_order_id = str(uuid.uuid4())

    payload = {
        "return_url": f"{BASE_URL}/khalti/callback",
        "website_url": BASE_URL,
        "amount": int(amount * 100),  # Khalti expects paisa, not rupees
        "purchase_order_id": purchase_order_id,
        "purchase_order_name": "BusAm Wallet Load",
        "customer_info": {
            "name": "BusAm User",
            "email": "user@busam.app",
            "phone": "9800000000",
        },
    }

    async with httpx.AsyncClient() as client:
        resp = await client.post(
            KHALTI_INITIATE_URL,
            json=payload,
            headers={
                "Authorization": f"key {KHALTI_SECRET_KEY}",
                "Content-Type": "application/json",
            },
        )
        data = resp.json()

    if "pidx" not in data:
        return {"success": False, "message": data}

    pending_khalti_payments[data["pidx"]] = device_id

    return {"success": True, "payment_url": data["payment_url"], "pidx": data["pidx"]}


@router.get("/khalti/callback")
async def khalti_callback(pidx: str):
    async with httpx.AsyncClient() as client:
        resp = await client.post(
            KHALTI_LOOKUP_URL,
            json={"pidx": pidx},
            headers={
                "Authorization": f"key {KHALTI_SECRET_KEY}",
                "Content-Type": "application/json",
            },
        )
        lookup_data = resp.json()

    if lookup_data.get("status") == "Completed":
        device_id = pending_khalti_payments.pop(pidx, None)
        credited_amount = int(lookup_data.get("total_amount", 0)) / 100  # back to NPR

        if device_id:
            db = SessionLocal()
            wallet = db.query(Wallet).filter(Wallet.device_id == device_id).first()
            if wallet:
                wallet.balance += credited_amount
            else:
                wallet = Wallet(device_id=device_id, balance=credited_amount)
                db.add(wallet)
            db.commit()
            db.close()

        return HTMLResponse("<h2>Payment verified! You can close this window.</h2>")
    else:
        return HTMLResponse(f"<h2>Payment not verified: {lookup_data}</h2>")


# ---- Mock payment simulator (reliable stand-in for the demo) ----
# Simulates a real payment gateway flow (WebView -> confirm -> wallet credited)
# without depending on third-party sandbox infrastructure.

@router.get("/pay/mock/initiate")
async def mock_pay_initiate(amount: float, device_id: str):
    html = f"""
    <html>
    <body style="font-family: sans-serif; text-align: center; padding: 40px;">
      <h2>Mock Payment Gateway</h2>
      <p>Amount: NPR {amount}</p>
      <p>This simulates a real payment confirmation screen.</p>
      <form action="/pay/mock/confirm" method="POST">
        <input type="hidden" name="device_id" value="{device_id}">
        <input type="hidden" name="amount" value="{amount}">
        <button type="submit" style="padding: 12px 24px; font-size: 16px; background: green; color: white; border: none; border-radius: 8px;">
          Confirm Payment
        </button>
      </form>
    </body>
    </html>
    """
    return HTMLResponse(content=html)


@router.post("/pay/mock/confirm")
async def mock_pay_confirm(device_id: str = Form(...), amount: float = Form(...)):
    db = SessionLocal()
    wallet = db.query(Wallet).filter(Wallet.device_id == device_id).first()
    if wallet:
        wallet.balance += amount
    else:
        wallet = Wallet(device_id=device_id, balance=amount)
        db.add(wallet)
    db.commit()
    new_balance = wallet.balance
    db.close()

    return HTMLResponse(
        f"<h2>Payment successful! NPR {amount} added.</h2>"
        f"<p>New balance: NPR {new_balance}</p>"
    )
