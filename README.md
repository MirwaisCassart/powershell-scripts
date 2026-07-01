# PowerShell Scripts — Administration Active Directory

Scripts PowerShell développés dans le cadre de stages en administration systèmes et réseaux (BTS SIO SISR).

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

Scripts réalisés lors de stages chez **APEI – Les Papillons Blancs (Maubeuge)** :
- Environnement : Windows Server 2019, Active Directory, 349 postes, 12 serveurs
- Missions : durcissement AD, GPO, MFA, automatisation de l'administration

## Auteur

**Mirwais Cassart** — Administrateur Systèmes & Réseaux  
BTS SIO option SISR · En recherche d'alternance (Bachelor SecOps — IPSSI Lille, oct. 2026)  
[LinkedIn](https://www.linkedin.com/in/mirwaiscassart/) · [Portfolio](https://mirwaiscassart.fr)
