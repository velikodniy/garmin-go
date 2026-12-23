import Toybox.Application;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Time;
import Toybox.WatchUi;

class PocketGoApp extends Application.AppBase {
    private var _session as GameSession;

    function initialize() {
        AppBase.initialize();
        Math.srand(Time.now().value());
        _session = new GameSession("game.v1");
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        return [new BoardView(_session), new BoardInput(_session)];
    }

    function onStop(state as Dictionary?) as Void {
        _session.hide();
    }
}
