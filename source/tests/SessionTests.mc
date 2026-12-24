import Toybox.Application.Storage;
import Toybox.Lang;
import Toybox.Test;
import Toybox.WatchUi;

(:test)
module SessionFixture {
    const SLOT = "test.session";

    function open(actions as ByteArray) as GameSession {
        Storage.setValue(SLOT, actions);
        var session = new GameSession(SLOT);
        session.show();
        return session;
    }

    function finishHint(session as GameSession) as HintNotice {
        for (var i = 0; i < 4 * SIDE && session.interactionMode() == BoardMode.FINDING_HINT; ++i) {
            session.onTick();
        }
        var notice = session.notice;
        Test.assert(notice != null && notice.kind == Notice.HINT && notice.hint != null);
        return (notice as Notice).hint as HintNotice;
    }

    function close(session as GameSession) as Void {
        session.hide();
        Storage.deleteValue(SLOT);
    }
}

(:test)
function testInterruptedWhiteReply(logger as Test.Logger) as Boolean {
    var pending = [0, 1, 80]b;
    var session = SessionFixture.open(pending);
    try {
        session.onRestore();
        Test.assertEqual(Stone.WHITE, session.game.turn);
        session.aim(40);
        Test.assert(!session.aiming);
        session.onTick();
        session.hide();
        for (var i = 0; i < SIDE; ++i) { session.onTick(); }
        Test.assert(session.game.record.equals(pending));

        session.show();
        for (var j = 0; j < SIDE; ++j) { session.onTick(); }
        session.aim(40);
        Test.assert(session.aiming);
        Test.assertEqual(Stone.EMPTY, session.game.board.at(0));
        Test.assertEqual(1, session.game.whitePrisoners);
        var saved = Storage.getValue(SessionFixture.SLOT) as ByteArray;
        Test.assert(saved.equals([0, 1, 80, 9]b));
    } finally {
        SessionFixture.close(session);
    }
    return true;
}

(:test)
function testInvalidMarkAfterRestorePause(logger as Test.Logger) as Boolean {
    var actions = [0, 80, Action.PASS, Action.PASS]b;
    actions.addAll(new [1025]b);
    actions.addAll([1, 1]b); // An even number of selections cannot mask an empty point.
    var session = SessionFixture.open(actions);
    try {
        session.onRestore();
        session.hide();
        session.onRestore();
        Test.assertEqual(BoardMode.RESTORING, session.interactionMode());
        session.aim(40);
        Test.assert(!session.aiming);
        Test.assertEqual(Stone.EMPTY, session.game.board.at(0));
        session.show();
        for (var i = 0; i < 10 && session.interactionMode() == BoardMode.RESTORING; ++i) { session.onRestore(); }
        Test.assert(session.notice != null);
        Test.assertEqual(Notice.INVALID_SAVE, (session.notice as Notice).kind);
        Test.assert(Storage.getValue(SessionFixture.SLOT) == null);
        Test.assertEqual(0, session.game.record.size());
        (new BoardInput(session)).handleKey(WatchUi.KEY_ESC);
        session.aim(40);
        Test.assert(session.aiming);
    } finally {
        SessionFixture.close(session);
    }
    return true;
}

(:test)
function testReopenScoredSession(logger as Test.Logger) as Boolean {
    var session = SessionFixture.open([40, Action.PASS, Action.PASS, Action.AGREE]b);
    try {
        for (var i = 0; i < 10 && session.interactionMode() == BoardMode.RESTORING; ++i) { session.onRestore(); }
        Test.assertEqual(Phase.RESULT, session.game.phase);
        Test.assertEqual(162, session.game.black2);
        Test.assertEqual(15, session.game.white2);
        Test.assertEqual(2, session.game.blackPrisoners);
        session.aim(41);
        Test.assert(!session.aiming);
    } finally {
        SessionFixture.close(session);
    }
    return true;
}

(:test)
function testLevelSurvivesResetAndRelaunch(logger as Test.Logger) as Boolean {
    var key = SessionFixture.SLOT + ".difficulty";
    Storage.setValue(key, 99);
    var session = SessionFixture.open([40, 22]b);
    try {
        session.onRestore();
        Test.assertEqual(Difficulty.EASY, session.difficulty);
        session.setDifficulty(Difficulty.HARD);
        var reopened = new GameSession(SessionFixture.SLOT);
        Test.assertEqual(Difficulty.HARD, reopened.difficulty);
        Test.assert((Storage.getValue(SessionFixture.SLOT) as ByteArray).equals([40, 22]b));
        session.newGame();
        Test.assertEqual(Difficulty.HARD, session.difficulty);
        session.setDifficulty(Difficulty.MEDIUM);
        Test.assertEqual(Difficulty.MEDIUM, (new GameSession(SessionFixture.SLOT)).difficulty);
    } finally {
        Storage.deleteValue(key);
        SessionFixture.close(session);
    }
    return true;
}

(:test)
function testHintAimsButNeverPlays(logger as Test.Logger) as Boolean {
    var original = [1, 0]b;
    var session = SessionFixture.open(original);
    var input = new BoardInput(session);
    try {
        session.onRestore();
        session.requestHint();
        session.onTick();
        input.handleKey(WatchUi.KEY_ESC);
        Test.assert(!session.aiming);
        session.requestHint();
        input.handleKey(WatchUi.KEY_ENTER);
        session.hide();
        session.onTick();
        session.show();
        var hint = SessionFixture.finishHint(session);
        Test.assertEqual("Take a group's last liberty to capture.", Notice.hintText(hint));
        input.handleKey(WatchUi.KEY_ENTER);
        Test.assert(session.aiming);
        Test.assertEqual(9, session.cursor);
        Test.assertEqual(Stone.BLACK, session.game.turn);
        Test.assert(session.game.record.equals(original));
        Test.assert((Storage.getValue(SessionFixture.SLOT) as ByteArray).equals(original));
        input.handleKey(WatchUi.KEY_ENTER);
        Test.assertEqual(Stone.WHITE, session.game.turn);
        Test.assertEqual(1, session.game.blackPrisoners);
    } finally {
        SessionFixture.close(session);
    }
    return true;
}

(:test)
function testHintWhileAiming(logger as Test.Logger) as Boolean {
    // Hard avoids the snapback at 1 and suggests 18 instead.
    var original = [9, 0, 2, 3, 40, 10, 50, 11]b;
    var session = SessionFixture.open(original);
    var input = new BoardInput(session);
    try {
        while (session.interactionMode() == BoardMode.RESTORING) { session.onRestore(); }
        session.aim(30);
        session.requestHint();
        session.onTick();
        input.handleKey(WatchUi.KEY_ESC);
        session.onTick();
        Test.assertEqual(BoardMode.READY, session.interactionMode());
        Test.assert(session.aiming);
        Test.assertEqual(30, session.cursor);

        session.requestHint();
        SessionFixture.finishHint(session);
        session.hide();
        session.show();
        input.handleKey(WatchUi.KEY_ESC);
        Test.assertEqual(BoardMode.READY, session.interactionMode());
        Test.assert(session.aiming);
        Test.assertEqual(30, session.cursor);

        session.requestHint();
        SessionFixture.finishHint(session);
        input.handleKey(WatchUi.KEY_ENTER);
        Test.assertEqual(BoardMode.READY, session.interactionMode());
        Test.assert(session.aiming);
        Test.assertEqual(18, session.cursor);
        Test.assertEqual(Stone.BLACK, session.game.turn);
        Test.assert(session.game.record.equals(original));
        Test.assert((Storage.getValue(SessionFixture.SLOT) as ByteArray).equals(original));
    } finally {
        SessionFixture.close(session);
    }
    return true;
}

(:test)
function testPassHintDoesNotEndPlay(logger as Test.Logger) as Boolean {
    var original = [40, Action.PASS]b;
    var session = SessionFixture.open(original);
    var input = new BoardInput(session);
    try {
        session.onRestore();
        session.requestHint();
        var hint = SessionFixture.finishHint(session);
        Test.assert(hint.target() == null);
        Test.assertEqual("No clear gain. Hold UP, then pick Pass.", Notice.hintText(hint));
        input.handleKey(WatchUi.KEY_ENTER);
        Test.assert(!session.aiming);
        Test.assertEqual(BoardMode.READY, session.interactionMode());

        session.aim(0);
        session.requestHint();
        SessionFixture.finishHint(session);
        input.handleKey(WatchUi.KEY_ENTER);
        Test.assertEqual(BoardMode.READY, session.interactionMode());
        Test.assert(session.aiming);
        Test.assertEqual(0, session.cursor);
        session.requestHint();
        SessionFixture.finishHint(session);
        input.handleKey(WatchUi.KEY_ESC);
        Test.assertEqual(BoardMode.READY, session.interactionMode());
        Test.assert(session.aiming);
        Test.assertEqual(0, session.cursor);
        Test.assertEqual(Stone.BLACK, session.game.turn);
        Test.assert(session.game.record.equals(original));
        Test.assert((Storage.getValue(SessionFixture.SLOT) as ByteArray).equals(original));
        Test.assertEqual(1, session.game.passes);
        Test.assertEqual(Phase.PLAY, session.game.phase);
    } finally {
        SessionFixture.close(session);
    }
    return true;
}

(:test)
function testDisputedEnding(logger as Test.Logger) as Boolean {
    var session = SessionFixture.open([40, Action.PASS, Action.PASS, 40]b);
    try {
        session.onRestore();
        session.onRestore();
        session.submit(Action.AGREE);
        Test.assert(session.notice != null);
        Test.assertEqual(Notice.DISPUTE, (session.notice as Notice).kind);
        Test.assertEqual(0, session.game.dead[40]);
        Test.assertEqual(Action.RESUME, session.game.record[4]);
        for (var i = 0; i < SIDE; ++i) { session.onTick(); }
        Test.assertEqual(2, session.game.passes);
        (new BoardInput(session)).handleKey(WatchUi.KEY_ENTER);
        for (var j = 0; j < SIDE; ++j) { session.onTick(); }
        Test.assertEqual(3, session.game.passes);
        Test.assertEqual(Stone.EMPTY, session.game.winner());
        session.submit(Action.PASS);
        Test.assertEqual(Phase.RESULT, session.game.phase);
        Test.assertEqual(Stone.BLACK, session.game.winner());
        Test.assertEqual(147, session.game.margin2());
        Test.assertEqual(3, session.game.blackPrisoners);
        Test.assertEqual(2, session.game.whitePrisoners);
    } finally {
        SessionFixture.close(session);
    }
    return true;
}

(:test)
function testCorruptNonByteArraySaveCleared(logger as Test.Logger) as Boolean {
    Storage.setValue(SessionFixture.SLOT, "corrupt");
    var session = new GameSession(SessionFixture.SLOT);
    try {
        Test.assert(session.notice != null);
        Test.assertEqual(Notice.INVALID_SAVE, (session.notice as Notice).kind);
        Test.assert(Storage.getValue(SessionFixture.SLOT) == null);
        var reopened = new GameSession(SessionFixture.SLOT);
        Test.assert(reopened.notice == null);
        Test.assertEqual(BoardMode.READY, reopened.interactionMode());
    } finally {
        SessionFixture.close(session);
    }
    return true;
}

(:test)
function testUnhandledKeysPassThroughAndNewGameResetsAsync(logger as Test.Logger) as Boolean {
    var session = SessionFixture.open([40, 41]b);
    var input = new BoardInput(session);
    try {
        // Restoring state passes unhandled keys through.
        Test.assert(!input.handleKey(WatchUi.KEY_LIGHT));
        session.onRestore();
        Test.assertEqual(BoardMode.READY, session.interactionMode());
        Test.assert(!input.handleKey(WatchUi.KEY_LIGHT));

        // Hint search passes unhandled keys through and newGame cancels it cleanly.
        session.requestHint();
        Test.assertEqual(BoardMode.FINDING_HINT, session.interactionMode());
        Test.assert(!input.handleKey(WatchUi.KEY_ENTER));
        Test.assert(!input.handleKey(WatchUi.KEY_LIGHT));
        session.newGame();
        Test.assertEqual(BoardMode.READY, session.interactionMode());

        // Notice state passes unhandled keys through.
        session.submit(40);
        session.onTick(); // starts/advances White
        session.newGame();
        session.submit(Action.RESUME); // illegal in PLAY -> STATUS notice
        Test.assert(session.notice != null);
        Test.assert(!input.handleKey(WatchUi.KEY_LIGHT));
        Test.assert(input.handleKey(WatchUi.KEY_ESC));
        Test.assert(session.notice == null);
    } finally {
        SessionFixture.close(session);
    }
    return true;
}
