import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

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
        } else if (_session.notice != null) {
            drawNotice(dc, _session.notice as Notice);
        } else if (_session.game.phase == Phase.RESULT) {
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
            if (color == Stone.EMPTY) { continue; }
            var x = BoardLayout.pixel(p % SIDE);
            var y = BoardLayout.pixel(p / SIDE);
            ink(dc, INK);
            dc.fillCircle(x, y, 7);
            if (color == Stone.WHITE) {
                ink(dc, LIGHT);
                dc.fillCircle(x, y, 6);
            }
            ink(dc, color == Stone.WHITE ? INK : LIGHT);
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
            if (game.phase == Phase.MARK) {
                hint = game.board.at(_session.cursor) == Stone.EMPTY ? "Select a stone" :
                       game.dead[_session.cursor] == 1 ? "START: unmark" : "START: mark";
            } else {
                hint = game.board.at(_session.cursor) == Stone.EMPTY ? "START: play" : "BACK: cancel";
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
        if (_session.aiming && game.board.at(_session.cursor) != Stone.EMPTY) {
            var n = game.board.libertiesAt(_session.cursor);
            return n == 1 ? "1 liberty" : n + " liberties";
        }
        if (game.phase == Phase.MARK) { return "Mark dead"; }
        if (game.turn == Stone.WHITE) { return "White..."; }
        if (game.passes == 2) { return "Play resumed"; }
        return game.passes > 0 ? "White passed" : "You: Black";
    }

    private function drawNotice(dc as Graphics.Dc, notice as Notice) as Void {
        var title = "Not allowed";
        var text = "Choose another action";
        var prompt = "START or BACK";
        if (notice.kind == Notice.HINT) {
            var hint = notice.hint as HintNotice;
            title = "Hint";
            text = hint.text();
            if (hint.target() != null) { prompt = "START: show move"; }
        } else if (notice.kind == Notice.DISPUTE) {
            title = "No agreement";
            text = "Play it out";
        } else if (notice.kind == Notice.INVALID_SAVE) {
            title = "Invalid save";
            text = "Starting a new game";
        } else {
            switch (notice.code) {
                case MoveStatus.OCCUPIED:
                    title = "Occupied";
                    text = "Choose an empty point";
                    break;
                case MoveStatus.SUICIDE:
                    title = "Suicide";
                    text = "Your group would have no liberties after captures";
                    break;
                case MoveStatus.KO:
                    title = "Ko";
                    text = "Taking back now repeats the board";
                    break;
                case MoveStatus.SUPERKO:
                    title = "Superko";
                    text = "You made this board earlier";
                    break;
                case MoveStatus.NO_STONE:
                    title = "No stone";
                    text = "Select a group to mark";
                    break;
            }
        }
        ink(dc, ACCENT);
        dc.drawText(120, 55, Graphics.FONT_SMALL, title, CENTERED);
        ink(dc, LIGHT);
        if (notice.kind != Notice.INVALID_SAVE) { drawPrisoners(dc, _session.game); }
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
        var winner = (game.winner() == Stone.BLACK ? "You win by " : "White wins by ") + points(game.margin2());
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
