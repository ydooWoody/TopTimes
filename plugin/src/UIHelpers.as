// ===================== UIHelpers.as =====================
// UI utilities: colors, formatting, time parsing, and UI state management.
// ========================================================

// ----- COLORS -----
string ColorRank1  = "\\$0F0"; // lime
string ColorRank2  = "\\$FD0"; // gold
string ColorRank3  = "\\$CCC"; // silver
string ColorRank4  = "\\$B73"; // bronze

// Resolve color for Top N (0=Top1)
string GetRankColor(uint idx) {
    switch (idx) {
        case 0: return ColorRank1;
        case 1: return ColorRank2;
        case 2: return ColorRank3;
        case 3: return ColorRank4;
    }
    return "";
}


// ----- FORMATTING -----
string Pad2(uint32 n) { return (n < 10 ? "0" : "") + tostring(n); }

string Pad3(uint32 n) {
    if (n < 10)  return "00" + tostring(n);
    if (n < 100) return "0"  + tostring(n);
    return tostring(n);
}

string FormatTime(uint32 time) {
    uint32 seconds = (time / 1000) % 60;
    uint32 minutes = (time / 1000 / 60) % 60;
    uint32 hours   = (time / 1000 / 60 / 60);

    string s;
    if (hours > 0)
        s += Pad2(hours) + ":";

    s += Pad2(minutes) + ":"
       + Pad2(seconds) + "."
       + Pad3(time % 1000);

    return s;
}

// Replace the first {rank} token, or append the rank if absent.
string FormatRankLabel(uint indexZero, const string &in templateStr) {
    string label = templateStr;
    int pos = label.IndexOf("{rank}");
    const int tokenLen = 6;
    string rankStr = tostring(indexZero + 1);

    if (pos < 0) {
        // if user nuked the token, just append rank
        return label + " " + rankStr;
    }

    string before = label.SubStr(0, pos);
    string after  = label.SubStr(pos + tokenLen);
    return before + rankStr + after;
}

string FormatDelta(int delta) {
    string sign = delta >= 0 ? "+" : "-";
    int d = Math::Abs(delta);
    return sign + FormatTime(uint(d));
}

// Parse exact milliseconds. Partial edits and malformed targets have no delta.
uint ParseTimeToMs(const string &in str) {
    string value = str.Trim();
    if (value.Length == 0 || value.Length > 20) return 0;
    string[] parts = value.Split(":");
    if (parts.Length == 0 || parts.Length > 3) return 0;
    uint64 seconds = 0;
    uint ms = 0;
    for (uint i = 0; i < parts.Length; i++) {
        string part = parts[i];
        if (part.Length == 0) return 0;
        uint unit = 0;
        uint scale = 0;
        for (int j = 0; j < part.Length; j++) {
            string ch = part.SubStr(j, 1);
            if (ch == "." && i == parts.Length - 1 && j > 0 && j + 1 < part.Length && scale == 0) {
                scale = 1000;
                continue;
            }
            if (ch < "0" || ch > "9") return 0;
            uint digit = uint(Text::ParseInt(ch));
            if (scale > 0) {
                if (scale == 1) return 0;
                scale /= 10;
                ms += digit * scale;
            } else {
                unit = unit * 10 + digit;
                if (unit > 2147483) return 0;
            }
        }
        if (i > 0 && unit >= 60) return 0;
        seconds = 60 * seconds + unit;
    }
    uint64 total = seconds * 1000 + ms;
    return total <= 2147483647 ? uint(total) : 0;
}
