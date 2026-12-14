# Ícone do app

Fontes do ícone adaptativo (canvas de 108×108; o Android mostra o círculo
central de 72 e o desenho cabe nos 66 da área segura). Fundo: `#FAF8F5`
(`@color/ic_launcher_background`).

Para regerar os PNG de `android/app/src/main/res/mipmap-*` (precisa de
`rsvg-convert` e da fonte Noto Sans):

```bash
for p in mdpi:108 hdpi:162 xhdpi:216 xxhdpi:324 xxxhdpi:432; do
  d=${p%%:*}; w=${p##*:}
  rsvg-convert -w $w tool/icon/ic_launcher_foreground.svg -o android/app/src/main/res/mipmap-$d/ic_launcher_foreground.png
  rsvg-convert -w $w tool/icon/ic_launcher_monochrome.svg -o android/app/src/main/res/mipmap-$d/ic_launcher_monochrome.png
done
```
