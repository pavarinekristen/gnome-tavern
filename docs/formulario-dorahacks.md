# DoraHacks submission: every field, ready to paste

Checked against the chain at 22:42 UTC on 17 December 2026. Fields marked
**YOU** need a decision or a fact only the owner has.

---

## Build: Details field

These two lines go at the very **top** of the Details field, before anything
else. The rules make the mainnet link a requirement for eligibility.

```
Mainnet deployment link: https://gno.land/r/g1zgqgctqy4lpp0d4pzwe247d4fnr5eeff0hkjzw/selo/v4
Mainnet realm or package path: gno.land/r/g1zgqgctqy4lpp0d4pzwe247d4fnr5eeff0hkjzw/selo/v4
```

Why `/v4` and not `/v5`: v4 is live and callable on mainnet right now, sealed
against itself. v5 is submitted and still in the approval oracle's queue. If v5
goes live before you save the form, swap both lines to `/v5`. Check with:

```
docker run --rm gno-v1:local sh -c 'gnokey query vm/qpkgmeta_json \
  --data "gno.land/r/g1zgqgctqy4lpp0d4pzwe247d4fnr5eeff0hkjzw/selo/v5" \
  --remote https://rpc.gno.land:443'
```

`"status":"live"` means swap. `"status":"inert"` means leave it on v4.

Below those two lines, paste the long description from
`docs/submissao.md`, then the links block from `video/youtube.md`.

---

## Cover image

`docs/imagens/capa.png`, 1280 by 720, the size DoraHacks and most galleries
want. It carries the question the project answers, the real settle output with
the refusal underneath it, and three figures that are all checkable: zero admin
keys, 63 tests with 14 sabotaged rules, two realms with one reading the other.

Two more images are in the same folder if the form takes a gallery:
`delistagem-automatica.png`, the directory going dark on its own, and
`selo-quebrado.png`, the settle with both undo attempts refused.

---

## Organizer questions

### Gno.land testnet deployment link (gnoweb URL)

```
https://onyx.testnets.gno.land/r/g1vc66p9ku036wj89lldh30khe8aas46rc5k95zv/selo/v5
```

If the field accepts more than one line, add the directory too, because it is
half the project:

```
https://onyx.testnets.gno.land/r/g14962eyugfnuq0sv0vvrvc0tvsl82k5d6xpj0z5/porteiro/v5
```

### Realm or package path

```
gno.land/r/g1vc66p9ku036wj89lldh30khe8aas46rc5k95zv/selo/v5
```

### Is this a new project, or one started before Gnome Tavern?

```
New. Nothing in it existed before Gnome Tavern: the first commit, both realms,
every test, the verification scripts, the CI and the demo video were all
written during the program.

What was built: a registry where any realm declares on chain who controls it,
with a contest and rebuttal mechanism settled by block time and no admin key
anywhere, plus a second realm that reads the registry and delists a project the
moment its seal breaks. The lifecycle ran end to end on the testnet during the
hackathon, including a declaration left undefended for twenty four hours that
settled into a permanently broken seal on 17 December at 19:26 UTC, and the
directory delisting that project with no transaction sent to it.

Three rounds of adversarial review found fifteen defects in our own code,
including one that would have let a settled seal be undone. Every one was
reproduced with a failing test, fixed, and documented in the README, and each
round forced a new immutable path, which is why the registry is at v5.
```

### Gno.land wallet address for prize payout

```
g1zgqgctqy4lpp0d4pzwe247d4fnr5eeff0hkjzw
```

That is the mainnet key that paid for the deployments, so it is already proven
to be yours by the transactions on chain. **YOU**: if you would rather be paid
to a different address, say so and use that instead.

### How did you hear about Gnome Tavern?

**YOU**. Answer honestly, it costs nothing and a wrong answer is a lie for no
gain. If it was through the DoraHacks listing, say that. If through X or
Discord, say that.

### Country of residence

**YOU**. Brazil, if that is where you live.

### Contact for prize verification

**YOU**. An email or Telegram you actually read. `devs@jobhunterbr.com` is the
address on the commits, if that is a mailbox you check.

### Can one team member complete KYC before payout?

**YOU**, and the honest answer is almost certainly **Yes**. It is a single
person project and the prize cannot be paid without it.

### Looking for teammates

Leave unchecked. The project is finished and submitting.

### Terms of Use and Participant Agreement

**YOU**. Tick it after reading.

---

## Before you hit save

- [ ] The two mainnet lines are the first two lines of Details
- [ ] The mainnet link opens and shows a seal, not an empty registry
- [ ] Demo video uploaded as unlisted, link in the form and in the README
- [ ] You listened to the whole audio of the video
- [ ] Repository is public and `main` carries the work
- [ ] Short description pasted
