// ===================== UIHelpers.as =====================
// UI utilities: colors, formatting, time parsing, and UI state management.
// ========================================================

// ----- COLORS -----
string ColorRank1  = "\\$0F0"; // lime
string ColorRank2  = "\\$FD0"; // gold
string ColorRank3  = "\\$CCC"; // silver
string ColorRank4  = "\\$B73"; // bronze

string ColorSession = "\\$39F"; // session highlight (unused)
string ColorText    = "\\$FFF";
string ColorBg      = "\\$000";

// Called whenever settings change
void RefreshThemeColors() {

}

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

// Manual replacement of {rank} token in the template (avoid Text::Find).
string FormatRankLabel(uint indexZero, const string &in templateStr) {
    string label = templateStr;
    int pos = -1;

    // simple search for "{rank}"
    const int tokenLen = 6; // "{rank}"
    uint len = label.Length;
    for (uint i = 0; i + tokenLen <= len; i++) {
        if (label.SubStr(i, tokenLen) == "{rank}") {
            pos = int(i);
            break;
        }
    }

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

// Escape ManiaColor codes for UI rendering (turn "$" into "\$").
string EscapeManiaFormatting(const string &in s) {
    string res = "";
    for (uint i = 0; i < uint(s.Length); i++) {
        string ch = s.SubStr(i, 1);
        if (ch == "$") res += "\\$";
        else res += ch;
    }
    return res;
}

// Remove ManiaColor/formatting codes from a string for storage.
// Very simple pass: on '$', skip up to the next 1–3 alnum chars (or a single letter like 's').
string StripManiaFormatting(const string &in s) {
    string res = "";
    uint len = uint(s.Length);
    for (uint i = 0; i < len; i++) {
        string ch = s.SubStr(i, 1);
        if (ch != "$") {
            res += ch;
            continue;
        }
        // Skip the '$' and up to 3 alnum characters (color/format codes)
        uint skipped = 0;
        while (i + 1 < len && skipped < 3) {
            string nxt = s.SubStr(i + 1, 1);
            bool isAlnum = (nxt >= "0" && nxt <= "9") || (nxt >= "A" && nxt <= "Z") || (nxt >= "a" && nxt <= "z");
            if (!isAlnum) break;
            i++;
            skipped++;
        }
    }
    return res;
}


// ----- TIME PARSING -----
// Converts "SS.mmm", "MM:SS.mmm", or "HH:MM:SS.mmm" to milliseconds.
uint ParseTimeToMs(const string &in str) {
    if (str.Length == 0)
        return 0;

    // Basic split on ':'
    string[] parts = str.Split(":");

    int   hours   = 0;
    int   minutes = 0;
    float seconds = 0.0f;

    if (parts.Length == 1) {
        // SS.mmm
        seconds = Text::ParseFloat(parts[0]);
    } else if (parts.Length == 2) {
        // MM:SS.mmm
        minutes = Text::ParseInt(parts[0]);
        seconds = Text::ParseFloat(parts[1]);
    } else if (parts.Length >= 3) {
        // HH:MM:SS.mmm (ignore extras)
        hours   = Text::ParseInt(parts[0]);
        minutes = Text::ParseInt(parts[1]);
        seconds = Text::ParseFloat(parts[2]);
    }

    float totalSec = float(hours * 3600 + minutes * 60) + seconds;
    if (totalSec < 0.0f) totalSec = 0.0f;

    return uint(totalSec * 1000.0f + 0.5f);  // round to ms
}
