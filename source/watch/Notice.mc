import Toybox.Lang;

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
}
