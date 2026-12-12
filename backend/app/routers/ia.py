"""Enrôlement et reconnaissance (CONTRAT_API.md §3.8 et §5).

Les fichiers sont lus en mémoire, vérifiés (nombre, taille, type) puis
transmis au service IA ; ils ne sont jamais écrits sur disque ni en base.
"""

from typing import Annotated

from fastapi import APIRouter, File, Form, UploadFile

from ..deps import Admin, Prof, ServicesDep
from ..errors import ApiError
from ..schemas.ia import EnrolementOut, ReconnaissanceOut
from ..services.interfaces import Fichier

router = APIRouter(prefix="/api", tags=["IA"])

MO = 1024 * 1024
PHOTO_MAX = 8 * MO
AUDIO_MAX = 10 * MO
TYPES_PHOTO = {"image/jpeg", "image/png"}
EXT_PHOTO = (".jpg", ".jpeg", ".png")
TYPES_AUDIO = {
    "audio/wav", "audio/x-wav", "audio/wave", "audio/mp4", "audio/x-m4a", "audio/m4a",
    "audio/mpeg", "audio/mp3", "audio/ogg", "audio/aac", "audio/x-aac",
}
EXT_AUDIO = (".wav", ".m4a", ".mp3", ".ogg", ".aac")

Photos = Annotated[list[UploadFile], File(description="1 à 5 photos JPEG/PNG, 8 Mo max chacune")]
Audios = Annotated[list[UploadFile], File(description="Audios wav/m4a/mp3/ogg/aac, 10 Mo max chacun")]


async def _lire(fichiers: list[UploadFile], *, maxi: int, taille_max: int, types: set[str],
                extensions: tuple[str, ...], nature: str) -> list[Fichier]:
    if not 1 <= len(fichiers) <= maxi:
        raise ApiError(422, "validation_echouee", f"Envoyez entre 1 et {maxi} {nature}.")
    lus: list[Fichier] = []
    for f in fichiers:
        nom = f.filename or ""
        type_mime = (f.content_type or "").lower()
        if type_mime not in types and not nom.lower().endswith(extensions):
            raise ApiError(415, "type_media_invalide", f"Format de fichier refusé : {nom or type_mime}.")
        # Lecture bornée : on ne charge jamais plus que la taille autorisée + 1 octet.
        contenu = await f.read(taille_max + 1)
        if len(contenu) > taille_max:
            raise ApiError(413, "fichier_trop_volumineux",
                           f"{nom or 'Fichier'} dépasse {taille_max // MO} Mo.")
        lus.append(Fichier(nom=nom, type_mime=type_mime, contenu=contenu))
    return lus


def _consentement(valeur: str) -> None:
    if valeur.strip().lower() != "true":
        raise ApiError(422, "consentement_requis",
                       "Le consentement biométrique de l'étudiant est requis.")


async def _photos(photos: list[UploadFile]) -> list[Fichier]:
    return await _lire(photos, maxi=5, taille_max=PHOTO_MAX, types=TYPES_PHOTO,
                       extensions=EXT_PHOTO, nature="photos")


async def _audios(audios: list[UploadFile], maxi: int) -> list[Fichier]:
    return await _lire(audios, maxi=maxi, taille_max=AUDIO_MAX, types=TYPES_AUDIO,
                       extensions=EXT_AUDIO, nature="audios")


@router.post("/enrolement/visage", response_model=EnrolementOut)
async def enroler_visage(admin: Admin, services: ServicesDep, photos: Photos,
                         etudiant_id: Annotated[str, Form(min_length=1)],
                         consentement: Annotated[str, Form()] = ""):
    _consentement(consentement)
    return services.ia.enroler_visage(admin, etudiant_id, await _photos(photos))


@router.post("/enrolement/voix", response_model=EnrolementOut)
async def enroler_voix(admin: Admin, services: ServicesDep, audios: Audios,
                       etudiant_id: Annotated[str, Form(min_length=1)],
                       consentement: Annotated[str, Form()] = ""):
    _consentement(consentement)
    return services.ia.enroler_voix(admin, etudiant_id, await _audios(audios, 5))


@router.post("/reconnaissance", response_model=ReconnaissanceOut)
async def reconnaitre(prof: Prof, services: ServicesDep, photos: Photos,
                      seance_id: Annotated[str, Form(min_length=1)]):
    return services.ia.reconnaitre(prof, seance_id, await _photos(photos))


@router.post("/reconnaissance/voix", response_model=ReconnaissanceOut)
async def reconnaitre_voix(prof: Prof, services: ServicesDep, audios: Audios,
                           seance_id: Annotated[str, Form(min_length=1)]):
    return services.ia.reconnaitre_voix(prof, seance_id, await _audios(audios, 10))


@router.post("/reconnaissance/combinee", response_model=ReconnaissanceOut)
async def reconnaitre_combinee(prof: Prof, services: ServicesDep, photos: Photos, audios: Audios,
                               seance_id: Annotated[str, Form(min_length=1)]):
    return services.ia.reconnaitre_combinee(prof, seance_id, await _photos(photos),
                                            await _audios(audios, 10))
