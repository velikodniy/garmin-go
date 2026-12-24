import Toybox.Lang;

class HintNotice {
    private var _target as Number?;
    private var _text as String;

    function initialize(target as Number?, text as String) {
        _target = target;
        _text = text;
    }

    function target() as Number? { return _target; }
    function text() as String { return _text; }

    static function fromChoice(game as GoGame, point as Number) as Number or HintNotice {
        if (point == Action.PASS) {
            return new HintNotice(null, "No clear gain. Hold UP, then pick Pass.");
        }
        var facts = new MoveFacts();
        var status = game.board.probe(game.turn, point, facts);
        if (status != MoveStatus.OK) { return status; }
        return new HintNotice(point, explain(facts));
    }

    private static function explain(facts as MoveFacts) as String {
        if (facts.captures > 0) { return "Take a group's last liberty to capture."; }
        if (facts.rescues > 0) { return "Save a group with just one liberty."; }
        if (facts.threats > 1) { return "Leave groups with one liberty each."; }
        if (facts.threats > 0) { return "Atari: leave a group just one liberty."; }
        if (facts.pockets > 0 && facts.liberties >= 3) { return "Surround an empty point for eye space."; }
        if (facts.reinforces && facts.liberties >= 3) { return "Give a group more than two liberties."; }
        if (facts.friendlyGroups > 1) { return "Join your groups to share liberties."; }
        return "This move gives your group " + facts.liberties + " liberties.";
    }
}
