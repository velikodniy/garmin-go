import Toybox.Lang;

module Phase {
    const PLAY = 0;
    const MARK = 1;
    const RESULT = 2;
}

module Action {
    // Saved actions: points 0..80 mean play or mark according to the phase.
    const PASS = 81;
    const RESUME = 82;
    const AGREE = 83;
}

const KOMI2 = 15;

class GoGame {
    var board as Board = new Board();
    var phase as Number = Phase.PLAY;
    var turn as Number = Stone.BLACK;
    var passes as Number = 0;
    var last as Number = -1;
    var blackPrisoners as Number = 0;
    var whitePrisoners as Number = 0;
    var dead as ByteArray = new [POINTS]b;
    var record as ByteArray = []b;
    var area as Area?;
    var black2 as Number = 0;
    var white2 as Number = 0;
    private var _facts as MoveFacts = new MoveFacts();
    private var _markStart as Number = -1;

    function apply(action as Number) as Number {
        var point = action >= 0 && action < POINTS;
        if (phase == Phase.PLAY && point) {
            var status = board.place(turn, action, _facts);
            if (status != MoveStatus.OK) { return status; }
            credit(turn, _facts.captures);
            last = action;
            passes = 0;
            turn = Stone.opponent(turn);
        } else if (phase == Phase.PLAY && action == Action.PASS) {
            board.notePass();
            last = -1;
            turn = Stone.opponent(turn);
            credit(turn, 1);
            ++passes;
            if (passes == 2) {
                phase = Phase.MARK;
                _markStart = record.size() + 1;
            }
            if (passes == 4) { finish(); }
        } else if (phase == Phase.MARK && point) {
            if (board.at(action) == Stone.EMPTY) { return MoveStatus.NO_STONE; }
            board.toggleGroup(action, dead);
            if (_markStart >= 0) {
                for (var i = _markStart; i < record.size(); ++i) {
                    if (board.inLastGroup(record[i])) {
                        var trimmed = record.slice(0, i);
                        if (i + 1 < record.size()) {
                            trimmed.addAll(record.slice(i + 1, null));
                        }
                        record = trimmed;
                        return MoveStatus.OK;
                    }
                }
            }
        } else if (phase == Phase.MARK && action == Action.RESUME) {
            // A dispute does not break the run of passes. Only a stone does.
            dead = new [POINTS]b;
            phase = Phase.PLAY;
            _markStart = -1;
        } else if (phase == Phase.MARK && action == Action.AGREE) {
            _markStart = -1;
            finish();
        } else {
            return MoveStatus.NOT_ALLOWED;
        }
        record.add(action);
        return MoveStatus.OK;
    }

    function stoneAt(p as Number) as Number {
        return board.at(p);
    }

    function libertiesAt(p as Number) as Number {
        return board.libertiesAt(p);
    }

    function isDead(p as Number) as Boolean {
        return dead[p] != 0;
    }

    function replaceRecord(actions as ByteArray) as Void {
        record = actions.slice(null, null);
        _markStart = -1;
    }

    // Scores are integral half-points. The half-point komi rules out a tie.
    function winner() as Number {
        if (phase != Phase.RESULT) { return Stone.EMPTY; }
        return black2 > white2 ? Stone.BLACK : Stone.WHITE;
    }

    function margin2() as Number {
        return black2 > white2 ? black2 - white2 : white2 - black2;
    }

    private function score2(tally as Area, color as Number) as Number {
        if (color == Stone.BLACK) { return 2 * (tally.blackStones + tally.blackTerritory); }
        return 2 * (tally.whiteStones + tally.whiteTerritory) + KOMI2;
    }

    // During play the mark mask is empty. This estimate is not a victory:
    // the players can still disagree about which groups will be removed.
    function leadingColor() as Number {
        var tally = board.countArea(dead);
        return score2(tally, Stone.BLACK) > score2(tally, Stone.WHITE) ? Stone.BLACK : Stone.WHITE;
    }

    private function credit(color as Number, count as Number) as Void {
        if (color == Stone.BLACK) { blackPrisoners += count; }
        else { whitePrisoners += count; }
    }

    private function finish() as Void {
        // White must pass last. This compulsory pass is derived, not recorded.
        if (turn == Stone.WHITE) {
            ++blackPrisoners;
            ++passes;
            turn = Stone.BLACK;
        }
        var tally = board.countArea(dead);
        blackPrisoners += tally.whiteRemoved;
        whitePrisoners += tally.blackRemoved;
        black2 = score2(tally, Stone.BLACK);
        white2 = score2(tally, Stone.WHITE);
        area = tally;
        phase = Phase.RESULT;
    }
}

// Build a private candidate in bounded slices. Only a complete, legal record
// becomes a playable game. A failed replay leaves result null.
class GameReplay {
    private var _actions as ByteArray;
    private var _next as Number = 0;
    private var _candidate as GoGame = new GoGame();
    private var _toggles as ByteArray = new [POINTS]b;
    private var _point as Number = POINTS;
    private var _folded as Boolean = false;
    var result as GoGame?;

    function initialize(actions as ByteArray) {
        _actions = actions;
    }

    // The board is fixed until marking ends. Fold the whole run across ticks,
    // but keep even counts distinct from points that were never selected.
    private function collectMarks() as Boolean {
        _folded = true;
        var end = _next + 1024;
        while (_next < _actions.size() && _actions[_next] < POINTS) {
            if (_next == end) { return false; }
            var p = _actions[_next];
            _toggles[p] = _toggles[p] == 1 ? 2 : 1;
            ++_next;
        }
        _point = 0;
        return true;
    }

    function step() as Boolean {
        var collected = false;
        for (var moves = 0; moves < 4; ++moves) {
            if (_point == POINTS && _next < _actions.size() &&
                _candidate.phase == Phase.MARK && _actions[_next] < POINTS) {
                if (collected || !collectMarks()) { return false; }
                collected = true;
            }
            if (_point < POINTS) {
                while (_point < POINTS && _toggles[_point] == 0) { ++_point; }
                if (_point == POINTS) { continue; }
                if (_toggles[_point] == 1) {
                    if (_candidate.apply(_point) != MoveStatus.OK) { return true; }
                } else if (_candidate.stoneAt(_point) == Stone.EMPTY) {
                    // Cancelling two selections cannot make an illegal mark valid.
                    return true;
                }
                _toggles[_point] = 0;
                ++_point;
            } else if (_next < _actions.size()) {
                if (_candidate.apply(_actions[_next]) != MoveStatus.OK) { return true; }
                ++_next;
            } else {
                // Keep the exact saved order, not the folded sequence of marks.
                if (_folded) {
                    _candidate.replaceRecord(_actions);
                }
                result = _candidate;
                return true;
            }
        }
        return false;
    }
}
