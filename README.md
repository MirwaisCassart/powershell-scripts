# PowerShell Scripts — Administration Active Directory

Script PowerShell issu d'un projet d'équipe du BTS SIO option SISR (cas d'étude GSB).

---

## Scripts disponibles

### `New-ADUsersFromCSV.ps1`

**Création et mise à jour automatisée d'utilisateurs Active Directory depuis un fichier CSV.**

#### Fonctionnalités
- Lecture d'un fichier CSV (prenom ; nom ; service ; resp ; Resp-syndical)
- Normalisation automatique des noms d'utilisateurs (suppression accents, minuscules)
- Création des comptes AD si inexistants
- Mise à jour des comptes existants
- Ajout automatique aux groupes de sécurité selon le service
- Gestion des rôles (responsable, délégué syndical)
- Rapport de fin d'exécution (créés / mis à jour / ignorés / erreurs)

#### Format CSV attendu

```csv
prenom;nom;service;resp;Resp-syndical
Jean;Dupont;informatique;;
Marie;Martin;commercial;X;
Paul;Bernard;logistique;;X
```

#### Prérequis
- Windows Server avec Active Directory Domain Services
- Module PowerShell `ActiveDirectory` (RSAT)
- Droits de création d'utilisateurs dans l'AD cible

#### Utilisation

1. Adapter les paramètres en début de script :
   ```powershell
   $cheminCSV        = "C:\Scripts\liste-des-utilisateurs.csv"
   $domaine          = "interne.votredomaine.local"
   $motDePasseDefaut = "VotreMotDePasse!2024"
   ```

2. Exécuter en tant qu'administrateur :
   ```powershell
   .\New-ADUsersFromCSV.ps1
   ```

---

## Contexte

Projet d'AP réalisé en équipe pendant le BTS SIO option SISR (cas d'étude GSB, un laboratoire pharmaceutique de plus de 2 000 utilisateurs), **hors stage**. Le script crée les comptes à partir d'un fichier CSV, avec des règles de nommage et un rangement par unité d'organisation (UO).

La version 1.1 ajoute notamment la gestion des accents et des homonymes, ainsi qu'un mode simulation (`-ModeTest`). Les valeurs du dépôt (domaine, mot de passe, chemins) sont des exemples à adapter : ne jamais réutiliser un mot de passe par défaut en production.

## Auteur

**Mirwais Cassart** — technicien informatique junior, BTS SIO option SISR (systèmes et réseaux)
