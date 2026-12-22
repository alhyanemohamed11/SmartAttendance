"""Services métier (P3) : implémentation des interfaces de `interfaces.py`
sur le dépôt de données (Firestore ou mémoire)."""

from ..registre import IAIndisponible, Services
from .absences import AbsencesMetier
from .commun import Contexte
from .divers import AdminMetier, NotificationsMetier
from .parametres import ParametresMetier
from .reclamations import ReclamationsMetier
from .referentiel import ReferentielMetier
from .seances import SeancesMetier
from .utilisateurs import UtilisateursMetier


def services_metier(ctx: Contexte, base: Services | None = None) -> Services:
    """Branche tous les services métier. Le service IA de `base` est conservé
    (503 tant que les modules IA ne sont pas branchés)."""
    services = base or Services()
    parametres = ParametresMetier(ctx)
    services.utilisateurs = UtilisateursMetier(ctx)
    services.referentiel = ReferentielMetier(ctx)
    services.seances = SeancesMetier(ctx, parametres.seuil_absences)
    services.absences = AbsencesMetier(ctx, parametres.seuil_absences)
    services.reclamations = ReclamationsMetier(ctx)
    services.notifications = NotificationsMetier(ctx)
    services.admin = AdminMetier(ctx)
    services.parametres = parametres
    if isinstance(services.ia, IAIndisponible):
        # Imports ici pour éviter une boucle d'imports avec app.ai
        from ...ai.service import ServiceIA
        from ...ai.service_voix import ServiceVoix
        services.ia = ServiceIA(service_voix=ServiceVoix(ctx))
    return services
    return services


__all__ = ["Contexte", "services_metier"]
