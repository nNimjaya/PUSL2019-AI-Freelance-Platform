from fastapi import FastAPI, Request
from fastapi.responses import HTMLResponse
from fastapi.templating import Jinja2Templates
from app.routers import admin, freelancers, projects, proposals

app = FastAPI(title="AI Freelance Marketplace")
templates = Jinja2Templates(directory="app/templates")

app.include_router(admin.router, prefix="/admin", tags=["Admin"])
app.include_router(freelancers.router, prefix="/freelancers", tags=["Freelancers"])
app.include_router(projects.router, prefix="/projects", tags=["Projects"])
app.include_router(proposals.router, prefix="/proposals", tags=["Proposals"])

# Teammates lage routers hadunama mewa uncomment karanna:
# from app.routers import proposals, analytics, disputes
# app.include_router(proposals.router, prefix="/proposals", tags=["Proposals"])
# app.include_router(analytics.router, prefix="/analytics", tags=["Analytics"])
# app.include_router(disputes.router, prefix="/disputes", tags=["Disputes"])

@app.get("/", response_class=HTMLResponse)
def dashboard(request: Request):
    return templates.TemplateResponse(request, "base.html", {"title": "Dashboard"})
