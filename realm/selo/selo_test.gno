package selo

import (
	"strings"
	"testing"
	"time"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
)

var (
	alice   = testutils.TestAddress("alice")
	bob     = testutils.TestAddress("bob")
	charlie = testutils.TestAddress("charlie")
)

// skipPastWindow moves the test chain past the rebuttal window. The test
// machine advances the clock by 5 seconds per block, so the window is converted
// into blocks here instead of being hardcoded: if the window changes, the tests
// follow it.
const blocksPerWindow = int64(RebuttalWindow/time.Second)/5 + 1

func skipPastWindow() {
	testing.SkipHeights(blocksPerWindow)
}

func TestRegisterAndRead(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))

	Register(cross(cur), "gno.land/r/demo/boards", "g1admin", "g1admin", false)

	s, ok := Get("gno.land/r/demo/boards")
	uassert.True(t, ok, "seal should exist")
	uassert.Equal(t, "g1admin", s.Admin)
	uassert.Equal(t, StatusDeclared, s.Status)
	uassert.Equal(t, alice.String(), s.Declarer.String())
	uassert.Equal(t, 0, len(s.Contests))
}

func TestRegisterRejectsEmptyTarget(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))

	uassert.AbortsWithMessage(t, cur, "selo: target realm path is empty", func(cur realm) {
		Register(cross(cur), "   ", "g1admin", "g1admin", false)
	})
}

func TestRegisterRejectsDuplicate(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	Register(cross(cur), "gno.land/r/demo/dup", "g1admin", "g1admin", false)

	testing.SetRealm(testing.NewUserRealm(bob))
	uassert.AbortsWithMessage(t, cur, "selo: this realm already has a seal: gno.land/r/demo/dup", func(cur realm) {
		Register(cross(cur), "gno.land/r/demo/dup", "g1other", "g1other", false)
	})
}

// --- contest ---

func TestContestOpens(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	Register(cross(cur), "gno.land/r/demo/open", "g1admin", "nobody", false)

	testing.SetRealm(testing.NewUserRealm(bob))
	OpenContest(cross(cur), "gno.land/r/demo/open", "Withdraw() at line 42 lets the admin move the whole balance")

	s, _ := Get("gno.land/r/demo/open")
	uassert.Equal(t, StatusContested, s.Status)
	uassert.Equal(t, 1, len(s.Contests))

	c := s.Contests[0]
	uassert.Equal(t, bob.String(), c.Challenger.String())
	uassert.Equal(t, OutcomeOpen, c.Outcome)
	uassert.Equal(t, c.OpenedAt+int64(RebuttalWindow/time.Second), c.Deadline,
		"the deadline is exactly one rebuttal window after the contest opened")
	uassert.True(t, c.OpenedAtBlock > 0, "the opening block height is recorded")
	uassert.Equal(t, "", c.Rebuttal)
}

func TestContestRejectsUnknownTarget(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(bob))

	uassert.AbortsWithMessage(t, cur, "selo: no seal for this realm: gno.land/r/demo/ghost", func(cur realm) {
		OpenContest(cross(cur), "gno.land/r/demo/ghost", "there is nothing here")
	})
}

func TestContestRejectsEmptyEvidence(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	Register(cross(cur), "gno.land/r/demo/noevidence", "g1admin", "nobody", false)

	testing.SetRealm(testing.NewUserRealm(bob))
	uassert.AbortsWithMessage(t, cur,
		"selo: evidence is empty, say which function contradicts the declaration",
		func(cur realm) {
			OpenContest(cross(cur), "gno.land/r/demo/noevidence", "   ")
		})
}

func TestContestRejectsSecondOpenContest(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	Register(cross(cur), "gno.land/r/demo/flood", "g1admin", "nobody", false)

	testing.SetRealm(testing.NewUserRealm(bob))
	OpenContest(cross(cur), "gno.land/r/demo/flood", "Drain() ignores the declared admin")

	testing.SetRealm(testing.NewUserRealm(charlie))
	uassert.AbortsWithMessage(t, cur,
		"selo: this seal already has an open contest: gno.land/r/demo/flood",
		func(cur realm) {
			OpenContest(cross(cur), "gno.land/r/demo/flood", "me too")
		})
}

// --- rebuttal ---

func TestRebutClosesContest(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	Register(cross(cur), "gno.land/r/demo/answered", "g1admin", "nobody", false)

	testing.SetRealm(testing.NewUserRealm(bob))
	OpenContest(cross(cur), "gno.land/r/demo/answered", "Withdraw() looks open to anyone")

	testing.SetRealm(testing.NewUserRealm(alice))
	Rebut(cross(cur), "gno.land/r/demo/answered", "Withdraw() is guarded at line 18, see the assert above it")

	s, _ := Get("gno.land/r/demo/answered")
	uassert.Equal(t, StatusDeclared, s.Status)
	uassert.Equal(t, OutcomeRebutted, s.Contests[0].Outcome)
	uassert.True(t, strings.Contains(s.Contests[0].Rebuttal, "guarded at line 18"), "rebuttal is recorded")
	uassert.Equal(t, 1, len(s.Contests), "the accusation is kept, not deleted")
}

func TestRebutRejectsStranger(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	Register(cross(cur), "gno.land/r/demo/stranger", "g1admin", "nobody", false)

	testing.SetRealm(testing.NewUserRealm(bob))
	OpenContest(cross(cur), "gno.land/r/demo/stranger", "Withdraw() is open")

	testing.SetRealm(testing.NewUserRealm(charlie))
	uassert.AbortsWithMessage(t, cur, "selo: only the declarer can rebut", func(cur realm) {
		Rebut(cross(cur), "gno.land/r/demo/stranger", "not my seal, but let me answer anyway")
	})
}

func TestRebutRejectsWhenNoContestIsOpen(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	Register(cross(cur), "gno.land/r/demo/quiet", "g1admin", "nobody", false)

	uassert.AbortsWithMessage(t, cur, "selo: no open contest on this seal: gno.land/r/demo/quiet", func(cur realm) {
		Rebut(cross(cur), "gno.land/r/demo/quiet", "answering nothing")
	})
}

// --- settlement by the clock ---

func TestSettleRejectedBeforeDeadline(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	Register(cross(cur), "gno.land/r/demo/early", "g1admin", "nobody", false)

	testing.SetRealm(testing.NewUserRealm(bob))
	OpenContest(cross(cur), "gno.land/r/demo/early", "Withdraw() is open")

	uassert.AbortsWithMessage(t, cur,
		"selo: the rebuttal window is still open, wait for the deadline",
		func(cur realm) {
			Settle(cross(cur), "gno.land/r/demo/early")
		})

	s, _ := Get("gno.land/r/demo/early")
	uassert.Equal(t, StatusContested, s.Status, "the seal is untouched")
}

func TestSilenceBreaksTheSeal(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	Register(cross(cur), "gno.land/r/demo/silent", "g1admin", "g1admin", false)

	testing.SetRealm(testing.NewUserRealm(bob))
	OpenContest(cross(cur), "gno.land/r/demo/silent", "Drain() at line 70 pays an address the declaration never mentions")

	skipPastWindow()

	// Anyone can settle, not just the challenger.
	testing.SetRealm(testing.NewUserRealm(charlie))
	Settle(cross(cur), "gno.land/r/demo/silent")

	s, _ := Get("gno.land/r/demo/silent")
	uassert.Equal(t, StatusBroken, s.Status)
	uassert.Equal(t, OutcomeSustained, s.Contests[0].Outcome)
}

func TestBrokenSealStaysBroken(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	Register(cross(cur), "gno.land/r/demo/forever", "g1admin", "g1admin", false)

	testing.SetRealm(testing.NewUserRealm(bob))
	OpenContest(cross(cur), "gno.land/r/demo/forever", "Drain() ignores the declared admin")
	skipPastWindow()
	Settle(cross(cur), "gno.land/r/demo/forever")

	// No new contest, no new declaration, no rebuttal can clear it.
	uassert.AbortsWithMessage(t, cur, "selo: this seal is already broken: gno.land/r/demo/forever", func(cur realm) {
		OpenContest(cross(cur), "gno.land/r/demo/forever", "trying to reopen")
	})
	uassert.AbortsWithMessage(t, cur, "selo: no open contest on this seal: gno.land/r/demo/forever", func(cur realm) {
		Rebut(cross(cur), "gno.land/r/demo/forever", "too late")
	})
	testing.SetRealm(testing.NewUserRealm(alice))
	uassert.AbortsWithMessage(t, cur, "selo: this realm already has a seal: gno.land/r/demo/forever", func(cur realm) {
		Register(cross(cur), "gno.land/r/demo/forever", "g1clean", "nobody", false)
	})

	s, _ := Get("gno.land/r/demo/forever")
	uassert.Equal(t, StatusBroken, s.Status)
}

// --- the page ---

func TestRenderListsSeals(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	Register(cross(cur), "gno.land/r/demo/rendered", "g1admin", "g1admin", true)

	page := Render("")
	uassert.True(t, strings.Contains(page, "Selo de Poderes"), "page carries the title")
	uassert.True(t, strings.Contains(page, "gno.land/r/demo/rendered"), "page lists the seal")
	uassert.True(t, strings.Contains(page, "No admin key exists in this realm"), "page states the trust model")

	one := Render("/gno.land/r/demo/rendered")
	uassert.True(t, strings.Contains(one, "upgradable: true"), "detail shows the upgradable claim")
	uassert.True(t, strings.Contains(one, "No contest has ever been opened"), "detail says there is no contest")
}

func TestRenderShowsContestAndRebuttal(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	Register(cross(cur), "gno.land/r/demo/shown", "g1admin", "nobody", false)

	testing.SetRealm(testing.NewUserRealm(bob))
	OpenContest(cross(cur), "gno.land/r/demo/shown", "Withdraw() at line 42 is open to anyone")

	testing.SetRealm(testing.NewUserRealm(alice))
	Rebut(cross(cur), "gno.land/r/demo/shown", "line 42 is guarded, see the assert at line 40")

	page := Render("/gno.land/r/demo/shown")
	uassert.True(t, strings.Contains(page, "Contests (1, kept forever)"), "page keeps the contest")
	uassert.True(t, strings.Contains(page, "line 42 is open to anyone"), "page shows the accusation")
	uassert.True(t, strings.Contains(page, "guarded, see the assert"), "page shows the rebuttal")
	uassert.True(t, strings.Contains(page, OutcomeRebutted), "page shows the outcome")
}

func TestRenderUnknownTarget(t *testing.T) {
	page := Render("/gno.land/r/nope")
	uassert.True(t, strings.Contains(page, "No seal for"), "unknown target says so")
}

func TestCountTracksTotals(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	beforeTotal, _, beforeBroken := Count()

	Register(cross(cur), "gno.land/r/demo/counted", "g1admin", "g1admin", false)
	testing.SetRealm(testing.NewUserRealm(bob))
	OpenContest(cross(cur), "gno.land/r/demo/counted", "Drain() ignores the declaration")

	total, contested, broken := Count()
	uassert.Equal(t, beforeTotal+1, total)
	uassert.True(t, contested >= 1, "the open contest is counted")
	uassert.Equal(t, beforeBroken, broken)
}

// TestRenderSnapshot prints the page the way a reader sees it in gnoweb, so the
// evidence log carries the real output and not a description of it.
func TestRenderSnapshot(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	Register(cross(cur), "gno.land/r/demo/snapshot", "g1alice", "g1alice", false)

	testing.SetRealm(testing.NewUserRealm(bob))
	OpenContest(cross(cur), "gno.land/r/demo/snapshot", "Withdraw() at line 42 pays any caller, the declaration says only g1alice")
	skipPastWindow()
	Settle(cross(cur), "gno.land/r/demo/snapshot")

	println("----- page: /r/selo -----")
	println(Render(""))
	println("----- page: /r/selo:gno.land/r/demo/snapshot -----")
	println(Render("/gno.land/r/demo/snapshot"))
}
