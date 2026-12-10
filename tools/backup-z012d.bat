@echo off
REM Backup das particoes criticas do Zenfone 3 (ASUS_Z012D) via adb, com o TWRP aberto.
REM Nao precisa montar o /data. Grava em /tmp (RAM do recovery), baixa e confere MD5.
setlocal
set OUT=backup_z012d
if not exist %OUT% mkdir %OUT%

adb get-state | find "recovery" >nul
if errorlevel 1 (
  echo O celular nao esta em modo recovery/TWRP com adb ativo. Abortando.
  exit /b 1
)

for %%P in (persist persdata persistent modemst1 modemst2 fsg fsc factory asdf asuskey asuskey2 asuskey3 asuskey4 asuskey5 asuskey6 config keystore sec devinfo sysinfo syscfg misc mcfg boot recovery) do (
  echo === %%P ===
  adb shell "dd if=/dev/block/bootdevice/by-name/%%P of=/tmp/%%P.img bs=4096 && md5sum /tmp/%%P.img > /tmp/%%P.md5"
  adb pull /tmp/%%P.img %OUT%\%%P.img
  adb pull /tmp/%%P.md5 %OUT%\%%P.md5
  adb shell "rm -f /tmp/%%P.img /tmp/%%P.md5"
)

echo.
echo === Conferindo MD5 ===
powershell -NoProfile -Command "Get-ChildItem '%OUT%\*.md5' | ForEach-Object { $exp=(Get-Content $_.FullName).Split(' ')[0]; $img=$_.FullName -replace '\.md5$','.img'; if(Test-Path $img){ $act=(Get-FileHash $img -Algorithm MD5).Hash.ToLower(); if($exp -eq $act){'OK      ' + $_.BaseName}else{'FALHOU  ' + $_.BaseName} } else {'FALTA   ' + $_.BaseName} }"
echo.
echo === Coletando fstab e informacoes do aparelho ===
if not exist %OUT%\info mkdir %OUT%\info
adb shell mount /system >nul 2>&1
adb pull /etc/recovery.fstab %OUT%\info\recovery.fstab
adb pull /system/vendor/etc/fstab.qcom %OUT%\info\fstab.qcom
adb pull /vendor/etc/fstab.qcom %OUT%\info\fstab.vendor.qcom
adb shell "find /system /system_root /vendor -name 'fstab*' 2>/dev/null" > %OUT%\info\fstab_paths.txt
adb shell "ls -l /dev/block/bootdevice/by-name" > %OUT%\info\by-name.txt
adb shell "cat /proc/partitions" > %OUT%\info\partitions.txt
adb shell getprop > %OUT%\info\getprop_recovery.txt
echo Arquivos em %OUT%\info (pode me mandar o conteudo de fstab_paths.txt e dos fstab).
echo.
echo Pronto. Guarde a pasta %OUT% em mais de um lugar (PC + nuvem/pendrive).
endlocal
