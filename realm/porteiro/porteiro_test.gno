package porteiro

import (
	"chain/runtime"
	"strconv"
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
	"gno.land/r/g1vc66p9ku036wj89lldh30khe8aas46rc5k95zv/selo/v4"
)

var (
	alice = testutils.TestAddress("alice")
	bob   = testutils.TestAddress("bob")
)

func path(owner address, name string) string {
	return runtime.ChainDomain() + "/r/" + owner.String() + "/" + name
}

// The test machine moves the clock 5 seconds per block, so this is one
// rebuttal window, read from the registry's own constant.
func skipPastWindow() {
	testing.SkipHeights(int64(selo.RebuttalWindow/1_000_000_000)/5 + 1)
}

// selado registers a seal for a path so the directory has something to read.
func selado(cur realm, owner address, name string) string {
	p := path(owner, name)
	testing.SetRealm(testing.NewUserRealm(owner))
	selo.Register(cross(cur), p, "nobody", "nobody", false)
	return p
}

func TestApplyAndRead(cur realm, t *testing.T) {
	p := selado(cur, alice, "listed")
	Apply(cross(cur), p, "A Listed Thing", "does something useful")

	e, ok := Get(p)
	uassert.True(t, ok, "the entry exists")
	uassert.Equal(t, "A Listed Thing", e.Name)
	uassert.Equal(t, alice.String(), e.Owner.String())
	uassert.Equal(t, StatusListed, Check(p))
}

func TestApplyRejectsForeignNamespace(cur realm, t *testing.T) {
	p := selado(cur, alice, "notyours")

	uassert.AbortsContains(t, cur, "porteiro: you can only list a path in your own namespace",
		func(cur realm) {
			Apply(cross(cur), p, "Taking somebody else's project", "")
		})
	uassert.Equal(t, StatusUnknown, Check(p))
}

func TestApplyRejectsRealmWithNoSeal(cur realm, t *testing.T) {
	p := path(alice, "unsealed")
	testing.SetRealm(testing.NewUserRealm(alice))

	uassert.AbortsContains(t, cur, "porteiro: this realm has no seal", func(cur realm) {
		Apply(cross(cur), p, "No seal here", "")
	})
}

func TestApplyRejectsEmptyName(cur realm, t *testing.T) {
	p := selado(cur, alice, "noname")
	uassert.AbortsWithMessage(t, cur, "porteiro: name is empty", func(cur realm) {
		Apply(cross(cur), p, "   ", "")
	})
}

func TestApplyRejectsDuplicate(cur realm, t *testing.T) {
	p := selado(cur, alice, "twice")
	Apply(cross(cur), p, "Once", "")
	uassert.AbortsWithMessage(t, cur,
		"porteiro: this realm is already in the directory: "+p, func(cur realm) {
			Apply(cross(cur), p, "Twice", "")
		})
}

// A seal that has already collapsed cannot buy its way in.
func TestApplyRejectsBrokenSeal(cur realm, t *testing.T) {
	p := selado(cur, alice, "alreadybroken")
	testing.SetRealm(testing.NewUserRealm(bob))
	selo.OpenContest(cross(cur), p, "an accusation nobody will answer")
	skipPastWindow()
	selo.Settle(cross(cur), p)

	testing.SetRealm(testing.NewUserRealm(alice))
	uassert.AbortsContains(t, cur, "porteiro: this seal is broken", func(cur realm) {
		Apply(cross(cur), p, "Please list me anyway", "")
	})
}

// The limit, written down instead of hidden. The clock does not delist
// anything. A seal only becomes broken when somebody settles the contest in the
// registry, and until that call is paid for the registry keeps answering
// "contested" and this directory keeps answering "listed", for as long as that
// takes. The claim this realm actually makes is the narrower one: whatever
// happens, no transaction is ever sent here.
func TestWindowAloneDoesNotDelist(cur realm, t *testing.T) {
	p := selado(cur, alice, "unsettled")
	Apply(cross(cur), p, "Still Listed", "contested, past the deadline, nobody settled")

	testing.SetRealm(testing.NewUserRealm(bob))
	selo.OpenContest(cross(cur), p, "the declaration is false and nobody will settle it")

	// Far past the deadline, by any measure a reader would call generous.
	skipPastWindow()
	testing.SkipHeights(100_000)

	s, ok := selo.Get(p)
	uassert.True(t, ok, "the seal is still there")
	uassert.Equal(t, selo.StatusContested, s.Status,
		"the window closing does not break the seal by itself")
	uassert.Equal(t, StatusListed, Check(p),
		"so the directory still lists it, because that is what the registry says")
	uassert.True(t, strings.Contains(Render("/"+p), StatusListed),
		"and the page says the same thing the registry does")

	// The Settle is what moves it, and anyone can pay for it. Bob is still the
	// caller here, which is the point: he is not the declarer and not an admin.
	selo.Settle(cross(cur), p)
	uassert.Equal(t, StatusDelisted, Check(p),
		"the settle in the registry is what takes the listing down")
}

// The point of the whole realm: nobody delists anything. The listing goes dark
// because the registry recorded the collapse of the declaration behind it, with
// no transaction sent here.
func TestListingGoesDarkOnItsOwn(cur realm, t *testing.T) {
	p := selado(cur, alice, "willbreak")
	Apply(cross(cur), p, "Fine For Now", "listed while the seal still stands")
	uassert.Equal(t, StatusListed, Check(p))

	listadosAntes, _, _ := Count()

	// Somebody contests the seal, over in the registry, and alice says nothing.
	testing.SetRealm(testing.NewUserRealm(bob))
	selo.OpenContest(cross(cur), p, "the declaration is false and I can show where")
	uassert.Equal(t, StatusListed, Check(p), "a contest alone does not delist")

	skipPastWindow()
	selo.Settle(cross(cur), p)

	uassert.Equal(t, StatusDelisted, Check(p),
		"the listing is gone without anybody calling into this realm")
	listadosDepois, delistados, _ := Count()
	uassert.Equal(t, listadosAntes-1, listadosDepois)
	uassert.True(t, delistados >= 1, "and it is counted as delisted")

	// The entry is still on the record. Nothing was deleted.
	e, ok := Get(p)
	uassert.True(t, ok, "the application is kept")
	uassert.Equal(t, "Fine For Now", e.Name)
}

func TestWithdrawOnlyByOwner(cur realm, t *testing.T) {
	p := selado(cur, alice, "mine")
	Apply(cross(cur), p, "Mine", "")

	testing.SetRealm(testing.NewUserRealm(bob))
	uassert.AbortsWithMessage(t, cur,
		"porteiro: only the owner of this listing can withdraw it", func(cur realm) {
			Withdraw(cross(cur), p)
		})

	testing.SetRealm(testing.NewUserRealm(alice))
	Withdraw(cross(cur), p)
	uassert.Equal(t, StatusWithdrawn, Check(p))

	e, _ := Get(p)
	uassert.True(t, e.Withdrawn && e.WithdrawnAt > 0, "the withdrawal is dated, not erased")
}

func TestWithdrawRejectsTwice(cur realm, t *testing.T) {
	p := selado(cur, alice, "gone")
	Apply(cross(cur), p, "Gone", "")
	Withdraw(cross(cur), p)
	uassert.AbortsWithMessage(t, cur,
		"porteiro: this listing is already withdrawn: "+p, func(cur realm) {
			Withdraw(cross(cur), p)
		})
}

// Get hands back a copy, not a pointer into this realm's state. Writing to what
// a getter returned is the anti pattern the Gno security guide names, and the
// GnoVM refusing the write across a realm boundary is not a reason to hand the
// pointer out in the first place.
func TestGetReturnsACopy(cur realm, t *testing.T) {
	p := selado(cur, alice, "copied")
	Apply(cross(cur), p, "Copied", "")

	e, _ := Get(p)
	e.Name = "renamed by whoever called Get"
	e.Withdrawn = true

	outra, _ := Get(p)
	uassert.Equal(t, "Copied", outra.Name, "the directory kept its own name")
	uassert.False(t, outra.Withdrawn, "and the caller could not withdraw the listing either")
	uassert.Equal(t, StatusListed, Check(p))
}

func TestCheckUnknownPath(t *testing.T) {
	uassert.Equal(t, StatusUnknown, Check("gno.land/r/nobody/nothing"))
}

func TestRenderShowsLiveStatus(cur realm, t *testing.T) {
	p := selado(cur, alice, "rendered")
	Apply(cross(cur), p, "Rendered Project", "shows up on the page")

	page := Render("")
	uassert.True(t, strings.Contains(page, "Rendered Project"), "the directory lists it")
	uassert.True(t, strings.Contains(page, "no delisting button exist here"),
		"the page states the trust model")

	one := Render("/" + p)
	uassert.True(t, strings.Contains(one, "read from the seal registry while this page was built"),
		"the detail page says where the status came from")

	testing.SetRealm(testing.NewUserRealm(bob))
	selo.OpenContest(cross(cur), p, "unanswered")
	skipPastWindow()
	selo.Settle(cross(cur), p)

	page = Render("")
	uassert.True(t, strings.Contains(page, "**"+StatusDelisted+"**"),
		"the same page now shows it delisted, with no write to this realm")
}

// linhasDaTabela counts the project rows on a rendered directory page: every
// line of the table except its header and the dashes under it. The page picker
// is a line of links, not a table row, so it is not counted either.
//
// The row count is what a page size is actually about, so the pagination tests
// assert on that instead of on the wording of a page label.
func linhasDaTabela(page string) int {
	n := 0
	for _, linha := range strings.Split(page, "\n") {
		if !strings.HasPrefix(linha, "| ") || strings.HasPrefix(linha, "| Project |") {
			continue
		}
		n++
	}
	return n
}

// Every row on the directory page costs a call into the registry, and anyone
// can add rows by paying for them. Without a page size, a long enough list
// stops rendering and the product disappears. This checks the page actually
// stops, and that the rest is still reachable.
func TestRenderIsPaginated(cur realm, t *testing.T) {
	// Counted off the tree, not off Count(): the page is drawn from every entry
	// there is, while Count() separates the listed ones from the delisted and
	// withdrawn ones that earlier tests left behind. The directory pages all of
	// them, so the number to compare against is the whole tree.
	antes := entries.Size()
	for i := 0; i < PorPagina+2; i++ {
		p := selado(cur, alice, "paged"+strconv.Itoa(i))
		Apply(cross(cur), p, "Paged "+strconv.Itoa(i), "")
	}
	total := entries.Size()
	uassert.Equal(t, antes+PorPagina+2, total, "everything applied")

	primeira := Render("")
	uassert.Equal(t, PorPagina, linhasDaTabela(primeira),
		"the first page shows exactly one page worth of rows")

	// What is left over, unless that is itself more than a page.
	restante := total - PorPagina
	if restante > PorPagina {
		restante = PorPagina
	}
	segunda := Render("?page=2")
	uassert.False(t, primeira == segunda, "the second page is not the first one again")
	uassert.Equal(t, restante, linhasDaTabela(segunda), "and holds the remainder")

	// A page nobody could have meant falls back to the first one instead of
	// breaking a page anyone can open.
	uassert.Equal(t, linhasDaTabela(primeira), linhasDaTabela(Render("?page=0")),
		"page zero falls back to the first page")
	uassert.Equal(t, linhasDaTabela(primeira), linhasDaTabela(Render("?page=abc")),
		"so does a page number that is not a number")

	// The reader cannot choose how many rows to render. That parameter is the
	// page size by another name, and the page size is the whole defence.
	uassert.Equal(t, PorPagina, linhasDaTabela(Render("?size=100000")),
		"asking for a huge page size changes nothing")
}

func TestRenderUnknownPath(t *testing.T) {
	page := Render("/gno.land/r/nobody/nothing")
	uassert.True(t, strings.Contains(page, "is not in this directory"), "says so plainly")
}

// --- hostile input ---
//
// The rule, learned the hard way in the registry: every field a stranger
// controls appears in at least one test carrying a pipe, a newline, and more
// bytes than it is allowed. Without it, a Name could close its own table row
// and open a forged one claiming somebody else's project was delisted, on the
// page whose footer says no delist button exists.

func TestRenderEscapesHostileNames(cur realm, t *testing.T) {
	honesto := selado(cur, bob, "honest")
	testing.SetRealm(testing.NewUserRealm(bob))
	Apply(cross(cur), honesto, "Honest Project", "")

	isca := selado(cur, alice, "bait")
	forjada := "Bait |\n| Honest Project | `" + honesto + "` | **delisted: the seal is broken**"
	testing.SetRealm(testing.NewUserRealm(alice))
	Apply(cross(cur), isca, forjada, "")

	page := Render("")
	// The honest project is listed, so the only way its path can appear next to
	// a delisted badge is a row the attacker wrote.
	uassert.False(t, strings.Contains(page, "`"+honesto+"` | **"+StatusDelisted+"**"),
		"a forged row must not claim somebody else is delisted")
	uassert.True(t, strings.Contains(page, "\\|"), "the pipe is escaped instead")
}

func TestApplyRejectsOversizedFields(cur realm, t *testing.T) {
	p := selado(cur, alice, "toolong")
	testing.SetRealm(testing.NewUserRealm(alice))
	uassert.AbortsContains(t, cur, "porteiro: name is too long", func(cur realm) {
		Apply(cross(cur), p, strings.Repeat("n", MaxCampo+1), "")
	})
	uassert.AbortsContains(t, cur, "porteiro: blurb is too long", func(cur realm) {
		Apply(cross(cur), p, "Fine", strings.Repeat("b", MaxTexto+1))
	})
}

// A broken seal outranks a withdrawal. The other order let an owner whose seal
// had already collapsed send a Withdraw and have the page relabel the collapse
// as leaving by choice, which is the record laundering this realm exists to
// refuse.
func TestWithdrawCannotLaunderABrokenSeal(cur realm, t *testing.T) {
	p := selado(cur, alice, "laundered")
	Apply(cross(cur), p, "Will Break", "")

	testing.SetRealm(testing.NewUserRealm(bob))
	selo.OpenContest(cross(cur), p, "an accusation nobody will answer")
	skipPastWindow()
	selo.Settle(cross(cur), p)
	uassert.Equal(t, StatusDelisted, Check(p), "the seal collapsed")

	testing.SetRealm(testing.NewUserRealm(alice))
	Withdraw(cross(cur), p)

	uassert.Equal(t, StatusDelisted, Check(p),
		"withdrawing does not relabel a collapse as leaving by choice")
	uassert.True(t, strings.Contains(Render("/"+p), StatusDelisted),
		"and the page still says so")
}

// The identifier is input too. No earlier test built a hostile path or rendered
// a hostile URL, which is how a forged table row could arrive through the href
// and through the code span, the two halves escaping cannot reach.

func TestApplyRejectsDirtyPath(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	uassert.AbortsContains(t, cur, "porteiro: a realm path holds only letters", func(cur realm) {
		Apply(cross(cur), path(alice, "isca|\n| forged | row |"), "Fine", "")
	})
	uassert.AbortsContains(t, cur, "porteiro: a realm path holds only letters", func(cur realm) {
		Apply(cross(cur), path(alice, "crase`**x**`"), "Fine", "")
	})
}

func TestRenderDoesNotEchoTheURL(cur realm, t *testing.T) {
	veneno := "gno.land/r/nao-existe`\n# forged headline\n[click](https://evil.example)"
	page := Render("/" + veneno)
	uassert.False(t, strings.Contains(page, "forged headline"), "the URL is not echoed")
	uassert.False(t, strings.Contains(page, "evil.example"), "nor any link in it")
}

func TestPagePastTheEndFallsBack(cur realm, t *testing.T) {
	p := selado(cur, alice, "sozinho")
	Apply(cross(cur), p, "Alone", "")
	longe := Render("?page=999999")
	uassert.True(t, linhasDaTabela(longe) > 0,
		"a page past the end falls back to the first instead of an empty table")
}
