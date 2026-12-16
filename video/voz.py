"""Generates one narration file per scene with a neural text to speech voice.

    python video/voz.py              # generate every scene that is missing
    python video/voz.py --refazer    # regenerate all of them
    python video/voz.py --vozes      # list a few candidate voices and stop

The narration is synthetic on purpose and the README says so. It uses Microsoft
Edge's neural voices through edge-tts, which needs no account and no key.

After generating, the script measures every file and compares it with the time
its scene is held, so a line that does not fit is reported instead of being
quietly cut off at the crossfade.

Nothing here can tell whether the result sounds right. A person has to listen
to the whole thing before it is published.
"""
import argparse
import asyncio
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from narracao import ROTEIRO  # noqa: E402

try:
    import edge_tts
except ImportError:
    sys.exit("edge-tts is not installed:  pip install edge-tts")

AQUI = Path(__file__).parent
AUDIO = AQUI / "audio"

# Rational and unhurried, which is the register the script is written in. The
# service refuses the Copilot category voices (Andrew, Emma) from here, so the
# choice is among the news and general ones, which all answer.
VOZ = "en-US-SteffanNeural"
RITMO = "-6%"    # a little slower than default: these are dense sentences
VOLUME = "+0%"

CANDIDATAS = [
    ("en-US-SteffanNeural", "rational, documentary"),
    ("en-US-GuyNeural", "male, news, more energy"),
    ("en-US-AriaNeural", "female, news, positive and confident"),
    ("en-GB-RyanNeural", "british, measured"),
    ("en-US-BrianNeural", "approachable, casual"),
]


TENTATIVAS = 5
MINIMO_BYTES = 2000  # anything smaller than this is not a spoken sentence


async def gerar(texto: str, destino: Path):
    """Save one line, retrying until the file is real audio.

    The service answers intermittently: it sometimes closes the connection
    before sending anything, and sometimes writes a zero byte file without
    raising. Both cases are caught here, because a silent gap in a narration is
    worse than a slow build.
    """
    ultimo = None
    for tentativa in range(1, TENTATIVAS + 1):
        try:
            fala = edge_tts.Communicate(texto, VOZ, rate=RITMO, volume=VOLUME)
            await fala.save(str(destino))
            if destino.exists() and destino.stat().st_size >= MINIMO_BYTES:
                return
            ultimo = f"file came back with {destino.stat().st_size} bytes"
        except Exception as erro:  # noqa: BLE001  the library raises several types
            ultimo = f"{type(erro).__name__}"
        destino.unlink(missing_ok=True)
        await asyncio.sleep(1.5 * tentativa)
        print(f"    retry {tentativa}/{TENTATIVAS} ({ultimo})")
    raise RuntimeError(f"could not generate {destino.name}: {ultimo}")


def duracao(caminho: Path) -> float:
    saida = subprocess.run(
        ["ffprobe", "-v", "error", "-show_entries", "format=duration",
         "-of", "default=noprint_wrappers=1:nokey=1", str(caminho)],
        capture_output=True, text=True, check=True)
    return float(saida.stdout.strip())


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--refazer", action="store_true", help="regenerate files that already exist")
    ap.add_argument("--vozes", action="store_true", help="list candidate voices and stop")
    args = ap.parse_args()

    if args.vozes:
        for nome, nota in CANDIDATAS:
            print(f"{nome:<28} {nota}")
        print(f"\nin use: {VOZ}")
        return

    AUDIO.mkdir(exist_ok=True)
    print(f"voice: {VOZ}   rate: {RITMO}\n")
    print(f"{'scene':<16} {'audio (s)':>10} {'scene (s)':>10} {'slack':>7}")
    print("-" * 48)

    apertadas = []
    for chave, (fala, tela) in ROTEIRO.items():
        destino = AUDIO / f"{chave}.mp3"
        if args.refazer or not destino.exists():
            asyncio.run(gerar(fala, destino))
        d = duracao(destino)
        folga = tela - d
        aviso = ""
        if folga < 0.6:
            aviso = "  TIGHT"
            apertadas.append((chave, d, tela))
        print(f"{chave:<16} {d:>10.2f} {tela:>10} {folga:>7.2f}{aviso}")

    print("-" * 48)
    print(f"spoken total: {sum(duracao(AUDIO / f'{k}.mp3') for k in ROTEIRO):.1f} s")

    if apertadas:
        print("\nThese lines do not comfortably fit their scene. Either hold the slide")
        print("longer in narracao.py, or shorten the line:")
        for chave, d, tela in apertadas:
            print(f"  {chave}: needs about {d + 0.8:.0f} s, scene is {tela} s")
    else:
        print("\nEvery line fits its scene with room to breathe.")

    print("\nClaude cannot hear audio. Listen to every file before publishing.")


if __name__ == "__main__":
    main()
