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
