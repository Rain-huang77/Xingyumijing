$ErrorActionPreference = 'Stop'
$proj = 'E:\godot\星屿秘境'
$tar  = Join-Path $env:TEMP 'xingyu_payload.tar.gz'
$extract = Join-Path $env:TEMP 'xingyu_payload_extract'
if (-not (Test-Path $proj)) { throw "missing $proj" }
if (-not (Test-Path $tar)) { throw "missing $tar" }

if (Test-Path $extract) { Remove-Item -Recurse -Force $extract }
New-Item -ItemType Directory -Path $extract | Out-Null
tar -xzf $tar -C $extract
Write-Host 'extracted'

$kill = @(
  'sprites','prefabs','scenes\old','scenes\test','scenes\demo',
  'scenes\main.tscn','scenes\farm.tscn','scenes\farm.gd','scenes\farm.gd.uid',
  'scenes\prefabs','node_2d.tscn','assets\sprites',
  'scripts\pixel_sprites.gd','scripts\pixel_sprites.gd.uid',
  'scripts\test','tools\export_sprites.gd','tools\export_sprites.gd.uid'
)
foreach ($k in $kill) {
  $p = Join-Path $proj $k
  if (Test-Path $p) { Remove-Item -Recurse -Force $p; Write-Host "DEL $k" }
}

Get-ChildItem $extract -Force | ForEach-Object {
  $dest = Join-Path $proj $_.Name
  if ($_.PSIsContainer) {
    robocopy $_.FullName $dest /E /NFL /NDL /NJH /NJS /nc /ns /np | Out-Null
    Write-Host "DIR $($_.Name)"
  } else {
    Copy-Item $_.FullName $dest -Force
    Write-Host "FILE $($_.Name)"
  }
}

$desk = 'C:\Users\Admin（无密码）\Desktop\grokbot工作目录\xingyu-art\hd2d'
$docHd = Join-Path $proj 'docs\hd2d'
New-Item -ItemType Directory -Force -Path $docHd | Out-Null
foreach ($f in @('farm_opening_size_table.md','farm_opening_assets.md','PIPELINE.md')) {
  $src = Join-Path $desk $f
  if (Test-Path $src) {
    Copy-Item $src (Join-Path $docHd $f) -Force
    Write-Host "DOC desk->$f"
  }
}

$kb = Join-Path $proj 'docs\知识库.md'
if (Test-Path $kb) {
  $enc = New-Object System.Text.UTF8Encoding $false
  $t = [System.IO.File]::ReadAllText($kb, $enc)
  if ($t -notmatch '尺寸终表 v1') {
    $note = "`r`n`r`n## 尺寸终表 v1（已锁）`r`n见 docs/hd2d/farm_opening_size_table.md 与 scripts/hd2d.gd。1格=1m；18格6×3；正交 pitch−50°/yaw45°/size12；角色高1.6m。`r`n"
    [System.IO.File]::AppendAllText($kb, $note, $enc)
    Write-Host 'KB patched'
  }
}

Write-Host '--- verify ---'
@(
  'project.godot','scripts\hd2d.gd','scenes\farm\farm.tscn','scenes\farm\farm.gd',
  'scenes\boot\boot.tscn','scenes\player\player.tscn','autoloads\scene_router.gd',
  'docs\framework.md','docs\hd2d\farm_opening_size_table.md','shaders\lit_sprite.gdshader'
) | ForEach-Object {
  $ok = Test-Path (Join-Path $proj $_)
  Write-Host ("{0} {1}" -f ($(if($ok){'OK'}else{'NO'}), $_))
}
# grep constants
Select-String -Path (Join-Path $proj 'scripts\hd2d.gd') -Pattern 'CELL|CHAR_HEIGHT|CAM_PITCH|CAM_YAW|CAM_SIZE' | ForEach-Object { $_.Line.Trim() }
Write-Host 'sprites?' (Test-Path (Join-Path $proj 'sprites'))
Write-Host 'DONE'
