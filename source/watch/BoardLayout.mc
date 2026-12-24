import Toybox.Lang;

module BoardLayout {
    const CENTER = 120;
    const STEP = 18;
    const FIRST = CENTER - STEP * (SIDE / 2);
    const LAST = FIRST + STEP * (SIDE - 1);
    const EDGE = FIRST - STEP / 2;
    const LIMIT = EDGE + SIDE * STEP;

    function pointAt(x as Number, y as Number) as Number {
        if (x < EDGE || x >= LIMIT || y < EDGE || y >= LIMIT) { return -1; }
        return ((y - EDGE) / STEP) * SIDE + (x - EDGE) / STEP;
    }

    function pixel(index as Number) as Number {
        return FIRST + index * STEP;
    }
}
