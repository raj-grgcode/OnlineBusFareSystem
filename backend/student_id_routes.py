from datetime import date
from fastapi import APIRouter
from pydantic import BaseModel
from database import SessionLocal, StudentVerification

router = APIRouter()


def is_student_verified(device_id: str) -> bool:
    db = SessionLocal()
    record = db.query(StudentVerification).filter(
        StudentVerification.device_id == device_id
    ).first()
    db.close()
    if not record or record.status != "approved" or not record.expiry_date:
        return False
    return date.fromisoformat(record.expiry_date) >= date.today()


class SubmitIdRequest(BaseModel):
    device_id: str
    image_base64: str


@router.post("/student-id/submit")
async def submit_student_id(req: SubmitIdRequest):
    db = SessionLocal()
    record = db.query(StudentVerification).filter(
        StudentVerification.device_id == req.device_id
    ).first()
    if record:
        record.status = "pending"
        record.image_base64 = req.image_base64
        record.expiry_date = None
    else:
        record = StudentVerification(
            device_id=req.device_id, status="pending", image_base64=req.image_base64
        )
        db.add(record)
    db.commit()
    db.close()
    return {"success": True, "message": "ID submitted, pending review."}


@router.get("/student-id/status/{device_id}")
async def get_student_id_status(device_id: str):
    db = SessionLocal()
    record = db.query(StudentVerification).filter(
        StudentVerification.device_id == device_id
    ).first()
    db.close()
    if not record:
        return {"status": "none"}
    verified = (
        record.status == "approved"
        and record.expiry_date
        and date.fromisoformat(record.expiry_date) >= date.today()
    )
    return {"status": record.status, "expiry_date": record.expiry_date, "verified": verified}


@router.get("/admin/student-id/pending")
async def list_pending_student_ids():
    db = SessionLocal()
    records = db.query(StudentVerification).filter(
        StudentVerification.status == "pending"
    ).all()
    db.close()
    return {
        "pending": {
            r.device_id: {"image_base64": r.image_base64} for r in records
        }
    }


class ApproveIdRequest(BaseModel):
    device_id: str
    expiry_date: str


@router.post("/admin/student-id/approve")
async def approve_student_id(req: ApproveIdRequest):
    db = SessionLocal()
    record = db.query(StudentVerification).filter(
        StudentVerification.device_id == req.device_id
    ).first()
    if not record:
        db.close()
        return {"success": False, "message": "No submission found"}
    record.status = "approved"
    record.expiry_date = req.expiry_date
    db.commit()
    db.close()
    return {"success": True, "message": "Approved"}


class RejectIdRequest(BaseModel):
    device_id: str


@router.post("/admin/student-id/reject")
async def reject_student_id(req: RejectIdRequest):
    db = SessionLocal()
    record = db.query(StudentVerification).filter(
        StudentVerification.device_id == req.device_id
    ).first()
    if not record:
        db.close()
        return {"success": False, "message": "No submission found"}
    record.status = "rejected"
    db.commit()
    db.close()
    return {"success": True, "message": "Rejected"}
