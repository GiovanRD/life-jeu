# Envoie les changements du jeu sur GitHub, qui fabrique ensuite la version Windows des testeurs
# (voir .github/workflows/version-testeurs.yml).
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File outils\publier.ps1 -Message "Ce qui change pour les joueurs"
#   ... -MessageFichier chemin.txt   # message en plusieurs lignes ou avec des accents
#   ... -SansEnvoi                   # enregistre seulement, sans envoyer
param(
	[string]$Message = "",
	[string]$MessageFichier = "",
	[switch]$SansEnvoi
)

$projet = Split-Path -Parent $PSScriptRoot
$git = Join-Path (Split-Path -Parent $projet) "outils\git\cmd\git.exe"
if (-not (Test-Path $git)) { $git = "git" }
Set-Location $projet

$branche = & $git branch --show-current
if ($branche -ne "main") {
	Write-Host "Arrêt : tu es sur la branche « $branche », pas sur « main »."
	exit 1
}

& $git add -A
if ($LASTEXITCODE -ne 0) { exit 1 }
$fichiers = @(& $git -c core.quotepath=false diff --cached --name-only --diff-filter=ACMR)

# Garde-fou 1 : jamais de secrets ni de cache.
$interdits = @($fichiers | Where-Object { $_ -match '(^|/)\.env|\.env$|^\.godot/|settings\.local\.json$|\.(pem|key)$|(^|/)secrets/' })
$cles = @(& $git diff --cached --name-only -G "(ghp_|github_pat_|sk-)[A-Za-z0-9_-]{16,}|AIza[0-9A-Za-z_-]{20}|PRIVATE KEY[-]{5}")
if ($interdits.Count -gt 0 -or $cles.Count -gt 0) {
	Write-Host "Arrêt : ces fichiers ressemblent à des secrets ou au cache, rien n'est envoyé :"
	$interdits + $cles | ForEach-Object { Write-Host "  $_" }
	& $git reset -q
	exit 1
}

# Garde-fou 2 : les gros fichiers doivent passer par Git LFS.
$lourds = @($fichiers | Where-Object {
	(Test-Path -LiteralPath $_) -and (Get-Item -LiteralPath $_ -Force).Length -gt 5MB -and
	((& $git check-attr filter -- $_) -notmatch 'filter: lfs$')
})
if ($lourds.Count -gt 0) {
	Write-Host "Arrêt : gros fichiers hors de Git LFS (ajouter leur extension à .gitattributes) :"
	$lourds | ForEach-Object { Write-Host "  $_" }
	& $git reset -q
	exit 1
}

& $git diff --cached --quiet
if ($LASTEXITCODE -ne 0) {
	if ($MessageFichier -ne "") {
		& $git commit -q -F $MessageFichier
	} elseif ($Message -ne "") {
		& $git commit -q -m $Message
	} else {
		Write-Host "Arrêt : il faut un -Message ou un -MessageFichier."
		exit 1
	}
	if ($LASTEXITCODE -ne 0) { exit 1 }
	& $git log -1 --stat --format="%h %s" | Select-Object -Last 1
} else {
	Write-Host "Aucun nouveau changement à enregistrer."
}
if ($SansEnvoi) { exit 0 }

# Le travail des autres d'abord ; en cas de conflit, on s'arrête sans rien perdre.
& $git pull --rebase origin main
if ($LASTEXITCODE -ne 0) {
	Write-Host "Arrêt : GitHub est injoignable, ou quelqu'un a modifié les mêmes fichiers. Rien n'est envoyé."
	exit 1
}
& $git push origin main
if ($LASTEXITCODE -ne 0) { exit 1 }
Write-Host "Envoyé. La version des testeurs sera prête dans quelques minutes :"
Write-Host "https://github.com/GiovanRD/life-jeu/releases/tag/derniere-version"
