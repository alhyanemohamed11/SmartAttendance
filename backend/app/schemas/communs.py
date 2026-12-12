"""Énumérations partagées (CONTRAT_FIRESTORE.md §6)."""

from enum import Enum


class Role(str, Enum):
    admin = "admin"
    professeur = "professeur"
    etudiant = "etudiant"
