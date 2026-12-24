(function () {
    var match = /^#\?loginID=([^&]*)&key=([0-9A-F]+)$/.exec(location.hash);
    if (match) {
        document.cookie = "profile=" + match[2] + "; path=/profile";
        location.replace("/profile/" + encodeURIComponent(decodeURIComponent(match[1])));
    }
})();
