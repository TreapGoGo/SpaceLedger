<# 
.SYNOPSIS
Read-only Windows drive space scanner for the SpaceLedger skill.

.DESCRIPTION
Collects drive usage, large directories, large files, coarse path tags, and skipped path
information. The scanner writes JSON and optional Markdown reports, but does not alter
scanned data.

.PARAMETER Drive
Target drive letter, such as C: or D:.

.PARAMETER OutputDirectory
Directory where report files will be written.

.PARAMETER Top
Maximum number of entries to keep in each ranking.

.PARAMETER MinLargeFileMB
Minimum file size for the largest-file scan.

.PARAMETER Markdown
Write a Markdown report in addition to JSON.

.PARAMETER AnonymizePaths
Replace the current user's profile path with %USERPROFILE% in report output.

.EXAMPLE
powershell -ExecutionPolicy Bypass -File .\scripts\scan-windows-drive.ps1 -Drive C: -OutputDirectory .\reports -Markdown
#>

[CmdletBinding()]
param(
    [ValidatePattern('^[A-Za-z]:?$')]
    [string]$Drive = 'C:',

    [string]$OutputDirectory = '.',

    [ValidateRange(5, 200)]
    [int]$Top = 25,

    [ValidateRange(1, 1048576)]
    [int]$MinLargeFileMB = 100,

    [switch]$Markdown,

    [switch]$AnonymizePaths
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Continue'

$script:SkippedPaths = New-Object System.Collections.Generic.List[object]
$script:SizeCache = @{}
$script:UserProfilePath = [Environment]::GetFolderPath('UserProfile')

function ConvertTo-Gigabytes {
    param([Nullable[Int64]]$Bytes)

    if ($null -eq $Bytes) {
        return 0
    }

    return [Math]::Round(([double]$Bytes / 1GB), 3)
}

function ConvertTo-Percent {
    param(
        [Nullable[Int64]]$Part,
        [Nullable[Int64]]$Whole
    )

    if ($null -eq $Whole -or $Whole -le 0) {
        return 0
    }

    return [Math]::Round((([double]$Part / [double]$Whole) * 100), 2)
}

function Resolve-DriveRoot {
    param([string]$DriveValue)

    $letter = $DriveValue.TrimEnd(':', '\')
    return "$($letter.ToUpperInvariant()):\"
}

function Convert-PathForReport {
    param([string]$Path)

    if ([string]::IsNullOrWhiteSpace($Path)) {
        return $Path
    }

    if ($AnonymizePaths -and -not [string]::IsNullOrWhiteSpace($script:UserProfilePath)) {
        return $Path.Replace($script:UserProfilePath, '%USERPROFILE%')
    }

    return $Path
}

function Add-SkippedPath {
    param(
        [string]$Path,
        [string]$Reason,
        [string]$Context
    )

    $script:SkippedPaths.Add([PSCustomObject]@{
        Path = Convert-PathForReport -Path $Path
        Reason = $Reason
        Context = $Context
    }) | Out-Null
}

function Get-PathTags {
    param(
        [string]$Path,
        [string]$ItemType
    )

    $tags = New-Object System.Collections.Generic.List[string]
    $lower = $Path.ToLowerInvariant()

    if ($lower -match '\\windows(\\|$)' -or $lower -match '\\program files( \(x86\))?(\\|$)' -or $lower -match '\\programdata\\microsoft(\\|$)') {
        $tags.Add('system-or-program') | Out-Null
    }

    if ($lower -match '\\downloads(\\|$)') {
        $tags.Add('downloads') | Out-Null
    }

    if ($lower -match '\\temp(\\|$)' -or $lower -match '\\tmp(\\|$)') {
        $tags.Add('temp') | Out-Null
    }

    if ($lower -match '\\cache(\\|$)' -or $lower -match 'cache') {
        $tags.Add('cache') | Out-Null
    }

    if ($lower -match '\\wechat files(\\|$)' -or $lower -match '\\xwechat_files(\\|$)' -or $lower -match '\\tencent(\\|$)' -or $lower -match '\\qq(\\|$)') {
        $tags.Add('chat-data') | Out-Null
    }

    if ($lower -match '\\docker(\\|$)' -or $lower -match '\\wsl(\\|$)' -or $lower -match '\\canonicalgrouplimited\.ubuntu_') {
        $tags.Add('container-or-wsl') | Out-Null
    }

    if ($lower -match '\\npm-cache(\\|$)' -or $lower -match '\\pip(\\|$)' -or $lower -match '\\uv(\\|$)' -or $lower -match '\\yarn(\\|$)' -or $lower -match '\\go-build(\\|$)' -or $lower -match '\\cargo(\\|$)' -or $lower -match '\\rustup(\\|$)') {
        $tags.Add('dev-cache-or-tooling') | Out-Null
    }

    if ($lower -match '\\jetbrains(\\|$)' -or $lower -match '\\code(\\|$)' -or $lower -match '\\cursor(\\|$)' -or $lower -match '\\trae(\\|$)' -or $lower -match '\\windsurf(\\|$)') {
        $tags.Add('editor-or-ide') | Out-Null
    }

    if ($lower -match '\\jianyingpro(\\|$)' -or $lower -match '\\clipchamp(\\|$)' -or $lower -match '\\bcut(\\|$)') {
        $tags.Add('media-editor') | Out-Null
    }

    if ($lower -match '\\zoom(\\|$)' -or $lower -match '\\larkshell(\\|$)' -or $lower -match '\\feishu(\\|$)' -or $lower -match '\\tencentmeeting(\\|$)') {
        $tags.Add('meeting-or-collaboration') | Out-Null
    }

    if ($ItemType -eq 'File') {
        $extension = [System.IO.Path]::GetExtension($Path).ToLowerInvariant()
        switch ($extension) {
            '.vhdx' { $tags.Add('virtual-disk') | Out-Null }
            '.vhd' { $tags.Add('virtual-disk') | Out-Null }
            '.iso' { $tags.Add('disk-image') | Out-Null }
            '.zip' { $tags.Add('archive') | Out-Null }
            '.7z' { $tags.Add('archive') | Out-Null }
            '.rar' { $tags.Add('archive') | Out-Null }
            '.msi' { $tags.Add('installer') | Out-Null }
            '.exe' { $tags.Add('installer-or-executable') | Out-Null }
            '.mp4' { $tags.Add('media') | Out-Null }
            '.mov' { $tags.Add('media') | Out-Null }
            '.mkv' { $tags.Add('media') | Out-Null }
            '.log' { $tags.Add('log') | Out-Null }
            '.dmp' { $tags.Add('crash-dump') | Out-Null }
            '.hprof' { $tags.Add('crash-dump') | Out-Null }
            '.db' { $tags.Add('database') | Out-Null }
            '.sqlite' { $tags.Add('database') | Out-Null }
        }
    }

    if ($tags.Count -eq 0) {
        $tags.Add('unknown') | Out-Null
    }

    return $tags.ToArray()
}

function Get-DirectorySize {
    param([string]$Path)

    $cacheKey = $Path.ToLowerInvariant()
    if ($script:SizeCache.ContainsKey($cacheKey)) {
        return $script:SizeCache[$cacheKey]
    }

    $total = [Int64]0
    $fileCount = [Int64]0
    $errorRecords = @()

    try {
        $files = Get-ChildItem -LiteralPath $Path -Force -Recurse -File -ErrorAction SilentlyContinue -ErrorVariable errorRecords
        foreach ($file in $files) {
            $total += [Int64]$file.Length
            $fileCount += 1
        }
    }
    catch {
        Add-SkippedPath -Path $Path -Reason $_.Exception.Message -Context 'directory-size'
    }

    foreach ($errorRecord in $errorRecords) {
        Add-SkippedPath -Path $Path -Reason $errorRecord.Exception.Message -Context 'directory-size'
    }

    $result = [PSCustomObject]@{
        SizeBytes = $total
        FileCount = $fileCount
    }

    $script:SizeCache[$cacheKey] = $result
    return $result
}

function Get-EntrySummary {
    param([System.IO.FileSystemInfo]$Entry)

    $isDirectory = ($Entry.Attributes -band [System.IO.FileAttributes]::Directory) -ne 0

    if ($isDirectory) {
        $measurement = Get-DirectorySize -Path $Entry.FullName
        $sizeBytes = [Int64]$measurement.SizeBytes
        $fileCount = [Int64]$measurement.FileCount
        $type = 'Directory'
    }
    else {
        $sizeBytes = [Int64]$Entry.Length
        $fileCount = 1
        $type = 'File'
    }

    return [PSCustomObject]@{
        Path = Convert-PathForReport -Path $Entry.FullName
        Type = $type
        SizeBytes = $sizeBytes
        SizeGB = ConvertTo-Gigabytes -Bytes $sizeBytes
        FileCount = $fileCount
        Tags = Get-PathTags -Path $Entry.FullName -ItemType $type
    }
}

function Get-ChildSummaries {
    param(
        [string]$Path,
        [int]$Limit
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        return @()
    }

    $errorRecords = @()
    $children = @()

    try {
        $children = Get-ChildItem -LiteralPath $Path -Force -ErrorAction SilentlyContinue -ErrorVariable errorRecords
    }
    catch {
        Add-SkippedPath -Path $Path -Reason $_.Exception.Message -Context 'child-summary'
    }

    foreach ($errorRecord in $errorRecords) {
        Add-SkippedPath -Path $Path -Reason $errorRecord.Exception.Message -Context 'child-summary'
    }

    $summaries = foreach ($child in $children) {
        Get-EntrySummary -Entry $child
    }

    return @($summaries | Sort-Object SizeBytes -Descending | Select-Object -First $Limit)
}

function Get-LargestFiles {
    param(
        [string]$Path,
        [int]$Limit,
        [int]$MinimumMB
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        return @()
    }

    $threshold = [Int64]$MinimumMB * 1MB
    $errorRecords = @()
    $files = @()

    try {
        $files = Get-ChildItem -LiteralPath $Path -Force -Recurse -File -ErrorAction SilentlyContinue -ErrorVariable errorRecords |
            Where-Object { $_.Length -ge $threshold } |
            Sort-Object Length -Descending |
            Select-Object -First $Limit
    }
    catch {
        Add-SkippedPath -Path $Path -Reason $_.Exception.Message -Context 'largest-files'
    }

    foreach ($errorRecord in $errorRecords) {
        Add-SkippedPath -Path $Path -Reason $errorRecord.Exception.Message -Context 'largest-files'
    }

    $result = foreach ($file in $files) {
        [PSCustomObject]@{
            Path = Convert-PathForReport -Path $file.FullName
            Type = 'File'
            SizeBytes = [Int64]$file.Length
            SizeGB = ConvertTo-Gigabytes -Bytes $file.Length
            LastWriteTime = $file.LastWriteTime.ToString('o')
            Tags = Get-PathTags -Path $file.FullName -ItemType 'File'
        }
    }

    return @($result)
}

function New-Bar {
    param(
        [double]$Value,
        [double]$Max,
        [int]$Width = 24
    )

    if ($Max -le 0) {
        return ('-' * $Width)
    }

    $filled = [Math]::Min($Width, [Math]::Max(0, [int][Math]::Round(($Value / $Max) * $Width)))
    return ('#' * $filled) + ('-' * ($Width - $filled))
}

function Add-MarkdownTable {
    param(
        [System.Text.StringBuilder]$Builder,
        [string]$Title,
        [object[]]$Rows
    )

    [void]$Builder.AppendLine("## $Title")
    [void]$Builder.AppendLine()

    [object[]]$rowList = @()
    if ($null -ne $Rows) {
        $rowList = @($Rows)
    }

    if ($rowList.Count -eq 0) {
        [void]$Builder.AppendLine("No entries found.")
        [void]$Builder.AppendLine()
        return
    }

    $max = [double](($rowList | Measure-Object -Property SizeGB -Maximum).Maximum)

    [void]$Builder.AppendLine('| Size GB | Bar | Type | Tags | Path |')
    [void]$Builder.AppendLine('| ---: | --- | --- | --- | --- |')

    foreach ($row in $rowList) {
        $bar = New-Bar -Value ([double]$row.SizeGB) -Max $max
        $tags = ($row.Tags -join ', ')
        $path = [string]$row.Path
        [void]$Builder.AppendLine(('| {0} | `{1}` | {2} | {3} | `{4}` |' -f $row.SizeGB, $bar, $row.Type, $tags, $path))
    }

    [void]$Builder.AppendLine()
}

function Convert-ReportToMarkdown {
    param([object]$Report)

    $builder = New-Object System.Text.StringBuilder

    [void]$builder.AppendLine('# SpaceLedger Report')
    [void]$builder.AppendLine()
    [void]$builder.AppendLine("Generated: $($Report.Scan.GeneratedAt)")
    [void]$builder.AppendLine(('Target drive: `{0}`' -f $Report.Scan.DriveRoot))
    [void]$builder.AppendLine("Mode: read-only scan")
    [void]$builder.AppendLine()

    [void]$builder.AppendLine('## Disk Health')
    [void]$builder.AppendLine()
    [void]$builder.AppendLine('| Total GB | Used GB | Free GB | Used % | Free % |')
    [void]$builder.AppendLine('| ---: | ---: | ---: | ---: | ---: |')
    [void]$builder.AppendLine(('| {0} | {1} | {2} | {3} | {4} |' -f $Report.Drive.TotalGB, $Report.Drive.UsedGB, $Report.Drive.FreeGB, $Report.Drive.UsedPercent, $Report.Drive.FreePercent))
    [void]$builder.AppendLine()

    Add-MarkdownTable -Builder $builder -Title 'Top Root Entries' -Rows $Report.TopRootEntries

    foreach ($focus in $Report.FocusAreas) {
        Add-MarkdownTable -Builder $builder -Title "Focus Area: $($focus.Name)" -Rows $focus.TopChildren
    }

    Add-MarkdownTable -Builder $builder -Title 'Largest Files' -Rows $Report.LargestFiles

    [void]$builder.AppendLine('## Skipped Paths')
    [void]$builder.AppendLine()
    [void]$builder.AppendLine("Skipped path records: $($Report.SkippedPaths.Count)")
    [void]$builder.AppendLine()

    if ($Report.SkippedPaths.Count -gt 0) {
        [void]$builder.AppendLine('| Context | Reason | Path |')
        [void]$builder.AppendLine('| --- | --- | --- |')
        foreach ($record in ($Report.SkippedPaths | Select-Object -First 30)) {
            $reason = ([string]$record.Reason).Replace('|', '/')
            [void]$builder.AppendLine(('| {0} | {1} | `{2}` |' -f $record.Context, $reason, $record.Path))
        }
        [void]$builder.AppendLine()
    }

    [void]$builder.AppendLine('## Safety Note')
    [void]$builder.AppendLine()
    [void]$builder.AppendLine('This report was generated by read-only enumeration. It is evidence for a migration or cleanup plan, not an automated cleanup action.')

    return $builder.ToString()
}

$driveRoot = Resolve-DriveRoot -DriveValue $Drive
if (-not (Test-Path -LiteralPath $driveRoot)) {
    throw "Drive root '$driveRoot' was not found."
}

$driveLetter = $driveRoot.Substring(0, 1)
$driveInfo = Get-PSDrive -Name $driveLetter -PSProvider FileSystem
$totalBytes = [Int64]($driveInfo.Used + $driveInfo.Free)
$usedBytes = [Int64]$driveInfo.Used
$freeBytes = [Int64]$driveInfo.Free

$topRootEntries = Get-ChildSummaries -Path $driveRoot -Limit $Top

$focusDefinitions = @(
    @{ Name = 'Current user profile'; Path = $env:USERPROFILE },
    @{ Name = 'Documents'; Path = [Environment]::GetFolderPath('MyDocuments') },
    @{ Name = 'Desktop'; Path = [Environment]::GetFolderPath('Desktop') },
    @{ Name = 'Downloads'; Path = Join-Path -Path $env:USERPROFILE -ChildPath 'Downloads' },
    @{ Name = 'Pictures'; Path = [Environment]::GetFolderPath('MyPictures') },
    @{ Name = 'Videos'; Path = [Environment]::GetFolderPath('MyVideos') },
    @{ Name = 'AppData'; Path = Join-Path -Path $env:USERPROFILE -ChildPath 'AppData' },
    @{ Name = 'AppData Local'; Path = $env:LOCALAPPDATA },
    @{ Name = 'AppData Roaming'; Path = $env:APPDATA },
    @{ Name = 'ProgramData'; Path = $env:ProgramData }
)

$focusAreas = foreach ($definition in $focusDefinitions) {
    $focusPath = [string]$definition.Path
    if (-not [string]::IsNullOrWhiteSpace($focusPath) -and (Test-Path -LiteralPath $focusPath)) {
        [PSCustomObject]@{
            Name = $definition.Name
            Path = Convert-PathForReport -Path $focusPath
            TopChildren = Get-ChildSummaries -Path $focusPath -Limit $Top
        }
    }
}

$largestFiles = Get-LargestFiles -Path $driveRoot -Limit $Top -MinimumMB $MinLargeFileMB

$report = [PSCustomObject]@{
    SchemaVersion = '1.0'
    Scan = [PSCustomObject]@{
        GeneratedAt = (Get-Date).ToString('o')
        DriveRoot = $driveRoot
        ReadOnly = $true
        Top = $Top
        MinLargeFileMB = $MinLargeFileMB
        Anonymized = [bool]$AnonymizePaths
    }
    Drive = [PSCustomObject]@{
        TotalBytes = $totalBytes
        UsedBytes = $usedBytes
        FreeBytes = $freeBytes
        TotalGB = ConvertTo-Gigabytes -Bytes $totalBytes
        UsedGB = ConvertTo-Gigabytes -Bytes $usedBytes
        FreeGB = ConvertTo-Gigabytes -Bytes $freeBytes
        UsedPercent = ConvertTo-Percent -Part $usedBytes -Whole $totalBytes
        FreePercent = ConvertTo-Percent -Part $freeBytes -Whole $totalBytes
    }
    TopRootEntries = $topRootEntries
    FocusAreas = @($focusAreas)
    LargestFiles = $largestFiles
    SkippedPaths = $script:SkippedPaths.ToArray()
}

$timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$safeDriveName = $driveRoot.Substring(0, 1).ToUpperInvariant()
$outputRoot = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputDirectory)

if (-not (Test-Path -LiteralPath $outputRoot)) {
    New-Item -Path $outputRoot -ItemType Directory -Force | Out-Null
}

$jsonPath = Join-Path -Path $outputRoot -ChildPath "spaceledger-$safeDriveName-$timestamp.json"
$report | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $jsonPath -Encoding UTF8

$written = New-Object System.Collections.Generic.List[string]
$written.Add($jsonPath) | Out-Null

if ($Markdown) {
    $markdownPath = Join-Path -Path $outputRoot -ChildPath "spaceledger-$safeDriveName-$timestamp.md"
    Convert-ReportToMarkdown -Report $report | Set-Content -LiteralPath $markdownPath -Encoding UTF8
    $written.Add($markdownPath) | Out-Null
}

[PSCustomObject]@{
    Status = 'completed'
    Mode = 'read-only'
    Drive = $driveRoot
    Reports = $written.ToArray()
    FreeGB = $report.Drive.FreeGB
    SkippedPathRecords = $report.SkippedPaths.Count
} | Format-List
