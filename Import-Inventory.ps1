$excelPath = "C:\Users\user\ndunyu_pos\Inventory 23rd May 2026.xlsx"
$dbPath = "$env:USERPROFILE\Documents\ndunyu_pos.db"
$sqlitePath = "C:\Users\user\ndunyu_pos\sqlite3.exe"
$markup = 30

if (-not (Test-Path $sqlitePath)) {
    Write-Host "sqlite3.exe not found at $sqlitePath"
    Write-Host "Please download it from https://sqlite.org/download.html and place it in your project folder"
    exit 1
}

if (-not (Test-Path $excelPath)) {
    Write-Host "Excel file not found at $excelPath"
    exit 1
}

if (-not (Test-Path $dbPath)) {
    Write-Host "Database file not found at $dbPath"
    exit 1
}

Import-Module ImportExcel -ErrorAction Stop
$sheetNames = Get-ExcelSheetInfo -Path $excelPath | Select-Object -ExpandProperty Name
$worksheet = if ($sheetNames -contains 'Sheet1') { 'Sheet1' } else { $sheetNames[0] }
Write-Host "Using worksheet: $worksheet"

function Parse-Decimal {
    param($value)
    if ($null -eq $value) { return $null }
    if ($value -is [double] -or $value -is [int] -or $value -is [decimal] -or $value -is [long]) {
        return [double]$value
    }

    $text = $value.ToString().Trim()
    if ([string]::IsNullOrWhiteSpace($text)) { return $null }

    $text = $text -replace ',', ''
    $text = $text -replace '[^0-9\.\-]', ''
    $result = 0.0
    if ([double]::TryParse($text, [ref]$result)) { return $result }

    if ($text -match '([0-9]+(?:\.[0-9]+)?)') {
        return [double]$matches[1]
    }

    return $null
}

function Escape-JsonString {
    param([string]$text)
    if ($null -eq $text) { return '' }
    return $text -replace '\\', '\\\\' -replace '"', '\"' -replace "`r", '\r' -replace "`n", '\n'
}

function Invoke-Sqlite {
    param([string]$sql)
    $sql | & $sqlitePath $dbPath
}

$data = Import-Excel -Path $excelPath -WorksheetName $worksheet
if ($null -eq $data -or $data.Count -eq 0) {
    Write-Host "No rows read from Excel. Verify the file and worksheet contents."
    exit 1
}

$inserted = 0
$updated = 0
$skipped = 0

foreach ($row in $data) {
    $name = $row.'ITEM NAME'
    if ([string]::IsNullOrWhiteSpace($name)) {
        $skipped++
        continue
    }

    $name = $name.ToString().Trim()
    $qty = Parse-Decimal $row.'NO OF ITEMS'
    $buying = Parse-Decimal $row.'BUYING PRICE'

    if ($qty -eq $null -or $qty -le 0) {
        $skipped++
        continue
    }
    if ($buying -eq $null -or $buying -le 0) {
        $skipped++
        continue
    }

    $target = [math]::Round($buying * (1 + $markup / 100), 2)
    $now = [int64]((Get-Date).ToUniversalTime() - (Get-Date "1970-01-01T00:00:00Z")).TotalMilliseconds
    $id = [guid]::NewGuid().ToString()

    $escapedName = $name -replace "'", "''"
    $escapedJsonName = Escape-JsonString $name

    $exists = (Invoke-Sqlite "SELECT id FROM inventory_items WHERE LOWER(name) = LOWER('$escapedName');" 2>$null | ForEach-Object { $_.Trim() }) -join ''

    if (-not [string]::IsNullOrWhiteSpace($exists)) {
        Invoke-Sqlite "UPDATE inventory_items SET buying_price = $buying, target_selling_price = $target, quantity = $qty, updated_at = $now WHERE id = '$exists';"
        $updated++
        $escapedJsonName = Escape-JsonString $name
        $dataJson = "{`"id`":`"$exists`",`"name`":`"$escapedJsonName`",`"compatibility`":`"`",`"buying_price`":$buying,`"target_selling_price`":$target,`"quantity`":$qty,`"updated_at`":$now}"
        Invoke-Sqlite "INSERT INTO sync_queue (table_name, operation, record_id, data, created_at, synced) VALUES ('inventory_items', 'UPDATE', '$exists', '$dataJson', $now, 0);"
    } else {
        Invoke-Sqlite "INSERT INTO inventory_items (id, name, compatibility, buying_price, target_selling_price, quantity, created_at, updated_at) VALUES ('$id', '$escapedName', '', $buying, $target, $qty, $now, $now);"
        $inserted++
        $escapedJsonName = Escape-JsonString $name
        $dataJson = "{`"id`":`"$id`",`"name`":`"$escapedJsonName`",`"compatibility`":`"`",`"buying_price`":$buying,`"target_selling_price`":$target,`"quantity`":$qty,`"created_at`":$now,`"updated_at`":$now}"
        Invoke-Sqlite "INSERT INTO sync_queue (table_name, operation, record_id, data, created_at, synced) VALUES ('inventory_items', 'INSERT', '$id', '$dataJson', $now, 0);"
    }
}

Write-Host "Done. Inserted: $inserted, Updated: $updated, Skipped: $skipped"
