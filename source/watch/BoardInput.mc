import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

class BoardInput extends WatchUi.InputDelegate {
    private var _session as GameSession;

    function initialize(session as GameSession) {
        InputDelegate.initialize();
        _session = session;
    }

    function onTap(event as WatchUi.ClickEvent) as Boolean {
        var xy = event.getCoordinates();
        _session.aim(BoardLayout.pointAt(xy[0], xy[1]));
        return true;
    }

    function onKey(event as WatchUi.KeyEvent) as Boolean {
        return handleKey(event.getKey());
    }

    function handleKey(key as WatchUi.Key) as Boolean {
        if (_session.findingHint) {
            if (key == WatchUi.KEY_ESC) {
                _session.cancelHint();
                return true;
            }
            return false;
        }
        if (_session.notice != null) {
            if (key == WatchUi.KEY_ENTER || key == WatchUi.KEY_ESC) {
                _session.dismiss(key == WatchUi.KEY_ENTER);
                return true;
            }
            return false;
        }
        if (key == WatchUi.KEY_ESC) {
            if (_session.aiming) { _session.cancelAim(); }
            else { System.exit(); }
            return true;
        }
        if (_session.isFinished()) {
            if (key == WatchUi.KEY_ENTER || key == WatchUi.KEY_MENU) {
                GameMenu.confirmNew(_session);
                return true;
            }
            return false;
        }
        if (_session.canAim()) {
            if (key == WatchUi.KEY_MENU) {
                GameMenu.open(_session);
                return true;
            }
            if (key == WatchUi.KEY_UP || key == WatchUi.KEY_DOWN) {
                _session.move(key == WatchUi.KEY_UP ? -1 : 1);
                return true;
            }
            if (key == WatchUi.KEY_ENTER) {
                if (_session.aiming) { _session.submit(_session.cursor); }
                else { _session.aim(_session.cursor); }
                return true;
            }
        }
        return false;
    }
}

class GameMenu extends WatchUi.Menu2InputDelegate {
    private var _session as GameSession;

    function initialize(session as GameSession) {
        Menu2InputDelegate.initialize();
        _session = session;
    }

    static function open(session as GameSession) as Void {
        var menu = new WatchUi.Menu2({:title => "Pocket Go"});
        if (session.isMarking()) {
            menu.addItem(new WatchUi.MenuItem("Finish & score", "If White agrees", Action.AGREE, null));
            menu.addItem(new WatchUi.MenuItem("Resume play", "Clears marks", Action.RESUME, null));
        } else {
            var passes = session.game.passes;
            var note = passes == 3 ? "Ends with all alive" :
                       passes == 2 ? "Two passes end play" :
                       passes == 1 ? "Then mark dead" : "Give White a prisoner";
            menu.addItem(new WatchUi.MenuItem("Pass", note, Action.PASS, null));
            menu.addItem(new WatchUi.MenuItem("Hint", "Suggest a move", :hint, null));
        }
        menu.addItem(new WatchUi.MenuItem("Difficulty", DifficultyMenu.label(session.difficulty), :level, null));
        menu.addItem(new WatchUi.MenuItem("New Game", null, :newGame, null));
        WatchUi.pushView(menu, new GameMenu(session), WatchUi.SLIDE_UP);
    }

    static function confirmNew(session as GameSession) as Void {
        WatchUi.pushView(newGameMenu(), new GameMenu(session), WatchUi.SLIDE_UP);
    }

    private static function newGameMenu() as WatchUi.Menu2 {
        var menu = new WatchUi.Menu2({:title => "Replace game?"});
        menu.addItem(new WatchUi.MenuItem("Cancel", null, :cancel, null));
        menu.addItem(new WatchUi.MenuItem("New Game", null, :replace, null));
        return menu;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (id == :level) {
            DifficultyMenu.open(_session, item);
            return;
        }
        if (id == :newGame) {
            WatchUi.switchToView(newGameMenu(), self, WatchUi.SLIDE_UP);
            return;
        }
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        if (id == :replace) {
            _session.newGame();
        } else if (id == :hint) {
            _session.requestHint();
        } else if (id instanceof Number) {
            _session.submit(id);
        }
    }
}

class DifficultyMenu extends WatchUi.Menu2InputDelegate {
    private var _session as GameSession;
    private var _parentItem as WatchUi.MenuItem;

    function initialize(session as GameSession, item as WatchUi.MenuItem) {
        Menu2InputDelegate.initialize();
        _session = session;
        _parentItem = item;
    }

    static function label(level as Number) as String {
        if (level == Difficulty.EASY) { return "Easy"; }
        if (level == Difficulty.MEDIUM) { return "Medium"; }
        return "Hard";
    }

    private static function focusFor(level as Number) as Number {
        if (level == Difficulty.EASY) { return 0; }
        if (level == Difficulty.MEDIUM) { return 1; }
        return 2;
    }

    static function open(session as GameSession, item as WatchUi.MenuItem) as Void {
        var menu = new WatchUi.Menu2({:title => "Difficulty", :focus => focusFor(session.difficulty)});
        menu.addItem(new WatchUi.MenuItem(label(Difficulty.EASY), "Basic moves", Difficulty.EASY, null));
        menu.addItem(new WatchUi.MenuItem(label(Difficulty.MEDIUM), "Group tactics", Difficulty.MEDIUM, null));
        menu.addItem(new WatchUi.MenuItem(label(Difficulty.HARD), "Reads replies", Difficulty.HARD, null));
        WatchUi.pushView(menu, new DifficultyMenu(session, item), WatchUi.SLIDE_LEFT);
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var level = item.getId() as Number;
        var saved = _session.setDifficulty(level);
        _parentItem.setSubLabel(label(level));
        if (saved) {
            WatchUi.popView(WatchUi.SLIDE_RIGHT);
        } else {
            var warning = new WatchUi.Menu2({:title => "Level not saved"});
            warning.addItem(new WatchUi.MenuItem("OK", "Until you exit", :cancel, null));
            WatchUi.switchToView(warning, new GameMenu(_session), WatchUi.SLIDE_IMMEDIATE);
        }
    }
}
