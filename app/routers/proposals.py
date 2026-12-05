from decimal import Decimal, InvalidOperation
from fastapi import APIRouter, Form, Request
from fastapi.responses import HTMLResponse, RedirectResponse
from fastapi.templating import Jinja2Templates
from app.db import get_connection

router = APIRouter()
templates = Jinja2Templates(directory="app/templates")


def _rows_to_dicts(cursor) -> list[dict]:
    columns = [col[0] for col in cursor.description]
    return [dict(zip(columns, row)) for row in cursor.fetchall()]


@router.get("/", response_class=HTMLResponse)
def proposals_page(request: Request, message: str | None = None, error: str | None = None):
    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor()

        cur.execute(
            """
            SELECT ProjectID, Title, Budget, Status, Deadline
            FROM Projects
            ORDER BY ProjectID DESC
            """
        )
        projects = _rows_to_dicts(cur)

        cur.execute(
            """
            SELECT FreelancerID, FullName, HourlyRate, AvailabilityStatus
            FROM Freelancers
            ORDER BY FullName
            """
        )
        freelancers = _rows_to_dicts(cur)

        cur.execute(
            """
            SELECT
                pr.ProposalID,
                pr.ProjectID,
                p.Title AS ProjectTitle,
                p.Status AS ProjectStatus,
                pr.FreelancerID,
                f.FullName AS FreelancerName,
                pr.BidAmount,
                pr.EstimatedDays,
                pr.CoverNote,
                pr.ProposalStatus,
                pr.SubmittedAt
            FROM Proposals pr
            INNER JOIN Projects p ON pr.ProjectID = p.ProjectID
            INNER JOIN Freelancers f ON pr.FreelancerID = f.FreelancerID
            ORDER BY pr.ProposalID DESC
            """
        )
        proposals = _rows_to_dicts(cur)

        cur.execute(
            """
            SELECT
                pa.AssignmentID,
                pa.ProjectID,
                p.Title AS ProjectTitle,
                pa.FreelancerID,
                f.FullName AS FreelancerName,
                pa.ProposalID,
                pa.AgreedAmount,
                pa.StartDate,
                pa.PaymentStatus
            FROM Project_Assignments pa
            INNER JOIN Projects p ON pa.ProjectID = p.ProjectID
            INNER JOIN Freelancers f ON pa.FreelancerID = f.FreelancerID
            ORDER BY pa.AssignmentID DESC
            """
        )
        assignments = _rows_to_dicts(cur)

        cur.execute("SELECT * FROM vw_FreelancerProjectSummary ORDER BY FreelancerID")
        freelancer_summary = _rows_to_dicts(cur)

        cur.execute("SELECT * FROM vw_ClientProjectSummary ORDER BY ClientID")
        client_summary = _rows_to_dicts(cur)

        cur.execute(
            """
            SELECT TOP 15 AuditID, ProjectID, OldStatus, NewStatus, OldBudget, NewBudget, ChangedAt
            FROM Project_Audit_Log
            ORDER BY AuditID DESC
            """
        )
        audit_logs = _rows_to_dicts(cur)

        return templates.TemplateResponse(
            request,
            "proposals.html",
            {
                "title": "Proposals & Assignments",
                "projects": projects,
                "freelancers": freelancers,
                "proposals": proposals,
                "assignments": assignments,
                "freelancer_summary": freelancer_summary,
                "client_summary": client_summary,
                "audit_logs": audit_logs,
                "message": message,
                "error": error,
            },
        )
    except Exception as exc:
        return templates.TemplateResponse(
            request,
            "proposals.html",
            {
                "title": "Proposals & Assignments",
                "projects": [],
                "freelancers": [],
                "proposals": [],
                "assignments": [],
                "freelancer_summary": [],
                "client_summary": [],
                "audit_logs": [],
                "message": None,
                "error": f"Database error: {exc}",
            },
        )
    finally:
        if conn:
            conn.close()


@router.post("/create")
def create_proposal(
    project_id: int = Form(...),
    freelancer_id: int = Form(...),
    bid_amount: str = Form(...),
    estimated_days: int = Form(...),
    cover_note: str = Form(""),
):
    conn = None
    try:
        amount = Decimal(bid_amount)
        if amount <= 0 or estimated_days <= 0:
            return RedirectResponse(
                url="/proposals/?error=Bid+amount+and+estimated+days+must+be+positive.",
                status_code=303,
            )

        conn = get_connection()
        cur = conn.cursor()
        cur.execute(
            """
            INSERT INTO Proposals (ProjectID, FreelancerID, BidAmount, EstimatedDays, CoverNote, ProposalStatus)
            VALUES (?, ?, ?, ?, ?, 'Pending')
            """,
            (project_id, freelancer_id, amount, estimated_days, cover_note.strip() or None),
        )
        conn.commit()
        return RedirectResponse(
            url="/proposals/?message=Proposal+submitted+successfully.",
            status_code=303,
        )
    except InvalidOperation:
        return RedirectResponse(url="/proposals/?error=Invalid+bid+amount.", status_code=303)
    except Exception as exc:
        if conn:
            conn.rollback()
        return RedirectResponse(
            url=f"/proposals/?error=Could+not+submit+proposal:+{exc}",
            status_code=303,
        )
    finally:
        if conn:
            conn.close()


@router.post("/{proposal_id}/status")
def update_proposal_status(proposal_id: int, status: str = Form(...)):
    if status not in ("Pending", "Accepted", "Rejected"):
        return RedirectResponse(url="/proposals/?error=Invalid+status+value.", status_code=303)

    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor()
        cur.execute(
            "UPDATE Proposals SET ProposalStatus = ? WHERE ProposalID = ?",
            (status, proposal_id),
        )
        conn.commit()
        return RedirectResponse(
            url=f"/proposals/?message=Proposal+%23{proposal_id}+marked+as+{status}.",
            status_code=303,
        )
    except Exception as exc:
        if conn:
            conn.rollback()
        return RedirectResponse(
            url=f"/proposals/?error=Failed+to+update+status:+{exc}",
            status_code=303,
        )
    finally:
        if conn:
            conn.close()


@router.post("/{proposal_id}/assign")
def assign_proposal(proposal_id: int):
    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor()

        cur.execute(
            """
            SELECT ProjectID, FreelancerID, BidAmount
            FROM Proposals
            WHERE ProposalID = ?
            """,
            (proposal_id,),
        )
        row = cur.fetchone()
        if not row:
            return RedirectResponse(url="/proposals/?error=Proposal+not+found.", status_code=303)

        project_id, freelancer_id, bid_amount = row[0], row[1], row[2]

        cur.execute(
            "SELECT Status FROM Projects WHERE ProjectID = ?",
            (project_id,),
        )
        proj = cur.fetchone()
        if not proj:
            return RedirectResponse(url="/proposals/?error=Project+not+found.", status_code=303)
        if proj[0] != "Open":
            return RedirectResponse(
                url=f"/proposals/?error=Project+%23{project_id}+is+already+{proj[0]}.",
                status_code=303,
            )

        cur.execute(
            "UPDATE Proposals SET ProposalStatus = 'Accepted' WHERE ProposalID = ?",
            (proposal_id,),
        )
        cur.execute(
            """
            UPDATE Proposals
            SET ProposalStatus = 'Rejected'
            WHERE ProjectID = ? AND ProposalID <> ? AND ProposalStatus = 'Pending'
            """,
            (project_id, proposal_id),
        )
        cur.execute(
            """
            INSERT INTO Project_Assignments (ProjectID, FreelancerID, ProposalID, AgreedAmount, PaymentStatus)
            VALUES (?, ?, ?, ?, 'Unpaid')
            """,
            (project_id, freelancer_id, proposal_id, bid_amount),
        )
        cur.execute(
            "UPDATE Projects SET Status = 'In Progress' WHERE ProjectID = ?",
            (project_id,),
        )
        conn.commit()
        return RedirectResponse(
            url=f"/proposals/?message=Freelancer+assigned+to+Project+%23{project_id}.",
            status_code=303,
        )
    except Exception as exc:
        if conn:
            conn.rollback()
        return RedirectResponse(
            url=f"/proposals/?error=Assignment+failed:+{exc}",
            status_code=303,
        )
    finally:
        if conn:
            conn.close()