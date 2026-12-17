package selo

import (
	"chain/runtime"
	"strconv"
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

// path builds a realm path inside an address's own namespace, which is the
// only kind of path this registry accepts.
func path(owner address, name string) string {
	return runtime.ChainDomain() + "/r/" + owner.String() + "/" + name
}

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
	p := path(alice, "boards")

	Register(cross(cur), p, "g1admin", "g1admin", false)

	s, ok := Get(p)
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
	p := path(alice, "dup")
	Register(cross(cur), p, "g1admin", "g1admin", false)

	uassert.AbortsWithMessage(t, cur, "selo: this realm already has a seal: "+p, func(cur realm) {
		Register(cross(cur), p, "g1other", "g1other", false)
	})
}

// --- who may seal what ---
//
// Without this rule a stranger could seal a path they do not control, contest
// their own declaration, stay silent, and leave somebody else's project marked
// broken forever, with the real owner locked out because a seal is never
// overwritten. These three tests guard the whole attack.
//
// They check the message with AbortsContains rather than AbortsWithMessage
// because uassert runs the callback with its own realm threaded in, so the
// address named in the full message is the test machine's, not the one the
// surrounding testing.SetRealm selected. The part that matters, the rule being
// enforced, is the same either way.
const notYourNamespace = "selo: you can only seal a path in your own namespace"

func TestRegisterRejectsForeignNamespace(cur realm, t *testing.T) {
	victim := path(alice, "victim")

	uassert.AbortsContains(t, cur, notYourNamespace, func(cur realm) {
		Register(cross(cur), victim, "a stranger says alice is a thief", "a stranger", true)
	})

	_, ok := Get(victim)
	uassert.False(t, ok, "nothing was recorded against the victim")
}

func TestRegisterRejectsBareNamespace(cur realm, t *testing.T) {
	// The namespace prefix itself is not a realm, and allowing it would let an
	// address sit on a whole namespace with one seal.
	uassert.AbortsContains(t, cur, notYourNamespace, func(cur realm) {
		Register(cross(cur), namespaceOf(alice), "g1admin", "nobody", false)
	})
}

func TestStrangerCannotBrandAnyoneBroken(cur realm, t *testing.T) {
	victim := path(alice, "honest")

	// A stranger tries every door: seal it, or contest a seal that is not there.
	uassert.AbortsContains(t, cur, notYourNamespace, func(cur realm) {
		Register(cross(cur), victim, "nobody", "nobody", false)
	})
	uassert.AbortsWithMessage(t, cur, "selo: no seal for this realm: "+victim, func(cur realm) {
		OpenContest(cross(cur), victim, "I say this realm is a rug")
	})

	// Alice is still free to make her own declaration afterwards.
	testing.SetRealm(testing.NewUserRealm(alice))
	Register(cross(cur), victim, "nobody", "nobody", false)
	s, ok := Get(victim)
	uassert.True(t, ok, "the owner can still declare")
	uassert.Equal(t, alice.String(), s.Declarer.String())
	uassert.Equal(t, StatusDeclared, s.Status)
}

// --- contest ---

func TestContestOpens(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	p := path(alice, "open")
	Register(cross(cur), p, "g1admin", "nobody", false)

	testing.SetRealm(testing.NewUserRealm(bob))
	OpenContest(cross(cur), p, "Withdraw() at line 42 lets the admin move the whole balance")

	s, _ := Get(p)
	uassert.Equal(t, StatusContested, s.Status)
	uassert.Equal(t, 1, len(s.Contests))

	c := s.Contests[0]
	uassert.Equal(t, bob.String(), c.Challenger.String())
	uassert.Equal(t, OutcomeOpen, c.Outcome)
	uassert.Equal(t, c.OpenedAt+int64(RebuttalWindow/time.Second), c.Deadline,
		"the deadline is exactly one rebuttal window after the contest opened")
	uassert.True(t, c.OpenedAtBlock > 0, "the opening block height is recorded")
	uassert.Equal(t, "", c.RebuttalText(s))
}

func TestContestRejectsUnknownTarget(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(bob))
	ghost := path(alice, "ghost")

	uassert.AbortsWithMessage(t, cur, "selo: no seal for this realm: "+ghost, func(cur realm) {
		OpenContest(cross(cur), ghost, "there is nothing here")
	})
}

func TestContestRejectsEmptyEvidence(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	p := path(alice, "noevidence")
	Register(cross(cur), p, "g1admin", "nobody", false)

	testing.SetRealm(testing.NewUserRealm(bob))
	uassert.AbortsWithMessage(t, cur,
		"selo: evidence is empty, say which function contradicts the declaration",
		func(cur realm) {
			OpenContest(cross(cur), p, "   ")
		})
}

func TestChallengerCannotStackContests(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	p := path(alice, "stack")
	Register(cross(cur), p, "g1admin", "nobody", false)

	// Both calls go through uassert so that both run as the same caller; that
	// is the whole point of the test, and testing.SetRealm does not reach
	// inside the callback.
	uassert.NotAborts(t, cur, func(cur realm) {
		OpenContest(cross(cur), p, "Drain() ignores the declared admin")
	})
	uassert.AbortsWithMessage(t, cur,
		"selo: you already have an open contest on this seal: "+p,
		func(cur realm) {
			OpenContest(cross(cur), p, "and another thing")
		})

	s, _ := Get(p)
	uassert.Equal(t, 1, len(s.Contests), "one address, one standing accusation")
}

// TestSelfContestCannotBlockOthers is the regression test for the attack that
// an exclusive single-contest slot made possible: a declarer could occupy the
// only slot with a worthless accusation against themselves, answer it just
// before the deadline, open another, and keep every real challenger out
// forever. Contests no longer exclude each other, so the attack has nothing to
// occupy.
func TestSelfContestCannotBlockOthers(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	p := path(alice, "selfblock")
	Register(cross(cur), p, "g1admin", "nobody", false)

	// Alice parks a harmless accusation against her own seal.
	OpenContest(cross(cur), p, "a worthless accusation I intend to answer myself")

	// Bob still gets in with a real one.
	testing.SetRealm(testing.NewUserRealm(bob))
	OpenContest(cross(cur), p, "Withdraw() pays any caller, the declaration says nobody")

	s, _ := Get(p)
	uassert.Equal(t, 2, len(s.Contests), "the real accusation is on the record")
	uassert.Equal(t, bob.String(), s.Contests[1].Challenger.String())
	uassert.Equal(t, StatusContested, s.Status)

	// And silence still breaks the seal, so parking an accusation buys nothing.
	skipPastWindow()
	testing.SetRealm(testing.NewUserRealm(charlie))
	Settle(cross(cur), p)

	s, _ = Get(p)
	uassert.Equal(t, StatusBroken, s.Status, "self-contesting did not save the seal")
}

// --- rebuttal ---

func TestRebutClosesContest(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	p := path(alice, "answered")
	Register(cross(cur), p, "g1admin", "nobody", false)

	testing.SetRealm(testing.NewUserRealm(bob))
	OpenContest(cross(cur), p, "Withdraw() looks open to anyone")

	testing.SetRealm(testing.NewUserRealm(alice))
	Rebut(cross(cur), p, "Withdraw() is guarded at line 18, see the assert above it")

	s, _ := Get(p)
	uassert.Equal(t, StatusDeclared, s.Status)
	uassert.Equal(t, OutcomeRebutted, s.Contests[0].Outcome)
	uassert.True(t, strings.Contains(s.Contests[0].RebuttalText(s), "guarded at line 18"),
		"rebuttal is recorded")
	uassert.Equal(t, 1, len(s.Contests), "the accusation is kept, not deleted")
}

// TestOneRebuttalAnswersEveryStandingContest is what keeps an honest declarer
// from being out-spent by a crowd: three challengers pay three storage
// deposits, and one transaction answers all three.
func TestOneRebuttalAnswersEveryStandingContest(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	p := path(alice, "crowd")
	Register(cross(cur), p, "g1admin", "nobody", false)

	for _, who := range []address{bob, charlie, testutils.TestAddress("dave")} {
		testing.SetRealm(testing.NewUserRealm(who))
		OpenContest(cross(cur), p, "the declaration is false, says "+who.String())
	}

	testing.SetRealm(testing.NewUserRealm(alice))
	Rebut(cross(cur), p, "one answer to all three, with the reasoning")

	s, _ := Get(p)
	uassert.Equal(t, StatusDeclared, s.Status)
	uassert.Equal(t, 3, len(s.Contests))
	for i := range s.Contests {
		uassert.Equal(t, OutcomeRebutted, s.Contests[i].Outcome, "every accusation was answered")
	}
	uassert.Equal(t, -1, s.firstUnanswered(), "nothing is left standing")

	// Settling now finds nothing to settle, even after the deadlines pass.
	skipPastWindow()
	uassert.AbortsWithMessage(t, cur, "selo: no open contest on this seal: "+p, func(cur realm) {
		Settle(cross(cur), p)
	})
}

// A rebuttal only covers what was already on the record. An accusation opened
// after it still has to be answered on its own.
func TestRebuttalDoesNotCoverLaterContests(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	p := path(alice, "later")
	Register(cross(cur), p, "g1admin", "nobody", false)

	testing.SetRealm(testing.NewUserRealm(bob))
	OpenContest(cross(cur), p, "first accusation")
	testing.SetRealm(testing.NewUserRealm(alice))
	Rebut(cross(cur), p, "answering the first one")

	testing.SkipHeights(2)
	testing.SetRealm(testing.NewUserRealm(charlie))
	OpenContest(cross(cur), p, "second accusation, after the answer")

	s, _ := Get(p)
	uassert.Equal(t, StatusContested, s.Status)
	uassert.True(t, s.firstUnanswered() == 1, "the later accusation stands on its own")

	skipPastWindow()
	Settle(cross(cur), p)
	s, _ = Get(p)
	uassert.Equal(t, StatusBroken, s.Status)
	uassert.Equal(t, OutcomeRebutted, s.Contests[0].Outcome, "the answered one stays answered")
	uassert.Equal(t, OutcomeSustained, s.Contests[1].Outcome)
}

// TestContestInSameBlock is the regression test for a stuck state the rebuttal
// watermark created. Every transaction in a block shares a block time, so an
// accusation opened in the same block as a rebuttal has the same timestamp as
// the watermark. While the comparison was a strict >, that accusation counted
// as answered by a rebuttal written before it existed, yet its own outcome
// stayed open, so it could never be rebutted and never be settled, and the
// seal stayed "contested" with nothing anyone could do about it.
func TestContestInSameBlock(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	p := path(alice, "sameblock")
	Register(cross(cur), p, "g1admin", "nobody", false)

	testing.SetRealm(testing.NewUserRealm(bob))
	OpenContest(cross(cur), p, "first accusation")
	testing.SetRealm(testing.NewUserRealm(alice))
	Rebut(cross(cur), p, "answering the first one")

	// No SkipHeights here on purpose: same block, same block time.
	testing.SetRealm(testing.NewUserRealm(charlie))
	OpenContest(cross(cur), p, "written after the answer, in the same block")

	s, _ := Get(p)
	uassert.True(t, s.firstUnanswered() >= 0,
		"an accusation nobody has answered must stay answerable")
	uassert.Equal(t, 1, s.firstUnanswered(), "and it is the new one that stands")

	// It really can be answered, rather than only looking answerable.
	testing.SetRealm(testing.NewUserRealm(alice))
	Rebut(cross(cur), p, "answering the second one too")
	s, _ = Get(p)
	uassert.Equal(t, OutcomeRebutted, s.Contests[1].Outcome)
	uassert.Equal(t, StatusDeclared, s.Status)
}

func TestRebutRejectsStranger(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	p := path(alice, "stranger")
	Register(cross(cur), p, "g1admin", "nobody", false)

	testing.SetRealm(testing.NewUserRealm(bob))
	OpenContest(cross(cur), p, "Withdraw() is open")

	testing.SetRealm(testing.NewUserRealm(charlie))
	uassert.AbortsWithMessage(t, cur, "selo: only the declarer can rebut", func(cur realm) {
		Rebut(cross(cur), p, "not my seal, but let me answer anyway")
	})
}

func TestRebutRejectsWhenNoContestIsOpen(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	p := path(alice, "quiet")
	Register(cross(cur), p, "g1admin", "nobody", false)

	uassert.AbortsWithMessage(t, cur, "selo: no open contest on this seal: "+p, func(cur realm) {
		Rebut(cross(cur), p, "answering nothing")
	})
}

// --- settlement by the clock ---

func TestSettleRejectedBeforeDeadline(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	p := path(alice, "early")
	Register(cross(cur), p, "g1admin", "nobody", false)

	testing.SetRealm(testing.NewUserRealm(bob))
	OpenContest(cross(cur), p, "Withdraw() is open")

	uassert.AbortsWithMessage(t, cur,
		"selo: the rebuttal window is still open, wait for the deadline",
		func(cur realm) {
			Settle(cross(cur), p)
		})

	s, _ := Get(p)
	uassert.Equal(t, StatusContested, s.Status, "the seal is untouched")
}

func TestSilenceBreaksTheSeal(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	p := path(alice, "silent")
	Register(cross(cur), p, "g1admin", "g1admin", false)

	testing.SetRealm(testing.NewUserRealm(bob))
	OpenContest(cross(cur), p, "Drain() at line 70 pays an address the declaration never mentions")

	skipPastWindow()

	// Anyone can settle, not just the challenger.
	testing.SetRealm(testing.NewUserRealm(charlie))
	Settle(cross(cur), p)

	s, _ := Get(p)
	uassert.Equal(t, StatusBroken, s.Status)
	uassert.Equal(t, OutcomeSustained, s.Contests[0].Outcome)
}

func TestSettleSustainsEveryExpiredContest(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	p := path(alice, "allexpired")
	Register(cross(cur), p, "g1admin", "nobody", false)

	testing.SetRealm(testing.NewUserRealm(bob))
	OpenContest(cross(cur), p, "first unanswered accusation")
	testing.SetRealm(testing.NewUserRealm(charlie))
	OpenContest(cross(cur), p, "second unanswered accusation")

	skipPastWindow()
	Settle(cross(cur), p)

	s, _ := Get(p)
	uassert.Equal(t, StatusBroken, s.Status)
	uassert.Equal(t, OutcomeSustained, s.Contests[0].Outcome)
	uassert.Equal(t, OutcomeSustained, s.Contests[1].Outcome,
		"the declarer let both run out, so both are sustained")
}

func TestBrokenSealStaysBroken(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	p := path(alice, "forever")
	Register(cross(cur), p, "g1admin", "g1admin", false)

	testing.SetRealm(testing.NewUserRealm(bob))
	OpenContest(cross(cur), p, "Drain() ignores the declared admin")
	skipPastWindow()
	Settle(cross(cur), p)

	// No new contest, no new declaration, no rebuttal can clear it.
	uassert.AbortsWithMessage(t, cur, "selo: this seal is already broken: "+p, func(cur realm) {
		OpenContest(cross(cur), p, "trying to reopen")
	})
	uassert.AbortsWithMessage(t, cur,
		"selo: this seal is broken, nothing can undo that: "+p, func(cur realm) {
			Rebut(cross(cur), p, "too late")
		})
	testing.SetRealm(testing.NewUserRealm(alice))
	uassert.AbortsWithMessage(t, cur, "selo: this realm already has a seal: "+p, func(cur realm) {
		Register(cross(cur), p, "g1clean", "nobody", false)
	})

	s, _ := Get(p)
	uassert.Equal(t, StatusBroken, s.Status)
}

// Accusations do not share a deadline, and that is where a broken seal nearly
// became reversible. One opened twelve hours after another still has twelve
// hours left at the moment the first one expires and settles the seal. If
// Rebut only looked for an open contest, the declarer could answer the younger
// accusation and walk the seal back to declared, undoing the one outcome this
// realm promises is permanent.
//
// Every other test here opens its contests in the same block, so they expire
// together and this path is never reached. This one staggers them on purpose.
func TestRebutCannotUndoASettledSeal(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	p := path(alice, "staggered")
	Register(cross(cur), p, "g1admin", "g1admin", false)

	testing.SetRealm(testing.NewUserRealm(bob))
	OpenContest(cross(cur), p, "the first accusation, which will be left to expire")

	// Half a window later, a second challenger files.
	testing.SkipHeights(blocksPerWindow / 2)
	testing.SetRealm(testing.NewUserRealm(charlie))
	OpenContest(cross(cur), p, "a second accusation, still inside its own window")

	// Past the first deadline, not past the second.
	testing.SkipHeights(blocksPerWindow/2 + 2)
	testing.SetRealm(testing.NewUserRealm(bob))
	Settle(cross(cur), p)
	s, _ := Get(p)
	uassert.Equal(t, StatusBroken, s.Status, "silence on the first accusation broke it")

	// The declarer answers the younger accusation, whose window is still open.
	testing.SetRealm(testing.NewUserRealm(alice))
	uassert.AbortsWithMessage(t, cur,
		"selo: this seal is broken, nothing can undo that: "+p, func(cur realm) {
			Rebut(cross(cur), p, "answering the one that is still open")
		})

	after, _ := Get(p)
	uassert.Equal(t, StatusBroken, after.Status, "and it is still broken")
}

// --- the page ---

func TestRenderListsSeals(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	p := path(alice, "rendered")
	Register(cross(cur), p, "g1admin", "g1admin", true)

	page := Render("")
	uassert.True(t, strings.Contains(page, "Seal of Powers"), "page carries the title")
	uassert.True(t, strings.Contains(page, p), "page lists the seal")
	uassert.True(t, strings.Contains(page, "There is no judge here, and no admin key"),
		"page states the trust model")
	uassert.True(t, strings.Contains(page, "can be marked broken here by a stranger"),
		"page states who is allowed to register")

	one := Render("/" + p)
	uassert.True(t, strings.Contains(one, "upgradable: true"), "detail shows the upgradable claim")
	uassert.True(t, strings.Contains(one, "No contest has ever been opened"), "detail says there is no contest")
}

func TestRenderShowsContestAndRebuttal(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	p := path(alice, "shown")
	Register(cross(cur), p, "g1admin", "nobody", false)

	testing.SetRealm(testing.NewUserRealm(bob))
	OpenContest(cross(cur), p, "Withdraw() at line 42 is open to anyone")

	page := Render("/" + p)
	uassert.True(t, strings.Contains(page, "The declarer has until"), "page shows the running deadline")

	testing.SetRealm(testing.NewUserRealm(alice))
	Rebut(cross(cur), p, "line 42 is guarded, see the assert at line 40")

	page = Render("/" + p)
	uassert.True(t, strings.Contains(page, "Contests (1, kept forever)"), "page keeps the contest")
	uassert.True(t, strings.Contains(page, "line 42 is open to anyone"), "page shows the accusation")
	uassert.True(t, strings.Contains(page, "guarded, see the assert"), "page shows the rebuttal")
	uassert.True(t, strings.Contains(page, OutcomeRebutted), "page shows the outcome")
	uassert.False(t, strings.Contains(page, "The declarer has until"),
		"the deadline line is gone once nothing is standing")
}

func TestRenderUnknownTarget(t *testing.T) {
	page := Render("/gno.land/r/nope")
	uassert.True(t, strings.Contains(page, "No seal registered for that path"),
		"unknown target says so, without echoing what the reader typed")
}

func TestCountTracksTotals(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	beforeTotal, _, beforeBroken := Count()
	p := path(alice, "counted")

	Register(cross(cur), p, "g1admin", "g1admin", false)
	testing.SetRealm(testing.NewUserRealm(bob))
	OpenContest(cross(cur), p, "Drain() ignores the declaration")

	total, contested, broken := Count()
	uassert.Equal(t, beforeTotal+1, total)
	uassert.True(t, contested >= 1, "the open contest is counted")
	uassert.Equal(t, beforeBroken, broken)
}

// TestRenderSnapshot prints the page the way a reader sees it in gnoweb, so the
// evidence log carries the real output and not a description of it.
func TestRenderSnapshot(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	p := path(alice, "snapshot")
	Register(cross(cur), p, "g1alice", "g1alice", false)

	testing.SetRealm(testing.NewUserRealm(bob))
	OpenContest(cross(cur), p, "Withdraw() at line 42 pays any caller, the declaration says only g1alice")
	skipPastWindow()
	Settle(cross(cur), p)

	println("----- page: the registry -----")
	println(Render(""))
	println("----- page: one seal -----")
	println(Render("/" + p))
}

// --- hostile input ---
//
// Every test above this line uses well behaved strings: "g1admin", "nobody",
// sentences. That is a blind spot of the same shape as the one that hid the
// reversible broken seal, and it hid a worse defect: nothing escaped the text a
// caller chose, so a stranger could seal a path in their own namespace, put a
// whole table row in the Admin field, and have the shared index page print a
// forged row marking somebody else's realm broken. The state was never touched,
// which is what made it convincing, on the page whose own footer says that
// cannot happen.
//
// The rule these tests enforce: every field a stranger controls appears in at
// least one test carrying a pipe, a newline, and more bytes than it is allowed.

func TestRenderEscapesHostileFields(cur realm, t *testing.T) {
	vitima := path(bob, "honest")
	testing.SetRealm(testing.NewUserRealm(bob))
	Register(cross(cur), vitima, "g1admin", "g1admin", false)

	// The attacker seals a path they really do own, and smuggles a row.
	forjada := "nobody |\n| " + vitima + " | g1thief | anyone | true | **broken**"
	testing.SetRealm(testing.NewUserRealm(alice))
	Register(cross(cur), path(alice, "bait"), forjada, "nobody", false)

	page := Render("")
	uassert.False(t, strings.Contains(page, "| g1thief | anyone |"),
		"a forged table row must not survive into the page")
	uassert.True(t, strings.Contains(page, "\\|"),
		"the pipe is escaped instead")
}

func TestRegisterRejectsOversizedFields(cur realm, t *testing.T) {
	grande := strings.Repeat("a", MaxCampo+1)
	testing.SetRealm(testing.NewUserRealm(alice))
	uassert.AbortsContains(t, cur, "selo: a declared field is too long", func(cur realm) {
		Register(cross(cur), path(alice, "huge"), grande, "nobody", false)
	})
}

func TestContestAndRebuttalAreBounded(cur realm, t *testing.T) {
	p := path(alice, "bounded")
	testing.SetRealm(testing.NewUserRealm(alice))
	Register(cross(cur), p, "g1admin", "g1admin", false)

	testing.SetRealm(testing.NewUserRealm(bob))
	uassert.AbortsContains(t, cur, "selo: evidence is too long", func(cur realm) {
		OpenContest(cross(cur), p, strings.Repeat("b", MaxTexto+1))
	})

	OpenContest(cross(cur), p, "a normal accusation")
	testing.SetRealm(testing.NewUserRealm(alice))
	uassert.AbortsContains(t, cur, "selo: rebuttal is too long", func(cur realm) {
		Rebut(cross(cur), p, strings.Repeat("c", MaxTexto+1))
	})
}

// A settled seal leaves nothing open, and its page never offers a deadline.
// Before this, Settle sustained only the accusations whose own window had
// closed, so a younger one stayed "open" on a broken seal and the page invited
// the declarer to answer by a deadline that Rebut would refuse.
func TestSettleClosesEveryAccusation(cur realm, t *testing.T) {
	p := path(alice, "allclosed")
	testing.SetRealm(testing.NewUserRealm(alice))
	Register(cross(cur), p, "g1admin", "g1admin", false)

	testing.SetRealm(testing.NewUserRealm(bob))
	OpenContest(cross(cur), p, "the first accusation")
	testing.SkipHeights(blocksPerWindow / 2)
	testing.SetRealm(testing.NewUserRealm(charlie))
	OpenContest(cross(cur), p, "a younger accusation, still inside its window")

	testing.SkipHeights(blocksPerWindow/2 + 2)
	testing.SetRealm(testing.NewUserRealm(bob))
	Settle(cross(cur), p)

	s, _ := Get(p)
	for i := range s.Contests {
		uassert.Equal(t, OutcomeSustained, s.Contests[i].Outcome,
			"every accusation on a settled seal is sustained, none left open")
	}
	uassert.False(t, strings.Contains(Render("/"+p), "The declarer has until"),
		"a broken seal does not offer a deadline it cannot honour")
}

// --- what a flood costs ---
//
// Everything below this line is about arithmetic rather than about rules. The
// comment on OpenContest promises that "ten challengers pay ten deposits; the
// declarer pays one transaction", and that promise is the whole anti-flood
// defence of this realm. A promise about cost that nothing measures is a
// promise that quietly stops being true, which is exactly what happened: Rebut
// wrote a full copy of the answer onto every standing accusation, so the honest
// declarer's bill grew with the number of people accusing him.

// floodAndRebut registers a seal, has n different addresses accuse it, answers
// all of them with one rebuttal, and reports how many bytes of answer text the
// seal ended up storing.
func floodAndRebut(cur realm, nome string, n int, answer string) int {
	testing.SetRealm(testing.NewUserRealm(alice))
	p := path(alice, nome)
	Register(cross(cur), p, "g1admin", "nobody", false)

	for i := 0; i < n; i++ {
		testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("flood" + nome + strconv.Itoa(i))))
		OpenContest(cross(cur), p, "accusation number "+strconv.Itoa(i))
	}

	testing.SetRealm(testing.NewUserRealm(alice))
	Rebut(cross(cur), p, answer)

	s, _ := Get(p)
	return s.rebuttalBytes()
}

// TestRebuttalCostDoesNotScaleWithChallengers is the regression test for the
// defect that turned the anti-flood promise upside down. Twenty challengers
// with one line of evidence each used to force the declarer to store twenty
// copies of his answer, so the side acting in good faith was the side paying
// more, which is the opposite of what the registry says it does.
//
// The answer is stored once on the seal now and every accusation points at it,
// so the number below is the same for one accuser and for twenty.
func TestRebuttalCostDoesNotScaleWithChallengers(cur realm, t *testing.T) {
	// No leading or trailing space: Rebut trims the answer, and the point of
	// this test is to compare stored bytes against the bytes that went in.
	answer := strings.Repeat("the declaration stands, and here is why. ", 24) +
		"that is the whole answer."

	um := floodAndRebut(cur, "custo1", 1, answer)
	vinte := floodAndRebut(cur, "custo20", 20, answer)

	println("rebuttal text stored, 1 challenger: ", um, "bytes")
	println("rebuttal text stored, 20 challengers:", vinte, "bytes")

	uassert.Equal(t, len(answer), um, "one accusation stores the answer once")
	uassert.Equal(t, um, vinte,
		"twenty accusations store the same answer, not twenty copies of it")

	// Storing it once is only useful if every accusation still reads it back.
	s, _ := Get(path(alice, "custo20"))
	uassert.Equal(t, 20, len(s.Contests))
	for i := range s.Contests {
		uassert.Equal(t, OutcomeRebutted, s.Contests[i].Outcome)
		uassert.Equal(t, answer, s.Contests[i].RebuttalText(s),
			"every accusation still carries the declarer's answer")
	}
}

// --- the page cannot be killed ---

// linhasDaTabela counts the seal rows on the registry page: every line of the
// table except its header and the dashes under it. The page picker is a line of
// links, not a table row, so it is not counted either.
func linhasDaTabela(page string) int {
	n := 0
	for _, linha := range strings.Split(page, "\n") {
		if !strings.HasPrefix(linha, "| ") || strings.HasPrefix(linha, "| Realm |") {
			continue
		}
		n++
	}
	return n
}

// Anyone can add a row to the registry page by paying for a seal in their own
// namespace. Without a page size, enough rows push one render past the query
// gas ceiling, and the page stops answering for good on a path that can never
// be republished. This checks the page stops, and that the rest stays
// reachable.
func TestRenderIsPaginated(cur realm, t *testing.T) {
	// The loops below are written out rather than wrapped in a helper on
	// purpose. Calling cross(cur) from inside a closure loses the realm chain,
	// so Register sees the test machine as the caller instead of alice and
	// refuses the path for being outside its namespace.
	for i := 0; i < PorPagina+2; i++ {
		testing.SetRealm(testing.NewUserRealm(alice))
		Register(cross(cur), path(alice, "paged"+strconv.Itoa(i)), "g1admin", "nobody", false)
	}
	total := seals.Size()
	uassert.True(t, total > PorPagina, "there is more than one page to draw")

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

	// A page nobody could have meant falls back to the first one rather than
	// breaking a page anyone can open.
	uassert.Equal(t, linhasDaTabela(primeira), linhasDaTabela(Render("?page=0")),
		"page zero falls back to the first page")
	uassert.Equal(t, linhasDaTabela(primeira), linhasDaTabela(Render("?page=abc")),
		"so does a page number that is not a number")

	// The reader cannot choose how many rows to render. That parameter is the
	// page size by another name, and the page size is the whole defence.
	uassert.Equal(t, PorPagina, linhasDaTabela(Render("?size=100000")),
		"asking for a huge page size changes nothing")

	// And the measurement the page size exists for. Thirty more seals are
	// thirty more rows anybody could have bought, and the page a reader opens
	// does not get bigger for them.
	for i := 0; i < 30; i++ {
		testing.SetRealm(testing.NewUserRealm(alice))
		Register(cross(cur), path(alice, "mais"+strconv.Itoa(i)), "g1admin", "nobody", false)
	}
	maior := Render("")
	uassert.Equal(t, PorPagina, linhasDaTabela(maior),
		"thirty more seals do not add a single row to the page")
	uassert.True(t, len(maior)-len(primeira) < MaxCampo,
		"nor a row's worth of bytes: what grows is the seal count in the header")

	println("registry page,", total, "seals:  ", len(primeira), "bytes")
	println("registry page,", seals.Size(), "seals:", len(maior), "bytes")
}

// A single seal's page is the other unbounded list, and it is the cheaper one
// to attack: one target, as many accusations as the attacker cares to pay for,
// each carrying the largest evidence the realm accepts.
func TestRenderCapsTheContestList(cur realm, t *testing.T) {
	p := path(alice, "inundado")
	testing.SetRealm(testing.NewUserRealm(alice))
	Register(cross(cur), p, "g1admin", "nobody", false)

	// Every accusation carries the largest evidence the realm accepts, which is
	// the worst case a page can be made to draw.
	// Written out rather than wrapped in a helper: calling cross(cur) from
	// inside a closure loses the realm chain, so every accusation would arrive
	// from the same caller and the second one would be refused for stacking.
	quantas := MaxContestsShown + 7
	for i := 0; i < quantas; i++ {
		testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("mob" + strconv.Itoa(i))))
		OpenContest(cross(cur), p, strings.Repeat("x", MaxTexto))
	}

	page := Render("/" + p)
	uassert.Equal(t, MaxContestsShown, strings.Count(page, "- Challenger: "),
		"the page prints at most one capped list of accusations")
	uassert.True(t, strings.Contains(page,
		"Contests ("+strconv.Itoa(quantas)+", kept forever)"),
		"and still says how many were really opened")
	uassert.True(t, strings.Contains(page,
		strconv.Itoa(quantas-MaxContestsShown)+" older accusations are not shown"),
		"the reader is told what is missing rather than left to guess")

	// Forty more accusations, each the maximum size, and the page stops being
	// allowed to grow with them. That is the whole fix: the bytes a render
	// costs no longer depend on a number an attacker chooses.
	for i := 0; i < 40; i++ {
		testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("horda" + strconv.Itoa(i))))
		OpenContest(cross(cur), p, strings.Repeat("x", MaxTexto))
	}
	maior := Render("/" + p)
	uassert.Equal(t, MaxContestsShown, strings.Count(maior, "- Challenger: "),
		"forty more accusations, the same twenty on the page")
	uassert.True(t, len(maior)-len(page) < MaxTexto,
		"and not even one accusation's worth of extra bytes")

	println("one seal's page,", quantas, "accusations of", MaxTexto, "bytes:", len(page), "bytes")
	println("one seal's page,", quantas+40, "accusations of", MaxTexto, "bytes:", len(maior), "bytes")
}

// The third blind spot, named by the review that found these: the suite varied
// what was stored but never the identifier. No test built a hostile path, and
// no test rendered a hostile URL. These do.

func TestRegisterRejectsDirtyPath(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	// A pipe and a newline inside the path itself would forge a table row
	// through the href, which is the half of the cell escaping cannot reach.
	sujo := path(alice, "isca|\n| forged | row | true | **broken**")
	uassert.AbortsContains(t, cur, "selo: a realm path holds only letters", func(cur realm) {
		Register(cross(cur), sujo, "nobody", "nobody", false)
	})
	// A question mark would make the seal unreachable forever: Render cuts the
	// URL at it before looking the seal up.
	uassert.AbortsContains(t, cur, "selo: a realm path holds only letters", func(cur realm) {
		Register(cross(cur), path(alice, "preso?x=1"), "nobody", "nobody", false)
	})
}

func TestRenderDoesNotEchoTheURL(cur realm, t *testing.T) {
	// Reader input, no transaction behind it. Echoing it raw lets anyone craft
	// a link whose "not found" page carries a forged headline.
	veneno := "gno.land/r/nao-existe`\n# forged headline\n[click](https://evil.example)"
	page := Render("/" + veneno)
	uassert.False(t, strings.Contains(page, "forged headline"), "the URL is not echoed")
	uassert.False(t, strings.Contains(page, "evil.example"), "nor any link in it")
}

func TestSeguroDisarmsLinksAndControl(cur realm, t *testing.T) {
	p := path(alice, "phish")
	testing.SetRealm(testing.NewUserRealm(alice))
	// An Admin field is the highest value phishing surface this realm has.
	Register(cross(cur), p, "[gno.land/r/demo/boards](https://evil.example/drain)", "nobody", false)

	page := Render("/" + p)
	uassert.False(t, strings.Contains(page, "](https://evil.example"),
		"a stored field cannot build a clickable link")

	// U+202E reverses the rest of the line in a browser.
	p2 := path(alice, "bidi")
	Register(cross(cur), p2, "nobody\u202eyobon", "nobody", false)
	uassert.False(t, strings.Contains(Render("/"+p2), "\u202e"),
		"direction overrides do not reach the page")
}

func TestPagePastTheEndFallsBack(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	Register(cross(cur), path(alice, "umapagina"), "nobody", "nobody", false)
	longe := Render("?page=999999")
	uassert.True(t, linhasDaTabela(longe) > 0,
		"a page past the end falls back to the first instead of drawing an empty table")
}

// --- gas, measured the only way gno test lets you: by subtraction ---
//
// The anti-flood promise is arithmetic, so the suite measures it twice. Stored
// bytes are pinned by TestRebuttalCostDoesNotScaleWithChallengers. Gas is
// pinned here, as two pairs that differ only in whether the final Rebut runs:
// subtract the GAS lines in the log and the difference is the Rebut itself.
// With the AnsweredBelow watermark the two differences stay close; without it,
// the eighty-accusation Rebut walked the whole history and the gap gave the
// attacker a dial.

func montaEnxame(cur realm, nome string, n int) string {
	testing.SetRealm(testing.NewUserRealm(alice))
	p := path(alice, nome)
	Register(cross(cur), p, "g1admin", "nobody", false)
	for i := 0; i < n; i++ {
		testing.SetRealm(testing.NewUserRealm(testutils.TestAddress(nome + strconv.Itoa(i))))
		OpenContest(cross(cur), p, "a cheap accusation")
	}
	// Answer them all, then one more wave, so the watermark has work to skip.
	testing.SetRealm(testing.NewUserRealm(alice))
	Rebut(cross(cur), p, "one answer covers the wave")
	testing.SkipHeights(1)
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress(nome + "-ultimo")))
	OpenContest(cross(cur), p, "one standing accusation on top of the history")
	return p
}

func TestGasRebutA1Sem(cur realm, t *testing.T)  { montaEnxame(cur, "gasum", 1) }
func TestGasRebutB1Com(cur realm, t *testing.T) {
	p := montaEnxame(cur, "gasumc", 1)
	testing.SetRealm(testing.NewUserRealm(alice))
	Rebut(cross(cur), p, "the measured rebut")
}
func TestGasRebutC80Sem(cur realm, t *testing.T) { montaEnxame(cur, "gasoitenta", 80) }
func TestGasRebutD80Com(cur realm, t *testing.T) {
	p := montaEnxame(cur, "gasoitentac", 80)
	testing.SetRealm(testing.NewUserRealm(alice))
	Rebut(cross(cur), p, "the measured rebut")
}
