import Toybox.Lang;
import Toybox.Math;

module Difficulty {
    // Persist the numbers, not menu indices inferred from translated labels.
    const EASY = 0;
    const MEDIUM = 1;
    const HARD = 2;
}

// One search reads one unchanged game. It can play either color, so hints use
// exactly the same move generator, history and ko checks as White.
class GoBot {
    private const LINES = 3;
    private const UNIT = 65536; // Low bits break ties without reversing distinct scores.
    private var _board as Board;
    private var _color as Number;
    private var _level as Number;
    private var _skipQuietMoves as Boolean;
    private var _facts as MoveFacts = new MoveFacts();
    private var _next as Number = 0;
    private var _moves as ByteArray = new [LINES]b;
    private var _scores as Array<Number> = new Array<Number>[LINES];
    private var _moveFacts as Array<MoveFacts> = new Array<MoveFacts>[LINES];
    private var _count as Number = 0;
    private var _line as Number = 0;
    private var _bestScore as Number = 0;
    private var _passLoss as Number = 0;
    private var _after as BoardSnapshot?;
    private var _counter as Number = 0;

    function initialize(game as GoGame, level as Number) {
        _board = game.board;
        _color = game.turn;
        // Don't recommend ending a quiet but losing game just because the
        // opponent passed, and on Medium/Hard follow through after a dispute
        // instead of immediately passing back. Easy keeps its beginner policy.
        _skipQuietMoves = game.passes > 0 &&
                          (level == Difficulty.EASY ||
                           (game.passes != 2 && game.leadingColor() == _color));
        _level = level;
        for (var i = 0; i < LINES; ++i) {
            _moveFacts[i] = new MoveFacts();
        }
    }

    // One row per tick. Hard reads the strongest tactical reply to up to
    // three moves, without forking the game history or growing a search tree.
    function step() as Boolean {
        var end = _next + SIDE;
        var after = _after;
        if (after == null) {
            var other = Stone.opponent(_color);
            for (; _next < end; ++_next) {
                if (_board.at(_next) != Stone.EMPTY) { continue; }
                if (_board.probe(_color, _next, _facts) == MoveStatus.OK) {
                    consider(_next, value(_next));
                }
                if (_level == Difficulty.HARD &&
                    _board.probeAfterPass(other, _next, _facts) == MoveStatus.OK) {
                    var passLoss = replyValue(_facts);
                    if (passLoss > _passLoss) { _passLoss = passLoss; }
                }
            }
        } else {
            var other = Stone.opponent(_color);
            for (; _next < end; ++_next) {
                if (_board.probeReply(after, other, _next, _facts) != MoveStatus.OK) { continue; }
                var loss = replyValue(_facts);
                if (loss > _counter) { _counter = loss; }
            }
        }
        if (_next < POINTS) { return false; }
        if (_level != Difficulty.HARD || _count == 0) { return true; }
        if (after != null) {
            _scores[_line] -= _counter * UNIT;
            if (_line == 0 || _scores[_line] > _bestScore) {
                _bestScore = _scores[_line];
            }
            ++_line;
        }
        // Unread moves are ordered by their best possible score: a reply
        // can only lower it. Stop if the best read line already beats them all.
        if (_line == _count || (_line > 0 && _bestScore >= _scores[_line])) { return true; }
        _after = _board.preview(_color, _moves[_line], _facts);
        _next = 0;
        _counter = 0;
        return false;
    }

    private function consider(p as Number, score as Number) as Void {
        if (score == 0) { return; }
        var weight = score * UNIT + Math.rand() % UNIT;
        var limit = _level == Difficulty.HARD ? LINES : 1;
        var i = _count;
        if (i == limit && weight <= _scores[i - 1]) { return; }
        if (i < limit) { ++_count; }
        else { --i; }
        var slot = _moveFacts[i];
        while (i > 0 && weight > _scores[i - 1]) {
            _scores[i] = _scores[i - 1];
            _moves[i] = _moves[i - 1];
            _moveFacts[i] = _moveFacts[i - 1];
            --i;
        }
        slot.copyFrom(_facts);
        _scores[i] = weight;
        _moves[i] = p;
        _moveFacts[i] = slot;
    }

    // Use the same scale on both plies. A threat is not a capture, and a
    // pocket of surrounded space is helpful but may still be a false eye.
    private function tacticalValue(f as MoveFacts) as Number {
        var score = 100 * f.captures;
        if (f.liberties >= 2) {
            score += 32 * f.threats;
            if (f.threats > 1) { score += 40; }
        }
        if (f.liberties >= 3) { score += 28 * f.pockets + 8 * f.pressure; }
        return score;
    }

    private function replyValue(f as MoveFacts) as Number {
        var score = tacticalValue(f);
        if (f.liberties >= 2) { score += 32 * f.rescues; }
        return score;
    }

    private function value(p as Number) as Number {
        var f = _facts;
        if (f.captures == 0 && (f.liberties < 2 ||
            (f.allNeighborsFriendly && f.friendlyGroups == 1))) { return 0; }
        var row = p / SIDE;
        var col = p % SIDE;
        var central = row >= 2 && row <= 6 && col >= 2 && col <= 6;
        if (_level == Difficulty.EASY) {
            if (f.captures > 0) { return 4; }
            if (f.rescues > 0) { return 3; }
            if (_skipQuietMoves) { return 0; }
            return f.touchesEnemy || central ? 2 : 1;
        }

        if (_skipQuietMoves && f.captures == 0 && f.rescues == 0 && f.threats == 0) { return 0; }
        var score = tacticalValue(f);
        if (f.liberties >= 2) { score += 75 * f.rescues; }
        if (f.liberties >= 3) {
            score += 6;
            if (f.reinforces) { score += 15; }
        }
        if (f.friendlyGroups > 1) { score += 10; }
        if (central) { score += 4; }
        if (f.touchesEnemy) { score += 9; }
        score += 3 * f.openNeighbors;
        return score + 1;
    }

    private function bestIndex() as Number {
        if (_count == 0) { return -1; }
        if (_level == Difficulty.HARD && _line > 0 && _bestScore < -_passLoss * UNIT) {
            return -1;
        }
        var limit = _line > 0 ? _line : _count;
        var best = 0;
        for (var i = 1; i < limit; ++i) {
            if (_scores[i] > _scores[best]) { best = i; }
        }
        return best;
    }

    function choice() as Number {
        var best = bestIndex();
        return best < 0 ? Action.PASS : _moves[best];
    }

    function choiceFacts() as MoveFacts? {
        var best = bestIndex();
        return best < 0 ? null : _moveFacts[best];
    }

    // Judge proposed marks on the original board, independently of difficulty.
    static function accepts(game as GoGame) as Boolean {
        var visited = new [POINTS]b;
        var board = game.board;
        var facts = new MoveFacts();
        for (var p = 0; p < POINTS; ++p) {
            if (game.dead[p] == 0 || visited[p] != 0) { continue; }
            var group = board.inspectGroup(p, visited);
            if (group.enclosedDead) { continue; }
            var q = group.soleLiberty;
            if (q < 0 || group.adjacentAtari) { return false; }
            var defender = board.at(p);
            if (board.probe(defender, q, facts) != MoveStatus.SUICIDE) { return false; }
            if (board.probe(Stone.opponent(defender), q, facts) != MoveStatus.OK ||
                facts.captures == 0 || facts.liberties < 2) { return false; }
        }
        return true;
    }
}
