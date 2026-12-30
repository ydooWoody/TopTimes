void ResetSessionOnMapChange(Json::Value@ root) {
    g_State.sessionId = IndexHistory(root, true) + 1;
    g_State.sessionRunCounter = 0;
}
