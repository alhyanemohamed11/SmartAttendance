
"""Endpoints d'enrôlement et de reconnaissance IA.

Enrôlement facial : photos individuelles.
Reconnaissance faciale : vidéo MP4.
Reconnaissance vocale : fichiers audio.
Reconnaissance combinée : vidéo et audios.
"""

from typing import Annotated
import struct

from fastapi import APIRouter, File, Form, Response, UploadFile, status
from starlette.concurrency import run_in_threadpool

from ..deps import Admin, Prof, ServicesDep
from ..errors import ApiError
from ..schemas.ia import EnrolementOut, ReconnaissanceOut, ReconnaissanceSegmentOut
from ..services.interfaces import Fichier


router = APIRouter(prefix="/api", tags=["IA"])


# =====================================================
# Configuration des médias
# =====================================================

MO = 1024 * 1024

PHOTO_MAX = 8 * MO
AUDIO_MAX = 10 * MO
VIDEO_MAX = 30 * MO

TYPES_PHOTO = {
    "image/jpeg",
    "image/png",
}

EXT_PHOTO = (
    ".jpg",
    ".jpeg",
    ".png",
)

TYPES_VIDEO = {
    "video/mp4",
}

EXT_VIDEO = (
    ".mp4",
)

TYPES_AUDIO = {
    "audio/wav",
    "audio/x-wav",
    "audio/wave",
    "audio/mp4",
    "audio/x-m4a",
    "audio/m4a",
    "audio/mpeg",
    "audio/mp3",
    "audio/ogg",
    "audio/aac",
    "audio/x-aac",
}

EXT_AUDIO = (
    ".wav",
    ".m4a",
    ".mp3",
    ".ogg",
    ".aac",
)


# =====================================================
# Types multipart
# =====================================================

Photos = Annotated[
    list[UploadFile],
    File(
        description=(
            "1 à 5 photos JPEG/PNG, "
            "8 Mo maximum chacune"
        )
    ),
]

Audios = Annotated[
    list[UploadFile],
    File(
        description=(
            "Audios wav/m4a/mp3/ogg/aac, "
            "10 Mo maximum chacun"
        )
    ),
]

Video = Annotated[
    UploadFile,
    File(
        description=(
            "Une vidéo MP4, 30 Mo maximum"
        )
    ),
]


# =====================================================
# Lecture des fichiers
# =====================================================

async def _lire(
    fichiers: list[UploadFile],
    *,
    maxi: int,
    taille_max: int,
    types: set[str],
    extensions: tuple[str, ...],
    nature: str,
) -> list[Fichier]:

    if not 1 <= len(fichiers) <= maxi:
        raise ApiError(
            422,
            "validation_echouee",
            f"Envoyez entre 1 et {maxi} {nature}.",
        )

    lus: list[Fichier] = []

    for f in fichiers:
        nom = f.filename or ""
        type_mime = (f.content_type or "").lower()

        if (
            type_mime not in types
            and not nom.lower().endswith(extensions)
        ):
            raise ApiError(
                415,
                "type_media_invalide",
                f"Format de fichier refusé : {nom or type_mime}.",
            )

        try:
            contenu = await f.read(taille_max + 1)
        finally:
            await f.close()

        if len(contenu) > taille_max:
            raise ApiError(
                413,
                "fichier_trop_volumineux",
                f"{nom or 'Fichier'} dépasse "
                f"{taille_max // MO} Mo.",
            )

        lus.append(
            Fichier(
                nom=nom,
                type_mime=type_mime,
                contenu=contenu,
            )
        )

    return lus


# =====================================================
# Consentement
# =====================================================

def _consentement(valeur: str) -> None:

    if valeur.strip().lower() != "true":
        raise ApiError(
            422,
            "consentement_requis",
            "Le consentement biométrique "
            "de l'étudiant est requis.",
        )


# =====================================================
# Validation des photos
# =====================================================

async def _photos(
    photos: list[UploadFile],
) -> list[Fichier]:

    return await _lire(
        photos,
        maxi=5,
        taille_max=PHOTO_MAX,
        types=TYPES_PHOTO,
        extensions=EXT_PHOTO,
        nature="photos",
    )


# =====================================================
# Validation des audios
# =====================================================

async def _audios(
    audios: list[UploadFile],
    maxi: int,
) -> list[Fichier]:

    return await _lire(
        audios,
        maxi=maxi,
        taille_max=AUDIO_MAX,
        types=TYPES_AUDIO,
        extensions=EXT_AUDIO,
        nature="audios",
    )


# =====================================================
# Validation préliminaire de la vidéo
# =====================================================

async def _video(
    video: UploadFile,
) -> Fichier:

    nom = video.filename or ""
    type_mime = (video.content_type or "").lower()

    if (
        type_mime not in TYPES_VIDEO
        or not nom.lower().endswith(EXT_VIDEO)
    ):
        await video.close()

        raise ApiError(
            415,
            "type_media_invalide",
            "Une vidéo MP4 est requise.",
        )

    try:
        contenu = await video.read(VIDEO_MAX + 1)
    finally:
        await video.close()

    if len(contenu) > VIDEO_MAX:
        raise ApiError(
            413,
            "fichier_trop_volumineux",
            "La vidéo dépasse 30 Mo.",
        )

    if len(contenu) < 12:
        raise ApiError(
            422,
            "video_invalide",
            "La vidéo est vide ou invalide.",
        )

    # Vérification préliminaire du conteneur MP4.
    # La validation complète sera réalisée avec OpenCV
    # dans le module de la personne 1.
    if contenu[4:8] != b"ftyp":
        raise ApiError(
            422,
            "video_invalide",
            "Le contenu ne correspond pas "
            "au conteneur MP4 attendu.",
        )

    return Fichier(
        nom=nom,
        type_mime=type_mime,
        contenu=contenu,
    )


# =====================================================
# Enrôlement facial
# =====================================================

@router.post(
    "/enrolement/visage",
    response_model=EnrolementOut,
)
async def enroler_visage(
    admin: Admin,
    services: ServicesDep,
    photos: Photos,
    etudiant_id: Annotated[
        str,
        Form(min_length=1),
    ],
    consentement: Annotated[str, Form()] = "",
):

    _consentement(consentement)

    fichiers = await _photos(photos)

    return await run_in_threadpool(
        services.ia.enroler_visage,
        admin,
        etudiant_id,
        fichiers,
    )


# =====================================================
# Enrôlement vocal
# =====================================================

@router.post(
    "/enrolement/voix",
    response_model=EnrolementOut,
)
async def enroler_voix(
    admin: Admin,
    services: ServicesDep,
    audios: Audios,
    etudiant_id: Annotated[
        str,
        Form(min_length=1),
    ],
    consentement: Annotated[str, Form()] = "",
):

    _consentement(consentement)

    fichiers = await _audios(audios, 5)

    return await run_in_threadpool(
        services.ia.enroler_voix,
        admin,
        etudiant_id,
        fichiers,
    )


@router.delete(
    "/enrolement/voix/{etudiant_id}",
    status_code=status.HTTP_204_NO_CONTENT,
)
async def revoquer_voix(
    etudiant_id: str,
    admin: Admin,
    services: ServicesDep,
) -> Response:
    await run_in_threadpool(services.ia.revoquer_voix, admin, etudiant_id)
    return Response(status_code=status.HTTP_204_NO_CONTENT)


# =====================================================
# Reconnaissance faciale par vidéo
# =====================================================

@router.post(
    "/reconnaissance",
    response_model=ReconnaissanceOut,
)
async def reconnaitre(
    prof: Prof,
    services: ServicesDep,
    video: Video,
    seance_id: Annotated[
        str,
        Form(min_length=1),
    ],
):

    fichier = await _video(video)

    return await run_in_threadpool(
        services.ia.reconnaitre,
        prof,
        seance_id,
        fichier,
    )


# =====================================================
# Reconnaissance vocale
# =====================================================

@router.post(
    "/reconnaissance/voix",
    response_model=ReconnaissanceOut,
)
async def reconnaitre_voix(
    prof: Prof,
    services: ServicesDep,
    audios: Audios,
    seance_id: Annotated[
        str,
        Form(min_length=1),
    ],
):

    fichiers = await _audios(audios, 10)

    return await run_in_threadpool(
        services.ia.reconnaitre_voix,
        prof,
        seance_id,
        fichiers,
    )


@router.post(
    "/reconnaissance/voix/segment",
    response_model=ReconnaissanceSegmentOut,
)
async def reconnaitre_segment_voix(
    prof: Prof,
    services: ServicesDep,
    audio: Annotated[UploadFile, File(description="Un segment WAV mono PCM 16 kHz")],
    seance_id: Annotated[str, Form(min_length=1)],
    etudiant_attendu_id: Annotated[str, Form(min_length=1)],
    etudiants_reconnus: Annotated[list[str] | None, Form()] = None,
) -> ReconnaissanceSegmentOut:
    """Traite un seul segment en mémoire; ne modifie aucun appel ni absence."""
    fichiers = await _audios([audio], 1)
    fichier = fichiers[0]
    contenu = fichier.contenu
    if (not fichier.nom.lower().endswith(".wav") or len(contenu) < 44 or
            contenu[:4] != b"RIFF" or contenu[8:12] != b"WAVE"):
        raise ApiError(422, "audio_invalide", "Un segment WAV valide est requis.")
    format_audio, canaux, frequence = struct.unpack_from("<HHI", contenu, 20)
    bits = struct.unpack_from("<H", contenu, 34)[0]
    taille_audio = struct.unpack_from("<I", contenu, 40)[0]
    if (format_audio != 1 or canaux != 1 or frequence != 16000 or bits != 16 or
            taille_audio > 30 * frequence * canaux * (bits // 8) or
            len(contenu) < 44 + taille_audio):
        raise ApiError(422, "audio_invalide",
                       "Le segment doit être un WAV PCM mono 16 kHz de 30 secondes maximum.")
    return await run_in_threadpool(
        services.ia.reconnaitre_segment_voix,
        prof,
        seance_id,
        etudiant_attendu_id,
        etudiants_reconnus or [],
        fichier,
    )


# =====================================================
# Reconnaissance combinée
# =====================================================

@router.post(
    "/reconnaissance/combinee",
    response_model=ReconnaissanceOut,
)
async def reconnaitre_combinee(
    prof: Prof,
    services: ServicesDep,
    video: Video,
    audios: Audios,
    seance_id: Annotated[
        str,
        Form(min_length=1),
    ],
):

    fichier_video = await _video(video)
    fichiers_audio = await _audios(audios, 10)

    return await run_in_threadpool(
        services.ia.reconnaitre_combinee,
        prof,
        seance_id,
        fichier_video,
        fichiers_audio,
    )



@router.post("/appel-continu/transcrire")
async def transcrire_appel(prof: Prof, audio: UploadFile = File(...),
                           attendu: str = Form(..., max_length=200),
                           suivant: str = Form("", max_length=200)):
    """Aide à la saisie uniquement. La validation garde ses contrôles habituels."""
    from ..ai.appel_continu import traiter
    contenu = await audio.read(960045)
    if len(contenu) > 960044:
        raise ApiError(413, "audio_trop_long", "Segment limité à 30 secondes.")
    return await run_in_threadpool(traiter, contenu, attendu, suivant)
