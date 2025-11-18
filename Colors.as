// ===================== Colors.as =====================
// Centralized color palette for theme + rank colors.
// All user-editable via settings.
// ======================================================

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


