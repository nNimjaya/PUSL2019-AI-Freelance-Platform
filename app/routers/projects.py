"""ROLE 3 - Projects & Skill-Matching module (FastAPI router).

Tables used: Projects, Project_Required_Skills, Clients, AI_Skills, Freelancers, Freelancer_Skills, Reviews.
Stored Procedures used: dbo.sp_RegisterProject, dbo.sp_MatchFreelancersBySkill (database/05a_projects_procedures.sql).
"""
import hashlib
import re
import secrets
from datetime import date
from decimal import Decimal, InvalidOperation
from urllib.parse import quote_plus

from fastapi import APIRouter, Form, Request
from fastapi.responses import HTMLResponse, RedirectResponse
from fastapi.templating import Jinja2Templates

from app.db import get_connection

router = APIRouter()
templates = Jinja2Templates(directory="app/templates")

EMAIL_RE = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")
STATUS_OPTIONS = ("Open", "In Progress", "Completed", "Cancelled")
PROFICIENCY = ("Beginner", "Intermediate", "Expert")


def money(value):
    """Template filter: 4500 -> 4,500.00 ; None -> dash."""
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
    with get_connection() as conn:
        cursor = conn.cursor()
        cursor.execute(sql, params)
        return _as_dicts(cursor)


def fetch_one(sql, params=()):
    rows = fetch_all(sql, params)
    return rows[0] if rows else None


def run(sql, params=()):
    with get_connection() as conn:
        cursor = conn.cursor()
        cursor.execute(sql, params)
        conn.commit()


# --------------------------------------------------------------- misc helpers
def hash_password(password: str) -> str:
    salt = secrets.token_hex(8)
    digest = hashlib.pbkdf2_hmac("sha256", password.encode(), salt.encode(), 100_000).hex()
    return f"pbkdf2${salt}${digest}"


def go(path, ok=None, error=None):
    if ok:
        path += f"?ok={quote_plus(ok)}"
    elif error:
        path += f"?error={quote_plus(error)}"
    return RedirectResponse(url=path, status_code=303)


def friendly(exc):
    text = str(exc)
    low = text.lower()
    if "unique" in low or "duplicate" in low:
        return "That record already exists (for example, the email is already registered)."
    if "reference constraint" in low or "foreign key" in low:
        return "This project is linked to an assignment or payment, so it cannot be deleted."
    if "check constraint" in low:
        return "One of the submitted values is outside the allowed range."
    if "sp_registerproject" in low or "sp_matchfreelancersbyskill" in low:
        return "Run database/05a_projects_procedures.sql in SSMS first."
    return f"Database error: {text}"


def client_choices():
    return fetch_all(
        "SELECT ClientID, FullName, CompanyName, Country FROM Clients ORDER BY FullName"
    )


def skill_choices():
    return fetch_all(
        "SELECT SkillID, SkillName, DomainCategory FROM AI_Skills ORDER BY DomainCategory, SkillName"
    )


def render(request, name, context, status_code=200):
    return templates.TemplateResponse(request, name, context, status_code=status_code)


def not_found():
    return HTMLResponse(
        "Project not found. <a href='/projects/'>Back to projects</a>",
        status_code=404,
    )


# ============================================================== list / search
@router.get("/", response_class=HTMLResponse)
def list_projects(
    request: Request,
    q: str = "",
    status: str = "",
    client_id: int = 0,
    skill_id: int = 0,
    ok: str = "",
    error: str = "",
):
    like = f"%{q.strip()}%"
    try:
        projects = fetch_all(
            """
            SELECT p.ProjectID, p.Title, p.Budget, p.Deadline, p.Status, p.CreatedAt,
                   c.ClientID, c.FullName AS ClientName, c.CompanyName,
                   (SELECT COUNT(*) FROM Project_Required_Skills prs
                     WHERE prs.ProjectID = p.ProjectID) AS SkillCount,
                   (SELECT COUNT(*) FROM Proposals pr
                     WHERE pr.ProjectID = p.ProjectID) AS ProposalCount
            FROM Projects p
            INNER JOIN Clients c ON c.ClientID = p.ClientID
            WHERE (? = '' OR p.Title LIKE ? OR c.FullName LIKE ? OR ISNULL(c.CompanyName, '') LIKE ?)
              AND (? = '' OR p.Status = ?)
              AND (? = 0  OR p.ClientID = ?)
              AND (? = 0  OR EXISTS (
                    SELECT 1 FROM Project_Required_Skills x
                     WHERE x.ProjectID = p.ProjectID AND x.SkillID = ?
                  ))
            ORDER BY p.ProjectID DESC
            """,
            (
                q.strip(), like, like, like,
                status, status,
                client_id, client_id,
                skill_id, skill_id,
            ),
        )
        clients = client_choices()
        skills = skill_choices()
    except Exception as exc:
        return HTMLResponse(f"Database error: {exc}", status_code=500)

    return render(
        request,
        "projects.html",
        dict(
            title="AI Projects",
            projects=projects,
            clients=clients,
            skills=skills,
            status_options=STATUS_OPTIONS,
            filters=dict(q=q, status=status, client_id=client_id, skill_id=skill_id),
            ok=ok,
            error=error,
        ),
    )


# ========================================================= register a client
@router.post("/clients/new")
def create_client(
    full_name: str = Form(...),
    company_name: str = Form(""),
    email: str = Form(...),
    password: str = Form(...),
    country: str = Form(...),
):
    full_name = full_name.strip()
    company_name = company_name.strip() or None
    email = email.strip()
    country = country.strip()

    if not full_name or len(full_name) > 100:
        return go("/projects/", error="Client full name is required (max 100 characters).")
    if not EMAIL_RE.match(email) or len(email) > 120:
        return go("/projects/", error="Enter a valid client email address.")
    if len(password) < 8:
        return go("/projects/", error="Client password must be at least 8 characters.")
    if not country or len(country) > 60:
        return go("/projects/", error="Country is required (max 60 characters).")

    try:
        run(
            """INSERT INTO Clients (FullName, CompanyName, Email, PasswordHash, Country)
               VALUES (?, ?, ?, ?, ?)""",
            (full_name, company_name, email, hash_password(password), country),
        )
    except Exception as exc:
        return go("/projects/", error=friendly(exc))

    return go("/projects/", ok=f"Client '{full_name}' registered.")


# ======================================================= post a new project
@router.get("/new", response_class=HTMLResponse)
def new_project_form(request: Request):
    try:
        clients = client_choices()
        skills = skill_choices()
    except Exception as exc:
        return HTMLResponse(f"Database error: {exc}", status_code=500)

    return render(
        request,
        "project_form.html",
        dict(
            title="Post AI Project",
            clients=clients,
            skills=skills,
            proficiency_options=PROFICIENCY,
            today=date.today().isoformat(),
            v={},
            selected_skills={},
            errors=[],
        ),
    )


@router.post("/new", response_class=HTMLResponse)
async def create_project(request: Request):
    form = await request.form()
    client_id_raw = str(form.get("client_id", "")).strip()
    title = str(form.get("title", "")).strip()
    description = str(form.get("description", "")).strip()
    budget_raw = str(form.get("budget", "")).strip()
    deadline_raw = str(form.get("deadline", "")).strip()
    selected_ids = form.getlist("skill_ids")

    errors = []
    client_id = None
    budget = None
    selected_skills = {}

    try:
        client_id = int(client_id_raw)
    except ValueError:
        errors.append("Select a valid client.")

    if not title or len(title) > 150:
        errors.append("Project title is required (max 150 characters).")
    if not description or len(description) > 1000:
        errors.append("Project description is required (max 1000 characters).")

    try:
        budget = Decimal(budget_raw)
        if budget <= 0:
            raise InvalidOperation
    except InvalidOperation:
        errors.append("Budget must be a number greater than 0.")

    try:
        deadline_date = date.fromisoformat(deadline_raw)
        if deadline_date < date.today():
            errors.append("Deadline must be today or a future date.")
    except ValueError:
        errors.append("Choose a valid deadline date.")

    # Build comma-separated 'SkillID:MinProficiency' list for sp_RegisterProject
    skill_pairs = []
    for sid_str in selected_ids:
        prof = str(form.get(f"prof_{sid_str}", "Intermediate")).strip()
        if prof not in PROFICIENCY:
            prof = "Intermediate"
        selected_skills[sid_str] = prof
        skill_pairs.append(f"{sid_str}:{prof}")

    if not skill_pairs:
        errors.append("Select at least one required AI skill.")

    if not errors:
        try:
            with get_connection() as conn:
                cursor = conn.cursor()
                cursor.execute(
                    """EXEC dbo.sp_RegisterProject
                           @ClientID = ?,
                           @Title = ?,
                           @Description = ?,
                           @Budget = ?,
                           @Deadline = ?,
                           @SkillList = ?""",
                    (
                        client_id,
                        title,
                        description,
                        budget,
                        deadline_raw,
                        ",".join(skill_pairs),
                    ),
                )
                row = cursor.fetchone()
                new_id = int(row[0])
                conn.commit()
            return go(
                f"/projects/{new_id}",
                ok="Project posted via sp_RegisterProject. Matching freelancers are ranked below.",
            )
        except Exception as exc:
            errors.append(friendly(exc))

    return render(
        request,
        "project_form.html",
        dict(
            title="Post AI Project",
            clients=client_choices(),
            skills=skill_choices(),
            proficiency_options=PROFICIENCY,
            today=date.today().isoformat(),
            v=dict(
                client_id=client_id_raw,
                title=title,
                description=description,
                budget=budget_raw,
                deadline=deadline_raw,
            ),
            selected_skills=selected_skills,
            errors=errors,
        ),
        status_code=400,
    )


# ============================================ project detail + skill matching
@router.get("/{project_id}", response_class=HTMLResponse)
def project_detail(
    request: Request,
    project_id: int,
    only_available: int = 1,
    only_verified: int = 0,
    ok: str = "",
    error: str = "",
):
    try:
        project = fetch_one(
            """
            SELECT p.*, c.FullName AS ClientName, c.CompanyName, c.Email AS ClientEmail, c.Country
            FROM Projects p
            INNER JOIN Clients c ON c.ClientID = p.ClientID
            WHERE p.ProjectID = ?
            """,
            (project_id,),
        )
        if not project:
            return not_found()

        req_skills = fetch_all(
            """
            SELECT prs.SkillID, k.SkillName, k.DomainCategory, prs.MinProficiency
            FROM Project_Required_Skills prs
            INNER JOIN AI_Skills k ON k.SkillID = prs.SkillID
            WHERE prs.ProjectID = ?
            ORDER BY k.DomainCategory, k.SkillName
            """,
            (project_id,),
        )

        # Call Role 3 Stored Procedure: dbo.sp_MatchFreelancersBySkill
        matches = []
        try:
            matches = fetch_all(
                """EXEC dbo.sp_MatchFreelancersBySkill
                       @ProjectID = ?,
                       @OnlyAvailable = ?,
                       @OnlyVerified = ?""",
                (project_id, 1 if only_available else 0, 1 if only_verified else 0),
            )
        except Exception as exc:
            error = error or friendly(exc)

        all_skills = skill_choices()
    except Exception as exc:
        return HTMLResponse(f"Database error: {exc}", status_code=500)

    return render(
        request,
        "project_detail.html",
        dict(
            title=project["Title"],
            p=project,
            req_skills=req_skills,
            matches=matches,
            all_skills=all_skills,
            status_options=STATUS_OPTIONS,
            proficiency_options=PROFICIENCY,
            only_available=only_available,
            only_verified=only_verified,
            ok=ok,
            error=error,
        ),
    )


# =========================================================== update / skills
@router.post("/{project_id}/status")
def update_status(project_id: int, status: str = Form(...)):
    if status not in STATUS_OPTIONS:
        return go(f"/projects/{project_id}", error="Choose a valid project status.")
    try:
        run("UPDATE Projects SET Status = ? WHERE ProjectID = ?", (status, project_id))
    except Exception as exc:
        return go(f"/projects/{project_id}", error=friendly(exc))
    return go(f"/projects/{project_id}", ok=f"Project status updated to '{status}'.")


@router.post("/{project_id}/skills")
def save_required_skill(
    project_id: int,
    skill_id: int = Form(...),
    min_proficiency: str = Form(...),
):
    if min_proficiency not in PROFICIENCY:
        return go(f"/projects/{project_id}", error="Choose a valid proficiency level.")
    try:
        run(
            """
            IF EXISTS (SELECT 1 FROM Project_Required_Skills WHERE ProjectID = ? AND SkillID = ?)
                UPDATE Project_Required_Skills SET MinProficiency = ?
                 WHERE ProjectID = ? AND SkillID = ?
            ELSE
                INSERT INTO Project_Required_Skills (ProjectID, SkillID, MinProficiency)
                VALUES (?, ?, ?)
            """,
            (
                project_id, skill_id, min_proficiency,
                project_id, skill_id,
                project_id, skill_id, min_proficiency,
            ),
        )
    except Exception as exc:
        return go(f"/projects/{project_id}", error=friendly(exc))
    return go(f"/projects/{project_id}", ok="Required skill saved. Match list refreshed.")


@router.post("/{project_id}/skills/{skill_id}/remove")
def remove_required_skill(project_id: int, skill_id: int):
    try:
        run(
            "DELETE FROM Project_Required_Skills WHERE ProjectID = ? AND SkillID = ?",
            (project_id, skill_id),
        )
    except Exception as exc:
        return go(f"/projects/{project_id}", error=friendly(exc))
    return go(f"/projects/{project_id}", ok="Required skill removed. Match list refreshed.")


@router.post("/{project_id}/delete")
def delete_project(project_id: int):
    try:
        run("DELETE FROM Projects WHERE ProjectID = ?", (project_id,))
    except Exception as exc:
        return go(f"/projects/{project_id}", error=friendly(exc))
    return go("/projects/", ok="Project deleted.")