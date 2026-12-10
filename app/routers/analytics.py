from fastapi import APIRouter, Form, Request
from fastapi.responses import HTMLResponse, RedirectResponse
from fastapi.templating import Jinja2Templates
from app.db import get_connection

router = APIRouter(prefix="/analytics", tags=["Payments, Reviews & Analytics"])
templates = Jinja2Templates(directory="app/templates")


@router.get("/", response_class=HTMLResponse)
def analytics_dashboard(
    request: Request,
    start_date: str | None = None,
    end_date: str | None = None,
):
    payment_rows = []
    skill_revenue_rows = []
    report_rows = []
    assignments = []
    reviews = []
    error_msg = None
    success_msg = request.query_params.get("msg")

    try:
        with get_connection() as conn:
            cur = conn.cursor()

            # Payment summary view
            cur.execute("SELECT * FROM dbo.vw_ProjectPaymentSummary ORDER BY ProjectID")
            payment_rows = cur.fetchall()

            # Skill/service revenue view for Chart.js
            cur.execute(
                """
                SELECT SkillName, TotalBilledAmount, TotalPlatformFee
                FROM dbo.vw_AIServiceRevenueReport
                ORDER BY SkillName
                """
            )
            skill_revenue_rows = cur.fetchall()

            # Active assignments dropdown for logging a payment or review
            cur.execute(
                """
                SELECT pa.AssignmentID, p.Title, f.FullName, pa.AgreedAmount
                FROM dbo.Project_Assignments pa
                INNER JOIN dbo.Projects p ON pa.ProjectID = p.ProjectID
                INNER JOIN dbo.Freelancers f ON pa.FreelancerID = f.FreelancerID
                ORDER BY pa.AssignmentID DESC
                """
            )
            assignments = cur.fetchall()

            # Recent reviews with freelancer average rating via UDF
            cur.execute(
                """
                SELECT r.ReviewID, p.Title, f.FullName, r.Rating,
                       dbo.fn_GetFreelancerAvgRating(f.FreelancerID) AS FreelancerAvg,
                       r.Comment
                FROM dbo.Reviews r
                INNER JOIN dbo.Project_Assignments pa ON r.AssignmentID = pa.AssignmentID
                INNER JOIN dbo.Projects p ON pa.ProjectID = p.ProjectID
                INNER JOIN dbo.Freelancers f ON pa.FreelancerID = f.FreelancerID
                ORDER BY r.ReviewID DESC
                """
            )
            reviews = cur.fetchall()

            # Stored procedure revenue report
            s_date = start_date if start_date else None
            e_date = end_date if end_date else None
            cur.execute("EXEC dbo.sp_GenerateRevenueReport ?, ?", (s_date, e_date))
            report_rows = cur.fetchall()

    except Exception as exc:
        error_msg = f"Could not load analytics data: {exc}"

    chart_labels = [row[0] for row in skill_revenue_rows]
    chart_billed = [float(row[1] or 0) for row in skill_revenue_rows]
    chart_fees = [float(row[2] or 0) for row in skill_revenue_rows]

    return templates.TemplateResponse(
        request,
        "analytics.html",
        {
            "payment_rows": payment_rows,
            "assignments": assignments,
            "reviews": reviews,
            "report_rows": report_rows,
            "start_date": start_date or "",
            "end_date": end_date or "",
            "chart_labels": chart_labels,
            "chart_billed": chart_billed,
            "chart_fees": chart_fees,
            "error_msg": error_msg,
            "success_msg": success_msg,
        },
    )


@router.post("/payments/add")
def record_payment(
    assignment_id: int = Form(...),
    amount_paid: float = Form(...),
    payment_method: str = Form("Bank Transfer"),
):
    method_map = {"Card": "Credit Card", "Escrow Release": "Escrow"}
    clean_method = method_map.get(payment_method, payment_method)
    try:
        with get_connection() as conn:
            cur = conn.cursor()
            cur.execute(
                """
                INSERT INTO dbo.Payments (AssignmentID, AmountPaid, PlatformFee, PaymentMethod)
                VALUES (?, ?, dbo.fn_CalculatePlatformFee(?), ?)
                """,
                (assignment_id, amount_paid, amount_paid, clean_method),
            )
            conn.commit()
        return RedirectResponse(url="/analytics/?msg=Payment+recorded+successfully", status_code=303)
    except Exception as exc:
        return RedirectResponse(url=f"/analytics/?msg=Payment+error:+{exc}", status_code=303)


@router.post("/reviews/add")
def add_review(
    assignment_id: int = Form(...),
    rating_score: int = Form(...),
    comments: str = Form(""),
):
    try:
        with get_connection() as conn:
            cur = conn.cursor()
            cur.execute(
                """
                SELECT p.ClientID, pa.FreelancerID
                FROM dbo.Project_Assignments pa
                INNER JOIN dbo.Projects p ON pa.ProjectID = p.ProjectID
                WHERE pa.AssignmentID = ?
                """,
                (assignment_id,),
            )
            row = cur.fetchone()
            if not row:
                return RedirectResponse(url="/analytics/?msg=Assignment+not+found", status_code=303)
            cur.execute(
                """
                INSERT INTO dbo.Reviews (AssignmentID, ClientID, FreelancerID, Rating, Comment)
                VALUES (?, ?, ?, ?, ?)
                """,
                (assignment_id, row[0], row[1], rating_score, comments.strip() or None),
            )
            conn.commit()
        return RedirectResponse(url="/analytics/?msg=Review+submitted+successfully", status_code=303)
    except Exception as exc:
        return RedirectResponse(url=f"/analytics/?msg=Review+error:+{exc}", status_code=303)