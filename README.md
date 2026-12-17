# Seal of Powers

**Who can drain this realm? The seal answers, and records forever who answered wrong.**

A registry where any realm on Gno.land declares, on chain, who controls it: who holds admin powers,
who can move funds out, whether the code can still change. Anyone can contest a declaration by
pointing at the published source that contradicts it. The declarer has 24 hours to rebut. Silence
settles the contest against them, and the seal is marked broken, permanently.

There is no judge and no admin key in this registry. A contest is decided by the clock the chain
keeps, and nothing can undo it.

That is not a promise. It ran, live on Onyx, on 17 December: a deliberately false declaration was
contested, its owner stayed silent for twenty four hours, the seal broke, and a directory that
reads the registry delisted the project **with no transaction sent to it**:

![The directory delisting a broken seal on its own](docs/imagens/delistagem-automatica.png)

---

## Open these

| What | Where |
|---|---|
| **Demo video**, 2 minutes | <https://youtu.be/o21qftLZsho> |
| **Mainnet**, live, the registry sealed against itself | <https://gno.land/r/g1zgqgctqy4lpp0d4pzwe247d4fnr5eeff0hkjzw/selo/v3> |
| **Porteiro**, the directory, current code (the delisting it performed today is two rows down) | <https://onyx.testnets.gno.land/r/g14962eyugfnuq0sv0vvrvc0tvsl82k5d6xpj0z5/porteiro/v5> |
| **A transaction that failed on purpose**, contesting a realm that has no seal | <https://gnoscan.io/transactions/details?txhash=CpURqV+zGJFHAf6t3At/XFhHun7D147y3Pm8QNmZq1M=&chainId=onyx-1> |
| The same registry on Onyx, which the verification scripts check against | <https://onyx.testnets.gno.land/r/g1vc66p9ku036wj89lldh30khe8aas46rc5k95zv/selo/v5> |
| **A seal that broke today**, settled by the clock after 24 hours of silence | <https://onyx.testnets.gno.land/r/g1vc66p9ku036wj89lldh30khe8aas46rc5k95zv/selo:gno.land/r/g1kudmsg4muwtdnl4fssy23ptf3u8fscuykc3ckq/selo> |
| **The settle transaction**, and the two attempts to undo it, both refused | <https://gnoscan.io/transactions/details?txhash=N7CYuix4Lf3EDy/RH3jrROk0pqf+nlKNbfY0pSqLvdI=&chainId=onyx-1> |
| **The directory that delisted it on its own**, no transaction sent there | <https://onyx.testnets.gno.land/r/g14962eyugfnuq0sv0vvrvc0tvsl82k5d6xpj0z5/porteiro/v2> |

The failed transaction is the point, not an accident. The whole value of this registry is that a
wrong move is refused in public and the refusal is permanent. A chain that only shows you the
happy path is not showing you the product.

---

## Start here

```sh
git clone https://github.com/pavarinekristen/gnome-tavern && cd gnome-tavern

# one-time: build the Gno toolchain in a container (see "Why a container" below).
# CI does this from scratch on every run, which is most of the 130 s to 171 s
# the five most recent runs took (docs/evidencias/ci-tempos.log).
docker build -f Dockerfile.gno -t gno-dev:local .

# 42 tests, with gas per test and a snapshot of the rendered page
docker run --rm -v "$PWD:/work" -v "$PWD/realm/selo:/gno/examples/gno.land/r/selo" \
  gno-dev:local sh /work/scripts/testes.sh

# 21 more for the directory, with both realms staged at their deployed paths
docker run --rm -v "$PWD:/work" gno-dev:local sh /work/scripts/testes-porteiro.sh

# the source running on chain, compared byte for byte with this repository
docker run --rm -v "$PWD:/work" \
  -e PKGPATH=gno.land/r/g1vc66p9ku036wj89lldh30khe8aas46rc5k95zv/selo/v5 \
  gno-dev:local sh /work/scripts/diff-fonte.sh
```

No key, no account and no funds are needed for any of these. `diff-fonte.sh` only reads.

**On the age of that deployment.** It is hours old, and the reason is in the commit log rather than
in a marketing decision. A package path on Gno.land is immutable, so every security fix in the list
below forced a fresh path. The realm was republished each time a review found something worth
fixing, which is the opposite of the usual reason a demo is freshly deployed.

---

## The page is the product

A realm on Gno.land has no frontend of its own: `Render` returns markdown and
gnoweb draws it. That is usually where these projects stop, at a title and a
table, and it is the honest reason a judge clicking a link sees a text file.

gnoweb renders more than markdown, and the registry uses it. The page opens
with three cards in columns, counting what it can afford to count: the size of
the tree is one read, and nothing else is walked. Every row carries a status
icon rather than a word. The trust model is a coloured alert instead of a
paragraph nobody reaches.

And the page is a client. `<gno-form exec="Register">` renders a real form that
builds the transaction: a reader can seal a realm they control without leaving
the browser, without a CLI, and without this project hosting anything. The
directory carries the same form for `Apply`. These are platform extensions, not
HTML, which gnoweb strips: the tag list is fixed and the realm cannot inject
anything a page author did not already allow.

What that buys is the thing a registry most needs and is least likely to get,
which is a second user. Declaring took a terminal and a key file before; now it
takes a page and a wallet.

---

## What the registry does

Four public functions. Exactly one of them checks who is calling, and it checks the only thing a
chain can actually prove: that you control the namespace you are writing about. No function
anywhere grants a privilege to a particular person.

| Function | Who may call it | The rule |
|---|---|---|
| `Register(cur, target, admin, canWithdraw, upgradable)` | the address that owns the path | only inside your own namespace; never overwrites an existing seal |
| `OpenContest(cur, target, evidence)` | anyone, including the declarer | evidence required; one standing contest per challenger |
| `Rebut(cur, target, answer)` | only the declarer, only before the deadline | one answer covers every accusation standing at that moment |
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

### Two rules that exist because a review found the registry could be turned into a weapon

Both of these were added after the first working version, and both replaced a design that looked
reasonable until somebody priced the attack on it.

**You can only seal a path inside your own namespace.** The first version let anyone seal any path.
That reads as openness and is actually a loaded gun: seal `gno.land/r/someone-else/their-realm`
with a false declaration, open a contest against your own declaration, stay silent for a day, and
that project is marked **broken** in this registry forever, with its real owner unable to ever
declare anything, because a seal is never overwritten. The whole attack cost about thirty cents.
A registry built to punish false declarations must not be usable to publish a false declaration
about somebody else. The price is scope, stated plainly: realms under a named namespace cannot be
sealed here yet, because this realm cannot prove who controls one.

**Contests no longer exclude each other.** The first version allowed one open contest at a time,
meaning to stop a flood of accusations from burying an honest declaration. It did the opposite: the
declarer could contest their own seal with a worthless accusation, answer it a second before the
deadline, open another, and hold the only slot forever, so no real challenger could ever get in.
Exclusivity in a registry with no gatekeeper is a lock that whoever moves first gets to keep.

What stops a flood instead is arithmetic. Every contest costs its challenger a storage deposit, and
a single rebuttal answers every accusation standing when it is written, at a cost that does not
grow with how many there are. Ten challengers pay ten deposits; the declarer pays one transaction.
**The side acting in bad faith is the side that pays more**, which is the only durable way to price
abuse when nobody is allowed to be in charge. One standing contest per challenger address keeps a
single address from doing the flooding alone.

That sentence was false of the code until a review found `Rebut` copying its whole answer into
every standing accusation, which made the declarer's one transaction grow with the size of the
swarm. The fix, the measurements and the test that holds it are in **Seven more, found the same
way** below.

### Why the rebuttal window is 24 hours of block time, not a block count

It started as `43200` blocks, with a comment claiming "roughly a day". Then the block time on Onyx
was measured and the comment turned out to be wrong by most of a day. Measured again for this
README, over the 20,000 blocks ending at height 1926509
(`docs/evidencias/tempo-de-bloco-onyx.log`): **3.70 seconds** per block, which makes 43200 blocks
**44.4 hours**, not a day.

That number is also not stable. The earlier measurement on the same chain gave a shorter block
time, and the figure moves with validator conditions, which is the whole argument: a block count
means a different amount of time on every chain and a different amount of time on the same chain
next week. The comment was a lie waiting to be found.

The window is now `24 * time.Hour`, read from block time. Block time comes from the same consensus
the rest of the state does, it is just as hard to forge as the height, and it means the same thing
on every chain.

---

## Porteiro: something that actually reads the seal

The fair objection to any registry is that a record nobody reads changes
nothing. So the repository ships a second realm that reads it.

**Porteiro is a directory that will not list a project whose seal is broken, and
that stops listing one the moment its seal breaks.**

<https://onyx.testnets.gno.land/r/g14962eyugfnuq0sv0vvrvc0tvsl82k5d6xpj0z5/porteiro/v5>

The `v4` in that path is not decoration. The earlier deployments of this directory are still on
chain at `.../porteiro`, `.../porteiro/v2` and `.../porteiro/v3`, each running the code it was
published with, because
a published path on Gno.land cannot be patched. The fixes described below could not be applied to it; they could only be
published somewhere else. That is the same constraint this README describes for the registry, met
a second time, and the honest way to show it is to leave the older deployment where it is.

To apply, three things have to be true, and none of them is anyone's opinion:
you control the path, the path carries a seal, and that seal is not broken.

The part worth looking at is what the directory does **not** store. It keeps no
status of its own. Every time the page is rendered or an entry is checked, it
asks the registry what that seal looks like right now:

```go
func statusOf(e *Entry) string {
	s, ok := selo.Get(e.Target)   // the registry, live, every time
	if ok && s.Status == selo.StatusBroken {
		return StatusDelisted     // asked before anything else can relabel it
	}
	if e.Withdrawn {
		return StatusWithdrawn
	}
	if !ok {
		return StatusNoSeal
	}
	return StatusListed
}
```

The order of those questions is not cosmetic. It used to ask about the
withdrawal first, which let an owner whose seal had just collapsed send
`Withdraw` and turn a delisting into a tidy exit; that is one of the seven
defects described further down.

So nobody delists anything here. Nobody can: there is no moderator, no admin
key and no delisting button. A listing goes dark because a declaration
collapsed, with **no transaction sent to this realm at all**. The test
`TestListingGoesDarkOnItsOwn` is the whole project in one function: a listing
that is fine, a contest opened in the registry, silence, and then a listing
that is gone without anyone touching the directory.

That is a claim about this realm and not about the system around it, and the
difference matters. A seal becomes `broken` only when somebody pays for a
`Settle` in the registry, and nobody is paid to do it. Until that transaction
is signed, the accusation sits expired, the seal still reads `declared`, and
the listing stays lit. The directory needs no transaction. The collapse that
darkens it does.

### Three things the directory does that the registry does not yet

**It emits events.** `Applied` and `Withdrawn` carry the target, the owner and
the name, so an indexer can follow the directory without polling it. Delisting
emits nothing, and that is not an omission: nothing happens in this realm when
a seal breaks. The event worth watching is the one the registry would emit, and
a reader who wants to follow delistings has to watch the seals.

**Its page is paginated**, 25 entries at a time, with the pager the ecosystem
already publishes rather than a hand rolled one:
`gno.land/p/nt/avl/pager/v0`. Every row costs a call into the registry, and
anyone can add rows by paying for them, so an unpaginated directory would be a
page an attacker could take down by filling it. A query is capped at 3,000,000,000
gas, and a page that goes past that stops rendering for good.

Using the shared pager buys the convention along with the code: the page is
`?page=2`, the same query parameter every other paginated realm on the chain
uses, which is also what gnoweb hands `Render` after the path. Two details in
it are worth naming, because both are places where a page like this breaks:

```go
func pagerFixo() *pager.Pager {
	p := pager.NewPager(entries, PorPagina, false)
	p.SizeQueryParam = ""   // the reader does not get to choose the page size
	return p
}
```

Out of the box the pager also reads `?size=`. A reader who asks for a hundred
thousand rows has undone the page size, which was the entire defence, so that
parameter is switched off and the only thing a visitor chooses is which page.
The second is that `Render` calls `GetPageByPath` and not
`MustGetPageByPath`: the `Must` variant panics on a URL that will not parse,
and a public page should not be something a visitor can take down by typing.

The registry has the same shape of problem and does not have the fix, for a
reason worth stating plainly: its path is immutable too, fixing it there means a
new deployment, and a new deployment restarts the twenty four hour clock that
the live demonstration is counting down. It is in the six month plan, and this
is what choosing between two good things looks like when the chain does not let
you undo.

**Its getter hands back a copy.** `Get` returns an `Entry`, not an `*Entry`.
Handing a caller a pointer into a realm's own state is the anti pattern the Gno
security guide names, and the fact that the GnoVM would refuse the write anyway
is not a reason to offer the pointer. `TestGetReturnsACopy` writes to what `Get`
returned and then checks the directory did not change.

### Importing the registry does not give you power over it

`selo.Get` hands a foreign realm a pointer into the registry's own state. If a
realm could assign through that pointer, any realm on the chain could clear a
broken seal and the registry's one permanent guarantee would be worth nothing.

It cannot, and that is not a rule the registry wrote. The GnoVM refuses it:

```
panic: cannot directly modify readonly tainted object
       (use a method or crossing function): s.Status
```

`scripts/prova-readonly.sh` proves this the way the sabotage script works: it
writes code that should be refused and fails loudly if it is allowed. It is a
script rather than a test because the violation is a machine level fault that
takes the whole test run down, which no test can catch.

```sh
docker run --rm -v "$PWD:/work"   -e SELO_PATH=gno.land/r/g1vc66p9ku036wj89lldh30khe8aas46rc5k95zv/selo/v5   gno-dev:local sh /work/scripts/prova-readonly.sh
```

```
## 1. reading is allowed
--- PASS: TestReadingIsAllowed (0.00s)

## 2. writing is refused
panic: cannot directly modify readonly tainted object

## veredito
VERIFIED: the GnoVM refused the write.
A realm that imports the registry can read a seal and cannot change one.
That is enforced by the machine, not by a check the registry wrote.
```

---

## Verify in three minutes

Every number below was copied from a log in `docs/evidencias/`, produced by the command next to it.
Nothing here is a description of output; it is the output.

Wall clock on a laptop with the toolchain image already built, measured by
`docs/evidencias/tempos.log`:

| Step | Time |
|---|---|
| tests, the registry | 4 s |
| tests, the directory | 5 s |
| sabotage proof, the registry | 21 s |
| sabotage proof, the directory | 20 s |
| a foreign realm cannot write into the registry | 6 s |
| on-chain source diff | 4 s |
| public state audit | 3 s |
| **total** | **63 s** |

Building the toolchain image is a one-time cost on top of that, and it dominates: CI builds it from
scratch on every run, and a whole CI run including the build took between 130 s and 171 s across
the five most recent runs on this branch (`docs/evidencias/ci-tempos.log`).

### 1. The tests pass, and they have teeth, 4 s + 21 s

```sh
docker run --rm -v "$PWD:/work" -v "$PWD/realm/selo:/gno/examples/gno.land/r/selo" \
  gno-dev:local sh /work/scripts/testes.sh
docker run --rm -v "$PWD:/work" -v "$PWD/realm/selo:/gno/examples/gno.land/r/selo" \
  gno-dev:local sh /work/scripts/sabotagem.sh
```

42 tests pass, consuming 4,303,465,738 gas in total (`docs/evidencias/testes.log`).

Tests that pass against broken code are not evidence, so `sabotagem.sh` breaks one rule at a time
and checks that the *right* test fails (`docs/evidencias/sabotagem.log`):

| Rule removed | Test that caught it |
|---|---|
| a duplicate seal stops being refused | `TestRegisterRejectsDuplicate` |
| the rebuttal window stops being enforced | `TestSettleRejectedBeforeDeadline` |
| anyone may rebut on the declarer's behalf | `TestRebutRejectsStranger` |
| a stranger may seal a path they do not control | `TestRegisterRejectsForeignNamespace` |
| a rebuttal answers only the newest accusation | `TestOneRebuttalAnswersEveryStandingContest` |
| an accusation filed in the same block as a rebuttal gets stuck | `TestContestInSameBlock` |
| text a caller chose reaches the page unescaped | `TestRenderEscapesHostileFields` |

The directory gets the same treatment, in `scripts/sabotagem-porteiro.sh`:

| Rule removed from the directory | Test that caught it |
|---|---|
| a project with a broken seal can get itself listed | `TestApplyRejectsBrokenSeal` |
| a stranger can list a path they do not control | `TestApplyRejectsForeignNamespace` |
| anyone can withdraw somebody else's listing | `TestWithdrawOnlyByOwner` |
| the directory answers from memory instead of reading the registry | `TestListingGoesDarkOnItsOwn` |
| a withdrawal is allowed to relabel a collapse | `TestWithdrawCannotLaunderABrokenSeal` |
| a listing name reaches the page unescaped | `TestRenderEscapesHostileNames` |
| the visitor gets to choose how many rows to render | `TestRenderIsPaginated` |

The last one restores a single character: it puts the pager's `size` parameter
back by removing the line that clears it. Nothing looks broken afterwards, the
page still renders and still paginates, and a reader who asks for a hundred
thousand rows gets them. That is the shape of the bug this project is most
likely to ship, which is why it has a test.

The fourth is the one worth reading. The same line appears twice in the
source, and only the copy inside `statusOf` is broken, which is exactly the
mistake that would turn the whole realm into decoration: a directory that
remembers a status instead of asking for it would keep listing a project whose
seal had already collapsed.

The bottom three rows of the registry's table, and the two the directory gained above its pager
row, guard fixes that a review found rather than rules the first version shipped with. A fix
without a test that fails when the fix is removed is a comment, not a rule.

The script restores the file itself, and fails if a sabotage slips through or trips the wrong test.

### 2. The code on chain is this code, 4 s

```sh
docker run --rm -v "$PWD:/work" \
  -e PKGPATH=gno.land/r/g1vc66p9ku036wj89lldh30khe8aas46rc5k95zv/selo/v5 \
  gno-dev:local sh /work/scripts/diff-fonte.sh
```

```
gnomod.toml: identical (83 bytes, sha256 c31381d578799967...)
gnomod.toml: node stamp, added by the chain and not by us:
    [addpkg]
      creator = "g1vc66p9ku036wj89lldh30khe8aas46rc5k95zv"
      height = 1931848
      max_deposit = "20000000ugnot"
selo.gno: identical (19492 bytes, sha256 4aa19651f8949404...)

VERIFIED: the code the network runs is exactly this repository.
```

That is `docs/evidencias/diff-fonte-selo-onyx.log`. The mainnet deployment is not a separate
build, and `docs/evidencias/diff-fonte-selo-v2-main.log` is the check that says so: it downloads
the source from both nodes and compares them. That log covers the `/v2` pair, where both chains
served the same 16,088 bytes with the same `sha256 9f037863de97f94f...`. It has not been re-run for
the newer pairs, so the cross-network claim for the current path rests on the two deploys having
been made from the same file rather than on a log, and that is said here rather than implied. A
footnote inside that `/v2` log cites byte counts from an Onyx diff that has since been regenerated
against newer code; the numbers inside the log describe the `/v2` pair it measured, not today's
files.

On Gno.land the source itself lives on chain, so this is not a hash compared against a build
artifact: it downloads the code the node executes and compares it with the repository. The only
difference the script accepts is the `[addpkg]` stamp the chain adds, which it prints instead of
hiding, because that stamp is the proof of who published.

Exit code is 0 only on `VERIFIED`, so it works as a CI step unchanged.

### 3. The public state matches the public page, 3 s

```sh
docker run --rm -v "$PWD:/work" \
  -e PKGPATH=gno.land/r/g1vc66p9ku036wj89lldh30khe8aas46rc5k95zv/selo/v5 \
  gno-dev:local sh /work/scripts/auditoria.sh
```

```
ok    total seals: 1 on both sides
ok    contested: 0 on both sides
ok    broken: 0 on both sides
ok    gno.land/r/g1vc66p9ku036wj89lldh30khe8aas46rc5k95zv/selo/v5: declared, no open contest

VERIFIED: 1 seal(s), 0 contested, 0 broken. State and page agree.
```

That is `docs/evidencias/auditoria-onyx.log`, against the republished registry, which carries
only its own seal so far. The staged dispute described further down ran on the first
deployment, at `.../selo`, and is still on that realm's page.

It asks `Count()` through `vm/qeval`, asks the page through `vm/qrender`, and checks one against
the other. No key, no signature, nothing trusted. If the page ever showed one number while the
state held another, this is where it would surface.

### 4. The rules are enforced by the chain, not by the tests, five failed transactions

Local tests convince someone who reads the code. A red transaction in the explorer convinces
someone who does not. Each attack below was signed and broadcast with `-simulate skip` on purpose,
so the chain, not the CLI, is what refused it. One log per attack, in `docs/evidencias/`.

| # | Attack | What the chain recorded | Where it stopped |
|---|---|---|---|
| 1 | contest a realm that has no seal | `selo: no seal for this realm: gno.land/r/demo/selo-nao-existe` | `mustGet at .../selo.gno:288` |
| 2 | the same address stacking a second contest | `selo: you already have an open contest on this seal: ...` | `OpenContest at .../selo.gno:176` |
| 3 | rebut on someone else's behalf | `selo: only the declarer can rebut` | `Rebut at .../selo.gno:233` |
| 4 | settle before the deadline | `selo: the rebuttal window is still open, wait for the deadline` | `Settle at .../selo.gno:266` |
| 5 | **seal a path in somebody else's namespace** | `selo: you can only seal a path in your own namespace, ...` | `Register at .../selo.gno:129` |

A sixth rule has no attack transaction because it is not an attack, it is a bug the review found in
the fix itself: an accusation filed in the same block as a rebuttal used to end up neither
answerable nor settleable, with the seal stuck showing "contested" forever. Every transaction in a
block shares one block time, and the watermark comparison was strict. It is one character in the
source and a regression test; the story is in the friction log below.

Links: [1](<https://gnoscan.io/transactions/details?txhash=CpURqV+zGJFHAf6t3At/XFhHun7D147y3Pm8QNmZq1M=&chainId=onyx-1>)
· [2](<https://gnoscan.io/transactions/details?txhash=+aTPkCR8jCkovRwv9IcMCkdn2LDBHxPMx2EIpnDRf/U=&chainId=onyx-1>)
· [3](<https://gnoscan.io/transactions/details?txhash=+KmKiPA4ilzMlozDxx/mY4XNwpr14jJpfBRL6EJS8IU=&chainId=onyx-1>)
· [4](<https://gnoscan.io/transactions/details?txhash=cFS6TfPaLD/e0EYsi6e2Rqws74iEpDCCDV+B5guSP8s=&chainId=onyx-1>)
· [5](<https://gnoscan.io/transactions/details?txhash=8KVfdIRSYW+1E3/mG6D/0fK52SuCz3/fvobZsxT8RbY=&chainId=onyx-1>)

Attack 5 is the important one. It is the squatting attack described above, attempted for real
against an address we also control, and refused on chain. The chain stores the failing source line
as well as the message, which is stronger evidence than any test log, and is why the refusals are
presented here as a feature.

### 5. The whole lifecycle happened on chain, five signed transactions

| # | Step | Signer | Cost | Transaction |
|---|---|---|---|---|
| 1 | the registry seals itself | `g1vc66p9…` | 284,000 ugnot | [tx](<https://gnoscan.io/transactions/details?txhash=X1ZHcsljfRX3WNRHDIVLnn4XQNtgbYHQlVDNCk9Owk8=&chainId=onyx-1>) |
| 2 | a second address contests that declaration | `g1kudmsg…` | 156,100 ugnot | [tx](<https://gnoscan.io/transactions/details?txhash=6Bcic/zAbGGZgbR+QvM2ybvV1VYtHb3g59cEJ8XuTQY=&chainId=onyx-1>) |
| 3 | the declarer rebuts, in time | `g1vc66p9…` | 47,400 ugnot | [tx](<https://gnoscan.io/transactions/details?txhash=Kv9XybBdUZ5RfxXdsvekwnnxGYUThAweqMplIap2Jiw=&chainId=onyx-1>) |
| 4 | a declaration that is false on purpose | `g1kudmsg…` | 364,200 ugnot | [tx](<https://gnoscan.io/transactions/details?txhash=fZVfcCvWiVJMD/av9u95xYaz100PO76vKwIn1qT4zVc=&chainId=onyx-1>) |
| 5 | it is contested, and left in silence | `g1vc66p9…` | 150,400 ugnot | [tx](<https://gnoscan.io/transactions/details?txhash=Rvr4uHQ+ELp2hZcW1PrWgSNUMuoHJxR1fPNt99aJwVQ=&chainId=onyx-1>) |

The first four costs come from `docs/evidencias/provas-onyx.log`, which prints the `TOTAL TX COST`
each transaction reported. The fifth is not in that log: the broadcast timed out with
`RPC error -32603 ... request timeout` and the CLI printed the error instead of the receipt. The
transaction itself landed, so the receipt was never lost, only never shown, and
`docs/evidencias/contestacao-sem-recibo-onyx.log` reads it back off the chain: height 1907675,
4,589,717 gas used, a storage deposit of 135,400 ugnot and the same 15,000 ugnot gas fee every
other call in the run carried. Those two add to the 150,400 in the table, the way `TOTAL TX COST`
is built on the four rows above it. Nothing here is estimated.

Step 1 is worth reading on the page itself. The registry's own seal declares:

> Admin: `nobody: this realm has no admin key and no owner field`
> Can withdraw: `nobody: this realm holds no funds and has no function that moves any`

and the contest against it, in step 2, is a real objection, not a prop:

> The declaration says nobody can move funds out. There is no withdraw function, true, but there
> is also nothing refusing coins sent to this realm's address, and no banker anywhere in the
> source. Value can enter and can never leave. "Nobody can withdraw" is true in a way the
> declaration does not admit.

The rebuttal in step 3 concedes it rather than arguing:

> Correct, and the declaration stands as written: nobody can withdraw, this realm included. Coins
> sent here are stuck forever, so do not send any. The accusation is right that the wording
> undersells the consequence, and it stays on this page beside this answer for exactly that reason.

Both the accusation and the answer are on the page, permanently, and the warning in that answer is
a real warning: **do not send coins to this realm.** That is the product working on itself.

Steps 4 and 5 were the demonstration, and it has now run to its end. The declaration made there was
deliberately false in one field, `upgradable: true`, about a realm that address really does
control. A published Gno.land package path is immutable, so no version of that realm can ever
replace it and the claim cannot be true. The accusation against it said so, and the declarer said
nothing back, on purpose, for twenty four hours.

The window closed at 19:26 UTC on 17 December and anyone was then allowed to settle. From
`docs/evidencias/liquidacao-onyx.log`:

```
VERIFIED: the seal is broken, by the deadline passing, with nobody deciding.
### 1. sustained
- Rebuttal: none, the window closed in silence
```

The same log then tries to undo it, on chain, through both doors, and the chain refuses both, with
the refusing source line recorded in the block:

```
trying OpenContest: refused -> selo: this seal is already broken
trying Rebut:       refused -> selo: no open contest on this seal
```

And the part the second realm exists for: the directory that listed that project delisted it with
no transaction sent there at all, which `docs/evidencias/delistagem-automatica-onyx.log` records by
querying both realms directly. The registry answers `broken`; the directory, asked about the same
path, answers `delisted: the seal is broken`. The last transaction the directory ever received was
the application that listed the project, hours before its seal collapsed.

---

## Deployment cost, measured

This is the deploy of `.../selo/v2` on mainnet, the registry this README linked before the
escaping fix forced a third path. The figures were recovered for that deploy and have not been
recovered for `/v3`, so they are labelled as what they are rather than reused.

| Item | ugnot | GNOT |
|---|---|---|
| gas fee (the full `-gas-fee` value is charged, not the gas used) | 40,000 | 0.040 |
| storage deposit, 16,475 storage units at 100 ugnot each | 1,647,500 | 1.6475 |
| **total for one deploy** | **1,687,500** | **1.6875** |

The storage deposit is 98% of the cost and does not appear as a fee anywhere in the `addpkg`
output; only `vm/qstorage` shows it. A `call`, by contrast, prints `STORAGE FEE` and
`TOTAL TX COST` right there. The one place the number is hidden is the one place it is largest.

Both rows had to be recovered rather than read off a receipt, and
`docs/evidencias/taxa-cheia-main.log` is that work. The gas fee is a field on the signed
transaction, so the chain has it: 40,000 ugnot on the deploy, charged in full against 23,079,099
gas that was worth about 23,079 ugnot at the price the CLI itself prints. The deposit comes out of
the account: the balance just before the deploy, the two fees, the seal's storage event, and the
balance now leave 1,647,500 ugnot unaccounted for, and that is the deposit. The ledger closes to
the ugnot.

**Storage is charged for state too, not only for code.** `docs/evidencias/deposito-deploy.log`
asks `vm/qstorage` what each realm holds today and subtracts the storage events of every write
since. The first registry, `.../selo`, comes back at 16,352 units at deploy time on both chains,
from two different arithmetics: on mainnet one seal later it reports 19,042, and on Onyx five
lifecycle writes later it reports 25,623 with a deposit of 2,562,300 ugnot. The directory at
`.../porteiro/v2`, deployed later and holding two entries, reports 23,015.

**The unit `vm/qstorage` reports is not the size of the source.** The `selo.gno` published at
`.../selo/v2` is 16,088 bytes (`docs/evidencias/deposito-deploy.log`, section 4) and cost 16,475
units.
The earlier one was 15,482 bytes and cost 16,352: 606 more bytes of source bought 123 more units.
Whatever that number counts, it is not file bytes, and it is not documented. The figures here are
quoted as what the chain charged, which is the part that is verifiable, and no claim is made about
what the unit means.

That also means `vm/qstorage` cannot be asked later what a deploy cost: it answers with the realm
as it is today. `scripts/deploy.sh` tries to write the deposit down at deploy time into
`docs/evidencias/deploy-<network>.deposito` and read it back, and on both of these deploys that
file came back empty, because a package that is still parked has no storage to report yet. The
script says so in its output rather than inventing a number, and the log above is how the number
was recovered afterwards.

---

## Mainnet status

**Path:** `gno.land/r/g1zgqgctqy4lpp0d4pzwe247d4fnr5eeff0hkjzw/selo/v4`
**Page:** <https://gno.land/r/g1zgqgctqy4lpp0d4pzwe247d4fnr5eeff0hkjzw/selo/v3>, the newest one
live; `/v4` is queued and answers at the same shape of URL once the oracle clears it
**Deploy:** `XPt1LJ2RX2Fol2rndPXBIJP8x5rQws8HbOUwjdvDHJc=`, block 2354871, the `/v4` in the
approval queue; `/v3`, the newest one live, went up in `Est43dpDrZ2kEhoOGz6u483xB8Y53Krxag8lDbnhf8k=`
at block 2352345
**Source:** 32,378 bytes, `sha256 35c2f444edb1a665...`, checked byte for byte against this
repository in `docs/evidencias/diff-fonte-selo-onyx.log`

**Four mainnet registries exist, and only the newest one is the product.** A published path
cannot be patched, so each round of fixes went to a new path and the older deployments are still
on chain running the code they shipped with:

| Path | Block | Why it was replaced |
|---|---|---|
| `.../selo` | 2349147 | `Rebut` could undo a settled seal |
| `.../selo/v2` | 2350592 | text a caller chose reached the page unescaped |
| `.../selo/v3` | 2352345 | the identifier was input too: paths and URLs reached the page raw |
| `.../selo/v4` | 2354871 | current; submitted and in the approval queue at the time of writing |

The links at the top point at `/v3` for mainnet, because it is the newest one that is live and
callable right now, and at `/v4` on Onyx, where the queue is not in the way. When the mainnet
`/v4` clears the oracle, the same source answers at both.

That is not a tidy history and it is left visible on purpose. Each of those paths is a review that
found something the tests did not, and the chain keeps the receipts either way. The numbers are
easy to mix up, and an earlier version of this README did mix them up: it printed the `.../selo`
figures under a `.../selo/v2` heading.

The first deploy did not become callable immediately, and that wait is the part worth writing down.

Two submissions exist at `.../selo`, not one. The first,
`8oHB+WsG4NOWSN5TeoA9vG3J2X4qFcBwvSKBDNIOod4=` at block 2348851, looked like a failed deploy and
was retried with a toolchain built from the chain's own release tag before the real cause was
understood. Both are in blocks and both reported success; the second, at block 2349147, is the one
the approver enabled, and it is the height the live record carries. The retry was unnecessary and
cost 40,000 ugnot, 0.040 GNOT, in gas fee, which is the price of not knowing about the query in the
note at the end of this section. Both hashes, both heights and both fees are in
`docs/evidencias/mainnet-transacoes-main.log` and `docs/evidencias/taxa-cheia-main.log`.

Mainnet has no faucet, and both organizer GNOT batches closed before this build existed. The GNOT
was bought on an exchange and withdrawn to the key above, and the same scripts that were proven on
Onyx were run with `REDE=main`. Nothing in them is network specific.

What happened is worth writing down, because the transaction says one thing and the chain says
another. Every mainnet deploy here behaved the same way, and `docs/evidencias/deploy-main.log` is
the record of the most recent one, the `/v4` submission now in the approval queue:

```
OK!
GAS WANTED: 50000000
GAS USED:   39326444
HEIGHT:     2352345
TX HASH:    Est43dpDrZ2kEhoOGz6u483xB8Y53Krxag8lDbnhf8k=
```

The same log, a few lines later, asking the chain what it had just published:

```
published files:
Msg Traces:
    0  ... - package "gno.land/r/g1zgqgctqy4lpp0d4pzwe247d4fnr5eeff0hkjzw/selo/v4" is not available
```

Success, 39.3M gas burned, and nothing to query. The storage deposit, which is 98% of what a deploy
costs, had not been charged at that moment either. The chain explains itself when asked the right
question. From `docs/evidencias/mainnet-inert-main.log`, taken while the first deploy was still
waiting, which also queries a package known to be live as a control:

```
## vm/qpkgmeta_json: the query that tells the truth
data: {"path":"gno.land/r/g1zgqgctqy4lpp0d4pzwe247d4fnr5eeff0hkjzw/selo","status":"inert",
       "creator":"g1zgqgctqy4lpp0d4pzwe247d4fnr5eeff0hkjzw","height":2349147,
       "max_deposit":"20000000ugnot",
       "reason":"waiting for a package approver to enable it","pending":true}

## the same query against a package that is live, as a control
data: {"path":"gno.land/p/nt/avl/v0","status":"live",
       "creator":"g1edq4dugw0sgat4zxcw9xardvuydqf6cgleuc8p"}
```

Mainnet runs the `inert` code submission policy from block 1. `MsgAddPackage` from any address is
accepted and **parked**, without typechecking and without execution; the package becomes callable
only once an approver sends `MsgEnablePackage`. Publishing is two acts, not one: anyone may submit,
an approver activates. The approver is an oracle that watches blocks, typechecks each package in a
subprocess, and re-checks what it left pending.

The queue clears, and the same query answers differently afterwards. From
`docs/evidencias/mainnet-live.log`, taken when `/v2` was the path this README linked:

```
## vm/qpkgmeta_json
data: {"path":"gno.land/r/g1zgqgctqy4lpp0d4pzwe247d4fnr5eeff0hkjzw/selo/v2","status":"live",
       "creator":"g1zgqgctqy4lpp0d4pzwe247d4fnr5eeff0hkjzw","height":2350592,
       "max_deposit":"20000000ugnot"}
```

Note what the `live` record does not carry: no `pending`, and no `reason`. The realm answered
`vm/qrender` from that point on, and that registry was then sealed against itself on mainnet in
transaction `wJE51aAsy5BeiOJstMtlQQOekGXo3dEuoTq9f7wWXj0=`, which is why the mainnet page shows a
seal rather than an empty registry. `/v3` went through the same queue and is answering now; the log
above has not been re-taken against it, and saying so costs less than implying a query that was not
run.

How long the wait was is bounded rather than measured. The first deploy was still `inert` when the
log above was taken and was answering calls by block 2350114, so the approver enabled it somewhere
in those 967 blocks, a window of 63 minutes. The second waited 1001 blocks, 65 minutes, between
its submission and its seal. The block times behind both numbers are in
`docs/evidencias/mainnet-transacoes-main.log`, and neither is the time the approver took, only the
window it falls inside.

**A note for anyone who deploys next, because this cost an hour.** A parked package reports
`success:true` and charges gas, while `vm/qfile`, `vm/qrender` and gnoweb all answer "not found"
for it, which reads exactly like a failed deploy. It is not one, and retrying makes a second parked
copy rather than fixing anything. `vm/qpkgmeta_json` is the only query that distinguishes the two,
and `vm/qinertpaths` lists everything currently waiting. `docs/evidencias/fila-inerte-main.log`
asks it, then asks `vm/qpkgmeta_json` for the submission height of every path it returned: 112
packages were waiting at block 2351827, and the oldest had been there since block 50849, which is
2,300,978 blocks. Nine of them were submitted before block 1,000,000. Check the metadata query
before concluding anything about a deploy that looked fine, and before paying for a second one,
and do not read a place in that queue as a promise about when.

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
- that a declaration about a path says anything about the code at that path. `Register` proves
  only that the caller controls the namespace, never that what they wrote about it is true;
- that evidence in a contest is honest. A false accusation can be rebutted, and the false
  accusation stays visible too;
- that a seal means anything if nobody is watching. This is a registry, not an auditor.

### The bug that made this guarantee false, found by a review

The sentence above, that a broken seal cannot be cleared by anyone, was false in the first
deployment of this registry. A review pass found it, reproduced it, and it is worth reading because
nothing in the 27 tests before it came close.

Accusations do not share a deadline. One opened twelve hours after another still has twelve hours
left at the moment the first one expires. `Settle` breaks the seal on the expired accusation.
`Rebut` then looked only for an open contest, found the younger one, and set the status back to
`declared`:

```
status after Settle: broken
status after Rebut:  declared
```

The seal this realm exists to make permanent was undone by its own API, and the page afterwards
showed `declared` with an accusation marked "Rebuttal: none, the window closed in silence" directly
underneath it. Every existing test opened its contests in the same block, so they always expired
together and the path was never reached.

The fix is one check at the top of `Rebut`, and `TestRebutCannotUndoASettledSeal` staggers the
deadlines on purpose so the regression cannot come back. Because a published path is immutable, the
fix could not be applied to the realms that carried the bug: it went to new paths, `/v2` on both
networks, and the old deployments are still on chain running the code they were published with.
A later review then forced a third path, so the realms linked at the top are `/v3` and carry this
fix and the seven below it.

This is also the honest answer to what the sabotage proof is worth. It showed that six rules were
enforced; it could not show that a seventh rule was missing. Mutation testing checks the tests
against the code, and this was a case the code never handled and the tests never imagined.

### Seven more, found the same way

That bug was the first of eight. A second adversarial pass went through both realms looking for the
same shape of mistake and found seven more, every one of them reproduced with a test that failed
before the fix existed. Three of them made sentences in this README false, and those sentences have
been rewritten where they appear rather than quietly dropped. They are written out here instead of
compressed into a changelog because a project whose whole claim is that declaring wrong has a
permanent consequence owes the reader an account of its own wrong declarations.

**A stranger could print `broken` next to somebody else's realm without touching a single byte of
state.** Nothing escaped the text a caller chooses. Every field went into the markdown raw, and the
index table is shared by every seal, so a field could close its own cell and open a row of its own.
The attack stays inside the rules the registry enforces: seal a path in your own namespace, which
is allowed and costs about thirty cents, and put a whole table row in the `Admin` field, pipes and
a newline included. The front page then prints the victim's real path marked **broken**, directly
above the victim's true line:

```
| gno.land/r/g1attacker/anything | g1admin | nobody | false | declared |
| gno.land/r/g1victim/their-realm | ? | ? | ? | **broken** |
| gno.land/r/g1victim/their-realm | nobody | nobody | false | declared |
```

No seal was altered. `Count()` kept answering the truth, and that is what made it convincing: a
reader who checks the page sees a verdict the state never recorded. The footer of that same page
read, and still reads:

> A seal can only be registered by the address that owns the path, so nobody can be marked broken
> here by a stranger.

The same trick worked through `Evidence` on a single seal's page, and through `Name` in the
directory, where the footer counted "0 delisted" on the same page a forged row said otherwise. The
fix escapes at the rendering edge and not at the write, because the seals already published cannot
be rewritten and have to render safely too. `TestRenderEscapesHostileFields` and
`TestRenderEscapesHostileNames` are the regression, and both sabotage scripts put the raw render
back to prove those two tests are the ones that catch it.

**`Settle` broke the seal and left an accusation open on it.** It sustained only the accusations
whose window had closed, which is right, and then marked the seal broken regardless, which left any
younger accusation sitting `open` on a seal that was already broken. The page went on offering the
declarer a deadline to answer it. That deadline was never real: `Rebut` refuses a broken seal,
permanently, so the page advertised a door the code had already welded shut. It also held the
challenger's storage deposit until somebody paid for a second `Settle`, and nobody has a reason to
pay for that. `Settle` now closes every accusation on a seal it breaks, which is
`TestSettleClosesEveryAccusation`.

**No field had a length limit.** During the review that found it, a single `Register` with a
200,000 byte `Admin` took the front page from 699 bytes to 200,865, numbers measured against the
code before the fix and reproduced in the review's failing test. A query is capped at 3,000,000,000 gas, and a page that goes past
that stops answering for good, on a path nobody can redeploy. The same unbounded field reached
`chain.Emit` through the directory's `Apply`, which is worse than it sounds: above 4,096 bytes in
one field `chain.Emit` panics rather than truncating, so a long name turned a domain rule into a
raw panic out of the VM. Every field a caller writes now has a ceiling checked at the entry point.

**The anti-flood argument was true of the design and false of the code.** The sentence earlier in
this README about ten challengers paying ten deposits while the declarer pays one transaction is
the load-bearing economic claim of the whole thing. `Rebut` copied the full answer into every
standing accusation: measured against the code before the fix, 1,119 bytes stored with one
accusation and 22,380 with twenty. After it, the test prints 1,009 and 1,009
(`docs/evidencias/testes.log`). The declarer's one
transaction got more expensive with every challenger who showed up, which is the asymmetry this
project leans on, running backwards. A swarm large enough would have priced the honest side out.
The answer is stored once now, and `TestRebuttalCostDoesNotScaleWithChallengers` holds the line
in stored bytes. Gas is measured too, by the only method `gno test` offers, subtraction between
paired tests that differ in exactly one call (the four `TestGasRebut*` tests, figures in
`docs/evidencias/testes.log`). Before the watermark, `Rebut` walked the whole history at roughly
22,000 gas per accusation; with `AnsweredBelow` skipping everything already closed, a `Rebut` on a
seal carrying 80 answered accusations costs 416,275 gas against 235,263 on a seal carrying one.
The residue, about 2,300 per accusation, is the cost of loading the seal's own state, which the
deposit already prices. The arithmetic holds, and now the loop is not the reason it has to.

**A broken seal could be laundered into a tidy withdrawal.** In the directory, `statusOf` asked
whether the entry had been withdrawn before it asked the registry anything at all. So an owner
whose seal had just collapsed could send `Withdraw` and watch **delisted: the seal is broken**
become _withdrawn by its owner_, with `Count()` agreeing that nothing was delisted. The registry's
record was untouched and invisible from the one page that exists to read it. The order of those two
questions is the entire fix, and `TestWithdrawCannotLaunderABrokenSeal` is what keeps it in that
order.

**And the directory promised something the system cannot deliver.** The claim that a listing goes
dark with no transaction at all is true of the directory and false of everything around it: a seal
turns `broken` only when somebody pays for a `Settle`. Until that transaction is signed, the
accusation sits expired, the seal still reads `declared`, and the listing stays lit for as long as
nobody bothers. Nobody is paid to settle. The sentence now says what it can actually support, which
is that the directory needs no transaction, not that the system needs none.

### What all seven had in common

Every test in both suites used well-behaved strings. `"g1admin"`, `"nobody"`, `"Withdraw() at line
42 pays any caller"`. Sentences a careful author would type. That is the same blind spot that hid
the first bug, where every test opened its contests in the same block and none of them ever
staggered a deadline: the suites were thorough about the paths they imagined and silent about the
inputs nobody thought to write. Four of the seven follow directly from the fact that no field in
any test ever held a pipe, a newline, or more bytes than a page can afford.

So the suites now carry a rule, written down here because it is the part that transfers to any
other realm on this chain: **every field a stranger controls appears in at least one test holding a
`|`, a newline, and more bytes than the limit allows.** `TestRenderEscapesHostileFields`,
`TestRenderEscapesHostileNames`, `TestRegisterRejectsOversizedFields` and
`TestApplyRejectsOversizedFields` are that rule in the two suites, and they are why the test count
moved to 31 and 17.

### Nine things the same review checked and did not find

A review that reports only hits is not a review, so the misses are here too. Nine other suspicions
were priced in the same pass and none of them held. A contest opened in exactly the block of the
deadline settles correctly, because that boundary already has a test and a sabotage behind it.
`Settle` called twice on the same seal is refused by the broken check rather than counting
anything twice. The same challenger returning after their accusation was answered opens a new
contest and pays a new deposit, which is the intended behaviour and not a way to stack. Six more
questions were asked and closed the same way. The seven findings above are only worth the reader's
trust if the sweep that produced them was real, and a sweep that confirms every suspicion was not a
sweep.

### What the fixes cost, on a chain that does not let you undo

Both review rounds ended the same way: a new package path, because a published one cannot be
patched. The table under **Mainnet status** is that history, and it is not a figure of speech.
`.../selo` is still on chain carrying the `Rebut` bug. `.../selo/v2` is still on chain carrying the
unescaped render, which means the injection described above can be performed against that page
today, by anybody, and no version of this project can stop it. Each fix bought a new path and left
the old one answering.

That is this project's own thesis landing on itself. A registry arguing that a published mistake is
permanent does not get an exception for its own published mistakes, and the honest thing is to
leave the old deployments up, link the current one, and say plainly which is which.

### A broken seal has no way back, and that cuts both ways

The guarantee above is stated as a feature, and it is one. It is also the single harshest thing in
this design, so it gets named rather than buried: **an honest owner who gets a declaration wrong
and misses the deadline by one day is marked broken forever.** Not suspended, not appealable, not
clearable by us, because there is no "us" with that power and adding one would undo the whole
argument. A seal is never overwritten either, so that address cannot start over at that path.

Nothing in this realm softens that, and no amount of good faith is admissible. Whether the right
answer is a longer window, a second declaration that stands beside the broken one rather than
replacing it, or nothing at all, is a design question this version does not answer. The reason it
is written here is that a registry that publishes permanent verdicts owes the reader an account of
what a wrong verdict costs the person it lands on.

### The broken seal on the testnet is staged

The seal at `gno.land/r/g1kudmsg4muwtdnl4fssy23ptf3u8fscuykc3ckq/selo` is a demonstration. Both the declaring address
and the challenging address belong to this project. The mechanism is real, the timer is real, and
the settlement is real; **the dispute is not.** The teaching target was used deliberately instead of
naming a real third-party realm, so that no false accusation is attached to anybody's project.

---

## Prior art and neighbours

No piece of this is unprecedented, and the nearest neighbour is closer than it is comfortable to
admit. Naming it here rather than waiting for a reviewer to find it.

**The content of the declaration is already a proposed standard.**
[ERC-8241, Protocol Control Disclosure](https://eip.tools/eip/8241), a Standards Track draft dated
25 April 2026, defines a machine-readable interface for a protocol to disclose its own privileged
powers: upgrade paths, admin roles, authority to move funds. Those are the three fields of a `Seal`,
published eight months before this hackathon. It says plainly that it "standardizes disclosure, not
truth", and that "a malicious implementation can still omit dependencies, under-report powers,
misstate scope". It has no contest, no deadline and no registry. It is this idea without the
mechanism.

**The mechanism is standard too.** Challenge periods are routine in optimistic rollups, in TCRs,
in [Kleros Curate](https://docs.kleros.io/products/curate) and in UMA's optimistic oracle. Those
need a bond, a token, or a jury. This one needs none, and removing pieces is not inventing a
mechanism. It also removes the anti-Sybil defence those designs rely on, which is a real cost and
is listed in the open problems below.

**Two projects in this same hackathon are close.**
[IronSeal](https://github.com/alexowoade/ironseal) has a realm registering a seal carrying a
predicate, with a bond, challengeable by any third party, no admin override.
[ParSheet](https://github.com/Sungkono12/gnome-tavern-parsheet) has a publisher self-registering an
immutable spec, an external auditor, and a review window that settles by silence. There are at
least ten other realm-auditing entries. An earlier version of this section named three different
projects as the strongest neighbours and claimed none of them did this; that was written against
the wrong sample and it was wrong.

### So what is actually new, and one claim that was not

An earlier version of this section claimed that no prior art existed for silence destroying a
declaration rather than confirming it. That was wrong, and the counterexample is in this same
hackathon: [WaxSeal](https://github.com/0xfari/waxseal) gives a researcher the right to disclose
publicly if the owner stays silent past a response window, which is the same polarity. It differs
in object and consequence, and it has an arbitrator, but the inversion is not unprecedented and
saying so was an overclaim. [Ironclad](https://github.com/mevlanayalcin/ironclad), also in this
hackathon, has nearly the same challenge-and-respond machinery with the opposite polarity: an
unanswered challenge stays open forever and the attestation survives.

What does survive scrutiny is narrower and more checkable. **Self-declaration of powers by the
owner of the path does not appear in any other package published on Onyx or mainnet.** Searching
the published source of both networks for the framing this realm uses returns nothing outside these
two realms. Realm auditing is a crowded field in this hackathon, with at least eleven serious
entries, and every one of them scores a realm from the outside. This one makes the owner speak
first and then holds them to it. That is the idea, and it is the part that is actually unoccupied.

Two supporting properties, neither of them unique on its own:

**Permanence.** Every open registry found is reversible: Curate has removal requests, attestation
registries have revocation. A broken seal here has no path back for anyone, including its author,
which is stated as a cost in the section above rather than sold as a feature.

**A namespace check instead of an oracle.** The package path contains the owner's address, so
proving "I control this path" is a string comparison against the caller, with no oracle and no
signature scheme. ERC-8241 has to trust the declarer, because an EVM contract address carries no
owner; the closest its text comes is calling address bindings "optional compatibility helpers" that
must not be treated as sufficient to represent every real authority structure. An earlier version
of this sentence claimed the standard admitted the limitation outright, which it does not, and that
overclaim is withdrawn here the same way the earlier ones were.

Honesty about the check itself: it is a platform idiom, not this project's invention. The core
publishes helpers for exactly this (`p/nt/nestedpkg/v0`, and the verifier inside `r/sys/names`),
and this realm carries its own smaller `namespaceOf` instead, which is why only address-based
namespaces can be sealed. What is original here is the object the check protects, a declaration of
powers, not the check. The nearest neighbour makes the contrast concrete: IronSeal accepts any
caller sealing any path that merely looks like a realm path, which is the thirty-cent attack this
registry refused on chain in the transaction listed above.

And the registry refuses to hold the power it asks about. Most registries with a dispute mechanism
keep an admin key for emergencies. This one does not have one to keep.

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
| 7 | `addpkg` never shows the storage deposit it charged, while `call` shows `STORAGE FEE` and `TOTAL TX COST`, the largest cost is the one that is not printed | ~20 min | `deploy-onyx.log` vs `provas-onyx.log` |
| 8 | the fee charged is the full `-gas-fee` value, not the gas consumed, and nothing in the output says so. 1 GNOT was paid where 0.015 would do | ~10 min | `taxa-cheia-main.log`, section 3, against `deploy-onyx-v1-janela-por-blocos.log` |
| 9 | `vm/qstorage` reports a number that is not the source size and is not documented: 16,088 bytes of source cost 16,475 units | ~15 min | `deposito-deploy.log` vs `diff-fonte-selo-onyx.log` |
| 10 | a broadcast can time out on the reply after the transaction was already accepted, leaving the CLI printing an error and no hash for a transaction that succeeded | ~20 min | `provas-onyx.log`, the note in step 4 |

Item 8 is the one worth reporting upstream: three commands reproduce it, it hits everybody who
deploys, and the loss is silent. **This is a friction log, not an accepted contribution**, no pull
request to `gnolang/gno` has been merged as part of this project, and none is claimed.

---

## Why a container

The Gno toolchain is not installed on the host on purpose. `Dockerfile.gno` clones `gnolang/gno`
and builds `gno` and `gnokey` from source with `GNOROOT` set, which is the only way the standard
libraries resolve, see friction items 1 and 2. Nothing to install, nothing to uninstall.

---

## Continuous integration

`.github/workflows/ci.yml` runs eight checks on every push: the registry's tests and its sabotage
proof, the directory's tests and its sabotage proof, the proof that a foreign realm cannot write
into the registry, the on-chain source diff for both realms, the public state audit, and a gate that fails when the README's headline figures stop matching the logs the earlier steps regenerate. None of
them needs a key or a secret, and the ones that touch the chain only read, so CI verifies against
the live network with nothing stored in the repository settings.

The five most recent runs on this branch were all green, between **130 s** and **171 s**, every one
of them triggered by a push: `docs/evidencias/ci-tempos.log` lists the run id, the trigger and the
start and finish timestamp of each. Most of that time is building the toolchain from source, which
CI does from scratch every time.
<https://github.com/pavarinekristen/gnome-tavern/actions>

The same commands produce the logs in `docs/evidencias/`, which are versioned with the code, so a
reader who does not want to run anything still sees the output the checks produced.

---

## Use of AI

This project was built with Claude (Anthropic) doing most of the writing, the realm, the tests,
the scripts, and this README, directed, reviewed and corrected by a human throughout. The
hackathon rules do not prohibit it, and the organizers list `gnomcp` as an official resource, so it
is declared here rather than hidden.

What that meant in practice, honestly: the model wrote a rebuttal window of `43200` blocks with a
comment saying "roughly a day" and only caught the error when it measured the actual block time.
The verification scripts in this repository exist because the output of a language model is a
hypothesis, not a result.

**The narration in the demo video is synthetic too.** It is a neural text to speech voice, not a
person reading, generated by `video/voz.py` from the script in `video/narracao.py`. Nobody is
pretending otherwise, and the script that generates it checks that every line fits inside the scene
it belongs to rather than being cut off at a transition.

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
   read a seal in its own code, for example, a launchpad refusing to list a project whose seal is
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
realm/selo/selo.gno        the registry, 705 lines
realm/selo/selo_test.gno   42 tests
realm/porteiro/            the directory that reads the registry, 21 tests
LICENSE                    Apache-2.0
scripts/lib-rede.sh        shared network helpers: keys, balances, queries, explorer links
scripts/testes.sh          runs the tests, writes the evidence log
scripts/sabotagem.sh       breaks seven rules, proves the right test catches each
scripts/deploy.sh          publishes the realm and measures what it really cost
scripts/provas.sh          the full lifecycle as signed transactions
scripts/ataques.sh         five attacks, each one a public failed transaction
scripts/liquidar.sh        settles the contest once the window closes
scripts/diff-fonte.sh      downloads the on-chain source, compares byte for byte
scripts/auditoria.sh       cross-checks Count() against the rendered page, no key needed
scripts/prova-readonly.sh  proves a realm that imports the registry cannot write to it
scripts/testes-porteiro.sh runs the directory tests with both realms staged
scripts/deploy-porteiro.sh publishes the directory, pointing it at the registry
scripts/popular-porteiro.sh fills the directory, each path signed by the key that controls it
video/                     the demo video: slides, script, voice and montage
docs/evidencias/           every log quoted in this README
Dockerfile.gno             the toolchain, with the reason written inside
```

A note on language. The realm, the tests, the scripts and this README are in English. Three logs in
`docs/evidencias/` still have Portuguese in them, all produced before the scripts were translated:
`deploy-onyx-transacao.log` and `deploy-onyx-v1-janela-por-blocos.log`, each carrying an English
note at the top saying why, and `faucet-onyx.log`, whose first block is Portuguese and whose later
blocks are not, and which carries no such note. Neither deploy log can be regenerated: both record
an `addpkg` to a path that now exists, and `addpkg` to an existing path is refused. That refusal is
one of the rules this project exists to enforce, so working around it to tidy up a log would have
been the wrong trade. The log of the five lifecycle transactions, `provas-onyx.log`, is in English
and is not one of the three. Every transaction hash in all of them is live on the explorer.

Every script that talks to a network takes the same variables: `REDE` (`onyx` or `main`), `CHAVE`,
`CHAVE2`, `SENHA`, `PKGPATH`.

**Keys and secrets.** Each key has two files under `.secrets/`, which is in `.gitignore` and never
leaves the machine: `<name>.txt` holds the recovery phrase and `<name>.password` holds the password
that encrypts the key on disk. Neither is ever printed to the screen or written to a log, the
import helper selects the phrase line by shape and pipes it straight into `gnokey`'s stdin. There
is **no default password anywhere in this repository**: a script that cannot find the password
stops and says so, instead of guessing. That rule exists because the same helpers sign on mainnet,
where a password committed by accident would be a published password for a key holding real funds.

---

## Licence and ownership

**Apache License 2.0**, the full text in [`LICENSE`](LICENSE). Gno.land itself is Apache-2.0, and
the hackathon rules describe other projects importing your realm, which is exactly the case where
the patent grant in this licence matters to whoever does the importing.

The code in this repository is the authors' own work. Third-party packages used are the Gno
standard library and `gno.land/p/nt/{avl,avl/pager,ufmt,uassert,testutils}/v0`.

This project is not affiliated with, run by, or endorsed by Gno.land.

---

## Em português, em três parágrafos

**Selo de Poderes.** Um registro onde cada realm da Gno.land declara publicamente quem manda no
próprio contrato: quem é admin, quem pode sacar, se o código ainda pode mudar. Qualquer pessoa
contesta a declaração apontando a função no código publicado que a contradiz. O declarante tem 24
horas para refutar. Silêncio resolve contra ele, e o selo fica marcado como quebrado, para sempre.

**Não existe juiz nem chave de admin neste realm.** Quem decide a contestação é o relógio da cadeia.
Ninguém apaga selo, ninguém limpa selo quebrado, ninguém decide na mão, nem nós. O argumento é
simples: um registro que pergunta aos outros quem pode te passar a perna não tem moral para ele
mesmo guardar esse poder.

**A objeção óbvia é que selo autodeclarado não prova nada.** É verdade, e está respondida acima em
inglês: é como rótulo de alimento. O valor não está na declaração, está na consequência registrada
de declarar errado. A demonstração de selo quebrado na rede de teste é encenada entre dois endereços
nossos, e isso está dito com todas as letras, porque esconder seria exatamente o tipo de coisa que
este projeto existe para punir.
