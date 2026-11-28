#!/bin/sh
# Monta a ISO "TC-Acer1410": Tiny Core 17.x CorePure64 + extensões pré-carregadas + ajustes.
#
#   sh build.sh check   verifica espelho, versão do kernel e se todas as extensões existem
#   sh build.sh         gera TC-Acer1410.iso
#
# Variáveis opcionais: MIRROR, SERIES, WORK, OUT
set -eu

MIRROR=${MIRROR:-https://ftp.nl.freebsd.org/os/Linux/distr/tinycorelinux}
SERIES=${SERIES:-17.x}
BASE="$MIRROR/$SERIES/x86_64"
REPO="$BASE/tcz"
HERE=$(cd "$(dirname "$0")" && pwd)
WORK=${WORK:-$HERE/work}
OUT=${OUT:-$HERE/TC-Acer1410.iso}
MODE=${1:-iso}
LIST="$HERE/extensions.lst"
OV="$HERE/overlay"
TCZ="$WORK/cache/tcz"

die() { echo "ERRO: $*" >&2; exit 1; }
say() { echo "==> $*"; }

for t in curl cpio gzip xorriso md5sum grep sed; do
  command -v "$t" >/dev/null 2>&1 ||
    die "falta o programa '$t' (Debian/Ubuntu: sudo apt install curl cpio xorriso isolinux)"
done
[ -f "$LIST" ] && [ -d "$OV" ] || die "rode o script de dentro da pasta do projeto"

fetch() { curl -fL --retry 3 --connect-timeout 20 -sS -o "$2.part" "$1" && mv "$2.part" "$2"; }

mkdir -p "$TCZ"

# ---------- 1. ISO base ----------
ISO="$WORK/cache/CorePure64-current.iso"
if [ ! -s "$ISO" ]; then
  say "baixando CorePure64"
  fetch "$BASE/release/CorePure64-current.iso" "$ISO"
fi
c=$(curl -sL -o "$WORK/cache/iso.md5" -w '%{http_code}' "$BASE/release/CorePure64-current.iso.md5.txt" || true)
if [ "$c" = 200 ]; then
  [ "$(cut -d' ' -f1 "$WORK/cache/iso.md5")" = "$(md5sum "$ISO" | cut -d' ' -f1)" ] ||
    { rm -f "$ISO"; die "md5 da ISO base não confere; apaguei, rode de novo"; }
else
  echo "AVISO: o espelho não publica md5 para CorePure64-current.iso; ISO base sem verificação"
fi

rm -rf "$WORK/iso"; mkdir -p "$WORK/iso"
xorriso -osirrox on -indev "$ISO" -extract / "$WORK/iso" >/dev/null 2>&1 || die "não consegui abrir a ISO base"
chmod -R u+w "$WORK/iso"

B="$WORK/iso/boot"
KERNEL=$(ls "$B" | grep -E '^vmlinuz' || true)
INITRD=$(ls "$B" | grep -E '\.gz$' || true)
[ "$(echo "$KERNEL" | wc -l)" = 1 ] && [ -n "$KERNEL" ] || die "kernel não identificado em boot/: $(ls "$B")"
[ "$(echo "$INITRD" | wc -l)" = 1 ] && [ -n "$INITRD" ] || die "initrd não identificado em boot/: $(ls "$B")"
[ -f "$B/isolinux/isolinux.bin" ] || die "isolinux.bin não encontrado em boot/isolinux/"

KVER=$(grep -aoE '[0-9]+\.[0-9]+\.[0-9]+(\.[0-9]+)?-tinycore64' "$B/$KERNEL" | head -n1 || true)
[ -n "$KVER" ] || die "não consegui descobrir a versão do kernel em $KERNEL"
say "kernel $KVER  (arquivos: $KERNEL, $INITRD)"

# ---------- 2. Resolver extensões e dependências ----------
norm() { sed -e 's/#.*//' -e 's/[[:space:]]//g' -e '/^$/d' -e "s/KERNEL/$KVER/g" -e 's/\.tcz$//' -e 's/$/.tcz/'; }

: > "$WORK/all.lst"; : > "$WORK/missing.lst"
norm < "$LIST" > "$WORK/queue"
say "resolvendo dependências (pode levar alguns minutos)"
while [ -s "$WORK/queue" ]; do
  n=$(sed -n 1p "$WORK/queue"); sed 1d "$WORK/queue" > "$WORK/queue.new"; mv "$WORK/queue.new" "$WORK/queue"
  grep -qxF "$n" "$WORK/all.lst" && continue
  c=$(curl -sI -o /dev/null -w '%{http_code}' "$REPO/$n" || true)
  if [ "$c" != 200 ]; then echo "$n" >> "$WORK/missing.lst"; continue; fi
  echo "$n" >> "$WORK/all.lst"
  c=$(curl -sL -o "$TCZ/$n.dep" -w '%{http_code}' "$REPO/$n.dep" || true)
  case $c in
    200) norm < "$TCZ/$n.dep" >> "$WORK/queue" ;;
    404) rm -f "$TCZ/$n.dep" ;;
    *)   die "falha (HTTP $c) ao ler $n.dep" ;;
  esac
done
if [ -s "$WORK/missing.lst" ]; then
  echo "Extensões NÃO encontradas em $REPO:" >&2
  sort -u "$WORK/missing.lst" | sed 's/^/  - /' >&2
  die "ajuste extensions.lst (ou tente outro MIRROR, ex.: MIRROR=http://repo.tinycorelinux.net) e rode de novo"
fi
say "$(wc -l < "$WORK/all.lst") extensões (com dependências) encontradas"
[ "$MODE" = check ] && { say "verificação concluída: tudo existe no espelho"; exit 0; }

# ---------- 3. Baixar e conferir ----------
say "baixando extensões"
while read -r n; do
  [ -s "$TCZ/$n" ] || fetch "$REPO/$n" "$TCZ/$n"
  [ -s "$TCZ/$n.md5.txt" ] || fetch "$REPO/$n.md5.txt" "$TCZ/$n.md5.txt"
  [ "$(cut -d' ' -f1 "$TCZ/$n.md5.txt")" = "$(md5sum "$TCZ/$n" | cut -d' ' -f1)" ] ||
    { rm -f "$TCZ/$n"; die "md5 não confere: $n (apaguei; rode de novo)"; }
done < "$WORK/all.lst"

CDE="$WORK/iso/cde"; rm -rf "$CDE"; mkdir -p "$CDE/optional"
while read -r n; do
  cp "$TCZ/$n" "$TCZ/$n.md5.txt" "$CDE/optional/"
  [ -f "$TCZ/$n.dep" ] && cp "$TCZ/$n.dep" "$CDE/optional/"
done < "$WORK/all.lst"
norm < "$LIST" > "$CDE/onboot.lst"

# ---------- 4. Ajustes (overlay) concatenados ao initrd ----------
say "aplicando ajustes"
find "$OV" -type f \( -path '*/bin/*' -o -path '*/sbin/*' -o -name bootlocal.sh \) -exec chmod 755 {} +
( cd "$OV" && find . ! -path './home/tc' ! -path './home/tc/*' | cpio -o -H newc -R 0:0 --quiet | gzip -9 ) > "$WORK/ov-root.gz"
( cd "$OV" && find ./home/tc | cpio -o -H newc -R 1001:50 --quiet | gzip -9 ) > "$WORK/ov-tc.gz"
cat "$B/$INITRD" "$WORK/ov-root.gz" "$WORK/ov-tc.gz" > "$WORK/initrd.new"
mv "$WORK/initrd.new" "$B/$INITRD"

sed -e "s|@KERNEL@|$KERNEL|g" -e "s|@INITRD@|$INITRD|g" "$HERE/isolinux.cfg" > "$B/isolinux/isolinux.cfg"
rm -f "$B/isolinux/boot.cat"

# ---------- 5. Gerar a ISO ----------
HY=""
for f in /usr/lib/ISOLINUX/isohdpfx.bin /usr/share/syslinux/isohdpfx.bin /usr/lib/syslinux/bios/isohdpfx.bin; do
  [ -f "$f" ] && { HY="-isohybrid-mbr $f"; break; }
done
[ -n "$HY" ] || echo "AVISO: isohdpfx.bin não encontrado (pacote 'isolinux'); a ISO não servirá para 'dd', use Ventoy ou Rufus"
say "gerando $OUT"
# shellcheck disable=SC2086
xorriso -as mkisofs -l -J -r -V TC_ACER1410 $HY -no-emul-boot -boot-load-size 4 -boot-info-table \
  -b boot/isolinux/isolinux.bin -c boot/isolinux/boot.cat -o "$OUT" "$WORK/iso" >/dev/null 2>&1 ||
  die "xorriso falhou ao gerar a ISO"
say "pronto: $OUT ($(du -h "$OUT" | cut -f1))  md5: $(md5sum "$OUT" | cut -d' ' -f1)"
