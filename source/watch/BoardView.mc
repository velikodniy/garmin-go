import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

module BoardLayout {
    const CENTER = 120;
    const STEP = 18;
    const FIRST = CENTER - STEP * (SIDE / 2);
    const LAST = FIRST + STEP * (SIDE - 1);
    const EDGE = FIRST - STEP / 2;
    const LIMIT = EDGE + SIDE * STEP;

    function pointAt(x as Number, y as Number) as Number {
        if (x < EDGE || x >= LIMIT || y < EDGE || y >= LIMIT) { return -1; }
        return ((y - EDGE) / STEP) * SIDE + (x - EDGE) / STEP;
    }

    function pixel(index as Number) as Number {
        return FIRST + index * STEP;
    }
}

class HintNotice {
    private var _target as Number?;
    private var _text as String;

    function initialize(target as Number?, text as String) {
        _target = target;
        _text = text;
    }

    function target() as Number? { return _target; }
    function text() as String { return _text; }

    static function fromChoice(game as GoGame, point as Number) as Number or HintNotice {
        if (point == PASS) {
            return new HintNotice(null, "No clear gain. Hold UP, then pick Pass.");
        }
        var facts = new MoveFacts();
        var status = game.board.probe(game.turn, point, facts);
        if (status != OK) { return status; }
        return new HintNotice(point, explain(facts));
    }

    private static function explain(facts as MoveFacts) as String {
        if (facts.captures > 0) { return "Take a group's last liberty to capture."; }
        if (facts.rescues > 0) { return "Save a group with just one liberty."; }
        if (facts.threats > 1) { return "Leave groups with one liberty each."; }
        if (facts.threats > 0) { return "Atari: leave a group just one liberty."; }
        if (facts.pockets > 0 && facts.liberties >= 3) { return "Surround an empty point for eye space."; }
        if (facts.reinforces && facts.liberties >= 3) { return "Give a group more than two liberties."; }
        if (facts.friendlyGroups > 1) { return "Join your groups to share liberties."; }
        return "This move gives your group " + facts.liberties + " liberties.";
    }
}

class BoardView extends WatchUi.View {
    private const CENTERED = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
    private const INK = Graphics.COLOR_BLACK;
    private const LIGHT = Graphics.COLOR_WHITE;
    private const ACCENT = Graphics.COLOR_YELLOW;
    private var _session as GameSession;

    function initialize(session as GameSession) {
        View.initialize();
        _session = session;
    }

    function onShow() as Void { _session.show(); }
    function onHide() as Void { _session.hide(); }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(LIGHT, INK);
        dc.clear();
        if (_session.restoring()) {
            label(dc, 120, 120, "Restoring game...");
        } else if (_session.notice != OK) {
            drawNotice(dc, _session.notice);
        } else if (_session.game.phase == RESULT) {
            drawResult(dc, _session.game);
        } else {
            drawBoard(dc, _session.game);
        }
    }

    private function ink(dc as Graphics.Dc, color as Number) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
    }

    private function label(dc as Graphics.Dc, x as Number, y as Number, text as String) as Void {
        dc.drawText(x, y, Graphics.FONT_XTINY, text, CENTERED);
    }

    private function drawPrisoners(dc as Graphics.Dc, game as GoGame) as Void {
        ink(dc, LIGHT);
        label(dc, 18, 108, "B");
        label(dc, 18, 130, game.blackPrisoners.toString());
        label(dc, 222, 108, "W");
        label(dc, 222, 130, game.whitePrisoners.toString());
    }

    private function drawBoard(dc as Graphics.Dc, game as GoGame) as Void {
        ink(dc, Graphics.COLOR_LT_GRAY);
        dc.fillRectangle(38, 38, 165, 165);
        ink(dc, INK);
        for (var i = 0; i < SIDE; ++i) {
            var pos = BoardLayout.pixel(i);
            dc.drawLine(BoardLayout.FIRST, pos, BoardLayout.LAST, pos);
            dc.drawLine(pos, BoardLayout.FIRST, pos, BoardLayout.LAST);
        }
        for (var p = 0; p < POINTS; ++p) {
            var color = game.board.at(p);
            if (color == EMPTY) { continue; }
            var x = BoardLayout.pixel(p % SIDE);
            var y = BoardLayout.pixel(p / SIDE);
            ink(dc, INK);
            dc.fillCircle(x, y, 7);
            if (color == WHITE) {
                ink(dc, LIGHT);
                dc.fillCircle(x, y, 6);
            }
            ink(dc, color == WHITE ? INK : LIGHT);
            if (game.dead[p] != 0) {
                dc.setPenWidth(2);
                dc.drawLine(x - 4, y - 4, x + 4, y + 4);
                dc.drawLine(x + 4, y - 4, x - 4, y + 4);
                dc.setPenWidth(1);
            } else if (game.last == p) {
                dc.fillCircle(x, y, 2);
            }
        }
        if (_session.canAim()) { drawCursor(dc); }
        drawPrisoners(dc, game);
        label(dc, 120, 23, status(game));
        if (_session.findingHint) {
            ink(dc, ACCENT);
            label(dc, 120, 217, "BACK: cancel");
        } else if (_session.canAim() && _session.aiming) {
            var hint;
            if (game.phase == MARK) {
                hint = game.board.at(_session.cursor) == EMPTY ? "Select a stone" :
                       game.dead[_session.cursor] == 1 ? "START: unmark" : "START: mark";
            } else {
                hint = game.board.at(_session.cursor) == EMPTY ? "START: play" : "BACK: cancel";
            }
            ink(dc, ACCENT);
            label(dc, 120, 217, hint);
        } else if (_session.notSaved) {
            ink(dc, ACCENT);
            label(dc, 120, 217, "Not saved");
        } else if (_session.canAim()) {
            var hint = "Hold UP: menu";
            if (dc.getTextWidthInPixels(hint, Graphics.FONT_XTINY) > 104) {
                hint = "Hold UP";
            }
            ink(dc, ACCENT);
            label(dc, 120, 217, hint);
        }
    }

    private function drawCursor(dc as Graphics.Dc) as Void {
        var y = BoardLayout.pixel(_session.cursor / SIDE);
        if (!_session.aiming) {
            ink(dc, ACCENT);
            dc.fillRectangle(31, y - 2, 9, 5);
            dc.fillRectangle(201, y - 2, 9, 5);
            return;
        }
        var x = BoardLayout.pixel(_session.cursor % SIDE);
        ink(dc, 0x0000AA);
        dc.setPenWidth(2);
        for (var dx = -1; dx <= 1; dx += 2) {
            for (var dy = -1; dy <= 1; dy += 2) {
                dc.drawLine(x + 8 * dx, y + 8 * dy, x + 4 * dx, y + 8 * dy);
                dc.drawLine(x + 8 * dx, y + 8 * dy, x + 8 * dx, y + 4 * dy);
            }
        }
        dc.setPenWidth(1);
    }

    private function status(game as GoGame) as String {
        if (_session.findingHint) { return "Finding hint..."; }
        if (_session.aiming && game.board.at(_session.cursor) != EMPTY) {
            var n = game.board.libertiesAt(_session.cursor);
            return n == 1 ? "1 liberty" : n + " liberties";
        }
        if (game.phase == MARK) { return "Mark dead"; }
        if (game.turn == WHITE) { return "White..."; }
        if (game.passes == 2) { return "Play resumed"; }
        return game.passes > 0 ? "White passed" : "You: Black";
    }

    private function drawNotice(dc as Graphics.Dc, code as Number or HintNotice) as Void {
        var title = "Not allowed";
        var text = "Choose another action";
        var prompt = "START or BACK";
        if (code instanceof HintNotice) {
            title = "Hint";
            text = code.text();
            if (code.target() != null) { prompt = "START: show move"; }
        } else {
            switch (code) {
                case OCCUPIED:
                    title = "Occupied";
                    text = "Choose an empty point";
                    break;
                case SUICIDE:
                    title = "Suicide";
                    text = "Your group would have no liberties after captures";
                    break;
                case KO:
                    title = "Ko";
                    text = "Taking back now repeats the board";
                    break;
                case SUPERKO:
                    title = "Superko";
                    text = "You made this board earlier";
                    break;
                case NO_STONE:
                    title = "No stone";
                    text = "Select a group to mark";
                    break;
                case DISPUTE:
                    title = "No agreement";
                    text = "Play it out";
                    break;
                case INVALID_SAVE:
                    title = "Invalid save";
                    text = "Starting a new game";
                    break;
            }
        }
        ink(dc, ACCENT);
        dc.drawText(120, 55, Graphics.FONT_SMALL, title, CENTERED);
        ink(dc, LIGHT);
        if (code != INVALID_SAVE) { drawPrisoners(dc, _session.game); }
        var width = BoardLayout.LIMIT - BoardLayout.EDGE;
        var font = Graphics.FONT_TINY;
        var lines = Graphics.fitTextToArea(text, font, width, 100, false);
        if (lines == null) {
            font = Graphics.FONT_XTINY;
            lines = Graphics.fitTextToArea(text, font, width, 100, false);
        }
        dc.drawText(120, 120, font, lines != null ? lines : text, CENTERED);
        label(dc, 120, 191, prompt);
        if (_session.notSaved) { label(dc, 120, 214, "Not saved"); }
    }

    private function points(twice as Number) as String {
        return (twice / 2).toString() + (twice % 2 == 0 ? "" : ".5");
    }

    private function scoreRow(dc as Graphics.Dc, y as Number, name as String,
                              black as String, white as String) as Void {
        dc.drawText(32, y, Graphics.FONT_XTINY, name, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        label(dc, 131, y, black);
        label(dc, 184, y, white);
    }

    private function drawResult(dc as Graphics.Dc, game as GoGame) as Void {
        var area = game.area as Area;
        var winner = (game.winner() == BLACK ? "You win by " : "White wins by ") + points(game.margin2());
        ink(dc, ACCENT);
        var font = dc.getTextWidthInPixels(winner, Graphics.FONT_TINY) <= 154 ? Graphics.FONT_TINY : Graphics.FONT_XTINY;
        dc.drawText(120, 40, font, winner, CENTERED);
        ink(dc, LIGHT);
        scoreRow(dc, 68, "", "Black", "White");
        scoreRow(dc, 90, "Stones", area.blackStones.toString(), area.whiteStones.toString());
        scoreRow(dc, 112, "Territory", area.blackTerritory.toString(), area.whiteTerritory.toString());
        scoreRow(dc, 134, "Komi", "0", points(KOMI2));
        dc.drawLine(34, 147, 206, 147);
        ink(dc, ACCENT);
        scoreRow(dc, 162, "Total", points(game.black2), points(game.white2));
        if (_session.notSaved) {
            ink(dc, ACCENT);
            label(dc, 120, 188, "Not saved");
            ink(dc, LIGHT);
        } else {
            ink(dc, LIGHT);
            label(dc, 120, 188, "Prisoners not added");
        }
        label(dc, 120, 211, "START: new");
    }
}
