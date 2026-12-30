// Keep finish details in the in-game debug window, out of shared logs.
void Log(const string &in msg) {
    g_State.AddDebug(msg);
}

void RenderDebugWindow() {
    if (!S_ShowDebugWindow) return;
    if (UI::Begin("TopTimes Debug", S_ShowDebugWindow)) {
        if (g_CleaningImports) UI::Text("Removing imported times...");
        UI::ListClipper clipper;
        clipper.Begin(int(g_State.debugLog.Length));
        while (clipper.Step()) {
            for (int i = clipper.DisplayStart; i < clipper.DisplayEnd; i++)
                UI::Text(g_State.debugLog[i]);
        }
    }
    UI::End();
}
