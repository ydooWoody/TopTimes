// Debug window showing recent log entries.
void RenderDebugWindow() {
    if (!S_ShowDebugWindow) return;

    if (!UI::Begin("TopTimes Debug", S_ShowDebugWindow)) {
        UI::End();
        return;
    }

    for (uint i = 0; i < g_State.debugLog.Length; i++)
        UI::Text(g_State.debugLog[i]);

    UI::End();
}
