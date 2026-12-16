# Seal of Powers

**Who can drain this realm? The seal answers, and records forever who answered wrong.**

A registry where any realm on Gno.land declares, on chain, who controls it — who holds admin powers,
who can move funds out, whether the code can still change. Anyone can contest a declaration by
pointing at the published source that contradicts it. The declarer has 24 hours to rebut. Silence
settles the contest against them, and the seal is marked broken, permanently.

There is no judge and no admin key in this registry. A contest is decided by the clock the chain
keeps, and nothing can undo it.

---

## Three links

| What | Where |
|---|---|
| **Mainnet** | `TODO: replace before submitting — see "Mainnet status" below` |
| **A transaction that worked** — the registry sealing itself | <https://gnoscan.io/transactions/details?txhash=mdtxvBF30j1srUvttxgBbnyVs19t+dO/Vtaek26lV5Q=&chainId=onyx-1> |
| **A transaction that failed on purpose** — contesting a realm that has no seal | <https://gnoscan.io/transactions/details?txhash=kAAWZ95GlXw14vHRgPP4xuMdRPRfRfzo1xaqIKvQ9Wo=&chainId=onyx-1> |

Testnet (Onyx, `onyx-1`), live now:
<https://onyx.testnets.gno.land/r/g17lysumny3gdslrsvf6zznuf5ez2w2t7kes9qe0/selo>

The failed transaction is the point, not an accident. The whole value of this registry is that a
wrong move is refused in public and the refusal is permanent. A chain that only shows you the
happy path is not showing you the product.

---

## Start here

```sh
git clone <REPO URL> && cd gnome-tavern

# one-time: build the Gno toolchain in a container, 145 s measured from scratch
# (see "Why a container" below)
docker build -f Dockerfile.gno -t gno-dev:local .

# 18 tests, with gas per test and a snapshot of the rendered page
docker run --rm -v "$PWD:/work" -v "$PWD/realm/selo:/gno/examples/gno.land/r/selo" \
  gno-dev:local sh /work/scripts/testes.sh

# the source running on chain, compared byte for byte with this repository
docker run --rm -v "$PWD:/work" -e CHAVE=selo-dev2 \
  gno-dev:local sh /work/scripts/diff-fonte.sh
```

No key, no account and no funds are needed for either command. `diff-fonte.sh` only reads.

---

## What the registry does

Four public functions, and none of them has an owner check that a human could abuse.

| Function | Who may call it | The rule |
|---|---|---|
| `Register(cur, target, admin, canWithdraw, upgradable)` | anyone | never overwrites an existing seal |
| `OpenContest(cur, target, evidence)` | anyone, including the declarer | evidence required; one open contest at a time |
| `Rebut(cur, target, answer)` | only the declarer, only before the deadline | the answer is recorded next to the accusation |
| `Settle(cur, target)` | anyone, only after the deadline | breaks the seal; nothing undoes it |
| `Get`, `Count`, `Render` | read only | `Render` draws the registry's own page in gnoweb |

The lifecycle:

```
declared ──OpenContest──► contested ──Rebut (declarer, before deadline)──► declared
                                     ──Settle (anyone, after deadline)───► broken (forever)
```

Nobody can delete a seal, clear a broken one, or decide a contest by hand. A rebutted accusation
stays on the page next to the rebuttal, because hiding a withdrawn accusation would let a declarer
launder a record.

### The design decision this project is built on

**A registry that asks other people who can rug them has no business holding that power itself.**

So there is no admin address in the code, no pause switch, no upgrade hook, and no privileged
caller anywhere. The only thing that resolves a dispute is time passing. You do not have to trust
the author of this registry, which is the only honest position for a registry about trust.

### Why the rebuttal window is 24 hours of block time, not a block count

It started as `43200` blocks, with a comment claiming "roughly a day". Then the block time on Onyx
was measured: **3.36 seconds**, which makes 43200 blocks **40 hours**, not a day. A block count
means a different amount of time on every chain, so that comment was a lie waiting to be found.

The window is now `24 * time.Hour`, read from block time. Block time comes from the same consensus
the rest of the state does, it is just as hard to forge as the height, and it means the same thing
on every chain.

---

## Verify in three minutes

Every number below was copied from a log in `docs/evidencias/`, produced by the command next to it.
Nothing here is a description of output; it is the output.

Measured on a laptop, wall clock, nothing cached:

| Step | Time |
|---|---|
| `docker build` of the toolchain, from scratch, one time only | 145 s |
| tests | 3 s |
| sabotage proof | 13 s |
| on-chain source diff | 3 s |
| public state audit | 4 s |
| **total** | **168 s** |

Run it again later and the first row drops to zero, leaving 23 seconds.

### 1. The tests pass, and they have teeth — 3 s + 13 s

```sh
docker run --rm -v "$PWD:/work" -v "$PWD/realm/selo:/gno/examples/gno.land/r/selo" \
  gno-dev:local sh /work/scripts/testes.sh
docker run --rm -v "$PWD:/work" -v "$PWD/realm/selo:/gno/examples/gno.land/r/selo" \
  gno-dev:local sh /work/scripts/sabotagem.sh
```

18 tests pass, consuming 65,634,134 gas in total (`docs/evidencias/testes.log`).

Tests that pass against broken code are not evidence, so `sabotagem.sh` breaks one rule at a time
and checks that the *right* test fails (`docs/evidencias/sabotagem.log`):

| Rule removed | Test that caught it |
|---|---|
| a duplicate seal stops being refused | `TestRegisterRejectsDuplicate` |
| the rebuttal window stops being enforced | `TestSettleRejectedBeforeDeadline` |
| anyone may rebut on the declarer's behalf | `TestRebutRejectsStranger` |

The script restores the file itself, and fails if a sabotage slips through or trips the wrong test.

### 2. The code on chain is this code — 3 s

```sh
docker run --rm -v "$PWD:/work" -e CHAVE=selo-dev2 gno-dev:local sh /work/scripts/diff-fonte.sh
```

```
gnomod.toml: identical (80 bytes, sha256 65f16892ef8e925c...)
gnomod.toml: node stamp, added by the chain and not by us:
    [addpkg]
      creator = "g17lysumny3gdslrsvf6zznuf5ez2w2t7kes9qe0"
      height = 1900719
      max_deposit = "20000000ugnot"
selo.gno: identical (10623 bytes, sha256 6dbec18f61257c84...)

VERIFIED: the code the network runs is exactly this repository.
```

On Gno.land the source itself lives on chain, so this is not a hash compared against a build
artifact: it downloads the code the node executes and compares it with the repository. The only
difference the script accepts is the `[addpkg]` stamp the chain adds, which it prints instead of
hiding, because that stamp is the proof of who published.

Exit code is 0 only on `VERIFIED`, so it works as a CI step unchanged.

### 3. The public state matches the public page — 4 s

```sh
docker run --rm -v "$PWD:/work" \
  -e PKGPATH=gno.land/r/g17lysumny3gdslrsvf6zznuf5ez2w2t7kes9qe0/selo \
  gno-dev:local sh /work/scripts/auditoria.sh
```

```
ok    total seals: 2 on both sides
ok    contested: 1 on both sides
ok    broken: 0 on both sides
ok    gno.land/r/demo/exemplo-didatico-selo: contested, with an open contest and deadline 2026-12-17 12:20 UTC
ok    gno.land/r/g17lysumny3gdslrsvf6zznuf5ez2w2t7kes9qe0/selo: declared, no open contest

VERIFIED: 2 seal(s), 1 contested, 0 broken. State and page agree.
```

It asks `Count()` through `vm/qeval`, asks the page through `vm/qrender`, and checks one against
the other. No key, no signature, nothing trusted. If the page ever showed one number while the
state held another, this is where it would surface.

### 4. The rules are enforced by the chain, not by the tests — four failed transactions

Local tests convince someone who reads the code. A red transaction in the explorer convinces
someone who does not. Each attack below was signed and broadcast with `-simulate skip` on purpose,
so the chain — not the CLI — is what refused it. One log per attack, in `docs/evidencias/`.

| # | Attack | What the chain recorded | Where it stopped |
|---|---|---|---|
| 1 | contest a realm that has no seal | `selo: no seal for this realm: gno.land/r/demo/selo-nao-existe` | `mustGet at .../selo.gno:182` |
| 2 | pile a second contest on an open one | `selo: this seal already has an open contest: ...` | `OpenContest at .../selo.gno:124` |
| 3 | rebut on someone else's behalf | `selo: only the declarer can rebut` | `Rebut at .../selo.gno:147` |
| 4 | settle before the deadline | `selo: the rebuttal window is still open, wait for the deadline` | `Settle at .../selo.gno:173` |

Links: [1](<https://gnoscan.io/transactions/details?txhash=kAAWZ95GlXw14vHRgPP4xuMdRPRfRfzo1xaqIKvQ9Wo=&chainId=onyx-1>)
· [2](<https://gnoscan.io/transactions/details?txhash=VVnvltV3OeJZa2PG1ugRT9hCNnO+mAtDGf9oFnfZ1PA=&chainId=onyx-1>)
· [3](<https://gnoscan.io/transactions/details?txhash=uUnMkaE7WlIOh+TKQqkjRHU7pq7CMFlaMNE6bwxmdug=&chainId=onyx-1>)
· [4](<https://gnoscan.io/transactions/details?txhash=o2oTdbpUnX/fHnf5ywp19qtRydHlDMpgN75tK4ZgiIM=&chainId=onyx-1>)

The chain stores the failing source line, not only the message. That is stronger evidence than any
test log, and it is why the refusals are presented here as a feature.

### 5. The whole lifecycle happened on chain — five signed transactions

| # | Step | Signer | Cost | Transaction |
|---|---|---|---|---|
| 1 | the registry seals itself | `g17lysum…` | 280,100 ugnot | [tx](<https://gnoscan.io/transactions/details?txhash=mdtxvBF30j1srUvttxgBbnyVs19t+dO/Vtaek26lV5Q=&chainId=onyx-1>) |
| 2 | a second address contests that declaration | `g1vuzstq…` | 139,100 ugnot | [tx](<https://gnoscan.io/transactions/details?txhash=TQxs8mk1D0pLVNt0HNQ4vzCudZfndN724ziDgInLuN8=&chainId=onyx-1>) |
| 3 | the declarer rebuts, in time | `g17lysum…` | 38,800 ugnot | [tx](<https://gnoscan.io/transactions/details?txhash=Og2QUJGwXXLP0TdFwipRl8OFG74tR2yQi8qmr0USJPo=&chainId=onyx-1>) |
| 4 | a teaching target is sealed | `g1vuzstq…` | 356,500 ugnot | [tx](<https://gnoscan.io/transactions/details?txhash=DHgpb4gKmKRLBY1vAkwJ045I9Hs/yl2qWsvjXA56fFo=&chainId=onyx-1>) |
| 5 | it is contested, and left in silence | `g17lysum…` | 136,500 ugnot | [tx](<https://gnoscan.io/transactions/details?txhash=p5AxzLM8WD0EiglMSnuE10gomUBnBkKRQOFOpwoyUtE=&chainId=onyx-1>) |

Step 1 is worth reading on the page itself. The registry's own seal declares:

> Admin: `nobody: this realm has no admin key and no owner field`
> Can withdraw: `nobody: this realm holds no funds and has no function that moves any`

and the contest against it, in step 2, is a real objection — that `Register()` has no access
control, so anyone can seal a path they do not control. The rebuttal in step 3 does not deny it:

> True and deliberate. The seal does not claim the declarer owns the path, it records who declared
> and keeps the consequence of declaring wrong. The accusation stays on this page next to this
> answer.

Both the accusation and the answer are on the page, permanently. That is the product working.

---

## Deployment cost, measured

| Item | ugnot | GNOT |
|---|---|---|
| gas fee (the full `-gas-fee` value is charged, not the gas used) | 25,000 | 0.025 |
| storage deposit, 15,572 bytes at 100 ugnot/byte | 1,557,200 | 1.5572 |
| **total for one deploy** | **1,582,200** | **1.5822** |

The storage deposit is 98% of the cost and does not appear as a fee anywhere in the `addpkg`
output; only `vm/qstorage` shows it. A `call`, by contrast, prints `STORAGE FEE` and
`TOTAL TX COST` right there — the one place the number is hidden is the one place it is largest.

**Storage is charged for state too, not only for code.** The realm reported 15,572 bytes right
after the deploy and 24,332 bytes after the five lifecycle transactions. The difference is 8,760
bytes, which at 100 ugnot/byte is 876,000 ugnot — exactly the sum of the `STORAGE FEE` lines of
those five transactions. The five of them cost 951,000 ugnot in total, storage and gas together.

That also means `vm/qstorage` cannot be asked later what a deploy cost: it answers with the realm
as it is today. `scripts/deploy.sh` writes the deposit down at deploy time and reads it back from
`docs/evidencias/deploy-<network>.deposito`, and says so in the output when it has to fall back.

---

## Mainnet status

> **TODO before submitting.** The mainnet deployment is pending the purchase of GNOT. Mainnet has
> no faucet, and both organizer GNOT batches closed on 16 December at 01:00 UTC, before this build
> existed — which the rules explicitly cover: *"Builds that pass later need to get mainnet GNOT on
> their own."* The key is created, the scripts are the same ones proven on Onyx, and they take
> `REDE=main`. When the deploy lands, these go here: the gnoweb link, the realm path, and the
> transaction hash.

---

## What the seal guarantees, and what it does not

The obvious objection is that a self-declared seal proves nothing. That is correct, and it is worth
stating in the project's own README rather than waiting for someone to raise it.

**It is a food label.** The value is not in the declaration. It is in the recorded consequence of
declaring wrong.

It guarantees:

- a declaration exists on chain, with the address that made it and the block it was made in;
- any accusation against it is public, carries evidence, and is kept forever;
- the declarer either answers within 24 hours or loses the seal, and nobody can grant an extension;
- a broken seal cannot be cleared, re-registered, re-contested, or edited, by anyone, including us.

It does **not** guarantee:

- that a declaration is true. Nobody verifies the claim at write time, and no oracle could;
- that the declarer controls the realm they sealed. `Register()` has no access control on purpose,
  so a stranger can seal a path they do not own. What the seal records is *who declared*, not *who
  owns*;
- that evidence in a contest is honest. A false accusation can be rebutted, and the false
  accusation stays visible too;
- that a seal means anything if nobody is watching. This is a registry, not an auditor.

### The broken seal on the testnet is staged

The seal at `gno.land/r/demo/exemplo-didatico-selo` is a demonstration. Both the declaring address
and the challenging address belong to this project. The mechanism is real, the timer is real, and
the settlement is real; **the dispute is not.** The teaching target was used deliberately instead of
naming a real third-party realm, so that no false accusation is attached to anybody's project.

---

## Prior art and neighbours

No piece of this is unprecedented. The combination is what is new.

- **On-chain registries of contract metadata** exist on most chains, and so do verified-source
  registries. What they normally lack is a dispute path with a deadline and an irreversible
  outcome.
- **Challenge periods** are standard in optimistic rollups and in TCRs (token-curated registries).
  Those usually need a bond, a token, or a jury. This one needs none: there is no stake, no fee,
  no token, and no voter.
- Among the Gnome Tavern projects I was able to read — roughly 30 repositories out of 874 builds,
  so a small sample and not a claim of being unique — `ReActRailGun/tavernboard`, `Mofofk/keel` and
  `edycutjong/crowdpad` are the strongest neighbours, and none of them does this.

What is genuinely unusual here: **the registry refuses to hold the power it asks about.** Most
registries with a dispute mechanism keep an admin key for emergencies. This one does not have one
to keep.

---

## Friction log

Building this cost real time to things that were not the problem being solved. Written down because
it is more useful to the Gno.land team than to me.

| # | Friction | Time lost | Evidence |
|---|---|---|---|
| 1 | the Gno CLI builds package paths with backslashes on Windows, then rejects its own path with `bad pkg path` | ~25 min | why `Dockerfile.gno` exists |
| 2 | a `go install`-ed binary cannot see the GnoVM standard libraries or the example packages | ~20 min | first version of `Dockerfile.gno` |
| 3 | public docs still teach `std` and `p/demo/*`, which do not exist on mainnet | ~30 min | `docs/evidencias/mainnet-pacotes.txt` |
| 4 | `PanicsWithMessage` does not work for a panic crossing a realm boundary, and the failure does not suggest `AbortsWithMessage` | ~15 min | test failure log |
| 5 | `Render` cannot learn its own package path without importing `runtime/unsafe`, which that package's own documentation tells you to avoid | ~20 min | `selfPath` / `rememberSelf` in `selo.gno` |
| 6 | `vm/qfile` answers "package is not available" for a package published seconds earlier, pointing the reader at the wrong problem | ~15 min | `docs/evidencias/deploy-onyx-v1-janela-por-blocos.log` |
| 7 | `addpkg` never shows the storage deposit it charged, while `call` shows `STORAGE FEE` and `TOTAL TX COST` — the largest cost is the one that is not printed | ~20 min | `deploy-onyx.log` vs `provas-onyx.log` |
| 8 | the fee charged is the full `-gas-fee` value, not the gas consumed, and nothing in the output says so. 1 GNOT was paid where 0.015 would do | ~10 min | `deploy-onyx.taxa`, and the balance before and after |

Item 8 is the one worth reporting upstream: three commands reproduce it, it hits everybody who
deploys, and the loss is silent. **This is a friction log, not an accepted contribution** — no pull
request to `gnolang/gno` has been merged as part of this project, and none is claimed.

---

## Why a container

The Gno toolchain is not installed on the host on purpose. `Dockerfile.gno` clones `gnolang/gno`
and builds `gno` and `gnokey` from source with `GNOROOT` set, which is the only way the standard
libraries resolve — see friction items 1 and 2. Nothing to install, nothing to uninstall.

---

## Continuous integration

`.github/workflows/ci.yml` runs `gno test` and `scripts/diff-fonte.sh` on every push. Both are
read-only and need no key, so the workflow can verify against the live chain without a secret.

**It has not run yet**, because the repository is published as part of this submission. The test
and sabotage logs in `docs/evidencias/` were produced locally by the commands shown above and are
versioned with the code. No green badge is claimed for a run that did not happen.

---

## Use of AI

This project was built with Claude (Anthropic) doing most of the writing — the realm, the tests,
the scripts, and this README — directed, reviewed and corrected by a human throughout. The
hackathon rules do not prohibit it, and the organizers list `gnomcp` as an official resource, so it
is declared here rather than hidden.

What that meant in practice, honestly: the model wrote a rebuttal window of `43200` blocks with a
comment saying "roughly a day" and only caught the error when it measured the actual block time.
The verification scripts in this repository exist because the output of a language model is a
hypothesis, not a result.

---

## The next six months

The retention criteria for this hackathon are specific and public, so this section answers them
directly instead of promising to "keep building".

The criteria are: live on mainnet at each checkpoint; at least one release or mainnet deploy per
month; 50 unique addresses by month 3 and 100 by month 6; 500 direct transactions by month 3 and
1,500 by month 6; 20 monthly active addresses by month 3 and 50 by month 6; another project
importing or using this one; 200 community members by month 3 and 500 by month 6; two public
updates per month.

Being straight about it: **the code side is easy and the adoption side is hard.** A registry only
reaches 50 unique addresses if 50 projects decide to declare. That is outreach, not engineering,
and it is the part most likely to fall short.

What is actually planned, in order:

1. **A package, not just a realm.** Extract the seal lookup into `p/.../selo` so another realm can
   read a seal in its own code — for example, a launchpad refusing to list a project whose seal is
   broken. This is the only honest path to the "another project uses it" criterion, and it is also
   the most useful thing here.
2. **A CLI helper** that reads a realm's published source, lists every function that moves funds or
   checks an admin address, and drafts the declaration. Declaring should take a minute, not an
   afternoon.
3. **Seal the obvious realms first,** with their owners, by asking rather than by declaring on their
   behalf. Each one is a transaction and a conversation, which is the slow part.
4. **Monthly release cadence,** with the changes written up publicly, which covers both the release
   criterion and the two-updates-per-month criterion.

If the adoption numbers do not land, the realm still stays live and the releases still ship. The
retention prize is not the reason to keep it running.

---

## Repository layout

```
realm/selo/selo.gno        the realm, 314 lines
realm/selo/selo_test.gno   18 tests, 286 lines
scripts/lib-rede.sh        shared network helpers: keys, balances, queries, explorer links
scripts/testes.sh          runs the tests, writes the evidence log
scripts/sabotagem.sh       breaks three rules, proves the right test catches each
scripts/deploy.sh          publishes the realm and measures what it really cost
scripts/provas.sh          the full lifecycle as signed transactions
scripts/ataques.sh         four attacks, each one a public failed transaction
scripts/liquidar.sh        settles the contest once the window closes
scripts/diff-fonte.sh      downloads the on-chain source, compares byte for byte
scripts/auditoria.sh       cross-checks Count() against the rendered page, no key needed
docs/evidencias/           every log quoted in this README
Dockerfile.gno             the toolchain, with the reason written inside
```

A note on language. The realm, the tests, the scripts and this README are in English. Three logs in
`docs/evidencias/` are in Portuguese and carry an English note at the top saying why: they were
produced before the scripts were translated, and the main one — the five lifecycle transactions —
cannot be regenerated, because `Register` refuses a duplicate seal. That refusal is one of the
rules this project exists to enforce, so working around it to tidy up a log would have been the
wrong trade. Every transaction hash in those logs is live on the explorer.

Every script that talks to a network takes the same variables: `REDE` (`onyx` or `main`), `CHAVE`,
`CHAVE2`, `SENHA`, `PKGPATH`.

**Keys and secrets.** Each key has two files under `.secrets/`, which is in `.gitignore` and never
leaves the machine: `<name>.txt` holds the recovery phrase and `<name>.password` holds the password
that encrypts the key on disk. Neither is ever printed to the screen or written to a log — the
import helper selects the phrase line by shape and pipes it straight into `gnokey`'s stdin. There
is **no default password anywhere in this repository**: a script that cannot find the password
stops and says so, instead of guessing. That rule exists because the same helpers sign on mainnet,
where a password committed by accident would be a published password for a key holding real funds.

---

## Licence and ownership

The code in this repository is the authors' own work. Third-party packages used are the Gno
standard library and `gno.land/p/nt/{avl,ufmt,uassert,testutils}/v0`.

This project is not affiliated with, run by, or endorsed by Gno.land.

---

## Em português, em três parágrafos

**Selo de Poderes.** Um registro onde cada realm da Gno.land declara publicamente quem manda no
próprio contrato: quem é admin, quem pode sacar, se o código ainda pode mudar. Qualquer pessoa
contesta a declaração apontando a função no código publicado que a contradiz. O declarante tem 24
horas para refutar. Silêncio resolve contra ele, e o selo fica marcado como quebrado, para sempre.

**Não existe juiz nem chave de admin neste realm.** Quem decide a contestação é o relógio da cadeia.
Ninguém apaga selo, ninguém limpa selo quebrado, ninguém decide na mão — nem nós. O argumento é
simples: um registro que pergunta aos outros quem pode te passar a perna não tem moral para ele
mesmo guardar esse poder.

**A objeção óbvia é que selo autodeclarado não prova nada.** É verdade, e está respondida acima em
inglês: é como rótulo de alimento. O valor não está na declaração, está na consequência registrada
de declarar errado. A demonstração de selo quebrado na rede de teste é encenada entre dois endereços
nossos, e isso está dito com todas as letras, porque esconder seria exatamente o tipo de coisa que
este projeto existe para punir.
