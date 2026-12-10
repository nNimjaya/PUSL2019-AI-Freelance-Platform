from fastapi import FastAPI, Request
from fastapi.responses import HTMLResponse
from fastapi.templating import Jinja2Templates
from app.routers import admin, freelancers, projects, proposals, analytics

app = FastAPI(title="AI Freelance Marketplace")
templates = Jinja2Templates(directory="app/templates")

app.include_router(admin.router, prefix="/admin", tags=["Admin"])
app.include_router(freelancers.router, prefix="/freelancers", tags=["Freelancers"])
app.include_router(projects.router, prefix="/projects", tags=["Projects"])
app.include_router(proposals.router, prefix="/proposals", tags=["Proposals"])
app.include_router(analytics.router)


@app.get("/", response_class=HTMLResponse)
def dashboard(request: Request):
    return templates.TemplateResponse(request, "base.html", {"title": "Dashboard"})