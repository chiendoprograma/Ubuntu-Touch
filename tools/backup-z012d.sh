# Backup das particoes criticas do Zenfone 3 (ASUS_Z012D), rodando DENTRO do TWRP.
# Uso (no Terminal do TWRP):  sh /sdcard/backup-z012d.sh
# Se houver microSD montado, grava la; senao grava em /sdcard (que fica no /data).

DEV=/dev/block/bootdevice/by-name
PARTS="persist persdata persistent modemst1 modemst2 fsg fsc factory asdf asuskey asuskey2 asuskey3 asuskey4 asuskey5 asuskey6 config keystore sec devinfo sysinfo syscfg misc mcfg boot recovery"

BASE=/sdcard
for d in /external_sd /sdcard1 /usb_otg; do
  if grep -q " $d " /proc/mounts; then BASE=$d; break; fi
done
OUT=$BASE/backup_z012d
mkdir -p "$OUT" || { echo "ERRO: nao consegui criar $OUT"; exit 1; }
echo "Gravando em: $OUT"

fail=0
for p in $PARTS; do
  if [ ! -e "$DEV/$p" ]; then echo "PULOU  $p (nao existe)"; continue; fi
  dd if="$DEV/$p" of="$OUT/$p.img" bs=4096 2>/dev/null
  if cmp "$DEV/$p" "$OUT/$p.img" >/dev/null 2>&1; then
    echo "OK     $p"
  else
    echo "FALHOU $p"; fail=$((fail+1))
  fi
done
sync
echo "Total de falhas: $fail"
echo "Pasta: $OUT"
