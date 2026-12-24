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
        return PASS;
    }
}

(:test)
function testCaptureAndRescue(logger as Test.Logger) as Boolean {
    var capture = Fixtures.play([0, 1, 80]b);
    Test.assertEqual(9, BotFixture.scan(capture));
    Test.assertEqual(BLACK, capture.board.at(0));
    Test.assertEqual(EMPTY, capture.board.at(9));
    Test.assertEqual(0, capture.whitePrisoners);
    Test.assertEqual(WHITE, capture.turn);
    Test.assert(capture.record.equals([0, 1, 80]b));
    Test.assertEqual(9, BotFixture.scan(Fixtures.play([1, 0, 80]b)));
    return true;
}

(:test)
function testRescueByConnectingGroups(logger as Test.Logger) as Boolean {
    // Black 1 has one liberty. Joining 9 and 18 at 0 is the only rescue.
    var g = Fixtures.play([1, 2, 18, 40, 9, 10]b);
    Test.assertEqual(0, BotFixture.scan(g));
    Test.assertEqual(OK, g.apply(0));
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
    Test.assertEqual(KO, g.board.probe(WHITE, 31, new MoveFacts()));
    Test.assertEqual(14, BotFixture.scan(g));
    Test.assertEqual(OK, g.apply(14));
    Test.assert(g.board.libertiesAt(23) > 1);
    return true;
}

(:test)
function testTiedMovesAndPass(logger as Test.Logger) as Boolean {
    var g = Fixtures.play([40]b);
    var choice = BotFixture.scan(g);
    Test.assert(choice / SIDE >= 2 && choice / SIDE <= 6);
    Test.assert(choice % SIDE >= 2 && choice % SIDE <= 6);
    Test.assertEqual(OK, g.apply(choice));
    Test.assertEqual(PASS, BotFixture.scan(Fixtures.play([PASS]b)));
    Test.assertEqual(PASS, BotFixture.scan(Fixtures.play([40, 22, PASS]b)));
    Test.assertEqual(9, BotFixture.scan(Fixtures.play([0, 1, PASS]b)));
    Test.assertEqual(9, BotFixture.scan(Fixtures.play([1, 0, PASS]b)));
    return true;
}

(:test)
function testReviewDeadCorner(logger as Test.Logger) as Boolean {
    var g = Fixtures.corner();
    Test.assert(GoBot.accepts(g));
    Test.assertEqual(WHITE, g.board.at(0));
    Test.assertEqual(MARK, g.phase);
    Test.assertEqual(OK, g.apply(11));
    Test.assert(!GoBot.accepts(g)); // No partial acceptance of the corner group.
    Test.assertEqual(OK, g.apply(RESUME));
    Test.assertEqual(WHITE, g.turn);
    Test.assertEqual(WHITE, g.board.at(1));
    Test.assertEqual(WHITE, g.board.at(11));
    Test.assertEqual(0, g.dead[0]);
    return true;
}

(:test)
function testDisputeRescuableGroups(logger as Test.Logger) as Boolean {
    var open = Fixtures.play([40, PASS, PASS]b);
    Test.assert(GoBot.accepts(open));
    Test.assertEqual(OK, open.apply(40));
    Test.assert(!GoBot.accepts(open));
    var extension = Fixtures.play([1, 0, PASS, PASS, 0]b);
    Test.assert(!GoBot.accepts(extension));
    // The corner cannot extend, but capturing Black at 2 would rescue it.
    var capture = Fixtures.play([2, 1, 80, 0, 10, 11, 18, PASS, PASS, 0]b);
    Test.assert(!GoBot.accepts(capture));
    Test.assertEqual(BLACK, capture.board.at(2));
    Test.assertEqual(WHITE, capture.board.at(0));
    return true;
}

(:test)
function testPreferLargerCapture(logger as Test.Logger) as Boolean {
    var g = Fixtures.play([0, 1, 79, 70, 80, 71, 40]b);
    // White can take one at 9 or two at 78.
    Test.assertEqual(78, BotFixture.choose(g, Difficulty.MEDIUM));
    Test.assertEqual(78, BotFixture.choose(g, Difficulty.HARD));
    Test.assertEqual(WHITE, g.turn);
    Test.assertEqual(BLACK, g.board.at(79));
    Test.assertEqual(OK, g.apply(78));
    Test.assertEqual(2, g.whitePrisoners);
    return true;
}

(:test)
function testReadSnapback(logger as Test.Logger) as Boolean {
    var g = Fixtures.play([9, 0, 2, 3, 40, 10, 50, 11]b);
    // One-ply play takes White 0, but White can immediately take two back.
    Test.assertEqual(1, BotFixture.choose(g, Difficulty.MEDIUM));
    Test.assertEqual(18, BotFixture.choose(g, Difficulty.HARD));
    Test.assertEqual(OK, g.apply(1));
    Test.assertEqual(1, g.blackPrisoners);
    Test.assertEqual(OK, g.apply(0));
    Test.assertEqual(2, g.whitePrisoners);
    Test.assertEqual(EMPTY, g.board.at(1));
    Test.assertEqual(EMPTY, g.board.at(2));
    return true;
}

(:test)
function testAllLevelsRespectKoAndPass(logger as Test.Logger) as Boolean {
    var g = Fixtures.play([30, 31, 22, 23, 0, 41, 24, 33, 40, 49, 32]b);
    var passed = Fixtures.play([PASS]b);
    for (var level = Difficulty.EASY; level <= Difficulty.HARD; ++level) {
        var p = BotFixture.choose(g, level);
        Test.assert(p != PASS && p != 31);
        Test.assertEqual(OK, g.board.probe(WHITE, p, new MoveFacts()));
        Test.assertEqual(PASS, BotFixture.choose(passed, level));
    }
    Test.assertEqual(KO, g.apply(31));
    return true;
}

(:test)
function testBuildEyeSpace(logger as Test.Logger) as Boolean {
    var g = Fixtures.play([1, 60, 10, 24]b);
    // Black can enclose the corner instead of chasing either open White stone.
    Test.assertEqual(9, BotFixture.choose(g, Difficulty.MEDIUM));
    Test.assertEqual(9, BotFixture.choose(g, Difficulty.HARD));
    Test.assertEqual(OK, g.apply(9));
    Test.assertEqual(SUICIDE, g.apply(0));
    return true;
}

(:test)
function testLosingHintDoesNotSuggestPassing(logger as Test.Logger) as Boolean {
    var g = Fixtures.play([PASS, 40, 80, PASS]b);
    Test.assertEqual(WHITE, g.leadingColor());
    Test.assertEqual(EMPTY, g.winner());
    var p = BotFixture.choose(g, Difficulty.HARD);
    Test.assert(p != PASS);
    Test.assertEqual(OK, g.apply(p));
    Test.assertEqual(PLAY, g.phase);
    return true;
}
