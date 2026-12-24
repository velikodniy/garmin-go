import Toybox.Lang;

module BoardLayout {
    var width as Number = 240;
    var height as Number = 240;
    var centerX as Number = 120;
    var centerY as Number = 120;
    var step as Number = 18;
    var firstX as Number = 48;
    var lastX as Number = 192;
    var firstY as Number = 48;
    var lastY as Number = 192;
    var edgeX as Number = 39;
    var limitX as Number = 201;
    var edgeY as Number = 39;
    var limitY as Number = 201;

    function configure(screenWidth as Number, screenHeight as Number) as Void {
        width = screenWidth;
        height = screenHeight;
        centerX = width / 2;
        centerY = height / 2;
        var span = width < height ? width : height;
        step = (span * 3) / 40;
        firstX = centerX - step * (SIDE / 2);
        lastX = firstX + step * (SIDE - 1);
        firstY = centerY - step * (SIDE / 2);
        lastY = firstY + step * (SIDE - 1);
        edgeX = firstX - step / 2;
        limitX = edgeX + SIDE * step;
        edgeY = firstY - step / 2;
        limitY = edgeY + SIDE * step;
    }

    function pointAt(x as Number, y as Number) as Number {
        if (x < edgeX || x >= limitX || y < edgeY || y >= limitY) { return -1; }
        return ((y - edgeY) / step) * SIDE + (x - edgeX) / step;
    }

    function pixelX(col as Number) as Number {
        return firstX + col * step;
    }

    function pixelY(row as Number) as Number {
        return firstY + row * step;
    }
}
