// AssetLayer Explorer Patch
// Logo toggle + Daily Transactions chart/counter fix
(function () {
    var STATS_HOST = "http://34.122.156.96:8150";

    // ——— 1. Logo toggle (expanded vs collapsed sidebar) ———
    var _Q = String.fromCharCode(34);
    var _S = "a[aria-label=" + _Q + "Link to main page" + _Q + "]";
    var _E = _S + " img[src*=" + _Q + "network_logo" + _Q + "]{display:block !important;transform:scale(1.2) !important;transform-origin:center center !important;margin:24px auto !important;max-width:none !important}" + _S + " img[src*=" + _Q + "network_icon" + _Q + "]{display:none !important}";
    var _C = _S + " img[src*=" + _Q + "network_logo" + _Q + "]{display:none !important}" + _S + " img[src*=" + _Q + "network_icon" + _Q + "]{display:block !important;width:48px !important;height:48px !important;max-width:none !important;margin:8px auto !important}";
    var _P = "";

    function _U() {
        var el = document.getElementById("al-state");
        if (!el) return;
        var links = document.querySelectorAll(_S);
        var a = null;
        for (var i = 0; i < links.length; i++) {
            if (links[i].offsetWidth > 0) { a = links[i]; break; }
        }
        if (!a) return;
        var w = a.offsetWidth;
        var s = w > 100 ? _E : _C;
        if (s !== _P) { el.textContent = s; _P = s; }
    }
    setInterval(_U, 400);

    // ——— 2. Fetch interceptor: inject today's txn count into chart data ———
    var origFetch = window.fetch;
    window.fetch = function () {
        var url = arguments[0];
        if (typeof url === "string" && url.indexOf("/api/v1/pages/main") !== -1) {
            return origFetch.apply(this, arguments).then(function (response) {
                return response.clone().json().then(function (data) {
                    return origFetch(STATS_HOST + "/api/v1/counters")
                        .then(function (r) { return r.json(); })
                        .then(function (counters) {
                            var txns24h = "0";
                            var c = counters.counters || [];
                            for (var i = 0; i < c.length; i++) {
                                if (c[i].id === "newTxns24h") { txns24h = c[i].value; break; }
                            }
                            if (data.daily_new_transactions && data.daily_new_transactions.chart) {
                                var today = new Date().toISOString().split("T")[0];
                                var chart = data.daily_new_transactions.chart;
                                var lastDate = chart.length > 0 ? chart[chart.length - 1].date : "";
                                if (lastDate !== today) {
                                    chart.push({ date: today, date_to: today, value: txns24h });
                                } else {
                                    chart[chart.length - 1].value = txns24h;
                                }
                            }
                            return new Response(JSON.stringify(data), {
                                status: response.status,
                                statusText: response.statusText,
                                headers: response.headers
                            });
                        })
                        .catch(function () { return response; });
                }).catch(function () { return response; });
            });
        }
        return origFetch.apply(this, arguments);
    };

    // ——— 3. Patch the "Daily transactions" counter text ———
    var patched = false;
    function patchDaily() {
        if (patched) return;
        fetch(STATS_HOST + "/api/v1/counters")
            .then(function (r) { return r.json(); })
            .then(function (data) {
                var c = data.counters || [];
                var val = "0";
                for (var i = 0; i < c.length; i++) {
                    if (c[i].id === "newTxns24h") { val = c[i].value; break; }
                }
                if (val === "0") return;
                var ps = document.querySelectorAll("p");
                for (var j = 0; j < ps.length; j++) {
                    if (ps[j].textContent.trim() === "Daily transactions") {
                        var labelDiv = ps[j].closest("div");
                        var parent = labelDiv.parentElement;
                        var grandparent = parent.parentElement;
                        var allEls = grandparent.querySelectorAll("p, span, div");
                        for (var k = 0; k < allEls.length; k++) {
                            var e = allEls[k];
                            if (e.innerText && e.innerText.trim() === "0" && e.children.length === 0) {
                                e.textContent = val;
                                patched = true;
                                return;
                            }
                        }
                        break;
                    }
                }
            })
            .catch(function () { });
    }
    setInterval(patchDaily, 2000);
})();
