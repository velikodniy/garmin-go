import Toybox.Lang;

const SIDE = 9;
const POINTS = SIDE * SIDE;
const EMPTY = 0;
const BLACK = 1;
const WHITE = 2;

const OK = 0;
const OCCUPIED = 1;
const SUICIDE = 2;
const KO = 3;
const SUPERKO = 4;

function opponent(color as Number) as Number {
    return color == BLACK ? WHITE : BLACK;
}

class MoveFacts {
    var captures as Number = 0;
    var liberties as Number = 0;
    var rescues as Number = 0; // Stones extended from atari, not necessarily safe yet.
    var threats as Number = 0; // Distinct opposing strings put in atari.
    var friendlyGroups as Number = 0;
    var openNeighbors as Number = 0;
    var pockets as Number = 0; // Newly enclosed points, not proof of life.
    var pressure as Number = 0; // Opposing strings reduced to two liberties.
    var reinforces as Boolean = false;
    var touchesEnemy as Boolean = false;
    var allNeighborsFriendly as Boolean = false;
}

class GroupInfo {
    var soleLiberty as Number = -1;
    var adjacentAtari as Boolean = false;
    var enclosedDead as Boolean = false;
}

class Area {
    var blackStones as Number = 0;
    var whiteStones as Number = 0;
    var blackTerritory as Number = 0;
    var whiteTerritory as Number = 0;
    var blackRemoved as Number = 0;
    var whiteRemoved as Number = 0;
    var neutral as Number = 0;
}

class Board {
    // Committed cells are immutable: history and the immediate ko check share them.
    private var _cells as ByteArray = new [POINTS]b;
    private var _previous as ByteArray?;
    private var _blackHistory as Array<ByteArray> = [];
    private var _whiteHistory as Array<ByteArray> = [];
    private var _neighbors as Array<ByteArray> = new Array<ByteArray>[POINTS];
    private var _trial as ByteArray = new [POINTS]b;

    // A walk owns these buffers until the next walk. Mark both members and
    // liberties on first sight so shared liberties count only once.
    private var _queue as ByteArray = new [POINTS]b;
    private var _seen as ByteArray = new [POINTS]b;
    private var _stamp as Number = 0;
    private var _size as Number = 0;
    private var _liberties as Number = 0;
    private var _lastLiberty as Number = -1;
    private var _borders as Number = 0;

    function initialize() {
        for (var p = 0; p < POINTS; ++p) {
            var adjacent = []b;
            if (p >= SIDE) { adjacent.add(p - SIDE); }
            if (p < POINTS - SIDE) { adjacent.add(p + SIDE); }
            if (p % SIDE != 0) { adjacent.add(p - 1); }
            if (p % SIDE != SIDE - 1) { adjacent.add(p + 1); }
            _neighbors[p] = adjacent;
        }
    }

    function at(p as Number) as Number {
        return _cells[p];
    }

    private function walk(cells as ByteArray, start as Number) as Void {
        ++_stamp;
        if (_stamp > 255) {
            for (var i = 0; i < POINTS; ++i) { _seen[i] = 0; }
            _stamp = 1;
        }
        var color = cells[start];
        _queue[0] = start;
        _seen[start] = _stamp;
        _size = 1;
        _liberties = 0;
        _borders = 0;
        for (var head = 0; head < _size; ++head) {
            var adjacent = _neighbors[_queue[head]];
            for (var j = 0; j < adjacent.size(); ++j) {
                var q = adjacent[j];
                if (_seen[q] == _stamp) { continue; }
                _seen[q] = _stamp;
                var value = cells[q];
                if (value == color) {
                    _queue[_size] = q;
                    ++_size;
                } else if (value == EMPTY) {
                    ++_liberties;
                    _lastLiberty = q;
                } else {
                    _borders |= value;
                }
            }
        }
    }

    function libertiesAt(p as Number) as Number {
        walk(_cells, p);
        return _liberties;
    }

    private function paint(target as ByteArray, value as Number) as Void {
        for (var i = 0; i < _size; ++i) { target[_queue[i]] = value; }
    }

    function toggleGroup(p as Number, dead as ByteArray) as Void {
        walk(_cells, p);
        paint(dead, 1 - dead[p]);
    }

    private function externalLiberties(start as Number, pocket as ByteArray) as Number {
        ++_stamp;
        if (_stamp > 255) {
            for (var i = 0; i < POINTS; ++i) { _seen[i] = 0; }
            _stamp = 1;
        }
        var color = _cells[start];
        _queue[0] = start;
        _seen[start] = _stamp;
        _size = 1;
        var ext = 0;
        for (var head = 0; head < _size; ++head) {
            var adjacent = _neighbors[_queue[head]];
            for (var j = 0; j < adjacent.size(); ++j) {
                var q = adjacent[j];
                if (_seen[q] == _stamp) { continue; }
                _seen[q] = _stamp;
                var value = _cells[q];
                if (value == color) {
                    _queue[_size] = q;
                    ++_size;
                } else if (value == EMPTY && pocket[q] != 1) {
                    ++ext;
                }
            }
        }
        return ext;
    }

    // A group trapped inside a pocket of at most five points (too small for
    // two eyes) bordered solely by healthy enemy strings is unconditionally dead.
    private function isEnclosedDead(defender as Number) as Boolean {
        if (_size > 4) { return false; }
        for (var i = 0; i < POINTS; ++i) { _trial[i] = 0; }
        var pocket = new [5]b;
        var count = _size;
        for (var g = 0; g < _size; ++g) {
            pocket[g] = _queue[g];
            _trial[_queue[g]] = 1;
        }
        var hasEnemy = false;
        for (var head = 0; head < count; ++head) {
            var adjacent = _neighbors[pocket[head]];
            for (var j = 0; j < adjacent.size(); ++j) {
                var q = adjacent[j];
                if (_trial[q] != 0) { continue; }
                var value = _cells[q];
                if (value == EMPTY) {
                    if (count == 5) { return false; }
                    _trial[q] = 1;
                    pocket[count] = q;
                    ++count;
                } else if (value == defender) {
                    return false;
                } else {
                    _trial[q] = 2;
                    hasEnemy = true;
                }
            }
        }
        if (!hasEnemy) { return false; }
        for (var s = 0; s < POINTS; ++s) {
            if (_trial[s] != 2) { continue; }
            if (externalLiberties(s, _trial) < 2) { return false; }
            paint(_trial, 0);
        }
        return true;
    }

    function inspectGroup(p as Number, visited as ByteArray) as GroupInfo {
        var info = new GroupInfo();
        walk(_cells, p);
        paint(visited, 1);
        var defender = _cells[p];
        var enemy = opponent(defender);
        if (_liberties == 1) {
            info.soleLiberty = _lastLiberty;
        } else if (_liberties >= 2) {
            info.enclosedDead = isEnclosedDead(defender);
            return info;
        }

        // Save the boundary before reusing the queue to check enemy strings.
        for (var i = 0; i < POINTS; ++i) { _trial[i] = 0; }
        for (var j = 0; j < _size; ++j) {
            var adjacent = _neighbors[_queue[j]];
            for (var k = 0; k < adjacent.size(); ++k) {
                var q = adjacent[k];
                if (_cells[q] == enemy) { _trial[q] = 1; }
            }
        }
        for (var s = 0; s < POINTS; ++s) {
            if (_trial[s] == 0) { continue; }
            if (libertiesAt(s) == 1) {
                info.adjacentAtari = true;
                break;
            }
            paint(_trial, 0);
        }
        return info;
    }

    private function history(color as Number) as Array<ByteArray> {
        return color == BLACK ? _blackHistory : _whiteHistory;
    }

    private function enclosed(cells as ByteArray, p as Number, color as Number) as Boolean {
        var neighbors = _neighbors[p];
        for (var i = 0; i < neighbors.size(); ++i) {
            if (cells[neighbors[i]] != color) { return false; }
        }
        return true;
    }

    // Facts are valid only on OK. Nothing outside Board can commit a stale trial.
    function probe(color as Number, p as Number, facts as MoveFacts) as Number {
        return evaluate(_cells, _previous, color, p, facts);
    }

    // Only shortlisted moves need an owned snapshot. Neither a preview nor
    // its replies enter the game's history.
    function preview(color as Number, p as Number, facts as MoveFacts) as ByteArray? {
        if (probe(color, p, facts) != OK) { return null; }
        return _trial.slice(null, null);
    }

    // For exactly one reply to a preview, the live board is the immediate ko
    // reference and the replying player's history is unchanged.
    function probeReply(after as ByteArray, color as Number, p as Number, facts as MoveFacts) as Number {
        return evaluate(after, _cells, color, p, facts);
    }

    private function evaluate(cells as ByteArray, previous as ByteArray?, color as Number,
                              p as Number, facts as MoveFacts) as Number {
        if (cells[p] != EMPTY) { return OCCUPIED; }
        for (var i = 0; i < POINTS; ++i) { _trial[i] = cells[i]; }
        _trial[p] = color;
        facts.captures = 0;
        facts.rescues = 0;
        facts.threats = 0;
        facts.friendlyGroups = 0;
        facts.openNeighbors = 0;
        facts.pockets = 0;
        facts.pressure = 0;
        facts.reinforces = false;
        facts.touchesEnemy = false;
        facts.allNeighborsFriendly = true;
        var adjacent = _neighbors[p];
        var checked = 0;
        for (var j = 0; j < adjacent.size(); ++j) {
            if ((checked & (1 << j)) != 0) { continue; }
            var q = adjacent[j];
            if (cells[q] == color) {
                ++facts.friendlyGroups;
                walk(cells, q);
                if (_liberties == 1) { facts.rescues += _size; }
                else if (_liberties == 2) { facts.reinforces = true; }
            } else {
                facts.allNeighborsFriendly = false;
                if (cells[q] == EMPTY) {
                    ++facts.openNeighbors;
                    if (enclosed(_trial, q, color)) { ++facts.pockets; }
                    continue;
                }
                facts.touchesEnemy = true;
                walk(_trial, q);
                if (_liberties == 0) {
                    facts.captures += _size;
                    paint(_trial, EMPTY);
                } else if (_liberties == 1) {
                    ++facts.threats;
                } else if (_liberties == 2) {
                    ++facts.pressure;
                }
            }
            // A string can touch p from several sides. The walk stamps its
            // border too, so only skip stamped neighbors of the same color.
            for (var k = j + 1; k < adjacent.size(); ++k) {
                var other = adjacent[k];
                if (_seen[other] == _stamp && cells[other] == cells[q]) {
                    checked |= 1 << k;
                }
            }
        }
        walk(_trial, p);
        if (_liberties == 0) { return SUICIDE; }
        facts.liberties = _liberties;
        if (_trial.equals(previous)) { return KO; }
        var positions = history(color);
        for (var h = positions.size() - 1; h >= 0; --h) {
            if (_trial.equals(positions[h])) { return SUPERKO; }
        }
        return OK;
    }

    function place(color as Number, p as Number, facts as MoveFacts) as Number {
        var status = probe(color, p, facts);
        if (status == OK) {
            _previous = _cells;
            _cells = _trial.slice(null, null);
            history(color).add(_cells);
        }
        return status;
    }

    function notePass() as Void {
        _previous = null;
    }

    function countArea(dead as ByteArray) as Area {
        var area = new Area();
        for (var p = 0; p < POINTS; ++p) {
            var color = _cells[p];
            _trial[p] = dead[p] == 0 ? color : EMPTY;
            if (color == BLACK) {
                if (dead[p] == 0) { ++area.blackStones; }
                else { ++area.blackRemoved; }
            } else if (color == WHITE) {
                if (dead[p] == 0) { ++area.whiteStones; }
                else { ++area.whiteRemoved; }
            }
        }
        var counted = new [POINTS]b;
        for (var q = 0; q < POINTS; ++q) {
            if (_trial[q] != EMPTY || counted[q] != 0) { continue; }
            walk(_trial, q);
            paint(counted, 1);
            if (_borders == BLACK) { area.blackTerritory += _size; }
            else if (_borders == WHITE) { area.whiteTerritory += _size; }
            else { area.neutral += _size; }
        }
        return area;
    }
}
