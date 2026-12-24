(function () {
    var MAX_PEOPLE = 20;
    var BLINK = 300;
    var EDGE = 60;
    var LABEL = 19;
    var map = document.getElementById("map");
    var values = {};
    var labels = [];
    location.hash.substring(1).split("&").forEach(function (pair) {
        var split = pair.indexOf("=");
        values[pair.substring(0, split)] = decodeURIComponent(pair.substring(split + 1));
    });

    function overlaps(a, b) {
        return a.left < b.right && b.left < a.right && a.top < b.bottom && b.top < a.bottom;
    }

    function settle(label, name, step) {
        var offset = label.offsetTop;
        var area = name.getBoundingClientRect();
        while (labels.some(function (other) { return overlaps(area, other); })) {
            offset += step;
            label.style.top = offset + "px";
            area = name.getBoundingClientRect();
        }

        labels.push(area);
    }

    function place(index, columns, rows, scale) {
        var x = Math.round(parseFloat(values["myXpos" + index]) / 100 * columns);
        var y = Math.round(parseFloat(values["myYpos" + index]) / 100 * (index === 1 ? rows : columns));
        if (!(x >= 0 && x < columns && y >= 0 && y < rows)) {
            return null;
        }

        var left = (x + 0.5) * scale;
        var top = (y + 0.5) * scale;
        var person = document.createElement("div");
        var label = document.createElement("span");
        var name = document.createElement("b");
        var low = top > rows * scale - EDGE;
        person.className = "person" + (index === 1 ? " me" : "") + (left < EDGE ? " right" : left > columns * scale - EDGE ? " left" : "") + (low ? " above" : "");
        person.style.left = left + "px";
        person.style.top = top + "px";
        name.appendChild(document.createTextNode(values["myName" + index]));
        person.appendChild(document.createElement("i"));
        person.appendChild(label).appendChild(name);
        map.appendChild(person);
        settle(label, name, low ? -LABEL : LABEL);
        return person;
    }

    var folder = "/map/" + parseInt(values.mapCode, 10) + "/";
    var image = new Image();
    image.onerror = function () {
        document.getElementById("missing").style.display = "block";
    };
    image.onload = function () {
        var room = document.documentElement;
        var columns = image.naturalWidth;
        var rows = image.naturalHeight;
        var scale = Math.max(1, Math.floor(Math.min(room.clientWidth / columns, room.clientHeight / rows)));
        map.style.width = columns * scale + "px";
        map.style.height = rows * scale + "px";
        map.style.left = Math.floor((room.clientWidth - columns * scale) / 2) + "px";
        map.style.top = Math.floor((room.clientHeight - rows * scale) / 2) + "px";
        map.appendChild(image);

        var art = new Image();
        art.className = "art";
        art.onload = function () {
            map.replaceChild(art, image);
        };
        art.src = folder + "art.png";

        var me = place(1, columns, rows, scale);
        for (var i = 2; i <= Math.min(parseInt(values.count, 10), MAX_PEOPLE); i++) {
            place(i, columns, rows, scale);
        }

        if (me) {
            var shown = me.className;
            setInterval(function () {
                me.className = me.className === shown ? shown + " blink" : shown;
            }, BLINK);
        }
    };
    image.src = folder + "plan.png";
})();
