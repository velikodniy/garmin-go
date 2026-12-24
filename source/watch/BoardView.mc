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

    function onLayout(dc as Graphics.Dc) as Void {
        BoardLayout.configure(dc.getWidth(), dc.getHeight());
    }

    function onShow() as Void { _session.show(); }
    function onHide() as Void { _session.hide(); }

    private function str(id as ResourceId) as String {
        return WatchUi.loadResource(id) as String;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(LIGHT, INK);
        dc.clear();
        var mode = _session.interactionMode();
        if (mode == BoardMode.RESTORING) {
            label(dc, BoardLayout.centerX, BoardLayout.centerY, str(Rez.Strings.StatusRestoring));
        } else if (mode == BoardMode.NOTICE) {
            drawNotice(dc, _session.notice as Notice);
        } else if (mode == BoardMode.RESULT) {
            drawResult(dc, _session.game);
        } else {
            drawBoard(dc, _session.game, mode);
        }
    }

    private function ink(dc as Graphics.Dc, color as Number) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
    }

    private function label(dc as Graphics.Dc, x as Number, y as Number, text as String) as Void {
        dc.drawText(x, y, Graphics.FONT_XTINY, text, CENTERED);
    }

    private function drawPrisoners(dc as Graphics.Dc, game as GoGame) as Void {
        var leftX = BoardLayout.edgeX / 2 - 1;
        var rightX = BoardLayout.width - leftX;
        var titleY = BoardLayout.centerY - (BoardLayout.height / 20);
        var countY = BoardLayout.centerY + (BoardLayout.height / 24);
        ink(dc, LIGHT);
        label(dc, leftX, titleY, str(Rez.Strings.LabelBlackShort));
        label(dc, leftX, countY, game.blackPrisoners.toString());
        label(dc, rightX, titleY, str(Rez.Strings.LabelWhiteShort));
        label(dc, rightX, countY, game.whitePrisoners.toString());
    }

    private function drawBoard(dc as Graphics.Dc, game as GoGame, mode as Number) as Void {
        var topY = BoardLayout.edgeY / 2 + 4;
        var bottomY = BoardLayout.height - topY;
        var stoneR = (BoardLayout.step * 7) / 18;
        var markHalf = stoneR > 3 ? stoneR - 3 : 2;

        ink(dc, Graphics.COLOR_LT_GRAY);
        dc.fillRectangle(BoardLayout.edgeX - 1, BoardLayout.edgeY - 1,
                         BoardLayout.limitX - BoardLayout.edgeX + 3,
                         BoardLayout.limitY - BoardLayout.edgeY + 3);
        ink(dc, INK);
        for (var i = 0; i < SIDE; ++i) {
            var px = BoardLayout.pixelX(i);
            var py = BoardLayout.pixelY(i);
            dc.drawLine(BoardLayout.firstX, py, BoardLayout.lastX, py);
            dc.drawLine(px, BoardLayout.firstY, px, BoardLayout.lastY);
        }
        for (var p = 0; p < POINTS; ++p) {
            var color = game.stoneAt(p);
            if (color == Stone.EMPTY) { continue; }
            var x = BoardLayout.pixelX(p % SIDE);
            var y = BoardLayout.pixelY(p / SIDE);
            ink(dc, INK);
            dc.fillCircle(x, y, stoneR);
            if (color == Stone.WHITE) {
                ink(dc, LIGHT);
                dc.fillCircle(x, y, stoneR - 1);
            }
            ink(dc, color == Stone.WHITE ? INK : LIGHT);
            if (game.isDead(p)) {
                dc.setPenWidth(2);
                dc.drawLine(x - markHalf, y - markHalf, x + markHalf, y + markHalf);
                dc.drawLine(x + markHalf, y - markHalf, x - markHalf, y + markHalf);
                dc.setPenWidth(1);
            } else if (game.last == p) {
                dc.fillCircle(x, y, 2);
            }
        }
        var ready = mode == BoardMode.READY;
        if (ready) { drawCursor(dc); }
        drawPrisoners(dc, game);
        ink(dc, LIGHT);
        label(dc, BoardLayout.centerX, topY, status(game, mode));
        if (mode == BoardMode.FINDING_HINT) {
            ink(dc, ACCENT);
            label(dc, BoardLayout.centerX, bottomY, str(Rez.Strings.PromptBackCancel));
        } else if (ready && _session.aiming) {
            var hint;
            if (_session.isMarking()) {
                hint = _session.cursorStone() == Stone.EMPTY ? str(Rez.Strings.PromptSelectStone) :
                       _session.cursorDead() ? str(Rez.Strings.PromptStartUnmark) : str(Rez.Strings.PromptStartMark);
            } else {
                hint = _session.cursorStone() == Stone.EMPTY ? str(Rez.Strings.PromptStartPlay) : str(Rez.Strings.PromptBackCancel);
            }
            ink(dc, ACCENT);
            label(dc, BoardLayout.centerX, bottomY, hint);
        } else if (_session.notSaved) {
            ink(dc, ACCENT);
            label(dc, BoardLayout.centerX, bottomY, str(Rez.Strings.PromptNotSaved));
        } else if (ready) {
            var hint = str(Rez.Strings.PromptHoldUpMenu);
            if (dc.getTextWidthInPixels(hint, Graphics.FONT_XTINY) > (BoardLayout.width * 13) / 30) {
                hint = str(Rez.Strings.PromptHoldUp);
            }
            ink(dc, ACCENT);
            label(dc, BoardLayout.centerX, bottomY, hint);
        }
    }

    private function drawCursor(dc as Graphics.Dc) as Void {
        var y = BoardLayout.pixelY(_session.cursor / SIDE);
        if (!_session.aiming) {
            var markerW = BoardLayout.step / 2;
            ink(dc, ACCENT);
            dc.fillRectangle(BoardLayout.edgeX - markerW + 1, y - 2, markerW, 5);
            dc.fillRectangle(BoardLayout.limitX, y - 2, markerW, 5);
            return;
        }
        var x = BoardLayout.pixelX(_session.cursor % SIDE);
        var arm = BoardLayout.step / 2 - 1;
        var tip = arm / 2;
        ink(dc, 0x0000AA);
        dc.setPenWidth(2);
        for (var dx = -1; dx <= 1; dx += 2) {
            for (var dy = -1; dy <= 1; dy += 2) {
                dc.drawLine(x + arm * dx, y + arm * dy, x + tip * dx, y + arm * dy);
                dc.drawLine(x + arm * dx, y + arm * dy, x + arm * dx, y + tip * dy);
            }
        }
        dc.setPenWidth(1);
    }

    private function status(game as GoGame, mode as Number) as String {
        if (mode == BoardMode.FINDING_HINT) { return str(Rez.Strings.StatusFindingHint); }
        if (_session.aiming && _session.cursorStone() != Stone.EMPTY) {
            var n = _session.cursorLiberties();
            return n == 1 ? str(Rez.Strings.StatusOneLiberty) :
                   Lang.format(str(Rez.Strings.StatusLiberties), [n.toString()]);
        }
        if (_session.isMarking()) { return str(Rez.Strings.StatusMarkDead); }
        if (mode == BoardMode.WHITE_TURN) { return str(Rez.Strings.StatusWhiteTurn); }
        if (game.passes == 2) { return str(Rez.Strings.StatusPlayResumed); }
        return game.passes > 0 ? str(Rez.Strings.StatusWhitePassed) : str(Rez.Strings.StatusYouBlack);
    }

    private function drawNotice(dc as Graphics.Dc, notice as Notice) as Void {
        var title = str(Rez.Strings.NoticeNotAllowedTitle);
        var text = str(Rez.Strings.NoticeNotAllowedText);
        var prompt = str(Rez.Strings.NoticePromptDismiss);
        if (notice.kind == Notice.HINT) {
            var hint = notice.hint as HintNotice;
            title = str(Rez.Strings.NoticeHintTitle);
            text = Notice.hintText(hint);
            if (hint.target() != null) { prompt = str(Rez.Strings.NoticePromptShowMove); }
        } else if (notice.kind == Notice.DISPUTE) {
            title = str(Rez.Strings.NoticeDisputeTitle);
            text = str(Rez.Strings.NoticeDisputeText);
        } else if (notice.kind == Notice.INVALID_SAVE) {
            title = str(Rez.Strings.NoticeInvalidSaveTitle);
            text = str(Rez.Strings.NoticeInvalidSaveText);
        } else {
            switch (notice.code) {
                case MoveStatus.OCCUPIED:
                    title = str(Rez.Strings.NoticeOccupiedTitle);
                    text = str(Rez.Strings.NoticeOccupiedText);
                    break;
                case MoveStatus.SUICIDE:
                    title = str(Rez.Strings.NoticeSuicideTitle);
                    text = str(Rez.Strings.NoticeSuicideText);
                    break;
                case MoveStatus.KO:
                    title = str(Rez.Strings.NoticeKoTitle);
                    text = str(Rez.Strings.NoticeKoText);
                    break;
                case MoveStatus.SUPERKO:
                    title = str(Rez.Strings.NoticeSuperkoTitle);
                    text = str(Rez.Strings.NoticeSuperkoText);
                    break;
                case MoveStatus.NO_STONE:
                    title = str(Rez.Strings.NoticeNoStoneTitle);
                    text = str(Rez.Strings.NoticeNoStoneText);
                    break;
            }
        }
        var cx = BoardLayout.centerX;
        var h = BoardLayout.height;
        ink(dc, ACCENT);
        dc.drawText(cx, (h * 55) / 240, Graphics.FONT_SMALL, title, CENTERED);
        ink(dc, LIGHT);
        if (notice.kind != Notice.INVALID_SAVE) { drawPrisoners(dc, _session.game); }
        var boxWidth = BoardLayout.limitX - BoardLayout.edgeX;
        var boxHeight = (h * 100) / 240;
        var font = Graphics.FONT_TINY;
        var lines = Graphics.fitTextToArea(text, font, boxWidth, boxHeight, false);
        if (lines == null) {
            font = Graphics.FONT_XTINY;
            lines = Graphics.fitTextToArea(text, font, boxWidth, boxHeight, false);
        }
        dc.drawText(cx, BoardLayout.centerY, font, lines != null ? lines : text, CENTERED);
        label(dc, cx, (h * 191) / 240, prompt);
        if (_session.notSaved) { label(dc, cx, (h * 214) / 240, str(Rez.Strings.PromptNotSaved)); }
    }

    private function points(twice as Number) as String {
        return (twice / 2).toString() + (twice % 2 == 0 ? "" : ".5");
    }

    private function scoreRow(dc as Graphics.Dc, y as Number, name as String,
                              black as String, white as String) as Void {
        var w = BoardLayout.width;
        dc.drawText((w * 32) / 240, y, Graphics.FONT_XTINY, name,
                    Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        label(dc, (w * 131) / 240, y, black);
        label(dc, (w * 184) / 240, y, white);
    }

    private function drawResult(dc as Graphics.Dc, game as GoGame) as Void {
        var w = BoardLayout.width;
        var h = BoardLayout.height;
        var cx = BoardLayout.centerX;
        var area = game.area as Area;
        var winnerFmt = game.winner() == Stone.BLACK ? str(Rez.Strings.ResultYouWinBy) : str(Rez.Strings.ResultWhiteWinsBy);
        var winner = Lang.format(winnerFmt, [points(game.margin2())]);
        ink(dc, ACCENT);
        var font = dc.getTextWidthInPixels(winner, Graphics.FONT_TINY) <= (w * 154) / 240
                   ? Graphics.FONT_TINY : Graphics.FONT_XTINY;
        dc.drawText(cx, (h * 40) / 240, font, winner, CENTERED);
        ink(dc, LIGHT);
        scoreRow(dc, (h * 68) / 240, "", str(Rez.Strings.ResultBlack), str(Rez.Strings.ResultWhite));
        scoreRow(dc, (h * 90) / 240, str(Rez.Strings.ResultStones), area.blackStones.toString(), area.whiteStones.toString());
        scoreRow(dc, (h * 112) / 240, str(Rez.Strings.ResultTerritory), area.blackTerritory.toString(), area.whiteTerritory.toString());
        scoreRow(dc, (h * 134) / 240, str(Rez.Strings.ResultKomi), "0", points(KOMI2));
        var lineY = (h * 147) / 240;
        dc.drawLine((w * 34) / 240, lineY, (w * 206) / 240, lineY);
        ink(dc, ACCENT);
        scoreRow(dc, (h * 162) / 240, str(Rez.Strings.ResultTotal), points(game.black2), points(game.white2));
        if (_session.notSaved) {
            ink(dc, ACCENT);
            label(dc, cx, (h * 188) / 240, str(Rez.Strings.PromptNotSaved));
            ink(dc, LIGHT);
        } else {
            ink(dc, LIGHT);
            var prisoners = Lang.format(str(Rez.Strings.ResultPrisonersSummary),
                                        [game.blackPrisoners.toString(), game.whitePrisoners.toString()]);
            label(dc, cx, (h * 188) / 240, prisoners);
        }
        label(dc, cx, (h * 211) / 240, str(Rez.Strings.ResultStartNew));
    }
}
