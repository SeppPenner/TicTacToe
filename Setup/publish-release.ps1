<#
    .SYNOPSIS
    Publishes the built installer as an asset of a GitHub release.

    .DESCRIPTION
    The installer is not tracked in this repository, it is attached to the release of its tag.
    The script needs the tag to exist on the remote already, so run it after pushing the tag.
    It reads the GitHub token from the credential store that git push uses, so no token is stored
    anywhere in this repository. Run it in a normal console, git credential fill needs a standard
    input that is not redirected to the null device.

    .PARAMETER Tag
    The tag of the release, three parts and no "v" prefix, for example 1.0.9.

    .PARAMETER Notes
    The release description. Defaults to a pointer to the changelog.

    .EXAMPLE
    .\publish-release.ps1 -Tag 1.0.9
#>
param(
    [Parameter(Mandatory = $true)][string]$Tag,
    [string]$Notes = ""
)

$ErrorActionPreference = "Stop"

$repository = "SeppPenner/TicTacToe"
$installer = Join-Path $PSScriptRoot "TicTacToe-Setup.exe"

if (-not (Test-Path $installer)) {
    throw "The installer is missing. Run build-setup-files.bat and compile TicTacToe-Setup.iss first."
}

if (-not $Notes) {
    $Notes = "See the [Changelog](https://github.com/$repository/blob/master/Changelog.md)."
}

# The same credential store that git push uses, so this needs no token of its own. The query goes
# through the standard input of the process instead of a pipeline, Windows PowerShell 5.1 does not
# pipe into a native command and git then rejects the input as a credential without a protocol field.
$startInfo = New-Object System.Diagnostics.ProcessStartInfo
$startInfo.FileName = "git"
$startInfo.Arguments = "credential fill"
$startInfo.RedirectStandardInput = $true
$startInfo.RedirectStandardOutput = $true
$startInfo.UseShellExecute = $false
$startInfo.CreateNoWindow = $true

$gitProcess = [System.Diagnostics.Process]::Start($startInfo)
$gitProcess.StandardInput.Write("protocol=https`nhost=github.com`n`n")
$gitProcess.StandardInput.Close()
$credential = $gitProcess.StandardOutput.ReadToEnd() -split "`n"
$gitProcess.WaitForExit()

$passwordLine = $credential | Where-Object { $_ -like "password=*" } | Select-Object -First 1
$token = if ($passwordLine) { $passwordLine.Trim().Substring("password=".Length) } else { $null }

if (-not $token) {
    throw "No GitHub token in the credential store. Run git push once and let it authenticate."
}

$headers = @{
    Authorization = "Bearer $token"
    "User-Agent" = "TicTacToe-release"
    Accept = "application/vnd.github+json"
}

# The tag has to be pushed before the release can point at it.
$remoteTag = git ls-remote --tags origin "refs/tags/$Tag"

if (-not $remoteTag) {
    throw "Tag $Tag is not on the remote. Push it first: git push origin $Tag"
}

$release = $null

try {
    $release = Invoke-RestMethod -Uri "https://api.github.com/repos/$repository/releases/tags/$Tag" -Headers $headers -Method Get
    Write-Host "Release $Tag already exists, reusing it."
}
catch {
    $body = @{ tag_name = $Tag; name = $Tag; body = $Notes; draft = $false; prerelease = $false } | ConvertTo-Json
    $release = Invoke-RestMethod -Uri "https://api.github.com/repos/$repository/releases" -Headers $headers -Method Post -Body $body -ContentType "application/json"
    Write-Host "Created release $Tag."
}

$assetName = "TicTacToe-Setup.exe"
$existing = $release.assets | Where-Object { $_.name -eq $assetName }

if ($existing) {
    Invoke-RestMethod -Uri "https://api.github.com/repos/$repository/releases/assets/$($existing.id)" -Headers $headers -Method Delete | Out-Null
    Write-Host "Removed the asset that was already attached."
}

$uploadUri = "https://uploads.github.com/repos/$repository/releases/$($release.id)/assets?name=$assetName"
$asset = Invoke-RestMethod -Uri $uploadUri -Headers $headers -Method Post -InFile $installer -ContentType "application/octet-stream"

Write-Host "Uploaded $assetName, $([math]::Round($asset.size / 1MB, 1)) MB."
Write-Host $release.html_url
