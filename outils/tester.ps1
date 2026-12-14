# Lance Godot pour un test, un seul à la fois (verrou partagé entre tous les agents).
#
#   powershell -File outils\tester.ps1 -Import
#   powershell -File outils\tester.ps1 -Script res://outils/_x.gd
#   powershell -File outils\tester.ps1 -Jeu [-Images 1200]           # la démo sans fenêtre
#   powershell -File outils\tester.ps1 -Capture C:\chemin\image.png [-Delai 6] [-Vue "x,y,z,cx,cy,cz"] [-Etat jeu] [-Energie 40] [-Taille 1600x900]
#
# La sortie de Godot (texte et erreurs) est affichée à la fin.
param(
	[switch]$Import,
	[string]$Script = "",
	[switch]$Jeu,
	[int]$Images = 1200,
	[string]$Capture = "",
	[double]$Delai = 6,
	[string]$Vue = "",
	[string]$Etat = "",
	[double]$Energie = -1,
	[string]$Taille = "1600x900",
	[string]$Extra = ""
)

# L'utilisateur a demandé le 14/12/2026 qu'aucun test n'ouvre de fenêtre. -Capture en ouvre une : bloqué.
# Ne pas retirer ce blocage sans son accord.
if ($Capture -ne "") {
	Write-Host "Capture refusée : elle ouvre une fenêtre, l'utilisateur ne le veut pas. Utiliser -Import, -Script ou -Jeu."
	exit 2
}

$projet = Split-Path -Parent $PSScriptRoot
$outils = Join-Path (Split-Path -Parent $projet) "outils\godot"
$console = Join-Path $outils "Godot_v4.7.2-stable_win64_console.exe"
$fenetre = Join-Path $outils "Godot_v4.7.2-stable_win64.exe"
$temp = Join-Path $env:TEMP ("godot_test_" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force $temp | Out-Null

$verrou = New-Object System.Threading.Mutex($false, "Global\LIFE_godot_test")
Write-Host "En attente du verrou Godot..."
[void]$verrou.WaitOne()
try {
	if ($Import) {
		$exe = $console; $arguments = "--headless --path `"$projet`" --import"
	} elseif ($Script -ne "") {
		$exe = $console; $arguments = "--headless --path `"$projet`" --script $Script"
	} elseif ($Jeu) {
		$exe = $console; $arguments = "--headless --path `"$projet`" --quit-after $Images -- --sans-titre $Extra"
	} elseif ($Capture -ne "") {
		$exe = $fenetre
		$arguments = "--path `"$projet`" --resolution $Taille -- --capture `"$Capture`" --delai $Delai"
		if ($Vue -ne "") { $arguments += " --vue $Vue" }
		if ($Etat -ne "") { $arguments += " --etat $Etat" }
		if ($Energie -ge 0) { $arguments += " --energie $Energie" }
		if ($Extra -ne "") { $arguments += " $Extra" }
	} else {
		Write-Host "Rien à faire : -Import, -Script, -Jeu ou -Capture."
		exit 1
	}
	$p = Start-Process $exe -ArgumentList $arguments -RedirectStandardOutput "$temp\sortie.txt" -RedirectStandardError "$temp\erreurs.txt" -NoNewWindow -PassThru -Wait
	Write-Host "---- sortie (code $($p.ExitCode))"
	Get-Content "$temp\sortie.txt" -Encoding UTF8 | Select-Object -Skip 2
	Write-Host "---- erreurs"
	Get-Content "$temp\erreurs.txt" -Encoding UTF8
} finally {
	$verrou.ReleaseMutex()
	Remove-Item -Recurse -Force $temp -ErrorAction SilentlyContinue
}
