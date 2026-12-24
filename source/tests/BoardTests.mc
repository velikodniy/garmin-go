import Toybox.Lang;
import Toybox.Test;

(:test)
function testDistinctLiberties(logger as Test.Logger) as Boolean {
    var b = new Board();
    var f = new MoveFacts();
    Test.assertEqual(MoveStatus.OK, b.place(Stone.BLACK, 40, f));
    Test.assertEqual(4, b.libertiesAt(40));
    Test.assertEqual(MoveStatus.OK, b.place(Stone.BLACK, 8, f));
    Test.assertEqual(2, b.libertiesAt(8));
    Test.assertEqual(MoveStatus.OK, b.place(Stone.BLACK, 9, f));
    Test.assertEqual(3, b.libertiesAt(9)); // 8 and 9 are on different rows.
    Test.assertEqual(MoveStatus.OK, b.place(Stone.BLACK, 0, f));
    Test.assertEqual(MoveStatus.OK, b.place(Stone.BLACK, 1, f));
    Test.assertEqual(3, b.libertiesAt(0));
    return true;
}

(:test)
function testCaptureBeforeSuicide(logger as Test.Logger) as Boolean {
    var b = new Board();
    var f = new MoveFacts();
    Test.assertEqual(MoveStatus.OK, b.place(Stone.WHITE, 1, f));
    Test.assertEqual(MoveStatus.OK, b.place(Stone.WHITE, 9, f));
    Test.assertEqual(MoveStatus.SUICIDE, b.place(Stone.BLACK, 0, f));
    Test.assertEqual(Stone.EMPTY, b.at(0));
    Test.assertEqual(MoveStatus.OK, b.place(Stone.BLACK, 2, f));
    Test.assertEqual(MoveStatus.OK, b.place(Stone.BLACK, 10, f));
    Test.assertEqual(MoveStatus.OK, b.place(Stone.BLACK, 18, f));
    Test.assertEqual(MoveStatus.OK, b.probe(Stone.BLACK, 0, f));
    Test.assertEqual(2, f.captures);
    Test.assertEqual(2, f.liberties);
    Test.assert(f.touchesEnemy && !f.allNeighborsFriendly);
    Test.assertEqual(Stone.WHITE, b.at(1));
    Test.assertEqual(Stone.WHITE, b.at(9));
    Test.assertEqual(Stone.EMPTY, b.at(0));
    Test.assertEqual(MoveStatus.OK, b.place(Stone.BLACK, 0, f));
    Test.assertEqual(Stone.EMPTY, b.at(1));
    Test.assertEqual(Stone.EMPTY, b.at(9));
    Test.assertEqual(MoveStatus.OCCUPIED, b.place(Stone.WHITE, 0, f));
    Test.assertEqual(Stone.BLACK, b.at(0));
    return true;
}

(:test)
function testProbeSharedStringAndSeparateCapture(logger as Test.Logger) as Boolean {
    var g = Fixtures.play([0, 40, 1, 39, 9]b);
    var f = new MoveFacts();
    Test.assertEqual(MoveStatus.OK, g.board.probe(Stone.WHITE, 10, f));
    Test.assertEqual(0, f.captures);
    Test.assertEqual(2, f.liberties);
    Test.assert(f.touchesEnemy);
    // The corner touches 10 twice. A separate Black stone at 11 also
    // loses its last liberty there. Count each string exactly once.
    var b = g.board;
    Test.assertEqual(MoveStatus.OK, b.place(Stone.WHITE, 2, f));
    Test.assertEqual(MoveStatus.OK, b.place(Stone.WHITE, 18, f));
    Test.assertEqual(MoveStatus.OK, b.place(Stone.BLACK, 11, f));
    Test.assertEqual(MoveStatus.OK, b.place(Stone.WHITE, 12, f));
    Test.assertEqual(MoveStatus.OK, b.place(Stone.WHITE, 20, f));
    Test.assertEqual(MoveStatus.OK, b.place(Stone.WHITE, 10, f));
    Test.assertEqual(4, f.captures);
    Test.assertEqual(4, f.liberties);
    Test.assertEqual(Stone.EMPTY, b.at(0));
    Test.assertEqual(Stone.EMPTY, b.at(11));
    return true;
}

(:test)
function testKoAndRejections(logger as Test.Logger) as Boolean {
    var g = Fixtures.play([1, 10, 9, 2, 19, 20, 40, 12, 11]b);
    var f = new MoveFacts();
    Test.assertEqual(MoveStatus.KO, g.apply(10));
    Test.assertEqual(MoveStatus.OCCUPIED, g.apply(11));
    Test.assertEqual(MoveStatus.OK, g.board.probe(Stone.WHITE, 80, f));
    Test.assertEqual(MoveStatus.KO, g.apply(10));
    Test.assertEqual(Stone.WHITE, g.turn);
    Test.assertEqual(11, g.last);
    Test.assertEqual(9, g.record.size());
    Test.assertEqual(1, g.blackPrisoners);
    Test.assertEqual(0, g.whitePrisoners);
    Test.assertEqual(MoveStatus.OK, g.apply(80));
    Test.assertEqual(MoveStatus.OK, g.apply(70));
    Test.assertEqual(MoveStatus.OK, g.apply(10));
    Test.assertEqual(1, g.whitePrisoners);
    Test.assertEqual(Stone.EMPTY, g.board.at(11));
    return true;
}

(:test)
function testPassClearsOnlyKo(logger as Test.Logger) as Boolean {
    var g = Fixtures.play([1, 10, 9, 2, 19, 20, 40, 12, 11, Action.PASS, Action.PASS, Action.RESUME]b);
    Test.assertEqual(MoveStatus.SUPERKO, g.apply(10));
    Test.assertEqual(2, g.passes);
    return true;
}

(:test)
function testTripleKo(logger as Test.Logger) as Boolean {
    var g = Fixtures.tripleKo(false);
    Test.assertEqual(MoveStatus.SUPERKO, g.apply(64));
    Test.assertEqual(Stone.EMPTY, g.board.at(64));
    // The same layout is legal if Black, not White, created it.
    var control = Fixtures.tripleKo(true);
    Test.assertEqual(MoveStatus.OK, control.apply(64));
    return true;
}

(:test)
function testPreviewKoAndPassHistory(logger as Test.Logger) as Boolean {
    // Black created this layout. White passed on it but did not create it.
    var g = Fixtures.play([1, 10, 9, 2, 19, 20, 40, 12, 41, Action.PASS]b);
    var f = new MoveFacts();
    var preview = g.board.preview(Stone.BLACK, 11, f) as BoardSnapshot;
    Test.assertEqual(MoveStatus.KO, g.board.probeReply(preview, Stone.WHITE, 10, f));
    Test.assertEqual(Stone.WHITE, g.board.at(10));
    Test.assertEqual(MoveStatus.OK, g.apply(11));
    Test.assertEqual(MoveStatus.KO, g.apply(10));
    Test.assertEqual(MoveStatus.OK, g.apply(Action.PASS));
    Test.assertEqual(MoveStatus.OK, g.apply(Action.PASS));
    Test.assertEqual(MoveStatus.OK, g.apply(Action.RESUME));
    Test.assertEqual(MoveStatus.OK, g.apply(10));
    Test.assertEqual(Stone.EMPTY, g.board.at(11));
    return true;
}

(:test)
function testLayoutBoundariesAndScaling(logger as Test.Logger) as Boolean {
    BoardLayout.configure(240, 240);
    Test.assertEqual(18, BoardLayout.step);
    Test.assertEqual(48, BoardLayout.pixelX(0));
    Test.assertEqual(192, BoardLayout.pixelY(SIDE - 1));
    Test.assertEqual(-1, BoardLayout.pointAt(BoardLayout.edgeX - 1, BoardLayout.edgeY));
    Test.assertEqual(-1, BoardLayout.pointAt(BoardLayout.edgeX, BoardLayout.edgeY - 1));
    Test.assertEqual(-1, BoardLayout.pointAt(BoardLayout.limitX, BoardLayout.limitY - 1));
    Test.assertEqual(-1, BoardLayout.pointAt(BoardLayout.limitX - 1, BoardLayout.limitY));
    Test.assertEqual(0, BoardLayout.pointAt(BoardLayout.edgeX, BoardLayout.edgeY));
    Test.assertEqual(80, BoardLayout.pointAt(BoardLayout.limitX - 1, BoardLayout.limitY - 1));
    Test.assertEqual(40, BoardLayout.pointAt(BoardLayout.centerX, BoardLayout.centerY));

    BoardLayout.configure(280, 280);
    Test.assertEqual(21, BoardLayout.step);
    Test.assertEqual(40, BoardLayout.pointAt(BoardLayout.centerX, BoardLayout.centerY));
    BoardLayout.configure(240, 240);
    return true;
}
