#!/usr/bin/env python3
"""Confere que um APK ou AAB é o Sudoku oficial, sem nada dos apps de teste.

    python3 tool/release/check_official.py app-release.apk app-release.aab

Falha (código 1) se achar o ID ou o nome do Sudoku Teste ou do Sudoku Medição,
as partidas prontas, a tela de teste, a permissão de internet ou de câmera ou uma biblioteca de 64 bits que
não sirva para aparelhos com páginas de memória de 16 KB, ou se faltarem as
licenças. Só usa a biblioteca padrão do Python.
"""

import struct
import sys
import zipfile

ID = "io.github.virafael.sudoku"
PAGE = 16 * 1024

# Procurados no manifesto e no código Dart compilado. O workflow "APK de teste"
# confere que este script recusa o APK de teste, para a lista não envelhecer.
FORBIDDEN = [
    f"{ID}.teste",
    f"{ID}.teste32",
    f"{ID}.medicao",
    "Sudoku Teste",
    "Sudoku Teste 32",
    "Sudoku Medição",
    "Partidas de teste",
    "Teste no celular",
    "io.github.virafael.sudoku/teste",
    "TesteActivity",
    # Só no Sudoku Teste, até o leitor de QR entrar no oficial (etapa 13).
    "android.permission.CAMERA",
    "com.journeyapps",
]


def contains(data: bytes, text: str) -> bool:
    """O manifesto do APK usa UTF-16 ou UTF-8; o do AAB, UTF-8; o Dart, Latin-1."""
    return any(text.encode(e) in data for e in ("utf-8", "utf-16-le", "latin-1"))


def load_alignment(elf: bytes) -> int:
    """Menor alinhamento dos segmentos carregáveis de um ELF de 64 bits."""
    if elf[:5] != b"\x7fELF\x02":
        raise ValueError("não é um ELF de 64 bits")
    (table,) = struct.unpack_from("<Q", elf, 32)
    size, count = struct.unpack_from("<HH", elf, 54)
    aligns = [
        struct.unpack_from("<Q", elf, table + i * size + 48)[0]
        for i in range(count)
        if struct.unpack_from("<I", elf, table + i * size)[0] == 1  # PT_LOAD
    ]
    return min(aligns)


def data_offset(package: zipfile.ZipFile, info: zipfile.ZipInfo) -> int:
    """Onde começam os bytes de um arquivo dentro do zip."""
    package.fp.seek(info.header_offset)
    name, extra = struct.unpack_from("<HH", package.fp.read(30), 26)
    return info.header_offset + 30 + name + extra


def problems(path: str) -> list[str]:
    found = []
    is_bundle = path.endswith(".aab")
    with zipfile.ZipFile(path) as package:
        manifest = package.read(
            "base/manifest/AndroidManifest.xml" if is_bundle else "AndroidManifest.xml"
        )
        if not contains(manifest, ID):
            found.append(f"o manifesto não traz o ID {ID}")
        if contains(manifest, "android.permission.INTERNET"):
            found.append("declara a permissão INTERNET")
        found += [f"manifesto com '{t}'" for t in FORBIDDEN if contains(manifest, t)]

        # As licenças das bibliotecas, mostradas em Configurações > Sobre.
        if not any(n.endswith("flutter_assets/NOTICES.Z") for n in package.namelist()):
            found.append("sem as licenças das bibliotecas (NOTICES.Z)")

        libs = [i for i in package.infolist() if i.filename.endswith(".so")]
        apps = [i for i in libs if i.filename.endswith("/libapp.so")]
        if not apps:
            found.append("não achei o código do app (libapp.so)")
        for info in apps:
            code = package.read(info)
            found += [
                f"{info.filename} com '{t}'" for t in FORBIDDEN if contains(code, t)
            ]
        for info in libs:
            if not any(a in info.filename for a in ("/arm64-v8a/", "/x86_64/")):
                continue
            align = load_alignment(package.read(info))
            if align < PAGE:
                found.append(f"{info.filename} alinhado a {align}, não a 16 KB")
            # No AAB quem alinha é a loja, ao gerar os APKs.
            stored = info.compress_type == zipfile.ZIP_STORED
            if not is_bundle and stored and data_offset(package, info) % PAGE:
                found.append(f"{info.filename} fora do limite de 16 KB no APK")
    return found


def main() -> int:
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    failed = False
    for path in sys.argv[1:]:
        found = problems(path)
        failed |= bool(found)
        print(f"{path}: {'RECUSADO' if found else 'ok, é o oficial'}")
        for problem in found:
            print(f"  - {problem}")
    return int(failed)


if __name__ == "__main__":
    sys.exit(main())
