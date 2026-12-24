import Toybox.Lang;
import Toybox.Test;

(:test)
module BotFixture {
    function scan(game as GoGame) as Number {
        var bot = new GoBot(game, Difficulty.EASY);
        for (var i = 0; i < 8; ++i) { Test.assert(!bot.step()); }
        Test.assert(bot.step());
        return bot.choice();
    }

    function choose(game as GoGame, level as Number) as Number {
        var bot = new GoBot(game, level);
        for (var i = 0; i < 4 * SIDE; ++i) {
            if (bot.step()) { return bot.choice(); }
        }
        Test.assertMessage(false, "Search did not yield a decision");
        return Action.PASS;
    }
}

(:test)
function testCaptureAndRescue(logger as Test.Logger) as Boolean {
    var capture = Fixtures.play([0, 1, 80]b);
    Test.assertEqual(9, BotFixture.scan(capture));
    Test.assertEqual(Stone.BLACK, capture.board.at(0));
    Test.assertEqual(Stone.EMPTY, capture.board.at(9));
    Test.assertEqual(0, capture.whitePrisoners);
    Test.assertEqual(Stone.WHITE, capture.turn);
    Test.assert(capture.record.equals([0, 1, 80]b));
    Test.assertEqual(9, BotFixture.scan(Fixtures.play([1, 0, 80]b)));
    return true;
}

(:test)
function testRescueByConnectingGroups(logger as Test.Logger) as Boolean {
    // Black 1 has one liberty. Joining 9 and 18 at 0 is the only rescue.
    var g = Fixtures.play([1, 2, 18, 40, 9, 10]b);
    Test.assertEqual(0, BotFixture.scan(g));
    Test.assertEqual(MoveStatus.OK, g.apply(0));
    Test.assertEqual(2, g.board.libertiesAt(1));
    return true;
}

(:test)
function testCaptureBeforeRescue(logger as Test.Logger) as Boolean {
    // White can extend at 10, but taking the corner at 9 comes first.
    var g = Fixtures.play([2, 1, 0]b);
    Test.assertEqual(9, BotFixture.scan(g));
    return true;
}

(:test)
function testRescueInsteadOfKoRecapture(logger as Test.Logger) as Boolean {
    var g = Fixtures.play([30, 31, 22, 23, 0, 41, 24, 33, 40, 49, 32]b);
    Test.assertEqual(MoveStatus.KO, g.board.probe(Stone.WHITE, 31, new MoveFacts()));
    Test.assertEqual(14, BotFixture.scan(g));
    Test.assertEqual(MoveStatus.OK, g.apply(14));
    Test.assert(g.board.libertiesAt(23) > 1);
    return true;
}

(:test)
function testTiedMovesAndPass(logger as Test.Logger) as Boolean {
    var g = Fixtures.play([40]b);
    var choice = BotFixture.scan(g);
    Test.assert(choice / SIDE >= 2 && choice / SIDE <= 6);
    Test.assert(choice % SIDE >= 2 && choice % SIDE <= 6);
    Test.assertEqual(MoveStatus.OK, g.apply(choice));
    Test.assertEqual(Action.PASS, BotFixture.scan(Fixtures.play([Action.PASS]b)));
    Test.assertEqual(Action.PASS, BotFixture.scan(Fixtures.play([40, 22, Action.PASS]b)));
    Test.assertEqual(9, BotFixture.scan(Fixtures.play([0, 1, Action.PASS]b)));
    Test.assertEqual(9, BotFixture.scan(Fixtures.play([1, 0, Action.PASS]b)));
    return true;
}

(:test)
function testReviewDeadCorner(logger as Test.Logger) as Boolean {
    var g = Fixtures.corner();
    Test.assert(GoBot.accepts(g));
    Test.assertEqual(Stone.WHITE, g.board.at(0));
    Test.assertEqual(Phase.MARK, g.phase);
    Test.assertEqual(MoveStatus.OK, g.apply(11));
    Test.assert(!GoBot.accepts(g)); // No partial acceptance of the corner group.
    Test.assertEqual(MoveStatus.OK, g.apply(Action.RESUME));
    Test.assertEqual(Stone.WHITE, g.turn);
    Test.assertEqual(Stone.WHITE, g.board.at(1));
    Test.assertEqual(Stone.WHITE, g.board.at(11));
    Test.assertEqual(0, g.dead[0]);
    return true;
}

(:test)
function testDisputeRescuableGroups(logger as Test.Logger) as Boolean {
    var open = Fixtures.play([40, Action.PASS, Action.PASS]b);
    Test.assert(GoBot.accepts(open));
    Test.assertEqual(MoveStatus.OK, open.apply(40));
    Test.assert(!GoBot.accepts(open));
    var extension = Fixtures.play([1, 0, Action.PASS, Action.PASS, 0]b);
    Test.assert(!GoBot.accepts(extension));
    // The corner cannot extend, but capturing Black at 2 would rescue it.
    var capture = Fixtures.play([2, 1, 80, 0, 10, 11, 18, Action.PASS, Action.PASS, 0]b);
    Test.assert(!GoBot.accepts(capture));
    Test.assertEqual(Stone.BLACK, capture.board.at(2));
    Test.assertEqual(Stone.WHITE, capture.board.at(0));
    return true;
}

(:test)
function testPreferLargerCapture(logger as Test.Logger) as Boolean {
    var g = Fixtures.play([0, 1, 79, 70, 80, 71, 40]b);
    // White can take one at 9 or two at 78.
    Test.assertEqual(78, BotFixture.choose(g, Difficulty.MEDIUM));
    Test.assertEqual(78, BotFixture.choose(g, Difficulty.HARD));
    Test.assertEqual(Stone.WHITE, g.turn);
    Test.assertEqual(Stone.BLACK, g.board.at(79));
    Test.assertEqual(MoveStatus.OK, g.apply(78));
    Test.assertEqual(2, g.whitePrisoners);
    return true;
}

(:test)
function testReadSnapback(logger as Test.Logger) as Boolean {
    var g = Fixtures.play([9, 0, 2, 3, 40, 10, 50, 11]b);
    // One-ply play takes White 0, but White can immediately take two back.
    Test.assertEqual(1, BotFixture.choose(g, Difficulty.MEDIUM));
    Test.assertEqual(18, BotFixture.choose(g, Difficulty.HARD));
    Test.assertEqual(MoveStatus.OK, g.apply(1));
    Test.assertEqual(1, g.blackPrisoners);
    Test.assertEqual(MoveStatus.OK, g.apply(0));
    Test.assertEqual(2, g.whitePrisoners);
    Test.assertEqual(Stone.EMPTY, g.board.at(1));
    Test.assertEqual(Stone.EMPTY, g.board.at(2));
    return true;
}

(:test)
function testAllLevelsRespectKoAndPass(logger as Test.Logger) as Boolean {
    var g = Fixtures.play([30, 31, 22, 23, 0, 41, 24, 33, 40, 49, 32]b);
    var passed = Fixtures.play([Action.PASS]b);
    for (var level = Difficulty.EASY; level <= Difficulty.HARD; ++level) {
        var p = BotFixture.choose(g, level);
        Test.assert(p != Action.PASS && p != 31);
        Test.assertEqual(MoveStatus.OK, g.board.probe(Stone.WHITE, p, new MoveFacts()));
        Test.assertEqual(Action.PASS, BotFixture.choose(passed, level));
    }
    Test.assertEqual(MoveStatus.KO, g.apply(31));
    return true;
}

(:test)
function testBuildEyeSpace(logger as Test.Logger) as Boolean {
    var g = Fixtures.play([1, 60, 10, 24]b);
    // Black can enclose the corner instead of chasing either open White stone.
    Test.assertEqual(9, BotFixture.choose(g, Difficulty.MEDIUM));
    Test.assertEqual(9, BotFixture.choose(g, Difficulty.HARD));
    Test.assertEqual(MoveStatus.OK, g.apply(9));
    Test.assertEqual(MoveStatus.SUICIDE, g.apply(0));
    return true;
}

(:test)
function testLosingHintDoesNotSuggestPassing(logger as Test.Logger) as Boolean {
    var g = Fixtures.play([Action.PASS, 40, 80, Action.PASS]b);
    Test.assertEqual(Stone.WHITE, g.leadingColor());
    Test.assertEqual(Stone.EMPTY, g.winner());
    var p = BotFixture.choose(g, Difficulty.HARD);
    Test.assert(p != Action.PASS);
    Test.assertEqual(MoveStatus.OK, g.apply(p));
    Test.assertEqual(Phase.PLAY, g.phase);
    return true;
}

(:test)
function testAcceptsEnclosedMultiLibertyDeadGroup(logger as Test.Logger) as Boolean {
    // White 0 has 2 liberties (1, 9) inside a 3-point pocket enclosed by healthy Black 2, 10, 18.
    var dead = Fixtures.play([2, 0, 10, 80, 18, Action.PASS, Action.PASS, 0]b);
    Test.assertEqual(2, dead.libertiesAt(0));
    Test.assert(GoBot.accepts(dead));

    // If Black 2 only has one external liberty (White at 3, 11), White 0 is not unconditionally dead.
    var risky = Fixtures.play([2, 0, 10, 3, 18, 11, Action.PASS, Action.PASS, 0]b);
    Test.assert(!GoBot.accepts(risky));
    return true;
}

(:test)
function testHardPrunesAgainstBestLine(logger as Test.Logger) as Boolean {
    // Black can capture 3 at 79 (~320, net ~120 after White takes {11,20}),
    // rescue 2 at 12 (~175, net ~75 after White takes 72), or rescue 1 at 73
    // (~95). Line 1 drops below line 2, yet line 0's net score still beats
    // line 2 so Hard must prune line 2 after 3 plies (27 steps).
    var g = Fixtures.play([
        53, 62, 61, 71, 70, 80,
        11, 2, 20, 10, 72, 19,
        40, 29, 49, 21, 41, 63
    ]b);
    var bot = new GoBot(g, Difficulty.HARD);
    var steps = 0;
    while (!bot.step()) {
        ++steps;
        Test.assert(steps < 4 * SIDE);
    }
    ++steps;
    Test.assertEqual(79, bot.choice());
    Test.assertEqual(3 * SIDE, steps);
    return true;
}

(:test)
function testHardPlaysOutDisputeWhenLeading(logger as Test.Logger) as Boolean {
    // White leads by komi; after a dispute (passes == 2), Hard plays instead of passing.
    var g = Fixtures.play([40, 41, Action.PASS, Action.PASS, 40, Action.RESUME]b);
    Test.assertEqual(Stone.WHITE, g.leadingColor());
    Test.assertEqual(2, g.passes);
    var p = BotFixture.choose(g, Difficulty.HARD);
    Test.assert(p != Action.PASS);
    return true;
}

(:test)
function testHintClassificationAndText(logger as Test.Logger) as Boolean {
    Test.assertEqual(HintReason.PASS, (new HintNotice(null, HintReason.PASS, 0)).reason());
    Test.assertEqual("No clear gain. Hold UP, then pick Pass.",
                     Notice.hintText(new HintNotice(null, HintReason.PASS, 0)));

    var f = new MoveFacts();
    f.liberties = 4;
    Test.assertEqual(HintReason.LIBERTIES, HintNotice.classify(f));
    Test.assertEqual("This move gives your group 4 liberties.",
                     Notice.hintText(new HintNotice(40, HintNotice.classify(f), f.liberties)));

    f.friendlyGroups = 2;
    Test.assertEqual(HintReason.CONNECT, HintNotice.classify(f));
    Test.assertEqual("Join your groups to share liberties.",
                     Notice.hintText(new HintNotice(40, HintNotice.classify(f), f.liberties)));

    f.reinforces = true;
    f.liberties = 2;
    Test.assertEqual(HintReason.CONNECT, HintNotice.classify(f));
    f.liberties = 3;
    Test.assertEqual(HintReason.REINFORCE, HintNotice.classify(f));
    Test.assertEqual("Give a group more than two liberties.",
                     Notice.hintText(new HintNotice(40, HintNotice.classify(f), f.liberties)));

    f.pockets = 1;
    f.liberties = 2;
    Test.assertEqual(HintReason.CONNECT, HintNotice.classify(f));
    f.liberties = 3;
    Test.assertEqual(HintReason.POCKET, HintNotice.classify(f));
    Test.assertEqual("Surround an empty point for eye space.",
                     Notice.hintText(new HintNotice(40, HintNotice.classify(f), f.liberties)));

    f.threats = 1;
    Test.assertEqual(HintReason.ATARI, HintNotice.classify(f));
    Test.assertEqual("Atari: leave a group just one liberty.",
                     Notice.hintText(new HintNotice(40, HintNotice.classify(f), f.liberties)));

    f.threats = 2;
    Test.assertEqual(HintReason.MULTI_ATARI, HintNotice.classify(f));
    Test.assertEqual("Leave groups with one liberty each.",
                     Notice.hintText(new HintNotice(40, HintNotice.classify(f), f.liberties)));

    f.rescues = 1;
    Test.assertEqual(HintReason.RESCUE, HintNotice.classify(f));
    Test.assertEqual("Save a group with just one liberty.",
                     Notice.hintText(new HintNotice(40, HintNotice.classify(f), f.liberties)));

    f.captures = 1;
    Test.assertEqual(HintReason.CAPTURE, HintNotice.classify(f));
    Test.assertEqual("Take a group's last liberty to capture.",
                     Notice.hintText(new HintNotice(40, HintNotice.classify(f), f.liberties)));
    return true;
}
