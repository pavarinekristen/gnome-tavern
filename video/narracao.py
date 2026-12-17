"""Narration script for the Seal of Powers demo video.

One entry per scene: the slide it belongs to, the spoken line, and the time the
slide is held. Durations are measured against roughly 14 characters per second
of speech, plus a breath, so a recorded voice lands inside its own scene.

Run it to see the running time before anything is rendered:

    python video/narracao.py

The jury for this hackathon is the Gno.land team, so the video is in English.
No em dashes anywhere: they read as machine written and the subtitles have to
be plain.
"""

# scene key -> (spoken line, seconds on screen)
ROTEIRO = {
    "problema": (
        "Every contract you use has an answer to one question. Who can drain it? "
        "Usually that answer lives in somebody's head, or in a blog post.",
        12,
    ),
    "ideia": (
        "Seal of Powers puts the answer on chain. A realm declares who holds admin "
        "powers, who can move funds out, and whether the code can still change.",
        12,
    ),
    "decisao": (
        "Anyone can contest that declaration with evidence. The declarer has twenty "
        "four hours to answer. Silence breaks the seal, permanently. There is no "
        "judge and no admin key, not even ours.",
        16,
    ),
    "selo-proprio": (
        "Here is the registry sealing itself. It declares that it has no admin key "
        "and no function that moves funds.",
        10,
    ),
    "contestado": (
        "A second address contests that declaration, and the answer concedes the "
        "point instead of arguing. Both stay on the page forever.",
        11,
    ),
    "ataques": (
        "Five attacks, signed and broadcast on purpose. The chain refused every one, "
        "and recorded the line of source that stopped each one.",
        11,
    ),
    "relogio": (
        "This seal carries a declaration that is false on purpose. The accusation "
        "against it is true, and the clock is running.",
        10,
    ),
    "quebrado": (
        "Twenty four hours later, nobody answered. Anyone can settle, nobody can "
        "stop it, and nothing can undo it. The seal is broken forever.",
        13,
    ),
    "porteiro": (
        "A second realm reads that registry: a directory that will not list a broken "
        "seal. The settle broke the seal, over there, and watch the listing go dark "
        "here. No transaction was ever sent to this directory. It stores no status, "
        "it just asked.",
        19,
    ),
    "prova": (
        "You do not have to take any of this on faith. Three minutes, four commands, "
        "no key and no account needed.",
        10,
    ),
    "honesto": (
        "And the limits are written down too, including the one that hurts.",
        7,
    ),
    "fecho": (
        "Seal of Powers. Who can drain this realm? The seal answers, and records "
        "forever who answered wrong.",
        10,
    ),
}

CARACTERES_POR_SEGUNDO = 14

if __name__ == "__main__":
    total = 0
    print(f"{'cena':<16} {'fala (s)':>9} {'tela (s)':>9}  sobra")
    print("-" * 52)
    for chave, (fala, tela) in ROTEIRO.items():
        fala_s = len(fala) / CARACTERES_POR_SEGUNDO
        sobra = tela - fala_s
        aviso = "  <-- fala nao cabe" if sobra < 0.5 else ""
        print(f"{chave:<16} {fala_s:>9.1f} {tela:>9} {sobra:>6.1f}{aviso}")
        total += tela
    print("-" * 52)
    print(f"total: {total} s = {total // 60}:{total % 60:02d}")
