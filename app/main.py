import os

from fastapi import FastAPI

APP_VERSION = os.getenv("APP_VERSION", "dev")

app = FastAPI(
    title="Pipeline-Zero",
    description="A simple FastAPI application for demonstration purposes.",
    version=APP_VERSION,
)


@app.get("/health")
def health():
    return {"status": "ok", "message": "Pipeline-Zero is running successfully."}


@app.get("/version")
def version():
    return {"version": APP_VERSION}