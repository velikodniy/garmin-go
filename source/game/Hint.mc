import Toybox.Lang;

module HintReason {
    const PASS = 0;
    const CAPTURE = 1;
    const RESCUE = 2;
    const MULTI_ATARI = 3;
    const ATARI = 4;
    const POCKET = 5;
    const REINFORCE = 6;
    const CONNECT = 7;
    const LIBERTIES = 8;
}

class HintNotice {
    private var _target as Number?;
    private var _reason as Number;
    private var _liberties as Number;

    function initialize(target as Number?, reason as Number, liberties as Number) {
        _target = target;
        _reason = reason;
        _liberties = liberties;
    }

    function target() as Number? { return _target; }
    function reason() as Number { return _reason; }
    function liberties() as Number { return _liberties; }

    static function fromBot(bot as GoBot) as HintNotice {
        var point = bot.choice();
        var facts = bot.choiceFacts();
        if (point == Action.PASS || facts == null) {
            return new HintNotice(null, HintReason.PASS, 0);
        }
        return new HintNotice(point, classify(facts), facts.liberties);
    }

    static function fromChoice(game as GoGame, point as Number) as Number or HintNotice {
        if (point == Action.PASS) {
            return new HintNotice(null, HintReason.PASS, 0);
        }
        var facts = new MoveFacts();
        var status = game.board.probe(game.turn, point, facts);
        if (status != MoveStatus.OK) { return status; }
        return new HintNotice(point, classify(facts), facts.liberties);
    }

    static function classify(facts as MoveFacts) as Number {
        if (facts.captures > 0) { return HintReason.CAPTURE; }
        if (facts.rescues > 0) { return HintReason.RESCUE; }
        if (facts.threats > 1) { return HintReason.MULTI_ATARI; }
        if (facts.threats > 0) { return HintReason.ATARI; }
        if (facts.pockets > 0 && facts.liberties >= 3) { return HintReason.POCKET; }
        if (facts.reinforces && facts.liberties >= 3) { return HintReason.REINFORCE; }
        if (facts.friendlyGroups > 1) { return HintReason.CONNECT; }
        return HintReason.LIBERTIES;
    }
}
