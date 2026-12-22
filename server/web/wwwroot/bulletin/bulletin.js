(function () {
    var board = document.getElementById("board");
    var rows = board.querySelectorAll("a.row");
    var view = board.querySelector("a.view");
    var selected = document.getElementById("selected");
    var current = null;

    function select(row) {
        if (current) {
            current.className = current.className.replace(" selected", "");
        }
        current = row;
        current.className += " selected";
        if (view) {
            view.href = row.href;
        }
        if (selected) {
            selected.value = row.getAttribute("data-id") || "";
        }
    }

    function attach(row) {
        row.onclick = function () {
            if (row === current || row.className.indexOf("more") >= 0) {
                return true;
            }
            select(row);
            return false;
        };
    }

    for (var i = 0; i < rows.length; i++) {
        attach(rows[i]);
    }
    if (rows.length > 0) {
        select(rows[0]);
    }

    var notice = board.querySelector(".notice");
    if (notice) {
        notice.onclick = function () {
            board.removeChild(notice);
        };
    }
})();
