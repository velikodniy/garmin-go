import Toybox.Lang;
import Toybox.WatchUi;

class Notice {
    static const STATUS = 0;
    static const DISPUTE = 1;
    static const INVALID_SAVE = 2;
    static const HINT = 3;

    var kind as Number;
    var code as Number;
    var hint as HintNotice?;

    private function initialize(noticeKind as Number, statusCode as Number, hintNotice as HintNotice?) {
        kind = noticeKind;
        code = statusCode;
        hint = hintNotice;
    }

    static function fromStatus(statusCode as Number) as Notice {
        return new Notice(STATUS, statusCode, null);
    }

    static function dispute() as Notice {
        return new Notice(DISPUTE, MoveStatus.OK, null);
    }

    static function invalidSave() as Notice {
        return new Notice(INVALID_SAVE, MoveStatus.OK, null);
    }

    static function fromHint(hintNotice as HintNotice) as Notice {
        return new Notice(HINT, MoveStatus.OK, hintNotice);
    }

    static function hintText(hintNotice as HintNotice) as String {
        switch (hintNotice.reason()) {
            case HintReason.PASS:
                return WatchUi.loadResource(Rez.Strings.HintPass) as String;
            case HintReason.CAPTURE:
                return WatchUi.loadResource(Rez.Strings.HintCapture) as String;
            case HintReason.RESCUE:
                return WatchUi.loadResource(Rez.Strings.HintRescue) as String;
            case HintReason.MULTI_ATARI:
                return WatchUi.loadResource(Rez.Strings.HintMultiAtari) as String;
            case HintReason.ATARI:
                return WatchUi.loadResource(Rez.Strings.HintAtari) as String;
            case HintReason.POCKET:
                return WatchUi.loadResource(Rez.Strings.HintPocket) as String;
            case HintReason.REINFORCE:
                return WatchUi.loadResource(Rez.Strings.HintReinforce) as String;
            case HintReason.CONNECT:
                return WatchUi.loadResource(Rez.Strings.HintConnect) as String;
            default:
                return Lang.format(WatchUi.loadResource(Rez.Strings.HintLiberties) as String,
                                   [hintNotice.liberties().toString()]);
        }
    }
}
