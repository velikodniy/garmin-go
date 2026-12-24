import Toybox.Lang;

const SIDE = 9;
const POINTS = SIDE * SIDE;

module Stone {
    const EMPTY = 0;
    const BLACK = 1;
    const WHITE = 2;

    function opponent(color as Number) as Number {
        return color == BLACK ? WHITE : BLACK;
    }
}

module MoveStatus {
    const OK = 0;
    const OCCUPIED = 1;
    const SUICIDE = 2;
    const KO = 3;
    const SUPERKO = 4;
    const NO_STONE = 5;
    const NOT_ALLOWED = 6;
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

    function copyFrom(other as MoveFacts) as Void {
        captures = other.captures;
        liberties = other.liberties;
        rescues = other.rescues;
        threats = other.threats;
        friendlyGroups = other.friendlyGroups;
        openNeighbors = other.openNeighbors;
        pockets = other.pockets;
        pressure = other.pressure;
        reinforces = other.reinforces;
        touchesEnemy = other.touchesEnemy;
        allNeighborsFriendly = other.allNeighborsFriendly;
    }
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

    function neutral() as Number {
        return POINTS - blackStones - whiteStones - blackTerritory - whiteTerritory;
    }
}

class BoardSnapshot {
    var cells as ByteArray;
    var hash as Long;

    function initialize(snapshotCells as ByteArray, snapshotHash as Long) {
        cells = snapshotCells;
        hash = snapshotHash;
    }
}

class Board {
    private static var _sharedZobrist as Array<Long>?;
    private static var _sharedNeighbors as Array<ByteArray>?;

    private var _cells as ByteArray = new [POINTS]b;
    private var _hash as Long = 0l;
    private var _previousHash as Long?;
    private var _blackHistory as Dictionary<Long, Boolean> = {};
    private var _whiteHistory as Dictionary<Long, Boolean> = {};
    private var _zobrist as Array<Long>;
    private var _neighbors as Array<ByteArray>;
    private var _trial as ByteArray = new [POINTS]b;
    private var _scratch as ByteArray = new [POINTS]b;
    private var _trialHash as Long = 0l;
    private var _captured as ByteArray = new [POINTS]b;
    private var _capturedCount as Number = 0;

    // A walk owns these buffers until the next walk. Mark both members and
    // liberties on first sight so shared liberties count only once.
    private var _queue as ByteArray = new [POINTS]b;
    private var _seen as ByteArray = new [POINTS]b;
    private var _stamp as Number = 0;
    private var _size as Number = 0;
    private var _liberties as Number = 0;
    private var _lastLiberty as Number = -1;
    private var _borders as Number = 0;

    private static function nextWord(state as Number) as Number {
        state ^= state << 13;
        state ^= (state >> 17) & 0x7FFF;
        state ^= state << 5;
        return state;
    }

    private static function zobristTable() as Array<Long> {
        var table = _sharedZobrist;
        if (table != null) { return table; }
        table = new Array<Long>[POINTS * 2];
        var state = 0x12345678;
        for (var i = 0; i < POINTS * 2; ++i) {
            state = nextWord(state);
            var hi = state;
            state = nextWord(state);
            var lo = state;
            table[i] = ((hi.toLong() & 0xFFFFFFFFl) << 32) | (lo.toLong() & 0xFFFFFFFFl);
        }
        _sharedZobrist = table;
        return table;
    }

    private static function neighborTable() as Array<ByteArray> {
        var table = _sharedNeighbors;
        if (table != null) { return table; }
        table = new Array<ByteArray>[POINTS];
        for (var p = 0; p < POINTS; ++p) {
            var adjacent = []b;
            if (p >= SIDE) { adjacent.add(p - SIDE); }
            if (p < POINTS - SIDE) { adjacent.add(p + SIDE); }
            if (p % SIDE != 0) { adjacent.add(p - 1); }
            if (p % SIDE != SIDE - 1) { adjacent.add(p + 1); }
            table[p] = adjacent;
        }
        _sharedNeighbors = table;
        return table;
    }

    function initialize() {
        _zobrist = zobristTable();
        _neighbors = neighborTable();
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
        _lastLiberty = -1;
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
                } else if (value == Stone.EMPTY) {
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

    function inLastGroup(p as Number) as Boolean {
        return _size > 0 && _seen[p] == _stamp && _cells[p] == _cells[_queue[0]];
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
                } else if (value == Stone.EMPTY && pocket[q] != 1) {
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
        var pocket = new [5]b;
        var count = _size;
        for (var g = 0; g < _size; ++g) {
            pocket[g] = _queue[g];
            _scratch[_queue[g]] = 1;
        }
        var boundaryCount = 0;
        var dead = true;
        for (var head = 0; head < count && dead; ++head) {
            var adjacent = _neighbors[pocket[head]];
            for (var j = 0; j < adjacent.size(); ++j) {
                var q = adjacent[j];
                if (_scratch[q] != 0) { continue; }
                var value = _cells[q];
                if (value == Stone.EMPTY) {
                    if (count == 5) {
                        dead = false;
                        break;
                    }
                    _scratch[q] = 1;
                    pocket[count] = q;
                    ++count;
                } else if (value == defender) {
                    dead = false;
                    break;
                } else {
                    _scratch[q] = 2;
                    _captured[boundaryCount] = q;
                    ++boundaryCount;
                }
            }
        }
        if (dead && boundaryCount == 0) { dead = false; }
        if (dead) {
            for (var b = 0; b < boundaryCount; ++b) {
                var s = _captured[b];
                if (_scratch[s] != 2) { continue; }
                if (externalLiberties(s, _scratch) < 2) {
                    dead = false;
                    break;
                }
                paint(_scratch, 0);
            }
        }
        for (var p = 0; p < count; ++p) { _scratch[pocket[p]] = 0; }
        for (var c = 0; c < boundaryCount; ++c) { _scratch[_captured[c]] = 0; }
        return dead;
    }

    function inspectGroup(p as Number, visited as ByteArray) as GroupInfo {
        var info = new GroupInfo();
        walk(_cells, p);
        paint(visited, 1);
        var defender = _cells[p];
        if (_liberties >= 2) {
            info.enclosedDead = isEnclosedDead(defender);
            return info;
        }
        if (_liberties != 1) { return info; }
        info.soleLiberty = _lastLiberty;

        // Collect unique adjacent enemy stones before reusing the walk queue.
        var enemy = Stone.opponent(defender);
        var boundaryCount = 0;
        for (var j = 0; j < _size; ++j) {
            var adjacent = _neighbors[_queue[j]];
            for (var k = 0; k < adjacent.size(); ++k) {
                var q = adjacent[k];
                if (_cells[q] == enemy && _scratch[q] == 0) {
                    _scratch[q] = 1;
                    _captured[boundaryCount] = q;
                    ++boundaryCount;
                }
            }
        }
        for (var b = 0; b < boundaryCount; ++b) {
            var s = _captured[b];
            if (_scratch[s] == 0) { continue; }
            if (libertiesAt(s) == 1) {
                info.adjacentAtari = true;
                break;
            }
            paint(_scratch, 0);
        }
        for (var c = 0; c < boundaryCount; ++c) { _scratch[_captured[c]] = 0; }
        return info;
    }

    private function key(color as Number, p as Number) as Long {
        return _zobrist[color == Stone.BLACK ? p : POINTS + p];
    }

    private function history(color as Number) as Dictionary<Long, Boolean> {
        return color == Stone.BLACK ? _blackHistory : _whiteHistory;
    }

    private function enclosed(cells as ByteArray, p as Number, color as Number) as Boolean {
        var neighbors = _neighbors[p];
        for (var i = 0; i < neighbors.size(); ++i) {
            if (cells[neighbors[i]] != color) { return false; }
        }
        return true;
    }

    private function undo(cells as ByteArray, p as Number, enemy as Number) as Void {
        cells[p] = Stone.EMPTY;
        for (var i = 0; i < _capturedCount; ++i) {
            cells[_captured[i]] = enemy;
        }
    }

    // Facts are valid only on MoveStatus.OK. Probes mutate and restore cells in place.
    function probe(color as Number, p as Number, facts as MoveFacts) as Number {
        return evaluate(_cells, _hash, _previousHash, color, p, facts, false);
    }

    // Only shortlisted moves need an owned snapshot. Neither a preview nor
    // its replies enter the game's history.
    function preview(color as Number, p as Number, facts as MoveFacts) as BoardSnapshot? {
        if (evaluate(_cells, _hash, _previousHash, color, p, facts, true) != MoveStatus.OK) { return null; }
        var snapshot = new BoardSnapshot(_cells.slice(null, null), _trialHash);
        undo(_cells, p, Stone.opponent(color));
        return snapshot;
    }

    // For exactly one reply to a preview, the live board is the immediate ko
    // reference and the replying player's history is unchanged.
    function probeReply(after as BoardSnapshot, color as Number, p as Number, facts as MoveFacts) as Number {
        return evaluate(after.cells, after.hash, _hash, color, p, facts, false);
    }

    // Immediate ko clears on a pass; situational superko history remains intact.
    function probeAfterPass(color as Number, p as Number, facts as MoveFacts) as Number {
        return evaluate(_cells, _hash, null, color, p, facts, false);
    }

    private function evaluate(cells as ByteArray, baseHash as Long, previousHash as Long?,
                              color as Number, p as Number, facts as MoveFacts,
                              keep as Boolean) as Number {
        if (cells[p] != Stone.EMPTY) { return MoveStatus.OCCUPIED; }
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
        // Measure friendly strings before placing at p so p still counts as a liberty.
        for (var j = 0; j < adjacent.size(); ++j) {
            if ((checked & (1 << j)) != 0) { continue; }
            var q = adjacent[j];
            if (cells[q] != color) {
                facts.allNeighborsFriendly = false;
                continue;
            }
            ++facts.friendlyGroups;
            walk(cells, q);
            if (_liberties == 1) { facts.rescues += _size; }
            else if (_liberties == 2) { facts.reinforces = true; }
            for (var k = j + 1; k < adjacent.size(); ++k) {
                var other = adjacent[k];
                if (_seen[other] == _stamp && cells[other] == color) {
                    checked |= 1 << k;
                }
            }
        }

        var enemy = Stone.opponent(color);
        var hash = baseHash ^ key(color, p);
        _capturedCount = 0;
        cells[p] = color;

        checked = 0;
        for (var j = 0; j < adjacent.size(); ++j) {
            if ((checked & (1 << j)) != 0) { continue; }
            var q = adjacent[j];
            var v = cells[q];
            if (v == color) { continue; }
            if (v == Stone.EMPTY) {
                ++facts.openNeighbors;
                if (enclosed(cells, q, color)) { ++facts.pockets; }
                continue;
            }
            facts.touchesEnemy = true;
            walk(cells, q);
            // Deduplicate multi-touch enemy strings before any capture clears them.
            for (var k = j + 1; k < adjacent.size(); ++k) {
                var other = adjacent[k];
                if (_seen[other] == _stamp && cells[other] == enemy) {
                    checked |= 1 << k;
                }
            }
            if (_liberties == 0) {
                facts.captures += _size;
                for (var c = 0; c < _size; ++c) {
                    var stone = _queue[c];
                    cells[stone] = Stone.EMPTY;
                    _captured[_capturedCount] = stone;
                    ++_capturedCount;
                    hash ^= key(enemy, stone);
                }
            } else if (_liberties == 1) {
                ++facts.threats;
            } else if (_liberties == 2) {
                ++facts.pressure;
            }
        }

        walk(cells, p);
        var status = MoveStatus.OK;
        if (_liberties == 0) {
            status = MoveStatus.SUICIDE;
        } else {
            facts.liberties = _liberties;
            if (previousHash != null && hash == previousHash) {
                status = MoveStatus.KO;
            } else if (history(color).hasKey(hash)) {
                status = MoveStatus.SUPERKO;
            } else {
                _trialHash = hash;
            }
        }
        if (status != MoveStatus.OK || !keep) {
            undo(cells, p, enemy);
        }
        return status;
    }

    function place(color as Number, p as Number, facts as MoveFacts) as Number {
        var status = evaluate(_cells, _hash, _previousHash, color, p, facts, true);
        if (status == MoveStatus.OK) {
            _previousHash = _hash;
            _hash = _trialHash;
            history(color)[_hash] = true;
        }
        return status;
    }

    function notePass() as Void {
        _previousHash = null;
    }

    function countArea(dead as ByteArray) as Area {
        var area = new Area();
        for (var p = 0; p < POINTS; ++p) {
            var color = _cells[p];
            _trial[p] = dead[p] == 0 ? color : Stone.EMPTY;
            if (color == Stone.BLACK) {
                if (dead[p] == 0) { ++area.blackStones; }
                else { ++area.blackRemoved; }
            } else if (color == Stone.WHITE) {
                if (dead[p] == 0) { ++area.whiteStones; }
                else { ++area.whiteRemoved; }
            }
        }
        var counted = new [POINTS]b;
        for (var q = 0; q < POINTS; ++q) {
            if (_trial[q] != Stone.EMPTY || counted[q] != 0) { continue; }
            walk(_trial, q);
            paint(counted, 1);
            if (_borders == Stone.BLACK) { area.blackTerritory += _size; }
            else if (_borders == Stone.WHITE) { area.whiteTerritory += _size; }
        }
        return area;
    }
}
