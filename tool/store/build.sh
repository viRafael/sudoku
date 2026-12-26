#!/usr/bin/env bash
# Gera as imagens da Play Store em docs/loja/imagens: ícone, destaque e capturas.
#
#   FLUTTER_ROOT=/caminho/do/flutter tool/store/build.sh
#
# Precisa de rsvg-convert e ffmpeg. A fonte é a Roboto que vem com o Flutter.
set -euo pipefail
cd "$(dirname "$0")/../.."
: "${FLUTTER_ROOT:?defina FLUTTER_ROOT}"
out=docs/loja/imagens
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

cat > "$tmp/fonts.conf" <<XML
<fontconfig><dir>$FLUTTER_ROOT/bin/cache/artifacts/material_fonts</dir>
<cachedir>$tmp/cache</cachedir></fontconfig>
XML
export FONTCONFIG_FILE="$tmp/fonts.conf"
mkdir -p "$out"

# A loja pede ícone de 32 bits com alfa; o resto, PNG de 24 bits sem alfa.
opaque() { ffmpeg -loglevel error -y -i "$1" -pix_fmt rgb24 "$2"; }

# Ícone: os 72 centrais do canvas de 108, com o fundo do ícone adaptativo.
sed -e 's/viewBox="0 0 108 108">/viewBox="18 18 72 72"><rect width="108" height="108" fill="#FAF8F5"\/>/' \
  -e 's/Noto Sans/Roboto/' tool/icon/ic_launcher_foreground.svg > "$tmp/icon.svg"
rsvg-convert -w 512 -h 512 "$tmp/icon.svg" -o "$tmp/icon.png"
ffmpeg -loglevel error -y -i "$tmp/icon.png" -pix_fmt rgba "$out/icone_512.png"

feature() {
  sed -e "s/@TITLE@/$2/" -e "s/@LINE1@/$3/" -e "s/@LINE2@/$4/" \
    tool/store/feature.svg > "$tmp/$1.svg"
  rsvg-convert -w 1024 -h 500 "$tmp/$1.svg" -o "$tmp/$1.png"
  mkdir -p "$out/$1"
  opaque "$tmp/$1.png" "$out/$1/destaque_1024x500.png"
}
feature pt-BR Sudoku 'Dicas que mostram' 'o porquê de cada passo'
feature en-US Sudoku 'Hints that show' 'the why of each step'

STORE_OUT="$tmp/shots" "$FLUTTER_ROOT/bin/flutter" test --no-pub tool/store
for png in "$tmp"/shots/*/*.png; do
  opaque "$png" "$out/$(basename "$(dirname "$png")")/$(basename "$png")"
done
file "$out"/*.png "$out"/*/*.png
