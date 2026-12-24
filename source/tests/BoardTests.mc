import Toybox.Lang;
import Toybox.Test;

(:test)
function testDistinctLiberties(logger as Test.Logger) as Boolean {
    var b = new Board();
    var f = new MoveFacts();
    Test.assertEqual(OK, b.place(BLACK, 40, f));
    Test.assertEqual(4, b.libertiesAt(40));
    Test.assertEqual(OK, b.place(BLACK, 8, f));
    Test.assertEqual(2, b.libertiesAt(8));
    Test.assertEqual(OK, b.place(BLACK, 9, f));
    Test.assertEqual(3, b.libertiesAt(9)); // 8 and 9 are on different rows.
    Test.assertEqual(OK, b.place(BLACK, 0, f));
    Test.assertEqual(OK, b.place(BLACK, 1, f));
    Test.assertEqual(3, b.libertiesAt(0));
    return true;
}

(:test)
function testCaptureBeforeSuicide(logger as Test.Logger) as Boolean {
    var b = new Board();
    var f = new MoveFacts();
    Test.assertEqual(OK, b.place(WHITE, 1, f));
    Test.assertEqual(OK, b.place(WHITE, 9, f));
    Test.assertEqual(SUICIDE, b.place(BLACK, 0, f));
    Test.assertEqual(EMPTY, b.at(0));
    Test.assertEqual(OK, b.place(BLACK, 2, f));
    Test.assertEqual(OK, b.place(BLACK, 10, f));
    Test.assertEqual(OK, b.place(BLACK, 18, f));
    Test.assertEqual(OK, b.probe(BLACK, 0, f));
    Test.assertEqual(2, f.captures);
    Test.assertEqual(2, f.liberties);
    Test.assert(f.touchesEnemy && !f.allNeighborsFriendly);
    Test.assertEqual(WHITE, b.at(1));
    Test.assertEqual(WHITE, b.at(9));
    Test.assertEqual(EMPTY, b.at(0));
    Test.assertEqual(OK, b.place(BLACK, 0, f));
    Test.assertEqual(EMPTY, b.at(1));
    Test.assertEqual(EMPTY, b.at(9));
    Test.assertEqual(OCCUPIED, b.place(WHITE, 0, f));
    Test.assertEqual(BLACK, b.at(0));
    return true;
}

(:test)
function testProbeSharedStringAndSeparateCapture(logger as Test.Logger) as Boolean {
    var g = Fixtures.play([0, 40, 1, 39, 9]b);
    var f = new MoveFacts();
    Test.assertEqual(OK, g.board.probe(WHITE, 10, f));
    Test.assertEqual(0, f.captures);
    Test.assertEqual(2, f.liberties);
    Test.assert(f.touchesEnemy);
    // The corner touches 10 twice. A separate Black stone at 11 also
    // loses its last liberty there. Count each string exactly once.
    var b = g.board;
    Test.assertEqual(OK, b.place(WHITE, 2, f));
    Test.assertEqual(OK, b.place(WHITE, 18, f));
    Test.assertEqual(OK, b.place(BLACK, 11, f));
    Test.assertEqual(OK, b.place(WHITE, 12, f));
    Test.assertEqual(OK, b.place(WHITE, 20, f));
    Test.assertEqual(OK, b.place(WHITE, 10, f));
    Test.assertEqual(4, f.captures);
    Test.assertEqual(4, f.liberties);
    Test.assertEqual(EMPTY, b.at(0));
    Test.assertEqual(EMPTY, b.at(11));
    return true;
}

(:test)
function testKoAndRejections(logger as Test.Logger) as Boolean {
    var g = Fixtures.play([1, 10, 9, 2, 19, 20, 40, 12, 11]b);
    var f = new MoveFacts();
    Test.assertEqual(KO, g.apply(10));
    Test.assertEqual(OCCUPIED, g.apply(11));
    Test.assertEqual(OK, g.board.probe(WHITE, 80, f));
    Test.assertEqual(KO, g.apply(10));
    Test.assertEqual(WHITE, g.turn);
    Test.assertEqual(11, g.last);
    Test.assertEqual(9, g.record.size());
    Test.assertEqual(1, g.blackPrisoners);
    Test.assertEqual(0, g.whitePrisoners);
    Test.assertEqual(OK, g.apply(80));
    Test.assertEqual(OK, g.apply(70));
    Test.assertEqual(OK, g.apply(10));
    Test.assertEqual(1, g.whitePrisoners);
    Test.assertEqual(EMPTY, g.board.at(11));
    return true;
}

(:test)
function testPassClearsOnlyKo(logger as Test.Logger) as Boolean {
    var g = Fixtures.play([1, 10, 9, 2, 19, 20, 40, 12, 11, PASS, PASS, RESUME]b);
    Test.assertEqual(SUPERKO, g.apply(10));
    Test.assertEqual(2, g.passes);
    return true;
}

(:test)
function testTripleKo(logger as Test.Logger) as Boolean {
    var g = Fixtures.tripleKo(false);
    Test.assertEqual(SUPERKO, g.apply(64));
    Test.assertEqual(EMPTY, g.board.at(64));
    // The same layout is legal if Black, not White, created it.
    var control = Fixtures.tripleKo(true);
    Test.assertEqual(OK, control.apply(64));
    return true;
}

(:test)
function testPreviewKoAndPassHistory(logger as Test.Logger) as Boolean {
    // Black created this layout. White passed on it but did not create it.
    var g = Fixtures.play([1, 10, 9, 2, 19, 20, 40, 12, 41, PASS]b);
    var f = new MoveFacts();
    var preview = g.board.preview(BLACK, 11, f) as BoardSnapshot;
    Test.assertEqual(KO, g.board.probeReply(preview, WHITE, 10, f));
    Test.assertEqual(WHITE, g.board.at(10));
    Test.assertEqual(OK, g.apply(11));
    Test.assertEqual(KO, g.apply(10));
    Test.assertEqual(OK, g.apply(PASS));
    Test.assertEqual(OK, g.apply(PASS));
    Test.assertEqual(OK, g.apply(RESUME));
    Test.assertEqual(OK, g.apply(10));
    Test.assertEqual(EMPTY, g.board.at(11));
    return true;
}
