package porteiro

import (
	"chain/runtime"
	"strconv"
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
	"gno.land/r/g1vc66p9ku036wj89lldh30khe8aas46rc5k95zv/selo"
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

// The point of the whole realm: nobody delists anything. The listing goes dark
// because the declaration behind it collapsed, with no transaction sent here.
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

// Every row on the directory page costs a call into the registry, and anyone
// can add rows by paying for them. Without a page size, a long enough list
// stops rendering and the product disappears. This checks the page actually
// stops, and that the rest is still reachable.
func TestRenderIsPaginated(cur realm, t *testing.T) {
	antes, _, _ := Count()
	for i := 0; i < PorPagina+2; i++ {
		p := selado(cur, alice, "paged"+strconv.Itoa(i))
		Apply(cross(cur), p, "Paged "+strconv.Itoa(i), "")
	}
	depois, _, _ := Count()
	uassert.Equal(t, antes+PorPagina+2, depois, "everything applied")

	primeira := Render("")
	uassert.Equal(t, PorPagina, strings.Count(primeira, "\n| ")-1,
		"the first page shows exactly one page worth of rows, header aside")
	uassert.True(t, strings.Contains(primeira, "Page 1 of "), "and says where it is")

	segunda := Render("/page=2")
	uassert.True(t, strings.Contains(segunda, "Page 2 of "), "the second page exists")
	uassert.False(t, primeira == segunda, "and is not the first one again")

	// A page number nobody asked for does not break the page.
	uassert.True(t, strings.Contains(Render("/page=0"), "Page 1 of "), "page 0 falls back to 1")
	uassert.True(t, strings.Contains(Render("/page=abc"), "Page 1 of "), "so does nonsense")
}

func TestRenderUnknownPath(t *testing.T) {
	page := Render("/gno.land/r/nobody/nothing")
	uassert.True(t, strings.Contains(page, "is not in this directory"), "says so plainly")
}
