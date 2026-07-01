<#
.SYNOPSIS
    Création et mise à jour automatisée d'utilisateurs Active Directory depuis un fichier CSV.

.DESCRIPTION
    Ce script PowerShell lit un fichier CSV contenant des informations d'utilisateurs
    et les crée (ou met à jour) dans Active Directory. Il gère également l'ajout
    automatique aux groupes de sécurité selon le service et les responsabilités.

    Réalisé dans le cadre du BTS SIO option SISR — Stage APEI Les Papillons Blancs, Maubeuge.

.PARAMETER cheminCSV
    Chemin vers le fichier CSV contenant les utilisateurs.
    Format attendu : prenom;nom;service;resp;Resp-syndical

.EXAMPLE
    .\New-ADUsersFromCSV.ps1

.NOTES
    Auteur  : Mirwais Cassart
    Version : 1.1
    Date    : 2026
    Requires: Module ActiveDirectory (RSAT)

    Changelog v1.1 :
    - Correction : la normalisation des noms supprimait les lettres accentuées
      au lieu de les translittérer (ex: "François" -> "franois" au lieu de "francois")
    - Encodage CSV passé en UTF8 (plus fiable que "Default", qui dépend de la locale système)
    - Ajout d'une gestion des collisions de SamAccountName (homonymes)
    - Ajout d'un mode simulation (-ModeTest) pour valider un lot avant exécution réelle
#>

param(
    [switch]$ModeTest   # Si activé : simule les actions sans rien écrire dans l'AD
)

# ============================================================
# 1. PARAMÈTRES DE BASE — à adapter à votre environnement
# ============================================================
$cheminCSV         = "C:\Scripts\liste-des-utilisateurs.csv"
$domaine           = "interne.domaine.local"          # Adapter au domaine AD cible
$motDePasseDefaut  = "MotDePasseInitial!2024"         # Changer avant utilisation
$changerMotDePasse = $true                            # Force le changement au 1er login

# ============================================================
# 2. FONCTIONS UTILITAIRES
# ============================================================

function Remove-Diacritics {
    <#
        Translittère les caractères accentués en équivalents ASCII
        (é -> e, ç -> c, à -> a, etc.) au lieu de simplement les supprimer.
    #>
    param([string]$Texte)

    $formeDecomposee = $Texte.Normalize([Text.NormalizationForm]::FormD)
    $sb = New-Object System.Text.StringBuilder

    foreach ($caractere in $formeDecomposee.ToCharArray()) {
        $categorie = [Globalization.CharUnicodeInfo]::GetUnicodeCategory($caractere)
        if ($categorie -ne [Globalization.UnicodeCategory]::NonSpacingMark) {
            [void]$sb.Append($caractere)
        }
    }

    return $sb.ToString().Normalize([Text.NormalizationForm]::FormC)
}

function Get-NomUtilisateurUnique {
    <#
        Génère un SamAccountName normalisé et gère les collisions
        (deux homonymes de services différents, etc.) en ajoutant un suffixe numérique.
    #>
    param(
        [string]$Prenom,
        [string]$Nom,
        [string]$Service
    )

    $prenomPropre = (Remove-Diacritics $Prenom) -replace '[^a-zA-Z0-9]', ''
    $nomPropre    = (Remove-Diacritics $Nom)    -replace '[^a-zA-Z0-9]', ''
    $base         = "$($prenomPropre.ToLower()).$($nomPropre.ToLower())"

    $candidat = $base
    $suffixe  = 1

    while ($true) {
        $existant = Get-ADUser -Filter "SamAccountName -eq '$candidat'" -Properties Department -ErrorAction SilentlyContinue

        if (-not $existant) {
            # Nom libre, aucun conflit
            return $candidat
        }
        if ($existant.Department -eq $Service) {
            # Même personne (même service) -> c'est une mise à jour, pas une collision
            return $candidat
        }

        # Homonyme dans un autre service -> on suffixe
        $suffixe++
        $candidat = "$base$suffixe"
    }
}

# ============================================================
# 3. CHARGEMENT DU MODULE ACTIVE DIRECTORY
# ============================================================
Write-Output "=== Démarrage du script de provisionnement AD ==="
if ($ModeTest) {
    Write-Output "*** MODE TEST ACTIVÉ — aucune écriture ne sera faite dans l'AD ***"
}
Write-Output "Chargement du module Active Directory..."

try {
    Import-Module ActiveDirectory -ErrorAction Stop
    Write-Output "Module AD chargé avec succès."
} catch {
    Write-Error "Impossible de charger le module ActiveDirectory. Vérifiez l'installation des RSAT."
    exit 1
}

# ============================================================
# 4. LECTURE DU FICHIER CSV
# ============================================================
Write-Output "Lecture du fichier CSV : $cheminCSV"

if (-not (Test-Path $cheminCSV)) {
    Write-Error "Fichier CSV introuvable : $cheminCSV"
    exit 1
}

# Encodage UTF8 explicite : plus fiable que "Default", qui dépend de la
# locale régionale du poste et peut corrompre les accents selon la machine.
$utilisateurs = Import-Csv $cheminCSV -Delimiter ";" -Encoding UTF8
Write-Output "$($utilisateurs.Count) utilisateur(s) trouvé(s) dans le fichier CSV."

# ============================================================
# 5. TRAITEMENT DES UTILISATEURS
# ============================================================
$compteur = @{ Créés = 0; MisÀJour = 0; Ignorés = 0; Erreurs = 0 }

foreach ($utilisateur in $utilisateurs) {

    # Vérification des champs obligatoires
    if (-not ($utilisateur.prenom -and $utilisateur.nom -and $utilisateur.service)) {
        Write-Warning "Ligne ignorée — champs obligatoires manquants : $($utilisateur | ConvertTo-Json -Compress)"
        $compteur.Ignorés++
        continue
    }

    try {
        $nomUtilisateur = Get-NomUtilisateurUnique -Prenom $utilisateur.prenom -Nom $utilisateur.nom -Service $utilisateur.service
        $upn            = "$nomUtilisateur@$domaine"

        Write-Output "`n--- Traitement : $($utilisateur.prenom) $($utilisateur.nom) ($nomUtilisateur) ---"

        $motDePasseSecurise = ConvertTo-SecureString $motDePasseDefaut -AsPlainText -Force
        $utilisateurAD      = Get-ADUser -Filter "SamAccountName -eq '$nomUtilisateur'" -ErrorAction SilentlyContinue

        if ($utilisateurAD) {
            # ── Mise à jour d'un compte existant ──
            if ($ModeTest) {
                Write-Output "  ► [SIMULATION] Mise à jour prévue pour $nomUtilisateur (service: $($utilisateur.service))"
            } else {
                Write-Output "  ► Compte existant — mise à jour en cours..."
                Set-ADUser -Identity $nomUtilisateur `
                    -DisplayName "$($utilisateur.prenom) $($utilisateur.nom)" `
                    -GivenName   $utilisateur.prenom `
                    -Surname     $utilisateur.nom `
                    -Department  $utilisateur.service
                Write-Output "  ✓ Compte mis à jour."
            }
            $compteur.MisÀJour++

        } else {
            # ── Création d'un nouveau compte ──
            if ($ModeTest) {
                Write-Output "  ► [SIMULATION] Création prévue : $upn (service: $($utilisateur.service))"
            } else {
                Write-Output "  ► Nouveau compte — création en cours..."
                New-ADUser `
                    -Name                  "$($utilisateur.prenom) $($utilisateur.nom)" `
                    -SamAccountName        $nomUtilisateur `
                    -UserPrincipalName     $upn `
                    -GivenName             $utilisateur.prenom `
                    -Surname               $utilisateur.nom `
                    -DisplayName           "$($utilisateur.prenom) $($utilisateur.nom)" `
                    -AccountPassword       $motDePasseSecurise `
                    -Enabled               $true `
                    -ChangePasswordAtLogon $changerMotDePasse `
                    -Department            $utilisateur.service `
                    -EmailAddress          $upn
                Write-Output "  ✓ Compte créé : $upn"
            }
            $compteur.Créés++
        }

        # ── Gestion des groupes ──
        $groupes = @()
        if ($utilisateur.resp            -eq "X") { $groupes += "resp" }
        if ($utilisateur.'Resp-syndical' -eq "X") { $groupes += "resp-syndical" }
        $groupes += $utilisateur.service   # Ajout automatique au groupe du service

        foreach ($groupe in $groupes) {
            if (Get-ADGroup -Filter "Name -eq '$groupe'" -ErrorAction SilentlyContinue) {
                if ($ModeTest) {
                    Write-Output "  ► [SIMULATION] Ajout prévu au groupe : $groupe"
                } else {
                    Add-ADGroupMember -Identity $groupe -Members $nomUtilisateur -ErrorAction SilentlyContinue
                    Write-Output "  ✓ Ajouté au groupe : $groupe"
                }
            } else {
                Write-Warning "  ✗ Groupe introuvable : $groupe (créer le groupe avant d'exécuter le script)"
            }
        }

    } catch {
        Write-Error "Erreur lors du traitement de $($utilisateur.prenom) $($utilisateur.nom) : $_"
        $compteur.Erreurs++
    }
}

# ============================================================
# 6. RAPPORT DE FIN D'EXÉCUTION
# ============================================================
Write-Output "`n=== Rapport d'exécution ==="
if ($ModeTest) {
    Write-Output "  (Mode simulation — aucune modification réelle n'a été effectuée)"
}
Write-Output "  Comptes créés       : $($compteur.Créés)"
Write-Output "  Comptes mis à jour  : $($compteur.MisÀJour)"
Write-Output "  Lignes ignorées     : $($compteur.Ignorés)"
Write-Output "  Erreurs             : $($compteur.Erreurs)"
Write-Output "=== Traitement terminé ==="
