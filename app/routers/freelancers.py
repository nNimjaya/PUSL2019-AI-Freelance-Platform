"""ROLE 2 - Freelancer module (FastAPI router).

Mounted by main.py as   app.include_router(freelancers.router, prefix="/freelancers")

Pages
  GET  /freelancers/                         list + search / filter
  GET  /freelancers/new  | POST /new         register a freelancer
  GET  /freelancers/{id}                     profile, AI skills, AI services
  GET  /freelancers/{id}/edit | POST /edit   edit profile
  POST /freelancers/{id}/delete              delete (blocked by the DB if history exists)
  POST /freelancers/{id}/skills              add / update a skill   (many skills per freelancer)
  POST /freelancers/{id}/skills/{sid}/remove
  POST /freelancers/{id}/services            add a service          (many services per freelancer)
  POST /freelancers/{id}/services/{svc}/delete

Tables used (Role 1 schema): Freelancers, AI_Skills, Freelancer_Skills, AI_Services.
Function used: dbo.fn_CalculatePlatformFee (Role 2 UDF, database/04a_...sql).

Design notes
  * Business rules stay in SQL Server (CHECK / UNIQUE / FK constraints); this file validates
    first for friendly messages, then shows any database error instead of crashing.
  * Verification (Freelancers.IsVerified) is an admin action handled in routers/admin.py.
  * Passwords are stored as salted PBKDF2-SHA256 ("pbkdf2$salt$hash") using only the stdlib.
"""
import hashlib
import re
import secrets
from decimal import Decimal, InvalidOperation
from urllib.parse import quote_plus

from fastapi import APIRouter, Form, Request
from fastapi.responses import HTMLResponse, RedirectResponse
from fastapi.templating import Jinja2Templates

from app.db import get_connection

router = APIRouter()
templates = Jinja2Templates(directory="app/templates")

EMAIL_RE = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")
AVAILABILITY = ("Available", "Busy", "Inactive")          # matches the CHECK in Freelancers
PROFICIENCY = ("Beginner", "Intermediate", "Expert")      # matches the CHECK in Freelancer_Skills


def money(value):
    """Template filter: 1234.5 -> 1,234.50 ; None -> dash."""
    if value is None:
        return "—"
    if isinstance(value, (Decimal, float, int)):
        return f"{value:,.2f}"
    return value


templates.env.filters["money"] = money


# ------------------------------------------------------------------ DB helpers
def _as_dicts(cursor):
    columns = [c[0] for c in cursor.description]
    return [dict(zip(columns, row)) for row in cursor.fetchall()]


def fetch_all(sql, params=()):
    """SELECT -> list of dicts."""
    with get_connection() as conn:
        cursor = conn.cursor()
        cursor.execute(sql, params)
        return _as_dicts(cursor)


def fetch_one(sql, params=()):
    rows = fetch_all(sql, params)
    return rows[0] if rows else None


def run(sql, params=()):
    """INSERT / UPDATE / DELETE with commit."""
    with get_connection() as conn:
        cursor = conn.cursor()
        cursor.execute(sql, params)
        conn.commit()


def insert_returning_id(sql, params=()):
    """INSERT ... OUTPUT INSERTED.<id> -> the new id."""
    with get_connection() as conn:
        cursor = conn.cursor()
        cursor.execute(sql, params)
        new_id = cursor.fetchone()[0]
        conn.commit()
        return new_id


# --------------------------------------------------------------- misc helpers
def hash_password(password: str) -> str:
    salt = secrets.token_hex(8)
    digest = hashlib.pbkdf2_hmac("sha256", password.encode(), salt.encode(), 100_000).hex()
    return f"pbkdf2${salt}${digest}"


def go(path, ok=None, error=None):
    """Redirect (POST -> GET) carrying a success or error message in the query string."""
    if ok:
        path += f"?ok={quote_plus(ok)}"
    elif error:
        path += f"?error={quote_plus(error)}"
    return RedirectResponse(url=path, status_code=303)


def friendly(exc):
    """Turn raw SQL Server errors into readable messages."""
    text = str(exc)
    low = text.lower()
    if "unique" in low or "duplicate" in low:
        return "That value already exists (for example the e-mail is already registered)."
    if "reference constraint" in low or "foreign key" in low:
        return ("This record is used by other data (proposals, projects, payments...) "
                "so it cannot be removed.")
    if "check constraint" in low:
        return "One of the values is outside the allowed range."
    if "fn_calculateplatformfee" in low:
        return "Run database/04a_fn_CalculatePlatformFee.sql first."
    return f"Database error: {text}"


def validate_profile(full_name, email, hourly_rate, experience_years, availability):
    """Returns (clean_values_dict, list_of_error_messages)."""
    errors = []
    full_name, email = full_name.strip(), email.strip()
    if not full_name or len(full_name) > 100:
        errors.append("Full name is required (max 100 characters).")
    if not EMAIL_RE.match(email) or len(email) > 120:
        errors.append("Enter a valid e-mail address (max 120 characters).")
    try:
        rate = Decimal(hourly_rate.strip())
        if rate <= 0:
            raise InvalidOperation
    except (InvalidOperation, AttributeError):
        rate = None
        errors.append("Hourly rate must be a number greater than 0.")
    try:
        years = int(experience_years)
        if not 0 <= years <= 60:
            raise ValueError
    except ValueError:
        years = None
        errors.append("Experience must be a whole number between 0 and 60.")
    if availability not in AVAILABILITY:
        errors.append("Choose a valid availability status.")
    clean = dict(full_name=full_name, email=email, hourly_rate=rate,
                 experience_years=years, availability=availability)
    return clean, errors


def skill_choices():
    return fetch_all("SELECT SkillID, SkillName, DomainCategory FROM AI_Skills "
                     "ORDER BY DomainCategory, SkillName")


def render(request, name, context, status_code=200):
    return templates.TemplateResponse(request, name, context, status_code=status_code)


def not_found(what="Freelancer"):
    return HTMLResponse(f"{what} not found. <a href='/freelancers/'>Back to list</a>",
                        status_code=404)


# ================================================================= list / search
@router.get("/", response_class=HTMLResponse)
def list_freelancers(request: Request, q: str = "", availability: str = "",
                     verified: str = "", skill_id: int = 0, ok: str = "", error: str = ""):
    verified_filter = {"1": 1, "0": 0}.get(verified, -1)       # -1 = do not filter
    like = f"%{q.strip()}%"
    try:
        freelancers = fetch_all("""
            SELECT f.FreelancerID, f.FullName, f.Email, f.HourlyRate, f.ExperienceYears,
                   f.AvailabilityStatus, f.IsVerified,
                   (SELECT COUNT(*) FROM Freelancer_Skills fs
                     WHERE fs.FreelancerID = f.FreelancerID) AS SkillCount,
                   (SELECT COUNT(*) FROM AI_Services s
                     WHERE s.FreelancerID = f.FreelancerID)  AS ServiceCount
            FROM Freelancers f
            WHERE (? = '' OR f.FullName LIKE ? OR f.Email LIKE ?)
              AND (? = '' OR f.AvailabilityStatus = ?)
              AND (? = -1 OR f.IsVerified = ?)
              AND (? = 0 OR EXISTS (SELECT 1 FROM Freelancer_Skills x
                                     WHERE x.FreelancerID = f.FreelancerID AND x.SkillID = ?))
            ORDER BY f.FreelancerID DESC""",
            (q.strip(), like, like, availability, availability,
             verified_filter, verified_filter, skill_id, skill_id))
        skills = skill_choices()
    except Exception as exc:
        return HTMLResponse(f"Database error: {exc}", status_code=500)
    return render(request, "freelancers.html", dict(
        title="Freelancers", freelancers=freelancers, skills=skills, availability_options=AVAILABILITY,
        filters=dict(q=q, availability=availability, verified=verified, skill_id=skill_id),
        ok=ok, error=error))


# ============================================================== create / edit
@router.get("/new", response_class=HTMLResponse)
def new_form(request: Request):
    return render(request, "freelancer_form.html", dict(
        title="Register freelancer", mode="new", availability_options=AVAILABILITY,
        v=dict(availability="Available"), errors=[]))


@router.post("/new", response_class=HTMLResponse)
def create_freelancer(request: Request,
                      full_name: str = Form(...), email: str = Form(...),
                      password: str = Form(...), hourly_rate: str = Form(...),
                      experience_years: str = Form(...), availability: str = Form("Available")):
    clean, errors = validate_profile(full_name, email, hourly_rate, experience_years, availability)
    if len(password) < 8:
        errors.append("Password must be at least 8 characters.")
    if not errors:
        try:
            new_id = insert_returning_id("""
                INSERT INTO Freelancers (FullName, Email, PasswordHash, HourlyRate,
                                         ExperienceYears, AvailabilityStatus)
                OUTPUT INSERTED.FreelancerID
                VALUES (?, ?, ?, ?, ?, ?)""",
                (clean["full_name"], clean["email"], hash_password(password),
                 clean["hourly_rate"], clean["experience_years"], clean["availability"]))
            return go(f"/freelancers/{new_id}", ok="Freelancer registered. Add their AI skills and services below.")
        except Exception as exc:
            errors.append(friendly(exc))
    values = dict(full_name=full_name, email=email, hourly_rate=hourly_rate,
                  experience_years=experience_years, availability=availability)
    return render(request, "freelancer_form.html", dict(
        title="Register freelancer", mode="new", availability_options=AVAILABILITY,
        v=values, errors=errors), status_code=400)


@router.get("/{freelancer_id}/edit", response_class=HTMLResponse)
def edit_form(request: Request, freelancer_id: int):
    f = fetch_one("SELECT * FROM Freelancers WHERE FreelancerID = ?", (freelancer_id,))
    if not f:
        return not_found()
    values = dict(full_name=f["FullName"], email=f["Email"], hourly_rate=f["HourlyRate"],
                  experience_years=f["ExperienceYears"], availability=f["AvailabilityStatus"])
    return render(request, "freelancer_form.html", dict(
        title="Edit freelancer", mode="edit", freelancer_id=freelancer_id,
        availability_options=AVAILABILITY, v=values, errors=[]))


@router.post("/{freelancer_id}/edit", response_class=HTMLResponse)
def update_freelancer(request: Request, freelancer_id: int,
                      full_name: str = Form(...), email: str = Form(...),
                      hourly_rate: str = Form(...), experience_years: str = Form(...),
                      availability: str = Form(...)):
    clean, errors = validate_profile(full_name, email, hourly_rate, experience_years, availability)
    if not errors:
        try:
            run("""UPDATE Freelancers
                      SET FullName = ?, Email = ?, HourlyRate = ?,
                          ExperienceYears = ?, AvailabilityStatus = ?
                    WHERE FreelancerID = ?""",
                (clean["full_name"], clean["email"], clean["hourly_rate"],
                 clean["experience_years"], clean["availability"], freelancer_id))
            return go(f"/freelancers/{freelancer_id}", ok="Profile updated.")
        except Exception as exc:
            errors.append(friendly(exc))
    values = dict(full_name=full_name, email=email, hourly_rate=hourly_rate,
                  experience_years=experience_years, availability=availability)
    return render(request, "freelancer_form.html", dict(
        title="Edit freelancer", mode="edit", freelancer_id=freelancer_id,
        availability_options=AVAILABILITY, v=values, errors=errors), status_code=400)


@router.post("/{freelancer_id}/delete")
def delete_freelancer(freelancer_id: int):
    try:
        run("DELETE FROM Freelancers WHERE FreelancerID = ?", (freelancer_id,))
    except Exception as exc:
        return go(f"/freelancers/{freelancer_id}",
                  error=friendly(exc) + " Set the status to Inactive instead.")
    return go("/freelancers/", ok="Freelancer deleted.")


# ==================================================================== profile
@router.get("/{freelancer_id}", response_class=HTMLResponse)
def freelancer_detail(request: Request, freelancer_id: int, ok: str = "", error: str = ""):
    try:
        f = fetch_one("SELECT * FROM Freelancers WHERE FreelancerID = ?", (freelancer_id,))
        if not f:
            return not_found()
        skills = fetch_all("""
            SELECT fs.SkillID, k.SkillName, k.DomainCategory, fs.ProficiencyLevel
            FROM Freelancer_Skills fs
            JOIN AI_Skills k ON k.SkillID = fs.SkillID
            WHERE fs.FreelancerID = ?
            ORDER BY k.DomainCategory, k.SkillName""", (freelancer_id,))
        try:   # dbo.fn_CalculatePlatformFee is the Role 2 UDF
            services = fetch_all("""
                SELECT s.ServiceID, s.ServiceTitle, s.Description, s.BasePrice, s.DeliveryDays,
                       k.SkillName, k.DomainCategory,
                       dbo.fn_CalculatePlatformFee(s.BasePrice)                AS PlatformFee,
                       s.BasePrice - dbo.fn_CalculatePlatformFee(s.BasePrice)  AS Payout
                FROM AI_Services s
                JOIN AI_Skills k ON k.SkillID = s.SkillID
                WHERE s.FreelancerID = ?
                ORDER BY s.ServiceID""", (freelancer_id,))
        except Exception:      # UDF not created yet -> still show the page
            services = fetch_all("""
                SELECT s.ServiceID, s.ServiceTitle, s.Description, s.BasePrice, s.DeliveryDays,
                       k.SkillName, k.DomainCategory,
                       NULL AS PlatformFee, NULL AS Payout
                FROM AI_Services s
                JOIN AI_Skills k ON k.SkillID = s.SkillID
                WHERE s.FreelancerID = ?
                ORDER BY s.ServiceID""", (freelancer_id,))
            error = error or "Fee column is empty: run database/04a_fn_CalculatePlatformFee.sql."
        all_skills = skill_choices()
    except Exception as exc:
        return HTMLResponse(f"Database error: {exc}", status_code=500)
    return render(request, "freelancer_detail.html", dict(
        title=f["FullName"], f=f, skills=skills, services=services, all_skills=all_skills,
        proficiency_options=PROFICIENCY, ok=ok, error=error))


# ===================================================================== skills
@router.post("/{freelancer_id}/skills")
def add_skill(freelancer_id: int, skill_id: int = Form(...), proficiency: str = Form(...)):
    if proficiency not in PROFICIENCY:
        return go(f"/freelancers/{freelancer_id}", error="Choose a valid proficiency level.")
    try:   # upsert: update the level if the freelancer already has the skill
        run("""
            IF EXISTS (SELECT 1 FROM Freelancer_Skills WHERE FreelancerID = ? AND SkillID = ?)
                UPDATE Freelancer_Skills SET ProficiencyLevel = ?
                 WHERE FreelancerID = ? AND SkillID = ?
            ELSE
                INSERT INTO Freelancer_Skills (FreelancerID, SkillID, ProficiencyLevel)
                VALUES (?, ?, ?)""",
            (freelancer_id, skill_id, proficiency,
             freelancer_id, skill_id, freelancer_id, skill_id, proficiency))
    except Exception as exc:
        return go(f"/freelancers/{freelancer_id}", error=friendly(exc))
    return go(f"/freelancers/{freelancer_id}", ok="Skill saved.")


@router.post("/{freelancer_id}/skills/{skill_id}/remove")
def remove_skill(freelancer_id: int, skill_id: int):
    try:
        run("DELETE FROM Freelancer_Skills WHERE FreelancerID = ? AND SkillID = ?",
            (freelancer_id, skill_id))
    except Exception as exc:
        return go(f"/freelancers/{freelancer_id}", error=friendly(exc))
    return go(f"/freelancers/{freelancer_id}", ok="Skill removed.")


# =================================================================== services
@router.post("/{freelancer_id}/services")
def add_service(freelancer_id: int, skill_id: int = Form(...), title: str = Form(...),
                description: str = Form(""), base_price: str = Form(...),
                delivery_days: int = Form(...)):
    title, description = title.strip(), description.strip()
    try:
        price = Decimal(base_price.strip())
        if price <= 0:
            raise InvalidOperation
    except (InvalidOperation, AttributeError):
        return go(f"/freelancers/{freelancer_id}", error="Base price must be greater than 0.")
    if not title or len(title) > 150 or len(description) > 500 or delivery_days <= 0:
        return go(f"/freelancers/{freelancer_id}",
                  error="Enter a title (max 150), a description (max 500) and delivery days above 0.")
    try:
        run("""INSERT INTO AI_Services (FreelancerID, SkillID, ServiceTitle, Description,
                                        BasePrice, DeliveryDays)
               VALUES (?, ?, ?, ?, ?, ?)""",
            (freelancer_id, skill_id, title, description or None, price, delivery_days))
    except Exception as exc:
        return go(f"/freelancers/{freelancer_id}", error=friendly(exc))
    return go(f"/freelancers/{freelancer_id}", ok="Service added.")


@router.post("/{freelancer_id}/services/{service_id}/delete")
def delete_service(freelancer_id: int, service_id: int):
    try:
        run("DELETE FROM AI_Services WHERE ServiceID = ? AND FreelancerID = ?",
            (service_id, freelancer_id))
    except Exception as exc:
        return go(f"/freelancers/{freelancer_id}", error=friendly(exc))
    return go(f"/freelancers/{freelancer_id}", ok="Service deleted.")
