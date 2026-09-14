import os
import httpx


def send_otp_email(to_email: str, otp: str):
    """
    Sends the signup OTP via Brevo's transactional email API (HTTPS),
    rather than SMTP - Render's free web-service tier blocks outbound
    SMTP ports (25, 465, 587), so a direct Gmail SMTP connection would fail.
    """
    BREVO_API_KEY = os.environ.get("BREVO_API_KEY")

    response = httpx.post(
        "https://api.brevo.com/v3/smtp/email",
        headers={
            "api-key": BREVO_API_KEY,
            "Content-Type": "application/json",
        },
        json={
            "sender": {"name": "BusAm", "email": "rajbackup12345@gmail.com"},
            "to": [{"email": to_email}],
            "subject": "BusAm - Verify your email",
            "textContent": f"Your BusAm verification code is: {otp}",
        },
    )
    response.raise_for_status()
