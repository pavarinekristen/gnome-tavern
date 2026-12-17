# Submission text

Everything that goes into the DoraHacks form, kept here so the wording is versioned with the code
it describes and every claim in it can be checked against `docs/evidencias/`.

---

## The two required lines, top of the Details field

These point at `/selo/v3`, the newest registry that is LIVE on mainnet right now. `/selo/v4`,
which carries the latest fixes, is submitted and waiting on the approval oracle: if it is live
when the form is filled in (check with the command below), swap every v3 here for v4.

```
docker run --rm gno-v1:local sh -c 'gnokey query vm/qpkgmeta_json   --data "gno.land/r/g1zgqgctqy4lpp0d4pzwe247d4fnr5eeff0hkjzw/selo/v4"   --remote https://rpc.gno.land:443'
```


```
Mainnet deployment link: https://gno.land/r/g1zgqgctqy4lpp0d4pzwe247d4fnr5eeff0hkjzw/selo/v3
Mainnet realm or package path: gno.land/r/g1zgqgctqy4lpp0d4pzwe247d4fnr5eeff0hkjzw/selo/v3
```

---

## Short description

### One line

A registry where any realm declares who controls it, and loses its seal forever if it cannot defend
that claim in 24 hours.

### Short, about 300 characters

Every realm declares on chain who holds admin powers, who can move funds out, and whether the code
can still change. Anyone can contest a declaration. The declarer has 24 hours to answer. Silence
breaks the seal, permanently. No judge, no admin key, no token: the chain's own clock decides.

### Long, about 900 characters

Who can drain this realm? The seal answers, and records forever who answered wrong.

Seal of Powers is a registry where any Gno.land realm declares, on chain, who controls it: admin
powers, withdrawal authority, whether the code can still change. Anyone can contest a declaration
by pointing at the published source that contradicts it. The declarer has 24 hours of block time to
rebut. Silence settles the contest against them and the seal is marked broken, permanently.

There is no judge and no admin key in this registry, which is the point: a registry that asks other
people who can rug them has no business holding that power itself. Nobody can delete a seal, clear
a broken one, or decide a contest by hand, including its authors.

A second realm, Porteiro, is a directory that will not list a project whose seal is broken and
stops listing one the moment its seal breaks. It stores no status of its own: it asks the registry
on every render, so a listing goes dark with no transaction sent to the directory at all.

---

## Links

| What | Where |
|---|---|
| Mainnet, live | <https://gno.land/r/g1zgqgctqy4lpp0d4pzwe247d4fnr5eeff0hkjzw/selo/v3> |
| Testnet, the registry | <https://onyx.testnets.gno.land/r/g1vc66p9ku036wj89lldh30khe8aas46rc5k95zv/selo/v5> |
| Testnet, the directory | <https://onyx.testnets.gno.land/r/g14962eyugfnuq0sv0vvrvc0tvsl82k5d6xpj0z5/porteiro/v5> |
| Repository | <https://github.com/pavarinekristen/gnome-tavern> |
| Demo video | <https://youtu.be/o21qftLZsho> |

---

## Checklist before saving the form

- [ ] The two lines above are the first two lines of the Details field
- [ ] Mainnet link opens and shows a seal, not an empty registry
- [ ] Repository is public and `main` carries the work
- [ ] Demo video is uploaded and its link is in the form and in the README
- [ ] Short description is in the form
- [ ] The whole audio of the video has been listened to by a person
