import Toybox.Application.Storage;
import Toybox.Lang;
import Toybox.Timer;
import Toybox.WatchUi;

module BoardMode {
    const RESTORING = 0;
    const NOTICE = 1;
    const RESULT = 2;
    const FINDING_HINT = 3;
    const WHITE_TURN = 4;
    const READY = 5;
}

class GameSession {
    private var _saveKey as String;
    // The per-value limit includes serialization overhead. An oversized write
    // can terminate the app before StorageFullException is raised.
    private const MAX_ACTIONS = 32 * 1024 - 64;

    var game as GoGame = new GoGame();
    var notSaved as Boolean = false;
    var cursor as Number = POINTS / 2;
    var aiming as Boolean = false;
    var notice as Notice?;
    var difficulty as Number = Difficulty.EASY;
    private var _findingHint as Boolean = false;
    private var _visible as Boolean = false;
    private var _timer as Timer.Timer?;
    private var _bot as GoBot?;
    private var _replay as GameReplay?;

    function initialize(saveKey as String) {
        _saveKey = saveKey;
        var level = Storage.getValue(_saveKey + ".difficulty");
        if (level instanceof Number && level >= Difficulty.EASY && level <= Difficulty.HARD) {
            difficulty = level;
        }
        var saved = Storage.getValue(_saveKey);
        if (saved instanceof ByteArray) {
            if (saved.size() > 0) { _replay = new GameReplay(saved); }
        } else if (saved != null) {
            clearInvalidSave();
        }
    }

    private function clearInvalidSave() as Void {
        notice = Notice.invalidSave();
        Storage.deleteValue(_saveKey);
    }

    function setDifficulty(level as Number) as Boolean {
        difficulty = level;
        try {
            Storage.setValue(_saveKey + ".difficulty", level);
            return true;
        } catch (e instanceof Lang.StorageFullException) {
            return false;
        }
    }

    private function save() as Void {
        if (game.record.size() > MAX_ACTIONS) {
            notSaved = true;
            return;
        }
        try {
            Storage.setValue(_saveKey, game.record);
            notSaved = false;
        } catch (e instanceof Lang.StorageFullException) {
            notSaved = true;
        }
    }

    function show() as Void {
        _visible = true;
        schedule();
    }

    function hide() as Void {
        _visible = false;
        stopScan();
    }

    function interactionMode() as Number {
        if (_replay != null) { return BoardMode.RESTORING; }
        if (notice != null) { return BoardMode.NOTICE; }
        if (game.phase == Phase.RESULT) { return BoardMode.RESULT; }
        if (_findingHint) { return BoardMode.FINDING_HINT; }
        if (game.phase == Phase.PLAY && game.turn == Stone.WHITE) { return BoardMode.WHITE_TURN; }
        return BoardMode.READY;
    }

    function isMarking() as Boolean {
        return game.phase == Phase.MARK;
    }

    function cursorStone() as Number {
        return game.stoneAt(cursor);
    }

    function cursorDead() as Boolean {
        return game.isDead(cursor);
    }

    function cursorLiberties() as Number {
        return game.libertiesAt(cursor);
    }

    function requestHint() as Void {
        if (interactionMode() != BoardMode.READY || game.phase != Phase.PLAY) { return; }
        _findingHint = true;
        WatchUi.requestUpdate();
        schedule();
    }

    function cancelHint() as Void {
        stopScan();
        _findingHint = false;
        WatchUi.requestUpdate();
    }

    function aim(point as Number) as Void {
        if (point < 0 || interactionMode() != BoardMode.READY) { return; }
        cursor = point;
        aiming = true;
        WatchUi.requestUpdate();
    }

    function move(delta as Number) as Void {
        var row = cursor / SIDE;
        var col = cursor % SIDE;
        if (aiming) { col = (col + delta + SIDE) % SIDE; }
        else { row = (row + delta + SIDE) % SIDE; }
        cursor = row * SIDE + col;
        WatchUi.requestUpdate();
    }

    function cancelAim() as Void {
        aiming = false;
        WatchUi.requestUpdate();
    }

    function dismiss(accept as Boolean) as Void {
        var current = notice;
        var target = (accept && current != null && current.hint != null) ? (current.hint as HintNotice).target() : null;
        notice = null;
        if (target != null) { aim(target); }
        else { WatchUi.requestUpdate(); }
        schedule();
    }

    function newGame() as Void {
        stopScan();
        _replay = null;
        _findingHint = false;
        game = new GoGame();
        cursor = POINTS / 2;
        aiming = false;
        notice = null;
        save();
        WatchUi.requestUpdate();
    }

    function submit(action as Number) as Void {
        var disputed = action == Action.AGREE && !GoBot.accepts(game);
        var status = game.apply(disputed ? Action.RESUME : action);
        if (status == MoveStatus.OK) {
            aiming = false;
            notice = disputed ? Notice.dispute() : null;
            save();
        } else {
            notice = Notice.fromStatus(status);
        }
        WatchUi.requestUpdate();
        schedule();
    }

    private function schedule() as Void {
        if (!_visible || _timer != null) { return; }
        var mode = interactionMode();
        if (mode == BoardMode.RESTORING) {
            var loader = new Timer.Timer();
            _timer = loader;
            loader.start(method(:onRestore), 50, true);
        } else if (mode == BoardMode.WHITE_TURN || mode == BoardMode.FINDING_HINT) {
            var level = mode == BoardMode.FINDING_HINT ? Difficulty.HARD : difficulty;
            _bot = new GoBot(game, level);
            var timer = new Timer.Timer();
            _timer = timer;
            timer.start(method(:onTick), level == Difficulty.HARD ? 50 : 80, true);
        }
    }

    function onRestore() as Void {
        var replay = _replay;
        if (!_visible || _timer == null || replay == null) { return; }
        if (!replay.step()) { return; }
        stopScan();
        _replay = null;
        var restored = replay.result;
        if (restored == null) { clearInvalidSave(); }
        else { game = restored; }
        WatchUi.requestUpdate();
        schedule();
    }

    private function stopScan() as Void {
        if (_timer != null) { (_timer as Timer.Timer).stop(); }
        _timer = null;
        _bot = null;
    }

    function onTick() as Void {
        var bot = _bot;
        if (!_visible || bot == null) { return; }
        var mode = interactionMode();
        if (mode != BoardMode.WHITE_TURN && mode != BoardMode.FINDING_HINT) { return; }
        if (!bot.step()) { return; }
        stopScan();
        if (mode == BoardMode.FINDING_HINT) {
            _findingHint = false;
            notice = Notice.fromHint(HintNotice.fromBot(bot));
            WatchUi.requestUpdate();
        } else {
            submit(bot.choice());
        }
    }
}
