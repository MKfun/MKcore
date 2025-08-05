#include <amxmodx>
#include <amxmisc>

#define PLUGIN "MKcore"
#define VERSION "4.6" 
#define AUTHOR "spbog"

#define STATS_FILE "mk_stats.txt"

new Trie:g_tKills;
new Trie:g_tDeaths;
new Trie:g_tNames;
new Array:g_aPlayers;
new g_szMotdBody[4096]; 

public plugin_init() {
    register_plugin(PLUGIN, VERSION, AUTHOR);
    
    g_tKills = TrieCreate();
    g_tDeaths = TrieCreate();
    g_tNames = TrieCreate();
    g_aPlayers = ArrayCreate(32, 1);
    
    LoadStatsFromFile();
    
    register_message(get_user_msgid("DeathMsg"), "message_DeathMsg");
    
    register_clcmd("say", "handle_say");
    register_clcmd("say_team", "handle_say");
}

public plugin_end() {
    SaveStatsToFile();
    
    TrieDestroy(g_tKills);
    TrieDestroy(g_tDeaths);
    TrieDestroy(g_tNames);
    ArrayDestroy(g_aPlayers);
}

public handle_say(id) {
    new szSaid[192];
    read_args(szSaid, charsmax(szSaid));
    remove_quotes(szSaid);

    new szCmd[32];
    new szArgs[160];
    parse(szSaid, szCmd, charsmax(szCmd), szArgs, charsmax(szArgs));

    if (equal(szCmd, "/me")) {
        new iTarget = id;
        if (szArgs[0] != 0) {
            iTarget = find_player("a", szArgs);
            if (iTarget == 0) {
                client_print(id, print_chat, "[Stats] Игрок '%s' не найден.", szArgs);
                return PLUGIN_HANDLED;
            }
        }
        ShowStatsMOTD(id, iTarget);
        return PLUGIN_HANDLED;
    }
    
    if (equal(szCmd, "/top")) {
        ShowTop15MOTD(id);
        return PLUGIN_HANDLED;
    }
    
    return PLUGIN_CONTINUE;
}

public message_DeathMsg(msg_id, msg_dest, id) {
    new iKiller = get_msg_arg_int(1);
    new iVictim = get_msg_arg_int(2);
    
    if (iVictim < 1 || iVictim > 32) {
        return;
    }
    
    new szVictimSteamID[32];
    get_user_authid(iVictim, szVictimSteamID, charsmax(szVictimSteamID));
    IncrementPlayerStat(szVictimSteamID, g_tDeaths, 1);
    
    if (iKiller > 0 && iKiller <= 32 && iKiller != iVictim) {
        new szKillerSteamID[32];
        get_user_authid(iKiller, szKillerSteamID, charsmax(szKillerSteamID));
        IncrementPlayerStat(szKillerSteamID, g_tKills, 1);
    }
}

public client_putinserver(id) {
    new szSteamID[32];
    new szName[32];
    get_user_authid(id, szSteamID, charsmax(szSteamID));
    get_user_name(id, szName, charsmax(szName));
    
    if (szSteamID[0] != 0) {
        if (FindStringInArray(g_aPlayers, szSteamID) == -1) {
            ArrayPushString(g_aPlayers, szSteamID);
        }
        TrieSetString(g_tNames, szSteamID, szName);
    }
}

public client_disconnected(id) {
    new szSteamID[32];
    new szName[32];
    get_user_authid(id, szSteamID, charsmax(szSteamID));
    get_user_name(id, szName, charsmax(szName));
    
    if (szSteamID[0] != 0 && szName[0] != 0) {
        TrieSetString(g_tNames, szSteamID, szName);
    }
}

stock ShowStatsMOTD(id_requester, id_target) {
    new szTargetName[32];
    new szTargetSteamID[32];
    get_user_name(id_target, szTargetName, charsmax(szTargetName));
    get_user_authid(id_target, szTargetSteamID, charsmax(szTargetSteamID));
    
    new iKills, iDeaths;
    TrieGetCell(g_tKills, szTargetSteamID, iKills);
    TrieGetCell(g_tDeaths, szTargetSteamID, iDeaths);
    
    new Float:fKD_Ratio = (iDeaths > 0) ? (float(iKills) / float(iDeaths)) : float(iKills);
    new Float:fKD_Percent = (iKills + iDeaths > 0) ? ((float(iKills) / float(iKills + iDeaths)) * 100.0) : 0.0;
    
    format(g_szMotdBody, charsmax(g_szMotdBody), "Статистика игрока: %s^n====================================^nУбийства .... : %d^nСмерти ...... : %d^nK/D Ratio ... : %.2f^nK/D %% ........ : %.2f%%", szTargetName, iKills, iDeaths, fKD_Ratio, fKD_Percent);
    
    show_motd(id_requester, g_szMotdBody, "Статистика игрока");
}

stock ShowTop15MOTD(id) {
    ArraySort(g_aPlayers, "SortByKills");
    
    new iNumPlayers = ArraySize(g_aPlayers);
    new iMax = (iNumPlayers < 15) ? iNumPlayers : 15;
    
    new iLen = format(g_szMotdBody, charsmax(g_szMotdBody), "Топ %d игроков^n---------------------------------------------^n#   Ник              Убийства  Смерти  K/D^n---------------------------------------------^n", iMax);
    
    for (new i = 0; i < iMax; i++) {
        new szSteamID[32], szName[32], szLine[128];
        new iKills, iDeaths;
        
        ArrayGetString(g_aPlayers, i, szSteamID, charsmax(szSteamID));
        
        if (!TrieGetString(g_tNames, szSteamID, szName, charsmax(szName)) || szName[0] == 0) {
            copy(szName, charsmax(szName), szSteamID);
        }
        
        TrieGetCell(g_tKills, szSteamID, iKills);
        TrieGetCell(g_tDeaths, szSteamID, iDeaths);
        
        new Float:fKD_Ratio = (iDeaths > 0) ? (float(iKills) / float(iDeaths)) : float(iKills);
        
        format(szLine, charsmax(szLine), "%d%s%-17s %-8d %-7d %.2f", i + 1, (i < 9) ? ".  " : ". ", szName, iKills, iDeaths, fKD_Ratio);
        iLen += format(g_szMotdBody[iLen], charsmax(g_szMotdBody) - iLen, "%s^n", szLine);
    }
    
    show_motd(id, g_szMotdBody, "Топ 15 игроков");
}

public SortByKills(Array:arr, item1, item2) {
    new szSteam1[32], szSteam2[32];
    new kills1, kills2;
    
    ArrayGetString(arr, item1, szSteam1, charsmax(szSteam1));
    ArrayGetString(arr, item2, szSteam2, charsmax(szSteam2));
    
    TrieGetCell(g_tKills, szSteam1, kills1);
    TrieGetCell(g_tKills, szSteam2, kills2);
    
    if (kills1 > kills2) return -1;
    if (kills1 < kills2) return 1;
    return 0;
}

stock IncrementPlayerStat(const szSteamID[], Trie:hStatTrie, iAmount) {
    if (szSteamID[0] == 0) {
        return;
    }
    
    if (FindStringInArray(g_aPlayers, szSteamID) == -1) {
        ArrayPushString(g_aPlayers, szSteamID);
    }
    
    new iCurrentValue;
    TrieGetCell(hStatTrie, szSteamID, iCurrentValue);
    iCurrentValue += iAmount;
    TrieSetCell(hStatTrie, szSteamID, iCurrentValue);
}

public LoadStatsFromFile() {
    new szFilePath[256];
    get_localinfo("amxx_datadir", szFilePath, charsmax(szFilePath));
    format(szFilePath, charsmax(szFilePath), "%s/%s", szFilePath, STATS_FILE);
    
    new file = fopen(szFilePath, "rt");
    if (!file) {
        log_amx("Файл статистики '%s' не найден.", STATS_FILE);
        return;
    }
    
    new szLine[256], szSteamID[35], szName[35], szStatsPart[32], szKills[12], szDeaths[12];
    new iKills, iDeaths, iPlayerCount = 0;
    
    while (fgets(file, szLine, charsmax(szLine))) {
        trim(szLine);
        if (szLine[0] == 0) continue;

        new iPos = strfind(szLine, " ^"");
        if (iPos == -1) continue; 
        
        copy(szSteamID, iPos, szLine);
        
        new szRest[128];
        copy(szRest, charsmax(szRest), szLine[iPos + 2]);
        
        iPos = strfind(szRest, "^" ");
        if (iPos == -1) continue;
        
        copy(szName, iPos, szRest);
        copy(szStatsPart, charsmax(szStatsPart), szRest[iPos + 2]);
        
        parse(szStatsPart, szKills, charsmax(szKills), szDeaths, charsmax(szDeaths));

        if (szSteamID[0] != 0) {
            iKills = str_to_num(szKills);
            iDeaths = str_to_num(szDeaths);
            TrieSetCell(g_tKills, szSteamID, iKills);
            TrieSetString(g_tNames, szSteamID, szName);
            TrieSetCell(g_tDeaths, szSteamID, iDeaths);
            
            if (FindStringInArray(g_aPlayers, szSteamID) == -1) {
                ArrayPushString(g_aPlayers, szSteamID);
            }
            iPlayerCount++;
        }
    }
    
    fclose(file);
    log_amx("Загружена статистика для %d игроков.", iPlayerCount);
}

public SaveStatsToFile() {
    new szFilePath[256];
    get_localinfo("amxx_datadir", szFilePath, charsmax(szFilePath));
    format(szFilePath, charsmax(szFilePath), "%s/%s", szFilePath, STATS_FILE);
    
    new file = fopen(szFilePath, "wt");
    if (!file) {
        log_amx("Не удалось открыть файл статистики '%s'.", STATS_FILE);
        return;
    }
    
    new szSteamID[32], szName[32], iKills, iDeaths;
    new iPlayerCount = ArraySize(g_aPlayers);
    
    for (new i = 0; i < iPlayerCount; i++) {
        ArrayGetString(g_aPlayers, i, szSteamID, charsmax(szSteamID));
        TrieGetString(g_tNames, szSteamID, szName, charsmax(szName));
        TrieGetCell(g_tKills, szSteamID, iKills);
        TrieGetCell(g_tDeaths, szSteamID, iDeaths);
        
        fprintf(file, "%s ^"%s^" %d %d^n", szSteamID, szName, iKills, iDeaths);
    }
    
    fclose(file);
    log_amx("Статистика для %d игроков сохранена.", iPlayerCount);
}

stock FindStringInArray(Array:hArray, const szSearch[]) {
    new size = ArraySize(hArray);
    new szBuffer[32];
    
    for (new i = 0; i < size; i++) {
        ArrayGetString(hArray, i, szBuffer, charsmax(szBuffer));
        if (equal(szBuffer, szSearch)) {
            return i;
        }
    }
    
    return -1;
}
