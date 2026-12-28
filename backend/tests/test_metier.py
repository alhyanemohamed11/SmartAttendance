"""Règles métier (P3), testées de bout en bout à travers l'API.

Données : `donnees_demo` figées au mercredi 9 décembre 2026, 11 h
(Casablanca). Les jours passés sont validés ; aujourd'hui, p1 a deux séances
à faire avec le groupe SIT2 – G1 (e23 est désactivé : 23 étudiants actifs).
"""

import pytest

from .conftest import bearer

A, P, E = bearer("a1"), bearer("p1"), bearer("e1")
CRYPTO = "20261209-sit201-sit2-g1"  # aujourd'hui 08:30, p1, à faire
MOBILE = "20261209-sit203-sit2-g1"  # aujourd'hui 14:30, p1, à faire
RESEAUX_P3 = "20261207-sit202-sit2-g2"  # lundi, p3, validée


def erreur(r, status, code):
    assert r.status_code == status, r.text
    assert r.json()["code"] == code, r.text


def inscrits(client, seance=CRYPTO):
    r = client.get(f"/api/seances/{seance}/appel", headers=P)
    assert r.status_code == 200, r.text
    return [e["id"] for e in r.json()["etudiants"]]


def valider(client, absents=(), seance=CRYPTO, mode="manuel"):
    statuts = [{"etudiant_id": uid, "statut": "absent" if uid in absents else "present"}
               for uid in inscrits(client, seance)]
    return client.post("/api/absences/valider", headers=P,
                       json={"seance_id": seance, "mode": mode, "statuts": statuts})


def textes_journal(client):
    return [j["texte"] for j in client.get("/api/admin/journaux", headers=A).json()]


# ------------------------------------------------------------- Référentiel

def test_referentiel_visible_par_tous(client):
    for h in (A, P, E):
        assert [f["code"] for f in client.get("/api/filieres", headers=h).json()] == ["GI", "SIT"]
    g = {g["id"]: g for g in client.get("/api/groupes", headers=E).json()}
    assert g["sit2-g1"]["effectif"] == 23 and g["sit2-g1"]["filiere"] == "Sécurité IT"
    m = client.get("/api/modules?filiere_id=sit", headers=P).json()
    assert {x["id"] for x in m} == {"sit201", "sit202", "sit203", "sit204"}


def test_creation_filiere_code_unique_et_journalisee(client):
    r = client.post("/api/filieres", headers=A, json={"code": "rsi", "libelle": "Réseaux"})
    assert r.status_code == 201, r.text
    assert r.json() == {"id": "rsi", "code": "RSI", "libelle": "Réseaux"}
    erreur(client.post("/api/filieres", headers=A, json={"code": "RSI", "libelle": "Autre"}), 409, "code_existant")
    assert "Filière RSI créée" in textes_journal(client)


def test_groupe_et_module_exigent_une_filiere_existante(client):
    erreur(client.post("/api/groupes", headers=A, json={"code": "X1", "libelle": "X", "filiere_id": "nope",
                                                         "annee_universitaire": "2026/2027"}),
           422, "validation_echouee")
    erreur(client.post("/api/modules", headers=A, json={"code": "X1", "libelle": "X", "filiere_id": "nope",
                                                         "heures": 10}), 422, "validation_echouee")


def test_suppressions_protegees(client):
    erreur(client.delete("/api/filieres/sit", headers=A), 409, "ressource_referencee")
    erreur(client.delete("/api/groupes/sit2-g1", headers=A), 409, "ressource_referencee")
    erreur(client.delete("/api/modules/sit201", headers=A), 409, "ressource_referencee")
    erreur(client.delete("/api/affectations/p1__sit201__sit2-g1", headers=A), 409, "ressource_referencee")
    # Une filière sans groupe ni module se supprime.
    assert client.delete("/api/filieres/gi", headers=A).status_code == 204
    erreur(client.delete("/api/filieres/gi", headers=A), 404, "introuvable")


def test_modification_module(client):
    r = client.patch("/api/modules/sit201", headers=A, json={"heures": 40})
    assert r.status_code == 200 and r.json()["heures"] == 40 and r.json()["code"] == "SIT201"
    erreur(client.patch("/api/modules/zzz", headers=A, json={"heures": 40}), 404, "introuvable")


def test_affectations(client):
    corps = {"professeur_id": "p2", "module_id": "sit201", "groupe_id": "sit2-g2"}
    r = client.post("/api/affectations", headers=A, json=corps)
    assert r.status_code == 201, r.text
    assert r.json()["id"] == "p2__sit201__sit2-g2" and r.json()["professeur"] == "Pr. H. Ouali"
    erreur(client.post("/api/affectations", headers=A, json=corps), 409, "affectation_existante")
    erreur(client.post("/api/affectations", headers=A, json={**corps, "professeur_id": "e1"}),
           422, "validation_echouee")
    # Sans séance, l'affectation se supprime.
    assert client.delete("/api/affectations/p2__sit201__sit2-g2", headers=A).status_code == 204


def test_professeur_ne_voit_que_ses_affectations(client):
    r = client.get("/api/affectations", headers=P).json()
    assert r and {a["professeur_id"] for a in r} == {"p1"}
    erreur(client.get("/api/affectations?professeur_id=p2", headers=P), 403, "acces_refuse")
    assert len(client.get("/api/affectations", headers=A).json()) == 5


# ------------------------------------------------------------ Utilisateurs

def test_creation_etudiant_puis_connexion(client):
    r = client.post("/api/utilisateurs", headers=A, json={
        "email": "Nouvel.Etudiant@fstg.ac.ma", "prenom": "Nouvel", "nom": "Étudiant", "role": "etudiant",
        "matricule": "SIT24-999", "groupe_id": "sit2-g2"})
    assert r.status_code == 201, r.text
    u = r.json()
    assert u["email"] == "nouvel.etudiant@fstg.ac.ma"
    assert u["detail"] == "SIT2 – G2 · SIT24-999" and u["enrole_visage"] is False
    assert len(u["mot_de_passe_temporaire"]) == 12
    # Le compte créé peut se connecter.
    me = client.get("/api/me", headers=bearer(u["id"]))
    assert me.status_code == 200 and me.json()["matricule"] == "SIT24-999"
    assert "Compte etudiant créé · Nouvel Étudiant" in textes_journal(client)


def test_creation_avec_mot_de_passe_fourni(client):
    r = client.post("/api/utilisateurs", headers=A, json={
        "email": "prof@fstg.ac.ma", "prenom": "Pro", "nom": "Fesseur", "role": "professeur",
        "departement": "Département Informatique", "mot_de_passe_initial": "motdepasse1"})
    assert r.status_code == 201 and "mot_de_passe_temporaire" not in r.json()


@pytest.mark.parametrize("modif,code", [
    ({"email": "y.elidrissi@fstg.ac.ma"}, "email_existant"),
    ({"matricule": "SIT24-001"}, "matricule_existant"),
])
def test_unicite_email_et_matricule(client, modif, code):
    corps = {"email": "z@fstg.ac.ma", "prenom": "Z", "nom": "Z", "role": "etudiant",
             "matricule": "SIT24-500", "groupe_id": "sit2-g1", **modif}
    erreur(client.post("/api/utilisateurs", headers=A, json=corps), 409, code)


def test_recherche_utilisateurs(client):
    r = client.get("/api/utilisateurs?q=IDRISSI&role=etudiant", headers=A).json()
    assert [u["id"] for u in r] == ["e1", "e29"]  # El Idrissi, Idrissi
    assert [u["id"] for u in client.get("/api/utilisateurs?q=etudiant", headers=A).json()] == []
    assert [u["id"] for u in client.get("/api/utilisateurs?q=sit24-001", headers=A).json()] == ["e1"]
    assert len(client.get("/api/utilisateurs?role=professeur&actif=true", headers=A).json()) == 3
    assert len(client.get("/api/utilisateurs?groupe_id=sit2-g2", headers=A).json()) == 6


def test_desactivation(client):
    assert client.delete("/api/utilisateurs/e2", headers=A).status_code == 204
    erreur(client.get("/api/me", headers=bearer("e2")), 403, "compte_desactive")
    assert client.get("/api/utilisateurs/e2", headers=A).json()["actif"] is False
    # Rien n'est effacé, et on ne se désactive pas soi-même.
    erreur(client.delete("/api/utilisateurs/a1", headers=A), 409, "conflit")
    r = client.patch("/api/utilisateurs/e2", headers=A, json={"actif": True})
    assert r.status_code == 200 and r.json()["actif"] is True


def test_modification_selon_role(client):
    erreur(client.patch("/api/utilisateurs/p1", headers=A, json={"matricule": "X"}), 422, "validation_echouee")
    r = client.patch("/api/utilisateurs/e1", headers=A, json={"groupe_id": "sit2-g2"})
    assert r.json()["detail"] == "SIT2 – G2 · SIT24-001"
    erreur(client.patch("/api/utilisateurs/e3", headers=A, json={"matricule": "SIT24-001"}),
           409, "matricule_existant")


def test_liste_etudiants_professeur_limitee_a_ses_groupes(client):
    p3 = bearer("p3")
    r = client.get("/api/etudiants", headers=p3).json()
    assert {e["groupe_id"] for e in r} == {"sit2-g2"}
    erreur(client.get("/api/etudiants?groupe_id=sit2-g1", headers=p3), 403, "acces_refuse")
    non_enroles = client.get("/api/etudiants?groupe_id=sit2-g1&enrole=false", headers=P).json()
    assert {e["id"] for e in non_enroles} == {"e22", "e24"}  # e23 désactivé
    assert "embedding" not in str(r)


# ---------------------------------------------------------------- Séances

def test_visibilite_des_seances(client):
    du_jour = client.get("/api/seances?date=2026-12-09", headers=P).json()
    assert [s["id"] for s in du_jour] == [CRYPTO, MOBILE]
    assert du_jour[0]["professeur"] == "Pr. K. Benjelloun" and du_jour[0]["validee"] is False
    assert all(s["groupe_id"] == "sit2-g1" for s in client.get("/api/seances", headers=E).json())
    erreur(client.get("/api/seances?groupe_id=sit2-g2", headers=E), 403, "acces_refuse")
    erreur(client.get("/api/seances?professeur_id=p3", headers=P), 403, "acces_refuse")
    erreur(client.get(f"/api/seances/{RESEAUX_P3}", headers=P), 403, "acces_refuse")
    erreur(client.get(f"/api/seances/{RESEAUX_P3}", headers=E), 403, "acces_refuse")
    assert client.get(f"/api/seances/{RESEAUX_P3}", headers=A).status_code == 200


def test_historique_recent_d_abord(client):
    h = client.get("/api/seances?statut=validee", headers=P).json()
    assert h and all(s["validee"] and s["presents"] is not None for s in h)
    assert [s["debut"] for s in h] == sorted((s["debut"] for s in h), reverse=True)
    assert all(s["debut"] < "2026-12-09" for s in h)


def creer(client, h=P, **corps):
    base = {"module_id": "sit201", "groupe_id": "sit2-g1", "salle": "B12",
            "debut": "2026-12-10T15:00:00Z", "fin": "2026-12-10T16:30:00Z"}
    return client.post("/api/seances", headers=h, json={**base, **corps})


def test_creation_seance(client):
    r = creer(client)
    assert r.status_code == 201, r.text
    s = r.json()
    assert s["professeur_id"] == "p1" and s["module"] == "Cryptographie" and s["effectif"] == 23
    assert s["presents"] is None and s["mode"] is None
    # Même créneau : conflit pour le professeur et pour le groupe.
    erreur(creer(client), 409, "conflit_horaire")
    erreur(creer(client, h=A, professeur_id="p2", module_id="sit204"), 409, "conflit_horaire")


@pytest.mark.parametrize("corps,status,code", [
    ({"module_id": "sit204"}, 409, "affectation_inexistante"),
    ({"fin": "2026-12-10T23:30:00Z"}, 422, "validation_echouee"),  # plus de 6 h
    ({"debut": "2026-12-10T22:00:00Z", "fin": "2026-12-11T00:30:00Z"}, 422, "validation_echouee"),  # 2 jours
])
def test_creation_seance_refusee(client, corps, status, code):
    erreur(creer(client, **corps), status, code)


def test_admin_doit_choisir_le_professeur(client):
    erreur(creer(client, h=A), 422, "validation_echouee")
    assert creer(client, h=A, professeur_id="p1").status_code == 201


def test_modifier_et_supprimer_une_seance(client):
    r = client.patch(f"/api/seances/{MOBILE}", headers=P, json={"salle": "Labo 3"})
    assert r.status_code == 200 and r.json()["salle"] == "Labo 3"
    erreur(client.patch(f"/api/seances/{MOBILE}", headers=bearer("p2"), json={"salle": "X"}), 403, "acces_refuse")
    # Conflit avec la séance de 08:30.
    erreur(client.patch(f"/api/seances/{MOBILE}", headers=P,
                        json={"debut": "2026-12-09T08:00:00Z", "fin": "2026-12-09T09:00:00Z"}),
           409, "conflit_horaire")
    historique = client.get("/api/seances?statut=validee", headers=P).json()[0]["id"]
    erreur(client.patch(f"/api/seances/{historique}", headers=P, json={"salle": "X"}), 409, "seance_deja_validee")
    erreur(client.delete(f"/api/seances/{historique}", headers=A), 409, "seance_deja_validee")
    assert client.delete(f"/api/seances/{MOBILE}", headers=P).status_code == 204


# ------------------------------------------------------------------ Appel

def test_liste_d_appel(client):
    r = client.get(f"/api/seances/{CRYPTO}/appel", headers=P).json()
    assert len(r["etudiants"]) == 23 and "e23" not in [e["id"] for e in r["etudiants"]]
    assert all(e["statut"] == "absent" for e in r["etudiants"])
    assert r["mode"] is None
    erreur(client.get(f"/api/seances/{RESEAUX_P3}/appel", headers=P), 403, "acces_refuse")


def test_brouillon_fusionne(client):
    url = f"/api/seances/{CRYPTO}/appel"
    client.put(url, headers=P, json={"mode": "visage", "statuts": [
        {"etudiant_id": "e1", "statut": "present"}, {"etudiant_id": "e2", "statut": "a_verifier"}]})
    r = client.put(url, headers=P, json={"mode": "visage", "statuts": [{"etudiant_id": "e2", "statut": "present"}]})
    statuts = {e["id"]: e["statut"] for e in r.json()["etudiants"]}
    assert statuts["e1"] == "present" and statuts["e2"] == "present" and statuts["e3"] == "absent"
    assert r.json()["mode"] == "visage"
    erreur(client.put(url, headers=P, json={"mode": "manuel", "statuts": [{"etudiant_id": "e25", "statut": "present"}]}),
           422, "etudiant_hors_groupe")


def test_validation_de_l_appel(client):
    r = valider(client, absents={"e1", "e5"})
    assert r.status_code == 200, r.text
    v = r.json()
    assert (v["presents"], v["absents"], v["absences_creees"]) == (21, 2, 2)
    assert v["notifications_envoyees"] >= 2
    assert v["seance"]["validee"] and v["seance"]["mode"] == "manuel" and v["seance"]["presents"] == 21

    # Absence visible par l'étudiante (sans bloc `etudiant`) et par le prof.
    a = client.get(f"/api/absences/{CRYPTO}__e1", headers=E).json()
    assert a["statut"] == "non_justifiee" and "etudiant" not in a
    assert client.get(f"/api/absences?seance_id={CRYPTO}", headers=P).json()[0]["etudiant"]
    assert client.get("/api/notifications?non_lues=true", headers=E).json()[0]["titre"] == "Absence enregistrée"
    assert any("a validé l'appel · Cryptographie" in t for t in textes_journal(client))

    # Rejouer est refusé, la séance est figée.
    erreur(valider(client, absents={"e1"}), 409, "seance_deja_validee")
    erreur(client.put(f"/api/seances/{CRYPTO}/appel", headers=P, json={"mode": "manuel", "statuts": []}),
           409, "seance_deja_validee")
    # La liste d'appel montre le résultat final.
    final = {e["id"]: e["statut"] for e in client.get(f"/api/seances/{CRYPTO}/appel", headers=P).json()["etudiants"]}
    assert final["e1"] == "absent" and final["e2"] == "present"


def test_validation_incomplete_ou_hors_groupe(client):
    ids = inscrits(client)
    corps = {"seance_id": CRYPTO, "mode": "manuel"}
    erreur(client.post("/api/absences/valider", headers=P, json={
        **corps, "statuts": [{"etudiant_id": i, "statut": "present"} for i in ids[1:]]}), 422, "appel_incomplet")
    erreur(client.post("/api/absences/valider", headers=P, json={
        **corps, "statuts": [{"etudiant_id": i, "statut": "present"} for i in ids + ["e25"]]}),
        422, "etudiant_hors_groupe")
    erreur(client.post("/api/absences/valider", headers=bearer("p2"), json={
        **corps, "statuts": [{"etudiant_id": i, "statut": "present"} for i in ids]}), 403, "acces_refuse")


def test_rappel_au_seuil_d_absences(client):
    client.put("/api/parametres", headers=A, json={
        "seuil_bas": 0.9, "seuil_haut": 1.1, "voix_seuil_present": 0.75, "voix_seuil_verifier": 0.55,
        "poids_visage": 0.6, "poids_voix": 0.4, "seuil_absences": 1})
    deja = [a for a in client.get("/api/absences?etudiant_id=e24", headers=A).json() if a["module"] == "Cryptographie"]
    valider(client, absents={"e24"})
    titres = [n["titre"] for n in client.get("/api/notifications", headers=bearer("e24")).json()]
    assert ("Seuil d'absences atteint" in titres) == (not deja)


# --------------------------------------------------------------- Absences

def test_absences_cloisonnees(client):
    mes = client.get("/api/absences", headers=E).json()
    assert mes and all("etudiant" not in a for a in mes)
    autre = client.get("/api/absences?etudiant_id=e2", headers=A).json()
    assert autre
    erreur(client.get(f"/api/absences/{autre[0]['id']}", headers=E), 403, "acces_refuse")
    erreur(client.get("/api/absences?etudiant_id=e2", headers=E), 403, "acces_refuse")
    du_prof = client.get("/api/absences", headers=bearer("p3")).json()
    assert du_prof and all(a["etudiant"] for a in du_prof)
    assert {a["seance_id"].split("-", 1)[1] for a in du_prof} <= {"sit202-sit2-g2"}


def test_accueil_etudiant(client):
    r = client.get("/api/me/accueil", headers=E)
    assert r.status_code == 200, r.text
    acc = r.json()
    assert acc["groupe"] == "SIT2 – G1"
    assert acc["semaine"][2] == "aujourdhui" and acc["semaine"][3:] == ["a_venir", "a_venir", "a_venir"]
    assert set(acc["semaine"][:2]) <= {"present", "absent"}
    assert acc["prochaine_seance"]["id"] == CRYPTO
    assert acc["assiduite"] == round(1 - acc["absences"] / acc["seances"], 4)
    assert sum(m["absences"] for m in acc["stats_modules"]) == acc["absences"]
    assert all(m["seuil"] == 4 for m in acc["stats_modules"])
    assert acc["non_lues"] == 2


# ----------------------------------------------------------- Réclamations

def absence_reclamable(client):
    return next(a["id"] for a in client.get("/api/absences?statut=non_justifiee", headers=E).json())


def test_parcours_reclamation(client):
    aid = absence_reclamable(client)
    corps = {"absence_id": aid, "motif": "maladie", "description": "J'étais malade.", "justificatif_nom": "cm.pdf"}
    r = client.post("/api/reclamations", headers=E, json=corps)
    assert r.status_code == 201, r.text
    assert r.json()["statut"] == "en_attente" and r.json()["etudiant"]["groupe"] == "SIT2 – G1"
    assert client.get(f"/api/absences/{aid}", headers=E).json()["statut"] == "en_reclamation"
    assert client.get(f"/api/absences/{aid}", headers=E).json()["reclamation_id"] == aid
    erreur(client.post("/api/reclamations", headers=E, json=corps), 409, "reclamation_existante")
    assert client.get("/api/notifications?non_lues=true", headers=A).json()[0]["titre"] == "Nouvelle réclamation"

    t = client.post(f"/api/reclamations/{aid}/traiter", headers=A,
                    json={"decision": "acceptee", "reponse": "Certificat valide."})
    assert t.status_code == 200 and t.json()["statut"] == "acceptee"
    assert client.get(f"/api/absences/{aid}", headers=E).json()["statut"] == "justifiee"
    assert client.get("/api/notifications", headers=E).json()[0]["titre"] == "Réclamation acceptée"
    erreur(client.post(f"/api/reclamations/{aid}/traiter", headers=A, json={"decision": "refusee"}),
           409, "reclamation_deja_traitee")


def test_refus_remet_l_absence_non_justifiee(client):
    aid = absence_reclamable(client)
    client.post("/api/reclamations", headers=E, json={"absence_id": aid, "motif": "autre", "description": "Erreur."})
    client.post(f"/api/reclamations/{aid}/traiter", headers=A, json={"decision": "refusee"})
    assert client.get(f"/api/absences/{aid}", headers=E).json()["statut"] == "non_justifiee"
    # Une absence déjà réclamée ne peut pas l'être deux fois.
    erreur(client.post("/api/reclamations", headers=E, json={"absence_id": aid, "motif": "autre",
                                                             "description": "Encore."}), 409, "reclamation_existante")


def test_reclamation_refusee_si_pas_la_sienne_ou_non_reclamable(client):
    autre = client.get("/api/absences?etudiant_id=e2", headers=A).json()
    corps = {"motif": "autre", "description": "Je conteste."}
    assert autre
    if autre:
        erreur(client.post("/api/reclamations", headers=E, json={**corps, "absence_id": autre[0]["id"]}),
               403, "acces_refuse")
    justifiee = client.get("/api/absences?statut=justifiee", headers=E).json()[0]["id"]
    erreur(client.post("/api/reclamations", headers=E, json={**corps, "absence_id": justifiee}),
           409, "reclamation_existante")
    erreur(client.post("/api/reclamations", headers=E, json={**corps, "absence_id": "nope"}), 404, "introuvable")
    erreur(client.post("/api/reclamations", headers=E, json={**corps, "description": "Non",
                                                             "absence_id": absence_reclamable(client)}),
           422, "validation_echouee")


def test_absence_sans_reclamation_non_reclamable_apres_justification(client):
    # Absence justifiée sans réclamation (cas d'un import) : 409 absence_non_reclamable.
    aid = absence_reclamable(client)
    client.app.state.services.absences.depot.appliquer(_maj("absences", aid, {"statut": "justifiee"}))
    erreur(client.post("/api/reclamations", headers=E, json={"absence_id": aid, "motif": "autre",
                                                             "description": "Je conteste."}),
           409, "absence_non_reclamable")


def _maj(col, id, champs):
    from app.repositories.depot import Lot

    lot = Lot()
    lot.maj(col, id, champs)
    return lot


def test_reclamations_cloisonnees(client):
    assert all(r["etudiant"]["id"] == "e1" for r in client.get("/api/reclamations", headers=E).json())
    assert len(client.get("/api/reclamations?statut=en_attente", headers=A).json()) == 1
    # p3 n'a aucune séance avec e1.
    assert client.get("/api/reclamations", headers=bearer("p3")).json() == []
    rid = client.get("/api/reclamations", headers=E).json()[0]["id"]
    erreur(client.get(f"/api/reclamations/{rid}", headers=bearer("p3")), 403, "acces_refuse")
    erreur(client.get(f"/api/reclamations/{rid}", headers=bearer("e2")), 403, "acces_refuse")


# ------------------------------------------------ Notifications, admin, réglages

def test_notifications(client):
    non_lues = client.get("/api/notifications?non_lues=true", headers=E).json()
    assert len(non_lues) == 2
    assert client.post(f"/api/notifications/{non_lues[0]['id']}/lire", headers=E).status_code == 204
    assert len(client.get("/api/notifications?non_lues=true", headers=E).json()) == 1
    erreur(client.post(f"/api/notifications/{non_lues[1]['id']}/lire", headers=bearer("e2")), 404, "introuvable")
    assert client.post("/api/notifications/lire-tout", headers=E).status_code == 204
    assert client.get("/api/notifications?non_lues=true", headers=E).json() == []


def test_tableau_de_bord(client):
    d = client.get("/api/admin/dashboard", headers=A).json()
    assert d["etudiants"] == 29 and d["professeurs"] == 3
    assert len(d["taux_semaine"]) == 6 and d["taux_semaine"][2:] == [0, 0, 0, 0]
    assert 0 < d["taux_global"] <= 1 and d["reclamations_en_attente"] == 1
    assert d["seances_semaine"] == 12
    assert {e["groupe_id"]: (e["enroles"], e["total"]) for e in d["enrolement"]} == {
        "sit2-g1": (21, 23), "sit2-g2": (6, 6)}
    assert len(d["journal"]) == 10


def test_parametres(client):
    defaut = client.get("/api/parametres", headers=P).json()
    assert defaut["seuil_absences"] == 4 and defaut["seuil_bas"] == 0.9
    nouveaux = {**defaut, "seuil_absences": 3, "seuil_bas": 0.8}
    assert client.put("/api/parametres", headers=A, json=nouveaux).json() == nouveaux
    assert client.get("/api/parametres", headers=P).json() == nouveaux
    assert "Paramètres de reconnaissance modifiés" in textes_journal(client)
    assert client.get("/api/me/accueil", headers=E).json()["stats_modules"][0]["seuil"] == 3


def test_journaux_filtres(client):
    j = client.get("/api/admin/journaux?type=validation&limit=5", headers=A).json()
    assert len(j) == 5 and {x["type"] for x in j} == {"validation"}


def test_suppression_validee_admin_uniquement(client, contexte):
    assert valider(client, ["e1"]).is_success
    depot = contexte.depot
    url = f"/api/seances/{CRYPTO}?confirmer_validee=true"
    for h in (E, P):
        assert client.delete(url, headers=h).status_code == 403
    assert client.delete(f"/api/seances/{CRYPTO}", headers=A).status_code == 409
    assert depot.lister("absences", seance_id=CRYPTO)
    assert depot.lister("notifications", **{"ref.seance_id": CRYPTO})
    autres = depot.lister("absences", seance_id=RESEAUX_P3)
    assert client.delete(url, headers=A).status_code == 204
    assert depot.lire("seances", CRYPTO) is None
    assert not depot.lister("absences", seance_id=CRYPTO)
    assert not depot.lister("notifications", **{"ref.seance_id": CRYPTO})
    assert depot.lister("absences", seance_id=RESEAUX_P3) == autres
    assert depot.lister("journaux", action="seance.validee.supprimee")
    assert client.delete(url, headers=A).status_code == 404


def test_suppression_validee_protege_reclamation(client, contexte):
    url = f"/api/seances/{CRYPTO}?confirmer_validee=true"
    assert client.delete(url, headers=A).status_code == 409
    assert valider(client, ["e1"]).is_success
    depot = contexte.depot
    aid = depot.lister("absences", seance_id=CRYPTO)[0][0]
    assert client.post("/api/reclamations", headers=E, json={
        "absence_id": aid, "motif": "autre", "description": "Erreur de présence."
    }).is_success
    erreur(client.delete(url, headers=A), 409, "ressource_referencee")
    assert all(depot.lire(c, i) for c, i in (
        ("seances", CRYPTO), ("absences", aid), ("reclamations", aid)))
