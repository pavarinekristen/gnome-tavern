"""Builds the demo video out of the rendered slides and the narration script.

    python video/montar.py            # build with whatever slides are ready
    python video/montar.py --listar   # just show the running order and timing

Each slide is held for the time its narration line needs, crossfaded into the
next one. The narration comes from video/voz.py, one file per scene, placed at
the moment its scene starts and normalised as one track. The same script also
writes the subtitles, so the words on screen and the words spoken cannot drift
apart.

A slide whose text still contains PLACEHOLDER is skipped and reported. That is
how the settlement scene waits for the rebuttal window to actually close
instead of being faked.
"""
import argparse
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from narracao import ROTEIRO  # noqa: E402

AQUI = Path(__file__).parent
SLIDES = AQUI / "slides"
AUDIO = AQUI / "audio"
SAIDA = AQUI / "saida"
TRANSICAO = 0.6  # seconds of crossfade between slides
FPS = 30

# The running order: one entry per narration key, matched to its rendered slide.
ORDEM = [
    ("problema", "quadro-01.png"),
    ("ideia", "quadro-02.png"),
    ("decisao", "quadro-03.png"),
    ("selo-proprio", "quadro-04.png"),
    ("contestado", "quadro-05.png"),
    ("ataques", "quadro-06.png"),
    ("relogio", "quadro-07.png"),
    ("quebrado", "quadro-08.png"),
    ("porteiro", "quadro-09.png"),
    ("prova", "quadro-10.png"),
    ("honesto", "quadro-11.png"),
    ("fecho", "quadro-12.png"),
]

# Chapters, for the video description. Key -> chapter title.
CAPITULOS = {
    "problema": "The question",
    "selo-proprio": "The registry seals itself",
    "ataques": "Five attacks refused by the chain",
    "relogio": "A false declaration, and a clock",
    "porteiro": "The directory delists it on its own",
    "prova": "Check it in three minutes",
}


def pendente(caminho: Path) -> bool:
    """True when the slide is still a placeholder waiting on real output."""
    marcador = caminho.with_suffix(".pendente")
    return marcador.exists()


def cenas():
    faltando, prontas = [], []
    for chave, arquivo in ORDEM:
        caminho = SLIDES / arquivo
        if not caminho.exists():
            faltando.append((chave, arquivo, "not rendered"))
            continue
        if pendente(caminho):
            faltando.append((chave, arquivo, "placeholder"))
            continue
        prontas.append((chave, caminho, ROTEIRO[chave][1]))
    return prontas, faltando


def hhmmss(seg: float) -> str:
    h, resto = divmod(seg, 3600)
    m, s = divmod(resto, 60)
    return f"{int(h):02d}:{int(m):02d}:{s:06.3f}".replace(".", ",")


def escrever_srt(prontas, destino: Path):
    """One cue per scene, or two when the line is too long to read at once.

    A cue ends before the crossfade into the next scene starts, so no two cues
    are ever on screen together.
    """
    blocos, t, n = [], 0.0, 0
    for chave, _, dur in prontas:
        disponivel = dur - TRANSICAO
        partes = dividir(ROTEIRO[chave][0])
        fatia = disponivel / len(partes)
        for k, parte in enumerate(partes):
            n += 1
            inicio = t + k * fatia
            fim = inicio + fatia - 0.1
            blocos.append(f"{n}\n{hhmmss(inicio)} --> {hhmmss(fim)}\n{quebrar(parte)}\n")
        t += disponivel
    destino.write_text("\n".join(blocos), encoding="utf-8")


def dividir(texto: str, limite: int = 84):
    """Split a spoken line into cues of at most two readable lines each."""
    if len(texto) <= limite:
        return [texto]
    palavras = texto.split()
    meio = len(palavras) // 2
    # Prefer breaking on a sentence end near the middle.
    for passo in range(0, meio):
        for i in (meio - passo, meio + passo):
            if 0 < i < len(palavras) and palavras[i - 1].endswith((".", "?", "!")):
                return [" ".join(palavras[:i]), " ".join(palavras[i:])]
    return [" ".join(palavras[:meio]), " ".join(palavras[meio:])]


def quebrar(texto: str, largura: int = 42) -> str:
    """Wrap into short lines; two is the readable maximum on screen."""
    palavras, linhas, atual = texto.split(), [], ""
    for p in palavras:
        if len(atual) + len(p) + 1 > largura and atual:
            linhas.append(atual)
            atual = p
        else:
            atual = f"{atual} {p}".strip()
    if atual:
        linhas.append(atual)
    return "\n".join(linhas)


def escrever_capitulos(prontas, destino: Path):
    linhas, t = [], 0.0
    for chave, _, dur in prontas:
        if chave in CAPITULOS:
            m, s = divmod(int(t), 60)
            linhas.append(f"{m}:{s:02d} {CAPITULOS[chave]}")
        t += dur - TRANSICAO
    destino.write_text("\n".join(linhas) + "\n", encoding="utf-8")


def montar(prontas, destino: Path):
    entradas, filtros = [], []
    for _, caminho, dur in prontas:
        entradas += ["-loop", "1", "-t", f"{dur:.2f}", "-i", str(caminho)]

    # Narration, one file per scene, placed at the moment its scene starts.
    # A scene with no audio file simply contributes nothing to the mix.
    vozes, t = [], 0.0
    for chave, _, dur in prontas:
        caminho = AUDIO / f"{chave}.mp3"
        if caminho.exists() and caminho.stat().st_size > 0:
            vozes.append((len(prontas) + len(vozes), caminho, t))
        t += dur - TRANSICAO
    for _, caminho, _ in vozes:
        entradas += ["-i", str(caminho)]

    for i, (_, _, dur) in enumerate(prontas):
        filtros.append(
            f"[{i}:v]scale=1920:1080,format=yuv420p,fps={FPS},"
            f"setsar=1[v{i}]"
        )
    # Chain the crossfades: v0 x v1 -> x1, x1 x v2 -> x2, and so on.
    atual, offset = "v0", prontas[0][2] - TRANSICAO
    for i in range(1, len(prontas)):
        saida = f"x{i}"
        filtros.append(
            f"[{atual}][v{i}]xfade=transition=fade:duration={TRANSICAO}:"
            f"offset={offset:.2f}[{saida}]"
        )
        atual = saida
        offset += prontas[i][2] - TRANSICAO
    total = sum(d for _, _, d in prontas) - TRANSICAO * (len(prontas) - 1)
    filtros.append(f"[{atual}]fade=t=in:st=0:d=0.5,fade=t=out:st={total - 0.8:.2f}:d=0.8[vout]")

    mapa = ["-map", "[vout]"]
    if vozes:
        # Each line is delayed to its own scene, then they are summed. The
        # delay is in milliseconds and has to be given once per channel.
        for n, (idx, _, inicio) in enumerate(vozes):
            ms = int(inicio * 1000)
            filtros.append(
                f"[{idx}:a]aformat=sample_fmts=fltp:sample_rates=48000:channel_layouts=stereo,"
                f"adelay={ms}|{ms}[a{n}]")
        soma = "".join(f"[a{n}]" for n in range(len(vozes)))
        filtros.append(
            f"{soma}amix=inputs={len(vozes)}:normalize=0:dropout_transition=0,"
            f"loudnorm=I=-16:TP=-1.5:LRA=11,"
            f"apad,atrim=0:{total:.2f},afade=t=out:st={total - 0.6:.2f}:d=0.6[aout]")
        mapa += ["-map", "[aout]"]

    cmd = ["ffmpeg", "-y", *entradas,
           "-filter_complex", ";".join(filtros),
           *mapa,
           "-c:v", "libx264", "-preset", "medium", "-crf", "19",
           "-pix_fmt", "yuv420p", "-r", str(FPS),
           "-c:a", "aac", "-b:a", "192k", "-ar", "48000",
           "-shortest",
           str(destino)]
    print(f"montando {len(prontas)} cenas, {total:.1f} s, {len(vozes)} falas")
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)
    return total


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--listar", action="store_true", help="show the order and stop")
    args = ap.parse_args()

    prontas, faltando = cenas()
    print(f"{'scene':<16} {'slide':<16} {'seconds':>8}")
    print("-" * 44)
    for chave, caminho, dur in prontas:
        print(f"{chave:<16} {caminho.name:<16} {dur:>8}")
    for chave, arquivo, motivo in faltando:
        print(f"{chave:<16} {arquivo:<16} {'--':>8}  SKIPPED: {motivo}")
    print("-" * 44)

    if args.listar:
        return
    if not prontas:
        sys.exit("nothing to build")

    SAIDA.mkdir(exist_ok=True)
    destino = SAIDA / "selo-de-poderes.mp4"
    total = montar(prontas, destino)
    escrever_srt(prontas, SAIDA / "selo-de-poderes.en.srt")
    escrever_capitulos(prontas, SAIDA / "capitulos.txt")

    print(f"\nvideo:     {destino}  ({total:.1f} s)")
    print(f"subtitles: {SAIDA / 'selo-de-poderes.en.srt'}")
    print(f"chapters:  {SAIDA / 'capitulos.txt'}")
    if faltando:
        print("\nSTILL MISSING, and the video is not final until these land:")
        for chave, arquivo, motivo in faltando:
            print(f"  {chave} ({arquivo}): {motivo}")
    print("\nNo voice track yet. Record the lines in video/narracao.py, one file per"
          "\nscene, and listen to the whole thing before publishing.")


if __name__ == "__main__":
    main()
