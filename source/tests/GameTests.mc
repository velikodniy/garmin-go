import Toybox.Lang;
import Toybox.Test;

(:test)
module Fixtures {
    function play(actions as ByteArray) as GoGame {
        var game = new GoGame();
        for (var i = 0; i < actions.size(); ++i) {
            Test.assertEqualMessage(MoveStatus.OK, game.apply(actions[i]), "Action " + i);
        }
        return game;
    }

    function restore(actions as ByteArray) as GoGame? {
        var replay = new GameReplay(actions);
        while (!replay.step()) {
            Test.assert(replay.result == null);
        }
        return replay.result;
    }

    function tripleKo(blackCreated as Boolean) as GoGame {
        // Top left, reversed top right, then bottom left. White plays last.
        var actions = [1, 10, 9, 2, 19, 20, 40, 12, 15, 6, 7, 14, 25, 24,
                       17, 64, 55, 56, 63, 74, 73, 66]b;
        if (blackCreated) { actions.addAll([41, Action.PASS]b); }
        actions.addAll([11, 16, 65, 10, 15]b);
        return play(actions);
    }

    function corner() as GoGame {
        return play([2, 1, 3, 0, 10, 11, 18, Action.PASS, Action.PASS, 0]b);
    }
}

(:test)
function testDisputeAndFourPasses(logger as Test.Logger) as Boolean {
    var g = Fixtures.play([Action.PASS, Action.PASS]b);
    Test.assertEqual(Phase.MARK, g.phase);
    Test.assertEqual(MoveStatus.NO_STONE, g.apply(0));
    Test.assertEqual(MoveStatus.NOT_ALLOWED, g.apply(Action.PASS));
    Test.assertEqual(2, g.record.size());
    Test.assertEqual(MoveStatus.OK, g.apply(Action.RESUME));
    Test.assertEqual(Stone.BLACK, g.turn);
    Test.assertEqual(2, g.passes);
    Test.assertEqual(MoveStatus.OK, g.apply(40));
    Test.assertEqual(0, g.passes);
    Test.assertEqual(MoveStatus.OK, g.apply(Action.PASS));
    Test.assertEqual(MoveStatus.OK, g.apply(Action.PASS));
    Test.assertEqual(MoveStatus.OK, g.apply(40));
    Test.assertEqual(MoveStatus.OK, g.apply(Action.RESUME));
    Test.assertEqual(0, g.dead[40]);
    Test.assertEqual(Stone.WHITE, g.turn);
    Test.assertEqual(MoveStatus.OK, g.apply(Action.PASS));
    Test.assertEqual(Phase.PLAY, g.phase);
    Test.assertEqual(3, g.passes);
    Test.assertEqual(MoveStatus.OK, g.apply(Action.PASS));
    Test.assertEqual(Phase.RESULT, g.phase);
    Test.assertEqual(1, (g.area as Area).blackStones);
    Test.assertEqual(4, g.blackPrisoners);
    Test.assertEqual(3, g.whitePrisoners);
    Test.assertEqual(MoveStatus.NOT_ALLOWED, g.apply(0));
    return true;
}

(:test)
function testWhitePassesLast(logger as Test.Logger) as Boolean {
    var g = Fixtures.play([40, Action.PASS, Action.PASS, Action.AGREE]b);
    Test.assertEqual(2, g.blackPrisoners);
    Test.assertEqual(1, g.whitePrisoners);
    Test.assertEqual(4, g.record.size());
    Test.assertEqual(162, g.black2);
    Test.assertEqual(15, g.white2);
    var empty = Fixtures.play([Action.PASS, Action.PASS, Action.AGREE]b);
    Test.assertEqual(1, empty.blackPrisoners);
    Test.assertEqual(1, empty.whitePrisoners);
    Test.assertEqual(81, (empty.area as Area).neutral());
    Test.assertEqual(0, empty.black2);
    Test.assertEqual(15, empty.white2);
    return true;
}

(:test)
function testAreaWithNeutralColumn(logger as Test.Logger) as Boolean {
    var g = new GoGame();
    for (var row = 0; row < SIDE; ++row) {
        Test.assertEqual(MoveStatus.OK, g.apply(row * SIDE + 5));
        Test.assertEqual(MoveStatus.OK, g.apply(row * SIDE + 7));
    }
    Test.assertEqual(MoveStatus.OK, g.apply(Action.PASS));
    Test.assertEqual(MoveStatus.OK, g.apply(Action.PASS));
    Test.assertEqual(MoveStatus.OK, g.apply(Action.AGREE));
    var area = g.area as Area;
    Test.assertEqual(9, area.blackStones);
    Test.assertEqual(9, area.whiteStones);
    Test.assertEqual(45, area.blackTerritory);
    Test.assertEqual(9, area.whiteTerritory);
    Test.assertEqual(9, area.neutral());
    Test.assertEqual(108, g.black2);
    Test.assertEqual(51, g.white2);
    return true;
}

(:test)
function testMarkWholeGroup(logger as Test.Logger) as Boolean {
    var g = Fixtures.corner();
    Test.assertEqual(1, g.dead[0]);
    Test.assertEqual(1, g.dead[1]);
    Test.assertEqual(0, g.dead[11]);
    Test.assertEqual(MoveStatus.OK, g.apply(1));
    Test.assertEqual(0, g.dead[0]);
    Test.assertEqual(0, g.dead[1]);
    Test.assertEqual(MoveStatus.OK, g.apply(0));
    Test.assertEqual(MoveStatus.OK, g.apply(Action.AGREE));
    var area = g.area as Area;
    Test.assertEqual(4, area.blackStones);
    Test.assertEqual(3, area.blackTerritory);
    Test.assertEqual(1, area.whiteStones);
    Test.assertEqual(0, area.whiteTerritory);
    Test.assertEqual(2, area.whiteRemoved);
    Test.assertEqual(4, g.blackPrisoners);
    Test.assertEqual(14, g.black2);
    Test.assertEqual(17, g.white2);
    return true;
}

(:test)
function testReplayPendingReplyAndKo(logger as Test.Logger) as Boolean {
    var pending = Fixtures.restore([40]b) as GoGame;
    Test.assertEqual(Stone.WHITE, pending.turn);
    Test.assertEqual(Phase.PLAY, pending.phase);
    Test.assertEqual(40, pending.last);
    Test.assertEqual(Stone.BLACK, pending.board.at(40));
    var cycle = Fixtures.tripleKo(false);
    var restored = Fixtures.restore(cycle.record) as GoGame;
    Test.assertEqual(MoveStatus.SUPERKO, restored.apply(64));
    Test.assert(restored.record.equals(cycle.record));
    return true;
}

(:test)
function testReplayAgreementAndDispute(logger as Test.Logger) as Boolean {
    var original = Fixtures.corner();
    var marking = Fixtures.restore(original.record) as GoGame;
    Test.assertEqual(Phase.MARK, marking.phase);
    Test.assertEqual(1, marking.dead[0]);
    Test.assertEqual(1, marking.dead[1]);
    Test.assertEqual(0, marking.dead[11]);
    Test.assertEqual(MoveStatus.OK, marking.apply(1));
    Test.assertEqual(0, marking.dead[0]);
    Test.assertEqual(0, marking.dead[1]);
    Test.assertEqual(MoveStatus.OK, marking.apply(Action.RESUME));
    var dispute = Fixtures.restore(marking.record) as GoGame;
    Test.assertEqual(Phase.PLAY, dispute.phase);
    Test.assertEqual(Stone.WHITE, dispute.turn);
    Test.assertEqual(2, dispute.passes);
    Test.assertEqual(1, dispute.blackPrisoners);
    Test.assertEqual(1, dispute.whitePrisoners);
    Test.assertEqual(Stone.WHITE, dispute.board.at(0));
    Test.assertEqual(MoveStatus.OK, original.apply(Action.AGREE));
    var result = Fixtures.restore(original.record) as GoGame;
    Test.assertEqual(Phase.RESULT, result.phase);
    Test.assertEqual(14, result.black2);
    Test.assertEqual(17, result.white2);
    Test.assertEqual(4, result.blackPrisoners);
    Test.assertEqual(1, result.whitePrisoners);
    Test.assertEqual(3, (result.area as Area).blackTerritory);
    Test.assert(result.record.equals(original.record));
    return true;
}

(:test)
function testReplayShippedV1Record(logger as Test.Logger) as Boolean {
    // game.v1 bytes: 81 pass, 82 resume, 83 agree. Do not use current constants.
    var g = Fixtures.restore([40, 41, 81, 81, 40, 82, 0, 39, 81, 81, 83]b) as GoGame;
    Test.assertEqual(Phase.RESULT, g.phase);
    Test.assertEqual(0, g.dead[40]);
    Test.assertEqual(4, g.black2);
    Test.assertEqual(19, g.white2);
    return true;
}

(:test)
function testInvalidRecords(logger as Test.Logger) as Boolean {
    Test.assertEqual(Stone.BLACK, (Fixtures.restore([]b) as GoGame).turn);
    Test.assert(Fixtures.restore([40, 40]b) == null);
    Test.assert(Fixtures.restore([Action.RESUME]b) == null);
    Test.assert(Fixtures.restore([40, 255]b) == null);
    Test.assert(Fixtures.restore([Action.PASS, Action.PASS, Action.AGREE, 0]b) == null);
    Test.assert(Fixtures.restore([Action.PASS, Action.PASS, 40, 40]b) == null);
    Test.assert(Fixtures.restore([40, 0, Action.PASS, Action.PASS, 0, 0, 1, 1]b) == null);
    return true;
}

(:test)
function testLongMarkRunYields(logger as Test.Logger) as Boolean {
    var actions = [0, 80, Action.PASS, Action.PASS]b;
    actions.addAll(new [3073]b);
    var replay = new GameReplay(actions);
    // The opening uses one step. Even one distinct mark must not let the
    // whole remaining record run synchronously in the next step.
    Test.assert(!replay.step());
    Test.assert(!replay.step());
    Test.assert(replay.result == null);
    while (!replay.step()) { Test.assert(replay.result == null); }
    var g = replay.result as GoGame;
    Test.assertEqual(Phase.MARK, g.phase);
    Test.assertEqual(1, g.dead[0]);
    Test.assert(g.record.equals(actions));
    return true;
}

(:test)
function testMarkRunsSeparatedByPlay(logger as Test.Logger) as Boolean {
    var actions = [0, 80, Action.PASS, Action.PASS]b;
    actions.addAll(new [1025]b);
    actions.addAll([Action.RESUME, 1, 79, Action.PASS, Action.PASS, 80, Action.AGREE]b);
    var g = Fixtures.restore(actions) as GoGame;
    Test.assertEqual(Phase.RESULT, g.phase);
    Test.assertEqual(0, g.dead[0]);
    Test.assertEqual(1, g.dead[79]);
    Test.assertEqual(1, g.dead[80]);
    Test.assertEqual(162, g.black2);
    Test.assertEqual(15, g.white2);
    Test.assert(g.record.equals(actions));
    return true;
}

(:test)
function testBatchedMarkReplay(logger as Test.Logger) as Boolean {
    var actions = [0, 80, 1, Action.PASS, Action.PASS]b;
    actions.addAll(new [1024]b);
    actions.addAll([80, 0, 1, 80, 0]b);
    var g = Fixtures.restore(actions) as GoGame;
    Test.assertEqual(Phase.MARK, g.phase);
    Test.assertEqual(1, g.dead[0]);
    Test.assertEqual(1, g.dead[1]);
    Test.assertEqual(0, g.dead[80]);
    Test.assert(g.record.equals(actions));
    Test.assertEqual(MoveStatus.OK, g.apply(Action.RESUME));
    Test.assertEqual(1034, actions.size());
    Test.assertEqual(0, g.dead[0]);
    Test.assertEqual(Stone.WHITE, g.turn);
    return true;
}

(:test)
function testHalfPointVictories(logger as Test.Logger) as Boolean {
    // Two walls leave one neutral column. Taking seven or eight points
    // there puts Black just below or just above White's 7.5 komi.
    for (var taken = 7; taken <= 8; ++taken) {
        var g = new GoGame();
        for (var r = 0; r < SIDE; ++r) {
            Test.assertEqual(MoveStatus.OK, g.apply(r * SIDE + 3));
            Test.assertEqual(MoveStatus.OK, g.apply(r * SIDE + 5));
        }
        for (var i = 0; i < taken; ++i) {
            Test.assertEqual(MoveStatus.OK, g.apply(i * SIDE + 4));
            Test.assertEqual(MoveStatus.OK, g.apply(i * SIDE + 6));
        }
        Test.assertEqual(MoveStatus.OK, g.apply(Action.PASS));
        Test.assertEqual(Stone.EMPTY, g.winner());
        Test.assertEqual(MoveStatus.OK, g.apply(Action.PASS));
        Test.assertEqual(Stone.EMPTY, g.winner());
        Test.assertEqual(MoveStatus.OK, g.apply(Action.AGREE));
        Test.assertEqual(taken == 7 ? Stone.WHITE : Stone.BLACK, g.winner());
        Test.assertEqual(1, g.margin2());
        var restored = Fixtures.restore(g.record) as GoGame;
        Test.assertEqual(g.winner(), restored.winner());
        Test.assertEqual(1, restored.margin2());
    }
    return true;
}

(:test)
function testSharedLibertyAndEyes(logger as Test.Logger) as Boolean {
    var g = new GoGame();
    for (var p = 1; p < 40; ++p) {
        Test.assertEqual(MoveStatus.OK, g.apply(p));
        Test.assertEqual(MoveStatus.OK, g.apply(80 - p));
    }
    Test.assertEqual(MoveStatus.OK, g.apply(Action.PASS));
    Test.assertEqual(MoveStatus.OK, g.apply(Action.PASS));
    Test.assertEqual(MoveStatus.OK, g.apply(Action.AGREE));
    var area = g.area as Area;
    Test.assertEqual(1, area.neutral());
    Test.assertEqual(1, area.blackTerritory);
    Test.assertEqual(1, area.whiteTerritory);
    Test.assertEqual(80, g.black2);
    Test.assertEqual(95, g.white2);
    Test.assertEqual(Stone.WHITE, g.winner());
    Test.assertEqual(15, g.margin2());
    return true;
}

(:test)
function testMarkCompactionInRecord(logger as Test.Logger) as Boolean {
    var g = Fixtures.corner();
    // corner() ends with mark 0 on group {0, 1}.
    var baseLen = g.record.size() - 1;
    Test.assertEqual(MoveStatus.OK, g.apply(1));
    Test.assertEqual(baseLen, g.record.size());
    Test.assert(!g.isDead(0));
    Test.assertEqual(MoveStatus.OK, g.apply(0));
    Test.assertEqual(MoveStatus.OK, g.apply(11));
    Test.assertEqual(baseLen + 2, g.record.size());
    Test.assertEqual(MoveStatus.OK, g.apply(1));
    Test.assertEqual(baseLen + 1, g.record.size());
    Test.assert(!g.isDead(0));
    Test.assert(g.isDead(11));
    var restored = Fixtures.restore(g.record) as GoGame;
    Test.assert(!restored.isDead(0));
    Test.assert(restored.isDead(11));
    return true;
}
