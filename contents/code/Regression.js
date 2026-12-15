.pragma library

// Linear regression (Ordinary Least Squares): y = m*x + b
function fitLinear(points) {
    var n = points.length;
    if (n === 0) return { m: 0, b: 0, mse: 0, evalAt: function() { return 0; } };
    if (n === 1) {
        var y0 = points[0].y;
        return { m: 0, b: y0, mse: 0, evalAt: function() { return Math.max(0, y0); } };
    }

    var sumX = 0, sumY = 0, sumXY = 0, sumXX = 0;
    for (var i = 0; i < n; i++) {
        var x = points[i].x;
        var y = points[i].y;
        sumX += x;
        sumY += y;
        sumXY += x * y;
        sumXX += x * x;
    }
    var denom = n * sumXX - sumX * sumX;
    var m = denom !== 0 ? (n * sumXY - sumX * sumY) / denom : 0;
    var b = (sumY - m * sumX) / n;

    var err = 0;
    for (var j = 0; j < n; j++) {
        var pred = Math.max(0, m * points[j].x + b);
        var diff = points[j].y - pred;
        err += diff * diff;
    }

    return {
        type: "linear",
        m: m,
        b: b,
        mse: err / n,
        evalAt: function(xVal) {
            return Math.max(0, m * xVal + b);
        }
    };
}

// Damped Holt double-exponential smoothing curve + smooth quadratic blend
// Captures non-linear curvature across history while damping future projection so it stays realistic.
function fitSmoothCurve(points) {
    var n = points.length;
    if (n < 3) return fitLinear(points);

    var alpha = 0.42;
    var beta = 0.24;
    var phi = 0.88; // damping factor for future steps

    var level = points[0].y;
    var trend = (points[Math.min(2, n - 1)].y - points[0].y) / Math.min(2, n - 1);
    var fitted = [Math.max(0, level)];
    var err = 0;

    for (var i = 1; i < n; i++) {
        var y = points[i].y;
        var prevLevel = level;
        var forecastOne = prevLevel + phi * trend;
        var diff = y - Math.max(0, forecastOne);
        err += diff * diff;

        level = alpha * y + (1 - alpha) * (prevLevel + phi * trend);
        trend = beta * (level - prevLevel) + (1 - beta) * phi * trend;
        fitted.push(Math.max(0, level));
    }

    var lastX = points[n - 1].x;
    return {
        type: "curve",
        m: trend,
        mse: err / (n - 1),
        fittedValues: fitted,
        evalAt: function(xVal) {
            var idx = Math.round(xVal);
            if (idx >= 0 && idx < fitted.length) {
                return fitted[idx];
            }
            var h = xVal - lastX;
            if (h <= 0) return fitted[0];
            // Sum of geometric damping series phi + phi^2 + ... + phi^h
            var geomSum = phi * (1 - Math.pow(phi, h)) / (1 - phi);
            return Math.max(0, level + geomSum * trend);
        }
    };
}

function computeForecast(points, projectionDays, fitMode, baseDate, isPerSession) {
    var n = points ? points.length : 0;
    var horizon = Math.max(2, projectionDays || 5);
    if (n === 0) {
        return {
            chosenModel: "linear",
            slope: 0,
            fittedPoints: [],
            forecastPoints: [],
            forecastAvg: 0
        };
    }

    var lin = fitLinear(points);
    var cur = fitSmoothCurve(points);
    var model = lin;

    if (fitMode === "curve" || fitMode === "smooth") {
        model = cur;
    } else if (fitMode === "auto") {
        // Pick curve if it meaningfully improves MSE over linear (with small parsimony margin)
        model = (n >= 4 && cur.mse < lin.mse * 0.92) ? cur : lin;
    }

    var fittedPts = [];
    for (var i = 0; i < n; i++) {
        fittedPts.push({
            x: points[i].x,
            label: points[i].label,
            y: Math.round(model.evalAt(points[i].x) * 10) / 10
        });
    }

    var now = baseDate ? new Date(baseDate.getTime()) : new Date();
    now.setHours(12, 0, 0, 0);
    var lastX = points[n - 1].x;
    var forecastPts = [];
    var sumForecast = 0;

    for (var step = 1; step <= horizon; step++) {
        var fx = lastX + step;
        var fy = Math.round(model.evalAt(fx) * 10) / 10;
        var lbl = "";
        if (isPerSession) {
            lbl = "+" + step;
        } else {
            var fd = new Date(now.getTime());
            fd.setDate(fd.getDate() + step);
            var m = fd.getMonth() + 1;
            var d = fd.getDate();
            lbl = (d < 10 ? "0" + d : d) + "/" + (m < 10 ? "0" + m : m);
        }
        sumForecast += fy;
        forecastPts.push({
            x: fx,
            label: lbl,
            y: fy
        });
    }

    return {
        chosenModel: model.type,
        slope: lin.m,
        fittedPoints: fittedPts,
        forecastPoints: forecastPts,
        forecastAvg: Math.round((sumForecast / horizon) * 10) / 10
    };
}
