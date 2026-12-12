from fastapi import APIRouter

router = APIRouter(tags=["santé"])


@router.get("/health")
def health() -> dict[str, str]:
    """Route publique (sans jeton)."""
    return {"status": "ok"}
