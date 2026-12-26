import stripe_routes
from fastapi import FastAPI
from database import init_db
import websocket_routes
import qr_routes
import wallet_routes
import payment_routes
import auth_routes
import student_id_routes
import debug_routes
import driver_routes                      # with the other imports
app = FastAPI()

# Creates all tables (users, wallets, ride_passes, student_verifications)
# in Postgres if they don't already exist.
init_db()

# ---- Wire up all route modules ----
app.include_router(websocket_routes.router)   # /ws/driver, /ws/passenger
app.include_router(qr_routes.router)          # /qr/scan, /qr/confirm_exit
app.include_router(wallet_routes.router)      # /wallet/*, /pass/*
app.include_router(payment_routes.router)     # /khalti/*, /pay/mock/*
app.include_router(auth_routes.router)        # /signup, /verify-otp, /login
app.include_router(student_id_routes.router)  # /student-id/*, /admin/student-id/*
app.include_router(debug_routes.router)       # /admin/debug/*
app.include_router(stripe_routes.router)
app.include_router(driver_routes.router)  # with the other routers
