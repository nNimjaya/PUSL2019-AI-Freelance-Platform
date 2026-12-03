from fastapi import APIRouter, Request, Form
from fastapi.responses import HTMLResponse, RedirectResponse
from fastapi.templating import Jinja2Templates
from app.db import get_connection

router = APIRouter()
templates = Jinja2Templates(directory="app/templates")

@router.get("/", response_class=HTMLResponse)
def admin_panel(request: Request):
    skills = []
    freelancers = []
    try:
        with get_connection() as conn:
            cursor = conn.cursor()
            cursor.execute("SELECT SkillID, SkillName, DomainCategory FROM AI_Skills ORDER BY SkillID DESC")
            skills = cursor.fetchall()

            cursor.execute("SELECT FreelancerID, FullName, Email, HourlyRate, IsVerified, AvailabilityStatus FROM Freelancers ORDER BY FreelancerID DESC")
            freelancers = cursor.fetchall()
    except Exception as e:
        return HTMLResponse(f"Database error: {e}", status_code=500)

    return templates.TemplateResponse(
        "admin.html",
        {"request": request, "skills": skills, "freelancers": freelancers}
    )

@router.post("/skills/add")
def add_skill(skill_name: str = Form(...), domain_category: str = Form(...)):
    with get_connection() as conn:
        cursor = conn.cursor()
        cursor.execute(
            "INSERT INTO AI_Skills (SkillName, DomainCategory) VALUES (?, ?)",
            (skill_name.strip(), domain_category)
        )
        conn.commit()
    return RedirectResponse(url="/admin/", status_code=303)

@router.post("/freelancers/{freelancer_id}/verify")
def verify_freelancer(freelancer_id: int):
    with get_connection() as conn:
        cursor = conn.cursor()
        cursor.execute(
            "UPDATE Freelancers SET IsVerified = 1 WHERE FreelancerID = ?",
            (freelancer_id,)
        )
        conn.commit()
    return RedirectResponse(url="/admin/", status_code=303)