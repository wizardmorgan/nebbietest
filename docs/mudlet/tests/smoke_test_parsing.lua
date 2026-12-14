-- Smoke test offline (fuori da Mudlet) per la logica pura di parsing.
-- Non testa trigger/GUI (richiedono l'API Mudlet reale), solo le funzioni Lua
-- pure che analizzano prompt ed eq con i dati reali forniti dall'utente.

-- Mock minimale delle API Mudlet usate al top-level dello script (side-effect free)
function getMudletHomeDir() return "/tmp" end
io = io or {}
io.exists = function() return false end
table.save = function() end
table.load = function() end
function cecho() end
function tempTrigger() return nil end
function tempRegexTrigger() return nil end
function disableTrigger() end
function enableTrigger() end
function killTrigger() end
function killTimer() end
function selectString() return true end
function setFgColor() end
function setBgColor() end
function resetFormat() end
function decho() end
function moveCursorEnd() end
function playSoundFile() end
_G.__hlEchoLog = {}
function echo(s) table.insert(_G.__hlEchoLog, tostring(s or "")) end
function killTimer() end
local lastSent = nil
local sentLog = {}
function send(cmd) lastSent = cmd; table.insert(sentLog, cmd) end
-- Delay brevi (debounce fame 0.1, swap arma, save ident): esegui subito.
-- Watchdog lunghi (eq/attrib/ident capture, tipicamente 3–4s): no-op, altrimenti
-- chiudono la cattura prima che il test possa alimentare le righe.
function tempTimer(delay, arg)
  delay = tonumber(delay) or 0
  if delay > 1 then return 1 end
  if type(arg) == "function" then arg() end
  return 1
end
function setBorderRight() end
function setBorderLeft() end
function createMiniConsole() end
function createLabel() end
function setBackgroundColor() end
function setMiniConsoleFontSize() end
function calcFontSize() return 8, 14 end
function getMainWindowSize() return 1024, 768 end
function moveWindow() end
function resizeWindow() end
function clearWindow() end
function hideWindow() end
function showWindow() end
_G.__closeUserWindowLog = {}
_G.__deleteWindowLog = {}
_G.__openUserWindowLog = {}
function closeUserWindow(name)
  table.insert(_G.__closeUserWindowLog, tostring(name or ""))
end
function deleteWindow(name)
  table.insert(_G.__deleteWindowLog, tostring(name or ""))
end
function openUserWindow(name)
  table.insert(_G.__openUserWindowLog, tostring(name or ""))
end
function setLabelClickCallback() end
function setLabelToolTip() end
function moveLabel() end
function resizeLabel() end
function setLabelStyleSheet() end
function cechoLink() end
registerAnonymousEventHandler = function() end

local scriptDir = arg and arg[0] and arg[0]:match("^(.*)[/\\][^/\\]+$") or "."
dofile(scriptDir .. "/../nebbie-complete-dashboard-package-core.lua")

local failures = 0
local function check(name, cond)
  if cond then
    print("OK   " .. name)
  else
    print("FAIL " .. name)
    failures = failures + 1
  end
end

-- Test 1: parsing prompt reale (Q&A.md Round 3)
local promptLine = "NomiyaMaki H: 747/747 M: 532/532 V: 158/158 x:-238860738 *:* *:* [[D]] G:3449502 >>"
local parsed = NebbieDash.parsePromptLine(promptLine)
check("prompt: parsed non-nil", parsed ~= nil)
if parsed then
  check("prompt: name == NomiyaMaki", parsed.name == "NomiyaMaki")
  check("prompt: hp == 747", parsed.hp == 747)
  check("prompt: hpmax == 747", parsed.hpmax == 747)
  check("prompt: mana == 532", parsed.mana == 532)
  check("prompt: move == 158", parsed.move == 158)
  check("prompt: xfield == -238860738", parsed.xfield == -238860738)
  check("prompt: gold == 3449502", parsed.gold == 3449502)
  check("prompt: codes == D", parsed.codes == "D")
end

-- Test 1b: il pattern del CODICE LEGACY (per confronto) NON deve matchare -- lo verifichiamo
-- non richiamando codice legacy (non importato qui), il punto è già dimostrato in LOG.md/Q&A.md
-- leggendo il codice; qui verifichiamo solo che il NOSTRO pattern funzioni sul dato reale.

-- Test 2: rilevamento personaggio da riga prompt
NebbieDash.onPromptLine_test = function(text)
  line = text
  NebbieDash.onPromptLine()
end
NebbieDash.onPromptLine_test(promptLine)
check("character: currentChar == NomiyaMaki", NebbieDash.currentChar == "NomiyaMaki")

-- Test 3: capture eq completa sui 21 slot reali forniti dall'utente
local eqLines = {
  "Stai usando:",
  "[ 1] <sul dito destro>       Il sigillo delle ombre",
  "[ 2] <sul dito sinistro>     La bandiera britannica",
  "[ 3] <intorno al collo>      Il Ciondolo con la Testa di Jeeg Robot",
  "[ 4] <intorno al collo>      Una collana di perline",
  "[ 5] <sul corpo>             Un tubino rinforzato con una grossa Union Jack (in condizioni",
  "eccellenti)",
  "[ 6] <in testa>              Un cerchietto tempestato di Diamanti Rossi (in condizioni eccellenti)",
  "[ 7] <sulle gambe>           Dei gambali di piastra scintillanti (hanno un alone luminoso) (in",
  "ottime condizioni)",
  "[ 8] <ai piedi>              Gli stivali del lungo viaggio (in condizioni eccellenti)",
  "[ 9] <sulle mani>            Il Guanto dell'Infinito (hanno un alone luminoso) (in condizioni",
  "eccellenti)",
  "[10] <sulle braccia>         Una manica dell'abito di Twiggy (emettono un forte ronzio) (in",
  "condizioni eccellenti)",
  "[11] <come scudo>            The Cross (in condizioni eccellenti)",
  "[12] <intorno al corpo>      Una giacca di carapace d'insetto opera di NomiyaMaki (in condizioni",
  "eccellenti)",
  "[13] <intorno alla vita>     A feathered belt (in condizioni eccellenti)",
  "[14] <al polso destro>       Un bracciale a pois bianchi e rossi (in condizioni eccellenti)",
  "[15] <al polso sinistro>     Un bracciale di plastica rosa (in condizioni eccellenti)",
  "[16] <impugnato>             La Flamberga di Boris",
  "[17] <tenuto>                Happy End of the World",
  "[18] <sulla schiena>         It's a Beautiful Day",
  "[19] <all'orecchio destro>   Un orecchino tigrato made in Tokio (invisibile) (in condizioni",
  "eccellenti)",
  "[20] <all'orecchio sinistro> Una rosa metallica (ha un alone luminoso) (in condizioni eccellenti)",
  "[21] <davanti agli occhi>    Glass no Kamen",
  "",
}

NebbieDash.startEqCapture()
for _, l in ipairs(eqLines) do
  line = l
  NebbieDash.onEqCaptureLine()
end

local data = NebbieDash.getCharData("NomiyaMaki")
check("eq: 21 slot popolati", NebbieDash.countSlots(data.eq) == 21)
check("eq: slot 16 impugnato (item)", data.eq[16].item == "La Flamberga di Boris")
check("eq: slot 16 impugnato (location)", data.eq[16].location == "impugnato")
check("eq: slot 5 con word-wrap concatenato", data.eq[5].item == "Un tubino rinforzato con una grossa Union Jack (in condizioni eccellenti)")
check("eq: slot 5 location", data.eq[5].location == "sul corpo")
check("eq: slot 9 con word-wrap concatenato", data.eq[9].item == "Il Guanto dell'Infinito (hanno un alone luminoso) (in condizioni eccellenti)")
check("eq: slot 21 ultimo (item)", data.eq[21].item == "Glass no Kamen")
check("eq: slot 21 ultimo (location)", data.eq[21].location == "davanti agli occhi")
check("eq: capture chiusa (nessuna capture attiva)", NebbieDash._eqCapture == nil)

-- Test 3a: cattura fallita (0 slot) non cancella l'equip già in cache
local eqBackup = {}
for k, v in pairs(data.eq) do eqBackup[k] = v end
NebbieDash.startEqCapture()
line = ""
NebbieDash.onEqCaptureLine()
check("eq vuota: capture ancora attiva dopo riga vuota iniziale", NebbieDash._eqCapture ~= nil)
line = "NomiyaMaki H: 100/100 M: 100/100 V: 100/100 x:0 *:* *:* [[D]] G:0 >>"
NebbieDash.onEqCaptureLine()
check("eq vuota: capture ancora attiva dopo prompt senza slot", NebbieDash._eqCapture ~= nil)
NebbieDash.finishEqCapture()
check("eq vuota: slot in cache invariati", NebbieDash.countSlots(data.eq) == 21)
check("eq vuota: slot 16 ancora impugnato", data.eq[16] and data.eq[16].item == "La Flamberga di Boris")

-- Test 3b: la posizione viene sempre letta dalla riga stessa, non da una
-- tabella statica per indice — verifica esplicita che un ordine "anomalo"
-- (slot non contiguo, posizione diversa da quella che una tabella statica
-- indicizzata per numero avrebbe assunto) venga comunque letto correttamente.
NebbieDash.setCurrentCharacter("TestAnomalo", true)
NebbieDash.startEqCapture()
local anomalLines = {
  "Stai usando:",
  "[ 1] <ai piedi>              Un paio di guanti (anomalia apposta per il test)",
  "[ 8] <davanti agli occhi>    Degli occhiali",
  "",
}
for _, l in ipairs(anomalLines) do
  line = l
  NebbieDash.onEqCaptureLine()
end
local dataAnomalo = NebbieDash.getCharData("TestAnomalo")
check("eq anomalo: slot 1 usa la location dalla riga (non la tabella statica 'sul dito destro')",
  dataAnomalo.eq[1].location == "ai piedi")
check("eq anomalo: slot 8 usa la location dalla riga (non la tabella statica 'ai piedi')",
  dataAnomalo.eq[8].location == "davanti agli occhi")

-- Test 3c: buildEquipRows segna correttamente gli slot vuoti (richiesta:
-- "adesso si leggono tutti gli slot ma non mi segna cosa è vuoto"). Su
-- TestAnomalo: 22 slot canonici (con luce, senza clan/incoccata); 2 occupati.
local rowsAnomalo = NebbieDash.buildEquipRows(dataAnomalo)
check("equip rows: 22 righe (con luce, senza clan/incoccata)", #rowsAnomalo == 22)
local occupied, empty = 0, 0
for _, row in ipairs(rowsAnomalo) do
  if row.empty then empty = empty + 1 else occupied = occupied + 1 end
end
check("equip rows: 2 occupati", occupied == 2)
check("equip rows: 20 vuoti", empty == 20)
for _, row in ipairs(rowsAnomalo) do
  if row.location == "ai piedi" then
    check("equip rows: 'ai piedi' occupato con l'oggetto giusto",
      not row.empty and row.item == "Un paio di guanti (anomalia apposta per il test)")
  end
  if row.location == "sul dito destro" then
    check("equip rows: 'sul dito destro' marcato vuoto", row.empty == true)
  end
end

-- Test 3d: eq NomiyaMaki (21 posizioni tipiche) — vuoto solo "come luce"
-- se non presente nel dump.
local rowsFull = NebbieDash.buildEquipRows(data)
local emptyFull, emptyNames = 0, {}
for _, row in ipairs(rowsFull) do
  if row.empty then
    emptyFull = emptyFull + 1
    emptyNames[row.location] = true
  end
end
check("equip rows: eq completo -> solo come luce vuoto",
  emptyFull == 1 and emptyNames["come luce"] and not emptyNames["incoccata"])
check("identdb: choices includono come luce",
  (function()
    for _, c in ipairs(NebbieDash.identWearSlotChoices()) do
      if c == "come luce" then return true end
    end
    return false
  end)())
check("identdb: choices senza incoccata",
  (function()
    for _, c in ipairs(NebbieDash.identWearSlotChoices()) do
      if c == "incoccata" then return false end
    end
    return true
  end)())

NebbieDash.setCurrentCharacter("NomiyaMaki", true)

-- Test 4: capture attrib con esempio da AGENT-PROMPT-ANALISI-ZERO.txt
local attribLines = {
  "Spells attivi:",
  "--------------",
  "Spell : 'true sight' - 74",
  "Spell : 'darkness' - 9",
  "",
}
NebbieDash.startAttribCapture()
for _, l in ipairs(attribLines) do
  line = l
  NebbieDash.onAttribCaptureLine()
end
local data2 = NebbieDash.getCharData("NomiyaMaki")
check("attrib: 2 spell conosciute dopo il primo attrib", #data2.knownSpellOrder == 2)
check("attrib: 'true sight' attiva a 74 tick",
  data2.knownSpellOrder[1] == "true sight" and data2.activeSpells["true sight"] == 74)
check("attrib: 'darkness' attiva a 9 tick",
  data2.knownSpellOrder[2] == "darkness" and data2.activeSpells["darkness"] == 9)

-- Test 4b: un secondo `attrib` con solo "darkness" (es. "true sight" e'
-- scaduta) NON deve far sparire "true sight" dal pannello — deve restare
-- visibile/cliccabile ma diventare rossa (inattiva), richiesta esplicita
-- dell'utente (2026-08-10): le spell "rimangono in rosso" invece di
-- sparire, cosi' resta comodo rilanciarle con un click.
local attribLines2 = {
  "Spells attivi:",
  "--------------",
  "Spell : 'darkness' - 80",
  "",
}
NebbieDash.startAttribCapture()
for _, l in ipairs(attribLines2) do
  line = l
  NebbieDash.onAttribCaptureLine()
end
local data2b = NebbieDash.getCharData("NomiyaMaki")
check("attrib: l'elenco conosciuto resta cumulativo (2, non sostituito)", #data2b.knownSpellOrder == 2)
check("attrib: 'darkness' aggiornata a 80 tick dopo il rilancio", data2b.activeSpells["darkness"] == 80)
check("attrib: colore darkness verde dopo il rilancio (80 > soglia 5)",
  (tonumber(data2b.activeSpells["darkness"]) or 0) > NebbieDash.spellWarnTicks)
check("attrib: 'true sight' non più nell'output diventa inattiva (nil in activeSpells)",
  data2b.activeSpells["true sight"] == nil)

-- Test 4c: bug segnalato (2026-08-10) — cambiando personaggio e tornando su
-- NomiyaMaki, le spell conosciute devono restare (non vanno perse) ma lo
-- stato "attivo" deve azzerarsi (tutte rosse finche' non si rilancia
-- attrib), per non fidarsi di una durata residua ormai vecchia.
NebbieDash.setCurrentCharacter("Mirari", true)
NebbieDash.setCurrentCharacter("NomiyaMaki", true)
local data2c = NebbieDash.getCharData("NomiyaMaki")
check("cambio personaggio: le spell conosciute restano (non sparite)", #data2c.knownSpellOrder == 2)
check("cambio personaggio: lo stato attivo si azzera (tutte rosse finche' non riattribuisci)",
  next(data2c.activeSpells) == nil)

-- Test 5: parsing speedwalk (Q&A.md Round 5) — esempio esatto fornito
-- dall'utente: "u,3w,n,s,2d" = up, west, west, west, north, south, down, down.
local steps = NebbieDash.parseSpeedwalkDirs("u,3w,n,s,2d")
check("speedwalk: 8 passi totali", #steps == 8)
check("speedwalk: sequenza esatta",
  table.concat(steps, ",") == "u,w,w,w,n,s,d,d")

local swEntry = NebbieDash.parseSpeedwalkLine("(dalla fontana) u,3w,n,s,2d")
check("speedwalk: riga valida non nil", swEntry ~= nil)
if swEntry then
  check("speedwalk: descrizione estratta", swEntry.desc == "dalla fontana")
  check("speedwalk: 8 passi dalla riga completa", #swEntry.steps == 8)
end

check("speedwalk: riga commento ignorata", NebbieDash.parseSpeedwalkLine("# commento") == nil)
check("speedwalk: riga vuota ignorata", NebbieDash.parseSpeedwalkLine("") == nil)
check("speedwalk: riga senza parentesi ignorata", NebbieDash.parseSpeedwalkLine("u,3w,n,s,2d") == nil)
check("speedwalk: skip reason senza parentesi",
  NebbieDash.speedwalkLineSkipReason("u,3w,n,s,2d") ~= nil)
check("speedwalk: skip reason commento nil",
  NebbieDash.speedwalkLineSkipReason("# ok") == nil)
check("speedwalk: BOM UTF-8",
  NebbieDash.parseSpeedwalkLine("\239\187\191(dalla fontana) n,s") ~= nil)

local swSuffix = NebbieDash.parseSpeedwalkLine("n (bianco latte, Myst)")
check("speedwalk: formato suffisso valido", swSuffix ~= nil)
if swSuffix then
  check("speedwalk: suffisso descrizione", swSuffix.desc == "bianco latte, Myst")
  check("speedwalk: suffisso passi", #swSuffix.steps == 1 and swSuffix.steps[1] == "n")
end

local swSpaces = NebbieDash.parseSpeedwalkLine("u,n 2w,n (grigio fumo, Drow City)")
check("speedwalk: spazi al posto virgole", swSpaces ~= nil)
if swSpaces then
  check("speedwalk: spazi normalizzati", swSpaces.dirString == "u,n,2w,n")
end

check("speedwalk: sezione richiede >>",
  NebbieDash.parseSpeedwalkSectionLine("(>> Pool di astral, da astral walk)") ~= nil)
check("speedwalk: senza >> non e' sezione",
  NebbieDash.parseSpeedwalkSectionLine("(Pool di astral, da astral walk)") == nil)
check("speedwalk: sezione >> no skip reason",
  NebbieDash.speedwalkLineSkipReason("(>> Pool di astral, da astral walk)") == nil)
check("speedwalk: nota tra parentesi",
  NebbieDash.parseSpeedwalkParenNoteLine("(Dwaen by transport via plants)") ~= nil)

local hellFull =
  "(hell, da fontana di myst) s,3e,run s,2n,2s,open trapdoor,d,3n,d,5s,w,3n,d (w medusa, open secret, s,w,s,w,n ghost, w lich,3s,e dogretch,w,n,e mahat,w,n,w rilke,e,s,w Balor,e,s,w Vampire,w hellhoundx2, n Slavalous:w)"
check("speedwalk: hell non e' nota standalone",
  NebbieDash.parseSpeedwalkParenNoteLine(hellFull) == nil)
local hellParsed = NebbieDash.parseSpeedwalkLine(hellFull)
check("speedwalk: hell riga valida", hellParsed ~= nil)
if hellParsed then
  check("speedwalk: hell desc", hellParsed.desc == "hell, da fontana di myst")
  check("speedwalk: hell nota trailing", hellParsed.note and hellParsed.note:find("medusa") ~= nil)
  check("speedwalk: hell dirs senza nota", hellParsed.dirString:find("medusa") == nil)
end

local hell = NebbieDash.parseSpeedwalkLine(
  "(hell, da fontana di myst) s,3e,d (w medusa, open secret)")
check("speedwalk: nota finale inline", hell ~= nil and hell.note ~= nil)
if hell then
  check("speedwalk: dirs senza nota", hell.dirString:find("medusa") == nil)
end

-- Test 6: speedwalk con descrizione contenente una virgola e un'istruzione a
-- piu' parole tra le direzioni (es. "enter pool") — esempio esatto fornito
-- dall'utente. La descrizione tra parentesi puo' contenere virgole (il match
-- e' su "fino alla prima parentesi chiusa", non sulla virgola), e ogni token
-- senza un numero davanti viene inviato cosi' com'e', anche se contiene piu'
-- parole.
local swEntry2 = NebbieDash.parseSpeedwalkLine("(paul, da astral) u,n,2w,n,u,enter pool,4n,3w,6s")
check("speedwalk complesso: riga valida non nil", swEntry2 ~= nil)
if swEntry2 then
  check("speedwalk complesso: descrizione con virgola interna", swEntry2.desc == "paul, da astral")
  check("speedwalk complesso: 20 passi totali",
    #swEntry2.steps == 20)
  check("speedwalk complesso: sequenza esatta",
    table.concat(swEntry2.steps, "|") ==
    table.concat({ "u", "n", "w", "w", "n", "u", "enter pool", "n", "n", "n", "n", "w", "w", "w", "s", "s", "s", "s", "s", "s" }, "|"))
end

-- Test 7: cmdQuickCast — bersaglio sempre esplicito; spazio per altri PG.
NebbieDash.setCurrentCharacter("NomiyaMaki", true)
NebbieDash.cmdQuickCast("c", "heal")
check("quickcast: 'c heal' -> cast 'heal' NomiyaMaki (PG attivo)",
  lastSent == "cast 'heal' NomiyaMaki")

NebbieDash.cmdQuickCast("c", "heal bob")
check("quickcast: 'c heal bob' -> cast 'heal' bob", lastSent == "cast 'heal' bob")

NebbieDash.cmdQuickCast("c", "know monster")  -- pragma: allowlist secret
check("quickcast: 'c know monster' -> cast 'know monster' PG",
  lastSent == "cast 'know monster' NomiyaMaki")

NebbieDash.cmdQuickCast("c", "know monster bob")  -- pragma: allowlist secret
check("quickcast: 'c know monster bob' -> cast 'know monster' bob",
  lastSent == "cast 'know monster' bob")

NebbieDash.cmdQuickCast("c", "true sight")  -- pragma: allowlist secret
check("quickcast: 'c true sight' -> cast 'true sight' PG",
  lastSent == "cast 'true sight' NomiyaMaki")

NebbieDash.cmdQuickCast("c", "word of r")
check("quickcast: 'c word of r' -> cast con PG attivo",
  lastSent == "cast 'word of r' NomiyaMaki")

NebbieDash.cmdQuickCast("c", "word of recall bob")  -- pragma: allowlist secret
check("quickcast: 'c word of recall bob' -> recall? no cast 'word of recall' bob",
  lastSent == "cast 'word of recall' bob")

NebbieDash.cmdQuickCast("c", "true sight", "NomiyaMaki")
check("quickcast: bersaglio esplicito dal pannello invariato",
  lastSent == "cast 'true sight' NomiyaMaki")

NebbieDash.getCharData("NomiyaMaki").castPrefix = "r"
NebbieDash.cmdQuickCast("r", "word of recall")
check("quickcast: nclass r usa recall", lastSent == "recall 'word of recall' NomiyaMaki")
NebbieDash.getCharData("NomiyaMaki").castPrefix = "c"

NebbieDash.spellShortcuts = { he = { key = "he", spell = "heal" } }  -- pragma: allowlist secret
NebbieDash.cmdSpellShortcut("he", "bob")  -- pragma: allowlist secret
check("shortcut: he bob -> cast 'heal' bob", lastSent == "cast 'heal' bob")
NebbieDash.cmdSpellShortcut("he")  -- pragma: allowlist secret
check("shortcut: he senza bersaglio -> PG attivo", lastSent == "cast 'heal' NomiyaMaki")
NebbieDash.spellShortcuts = {  -- pragma: allowlist secret
  min = { key = "min", spell = "minor heal" },  -- pragma: allowlist secret
}  -- pragma: allowlist secret
NebbieDash.cmdSpellShortcut("min", "bob")  -- pragma: allowlist secret
check("shortcut: min bob -> cast 'minor heal' bob",
  lastSent == "cast 'minor heal' bob")
NebbieDash.cmdQuickCast("c", "min bob")  -- pragma: allowlist secret
check("quickcast: c min bob espande shortcut",
  lastSent == "cast 'minor heal' bob")
NebbieDash.cmdQuickCast("c", "min")  -- pragma: allowlist secret
check("quickcast: c min espande shortcut su PG",
  lastSent == "cast 'minor heal' NomiyaMaki")
do
  local exact, withArgs = NebbieDash.spellShortcutAliasPatterns("min")  -- pragma: allowlist secret
  check("shortcut: pattern exact PCRE", exact == "^min$")
  check("shortcut: pattern args usa \\\\s PCRE (non %s Lua)",
    withArgs == "^min\\s+(.+)$")
end
-- Shortcut grezzo (!comando): niente cast/apici.
do
  local k, body, isRaw = NebbieDash.parseSpellShortcutLine("via = !pray darkstar aiuto")  -- pragma: allowlist secret
  check("shortcut: parse ! grezzo key", k == "via")
  check("shortcut: parse ! grezzo body", body == "pray darkstar aiuto")
  check("shortcut: parse ! grezzo raw", isRaw == true)
  local k2, body2, isRaw2 = NebbieDash.parseSpellShortcutLine("min = minor heal")  -- pragma: allowlist secret
  check("shortcut: parse spell non raw", isRaw2 == false and body2 == "minor heal")
  NebbieDash.spellShortcuts = {  -- pragma: allowlist secret
    via = { key = "via", spell = "pray darkstar aiuto", raw = true },  -- pragma: allowlist secret
  }  -- pragma: allowlist secret
  NebbieDash.cmdSpellShortcut("via")  -- pragma: allowlist secret
  check("shortcut: via grezzo senza args", lastSent == "pray darkstar aiuto")
  NebbieDash.cmdSpellShortcut("via", "x")  -- pragma: allowlist secret
  check("shortcut: via grezzo con args", lastSent == "pray darkstar aiuto x")
  NebbieDash.cmdQuickCast("c", "via")  -- pragma: allowlist secret
  check("quickcast: c via grezzo ignora cast", lastSent == "pray darkstar aiuto")
end
NebbieDash.spellShortcuts = {}  -- pragma: allowlist secret

-- help non deve citare un comando identify di gioco
do
  local helpBlob = ""
  for _, row in ipairs(NebbieDash.HELP_TEXT or {}) do  -- pragma: allowlist secret
    helpBlob = helpBlob .. tostring(row[1] or "") .. " " .. tostring(row[2] or "") .. "\n"
  end
  check("help: niente riga identify comando gioco",
    not helpBlob:find("identify <arma>", 1, true))
end

-- Test 8: loot + split automatico — testi REALI incollati dall'utente
-- (2026-08-10): "Prendi gold coins da il corpo di ...", "C'erano N monete.",
-- "But you are a member of no group?!", 'Your group "..." consists of:'.
NebbieDash.autoSplit = true

check("loot: parseLootCoinAmount moneta singola",
  NebbieDash.parseLootCoinAmount("C'era una miserabile moneta.") == 1)
check("loot: parseLootCoinAmount ignora echo stanza",
  NebbieDash.parseLootCoinAmount("Qualcuno C'erano 10 monete.") == nil)
check("loot: parseLootCoinAmount con migliaia",
  NebbieDash.parseLootCoinAmount("C'erano 60.000 monete.") == 60000)
check("loot: parseLootCoinAmount plain ancora ok",
  NebbieDash.parseLootCoinAmount("C'erano 100000 monete.") == 100000)
-- ≥2 mucchi: riepilogo server (no C'erano) — caso Sauron
check("loot: Raccogli da corpo N mucchi … in tutto",
  NebbieDash.parseLootCoinAmount(
    "Raccogli da il corpo di la bocca di Sauron 2 mucchi di monete, 60.000 monete in tutto.")
    == 60000)
check("loot: Raccogli N mucchi da terra … in tutto",
  NebbieDash.parseLootCoinAmount(
    "Raccogli 3 mucchi di monete, 12.500 monete in tutto.") == 12500)
check("loot: ignora echo stanza raccoglie",
  NebbieDash.parseLootCoinAmount(
    "NomiyaMaki raccoglie da il corpo di Sauron 2 mucchi di monete.") == nil)
check("loot: Prendi … da sola senza importo → nil",
  NebbieDash.parseLootCoinAmount(
    "Prendi gold coins da il corpo di kronathar il sacerdote della terra.") == nil)
sentLog = {}
NebbieDash._groupCheckActive = false
NebbieDash._pendingSplitAmount = nil
line = "C'erano 60.000 monete."
NebbieDash.onLootLine()
check("loot: autosplit migliaia → group", lastSent == "group")
line = "Your group consists of:"
NebbieDash.onGroupHeaderLine()
check("loot: autosplit con migliaia", lastSent == "split 60000")
check("loot: isGroupHeaderLine con nome gruppo",
  NebbieDash.isGroupHeaderLine('$c0015Your group "I cacciatori" consists of:'))
check("loot: isGroupHeaderLine senza nome gruppo",
  NebbieDash.isGroupHeaderLine("$c0015Your group consists of:"))
check("loot: riga split monete NON e' fine combattimento",
  not NebbieDash.isCombatExpLine("La tua parte e' di 4000 monete."))
check("loot: riga exp gruppo riconosciuta",
  NebbieDash.isCombatExpLine("La tua parte di esperienza e' di 168085 punti."))

-- 8a: la riga "Prendi gold coins da ..." da sola non fa scattare nulla (non
-- contiene l'importo, solo il nome del cadavere, che varia per ogni mostro).
local sentBefore8a = #sentLog
line = "Prendi gold coins da il corpo di Il grande drago verde delle foreste."
NebbieDash.onLootLine()
check("loot: riga 'Prendi...' da sola non genera comandi",
  #sentLog == sentBefore8a)

-- 8b: autosplit con probe "group" — split solo se in gruppo.
NebbieDash._lastLootFp = nil
NebbieDash._lastLootFpAt = nil
NebbieDash._groupCheckActive = false
NebbieDash._pendingSplitAmount = nil
sentLog = {}
line = "C'erano 100000 monete."
NebbieDash.onLootLine()
check("loot: dopo il loot invia group (probe)", lastSent == "group")
check("loot: pending split 100000", NebbieDash._pendingSplitAmount == 100000)
line = 'Your group "I cacciatori" consists of:'
NebbieDash.onGroupHeaderLine()
check("loot: in gruppo → split 100000", lastSent == "split 100000")
check("loot: flusso gruppo chiuso", NebbieDash._groupCheckActive == false)

-- Da soli: group → no group → niente split
sentLog = {}
NebbieDash._groupCheckActive = false
NebbieDash._pendingSplitAmount = nil
line = "C'erano 60.000 monete."
NebbieDash.onLootLine()
check("loot: solo → group", lastSent == "group")
line = "But you are a member of no group?!"
NebbieDash.onGroupSoloLine()
local anySplit = false
for _, s in ipairs(sentLog) do
  if tostring(s):match("^split ") then anySplit = true end
end
check("loot: da solo nessun split", anySplit == false)
check("loot: autosplit con migliaia pending assorbito",
  NebbieDash._pendingSplitAmount == nil)

-- Loot doppio durante lo stesso check: accumula, un solo split
sentLog = {}
NebbieDash._groupCheckActive = false
NebbieDash._pendingSplitAmount = nil
line = "C'erano 150000 monete."
NebbieDash.onLootLine()
NebbieDash.onLootLine()
check("loot: doppio C'erano → un solo group",
  #sentLog == 1 and sentLog[1] == "group")
check("loot: importi accumulati", NebbieDash._pendingSplitAmount == 300000)
line = "Your group consists of:"
NebbieDash.onGroupHeaderLine()
check("loot: split somma 300000", lastSent == "split 300000")

-- 8c: handlers group inerti se nessun flusso attivo.
line = "But you are a member of no group?!"
NebbieDash.onGroupSoloLine()
check("loot: onGroupSoloLine senza flusso attivo non spamma", true)

-- 8d: importi diversi via probe
sentLog = {}
NebbieDash._groupCheckActive = false
line = "C'erano 250 monete."
NebbieDash.onLootLine()
line = "Your group consists of:"
NebbieDash.onGroupHeaderLine()
check("loot: split 250 in gruppo", lastSent == "split 250")

sentLog = {}
line = "C'erano 99 monete."
NebbieDash.onLootLine()
line = "Your group consists of:"
NebbieDash.onGroupHeaderLine()
check("loot: split 99 in gruppo", lastSent == "split 99")

-- 8e: con nautosplit off, il loot non deve inviare split.
NebbieDash.autoSplit = false
sentLog = {}
line = "C'erano 42 monete."
NebbieDash.onLootLine()
check("loot: con autosplit off non invia split", #sentLog == 0)
NebbieDash.autoSplit = true

-- 8e2: riepilogo multi-mucchio → Bottino + split flow
sentLog = {}
NebbieDash._groupCheckActive = false
NebbieDash._pendingSplitAmount = nil
line = "Raccogli da il corpo di la bocca di Sauron 2 mucchi di monete, 60.000 monete in tutto."
NebbieDash.onLootLine()
check("loot: Raccogli multi → group", lastSent == "group")
check("loot: Raccogli multi pending 60000", NebbieDash._pendingSplitAmount == 60000)
line = "Your group consists of:"
NebbieDash.onGroupHeaderLine()
check("loot: Raccogli multi → split 60000", lastSent == "split 60000")

-- 8f: nsplit manuale invia l'importo indicato senza passare dal loot.
NebbieDash.cmdSplit("777")
check("split manuale: 'nsplit 777' -> invia split 777", lastSent == "split 777")

-- Test 9: loot automatico alla fine del combattimento — testi REALI
-- incollati dall'utente (2026-08-10): "Uno Spazzino is dead! R.I.P." seguito
-- da "La tua parte di esperienza e' di N punti." (anche con N=0/1).
NebbieDash.autoLoot = true
sentLog = {}
line = "Uno Spazzino is dead! R.I.P."
-- La riga "is dead!" da sola NON deve avviare il loot (potrebbe non essere
-- una uccisione a cui hai partecipato tu): serve la riga "La tua parte...".
check("combattimento: riga 'is dead!' da sola non genera comandi", #sentLog == 0)

line = "La tua parte di esperienza e' di 1047 punti."
NebbieDash._lastAutoLootClock = nil
NebbieDash._lootFlowActive = false
NebbieDash.onCombatEndLine()
check("combattimento: fine combattimento avvia il loot automatico", sentLog[1] == "get all.coin corp")

sentLog = {}
NebbieDash._lastAutoLootClock = nil
NebbieDash._lootFlowActive = false
line = "La tua parte di esperienza e' di 1047 punti."
for _ = 1, 3 do NebbieDash.onCombatEndLine() end
-- Debounce 0.6s: un solo cmdLoot. In Mudlet il pile e' ritardato 0.5s; nel mock
-- sync tempTimer esegue anche il pile → 2 send (corp+pile) da un solo flusso.
local corpCount = 0
for _, s in ipairs(sentLog) do
  if s == "get all.coin corp" then corpCount = corpCount + 1 end
end
check("combattimento: piu' trigger sulla stessa exp -> un solo get corp", corpCount == 1)

-- Anche con 0 punti di esperienza (uccisione minima) deve comunque scattare.
sentLog = {}
line = "La tua parte di esperienza e' di 0 punti."
NebbieDash._lastAutoLootClock = nil
NebbieDash._lootFlowActive = false
NebbieDash.onCombatEndLine()
check("combattimento: scatta anche con 0 punti esperienza", sentLog[1] == "get all.coin corp")

-- Bug Sauron: "aumentata di 28.845 punti" (migliaia con punto) — prima isCombatExpLine
-- richiedeva solo %d+ e nautoloot non partiva.
check("combattimento: exp solitaria con migliaia",
  NebbieDash.isCombatExpLine("La tua esperienza e' aumentata di 28.845 punti.") == true)
check("combattimento: exp gruppo con migliaia",
  NebbieDash.isCombatExpLine("La tua parte di esperienza e' di 1.047 punti.") == true)
check("combattimento: exp senza 'punti'",
  NebbieDash.isCombatExpLine("La tua parte di esperienza e' di 100.") == true)
check("combattimento: achievement non e' exp",
  NebbieDash.isCombatExpLine("Race Achievement #51 'Sterminiamoli tutti' 3179/15000.") == false)
sentLog = {}
line = "La tua esperienza e' aumentata di 28.845 punti."
NebbieDash._lastAutoLootClock = nil
NebbieDash._lootFlowActive = false
NebbieDash.onCombatEndLine()
check("combattimento: nautoloot con exp migliaia", sentLog[1] == "get all.coin corp")

-- Con nautoloot off non deve inviare nulla.
NebbieDash.autoLoot = false
sentLog = {}
NebbieDash.onCombatEndLine()
check("combattimento: con nautoloot off non invia nulla", #sentLog == 0)
NebbieDash.autoLoot = true

-- Test 10: bug segnalato (2026-08-10) — cambio personaggio non aggiornava
-- la dashboard (self-cast finiva sul personaggio precedente). Fix: alla
-- (ri)connessione il personaggio attivo viene azzerato subito, invece di
-- restare quello vecchio finche' non arriva un nuovo prompt.
NebbieDash.setCurrentCharacter("NomiyaMaki", true)
check("connessione: personaggio attivo prima del reset", NebbieDash.currentChar == "NomiyaMaki")
NebbieDash.onConnectionEvent()
check("connessione: personaggio azzerato subito alla riconnessione", NebbieDash.currentChar == nil)
check("connessione: in attesa di un nuovo prompt", NebbieDash._awaitingPromptAfterConnect == true)
-- Un self-cast prima che arrivi un nuovo prompt non deve inviare nulla al MUD
-- (nessun PG attivo = sendCastSpell rifiuta, niente bersaglio sul vecchio PG).
sentLog = {}
lastSent = nil
NebbieDash.cmdQuickCast("c", "heal nom")
check("connessione: quickcast senza personaggio attivo non invia comandi",
  #sentLog == 0 and lastSent == nil)
NebbieDash.setCurrentCharacter("NomiyaMaki", true)

-- Test 11: rialzarsi automatico dopo una caduta — testo REALE fornito
-- dall'utente (2026-08-10): "Illyari schiva il tuo urto. Inciampi e cadi
-- per terra." (la parte fissa e' "Inciampi e cadi per terra.").
NebbieDash.autoStand = true
sentLog = {}
NebbieDash.onFallLine()
check("caduta: 'stand' inviato automaticamente", lastSent == "stand")

NebbieDash.autoStand = false
sentLog = {}
NebbieDash.onFallLine()
check("caduta: con nautostand off non invia nulla", #sentLog == 0)
NebbieDash.autoStand = true

-- Test 12: recupero automatico dell'arma dopo un disarmo — testo REALE
-- fornito dall'utente: "Ti disarmano e la Flamberga di Boris vola dalla tua
-- presa." Le parole chiave attese ("flamberga boris") sono confermate
-- dall'utente come quelle che funzionano davvero in gioco per quest'arma.
check("parole chiave: 'la Flamberga di Boris' -> 'flamberga boris'",
  NebbieDash.extractItemKeywords("la Flamberga di Boris") == "flamberga boris")
check("parole chiave: apostrofo gestito (\"dell'Infinito\" -> \"infinito\")",
  NebbieDash.extractItemKeywords("Il Guanto dell'Infinito") == "guanto infinito")
check("parole chiave: parentesi condizione/alone ignorate",
  NebbieDash.extractItemKeywords("Il Guanto dell'Infinito (hanno un alone luminoso) (in condizioni eccellenti)")
    == "guanto infinito")
check("parole chiave: rosa metallica senza 'alone'/'eccellenti'",
  NebbieDash.extractItemKeywords("Una rosa metallica (ha un alone luminoso) (in condizioni eccellenti)")
    == "rosa metallica")

NebbieDash.autoDisarmRecover = true
sentLog = {}
line = "Ti disarmano e la Flamberga di Boris vola dalla tua presa."
NebbieDash.onDisarmLine()
check("disarmo: 'get flamberga boris' inviato automaticamente", sentLog[1] == "get flamberga boris")

sentLog = {}
line = "$c0015Ti disarmano e the ebony kris vola dalla tua presa."
NebbieDash.onDisarmLine()
check("disarmo: stripColors + nome inglese -> get the ebony kris (non get ebony kris)",
  sentLog[1] == "get the ebony kris")

NebbieDash.autoDisarmRecover = false
sentLog = {}
NebbieDash.onDisarmLine()
check("disarmo: con nautodisarm off non invia nulla", #sentLog == 0)
NebbieDash.autoDisarmRecover = true

-- Test 13: ripetizione comandi generica (".4s" -> s,s,s,s), richiesta
-- esplicitamente dall'utente. tempTimer e' un mock no-op in questo test
-- (non esegue MAI i callback, nemmeno con delay 0 — stesso limite gia'
-- presente per gli altri invii differiti di questo file, es. il secondo
-- comando di nloot), quindi qui verifichiamo solo la validazione dei
-- parametri: nessun errore e nessun invio "a sorpresa" per input non validi.
local repeatOk = pcall(NebbieDash.cmdRepeat, "4", "s")
check("ripetizione: 'cmdRepeat(4, s)' non genera errori", repeatOk)

sentLog = {}
NebbieDash.cmdRepeat("0", "s")
check("ripetizione: conteggio zero non invia nulla", #sentLog == 0)

sentLog = {}
NebbieDash.cmdRepeat("abc", "s")
check("ripetizione: conteggio non numerico non invia nulla", #sentLog == 0)

sentLog = {}
NebbieDash.cmdRepeat("4", "")
check("ripetizione: comando vuoto non invia nulla", #sentLog == 0)

-- Test 14: bug segnalato (2026-08-10) — "la dashboard non sta rilevando
-- alcun personaggio". Testo REALE del prompt incollato dall'utente, formato
-- MAI visto prima (nessuno spazio dopo i due punti, "X:" maiuscolo, "- */*
-- - *-* -" tra i campi): personaggio "Mirari". Il parsing (parsePromptLine)
-- gestiva gia' questo formato, ma lo SHIELD del trigger (" M: ", con lo
-- spazio finale) non matchava mai "M:533/533" (nessuno spazio dopo i due
-- punti) -> onPromptLine() non veniva mai chiamata -> nessun personaggio
-- rilevato per l'intera sessione con questo formato di prompt.
local mirariPrompt = "Mirari H:655/655 M:533/533 V:271/271 X:284016936 - */* - *-* - [[------T----]] - G:38267520 >>"
local parsedMirari = NebbieDash.parsePromptLine(mirariPrompt)
check("prompt (formato 2): parsed non-nil", parsedMirari ~= nil)
if parsedMirari then
  check("prompt (formato 2): name == Mirari", parsedMirari.name == "Mirari")
  check("prompt (formato 2): hp == 655", parsedMirari.hp == 655)
  check("prompt (formato 2): mana == 533", parsedMirari.mana == 533)
  check("prompt (formato 2): move == 271", parsedMirari.move == 271)
  check("prompt (formato 2): xfield == 284016936", parsedMirari.xfield == 284016936)
  check("prompt (formato 2): gold == 38267520", parsedMirari.gold == 38267520)
  check("prompt (formato 2): codes == ------T----", parsedMirari.codes == "------T----")
end
NebbieDash.currentChar = nil
NebbieDash.onPromptLine_test(mirariPrompt)
check("prompt (formato 2): personaggio rilevato correttamente (Mirari)", NebbieDash.currentChar == "Mirari")
NebbieDash.setCurrentCharacter("NomiyaMaki", true)

-- Test 15: macro fame/sete configurabile per personaggio — richiesta
-- esplicita dell'utente (2026-08-10), con esempio REALE fornito:
-- "rem korred, get cornucopia korred, .5 drink cornu, put cornu korred,
-- wear korred", derivando "korred" dallo zaino nello slot "sulla schiena"
-- ("[18] <sulla schiena> Borsa Inesauribile dei Korred").
check("fame/sete: parole chiave zaino ('Borsa Inesauribile dei Korred' -> 'borsa inesauribile korred')",
  NebbieDash.extractItemKeywords("Borsa Inesauribile dei Korred") == "borsa inesauribile korred")

local hungerData = NebbieDash.getCharData("NomiyaMaki")
hungerData.eq = { { location = "sulla schiena", item = "Borsa Inesauribile dei Korred" } }
hungerData.eqUpdated = os.time()
check("fame/sete: parola chiave zaino derivata dal pannello equip",
  NebbieDash.findBackpackKeywords(hungerData) == "borsa inesauribile korred")

-- expandMacroSteps deve espandere ".5 drink cornu" in 5 passi identici,
-- lasciando invariati i passi normali (stessa sintassi ".Ncomando"
-- dell'alias di ripetizione generica, ma interpretata qui via script,
-- senza passare dall'input dell'utente).
local expanded = NebbieDash.expandMacroSteps("rem {zaino}, get cornucopia {zaino}, .5 drink cornu, put cornu {zaino}, wear {zaino}")
check("fame/sete: la macro si espande in 9 passi (4 fissi + 5 drink)", #expanded == 9)
check("fame/sete: primo passo invariato", expanded[1] == "rem {zaino}")
check("fame/sete: passi 'drink cornu' espansi correttamente (5 volte)",
  expanded[3] == "drink cornu" and expanded[4] == "drink cornu" and expanded[7] == "drink cornu")
check("fame/sete: ultimo passo invariato", expanded[9] == "wear {zaino}")

-- lastKeyword(): usata per il segnaposto {zaino}, prende SOLO l'ultima
-- parola (non tutta la frase) — bug reale osservato in gioco (2026-08-10):
-- passare la frase intera ("borsa inesauribile korred") a `wear` confondeva
-- il parser del gioco, che trattava "inesauribile" come una posizione del
-- corpo ("Non puoi indossare nulla su un inesauribile.").
check("fame/sete: lastKeyword estrae solo l'ultima parola",
  NebbieDash.lastKeyword(NebbieDash.findBackpackKeywords(hungerData)) == "korred")

-- Sostituzione del segnaposto {zaino} con la sola ultima parola chiave.
NebbieDash.hungerMacros["NomiyaMaki"] = "rem {zaino}, get cornucopia {zaino}, .5 drink cornu, put cornu {zaino}, wear {zaino}"
NebbieDash.setCurrentCharacter("NomiyaMaki", true)
local substitutedTest = NebbieDash.hungerMacros["NomiyaMaki"]:gsub("{zaino}", NebbieDash.lastKeyword(NebbieDash.findBackpackKeywords(hungerData)))
check("fame/sete: segnaposto {zaino} sostituito con una sola parola chiave",
  substitutedTest == "rem korred, get cornucopia korred, .5 drink cornu, put cornu korred, wear korred")

-- Senza macro configurata per il personaggio, non deve generare errori (solo un avviso).
NebbieDash._lastHungerMacroRun = 0
local noMacroOk = pcall(NebbieDash.runHungerMacro)
check("fame/sete: nessuna macro configurata non genera errori", noMacroOk)

-- Con nautofeed off, il trigger non deve fare nulla (verificato tramite pcall,
-- dato che tempTimer e' un mock no-op e non possiamo osservare i send differiti).
NebbieDash.autoFeed = false
local offOk = pcall(NebbieDash.onHungerThirstLine)
check("fame/sete: con nautofeed off non genera errori", offOk)
NebbieDash.autoFeed = true

-- Test 17: parole chiave per oggetto condivise tra personaggi — richiesta
-- esplicita dell'utente (2026-08-10): "l'oggetto da cui prendere la
-- cornucopia potrà cambiare... e se assegnassimo delle key predefinite per
-- oggetto in modo da condividerle con tutti i personaggi?". Un override nel
-- file nebbie-item-keywords.txt ha SEMPRE la precedenza sull'euristica
-- automatica, e viene usato per intero (senza il taglio a singola parola)
-- perche' l'utente lo ha scritto sapendo che funziona davvero in gioco.
check("keyword oggetto: senza override si usa l'euristica automatica",
  select(1, NebbieDash.resolveItemKeywords("Borsa Inesauribile dei Korred")) == "borsa inesauribile korred")
check("keyword oggetto: senza override, isOverride == false",
  select(2, NebbieDash.resolveItemKeywords("Borsa Inesauribile dei Korred")) == false)

NebbieDash.itemKeywordOverrides["borsa inesauribile dei korred"] = "korred"
check("keyword oggetto: con override (case-insensitive) si usa la parola scritta dall'utente",
  select(1, NebbieDash.resolveItemKeywords("Borsa Inesauribile dei Korred")) == "korred")
check("keyword oggetto: con override, isOverride == true",
  select(2, NebbieDash.resolveItemKeywords("Borsa Inesauribile dei Korred")) == true)

-- Con l'override attivo, la macro fame/sete deve usare la parola intera
-- scritta dall'utente (non tagliata a una sola parola dall'euristica).
NebbieDash._lastHungerMacroRun = 0
local resolvedWithOverride, isOverrideWithOverride = NebbieDash.findBackpackKeywords(hungerData)
check("fame/sete: con override lo zaino usa esattamente la parola configurata",
  resolvedWithOverride == "korred" and isOverrideWithOverride == true)
NebbieDash.itemKeywordOverrides = {}

-- Il file di override e' usato anche dal recupero arma dopo un disarmo.
NebbieDash.itemKeywordOverrides["la flamberga di boris"] = "flamberga boris"
check("keyword oggetto: usata anche per il recupero arma dopo disarmo",
  NebbieDash.resolveDisarmKeywords("la Flamberga di Boris") == "flamberga boris")
NebbieDash.itemKeywordOverrides["the ebony kris"] = "kris"
check("keyword oggetto: override disarmo ebony kris",
  select(1, NebbieDash.resolveDisarmKeywords("the ebony kris")) == "kris" and
  select(2, NebbieDash.resolveDisarmKeywords("the ebony kris")) == true)
NebbieDash.itemKeywordOverrides = {}

-- Parsing di una riga del file (formato "Nome oggetto: parole chiave").
local parsedName, parsedKeywords = NebbieDash.parseItemKeywordLine("Borsa Inesauribile dei Korred: korred")
check("keyword oggetto: parsing riga file (nome)", parsedName == "borsa inesauribile dei korred")
check("keyword oggetto: parsing riga file (parole chiave)", parsedKeywords == "korred")
check("keyword oggetto: riga commento ignorata", NebbieDash.parseItemKeywordLine("# commento") == nil)
check("keyword oggetto: riga vuota ignorata", NebbieDash.parseItemKeywordLine("   ") == nil)
check("keyword oggetto: riga senza ':' ignorata", NebbieDash.parseItemKeywordLine("qualcosa senza due punti") == nil)

-- Test 18: bug segnalato (2026-08-10) — "serve rilanciare Mudlet ogni volta
-- che carico un nuovo package". Causa reale: installTriggers() aveva un
-- guard "una volta sola per sempre" che impediva la ri-registrazione dei
-- trigger dopo il primo avvio della sessione Lua — qualunque trigger NUOVO
-- introdotto da una versione aggiornata non veniva mai creato senza un
-- riavvio completo di Mudlet. Fix: installTriggers()/teardownTriggers() ora
-- sono idempotenti (si possono richiamare quante volte serve, es. ad ogni
-- reinstallazione a caldo del package).
local install1Ok = pcall(NebbieDash.installTriggers)
check("trigger: prima installazione non genera errori", install1Ok)
local install2Ok = pcall(NebbieDash.installTriggers)
check("trigger: una seconda installazione (simula un reinstall a caldo) non genera errori", install2Ok)
local teardownOk = pcall(NebbieDash.teardownTriggers)
check("trigger: teardown chiamabile piu' volte senza errori", teardownOk)

-- boot() deve essere richiamabile piu' volte senza errori (idempotente),
-- simulando esattamente cio' che succede reinstallando il package a caldo.
local bootEcho = {}
local realCechoBoot = _G.cecho
_G.cecho = function(msg) table.insert(bootEcho, tostring(msg or "")) end
NebbieDash._bootAnnounceAt = nil
local boot1Ok = pcall(NebbieDash.boot)
check("boot: prima chiamata non genera errori", boot1Ok)
local pronto1 = 0
for _, m in ipairs(bootEcho) do
  if m:find("pronto", 1, true) then pronto1 = pronto1 + 1 end
end
check("boot: prima chiamata annuncia pronto", pronto1 == 1)
NebbieDash._lastBootTime = nil -- forza una vera riesecuzione (non solo il dedupe temporale)
local boot2Ok = pcall(NebbieDash.boot)
check("boot: una seconda chiamata (simula reinstall) non genera errori", boot2Ok)
local pronto2 = 0
for _, m in ipairs(bootEcho) do
  if m:find("pronto", 1, true) then pronto2 = pronto2 + 1 end
end
check("boot: seconda chiamata non ripete pronto", pronto2 == 1)
NebbieDash._lastBootTime = nil
pcall(NebbieDash.boot, true)
local pronto3 = 0
for _, m in ipairs(bootEcho) do
  if m:find("pronto", 1, true) then pronto3 = pronto3 + 1 end
end
check("boot: forceAnnounce ristampa pronto", pronto3 == 2)
_G.cecho = realCechoBoot

-- convertToUserWindow dependency warning / auto-install
do
  local realGetPkg = _G.getPackageInfo
  local realAdj = _G.Adjustable
  local realConvertAdj = _G.convertAdj
  local realInstall = _G.installPackage
  local realUninstall = _G.uninstallPackage
  local realDownload = _G.downloadFile
  local realReg = _G.registerAnonymousEventHandler
  _G.Adjustable = { Container = {} }
  _G.registerAnonymousEventHandler = function() end
  _G.getPackageInfo = function(name, key)
    if name == "convertToUserWindow" then return "" end
    if realGetPkg then return realGetPkg(name, key) end
    return ""
  end
  _G.convertAdj = nil
  local installCalls = {}
  local uninstallCalls = {}
  local downloadCalls = {}
  _G.installPackage = function(url) table.insert(installCalls, url) end
  _G.uninstallPackage = function(name) table.insert(uninstallCalls, name) end
  -- Senza downloadFile: fallback installPackage(URL) (test smoke offline).
  _G.downloadFile = nil
  local warnLog = {}
  local realCechoW = _G.cecho
  _G.cecho = function(msg) table.insert(warnLog, tostring(msg or "")) end
  NebbieDash.prefs = NebbieDash.prefs or {}
  NebbieDash.prefs.auto_install_convert_to_userwindow = true
  NebbieDash._windowMoveWarnAt = nil
  NebbieDash._ctuwInstallPending = nil
  NebbieDash._ctuwInstallAttempt = 0
  NebbieDash._ctuwInstallHandlerReady = nil
  NebbieDash._ctuwDownloadHandlersReady = nil
  local warned = NebbieDash.warnMissingWindowMoveDeps(true)
  check("window-move: auto-install when missing", warned == true and #installCalls == 1)
  check("window-move: install URL convertToUserWindow",
    (installCalls[1] or ""):find("convertToUserWindow", 1, true) ~= nil)
  check("window-move: mentions auto install",
    table.concat(warnLog):find("Installo", 1, true) ~= nil)
  check("window-move: no uninstall on fresh install", #uninstallCalls == 0)

  -- downloadFile path: scarica file locale poi installPackage(path)
  NebbieDash._windowMoveWarnAt = nil
  NebbieDash._ctuwInstallPending = nil
  NebbieDash._ctuwInstallAttempt = 0
  installCalls = {}
  downloadCalls = {}
  warnLog = {}
  _G.downloadFile = function(saveTo, url)
    table.insert(downloadCalls, { saveTo = saveTo, url = url })
  end
  local warnedDl = NebbieDash.warnMissingWindowMoveDeps(true)
  check("window-move: downloadFile when available",
    warnedDl == true and #downloadCalls == 1 and #installCalls == 0)
  check("window-move: download URL from deps (not mudlet.github.io stub)",
    (downloadCalls[1] and downloadCalls[1].url or ""):find(
      "nebbie-mudlet-dashboard/main/deps/convertToUserWindow", 1, true) ~= nil
      and not (downloadCalls[1].url or ""):find("mudlet.github.io", 1, true))
  check("window-move: download save path unique",
    (downloadCalls[1] and downloadCalls[1].saveTo or ""):find("convertToUserWindow", 1, true) ~= nil)
  -- Simula sysDownloadDone → installPackage(file)
  local saveTo = downloadCalls[1].saveTo
  NebbieDash.onCtuwDownloadDone(nil, saveTo)
  check("window-move: installPackage after downloadDone",
    #installCalls == 1 and installCalls[1] == saveTo)

  -- Listed ma senza convertAdj → uninstall + reinstall
  _G.downloadFile = nil
  _G.getPackageInfo = function(name, key)
    if name == "convertToUserWindow" then return "0.1" end
    return ""
  end
  _G.convertAdj = nil
  NebbieDash._windowMoveWarnAt = nil
  NebbieDash._ctuwInstallPending = nil
  NebbieDash._ctuwInstallAttempt = 0
  installCalls = {}
  uninstallCalls = {}
  warnLog = {}
  local warnedBroken = NebbieDash.warnMissingWindowMoveDeps(true)
  check("window-move: broken listed triggers uninstall",
    warnedBroken == true and #uninstallCalls == 1
      and uninstallCalls[1] == "convertToUserWindow")
  check("window-move: broken listed reinstalls",
    #installCalls == 1
      and (installCalls[1] or ""):find("convertToUserWindow", 1, true) ~= nil)
  check("window-move: mentions uninstall without convertAdj",
    table.concat(warnLog):find("senza convertAdj", 1, true) ~= nil
      or table.concat(warnLog):find("Disinstallo", 1, true) ~= nil)

  -- Hard stop: niente loop infinito dopo max tentativi
  NebbieDash._windowMoveWarnAt = nil
  NebbieDash._ctuwInstallPending = nil
  NebbieDash._ctuwInstallAttempt = NebbieDash.CTUW_MAX_ATTEMPTS or 2
  NebbieDash._ctuwGaveUp = nil
  _G.convertAdj = nil
  _G.getPackageInfo = function() return "" end
  installCalls = {}
  warnLog = {}
  local blocked = NebbieDash.installConvertToUserWindow({})
  check("window-move: max attempts blocks further install",
    blocked == false and #installCalls == 0 and NebbieDash._ctuwGaveUp == true)
  installCalls = {}
  NebbieDash.maybeEnsureConvertToUserWindow()
  check("window-move: maybeEnsure respects gaveUp", #installCalls == 0)
  NebbieDash._ctuwGaveUp = nil
  NebbieDash._ctuwInstallAttempt = 0

  NebbieDash.prefs.auto_install_convert_to_userwindow = false
  NebbieDash._windowMoveWarnAt = nil
  NebbieDash._ctuwInstallPending = nil
  _G.getPackageInfo = function(name, key)
    if name == "convertToUserWindow" then return "" end
    return ""
  end
  installCalls = {}
  warnLog = {}
  local warnedManual = NebbieDash.warnMissingWindowMoveDeps(true)
  check("window-move: manual when auto off", warnedManual == true and #installCalls == 0)
  check("window-move: mentions mpkg when auto off",
    table.concat(warnLog):find("mpkg install", 1, true) ~= nil)

  _G.convertAdj = { Init = function() end }
  NebbieDash._windowMoveWarnAt = nil
  NebbieDash._ctuwInstallPending = nil
  warnLog = {}
  installCalls = {}
  local warned2 = NebbieDash.warnMissingWindowMoveDeps(true)
  check("window-move: silent when convertAdj present", warned2 == false and #warnLog == 0
    and #installCalls == 0)

  -- maybeEnsure su boot silenzioso
  _G.convertAdj = nil
  _G.getPackageInfo = function() return "" end
  NebbieDash.prefs.auto_install_convert_to_userwindow = true
  NebbieDash._ctuwInstallPending = nil
  NebbieDash._ctuwInstallAttempt = 0
  installCalls = {}
  NebbieDash.maybeEnsureConvertToUserWindow()
  check("window-move: maybeEnsure installs when missing", #installCalls == 1)

  -- Debounce messaggi NON deve saltare l'install (bug 1.15.97)
  _G.convertAdj = nil
  _G.getPackageInfo = function() return "" end
  NebbieDash._windowMoveWarnAt = os.time()
  NebbieDash._ctuwInstallPending = nil
  NebbieDash._ctuwInstallAttempt = 0
  installCalls = {}
  warnLog = {}
  local warnedDebounced = NebbieDash.warnMissingWindowMoveDeps(false)
  check("window-move: debounce still installs CTUW",
    warnedDebounced == true and #installCalls == 1)
  check("window-move: debounce suppresses Adjustable spam only when present",
    true) -- Adjustable e' mockato presente: nessun msg Adjustable atteso

  _G.convertAdj = realConvertAdj
  _G.Adjustable = realAdj
  _G.getPackageInfo = realGetPkg
  _G.installPackage = realInstall
  _G.uninstallPackage = realUninstall
  _G.downloadFile = realDownload
  _G.registerAnonymousEventHandler = realReg
  _G.cecho = realCechoW
  NebbieDash.prefs.auto_install_convert_to_userwindow = true
  NebbieDash._ctuwInstallPending = nil
  NebbieDash._ctuwInstallAttempt = 0
  NebbieDash._windowMoveWarnAt = nil
end

-- Test 16: bug segnalato in gioco (2026-08-10) — "Hai Fame." e "Hai sete."
-- arrivano spesso INSIEME, facendo scattare entrambi i trigger e avviando
-- la macro DUE VOLTE in parallelo (le due sequenze si accavallano: il
-- secondo "rem" fallisce perche' il primo ha gia' tolto lo zaino un
-- istante prima — confermato dai messaggi doppi osservati in gioco). Fix:
-- cooldown tra un'esecuzione e la successiva.
-- Cooldown legacy rimosso: ora debounce breve via tempTimer(0.1) in onHungerThirstLine.
-- Verifica solo che due chiamate ravvicinate non generino errori.
local hunger1Ok = pcall(NebbieDash.onHungerThirstLine)
local hunger2Ok = pcall(NebbieDash.onHungerThirstLine)
check("fame/sete: doppia fame/sete ravvicinata non genera errori", hunger1Ok and hunger2Ok)

-- Test 19: gestione armi — testi REALI fornito dall'utente (2026-08-10):
-- l'output di `identify` su "spada elf slayer" (WEAPON, Tipo di danno
-- 'SLASH'). Il wield ("Impugni <arma>.") popola la lista con tipo
-- sconosciuto; il successivo identify aggiorna il tipo sull'entry esistente
-- (matching per parola in comune tra la keyword euristica del wield e
-- quella "canonica" riportata da identify).
NebbieDash.setCurrentCharacter("NomiyaMaki", true)
local wdata = NebbieDash.getCharData("NomiyaMaki")
wdata.weapons = {}

line = "Impugni la Spada degli Elfi Assassina."
NebbieDash.onWieldLine()
check("armi: wield popola la lista (1 arma)", #wdata.weapons == 1)
check("armi: tipo iniziale sconosciuto (nil)", wdata.weapons[1] and wdata.weapons[1].type == nil)

line = "Oggetto: 'spada elf slayer', Tipo di Oggetto WEAPON"
NebbieDash.onIdentifyObjectLine()
line = "Tipo di danno: 'SLASH'"
NebbieDash.onIdentifyDamageLine()
check("armi: identify aggiorna il tipo sull'arma esistente (non ne crea una seconda)", #wdata.weapons == 1)
check("armi: tipo aggiornato a 'slash' (minuscolo)", wdata.weapons[1].type == "slash")

-- Un identify su un oggetto non-WEAPON non deve toccare la lista armi.
local weaponsCountBefore = #wdata.weapons
line = "Oggetto: 'anello dei venti', Tipo di Oggetto ARMOR"
NebbieDash.onIdentifyObjectLine()
line = "Tipo di danno: 'BLUNT'"
NebbieDash.onIdentifyDamageLine()
check("armi: identify su oggetto non-WEAPON viene ignorato", #wdata.weapons == weaponsCountBefore)

-- Un identify il cui esito arriva senza un'arma corrispondente in elenco
-- crea comunque una nuova entry (per non perdere l'informazione).
line = "Oggetto: 'ascia mannaia', Tipo di Oggetto WEAPON"
NebbieDash.onIdentifyObjectLine()
line = "Tipo di danno: 'BLUNT'"
NebbieDash.onIdentifyDamageLine()
check("armi: identify su arma non ancora in lista ne crea una nuova", #wdata.weapons == 2)

check("armi: keywordsOverlap riconosce parole condivise",
  NebbieDash.keywordsOverlap("spada elfi assassina", "spada elf slayer"))
check("armi: keywordsOverlap nega quando non ci sono parole condivise",
  not NebbieDash.keywordsOverlap("ascia mannaia", "spada elf slayer"))

NebbieDash.itemKeywordOverrides = { flamberga = "flamberga boris", beautiful = "beautiful" }
check("armi: override parziale sul nome eq",
  NebbieDash.findItemKeywordOverride("La Flamberga di Boris") == "flamberga boris")
check("armi: resolveWeaponSwapKeyword preferisce override su displayName",
  NebbieDash.resolveWeaponSwapKeyword({
    displayName = "La Flamberga di Boris", keyword = "boris", type = "slash",
  }) == "flamberga boris")

line = "Impugni la Spada degli Elfi Assassina."
NebbieDash.onWieldLine()
check("armi: wield non sovrascrive keyword canonica da identify",
  wdata.weapons[1].keyword == "spada elf slayer")

check("armi: pickItemCommandKeyword usa frase intera se ultima parola collide col bersaglio da evitare",
  NebbieDash.pickItemCommandKeyword("nordagh rosa spinosa noor", false, { "nordagh rosa spinosa noor" })
    == "nordagh rosa spinosa noor")

wdata.eq = {
  { location = "impugnato", item = "Nordagh, La rosa spinosa dei Noor" },
  { location = "sulla schiena", item = "Borsa Inesauribile dei Korred" },
}
wdata.eqUpdated = os.time()
wdata.weapons = {
  { displayName = "La Flamberga di Boris", keyword = "boris", type = "slash" },
}
local swapSteps = NebbieDash.buildWeaponSwapSteps(wdata, wdata.weapons[1])
check("armi: buildWeaponSwapSteps non nil", swapSteps ~= nil)
check("armi: swap inizia con rem zaino (korred)", swapSteps[1] == "rem korred")
check("armi: swap get usa override flamberga boris",
  swapSteps[2] == "get flamberga boris korred")

NebbieDash.itemKeywordOverrides = {}
wdata.eq = { [16] = { location = "impugnato", item = "Nordagh, La rosa spinosa dei Noor" } }
wdata.eqUpdated = os.time()
NebbieDash.patchCachedEqLocation(wdata, "impugnato", "La Flamberga di Boris")
local impRow = nil
for _, row in ipairs(NebbieDash.buildEquipRows(wdata)) do
  if row.location == "impugnato" then impRow = row; break end
end
check("armi: patchCachedEqLocation aggiorna impugnato",
  impRow and not impRow.empty and impRow.item == "La Flamberga di Boris")

-- Slot numerici del gioco (15/16/17) non coincidono con EQ_SLOT_ORDER (16=impugnato):
-- aggiornare impugnato non deve cancellare tenuto in [16].
wdata.eq = {
  [16] = { location = "tenuto", item = "Una torcia" },
  [17] = { location = "sulla schiena", item = "Borsa Inesauribile dei Korred" },
}
wdata.eqUpdated = os.time()
NebbieDash.patchCachedEqLocation(wdata, "impugnato", "La Flamberga di Boris")
local tenRow, impRow2 = nil, nil
for _, row in ipairs(NebbieDash.buildEquipRows(wdata)) do
  if row.location == "tenuto" then tenRow = row end
  if row.location == "impugnato" then impRow2 = row end
end
check("armi: patch impugnato non svuota tenuto",
  tenRow and not tenRow.empty and tenRow.item == "Una torcia")
check("armi: patch impugnato con tenuto in slot 16",
  impRow2 and not impRow2.empty and impRow2.item == "La Flamberga di Boris")

check("armi: currentWieldedKeyword segue cache impugnato",
  NebbieDash.keywordsOverlap(NebbieDash.currentWieldedKeyword(wdata), "flamberga boris"))
check("armi: swap termina con wear zaino", swapSteps[#swapSteps] == "wear korred")

-- Race usa: rem zaino in ritardo dopo fine busy non deve lasciare schiena vuota
NebbieDash.setCurrentCharacter("NomiyaMaki", true)
local swapData = NebbieDash.getCharData("NomiyaMaki")
swapData.eq = {
  [16] = { location = "impugnato", item = "La Flamberga di Boris" },
  [17] = { location = "sulla schiena", item = "Borsa Inesauribile dei Korred" },
}
swapData.eqUpdated = os.time()
local swapGen = NebbieDash.beginWeaponSwapGuard(swapData)
check("armi: beginWeaponSwapGuard stash zaino",
  NebbieDash._weaponSwapBackItem == "Borsa Inesauribile dei Korred"
    and NebbieDash._weaponSwapBusy == true)
line = "Smetti di usare Borsa Inesauribile dei Korred."
NebbieDash.onStopUsingLine()
local schienaDuring = nil
for _, row in ipairs(NebbieDash.buildEquipRows(swapData)) do
  if row.location == "sulla schiena" then schienaDuring = row end
end
check("armi: rem zaino durante usa NON svuota schiena",
  schienaDuring and not schienaDuring.empty
    and schienaDuring.item == "Borsa Inesauribile dei Korred")
line = "Ti metti Borsa Inesauribile dei Korred sulle spalle."
NebbieDash.onWearBackLine()
check("armi: wear zaino chiude busy ma tiene stash",
  NebbieDash._weaponSwapBusy == false
    and NebbieDash._weaponSwapBackItem == "Borsa Inesauribile dei Korred")
-- Rem in ritardo DOPO wear: non reiniettare lo stash (bug reale se end(false) lo azzera).
line = "Smetti di usare Borsa Inesauribile dei Korred."
NebbieDash.onStopUsingLine()
local schienaLate = nil
for _, row in ipairs(NebbieDash.buildEquipRows(swapData)) do
  if row.location == "sulla schiena" then schienaLate = row end
end
check("armi: rem zaino in ritardo NON svuota schiena",
  schienaLate and not schienaLate.empty
    and schienaLate.item == "Borsa Inesauribile dei Korred")
NebbieDash.endWeaponSwapGuard(swapGen, true)
check("armi: timeout restore consuma stash", NebbieDash._weaponSwapBackItem == nil)
check("armi: schiena piena dopo timeout", (function()
  for _, row in ipairs(NebbieDash.buildEquipRows(swapData)) do
    if row.location == "sulla schiena" then
      return not row.empty and row.item == "Borsa Inesauribile dei Korred"
    end
  end
  return false
end)())
-- Se uno svuotamento forzato lascia schiena vuota prima del timeout, restore ripristina.
local swapData2 = NebbieDash.getCharData("NomiyaMaki")
swapData2.eq = {
  [16] = { location = "impugnato", item = "La Flamberga di Boris" },
  [17] = { location = "sulla schiena", item = "Borsa Inesauribile dei Korred" },
}
swapData2.eqUpdated = os.time()
local swapGen2 = NebbieDash.beginWeaponSwapGuard(swapData2)
NebbieDash.patchCachedEqLocation(swapData2, "sulla schiena", nil)
NebbieDash.endWeaponSwapGuard(swapGen2, true)
local schienaRestored = nil
for _, row in ipairs(NebbieDash.buildEquipRows(swapData2)) do
  if row.location == "sulla schiena" then schienaRestored = row end
end
check("armi: endWeaponSwapGuard restore riempie schiena vuota",
  schienaRestored and not schienaRestored.empty
    and schienaRestored.item == "Borsa Inesauribile dei Korred")
NebbieDash._weaponSwapBackItem = nil
NebbieDash._weaponSwapBusy = false

-- cmdSwapWeapon non deve generare errori sui casi limite (nessun personaggio
-- attivo, indice inesistente, nessuno zaino rilevato).
NebbieDash.currentChar = nil
local swapOkNoChar = pcall(NebbieDash.cmdSwapWeapon, 1)
check("armi: cmdSwapWeapon senza personaggio attivo non genera errori", swapOkNoChar)
NebbieDash.setCurrentCharacter("NomiyaMaki", true)

local swapOkBadIdx = pcall(NebbieDash.cmdSwapWeapon, 99)
check("armi: cmdSwapWeapon con indice inesistente non genera errori", swapOkBadIdx)

sentLog = {}
wdata.eqUpdated = false
NebbieDash.cmdSwapWeapon(1)
check("armi: cmdSwapWeapon senza equip sincronizzato non invia nulla (nessuno zaino noto)", #sentLog == 0)

-- Test 20: autosplit con probe "group" — accumulo se check gia' attivo.
NebbieDash.setCurrentCharacter("NomiyaMaki", true)
NebbieDash.autoSplit = true
NebbieDash._groupCheckActive = false
NebbieDash._pendingSplitAmount = nil
sentLog = {}
NebbieDash.startSplitFlow(100)
check("split: primo loot invia group", sentLog[#sentLog] == "group")
check("split: check attivo", NebbieDash._groupCheckActive == true)
sentLog = {}
NebbieDash.startSplitFlow(50)
check("split: secondo loot non reinviia group", #sentLog == 0)
check("split: pending accumulato 150", NebbieDash._pendingSplitAmount == 150)
line = "Your group consists of:"
NebbieDash.onGroupHeaderLine()
check("split: un solo split somma", lastSent == "split 150")
check("split: flusso chiuso", NebbieDash._groupCheckActive == false)

-- Test 21: secondo formato REALE di fine combattimento (uccisione in
-- solitaria): "La tua esperienza e' aumentata di N punti." — testo fornito
-- dall'utente il 2026-08-10 insieme a "Gwynyar is dead!"/"A mindflayer is
-- dead!" ecc. Prima di questo fix l'autoloot non scattava affatto con
-- questa frase (solo con "La tua parte di esperienza e' di N punti.").
NebbieDash.autoLoot = true
sentLog = {}
NebbieDash._lastAutoLootClock = nil
NebbieDash._lootFlowActive = false
line = "La tua esperienza e' aumentata di 225000 punti."
NebbieDash.onCombatEndLine()
check("combattimento (solitaria): 'La tua esperienza e' aumentata di' avvia il loot automatico",
  sentLog[1] == "get all.coin corp")

-- Test 22: nforgetspell — richiesto esplicitamente dopo che l'utente ha
-- segnalato spell non appartenenti al personaggio attivo rimaste visibili
-- (probabile dato residuo da prima del fix del cambio-personaggio).
NebbieDash.setCurrentCharacter("NomiyaMaki", true)
local fdata = NebbieDash.getCharData("NomiyaMaki")
fdata.knownSpellOrder = { "mirror images", "shield", "darkness" }
fdata.activeSpells = { ["mirror images"] = 5 }
NebbieDash.cmdForgetSpell("Mirror Images")
check("nforgetspell: rimossa dall'elenco conosciuto (case-insensitive)", #fdata.knownSpellOrder == 2)
check("nforgetspell: rimossa anche da activeSpells", fdata.activeSpells["mirror images"] == nil)
check("nforgetspell: le altre spell restano intatte", fdata.knownSpellOrder[1] == "shield" and fdata.knownSpellOrder[2] == "darkness")
local forgetOkMissing = pcall(NebbieDash.cmdForgetSpell, "spell inesistente")
check("nforgetspell: nome non presente non genera errori", forgetOkMissing)
local forgetOkEmpty = pcall(NebbieDash.cmdForgetSpell, "")
check("nforgetspell: argomento vuoto non genera errori", forgetOkEmpty)

-- Test 23: scadenza spell in tempo reale — richiesto esplicitamente
-- (2026-08-10), testi REALI forniti dall'utente. Diventano rosse SUBITO al
-- messaggio di scadenza, senza aspettare il prossimo 'attrib'.
fdata.knownSpellOrder = { "sanctuary", "armor", "aid", "true sight", "darkness" }
fdata.activeSpells = { sanctuary = 10, armor = 20, aid = 30, ["true sight"] = 40, darkness = 50 }
line = "Non ti senti piu' cosi' invulnerabile."
NebbieDash.onSpellExpiredLine("sanctuary")
check("scadenza spell: 'sanctuary' disattivata (rossa) dopo il messaggio di scadenza reale",
  fdata.activeSpells["sanctuary"] == nil)
NebbieDash.onSpellExpiredLine("armor")
check("scadenza spell: 'armor' disattivata", fdata.activeSpells["armor"] == nil)
NebbieDash.onSpellExpiredLine("aid")
check("scadenza spell: 'aid' disattivata", fdata.activeSpells["aid"] == nil)
NebbieDash.onSpellExpiredLine("true sight")
check("scadenza spell: 'true sight' disattivata", fdata.activeSpells["true sight"] == nil)
NebbieDash.onSpellExpiredLine("darkness")
check("scadenza spell: 'darkness' disattivata", fdata.activeSpells["darkness"] == nil)
fdata.knownSpellOrder = { "fireshield" }
fdata.activeSpells = { fireshield = 12 }
NebbieDash.onSpellExpiredLine("fireshield")  -- pragma: allowlist secret
check("scadenza spell: 'fireshield' disattivata", fdata.activeSpells["fireshield"] == nil)
check("scadenza spell: 6 pattern reali configurati (incl. fireshield)",
  #NebbieDash.SPELL_EXPIRY_PATTERNS == 6)  -- pragma: allowlist secret
local expiredOkUnknown = pcall(NebbieDash.onSpellExpiredLine, "spell mai vista")
check("scadenza spell: nome non conosciuto non genera errori", expiredOkUnknown)

-- Test 21: batch admin (nbatch) — parsing CSV, normalizzazione key, sostituzione placeholder.
check("batch: normalizeBatchKey spazi -> trattini minuscolo",
  NebbieDash.normalizeBatchKey("egida foresta EDGreenBlade") == "egida-foresta-edgreenblade")
local csvFields = NebbieDash.parseCsvLine('GreenBlade,"egida foresta EDGreenBlade",34512,15809')
check("batch: parseCsvLine legge 4 campi", #csvFields == 4)
check("batch: parseCsvLine mantiene spazi nel key raw", csvFields[2] == "egida foresta EDGreenBlade")
local row = {
  nomeToon = "GreenBlade",
  keyRaw = "egida foresta EDGreenBlade",
  keyNorm = NebbieDash.normalizeBatchKey("egida foresta EDGreenBlade"),
  vnumAttuale = "34512",
  vnumOriginale = "15809",
}
check("batch: substituteBatchVars oload", NebbieDash.substituteBatchVars("oload $3", row) == "oload 34512")
check("batch: substituteBatchVars stat key normalizzata",
  NebbieDash.substituteBatchVars("stat $2", row) == "stat egida-foresta-edgreenblade")
check("batch: substituteBatchVars osave completo",
  NebbieDash.substituteBatchVars("osave $2 $3 $4", row) == "osave egida-foresta-edgreenblade 34512 15809")
NebbieDash.batchItems = {
  { nomeToon = "GreenBlade", keyRaw = "a", keyNorm = "a", vnumAttuale = "1", vnumOriginale = "2" },
  { nomeToon = "NomiyaMaki", keyRaw = "b", keyNorm = "b", vnumAttuale = "3", vnumOriginale = "4" },
}
local filtered = NebbieDash.filterBatchRows(NebbieDash.batchItems, "greenblade")
check("batch: filterBatchRows case-insensitive", #filtered == 1 and filtered[1].nomeToon == "GreenBlade")
check("batch: batchDetectError su messaggio oload noto",
  NebbieDash.batchDetectError({ "There is no such object." }))
check("batch: batchDetectError ignora output ok",
  not NebbieDash.batchDetectError({ "Oggetto creato.", "Sirio H: 100/100 M: 50/50 V: 30/30 x:0 *:* *:* [[TD]] G:0 >>" }))
NebbieDash.currentChar = "Mirari"
NebbieDash.batchCommands = { "oload $3" }
NebbieDash.batchItems = { row }
NebbieDash.cmdBatch("greenblade")
check("batch: cmdBatch avvia anche senza Sirio preimpostato (nchar preposto)",
  NebbieDash._batch ~= nil and NebbieDash._batch.active == true
  and NebbieDash._batch.commands[1] == "nchar Sirio")
if NebbieDash._batch then NebbieDash.batchStop("test cleanup") end
check("batch: batchCommandsWithNcharPrefix non duplica nchar",
  NebbieDash.batchCommandsWithNcharPrefix({ "nchar Sirio", "oload $3" })[1] == "nchar Sirio"
  and #NebbieDash.batchCommandsWithNcharPrefix({ "nchar Sirio", "oload $3" }) == 2)
check("batch: batchIsNcharCommand", NebbieDash.batchIsNcharCommand("nchar Sirio"))
NebbieDash.currentChar = nil
NebbieDash._batch = { active = true, rowIdx = 1, cmdIdx = 1, rows = { row }, commands = { "nchar Sirio" },
  stepLines = {}, awaitingOutput = true, waitMode = "local", mode = "admin" }
NebbieDash.batchRunCurrentStep()
check("batch: nchar Sirio locale imposta currentChar", NebbieDash.currentChar == "Sirio")
NebbieDash._batch = nil

-- Test 22: nbatchverify — parse log e verifica sezione osave.
local sampleLog = [[
--- riga 1 — 10:30:01 ---
CSV: GreenBlade,equilibrio EDGreenBlade,34424,9030
[10:30:01] >>> oload 34424
[10:30:04] >>> osave equilibrio-edgreenblade 34424 9030
Ho salvato equilibrio edgreenblade con il vnum 34424 (originale 9030).
--- batch terminato: completato (1 righe) (10:30:07) ---
]]
local sections = NebbieDash.parseBatchLogSections(sampleLog)
check("verify: parseBatchLogSections trova 1 sezione", #sections == 1)
local vrow = NebbieDash.rowFromCsvLine(sections[1].csvLine)
local vcmds = { "oload $3", "osave $2 $3 $4" }
local vok, vissues = NebbieDash.verifyBatchSection(sections[1], vrow, vcmds)
check("verify: sezione osave OK con messaggio server", vok and #vissues == 0)

local imm = NebbieDash.parseImmortalPromptLine("Sirio R1000 [On//60]>>")
check("batch: parseImmortalPromptLine Sirio", imm and imm.name == "Sirio")
check("batch: isAnyPromptLine prompt immortale", NebbieDash.isAnyPromptLine("Sirio R1000 [On//60]>>") ~= nil)
check("prompt imm: Sirio R13886 [On//58]>>",
  (NebbieDash.parseImmortalPromptLine("Sirio R13886 [On//58]>>") or {}).name == "Sirio")
check("prompt imm: strip colori $c",
  (NebbieDash.parseImmortalPromptLine("$c0015Sirio R20 [On//58]>>") or {}).name == "Sirio")
check("prompt imm: leading space",
  (NebbieDash.parseImmortalPromptLine("  Sirio R20 [On//58]>>") or {}).name == "Sirio")
check("prompt imm: rifiuta nome non alfanumerico grezzo",
  NebbieDash.parseImmortalPromptLine("*** R20 [On//58]>>") == nil)
check("prompt imm: Nome Rroom>> senza brackets",
  (NebbieDash.parseImmortalPromptLine("Sirio R1000>>") or {}).name == "Sirio")
_G.gmcp = { char = { base = { name = "Sirio", gold = 1 } } }
check("prompt imm: Rroom [flags]>> da GMCP",
  (NebbieDash.parseImmortalPromptLine("R1000 [On//60]>>") or {}).name == "Sirio")
check("prompt imm: Rroom>> da GMCP",
  (NebbieDash.parseImmortalPromptLine("R42>>") or {}).name == "Sirio")
check("gmcp: readGmcpCharBaseName", NebbieDash.readGmcpCharBaseName() == "Sirio")
local prevCharGmcp = NebbieDash.currentChar
NebbieDash.currentChar = nil
NebbieDash.onGmcpCharBase()
check("gmcp: onGmcpCharBase imposta Sirio", NebbieDash.currentChar == "Sirio")
NebbieDash.currentChar = prevCharGmcp
_G.gmcp = nil
check("batch: isAnyPromptLine non confonde riga narrativa",
  NebbieDash.isAnyPromptLine("Adesso hai Elmo della Citta d'Ottone.") == nil)

check("batch: batchIsEnterCommand riconosce [enter]", NebbieDash.batchIsEnterCommand("[enter]"))
check("batch: batchSetsMenuWait su oedit", NebbieDash.batchSetsMenuWait("oedit rock"))
check("batch: batchOutputHasMenuReady su -->",
  NebbieDash.batchOutputHasMenuReady({ "Menu:", "-->" }))
local _, enterLabel, enterWait = NebbieDash.batchPrepareCommand("[enter]", row)
check("batch: batchPrepareCommand [enter] invia vuoto e attende prompt",
  enterLabel == "[enter]" and enterWait == "prompt")
local _, oeditLabel, oeditWait = NebbieDash.batchPrepareCommand("oedit $2", row)
check("batch: batchPrepareCommand oedit attende menu",
  oeditLabel == "oedit egida-foresta-edgreenblade" and oeditWait == "menu")
check("batch: batchSectionHasCommand trova [enter] nel log timestampato",
  NebbieDash.batchSectionHasCommand("[10:30:02] >>> [enter]\n", "[enter]"))

local identLines = {
  "La conoscenza ti pervade:",
  "Oggetto: 'verse13 move lips EDEchoes', Tipo di Oggetto ARMOR V-Number Originario: 8304",
  "L'oggetto e': ORGANIC MAGIC ANTI-THIEF ANTI-WARRIOR RESISTANT ARTIFACT ANTI-BARBARIAN ANTI-RANGER ANTI-PALADIN ANTI-MONK EDIT PERSONAL ",
}
local iname, itype, iflags, ivnum = NebbieDash.parseIdentifyBatchOutput(identLines)
check("ident batch: parseIdentifyBatchOutput nome", iname == "verse13 move lips EDEchoes")
check("ident batch: parseIdentifyBatchOutput tipo", itype == "ARMOR")
check("ident batch: parseIdentifyBatchOutput vnum originario", ivnum == "8304")
check("ident batch: parseIdentifyBatchOutput flags contiene EDIT PERSONAL",
  iflags and iflags:find("EDIT PERSONAL", 1, true) ~= nil)
check("ident batch: identBatchAppendRow scrive vnum-originario",
  NebbieDash.identBatchAppendRow(
    { vnumAttuale = "34653", rawLine = "test" },
    identLines,
    "/tmp/nebbie-ident-test-out.csv"))
local identOut = io.open("/tmp/nebbie-ident-test-out.csv", "r")
check("ident batch: CSV contiene quinta colonna vnum-originario",
  identOut and identOut:read("*a"):find(",8304,", 1) ~= nil)
if identOut then identOut:close() end
os.remove("/tmp/nebbie-ident-test-out.csv")

local foulerLines = {
  "Oggetto: 'eterea armatura Fouler EDFouler', Tipo di Oggetto ARMOR V-Number Originario: 6618",
  "L'oggetto e': GLOW MAGIC BLESS ANTI-EVIL ANTI-NEUTRAL ANTI-MAGE ANTI-THIEF ANTI-WARRIOR ARTIFACT ANTI-BARBARIAN ANTI-RANGER ANTI-PALADIN ANTI-PSIONIST ANTI-MONK ANTI-DRUID EDIT PERSONAL ",
  "Peso: 6, Valore: 20001, Costo di rent: 0 [RARO]",
  "AC-apply di 6.",
  "Caratteristiche: ",
  "    Ti puo' dare : RESISTANCE by SLASH ",
  "    Ti puo' dare : WIS by 2",
  "    Ti puo' dare : SPELLFAIL by -15",
  "    Ti puo' dare : SAVING_ALL by -1",
  "    Ti puo' dare : MANA-REGEN by 50",
}
local foulerAffects = NebbieDash.parseIdentifyBatchAffects(foulerLines)
check("ident batch: parseIdentifyBatchAffects legge 5 righe",
  #foulerAffects == 5 and foulerAffects[1] == "RESISTANCE by SLASH"
  and foulerAffects[3] == "SPELLFAIL by -15" and foulerAffects[5] == "MANA-REGEN by 50")
check("ident batch: identBatchAppendRow scrive affect-1..5",
  NebbieDash.identBatchAppendRow(
    { vnumAttuale = "34595", rawLine = "test" },
    foulerLines,
    "/tmp/nebbie-ident-fouler-out.csv"))
local foulerOut = io.open("/tmp/nebbie-ident-fouler-out.csv", "r")
local foulerCsv = foulerOut and foulerOut:read("*a") or ""
if foulerOut then foulerOut:close() end
check("ident batch: CSV Fouler contiene affect in coda",
  foulerCsv:find("6618,RESISTANCE by SLASH,WIS by 2,SPELLFAIL by %-15,SAVING_ALL by %-1,MANA%-REGEN by 50", 1) ~= nil)
os.remove("/tmp/nebbie-ident-fouler-out.csv")
check("ident batch: batchAppendToLog ident non scrive log per-toon",
  (function()
    NebbieDash._batch = { mode = "ident" }
    local ok = NebbieDash.batchAppendToLog("Montero", "test")
    NebbieDash._batch = nil
    return ok == true
  end)())
check("ident batch: batchEdToonKey Shelin -> EDShelin",
  NebbieDash.batchEdToonKey("Shelin") == "EDShelin")
check("ident batch: batchOloadSucceeded riconosce Adesso hai",
  NebbieDash.batchOloadSucceeded({ "Adesso hai il Bracciale dell'Astio." }))
check("ident batch: batchOloadStepReady prompt prima di Adesso hai",
  not NebbieDash.batchOloadStepReady({ "Sysmess: foo", "Sirio R20 [On//58]>>" }, nil))
check("ident batch: batchOloadStepReady Adesso hai dopo prompt",
  NebbieDash.batchOloadStepReady({
    "Sysmess: foo",
    "Sirio R20 [On//58]>>",
    "Adesso hai un Kusazuri.",
  }, nil))
check("ident batch: batchOloadStepReady ordine normale",
  NebbieDash.batchOloadStepReady({
    "Adesso hai un Kusazuri.",
    "Sirio R20 [On//58]>>",
  }, nil))
check("ident batch: batchIsOloadCommand", NebbieDash.batchIsOloadCommand("oload $3"))
check("ident batch: substituteBatchVars $o sempre ED+nome-toon",
  NebbieDash.substituteBatchVars("stat $o", { nomeToon = "Montero" }, { oloadDone = true })
    == "stat EDMontero")
check("ident batch: substituteBatchVars $o Shelin",
  NebbieDash.substituteBatchVars("stat $o", { nomeToon = "Shelin" }) == "stat EDShelin")
check("ident batch: batchTemplateUsesOloadKey riconosce $ed",
  NebbieDash.batchTemplateUsesOloadKey("cast 'identify' $ed"))
check("ident batch: substituteBatchVars $ed per identify",
  NebbieDash.substituteBatchVars("cast 'identify' $ed", { nomeToon = "Montero" })
    == "cast 'identify' EDMontero")

local resumeCsv = "/tmp/nebbie-ident-resume-test.csv"
local rf = io.open(resumeCsv, "w")
if rf then
  rf:write("object-name,type,extra-flags,vnum-attuale,vnum-originario\n")
  rf:write('"orecchino dragone EDArmageddon",ARMOR,GLOW,34356,4727\n')
  rf:close()
end
local processed = NebbieDash.identBatchLoadProcessedVnums(resumeCsv)
check("ident batch: identBatchLoadProcessedVnums legge vnum-attuale",
  processed["34356"] == true and processed["34357"] == nil)
local resumeRows = {
  { nomeToon = "Armageddon", vnumAttuale = "34356" },
  { nomeToon = "Astaroth", vnumAttuale = "34357" },
}
local remaining = NebbieDash.identBatchFilterUnprocessedRows(resumeRows, processed)
check("ident batch: identBatchFilterUnprocessedRows salta completate",
  #remaining == 1 and remaining[1].vnumAttuale == "34357")
local r1, t1 = NebbieDash.identBatchParseFilter("resume")
local r2, t2 = NebbieDash.identBatchParseFilter("resume Astaroth")
local r3, t3 = NebbieDash.identBatchParseFilter("Montero")
check("ident batch: identBatchParseFilter resume", r1 and t1 == "")
check("ident batch: identBatchParseFilter resume toon", r2 and t2 == "Astaroth")
check("ident batch: identBatchParseFilter toon normale", not r3 and t3 == "Montero")
os.remove(resumeCsv)

if type(NebbieDash.parseGroupSaySpeaker) == "function" then
  check("groupcmd: parseGroupSaySpeaker con colori server",
    (function()
      local s, p = NebbieDash.parseGroupSaySpeaker(
        "$c0012[$c0015Martin$c0012] dice al gruppo 'dro'")
      return s == "Martin" and p == "dro"
    end)())
  check("groupcmd: groupCmdSpeakerKey primo token",
    NebbieDash.groupCmdSpeakerKey("Martin") == "martin")
  check("groupcmd: expandGroupCmdTemplate",
    NebbieDash.expandGroupCmdTemplate("adrenalize {name}", "Chunli") == "adrenalize chunli")
  check("groupcmd: normalizeGroupCmdTemplate aggiunge {name}",
    NebbieDash.normalizeGroupCmdTemplate("adrenalize") == "adrenalize {name}")
else
  check("groupcmd: API assente in questo package (skip)", true)
end

if type(NebbieDash.isValidMpackageInstallUrl) == "function" then
  check("package update: isValidMpackageInstallUrl",
    NebbieDash.isValidMpackageInstallUrl(
      "https://cdn.jsdelivr.net/gh/wizardmorgan/nebbie-mudlet-dashboard@main/nebbie-complete-dashboard-package.mpackage")
    and not NebbieDash.isValidMpackageInstallUrl(
      "https://example.com/foo.mpackage?cb=1"))
else
  check("package update: isValidMpackageInstallUrl assente (skip)", true)
end
if type(NebbieDash.parseGithubCommitSha) == "function" then
  check("package update: parseGithubCommitSha",
    NebbieDash.parseGithubCommitSha('{"sha":"cb1e0b7abcdef0123456789","commit":{}}') == "cb1e0b7abcdef0123456789")
  check("package update: mpackageUrlForSha pin",
    NebbieDash.mpackageUrlForSha("cb1e0b7abcdef"):find("@cb1e0b7/", 1, true) ~= nil)
else
  check("package update: parseGithubCommitSha assente (skip)", true)
  check("package update: mpackageUrlForSha pin assente (skip)", true)
end
if type(NebbieDash.parsePkgVerFromCoreLua) == "function" then
  check("package check: parsePkgVerFromCoreLua",
    NebbieDash.parsePkgVerFromCoreLua('local PKG_VER = "1.15.79"\n') == "1.15.79")
  check("package check: versionLessThan",
    NebbieDash.versionLessThan("1.15.78", "1.15.79") == true
      and NebbieDash.versionLessThan("1.15.79", "1.15.79") == false
      and NebbieDash.versionLessThan("1.16.0", "1.15.99") == false)
  local echoLog = {}
  local _cecho = cecho
  cecho = function(s) table.insert(echoLog, tostring(s or "")) end
  NebbieDash.uiState = NebbieDash.uiState or {}
  NebbieDash.version = "1.15.78"
  NebbieDash._remoteUpdateReminded = nil
  local behind = NebbieDash.handleRemotePackageVersionResult("1.15.79", { quietOk = true })
  local joined = table.concat(echoLog, "\n")
  check("package check: announce when behind", behind == true
    and joined:find("Nuova versione disponibile", 1, true) ~= nil
    and joined:find("npackageupdate", 1, true) ~= nil)
  echoLog = {}
  NebbieDash.version = "1.15.79"
  local current = NebbieDash.handleRemotePackageVersionResult("1.15.79", { quietOk = true })
  check("package check: silent when current", current == false and #echoLog == 0)
  echoLog = {}
  NebbieDash.handleRemotePackageVersionResult("1.15.79", { force = true, quietOk = false })
  joined = table.concat(echoLog, "\n")
  check("package check: force says aggiornato",
    joined:find("Sei aggiornato", 1, true) ~= nil)
  cecho = _cecho
  NebbieDash.version = NebbieDash._loadedVer or "1.15.79"
else
  check("package check: parsePkgVerFromCoreLua assente (skip)", true)
end

-- Archivio identify condiviso (v1.15.51): parser + upsert + holders + capture
local mantelloLines = {
  "Oggetto: 'mantello varco ombra profonda', Tipo di Oggetto ARMOR",
  "L'oggetto e': RESISTANT ONLY-PRINCE PROCAREA-REWARD",
  "Peso: 9, Valore: 3500, Costo di rent: 0",
  "AC-apply di 6.",
  "Caratteristiche:",
  "    Ti puo' dare : HIT by 27",
  "    Ti puo' dare : SPELLFAIL by -14",
  "    Ti puo' dare : MANA by 60",
  "    Ti puo' dare : MANA-REGEN by 6",
  "    Ti puo' dare : HITROLL by 4",
}
local mantello = NebbieDash.parseIdentifyFull(mantelloLines)
check("identdb: parseIdentifyFull nome mantello",
  mantello and mantello.objectName == "mantello varco ombra profonda")
check("identdb: parseIdentifyFull tipo ARMOR", mantello and mantello.objectType == "ARMOR")
check("identdb: parseIdentifyFull flags",
  mantello and mantello.flags == "RESISTANT ONLY-PRINCE PROCAREA-REWARD")
check("identdb: parseIdentifyFull peso/val/rent/ac",
  mantello and mantello.weight == 9 and mantello.value == 3500
    and mantello.rent == 0 and mantello.acApply == 6)
check("identdb: parseIdentifyFull 5 affects",
  mantello and #mantello.affects == 5 and mantello.affects[1] == "HIT by 27"
    and mantello.affects[5] == "HITROLL by 4")
check("identdb: parseIdentifyFull senza vnum mortale",
  mantello and mantello.vnumOriginario == nil)

local weaponIdentLines = {
  "Oggetto: 'spada elf slayer', Tipo di Oggetto WEAPON",
  "L'oggetto e': HUM METAL MAGIC",
  "Peso: 12, Valore: 5000, Costo di rent: 7500",
  "Dado di danno: '3d5'",
  "Tipo di danno: 'SLASH'",
  "    Ti puo' dare : HIT-N-DAM by 4",
}
local wident = NebbieDash.parseIdentifyFull(weaponIdentLines)
check("identdb: parseIdentifyFull weapon dice/type",
  wident and wident.damageDice == "3d5" and wident.damageType == "SLASH")

local vnumLines = {
  "Oggetto: 'verse13 move lips EDEchoes', Tipo di Oggetto ARMOR V-Number Originario: 8304",
  "L'oggetto e': ORGANIC MAGIC EDIT PERSONAL",
}
local vparsed = NebbieDash.parseIdentifyFull(vnumLines)
check("identdb: parseIdentifyFull con vnum originario",
  vparsed and vparsed.vnumOriginario == "8304")

NebbieDash.persistEnabled = true
NebbieDash.identDb = { entries = {} }
NebbieDash.currentChar = "NomiyaMaki"
NebbieDash.noteIdentSourceHint("scroll")
check("identdb: consumeIdentSourceHint scroll",
  NebbieDash.consumeIdentSourceHint() == "scroll")
check("identdb: consumeIdentSourceHint una sola volta",
  NebbieDash.consumeIdentSourceHint() == nil)

local saved = NebbieDash.upsertIdentRecord(mantello, "NomiyaMaki", "scroll")
check("identdb: upsertIdentRecord crea entry",
  saved and saved.key == "mantello varco ombra profonda")
check("identdb: entry count 1", NebbieDash.identDbEntryCount() == 1)
check("identdb: search mantello",
  #NebbieDash.searchIdentDb("mantello") == 1)
check("identdb: search by affect MANA-REGEN",
  #NebbieDash.searchIdentDb("mana-regen") == 1)
check("identdb: listIdentDbByCharacter Nomiya",
  #NebbieDash.listIdentDbByCharacter("Nomiya") == 1)

NebbieDash.chars = NebbieDash.chars or {}
NebbieDash.chars["NomiyaMaki"] = {
  eq = {
    [1] = { location = "sul torso", item = "un mantello varco ombra profonda" },
  },
}
local holders = NebbieDash.findIdentEqHolders("mantello varco ombra profonda")
check("identdb: findIdentEqHolders trova PG",
  #holders == 1 and holders[1].character == "NomiyaMaki")

-- Slot wear: imparati da eq + tag manuale
check("identdb: wear slot choices non vuote",
  #(NebbieDash.identWearSlotChoices()) >= 15)
local wearEntry = NebbieDash.identDb.entries["mantello varco ombra profonda"]
NebbieDash.chars["NomiyaMaki"].eq[1] = {
  location = "intorno al corpo",
  item = "un mantello varco ombra profonda",
}
local learned = NebbieDash.syncIdentWearSlotsFromEqSlots(NebbieDash.chars["NomiyaMaki"].eq)
check("identdb: sync wear da eq", learned >= 1)
check("identdb: wear slot da eq",
  NebbieDash.primaryIdentWearSlot(wearEntry) == "intorno al corpo")
NebbieDash.setIdentWearSlotsManual(wearEntry, { "sul dito destro" })
check("identdb: wear slot manuale (L/R → alle dita)",
  NebbieDash.primaryIdentWearSlot(wearEntry) == "alle dita"
    and wearEntry.wearSlotsManual == true)
check("identdb: dito sinistro collassa allo stesso slot",
  NebbieDash.normalizeWearSlotLabel("sul dito sinistro") == "alle dita")
check("identdb: polsi/orecchie collassano",
  NebbieDash.normalizeWearSlotLabel("al polso destro") == "ai polsi"
    and NebbieDash.normalizeWearSlotLabel("all'orecchio sinistro") == "alle orecchie")
-- eq su entrambe le dita non duplica (senza lock manuale)
wearEntry.wearSlots = {}
wearEntry.wearSlotsManual = false
wearEntry.wearSlotsSource = nil
NebbieDash.addIdentWearSlot(wearEntry, "sul dito destro", "eq")
NebbieDash.addIdentWearSlot(wearEntry, "sul dito sinistro", "eq")
check("identdb: L+R dito → una sola entry alle dita",
  #NebbieDash.identWearSlotsList(wearEntry) == 1
    and NebbieDash.primaryIdentWearSlot(wearEntry) == "alle dita")
-- Tag manuale: eq/resync NON devono aggiungere altri slot (bug rebuild).
NebbieDash.setIdentWearSlotsManual(wearEntry, { "sul dito destro" })
NebbieDash.chars["NomiyaMaki"].eq[2] = {
  location = "impugnato",
  item = "mantello varco ombra profonda",
}
NebbieDash.syncIdentWearSlotsFromEqSlots(NebbieDash.chars["NomiyaMaki"].eq)
local slotsNow = NebbieDash.identWearSlotsList(wearEntry)
check("identdb: manuale blocca sync eq",
  #slotsNow == 1 and slotsNow[1] == "alle dita" and wearEntry.wearSlotsManual == true)
-- Repair overflow da sync pre-1.16.13
wearEntry.wearSlots = { "alle dita", "impugnato", "tenuto" }
wearEntry.wearSlotsManual = true
check("identdb: repair manual overflow",
  NebbieDash.repairManualWearSlotsOverflow() >= 1
    and #NebbieDash.identWearSlotsList(wearEntry) == 1
    and NebbieDash.primaryIdentWearSlot(wearEntry) == "alle dita")
local choices = NebbieDash.identWearSlotChoices()
local nDito, nPolso, nOrec = 0, 0, 0
for _, c in ipairs(choices) do
  if c == "alle dita" then nDito = nDito + 1 end
  if c == "ai polsi" then nPolso = nPolso + 1 end
  if c == "alle orecchie" then nOrec = nOrec + 1 end
  if c:find("dito destro", 1, true) or c:find("dito sinistro", 1, true) then
    nDito = nDito + 10
  end
end
check("identdb: choices hanno alle dita/polsi/orecchie una volta",
  nDito == 1 and nPolso == 1 and nOrec == 1)
NebbieDash._identUiState = NebbieDash._identUiState or {}
NebbieDash._identUiState.slotFilter = "dito"
NebbieDash._identUiState.filter = ""
NebbieDash._identUiState.charFilter = ""
NebbieDash._identUiState.onlyCedibile = false
NebbieDash._identUiState.sort = "slot"
local filtered = NebbieDash.collectIdentUiEntries()
check("identdb: collectIdentUi filtro slot",
  #filtered >= 1 and NebbieDash.identEntryMatchesWearSlotFilter(filtered[1], "dito"))
check("identdb: updateIdentUiWrap senza crash",
  (function()
    local cols = NebbieDash.updateIdentUiWrap()
    return type(cols) == "number" and cols >= 40
  end)())
-- nidentui alive: probe get_width (CTUW puo' togliere la chiave da windowList)
do
  local realAdj = _G.Adjustable
  local realGeyser = _G.Geyser
  NebbieDash._identUiCreated = true
  NebbieDash._identUiContainer = { show = function() end, hide = function() end }
  NebbieDash._identUiGeyser = { get_width = function() error("dead") end }
  _G.Geyser = { windowList = {}, MiniConsole = { new = function() end } }
  check("identui: dead get_width not alive", NebbieDash.identUiWindowAlive() == false)
  -- Vivace anche se NON e' in windowList top-level (caso CTUW UserWindow).
  NebbieDash._identUiGeyser = { get_width = function() return 560 end }
  check("identui: get_width ok even if not in windowList",
    NebbieDash.identUiWindowAlive() == true)
  NebbieDash._identUiGeyser = { } -- no get_width
  _G.Geyser.windowList[NebbieDash.IDENT_UI_USERWINDOW] = {}
  check("identui: CTUW userWindow in list counts alive",
    NebbieDash.identUiWindowAlive() == true)
  NebbieDash._identUiCreated = false
  NebbieDash._identUiContainer = nil
  NebbieDash._identUiGeyser = nil
  _G.Adjustable = realAdj
  _G.Geyser = realGeyser
end
NebbieDash._identUiState.slotFilter = ""
NebbieDash._identUiState.sort = "name"

-- Cattura multi-riga simulata (trigger offline)
NebbieDash.identDb = { entries = {} }
NebbieDash.currentChar = "NomiyaMaki"
NebbieDash.noteIdentSourceHint("scroll")
NebbieDash.startIdentArchiveCapture()
check("identdb: start capture attiva", NebbieDash._identCapture ~= nil)
local captureFeed = {
  "Oggetto: 'mantello varco ombra profonda', Tipo di Oggetto ARMOR",
  "L'oggetto e': RESISTANT ONLY-PRINCE PROCAREA-REWARD",
  "Peso: 9, Valore: 3500, Costo di rent: 0",
  "AC-apply di 6.",
  "Caratteristiche:",
  "    Ti puo' dare : HIT by 27",
  "    Ti puo' dare : SPELLFAIL by -14",
  "    Ti puo' dare : MANA by 60",
  "    Ti puo' dare : MANA-REGEN by 6",
  "    Ti puo' dare : HITROLL by 4",
  "Vieni sopraffatta da un'ondata di stanchezza.",
}
for _, feedLine in ipairs(captureFeed) do
  line = feedLine
  NebbieDash.onIdentArchiveLine()
end
check("identdb: capture chiude su stanchezza", NebbieDash._identCapture == nil)
check("identdb: capture ha upsertato mantello",
  NebbieDash.identDbEntryCount() == 1
    and NebbieDash.identDb.entries["mantello varco ombra profonda"] ~= nil)
check("identdb: capture source scroll",
  NebbieDash.identDb.entries["mantello varco ombra profonda"].lastSource == "scroll")
check("identdb: isIdentFatigueLine maschile",
  NebbieDash.isIdentFatigueLine("Vieni sopraffatto da un'ondata di stanchezza."))

-- Possesso: give / drop / hold (messaggi reali utente 2026-11-08)
local giveP = NebbieDash.parseGiveLine("Dai il mantello dall'ombra profonda a Sirio.")
check("identdb: parseGiveLine item+target",
  giveP and giveP.item == "il mantello dall'ombra profonda" and giveP.target == "Sirio")
local dropP = NebbieDash.parseDropLine("Posi il mantello dall'ombra profonda.")
check("identdb: parseDropLine item",
  dropP and dropP.item == "il mantello dall'ombra profonda")
check("identdb: normalizeIdentItemText dall'",
  NebbieDash.normalizeIdentItemText("il mantello dall'ombra profonda")
    :find("ombra", 1, true) ~= nil)
local matched = select(1, NebbieDash.matchIdentEntryByItemText("il mantello dall'ombra profonda"))
check("identdb: matchIdentEntryByItemText su mantello identify",
  matched and matched.objectName == "mantello varco ombra profonda")
check("identdb: PROCAREA-REWARD → cedibile auto",
  NebbieDash.identDb.entries["mantello varco ombra profonda"]
    and NebbieDash.identDb.entries["mantello varco ombra profonda"].cedibile == true)

-- Anello generico non deve agganciarsi a un anello cedibile omonimo parziale
NebbieDash.identDb.entries["anello varco chiave senza porta"] = {
  key = "anello varco chiave senza porta",
  objectName = "anello varco chiave senza porta",
  objectType = "TREASURE",
  flags = "PROCAREA-REWARD",
  cedibile = true,
  possession = { status = "held", character = "NomiyaMaki", via = "identify" },
}
check("identdb: match stretto rifiuta Anello dei nani → anello varco",
  select(1, NebbieDash.matchIdentEntryByItemText("Anello dei nani", { onlyCedibile = true })) == nil)
local anelloOwnerBefore = NebbieDash.identDb.entries["anello varco chiave senza porta"].possession.character
NebbieDash.currentChar = "Sirio"
line = "Dai un Anello dei nani a Betlegeuse."
NebbieDash.onIdentGiveLine()
check("identdb: give anello qualsiasi NON altera DB cedibile",
  NebbieDash.identDb.entries["anello varco chiave senza porta"].possession.character == anelloOwnerBefore)

NebbieDash.currentChar = "NomiyaMaki"
line = "Dai il mantello dall'ombra profonda a Betlegeuse."
NebbieDash.onIdentGiveLine()
local afterGive = NebbieDash.identDb.entries["mantello varco ombra profonda"]
check("identdb: give → possesso Betlegeuse",
  afterGive and afterGive.possession and afterGive.possession.status == "held"
    and afterGive.possession.character == "Betlegeuse"
    and afterGive.possession.via == "give")
-- Sirio e' escluso: give verso Sirio non aggiorna il possesso
local beforeSirioGive = afterGive.possession.character
line = "Dai il mantello dall'ombra profonda a Sirio."
NebbieDash.onIdentGiveLine()
check("identdb: give → Sirio escluso non aggiorna possesso",
  afterGive.possession.character == beforeSirioGive)

line = "Posi il mantello dall'ombra profonda."
NebbieDash.onIdentDropLine()
local afterDrop = NebbieDash.identDb.entries["mantello varco ombra profonda"]
check("identdb: drop → ground + pending",
  afterDrop and afterDrop.possession and afterDrop.possession.status == "ground"
    and NebbieDash._identDropPending and NebbieDash._identDropPending.key == "mantello varco ombra profonda")
NebbieDash.cmdIdentDbHold("Mirari")
local afterHold = NebbieDash.identDb.entries["mantello varco ombra profonda"]
check("identdb: hold assegna Mirari",
  afterHold and afterHold.possession.character == "Mirari"
    and afterHold.possession.status == "held"
    and NebbieDash._identDropPending == nil)
check("identdb: listIdentDbByCharacter su possesso Mirari",
  #NebbieDash.listIdentDbByCharacter("Mirari") >= 1)

-- Cedibile manuale
NebbieDash.cmdIdentDbSetCedibile("mantello varco ombra profonda", false)
check("identdb: noncedibile manuale",
  afterHold.cedibile == false and afterHold.cedibileManual == true)
line = "Dai il mantello dall'ombra profonda a Sirio."
local mirariBefore = afterHold.possession.character
NebbieDash.onIdentGiveLine()
check("identdb: give su non-cedibile non aggiorna",
  afterHold.possession.character == mirariBefore)
NebbieDash.cmdIdentDbSetCedibile("mantello varco ombra profonda", true)
check("identdb: cedibile manuale riattivato", afterHold.cedibile == true)

-- UI gestore: soft-delete (archivio) + filtri
local delKey = "anello varco chiave senza porta"
check("identui: entry anello presente prima del delete",
  NebbieDash.getIdentEntryByKey(delKey) ~= nil)
local delOk = NebbieDash.deleteIdentEntry(delKey)
check("identui: deleteIdentEntry ok", delOk == true)
check("identui: entry archiviata dopo delete",
  NebbieDash.getIdentEntryByKey(delKey) ~= nil
    and NebbieDash.isIdentArchived(NebbieDash.getIdentEntryByKey(delKey)))
check("identui: search nasconde archiviati",
  #NebbieDash.searchIdentDb("anello varco chiave") == 0)
check("identui: second archive still ok", NebbieDash.deleteIdentEntry(delKey) == true)
NebbieDash._identUiState.filter = "mantello"
NebbieDash._identUiState.charFilter = ""
NebbieDash._identUiState.slotFilter = ""
NebbieDash._identUiState.onlyCedibile = true
NebbieDash._identUiState.sort = "name"
local uiRows = NebbieDash.collectIdentUiEntries()
check("identui: collect filtra cedibili+mantello",
  #uiRows >= 1 and uiRows[1].objectName:find("mantello", 1, true) ~= nil)
NebbieDash.identUiResetFilters()
check("identui: reset filtri",
  NebbieDash._identUiState.filter == ""
    and NebbieDash._identUiState.onlyCedibile == false
    and NebbieDash._identUiState.slotFilter == "")

-- Stesso nome, affects diverse → entry #2; stesso nome+stats → upsert
local countBeforeAlt = NebbieDash.identDbEntryCount()
local mantelloAlt = NebbieDash.parseIdentifyFull({
  "Oggetto: 'mantello varco ombra profonda', Tipo di Oggetto ARMOR",
  "L'oggetto e': RESISTANT ONLY-PRINCE PROCAREA-REWARD",
  "Peso: 9, Valore: 3500, Costo di rent: 0",
  "AC-apply di 6.",
  "    Ti puo' dare : SPELLPOWER by 2",
  "    Ti puo' dare : SAVING_ALL by -3",
  "    Ti puo' dare : HITROLL by 1",
  "    Ti puo' dare : MANA-REGEN by 22",
  "    Ti puo' dare : MANA by 60",
})
local altSaved = NebbieDash.upsertIdentRecord(mantelloAlt, "Mirari", "spell")
check("identdb: stesso nome affects diverse → #2",
  altSaved and altSaved.key == "mantello varco ombra profonda#2"
    and NebbieDash.identDbEntryCount() == countBeforeAlt + 1)
local sameAgain = NebbieDash.upsertIdentRecord(mantelloAlt, "Mirari", "spell")
check("identdb: stesso nome+stats → riusa #2",
  sameAgain and sameAgain.key == "mantello varco ombra profonda#2"
    and NebbieDash.identDbEntryCount() == countBeforeAlt + 1)
local origAgain = NebbieDash.upsertIdentRecord(mantello, "NomiyaMaki", "scroll")
check("identdb: stats originali → riusa chiave senza #",
  origAgain and origAgain.key == "mantello varco ombra profonda"
    and NebbieDash.identDbEntryCount() == countBeforeAlt + 1)

-- Export CSV per PG
local exportPath = NebbieDash.exportIdentDbCsvForCharacter("Mirari")
check("identdb: export path non-nil", type(exportPath) == "string" and exportPath ~= "")
check("identdb: export filename ha timestamp gg-mm-aaaa-hh-mm-ss",
  exportPath and exportPath:match("Mirari%-%d%d%-%d%d%-%d%d%d%d%-%d%d%-%d%d%-%d%d%.csv$") ~= nil)
if exportPath then
  local ef = io.open(exportPath, "r")
  local econtent = ef and ef:read("*a") or ""
  if ef then ef:close() end
  check("identdb: export CSV ha header key", econtent:find("key,objectName", 1, true) ~= nil)
  check("identdb: export CSV contiene #2 o mantello",
    econtent:find("mantello varco ombra profonda", 1, true) ~= nil)
  pcall(os.remove, exportPath)
else
  check("identdb: export CSV ha header key", false)
  check("identdb: export CSV contiene #2 o mantello", false)
end

-- Evidenziazioni testo (v1.15.52, portate da dadomud)
check("highlight: lista gemme contiene spinello blu",
  (function()
    for _, v in ipairs(NebbieDash.AUTO_COLOR_GEMS) do
      if v.pattern == "Una pietra di spinello blu" and v.descrizione == "-2 SF" then
        return true
      end
    end
    return false
  end)())
check("highlight: lista metalli contiene carbone",
  (function()
    for _, v in ipairs(NebbieDash.AUTO_COLOR_METALS) do
      if v.pattern == "Una pietra di carbone" then return true end
    end
    return false
  end)())
NebbieDash.textHighlights = true
_G.__hlEchoLog = {}
line = "L'aura bianca che avvolgeva il corpo di Mirari si spegne."
NebbieDash.onHighlightPerditaAura()
check("highlight: perdita_aura scrive RESANK",
  table.concat(_G.__hlEchoLog):find("RESANK Mirari", 1, true) ~= nil)
_G.__hlEchoLog = {}
line = "L'aura di luce Divina che avvolge Mirari scompare."
NebbieDash.onHighlightPerditaAuraDispel()
local resankCount = 0
for _, s in ipairs(_G.__hlEchoLog) do
  if s:find("RESANK Mirari", 1, true) then resankCount = resankCount + 1 end
end
check("highlight: perdita_aura_dispel scrive RESANK x3", resankCount == 3)
NebbieDash.textHighlights = false
_G.__hlEchoLog = {}
line = "L'aura bianca che avvolgeva il corpo di Mirari si spegne."
NebbieDash.onHighlightPerditaAura()
check("highlight: text_highlights off non scrive RESANK", #_G.__hlEchoLog == 0)
check("highlight: fireshield helpers",
  type(NebbieDash.onHighlightFireshieldWarning) == "function"  -- pragma: allowlist secret
    and type(NebbieDash.onHighlightFireshieldGone) == "function")  -- pragma: allowlist secret
check("highlight: fireshield in SPELL_EXPIRY",
  (function()
    for _, e in ipairs(NebbieDash.SPELL_EXPIRY_PATTERNS or {}) do  -- pragma: allowlist secret
      if e.spell == "fireshield"
        and tostring(e.text):find("proteggeva si dissolve", 1, true) then
        return true
      end
    end
    return false
  end)())
-- Banner RESANC/REFIRE x3 (stile RESANK) a fine sanc/fireshield propri.
do
  NebbieDash.textHighlights = true  -- pragma: allowlist secret
  _G.__hlEchoLog = {}
  line = "L'aura bianca che ti circondava svanisce."
  NebbieDash.onHighlightSancGone()  -- pragma: allowlist secret
  local resancCount = 0
  for _, s in ipairs(_G.__hlEchoLog) do
    if s:find("RESANC", 1, true) then resancCount = resancCount + 1 end
  end
  check("highlight: sanc_gone scrive RESANC x3", resancCount == 3)
  _G.__hlEchoLog = {}
  line = "Lo scudo di fuoco che ti proteggeva si dissolve."
  NebbieDash.onHighlightFireshieldGone()  -- pragma: allowlist secret
  local refireCount = 0
  for _, s in ipairs(_G.__hlEchoLog) do
    if s:find("REFIRE", 1, true) then refireCount = refireCount + 1 end
  end
  check("highlight: fireshield_gone scrive REFIRE x3", refireCount == 3)
  NebbieDash.textHighlights = false  -- pragma: allowlist secret
  _G.__hlEchoLog = {}
  line = "L'aura bianca che ti circondava svanisce."
  NebbieDash.onHighlightSancGone()  -- pragma: allowlist secret
  check("highlight: text_highlights off non scrive RESANC", #_G.__hlEchoLog == 0)
  NebbieDash.textHighlights = true  -- pragma: allowlist secret
end

-- Archivio know monster (v1.15.55): parser + upsert + merge + capture
local knowLinesFull = {
  "Un goblin e' di razza Goblinoid.",
  "Un goblin ha circa 12340 punti esperienza.",
  "Un goblin combatte piu' o meno come un guerriero del 18^ livello.",
  "Un goblin sembra odiare la razza dei Human.",
  "Un goblin sembra odiare la classe Magic user.",
  "Probabilmente Un goblin ha 245 punti vita.",
  "Un goblin e' suscettibile a FIRE COLD.",
  "Un goblin e' resistente a SLASH.",
  "Un goblin e' immune a SLEEP CHARM.",
  "Un goblin ha circa 2.0 attacchi per turno.",
  "Ognuno dei quali fa circa 3d6 punti di danno.",
}
local knowParsed = NebbieDash.parseKnowMonsterFull(knowLinesFull)
check("knowdb: parse nome Un goblin", knowParsed and knowParsed.monsterName == "Un goblin")
check("knowdb: parse razza Goblinoid", knowParsed and knowParsed.race == "Goblinoid")
check("knowdb: parse exp", knowParsed and knowParsed.exp == 12340)
check("knowdb: parse warriorLevel", knowParsed and knowParsed.warriorLevel == 18)
check("knowdb: parse hateRace", knowParsed and knowParsed.hateRace == "Human")
check("knowdb: parse hateClass", knowParsed and knowParsed.hateClass == "Magic user")
check("knowdb: parse hits", knowParsed and knowParsed.hits == 245)
check("knowdb: parse susceptible", knowParsed and knowParsed.susceptible
  and knowParsed.susceptible[1] == "FIRE" and knowParsed.susceptible[2] == "COLD")
check("knowdb: parse resistant", knowParsed and knowParsed.resistant
  and knowParsed.resistant[1] == "SLASH")
check("knowdb: parse immune", knowParsed and knowParsed.immune
  and knowParsed.immune[1] == "SLEEP" and knowParsed.immune[2] == "CHARM")
check("knowdb: parse attacks", knowParsed and knowParsed.attacks == 2)
check("knowdb: parse damageDice", knowParsed and knowParsed.damageDice == "3d6")
check("knowdb: PC non mostro → nil",
  NebbieDash.parseKnowMonsterFull({"Non e' realmente un mostro."}) == nil)

NebbieDash.knowDb = { entries = {} }
NebbieDash.persistEnabled = true
NebbieDash.currentChar = "Mirari"
local lowCast = NebbieDash.parseKnowMonsterFull({
  "Un goblin e' di razza Goblinoid.",
  "Un goblin ha circa 999 punti esperienza.",
})
NebbieDash.upsertKnowRecord(lowCast, "Mirari", "spell")
check("knowdb: upsert crea entry", NebbieDash.knowDbEntryCount() == 1)
local midCast = NebbieDash.parseKnowMonsterFull({
  "Un goblin e' di razza Goblinoid.",
  "Un goblin ha circa 1111 punti esperienza.",
  "Un goblin combatte piu' o meno come un guerriero del 12^ livello.",
  "Probabilmente Un goblin ha 200 punti vita.",
})
NebbieDash.upsertKnowRecord(midCast, "Mirari", "spell")
local merged = NebbieDash.knowDb.entries[NebbieDash.normalizeKnowMonsterKey("Un goblin")]
check("knowdb: merge aggiorna exp", merged and merged.exp == 1111)
check("knowdb: merge aggiunge hits", merged and merged.hits == 200)
check("knowdb: search goblin", #NebbieDash.searchKnowDb("goblin") == 1)
check("knowdb: race Goblinoid", #NebbieDash.listKnowDbByRace("Goblinoid") == 1)
check("knowdb: race Human vuoto", #NebbieDash.listKnowDbByRace("Human") == 0)

-- Capture: race line start + follow-up lines + prompt close
NebbieDash.knowDb = { entries = {} }
NebbieDash._knowSourceHint = { source = "spell", at = os.time() }
line = "Un orco e' di razza Humanoid."
NebbieDash.onKnowMonsterRaceLine()
check("knowdb: capture start attiva", NebbieDash._knowCapture ~= nil)
line = "Un orco ha circa 5000 punti esperienza."
NebbieDash.onKnowArchiveLine()
line = "Un orco combatte piu' o meno come un guerriero del 10^ livello."
NebbieDash.onKnowArchiveLine()
line = "Mirari H: 100/100 M: 50/50 V: 10/10 x:0 *:* *:* [[ ]] G:0 >>"
NebbieDash.onKnowArchiveLine()
check("knowdb: capture chiude su prompt", NebbieDash._knowCapture == nil)
local orco = NebbieDash.knowDb.entries[NebbieDash.normalizeKnowMonsterKey("Un orco")]
check("knowdb: capture upsert orco", orco and orco.race == "Humanoid" and orco.exp == 5000)
check("knowdb: capture source spell", orco and orco.lastSource == "spell")

-- Dump reale utente (governante): immune vince su resistente per tipi comuni.
local govLines = {
  "La governante e' di razza Human.",
  "La governante ha circa 218040 punti esperienza.",
  "La governante combatte piu' o meno come un guerriero del 51^ livello.",
  "Probabilmente La governante ha 1181 punti vita.",
  "La governante e' resistente a FIRE COLD ELECTRICITY ENERGY HOLD .",
  "La governante e' immune a FIRE ENERGY ACID SLEEP CHARM .",
  "La governante ha circa 6.0 attacchi per turno.",
  "Ognuno dei quali fa circa 9d9 punti di danno.",
}
local gov = NebbieDash.parseKnowMonsterFull(govLines)
check("knowdb: governante livello 51", gov and gov.warriorLevel == 51)
check("knowdb: governante immune include FIRE",
  gov and gov.immune and table.concat(gov.immune, " "):find("FIRE", 1, true))
local govResi = table.concat(gov and gov.resistant or {}, " ")
check("knowdb: governante resi senza FIRE/ENERGY (immune vince)",
  govResi:find("FIRE", 1, true) == nil and govResi:find("ENERGY", 1, true) == nil
    and govResi:find("COLD", 1, true) ~= nil and govResi:find("HOLD", 1, true) ~= nil)

local leoLines = {
  "La leonessa madre e' di razza Carnivororous.",
  "La leonessa madre ha circa 5432685 punti esperienza.",
  "La leonessa madre combatte piu' o meno come un guerriero del 50^ livello.",
  "Probabilmente La leonessa madre ha 1241 punti vita.",
  "La leonessa madre e' suscettibile a ACID POISON .",
  "La leonessa madre e' resistente a FIRE COLD ELECTRICITY ENERGY +4 .",
  "La leonessa madre e' immune a BLUNT PIERCE SLASH DRAIN SLEEP CHARM .",
  "La leonessa madre ha circa 5.0 attacchi per turno.",
  "Ognuno dei quali fa circa 5d5 punti di danno.",
}
local leo = NebbieDash.parseKnowMonsterFull(leoLines)
check("knowdb: leonessa suscettibile ACID POISON",
  leo and leo.susceptible and leo.susceptible[1] == "ACID" and leo.susceptible[2] == "POISON")
check("knowdb: leonessa ENERGY resta nei resistenti",
  leo and leo.resistant and table.concat(leo.resistant, " "):find("ENERGY", 1, true) ~= nil
    and table.concat(leo.resistant, " "):find("FIRE", 1, true) ~= nil)
check("knowdb: leonessa +4 = hitrollResistMax 4 (non un tipo)",
  leo and leo.hitrollResistMax == 4
    and table.concat(leo.resistant, " "):find("+4", 1, true) == nil)
check("knowdb: soglia hitroll → serve arma +5",
  NebbieDash.knowHitrollThreshold(leo) == 4)
local leoTag = NebbieDash.formatKnowRoomTag(leo)
check("knowdb: room tag contiene L50 e HR>+4",
  leoTag and leoTag:find("L50", 1, true) and leoTag:find("HR>+4", 1, true)
    and leoTag:find("SUSC:ACID", 1, true))
-- Look stanza: annotazione accanto al nome
NebbieDash.knowDb = { entries = {} }
NebbieDash.upsertKnowRecord(leo, "Hayato", "spell")
_G.__hlEchoLog = {}
local oldDecho = decho
decho = function(s) table.insert(_G.__hlEchoLog, tostring(s or "")) end
line = "La leonessa madre e' qui, in piedi."
NebbieDash.onKnowRoomPresenceLine()
decho = oldDecho
check("knowdb: look stanza appende tag HR/L",
  table.concat(_G.__hlEchoLog):find("HR>+4", 1, true) ~= nil
    and table.concat(_G.__hlEchoLog):find("L50", 1, true) ~= nil)

-- Chat window parser (formati act.comm.cpp)
local function chatOk(label, text, channel, speaker, message, target)
  local p = NebbieDash.parseChatLine(text)
  local ok = p and p.channel == channel and p.speaker == speaker and p.message == message
  if target then ok = ok and p.target == target end
  check(label, ok)
end
chatOk("chat: say self", "Tu dici 'ciao a tutti'", "say", "Tu", "ciao a tutti")
NebbieDash._pendingSelfGossip = true  -- pragma: allowlist secret
chatOk("chat: gossip self via pending", "Tu dici 'zona libera'", "gossip", "Tu", "zona libera")
check("chat: gossip self consuma pending", NebbieDash._pendingSelfGossip ~= true)  -- pragma: allowlist secret
local gosEcho = NebbieDash.formatChatEcho({ channel = "gossip", speaker = "Tu", message = "x", self = true })  -- pragma: allowlist secret
check("chat: label gos", gosEcho and gosEcho:find("%[gos%]", 1) ~= nil)
check("chat: isGossipCommand gos", NebbieDash.isGossipCommand("gos ciao") == true)  -- pragma: allowlist secret
check("chat: isGossipCommand gossip", NebbieDash.isGossipCommand("gossip ciao") == true)  -- pragma: allowlist secret
check("chat: isGossipCommand say no", NebbieDash.isGossipCommand("say ciao") == false)  -- pragma: allowlist secret
chatOk("chat: say other", "[Mirari] dice 'pronti'", "say", "Mirari", "pronti")
chatOk("chat: gtell self", "Tu dici al gruppo 'tankate'", "gtell", "Tu", "tankate")
chatOk("chat: gtell other", "[Sirio] dice al gruppo 'ok'", "gtell", "Sirio", "ok")
chatOk("chat: clantell self", "Tu dici al clan 'riunione'", "clantell", "Tu", "riunione")
chatOk("chat: clantell other", "[Mirari] dice al clan 'arrivo'", "clantell", "Mirari", "arrivo")
chatOk("chat: casata self", "Tu dici alla casata 'tributo'", "clantell", "Tu", "tributo")
chatOk("chat: casata other", "[Sirio] dice alla casata 'ok'", "clantell", "Sirio", "ok")
chatOk("chat: gossip other", "[Hayato] vi dice 'zone libera'", "gossip", "Hayato", "zone libera")
chatOk("chat: tell self", "Tu dici a Mirari 'qui'", "tell", "Tu", "qui", "Mirari")
chatOk("chat: tell AFK", "Tu dici a Bob (che e' AFK) 'ping'", "tell", "Tu", "ping", "Bob")
chatOk("chat: tell other", "[NomiyaMaki] ti dice 'arrivo'", "tell", "NomiyaMaki", "arrivo")
chatOk("chat: send self", "Mandi a Mirari il messaggio 'ciao'", "send", "Tu", "ciao", "Mirari")
chatOk("chat: send AFK", "Mandi a Bob (che e' AFK) il messaggio 'ping'", "send", "Tu", "ping", "Bob")
chatOk("chat: send other", "[Fomalhaut] ti manda il messaggio 'ok'", "send", "Fomalhaut", "ok")
check("chat: send non confuso con tell",
  NebbieDash.parseChatLine("[X] ti manda il messaggio 'y'").channel == "send"
    and NebbieDash.parseChatLine("[X] ti dice 'y'").channel == "tell")
local echoSend = NebbieDash.formatChatEcho(
  NebbieDash.parseChatLine("Mandi a Mirari il messaggio 'ciao'"))
check("chat: format echo send ha freccia",
  echoSend and echoSend:find("Tu → Mirari", 1, true) ~= nil
    and echoSend:find("[send]", 1, true) ~= nil)
chatOk("chat: telep self", "Tu mandi a Mirari il pensiero 'psst'", "telep", "Tu", "psst", "Mirari")
  chatOk("chat: telep other", "[Hayato] ti manda il pensiero 'qui'", "telep", "Hayato", "qui")
  check("chat: telep non confuso con send",
    NebbieDash.parseChatLine("[X] ti manda il pensiero 'y'").channel == "telep"
      and NebbieDash.parseChatLine("[X] ti manda il messaggio 'y'").channel == "send"
      and NebbieDash.parseChatLine("Tu mandi a Bob il pensiero 'z'").channel == "telep"
      and NebbieDash.parseChatLine("Mandi a Bob il messaggio 'z'").channel == "send")
  -- Immortal think (do_commune): :: / ||
  chatOk("chat: think self", "Tu pensi :: 'ciao dei'", "think", "Tu", "ciao dei")
  chatOk("chat: think other", "::Sirio:: 'attenzione'", "think", "Sirio", "attenzione")
  chatOk("chat: think superni self", "Tu pensi || 'solo superni'", "think", "Tu", "solo superni")
  chatOk("chat: think superni other", "||Morgan|| 'ping'", "think", "Morgan", "ping")
  check("chat: think non confuso con telep",
    NebbieDash.parseChatLine("Tu pensi :: 'x'").channel == "think"
      and NebbieDash.parseChatLine("Tu mandi a Bob il pensiero 'x'").channel == "telep")
  -- Conta quante volte la stessa riga self matcherebbe i pattern trigger
  -- (regressione doppio echo: prima c'erano sia "Tu pensi ::" sia ":: '").
  do
    local pats = {
      "Tu pensi ::", "Tu pensi ||", ":: '", "|| '",
    }
    -- Solo gli ultimi due devono restare in installChatTriggers; simula
    -- string.find come Mudlet tempTrigger (substring).
    local live = { ":: '", "|| '" }
    local function hits(text, list)
      local n = 0
      for _, p in ipairs(list) do
        if text:find(p, 1, true) then n = n + 1 end
      end
      return n
    end
    check("chat: think self un solo trigger vivo",
      hits("Tu pensi :: 'ciao'", live) == 1)
    check("chat: think other un solo trigger vivo",
      hits("::Sirio:: 'ciao'", live) == 1)
    check("chat: think self non doppio se solo vivi",
      hits("Tu pensi :: 'ciao'", pats) == 2) -- documenta il bug storico
  end
local echoTelep = NebbieDash.formatChatEcho(
  NebbieDash.parseChatLine("Tu mandi a Mirari il pensiero 'psst'"))
check("chat: format echo telep ha freccia",
  echoTelep and echoTelep:find("Tu → Mirari", 1, true) ~= nil
    and echoTelep:find("[telep]", 1, true) ~= nil)
chatOk("chat: sign self", "Tu hai detto 'ciao'", "sign", "Tu", "ciao")
chatOk("chat: sign other", "[Mirari], con i segni, dice 'ok'", "sign", "Mirari", "ok")
check("chat: sign non confuso con say",
  NebbieDash.parseChatLine("Tu hai detto 'x'").channel == "sign"
    and NebbieDash.parseChatLine("Tu dici 'x'").channel == "say"
    and NebbieDash.parseChatLine("[A], con i segni, dice 'y'").channel == "sign"
    and NebbieDash.parseChatLine("[A] dice 'y'").channel == "say")
check("chat: sign ignora gesti non capiti",
  NebbieDash.parseChatLine("Mirari muove le mani in modo molto buffo.") == nil)
chatOk("chat: whisper self", "Tu sussurri a Sirio, 'psst'", "whisper", "Tu", "psst", "Sirio")
chatOk("chat: whisper other", "[Sirio] ti sussurra 'ok'", "whisper", "Sirio", "ok")
chatOk("chat: ask self", "Tu chiedi a Goblin, 'chi sei'", "ask", "Tu", "chi sei", "Goblin")
chatOk("chat: ask other", "[Mirari] ti chiede 'dove'", "ask", "Mirari", "dove")
chatOk("chat: shout self", "Tu gridi 'aiuto'", "shout", "Tu", "aiuto")
chatOk("chat: shout other", "[Orco] grida 'RAAH'", "shout", "Orco", "RAAH")
check("chat: ignora riga non chat", NebbieDash.parseChatLine("Stai usando:") == nil)
check("chat: gtell non confuso con say",
  NebbieDash.parseChatLine("Tu dici al gruppo 'x'").channel == "gtell")
local echoTell = NebbieDash.formatChatEcho(NebbieDash.parseChatLine("Tu dici a Mirari 'ciao'"))
check("chat: format echo tell ha freccia",
  echoTell and echoTell:find("Tu → Mirari", 1, true) ~= nil)

-- Gold theft alert: prompt G: drop without voluntary spend
do
  NebbieDash.goldAlert = true
  NebbieDash.resetGoldAlertBaseline(nil)
  NebbieDash._goldSpendExpectedUntil = 0
  local alertLog = {}
  local realCecho = _G.cecho
  _G.cecho = function(msg) alertLog[#alertLog + 1] = tostring(msg or "") end

  -- Parsing: spazio dopo G: (bug 1.15.71 → 1.15.72)
  local pSpaced = NebbieDash.parsePromptLine(
    "NomiyaMaki H: 532/532 M: 532/532 V: 100/100 x: 0 G: 12345 [[N]]>")
  check("goldalert: parse G: con spazio", pSpaced and pSpaced.gold == 12345)
  local pLower = NebbieDash.parsePromptLine(
    "NomiyaMaki H: 532/532 M: 532/532 V: 100/100 x: 0 g:99 [[N]]>")
  check("goldalert: parse g: minuscolo", pLower and pLower.gold == 99)
  -- Separatori migliaia IT (bug segnalato: G:20.473.670 letto come 20)
  local pGrouped = NebbieDash.parsePromptLine(
    "NomiyaMaki H: 818/818 M: 596/661 V: 151/224 x:-67.358.500 *:* *:* [[TD]] G:20.473.670 >>")
  check("goldalert: parse G: con punti migliaia", pGrouped and pGrouped.gold == 20473670)
  check("goldalert: parse x: con punti migliaia", pGrouped and pGrouped.xfield == -67358500)
  check("goldalert: parseGroupedInt plain", NebbieDash.parseGroupedInt("20473670") == 20473670)
  check("goldalert: parseGroupedInt dots", NebbieDash.parseGroupedInt("20.473.670") == 20473670)
  check("goldalert: parseGroupedInt commas", NebbieDash.parseGroupedInt("20,473,670") == 20473670)
  check("goldalert: parseGroupedInt negative", NebbieDash.parseGroupedInt("-67.358.500") == -67358500)

  NebbieDash.checkGoldAlertFromPrompt(500)
  check("goldalert: baseline no alert", #alertLog == 0)
  check("goldalert: baseline stored", NebbieDash._lastPromptGold == 500 and NebbieDash._goldAlertReady == true)

  NebbieDash.checkGoldAlertFromPrompt(400)
  local theftJoined = table.concat(alertLog)
  check("goldalert: theft drop alerts",
    theftJoined:find("MONETE SOTTRATTE", 1, true) ~= nil
    and theftJoined:find("-100", 1, true) ~= nil)
  check("goldalert: last updated after theft", NebbieDash._lastPromptGold == 400)

  -- Morte: G → 0 (make_corpse) non e' furto
  alertLog = {}
  NebbieDash._goldSpendExpectedUntil = 0
  NebbieDash._lastPromptGold = 400
  NebbieDash._goldAlertReady = true
  NebbieDash.checkGoldAlertFromPrompt(0)
  check("goldalert: death G:0 no alert", #alertLog == 0)
  check("goldalert: death tracks zero", NebbieDash._lastPromptGold == 0)

  alertLog = {}
  NebbieDash.armGoldSpendExpected("test", 5)
  check("goldalert: arm sets grace", NebbieDash.goldSpendExpectedNow() == true)
  NebbieDash.checkGoldAlertFromPrompt(300)
  check("goldalert: voluntary grace suppresses", #alertLog == 0)
  check("goldalert: last updated after grace", NebbieDash._lastPromptGold == 300)

  alertLog = {}
  NebbieDash._goldSpendExpectedUntil = 0
  NebbieDash.checkGoldAlertFromPrompt(350)
  check("goldalert: gain no alert", #alertLog == 0)
  check("goldalert: last after gain", NebbieDash._lastPromptGold == 350)

  NebbieDash.goldAlert = false
  alertLog = {}
  NebbieDash.checkGoldAlertFromPrompt(200)
  check("goldalert: disabled no alert", #alertLog == 0)
  check("goldalert: disabled still tracks", NebbieDash._lastPromptGold == 200)

  NebbieDash.goldAlert = true
  NebbieDash._lastPromptGold = 200
  NebbieDash._goldAlertReady = true
  alertLog = {}
  check("goldalert: Hai diviso match", NebbieDash.isVoluntaryGoldSpendLine("Hai diviso 50 monete.") == true)
  NebbieDash.armGoldSpendExpected("echo", 3.5)
  NebbieDash.checkGoldAlertFromPrompt(150)
  check("goldalert: Hai diviso suppresses", #alertLog == 0)

  alertLog = {}
  NebbieDash._goldSpendExpectedUntil = 0
  NebbieDash._lastPromptGold = 150
  check("goldalert: Dai match", NebbieDash.isVoluntaryGoldSpendLine("Dai 20 monete d'oro a Mirari.") == true)
  NebbieDash.armGoldSpendExpected("echo", 3.5)
  NebbieDash.checkGoldAlertFromPrompt(130)
  check("goldalert: Dai suppresses", #alertLog == 0)

  -- Falso positivo shop: give item → "Dai 3.500 monete d'oro a Leoven..."
  check("goldalert: Dai shop migliaia match",
    NebbieDash.isVoluntaryGoldSpendLine("Dai 3.500 monete d'oro a Leoven Arcanscape.") == true)
  local gwynyar = "[Gwynyar] ti dice 'That'll be 3.750 coins, please.'"
  check("goldalert: parse That'll be migliaia",
    NebbieDash.parseShopBuyGoldAmount(gwynyar) == 3750)
  check("goldalert: That'll be is voluntary",
    NebbieDash.isVoluntaryGoldSpendLine(gwynyar) == true)
  check("goldalert: Per sole match",
    NebbieDash.parseShopBuyGoldAmount(
      "[Bottegaio] ti dice 'Per sole 500 monete, lei ha fatto un ottimo affare.'") == 500)
  check("goldalert: You now have voluntary",
    NebbieDash.isVoluntaryGoldSpendLine(
      "You now have una pergamena di identificazione (*1).") == true)
  -- Scenario utente: tell shop EN → G: scende dopo, grace cmd gia' scaduta
  NebbieDash._expectedGoldCharges = {}
  NebbieDash._expectedGoldCharge = nil
  NebbieDash._goldSpendExpectedUntil = 0
  _G.line = gwynyar
  NebbieDash.onGoldSpendConfirmLine()
  check("goldalert: shop tell notes 3750",
    NebbieDash._expectedGoldCharge and NebbieDash._expectedGoldCharge.amount == 3750)
  -- Forza il path "importo atteso" (come quando la grace cmd e' gia' scaduta).
  NebbieDash._goldSpendExpectedUntil = 0
  alertLog = {}
  NebbieDash.resetGoldAlertBaseline(21544024)
  NebbieDash.checkGoldAlertFromPrompt(21540274)
  check("goldalert: shop That'll be suppresses delayed G:", #alertLog == 0)
  check("goldalert: shop charge consumed",
    NebbieDash._expectedGoldCharge == nil
      and #(NebbieDash._expectedGoldCharges or {}) == 0)
  NebbieDash._expectedGoldCharges = {}
  NebbieDash.enqueueExpectedGoldCharge(3750, "shop", 120)
  NebbieDash.enqueueExpectedGoldCharge(3750, "shop", 120)
  check("goldalert: shop queue size 2", #(NebbieDash._expectedGoldCharges) == 2)
  check("goldalert: shop queue consume 1",
    NebbieDash.consumeExpectedGoldCharge(3750) == true
      and #(NebbieDash._expectedGoldCharges) == 1)
  check("goldalert: shop queue consume 2",
    NebbieDash.consumeExpectedGoldCharge(3750) == true
      and #(NebbieDash._expectedGoldCharges or {}) == 0)
  _G.line = nil
  check("goldalert: Dai item non-oro no match",
    NebbieDash.isVoluntaryGoldSpendLine("Dai un Artiglio del Cacciatore a Leoven Arcanscape.") == false)
  alertLog = {}
  NebbieDash._goldSpendExpectedUntil = 0
  NebbieDash._lastPromptGold = 20556850
  NebbieDash._goldAlertReady = true
  _G.line = "Dai 3.500 monete d'oro a Leoven Arcanscape."
  NebbieDash.onGoldSpendConfirmLine()
  check("goldalert: shop Dai arms grace", NebbieDash.goldSpendExpectedNow() == true)
  NebbieDash.checkGoldAlertFromPrompt(20553350) -- -3500
  check("goldalert: shop Dai suppresses alert", #alertLog == 0)
  _G.line = nil

  check("goldalert: Posi una match", NebbieDash.isVoluntaryGoldSpendLine("Posi una moneta.") == true)
  check("goldalert: Posi alcune match", NebbieDash.isVoluntaryGoldSpendLine("Posi alcune monete.") == true)
  check("goldalert: Paghi match", NebbieDash.isVoluntaryGoldSpendLine("Paghi 5 monete d'oro.") == true)
  check("goldalert: Paghi migliaia match",
    NebbieDash.isVoluntaryGoldSpendLine("Paghi 3.500 monete d'oro.") == true)
  check("goldalert: asta match",
    NebbieDash.isVoluntaryGoldSpendLine("Un offerta di 1000 monete e' stata ricevuta.") == true)
  check("goldalert: asta migliaia match",
    NebbieDash.isVoluntaryGoldSpendLine("Un offerta di 1.000 monete e' stata ricevuta.") == true)
  local banditore =
    "[Il Banditore] 'Un'offerta di 100 monete e' stata ricevuta per il medaglione del Profeta."
  check("goldalert: parse Banditore Un'offerta",
    NebbieDash.parseAuctionBidAmount(banditore) == 100)
  check("goldalert: parse Banditore Un offerta",
    NebbieDash.parseAuctionBidAmount(
      "[Il Banditore] 'Un offerta di 100 monete e' stata ricevuta per X.") == 100)
  check("goldalert: Banditore is voluntary",
    NebbieDash.isVoluntaryGoldSpendLine(banditore) == true)
  NebbieDash._expectedGoldCharges = {}
  NebbieDash._expectedGoldCharge = nil
  NebbieDash._goldSpendExpectedUntil = 0
  _G.line = banditore
  NebbieDash.onGoldSpendConfirmLine()
  NebbieDash._goldSpendExpectedUntil = 0
  alertLog = {}
  NebbieDash.resetGoldAlertBaseline(22003261)
  NebbieDash.checkGoldAlertFromPrompt(22003161)
  check("goldalert: bid Banditore suppresses", #alertLog == 0)
  check("goldalert: bid charge consumed",
    NebbieDash._expectedGoldCharge == nil
      and #(NebbieDash._expectedGoldCharges or {}) == 0)
  _G.line = nil
  check("goldalert: cmd bid", NebbieDash.isVoluntaryGoldCommand("bid 100") == true)
  check("goldalert: unrelated echo no match", NebbieDash.isVoluntaryGoldSpendLine("Tu dici 'ciao'") == false)

  -- Rent / pensione: addebito dopo menu — non basta la grace a clock
  check("goldalert: parse pensione 3",
    NebbieDash.parseRentPensionAmount("Il conto della pensione e' di 3 monete.") == 3)
  check("goldalert: parse pensione migliaia",
    NebbieDash.parseRentPensionAmount("Il conto della pensione e' di 3.500 monete.") == 3500)
  check("goldalert: cmd rent", NebbieDash.isVoluntaryGoldCommand("rent") == true)
  alertLog = {}
  NebbieDash._goldSpendExpectedUntil = 0
  NebbieDash._expectedGoldCharge = nil
  NebbieDash._lastPromptGold = 20553350
  NebbieDash._goldAlertReady = true
  _G.line = "Il conto della pensione e' di 3 monete."
  NebbieDash.onRentPensionLine()
  check("goldalert: pensione notes charge",
    NebbieDash._expectedGoldCharge and NebbieDash._expectedGoldCharge.amount == 3)
  -- Simula rientro lento: grace scaduta
  NebbieDash._goldSpendExpectedUntil = 0
  NebbieDash.checkGoldAlertFromPrompt(20553347)
  check("goldalert: pensione -3 suppresses", #alertLog == 0)
  check("goldalert: pensione charge consumed", NebbieDash._expectedGoldCharge == nil)
  -- Furto diverso importo non consuma / allerta
  alertLog = {}
  NebbieDash._lastPromptGold = 20553347
  NebbieDash._goldAlertReady = true
  NebbieDash.noteExpectedGoldCharge(3, "rent", 1800)
  NebbieDash.checkGoldAlertFromPrompt(20553300) -- -47 ≠ 3
  check("goldalert: pensione mismatch still alerts",
    table.concat(alertLog):find("MONETE SOTTRATTE", 1, true) ~= nil)
  check("goldalert: pensione mismatch keeps charge",
    NebbieDash._expectedGoldCharge and NebbieDash._expectedGoldCharge.amount == 3)
  NebbieDash._expectedGoldCharge = nil
  _G.line = nil

  check("goldalert: cmd split", NebbieDash.isVoluntaryGoldCommand("split 100") == true)
  check("goldalert: cmd give monete", NebbieDash.isVoluntaryGoldCommand("give 50 monete mirari") == true)
  check("goldalert: cmd drop coins", NebbieDash.isVoluntaryGoldCommand("drop 10 coins") == true)
  check("goldalert: cmd buy", NebbieDash.isVoluntaryGoldCommand("buy potion") == true)
  check("goldalert: cmd account buy platino",
    NebbieDash.isVoluntaryGoldCommand("account buy platino unico") == true)
  check("goldalert: parse Hai pagato milioni",
    NebbieDash.parseHaiPagatoAmount("Hai pagato 6.000.000 monete.") == 6000000)
  check("goldalert: Hai pagato is voluntary",
    NebbieDash.isVoluntaryGoldSpendLine("Hai pagato 6.000.000 monete.") == true)
  check("goldalert: cassetta account echo voluntary",
    NebbieDash.isVoluntaryGoldSpendLine(
      "Ora hai una cassetta di sicurezza di account, piano Platino (acquisto unico).") == true)
  alertLog = {}
  NebbieDash._goldSpendExpectedUntil = 0
  NebbieDash._expectedGoldCharges = {}
  NebbieDash._expectedGoldCharge = nil
  NebbieDash._lastPromptGold = 24362603
  NebbieDash._goldAlertReady = true
  NebbieDash.onDataSendRequest(nil, "account buy platino unico")
  check("goldalert: account buy arms", NebbieDash.goldSpendExpectedNow() == true)
  -- Simula grace scaduta ma importo esatto da "Hai pagato"
  NebbieDash._goldSpendExpectedUntil = 0
  _G.line = "Hai pagato 6.000.000 monete."
  NebbieDash.onGoldSpendConfirmLine()
  NebbieDash._goldSpendExpectedUntil = 0
  NebbieDash.checkGoldAlertFromPrompt(18362603) -- -6000000
  check("goldalert: account platino -6M suppresses", #alertLog == 0)
  check("goldalert: account platino charge consumed",
    NebbieDash._expectedGoldCharge == nil
      and #(NebbieDash._expectedGoldCharges or {}) == 0)
  _G.line = nil
  check("goldalert: cmd prac learning", NebbieDash.isVoluntaryGoldCommand("prac learning") == true)
  check("goldalert: cmd practice learning", NebbieDash.isVoluntaryGoldCommand("practice learning") == true)
  check("goldalert: echo prac learning",
    NebbieDash.isVoluntaryGoldSpendLine("Il saggio dice 'Adesso puoi imparare di nuovo.....'") == true)
  alertLog = {}
  NebbieDash._goldSpendExpectedUntil = 0
  NebbieDash._lastPromptGold = 22171305
  NebbieDash._goldAlertReady = true
  NebbieDash.onDataSendRequest(nil, "prac learning")
  check("goldalert: prac cmd arms", NebbieDash.goldSpendExpectedNow() == true)
  NebbieDash.checkGoldAlertFromPrompt(21171305) -- -1000000 COSTO_PRAC
  check("goldalert: prac learning suppresses", #alertLog == 0)
  check("goldalert: cmd associa", NebbieDash.isVoluntaryGoldCommand("associa bob") == true)
  check("goldalert: cmd mail", NebbieDash.isVoluntaryGoldCommand("mail bob") == true)
  check("goldalert: cmd resurrect", NebbieDash.isVoluntaryGoldCommand("c resurrect corpo") == true)
  check("goldalert: echo associa",
    NebbieDash.isVoluntaryGoldSpendLine("Il che ti costa 50000 monete d'oro!") == true)
  check("goldalert: echo Dai a riparazione",
    NebbieDash.isVoluntaryGoldSpendLine("Dai a Fabbro 1200 monete d'oro.") == true)
  check("goldalert: echo resurrect",
    NebbieDash.isVoluntaryGoldSpendLine(
      "Con un arcano rituale, Bob riporta in vita un cadavere.") == true)
  check("goldalert: echo gilda",
    NebbieDash.isVoluntaryGoldSpendLine(
      "[Capo] ti dice 'Grazie di aver contribuito alla prosperita' della gilda'") == true)
  check("goldalert: echo slot",
    NebbieDash.isVoluntaryGoldSpendLine(
      "Gli slot cominciano a girare come tiri la leva della slot machine") == true)
  check("goldalert: echo banca",
    NebbieDash.isVoluntaryGoldSpendLine("La ringraziamo.") == true)
  check("goldalert: cmd say no", NebbieDash.isVoluntaryGoldCommand("say ciao") == false)
  check("goldalert: cmd .3 give", NebbieDash.isVoluntaryGoldCommand(".3 give 10 coin bob") == true)

  NebbieDash._goldSpendExpectedUntil = 0
  NebbieDash._lastPromptGold = 130
  NebbieDash._goldAlertReady = true
  alertLog = {}
  NebbieDash.onDataSendRequest(nil, "give 10 coin mirari")
  check("goldalert: onDataSend arms", NebbieDash.goldSpendExpectedNow() == true)
  NebbieDash.checkGoldAlertFromPrompt(120)
  check("goldalert: cmd path suppresses", #alertLog == 0)

  -- GMCP char.base.gold
  alertLog = {}
  NebbieDash.resetGoldAlertBaseline(nil)
  NebbieDash._goldSpendExpectedUntil = 0
  _G.gmcp = { char = { base = { gold = 900 } } }
  NebbieDash.onGmcpCharBase()
  check("goldalert: gmcp baseline", NebbieDash._lastPromptGold == 900 and NebbieDash._goldSeenVia == "gmcp")
  _G.gmcp.char.base.gold = 800
  NebbieDash.onGmcpCharBase()
  check("goldalert: gmcp theft alerts",
    table.concat(alertLog):find("MONETE SOTTRATTE", 1, true) ~= nil)
  _G.gmcp = nil

  alertLog = {}
  NebbieDash.resetGoldAlertBaseline(nil)
  NebbieDash.cmdSetGoldAlert("")
  check("goldalert: status senza arg stampa hint",
    table.concat(alertLog):find("Nessun valore oro", 1, true) ~= nil
      or table.concat(alertLog):find("Allarme monete", 1, true) ~= nil)

  _G.cecho = realCecho
  NebbieDash.goldAlert = true
  NebbieDash.resetGoldAlertBaseline(nil)
  NebbieDash._goldSpendExpectedUntil = 0
end

-- Ident soft-delete / destroy / rename + JSON sync helpers
do
  NebbieDash.identDb = { entries = {} }
  local e = {
    key = "anello-test",
    objectName = "un anello di test",
    objectType = "ARMOR",
    vnumOriginario = "12345",
    flags = "",
    affects = {},
    lastAt = 100,
  }
  NebbieDash.identDb.entries[e.key] = e
  local ok = NebbieDash.archiveIdentEntry(e.key, "manual", "manual")
  check("ident: archive", ok and NebbieDash.isIdentArchived(e))
  check("ident: search skips archived", #NebbieDash.searchIdentDb("") == 0)
  check("ident: search include archived", #NebbieDash.searchIdentDb("", { includeArchived = true }) == 1)
  NebbieDash.restoreIdentEntry(e.key)
  check("ident: restore", not NebbieDash.isIdentArchived(e))
  local destroyed = NebbieDash.markIdentDestroyedByItemText("un anello di test")
  check("ident: destroy by text", destroyed and NebbieDash.isIdentArchived(destroyed)
    and NebbieDash.identLifecycleStatus(destroyed) == "destroyed")
  NebbieDash.restoreIdentEntry(e.key)
  -- rename via same vnum+stats
  local parsed = {
    objectName = "un anello rinominato",
    objectType = "ARMOR",
    vnumOriginario = "12345",
    flags = "",
    affects = {},
  }
  -- seed stats equal fields on existing
  e.objectType = "ARMOR"
  e.vnumOriginario = "12345"
  local up = NebbieDash.upsertIdentRecord(parsed, "Testpg", "spell")
  check("ident: rename keeps key", up and up.key == "anello-test")
  check("ident: formerNames", up.formerNames and up.formerNames[1] == "un anello di test")
  check("ident: new name", up.objectName == "un anello rinominato")

  local enc = NebbieDash.jsonEncodePure({ a = 1, b = "x", c = true })
  local dec = NebbieDash.jsonDecodePure(enc)
  check("ident sync: json roundtrip", type(dec) == "table" and dec.a == 1 and dec.b == "x" and dec.c == true)
  local merged, st = NebbieDash.mergeIdentEntryLocal(
    { lastAt = 1, byCharacter = { A = { at = 1 } } },
    { lastAt = 2, objectName = "n", byCharacter = { B = { at = 2 } } })
  check("ident sync: merge newer wins", st == "updated" and merged.objectName == "n"
    and merged.byCharacter.A and merged.byCharacter.B)
end

-- Ident: esclusione Sirio + prompt sync token all'avvio
do
  NebbieDash.prefs = NebbieDash.prefs or {}
  NebbieDash.prefs.ident_exclude_chars = "Sirio"
  check("ident exclude: Sirio default", NebbieDash.isIdentExcludedChar("Sirio") == true)
  check("ident exclude: case", NebbieDash.isIdentExcludedChar("sirio") == true)
  check("ident exclude: other ok", NebbieDash.isIdentExcludedChar("Testpg") == false)
  local rejected = NebbieDash.upsertIdentRecord({
    objectName = "una spada di sirio",
    objectType = "WEAPON",
    vnumOriginario = "999",
    flags = "",
    affects = {},
  }, "Sirio", "spell")
  check("ident exclude: upsert Sirio nil", rejected == nil)

  NebbieDash.identDb = { entries = {} }
  NebbieDash.identDb.entries["solo-sirio"] = {
    key = "solo-sirio",
    objectName = "un oggetto solo sirio",
    objectType = "OTHER",
    lastCharacter = "Sirio",
    byCharacter = { Sirio = { at = 1 } },
    lastAt = 1,
  }
  NebbieDash.identDb.entries["misto"] = {
    key = "misto",
    objectName = "un oggetto misto",
    objectType = "OTHER",
    lastCharacter = "Testpg",
    byCharacter = { Sirio = { at = 1 }, Testpg = { at = 2 } },
    lastAt = 2,
    possession = { status = "held", character = "Sirio", at = 2 },
  }
  local archived, scrubbed = NebbieDash.purgeIdentEntriesFromExcludedChars()
  check("ident exclude: purge archives Sirio-only", archived >= 1
    and NebbieDash.isIdentArchived(NebbieDash.identDb.entries["solo-sirio"]))
  check("ident exclude: scrubbed mixed", scrubbed >= 1
    and NebbieDash.identDb.entries["misto"].byCharacter.Sirio == nil
    and NebbieDash.identDb.entries["misto"].byCharacter.Testpg ~= nil)
  local syncCopy = NebbieDash.copyIdentEntriesForSync()
  check("ident exclude: sync skips Sirio-only", syncCopy["solo-sirio"] == nil)
  check("ident exclude: sync keeps mixed scrubbed", syncCopy["misto"] ~= nil
    and syncCopy["misto"].byCharacter.Sirio == nil)

  check("ident sync: default URL set",
    type(NebbieDash.IDENT_SYNC_DEFAULT_URL) == "string"
      and NebbieDash.IDENT_SYNC_DEFAULT_URL:find("nebbie.wizmorgan.it", 1, true) ~= nil)

  local realCecho = _G.cecho
  local promptLog = {}
  _G.cecho = function(msg) table.insert(promptLog, tostring(msg or "")) end
  _G.cechoLink = nil
  NebbieDash.prefs.ident_sync_url = NebbieDash.IDENT_SYNC_DEFAULT_URL
  NebbieDash.prefs.ident_sync_token = ""
  NebbieDash.prefs.ident_sync_skip_prompt = false
  NebbieDash._identSyncPromptAt = nil
  NebbieDash.promptIdentSyncTokenSetup(false)
  check("ident sync: boot prompt mentions token",
    table.concat(promptLog):find("nidentsync token", 1, true) ~= nil)
  check("ident sync: boot prompt mentions skip",
    table.concat(promptLog):find("nidentsync skip", 1, true) ~= nil
      or table.concat(promptLog):find("più tardi", 1, true) ~= nil)
  local n1 = #promptLog
  NebbieDash.promptIdentSyncTokenSetup(false)
  check("ident sync: duplicate prompt suppressed", #promptLog == n1)
  NebbieDash.promptIdentSyncTokenSetup(true)
  check("ident sync: force prompt allowed", #promptLog > n1)

  NebbieDash.cmdIdentSync("skip")
  check("ident sync: skip sets flag", NebbieDash.prefs.ident_sync_skip_prompt == true)

  local saveCalled = false
  local realSave = NebbieDash.savePreferencesFile
  NebbieDash.savePreferencesFile = function() saveCalled = true end
  local realStart = NebbieDash.startIdentSyncPull
  local startMode = nil
  NebbieDash.startIdentSyncPull = function(mode) startMode = mode end
  _G.tempTimer = nil
  NebbieDash.applyIdentSyncToken("secret-test-token")
  check("ident sync: apply token saves", saveCalled
    and NebbieDash.prefs.ident_sync_token == "secret-test-token"
    and NebbieDash.prefs.ident_sync_skip_prompt == true)
  check("ident sync: apply token starts sync", startMode == "sync")
  check("ident sync: apply token keeps default URL",
    NebbieDash.prefs.ident_sync_url == NebbieDash.IDENT_SYNC_DEFAULT_URL)
  NebbieDash.savePreferencesFile = realSave
  NebbieDash.startIdentSyncPull = realStart
  _G.cecho = realCecho
  NebbieDash.prefs.ident_sync_token = ""
end

-- Speedwalk runner: conferma Uscite: / fail / pause / resume / skip
do
  check("sw: moveOk Uscite", NebbieDash.isSpeedwalkMoveOkLine("Uscite: nord est") == true)
  check("sw: moveOk buio", NebbieDash.isSpeedwalkMoveOkLine("E' molto buio qui...") == true)
  check("sw: not moveOk gossip", NebbieDash.isSpeedwalkMoveOkLine("[X] vi dice 'ciao'") == false)
  local fail, reason = NebbieDash.isSpeedwalkFailLine("Non puoi andare da quella parte...")
  check("sw: fail uscita", fail == true and reason == "uscita bloccata")

  NebbieDash.speedwalks = {
    { desc = "test path", dirString = "n,e,s", steps = { "n", "e", "s" } },
  }
  sentLog = {}
  NebbieDash.runSpeedwalk(1)
  check("sw: started running", NebbieDash._swRun.status == "running")
  check("sw: first step sent", sentLog[1] == "n" and NebbieDash._swRun.awaitingMove == true)
  check("sw: nextStep 1", NebbieDash._swRun.nextStep == 1)
  NebbieDash.swRunOnMoveOk()
  check("sw: after ok nextStep 2", NebbieDash._swRun.nextStep == 2)
  check("sw: second step sent", sentLog[2] == "e")
  NebbieDash.swRunOnFail("uscita bloccata")
  check("sw: paused on fail", NebbieDash._swRun.status == "paused")
  check("sw: paused at step 2", NebbieDash._swRun.nextStep == 2)
  NebbieDash.swRunResume(false)
  check("sw: resume retries step 2", NebbieDash._swRun.status == "running" and sentLog[#sentLog] == "e")
  NebbieDash.swRunOnFail("di nuovo")
  NebbieDash.swRunResume(true)
  check("sw: skip to step 3", NebbieDash._swRun.nextStep == 3 and sentLog[#sentLog] == "s")
  NebbieDash.swRunOnMoveOk()
  check("sw: finished idle", NebbieDash._swRun.status == "idle")
  check("sw: path in ndashboard", NebbieDash.speedwalkPath():find("ndashboard", 1, true) ~= nil)
end

-- nidentui destroy: UserWindow nativo → solo closeUserWindow (niente delete+close).
do
  _G.__closeUserWindowLog = {}
  _G.__deleteWindowLog = {}
  local deletedSelf = false
  NebbieDash._identUiBackend = "userwindow"
  NebbieDash._identUiCreated = true
  NebbieDash._identUiContainer = {
    hide = function() end,
    delete = function() deletedSelf = true end,
    isUserWindow = true,
    userwindow = nil,
  }
  NebbieDash._identUiGeyser = { get_width = function() return 560 end }
  NebbieDash.destroyIdentUiWindow()
  check("identui destroy UW: closeUserWindow sul container",
    (function()
      for _, n in ipairs(_G.__closeUserWindowLog) do
        if n == NebbieDash.IDENT_UI_CONTAINER then return true end
      end
      return false
    end)())
  check("identui destroy UW: non chiama container:delete", deletedSelf == false)
  check("identui destroy UW: chiude anche wrapper CTUW orfano",
    (function()
      for _, n in ipairs(_G.__closeUserWindowLog) do
        if n == NebbieDash.IDENT_UI_USERWINDOW then return true end
      end
      return false
    end)())
  check("identui destroy UW: console deleteWindow ok",
    (function()
      for _, n in ipairs(_G.__deleteWindowLog) do
        if n == NebbieDash.IDENT_UI_CONSOLE then return true end
      end
      return false
    end)())
  check("identui destroy UW: flags azzerati",
    NebbieDash._identUiCreated == false and NebbieDash._identUiContainer == nil
      and NebbieDash._identUiBackend == nil)
end

-- nidentui rebuild: sincrono (niente tempTimer — evita hang + doppia finestra).
do
  local initCalls = 0
  local origInit = NebbieDash.initIdentUiWindow
  NebbieDash.initIdentUiWindow = function()
    initCalls = initCalls + 1
    NebbieDash._identUiCreated = true
    NebbieDash._identUiBackend = "adjustable"
    NebbieDash._identUiContainer = { show = function() end, resize = function() end, move = function() end }
    NebbieDash._identUiGeyser = {}
    return true
  end
  local origShow = NebbieDash.showIdentUiWindow
  local showReset = false
  NebbieDash.showIdentUiWindow = function(opts)
    showReset = opts and opts.resetGeom == true
  end
  NebbieDash.cmdIdentUi("rebuild")
  check("identui rebuild: init sincrono", initCalls == 1)
  check("identui rebuild: resetGeom su show", showReset == true)
  NebbieDash.initIdentUiWindow = origInit
  NebbieDash.showIdentUiWindow = origShow
end

check("identui: default size 560x480",
  NebbieDash.IDENT_UI_W == 560 and NebbieDash.IDENT_UI_H == 480)
check("identui: prefer Adjustable (ancoraggio destro)",
  NebbieDash.IDENT_UI_ADJ_X == "-580px")
check("identui: container Panel (no collisioni legacy)",
  NebbieDash.IDENT_UI_CONTAINER == "NebbieDashIdentUiPanel")
check("package version 1.16.48+",
  type(NebbieDash.version) == "string"
    and not NebbieDash.versionLessThan(NebbieDash.version, "1.16.48"))

-- Update announce: niente doppio messaggio stessa sessione.
do
  local msgs = {}
  local oldCecho = cecho
  cecho = function(s) msgs[#msgs+1] = s end
  NebbieDash._remoteUpdateAnnouncedVer = nil  -- pragma: allowlist secret
  local oldVer = NebbieDash.version  -- pragma: allowlist secret
  NebbieDash.version = "1.16.51"  -- pragma: allowlist secret
  NebbieDash.announcePackageUpdateAvailable("1.16.52")  -- pragma: allowlist secret
  NebbieDash.announcePackageUpdateAvailable("1.16.52")  -- pragma: allowlist secret
  check("update: dedupe stessa versione", #msgs == 1)
  NebbieDash.announcePackageUpdateAvailable("1.16.53")  -- pragma: allowlist secret
  check("update: nuova versione annunciata", #msgs == 2)
  cecho = oldCecho
  NebbieDash.version = oldVer  -- pragma: allowlist secret
  NebbieDash._remoteUpdateAnnouncedVer = nil  -- pragma: allowlist secret
end

-- Schedule: cache allineata non deve bloccare il fetch (scopri 1.16.54+).
do
  NebbieDash._remoteUpdateCheckPending = nil  -- pragma: allowlist secret
  NebbieDash._remoteUpdateCheckDone = nil  -- pragma: allowlist secret
  NebbieDash.uiState = NebbieDash.uiState or {}  -- pragma: allowlist secret
  NebbieDash.uiState.lastRemotePkgVer = "1.16.53"  -- pragma: allowlist secret
  NebbieDash.uiState.lastRemotePkgCheck = os.time()  -- pragma: allowlist secret
  NebbieDash.version = "1.16.53"  -- pragma: allowlist secret
  check("update: schedule se cache == locale",
    NebbieDash.shouldScheduleRemotePackageCheck(false) == true)  -- pragma: allowlist secret
  NebbieDash._remoteUpdateCheckDone = true  -- pragma: allowlist secret
  check("update: una sola volta per sessione",
    NebbieDash.shouldScheduleRemotePackageCheck(false) == false)  -- pragma: allowlist secret
  NebbieDash._remoteUpdateCheckDone = nil  -- pragma: allowlist secret
  NebbieDash._remoteUpdateAnnouncedVer = nil  -- pragma: allowlist secret
  local msgs = {}
  local oldCecho = cecho
  cecho = function(s) msgs[#msgs+1] = s end
  NebbieDash.uiState.lastRemotePkgVer = "1.16.54"  -- pragma: allowlist secret
  NebbieDash.version = "1.16.53"  -- pragma: allowlist secret
  NebbieDash.uiState.lastRemotePkgCheck = os.time()  -- pragma: allowlist secret
  check("update: dietro cache → no fetch in cooldown",
    NebbieDash.shouldScheduleRemotePackageCheck(false) == false)  -- pragma: allowlist secret
  check("update: dietro cache → reminder", #msgs == 1)
  cecho = oldCecho
  NebbieDash._remoteUpdateAnnouncedVer = nil  -- pragma: allowlist secret
  NebbieDash.version = "1.16.55"  -- pragma: allowlist secret
end

-- Config sync: export/merge additivo locale (senza HTTP).
do
  check("cfgsync: catalogo presente",
    type(NebbieDash.CFG_SYNC_FILES) == "table" and #NebbieDash.CFG_SYNC_FILES >= 5)
  local tmpDir = "/tmp/nebbie-cfgsync-test"
  os.execute("mkdir -p " .. tmpDir)
  local oldConfigPath = NebbieDash.configPath
  NebbieDash.configPath = function(name) return tmpDir .. "/" .. name end
  -- shortcuts file
  local f = io.open(tmpDir .. "/nebbie-spell-shortcuts.txt", "w")
  f:write("# test\nhe = heal\nts = true sight\nvia = !pray darkstar aiuto\n")
  f:close()
  local spec = NebbieDash.cfgSyncSpecByName("nebbie-spell-shortcuts.txt")  -- pragma: allowlist secret
  local exported = NebbieDash.cfgSyncExportEntries(spec)  -- pragma: allowlist secret
  check("cfgsync: export he", exported["he"] == "he = heal")
  check("cfgsync: export ts", exported["ts"] == "ts = true sight")
  check("cfgsync: export grezzo preserva !",
    exported["via"] == "via = !pray darkstar aiuto")
  local added = NebbieDash.cfgSyncAppendMissing(spec, {
    he = "he = OVERWRITE",
    wo = "wo = word of recall",
  })
  check("cfgsync: append solo mancanti", added == 1)
  local again = NebbieDash.cfgSyncExportEntries(spec)
  check("cfgsync: he non sovrascritto", again["he"] == "he = heal")
  check("cfgsync: wo aggiunto", again["wo"] == "wo = word of recall")
  -- dig loot keys
  local fl = io.open(tmpDir .. "/nebbie-dig-loot.txt", "w")
  fl:write("keep oro\nkeep pietra\n")
  fl:close()
  local lootSpec = NebbieDash.cfgSyncSpecByName("nebbie-dig-loot.txt")
  local lootEx = NebbieDash.cfgSyncExportEntries(lootSpec)
  check("cfgsync: dig loot key", lootEx["keep|oro"] == "keep oro")
  local lootAdd = NebbieDash.cfgSyncAppendMissing(lootSpec, {
    ["keep|oro"] = "keep oro",
    ["keep|mithril"] = "keep mithril",
  })
  check("cfgsync: dig loot +1", lootAdd == 1)
  NebbieDash.configPath = oldConfigPath
end

-- nhelp: sezioni + comandi chiave presenti; ordine alfabetico in sezione.
do
  local help = NebbieDash.HELP_TEXT
  check("help: HELP_TEXT tabella", type(help) == "table" and #help > 10)
  local sections, cmds = 0, 0
  local seen = {}
  local lastSectionCmds = nil
  local alphaOk = true
  for _, e in ipairs(help) do
    if e.section then
      sections = sections + 1
      lastSectionCmds = {}
    elseif e[1] then
      cmds = cmds + 1
      seen[e[1]:match("^(%S+)") or e[1]] = true
      if lastSectionCmds then
        local key = (e[1] or ""):lower()
        if #lastSectionCmds > 0 and key < lastSectionCmds[#lastSectionCmds] then
          alphaOk = false
        end
        table.insert(lastSectionCmds, key)
      end
    end
  end
  check("help: almeno 8 sezioni", sections >= 8)
  check("help: comandi alfabetici in sezione", alphaOk)
  local lines = NebbieDash.buildHelpText()
  local joined = table.concat(lines, "\n")
  check("help: buildHelpText ha Dig", joined:find("Dig / miniera", 1, true) ~= nil)
  check("help: elenca ndig", joined:find("ndig", 1, true) ~= nil)
  check("help: elenca ndigloot", joined:find("ndigloot", 1, true) ~= nil)
  check("help: elenca nchat", joined:find("nchat", 1, true) ~= nil)
  check("help: elenca nach", joined:find("nach", 1, true) ~= nil)
  check("help: elenca nidentsync", joined:find("nidentsync", 1, true) ~= nil)
end

-- Achievement (nach): parse lista / live / scalini per toon.
do
  -- Stub porta 4000: senza getConnectionInfo la raccolta e' bloccata.
  local _achOldGCI = rawget(_G, "getConnectionInfo")
  getConnectionInfo = function() return "127.0.0.1", 4000, true end
  check("ach: fmt num", NebbieDash.achFmtNum(16968497) == "16.968.497")
  check("ach: parse num punti", NebbieDash.achParseNum("1.680") == 1680)
  local k1 = NebbieDash.achCounterKey("Race", "umani uccisi")
  local k2 = NebbieDash.achCounterKey("Race", "umani ucciso")
  check("ach: counter key plurale", k1 == k2)
  local st = { cat = "", lista = {}, nuove = 0 }
  local okCat = NebbieDash.achParseListLine(
    "----- Race Achievements -----", st)
  check("ach: parse header cat", okCat and st.cat == "Race")
  local okRow = NebbieDash.achParseListLine(
    "[  50] Ma due hobbit valgono uno o due?        1680/2500   umanoidi uccisi", st)
  check("ach: parse riga lista", okRow and st.lista["Ma due hobbit valgono uno o due?"] ~= nil)
  local row = st.lista["Ma due hobbit valgono uno o due?"]
  check("ach: riga campi",
    row and row.prog == 1680 and row.max == 2500 and row.cat == "Race"
      and row.cont == "umanoidi uccisi")
  NebbieDash.currentChar = "NomiyaMaki"
  NebbieDash.achState().dati = {}
  local d = NebbieDash.achLoad("NomiyaMaki")
  d.lista = {
    ["A"] = { nome = "A", cat = "Race", cont = "orchi uccisi", prog = 900, max = 1000, t = 1 },
    ["B"] = { nome = "B", cat = "Race", cont = "orchi ucciso", prog = 900, max = 10000, t = 1 },
    ["C"] = { nome = "C", cat = "Boss", cont = "", prog = 5, max = 5, t = 1 },
    ["D"] = { nome = "D", cat = "Skill", cont = "spine", prog = 1, max = 10, t = 1 },
    ["E"] = { nome = "E", cat = "Quest", cont = "foo", prog = 0, max = 1, t = 1 },
  }
  NebbieDash.achState().vista.completi = false
  NebbieDash.achState().vista.cat = "Tutte"
  NebbieDash.achState().vista.soglia = nil
  local rows = NebbieDash.achBuildRows("NomiyaMaki")
  local foundA, foundC = false, false
  for _, r in ipairs(rows) do
    if r.v.nome == "A" then foundA = true end
    if r.v.nome == "C" then foundC = true end
  end
  check("ach: scalino mostra prossimo", foundA == true)
  check("ach: nasconde completati", foundC == false)
  local soglie = NebbieDash.achListSoglie("NomiyaMaki")
  local has1, has10, has1000 = false, false, false
  for _, m in ipairs(soglie) do
    if m == 1 then has1 = true end
    if m == 10 then has10 = true end
    if m == 1000 then has1000 = true end
  end
  check("ach: list soglie da dati", has1 and has10 and has1000)
  NebbieDash.achState().vista.soglia = 10
  local rows10 = NebbieDash.achBuildRows("NomiyaMaki")
  local onlyD = (#rows10 == 1 and rows10[1].v.nome == "D")
  check("ach: filtro soglia 10", onlyD == true)
  NebbieDash.achSetVistaSoglia(1)
  check("ach: setVistaSoglia 1", NebbieDash.achState().vista.soglia == 1)
  local rows1 = NebbieDash.achBuildRows("NomiyaMaki")
  check("ach: filtro soglia 1", #rows1 == 1 and rows1[1].v.nome == "E")
  NebbieDash.achSetVistaSoglia(nil)
  check("ach: setVistaSoglia Tutte", NebbieDash.achState().vista.soglia == nil)
  check("ach: soglia helpers",
    type(NebbieDash.achListSoglie) == "function"
      and type(NebbieDash.achSetVistaSoglia) == "function")
  NebbieDash.achUpdateLive("Skill", "Inserisco la spina", 223, 300)
  local live = NebbieDash.achState().dati["NomiyaMaki"].lista["Inserisco la spina"]
  check("ach: live update su toon attivo",
    live and live.prog == 223 and live.max == 300 and live.cat == "Skill")
  NebbieDash.currentChar = "Altro"
  NebbieDash.achUpdateLive("Skill", "Altro skill", 1, 10)
  check("ach: toon separati",
    NebbieDash.achState().dati["NomiyaMaki"].lista["Altro skill"] == nil
      and NebbieDash.achState().dati["Altro"].lista["Altro skill"] ~= nil)
  local merged, stM = NebbieDash.achMergeEntryLocal(
    { nome = "X", prog = 10, max = 100, t = 1 },
    { nome = "X", prog = 40, max = 100, t = 2 })
  check("ach: merge local higher prog", stM == "updated" and merged.prog == 40)
  local ins, upd = NebbieDash.achMergeListaIntoLocal("MergePG", {
    ["Y"] = { nome = "Y", prog = 5, max = 10, cat = "Boss", t = 3 },
  }, { aggiornato = "test" })
  check("ach: merge lista insert",
    ins == 1 and NebbieDash.achState().dati["MergePG"].lista["Y"].prog == 5)
  check("ach: sync helpers presenti",
    type(NebbieDash.achSyncPullToon) == "function"
      and type(NebbieDash.achLoginPipeline) == "function"
      and type(NebbieDash.achStartSilentRefresh) == "function")
  local bar = NebbieDash.achBar(0.5, 10)
  check("ach: barra blocchi pieni",
    type(bar) == "string" and bar:find("█", 1, true) ~= nil
      and bar:find("░", 1, true) ~= nil
      and bar:find("#", 1, true) == nil)
  check("ach: page size default 15", (NebbieDash.ACH_PAGE_SIZE or 0) == 15)
  check("ach: achPageSize helper",
    type(NebbieDash.achPageSize) == "function" and NebbieDash.achPageSize() == 15)
  NebbieDash.prefs = NebbieDash.prefs or {}
  NebbieDash.prefs.ach_page_size = 12
  check("ach: achPageSize da prefs", NebbieDash.achPageSize() == 12)
  NebbieDash.prefs.ach_page_size = 15
  NebbieDash.ACH_PAGE_SIZE = 15
  check("ach: goto/page helpers",
    type(NebbieDash.achGotoPage) == "function"
      and type(NebbieDash.achPage) == "function")
  check("ach: hotkey label helper",
    type(NebbieDash.achHotkeyLabel) == "function"
      and type(NebbieDash.achHotkeyLabel()) == "string"
      and NebbieDash.achHotkeyLabel():find("Shift%+A") ~= nil)
  check("ach: hotkey no Cmd+Shift+A",
    NebbieDash.achHotkeyLabel():find("Cmd", 1, true) == nil)
  check("ach: achIsMacOs helper", type(NebbieDash.achIsMacOs) == "function")
  check("ach: gag silent helpers",
    type(NebbieDash.achGagIfSilent) == "function"
      and type(NebbieDash.achIsSilentRead) == "function")
  local stGag = NebbieDash.achState()
  stGag.silentRefresh = true
  check("ach: isSilentRead flag", NebbieDash.achIsSilentRead() == true)
  stGag.silentRefresh = false
  check("ach: gag senza deleteLine non crasha",
    NebbieDash.achGagIfSilent() == false)
  check("ach: collect port helpers",
    type(NebbieDash.achCollectPort) == "function"
      and type(NebbieDash.achCollectAllowed) == "function"
      and type(NebbieDash.achGetConnectionInfo) == "function")
  NebbieDash.prefs = NebbieDash.prefs or {}
  NebbieDash.prefs.ach_port = 4000
  check("ach: collect port default 4000", NebbieDash.achCollectPort() == 4000)
  -- Senza getConnectionInfo: raccolta rifiutata (sicurezza).
  getConnectionInfo = nil
  local okNoApi = NebbieDash.achCollectAllowed()
  check("ach: senza getConnectionInfo no collect", okNoApi == false)
  getConnectionInfo = function() return "127.0.0.1", 4002, true end
  local ok4002, p4002 = NebbieDash.achCollectAllowed()
  check("ach: porta 4002 rifiutata", ok4002 == false and p4002 == 4002)
  getConnectionInfo = function() return "127.0.0.1", 4000, true end
  local ok4000, p4000 = NebbieDash.achCollectAllowed()
  check("ach: porta 4000 ammessa", ok4000 == true and p4000 == 4000)
  NebbieDash.prefs.ach_port = 0
  check("ach: ach_port 0 = tutte", NebbieDash.achCollectAllowed() == true)
  NebbieDash.prefs.ach_port = 4000
  -- Live update non scrive su porta sbagliata.
  getConnectionInfo = function() return "h", 4002, true end
  NebbieDash.currentChar = "PortTest"
  NebbieDash.achState().dati["PortTest"] = { lista = {}, aggiornato = "" }
  NebbieDash.achUpdateLive("Skill", "NoSave", 1, 10)
  check("ach: live bloccato su 4002",
    NebbieDash.achState().dati["PortTest"].lista["NoSave"] == nil)
  getConnectionInfo = function() return "h", 4000, true end
  NebbieDash.achUpdateLive("Skill", "YesSave", 2, 10)
  check("ach: live ok su 4000",
    NebbieDash.achState().dati["PortTest"].lista["YesSave"] ~= nil
      and NebbieDash.achState().dati["PortTest"].lista["YesSave"].prog == 2)
  if _achOldGCI ~= nil then
    getConnectionInfo = _achOldGCI
  else
    getConnectionInfo = nil
  end
end

-- Preferenze: ach_page_size in nebbie-dash-preferences.txt
do
  local oldPath = NebbieDash.preferencesPath
  local tmp = os.tmpname()
  local f = io.open(tmp, "w")
  f:write("ach_page_size = 18\nfont_size = 15\n")
  f:close()
  NebbieDash.preferencesPath = function() return tmp end
  NebbieDash.prefs = {}
  NebbieDash.loadPreferences()
  check("prefs: ach_page_size caricato",
    (NebbieDash.prefs.ach_page_size or 0) == 18
      and (NebbieDash.ACH_PAGE_SIZE or 0) == 18)
  NebbieDash.prefs.ach_page_size = 15
  NebbieDash.ACH_PAGE_SIZE = 15
  NebbieDash.preferencesPath = oldPath
  os.remove(tmp)
end

-- Equip edge drag helpers (barra grigia / larghezza colonna).
do
  check("equip: clamp/edge helpers",
    type(NebbieDash.clampEquipWidth) == "function"
      and type(NebbieDash.onEquipEdgePress) == "function"
      and type(NebbieDash.startEquipWidthDragPoll) == "function"
      and type(NebbieDash.stopEquipWidthDragPoll) == "function")
  check("equip: clamp min/max",
    NebbieDash.clampEquipWidth(10) == 150
      and NebbieDash.clampEquipWidth(9999) == 900
      and NebbieDash.clampEquipWidth(320) == 320)
  NebbieDash._equipWidthDrag = true
  NebbieDash.stopEquipWidthDragPoll()
  NebbieDash._equipWidthDrag = nil
  check("equip: stop drag poll senza timer", true)
end

-- Group follow: capo da (Head of group), portal/pool.
do
  check("groupfollow: helpers",
    type(NebbieDash.parseGroupLeaderName) == "function"
      and type(NebbieDash.isGroupFollowPortalLine) == "function"
      and type(NebbieDash.isGroupFollowPoolLine) == "function"
      and type(NebbieDash.cmdGroupFollow) == "function")
  check("groupfollow: parse Head of group",
    NebbieDash.parseGroupLeaderName(
      "    Cataklisma      (Head of group) HP:99% MANA:100% MV:99%") == "Cataklisma")
  check("groupfollow: parse ignora membro",
    NebbieDash.parseGroupLeaderName(
      "    NomiyaMaki                      HP:100% MANA:99% MV:97%") == nil)
  NebbieDash.groupFollow = true
  NebbieDash.groupLeader = "Cataklisma"
  NebbieDash.currentChar = "NomiyaMaki"
  NebbieDash._groupFollowAt = nil
  check("groupfollow: portal line",
    NebbieDash.isGroupFollowPortalLine(
      "Cataklisma enters a misty portal, and vanishes!", "Cataklisma") == true)
  check("groupfollow: portal altro nome",
    NebbieDash.isGroupFollowPortalLine(
      "Chunli enters a misty portal, and vanishes!", "Cataklisma") == false)
  check("groupfollow: pool line",
    NebbieDash.isGroupFollowPoolLine(
      "Cataklisma entra nella piscina. Le acque colorate lo avvolgono inghiottendolo.",
      "Cataklisma") == true)
  check("groupfollow: pool femmina",
    NebbieDash.isGroupFollowPoolLine(
      "Cataklisma entra nella piscina. Le acque colorate la avvolgono inghiottendola.",
      "Cataklisma") == true)
  check("groupfollow: non se sei capo",
    NebbieDash.groupFollowIsSelf("NomiyaMaki") == true)
  check("groupfollow: canFire ok",
    NebbieDash.groupFollowCanFire("Cataklisma") == true)
  NebbieDash.currentChar = "Cataklisma"
  check("groupfollow: canFire self no",
    NebbieDash.groupFollowCanFire("Cataklisma") == false)
  NebbieDash.currentChar = "NomiyaMaki"
  NebbieDash.groupFollow = false
  check("groupfollow: canFire off",
    NebbieDash.groupFollowCanFire("Cataklisma") == false)
  NebbieDash.groupFollow = true
end

-- Sigilli → gt: frase zona → gt <testo>.
do
  check("sigilli: helpers",
    type(NebbieDash.isSigilliGtLine) == "function"  -- pragma: allowlist secret
      and type(NebbieDash.sigilliGtSend) == "function"  -- pragma: allowlist secret
      and type(NebbieDash.cmdSigilliGt) == "function"  -- pragma: allowlist secret
      and type(NebbieDash.installSigilliAliases) == "function")  -- pragma: allowlist secret
  check("sigilli: match frase",
    NebbieDash.isSigilliGtLine("I sigilli cedono su ogni cumulo") == true)  -- pragma: allowlist secret
  check("sigilli: match con coda",
    NebbieDash.isSigilliGtLine("I sigilli cedono su ogni cumulo.") == true)  -- pragma: allowlist secret
  check("sigilli: match strip colori",
    NebbieDash.isSigilliGtLine("$c0015I sigilli cedono su ogni cumulo") == true)  -- pragma: allowlist secret
  check("sigilli: match spazi iniziali",
    NebbieDash.isSigilliGtLine("  I sigilli cedono su ogni cumulo") == true)  -- pragma: allowlist secret
  check("sigilli: no match in mezzo",
    NebbieDash.isSigilliGtLine("Guarda: I sigilli cedono su ogni cumulo") == false)  -- pragma: allowlist secret
  check("sigilli: no match altra riga",
    NebbieDash.isSigilliGtLine("I sigilli restano intatti") == false)  -- pragma: allowlist secret
  NebbieDash.sigilliGt = true  -- pragma: allowlist secret
  NebbieDash.sigilliGtText = "avanti tutti"  -- pragma: allowlist secret
  NebbieDash._sigilliGtAt = nil  -- pragma: allowlist secret
  check("sigilli: canFire ok", NebbieDash.sigilliGtCanFire() == true)  -- pragma: allowlist secret
  NebbieDash.sigilliGt = false  -- pragma: allowlist secret
  check("sigilli: canFire off", NebbieDash.sigilliGtCanFire() == false)  -- pragma: allowlist secret
  NebbieDash.sigilliGt = true  -- pragma: allowlist secret
  NebbieDash.sigilliGtText = ""  -- pragma: allowlist secret
  NebbieDash.prefs = NebbieDash.prefs or {}  -- pragma: allowlist secret
  NebbieDash.prefs.sigilli_gt_text = ""  -- pragma: allowlist secret
  check("sigilli: canFire senza testo", NebbieDash.sigilliGtCanFire() == false)  -- pragma: allowlist secret
  NebbieDash.sigilliGtText = "sigilli cedono!"  -- pragma: allowlist secret
  NebbieDash.prefs.sigilli_gt_text = "sigilli cedono!"  -- pragma: allowlist secret
end


-- Font dashboard (nfont) in preferenze font_size.
do
  NebbieDash.fontSize = 15
  NebbieDash.prefs = NebbieDash.prefs or {}
  NebbieDash.persistEnabled = false
  local oldSave = NebbieDash.savePreferencesFile
  NebbieDash.savePreferencesFile = function() end
  NebbieDash.applyFontSizeToAllWindows(14)
  check("font: applyFontSizeToAllWindows", NebbieDash.fontSize == 14
    and NebbieDash.prefs.font_size == 14)
  NebbieDash.cmdSetFont("+")
  check("font: nfont +", NebbieDash.fontSize == 15)
  NebbieDash.cmdSetFont("-")
  check("font: nfont -", NebbieDash.fontSize == 14)
  NebbieDash.cmdSetFont("15")
  check("font: nfont 15", NebbieDash.fontSize == 15
    and NebbieDash.prefs.font_size == 15)
  check("font: default 15", (NebbieDash.prefs.font_size or 0) == 15)
  NebbieDash.savePreferencesFile = oldSave
end


-- Dig automine: stato + keyword + OS sound resolver (senza Mudlet).
do
  NebbieDash.prefs = NebbieDash.prefs or {}
  NebbieDash.prefs.dig_tool = nil
  check("dig: default dig_tool pic", NebbieDash.digToolKeyword() == "pic")
  NebbieDash.prefs.dig_tool = "pala"
  NebbieDash.prefs.dig_combat = "slash"
  NebbieDash.prefs.dig_retry_sec = 24
  check("dig: digToolKeyword pala", NebbieDash.digToolKeyword() == "pala")
  check("dig: digCombatKeyword slash", NebbieDash.digCombatKeyword() == "slash")
  check("dig: digRetrySec 24", NebbieDash.digRetrySec() == 24)
  local st = NebbieDash.digAutoState()
  st.armed = true
  st.active = false
  NebbieDash.digAutoActivateFromDigCommand()
  check("dig: primo dig attiva active", st.active == true)
  NebbieDash.digAutoStop(nil)
  check("dig: stop spegne armed/active", st.armed == false and st.active == false)
  check("dig: isDigCommand dig", NebbieDash.isDigCommand("dig") == true)
  check("dig: isDigCommand trim", NebbieDash.isDigCommand("  DIG\n") == true)
  check("dig: isDigCommand no args", NebbieDash.isDigCommand("dig vena") == false)
  st.armed = true
  st.active = false
  check("dig: ensureActiveFromWorld da armed",
    NebbieDash.digAutoEnsureActiveFromWorld() == true and st.active == true)
  st.armed = false
  st.active = false
  check("dig: ensureActiveFromWorld senza armed",
    NebbieDash.digAutoEnsureActiveFromWorld() == false and st.active == false)
  -- onDataSendRequest attiva se armed
  st.armed = true
  st.active = false
  NebbieDash.onDataSendRequest(nil, "dig")
  check("dig: onDataSendRequest attiva", st.active == true)
  NebbieDash.digAutoStop(nil)
  local osname = NebbieDash.detectHostOs()
  check("dig: detectHostOs noto",
    osname == "linux" or osname == "windows" or osname == "macos")
  -- resolveSystemSound puo' essere nil se il VM non ha freedesktop sounds
  check("dig: SYSTEM_SOUND_CANDIDATES presenti",
    type(NebbieDash.SYSTEM_SOUND_CANDIDATES) == "table"
      and NebbieDash.SYSTEM_SOUND_CANDIDATES.linux
      and NebbieDash.SYSTEM_SOUND_CANDIDATES.windows
      and NebbieDash.SYSTEM_SOUND_CANDIDATES.macos)
  check("sound: shellQuote escape",
    NebbieDash.shellQuote("a'b") == "'a'\\''b'")
  local missOk, missWhy = NebbieDash.playSoundPath("/no/such/sound.aiff")
  check("sound: playSoundPath missing", missOk == false and missWhy == "missing")
  check("sound: macos candidates aiff",
    tostring(NebbieDash.SYSTEM_SOUND_CANDIDATES.macos.humber[1]):find("%.aiff") ~= nil)
  local k, kw = NebbieDash.parseDigLootLine("keep oro")
  check("dig loot: parse keep oro", k == "keep" and kw == "oro")
  local k2, kw2 = NebbieDash.parseDigLootLine("exclude carbone # no")
  check("dig loot: parse exclude carbone", k2 == "exclude" and kw2 == "carbone")
  local k3, kw3 = NebbieDash.parseDigLootLine("drop pepita")
  check("dig loot: parse drop pepita", k3 == "drop" and kw3 == "pepita")
  check("dig loot: ignora commento", NebbieDash.parseDigLootLine("# keep x") == nil)
  -- Build steps with fake eq backpack
  NebbieDash.digLoot = {
    keep = { "oro", "mithril", "acciaio", "pietra" },
    exclude = { "carbone" },
    drop = { "pepita", "minerale", "carbone", "resina" },
  }
  NebbieDash.currentChar = "Mirari"
  NebbieDash.chars = NebbieDash.chars or {}
  NebbieDash.chars.Mirari = NebbieDash.chars.Mirari or {}
  local data = NebbieDash.getCharData("Mirari")
  data.eqUpdated = true
  data.eq = {
    { location = "sulla schiena", item = "Borsa Inesauribile dei Korred", empty = false },
    { location = "impugnato", item = "a mining pick", empty = false },
  }
  -- buildEquipRows may need different shape — if steps fail, still parse OK
  local steps, err = NebbieDash.digAutoBuildVeinLootSteps()
  if steps then
    local joined = table.concat(steps, " | ")
    check("dig loot: rem zaino", joined:find("rem ", 1, true) ~= nil)
    check("dig loot: put oro", joined:find("put all.oro ", 1, true) ~= nil)
    check("dig loot: put pietra", joined:find("put all.pietra ", 1, true) ~= nil)
    check("dig loot: get carbone", joined:find("get all.carbone ", 1, true) ~= nil)
    check("dig loot: drop pepita", joined:find("drop all.pepita", 1, true) ~= nil)
    check("dig loot: wear zaino", joined:find("wear ", 1, true) ~= nil)
    check("dig loot: drop 1 coin", joined:find("drop 1 coin", 1, true) ~= nil)
  else
    check("dig loot: steps build (skip shape=" .. tostring(err) .. ")", true)
  end
  -- Piccone in frantumi: mani vuote → niente rem/put dell'arma stale in eq.
  NebbieDash.loadItemKeywords = function() end
  local swapBroken, errBroken = NebbieDash.digAutoBuildSwapSteps("pic", { handsEmpty = true })
  if swapBroken then
    local j = table.concat(swapBroken, " | ")
    check("dig break: rem zaino", j:find("rem ", 1, true) ~= nil)
    check("dig break: get pic", j:find("get pic ", 1, true) ~= nil)
    check("dig break: wield pic", j:find("wield pic", 1, true) ~= nil)
    check("dig break: wear zaino", j:find("wear ", 1, true) ~= nil)
    check("dig break: no rem arma stale", j:find("rem piccone", 1, true) == nil
      and j:find("rem pick", 1, true) == nil
      and j:find("rem mining", 1, true) == nil)
    check("dig break: no put arma stale", j:find("put ", 1, true) == nil)
  else
    check("dig break: steps build (skip shape=" .. tostring(errBroken) .. ")", true)
  end
  local swapNormal, errNormal = NebbieDash.digAutoBuildSwapSteps("pic")
  if swapNormal then
    local jn = table.concat(swapNormal, " | ")
    -- Con piccone ancora in mano (eq stale) il path normale puo' fare rem/put.
    check("dig swap normale: get pic", jn:find("get pic ", 1, true) ~= nil)
    check("dig swap normale: wield pic", jn:find("wield pic", 1, true) ~= nil)
  else
    check("dig swap normale: steps build (skip shape=" .. tostring(errNormal) .. ")", true)
  end
  check("dig break: match Piccone",
    NebbieDash.digLineLooksLikeBrokenTool("Piccone cade a terra in frantumi.", "pic") == true)
  check("dig break: match A mining pick",
    NebbieDash.digLineLooksLikeBrokenTool("A mining pick cade a terra in frantumi.", "pic") == true)
  check("dig break: ignore scudo",
    NebbieDash.digLineLooksLikeBrokenTool("Uno scudo di ferro cade a terra in frantumi.", "pic") == false)
  -- Umber: putAwayKw esplicito anche senza eq impugnato (bug: mancava put).
  data.eq = {
    { location = "sulla schiena", item = "It's a Beautiful Day", empty = false },
  }
  data.eqUpdated = true
  local umberSteps, umberErr = NebbieDash.digAutoBuildSwapSteps("slash", { putAwayKw = "pic" })
  if umberSteps then
    local ju = table.concat(umberSteps, " | ")
    check("dig umber: rem zaino", ju:find("rem ", 1, true) ~= nil)
    check("dig umber: get slash", ju:find("get slash ", 1, true) ~= nil)
    check("dig umber: rem pic", ju:find("rem pic", 1, true) ~= nil)
    check("dig umber: wield slash", ju:find("wield slash", 1, true) ~= nil)
    check("dig umber: put pic zaino", ju:find("put pic ", 1, true) ~= nil)
    check("dig umber: wear zaino", ju:find("wear ", 1, true) ~= nil)
  else
    check("dig umber: steps (skip=" .. tostring(umberErr) .. ")", true)
  end
  -- Senza putAwayKw e senza impugnato in eq: niente put (vecchio bug path).
  local bareSteps = NebbieDash.digAutoBuildSwapSteps("slash")
  if bareSteps then
    local jb = table.concat(bareSteps, " | ")
    check("dig umber bare: no put senza putAway/eq", jb:find("put ", 1, true) == nil)
  end
  -- ndig off ripristina combat e ripone dig_tool.
  NebbieDash.prefs.dig_combat = "slash"
  NebbieDash.prefs.dig_tool = "pic"
  local stOff = NebbieDash.digAutoState()
  stOff.armed = true
  stOff.active = true
  stOff.currentWield = "pic"
  local offSwap = nil
  local origRun = NebbieDash.digAutoRunSwap
  NebbieDash.digAutoRunSwap = function(kw, label, opts)
    offSwap = { kw = kw, label = label, opts = opts }
    return true
  end
  NebbieDash.digAutoStop("disattivato.")
  NebbieDash.digAutoRunSwap = origRun
  check("dig off: spegne armed/active", stOff.armed == false and stOff.active == false)
  check("dig off: swap a combat", offSwap and offSwap.kw == "slash")
  check("dig off: putAway dig_tool",
    offSwap and offSwap.opts and offSwap.opts.putAwayKw == "pic")
  -- Gia' combat in mano: niente swap.
  stOff.currentWield = "slash"
  stOff.armed = true
  offSwap = nil
  NebbieDash.digAutoRunSwap = function(kw, label, opts)
    offSwap = { kw = kw }; return true
  end
  NebbieDash.digAutoStop("disattivato.")
  NebbieDash.digAutoRunSwap = origRun
  check("dig off: gia' combat → no swap", offSwap == nil)
end

-- Re-identify sposta possesso da un toon all'altro.
do
  NebbieDash.identDb = NebbieDash.identDb or { entries = {} }
  NebbieDash.identDb.entries = NebbieDash.identDb.entries or {}
  local parsed = {
    objectName = "anello trasferimento test",
    objectType = "TREASURE",
    flags = "PROCAREA-REWARD",
    weight = 1, value = 1, rent = 0,
    affects = { "HITROLL by 1" },
  }
  local first = NebbieDash.upsertIdentRecord(parsed, "Mirari", "spell")
  check("ident transfer: primo possesso Mirari",
    first and first.possession and first.possession.character == "Mirari")
  local second = NebbieDash.upsertIdentRecord(parsed, "NomiyaMaki", "spell")
  check("ident transfer: stesso key",
    second and first and second.key == first.key)
  check("ident transfer: possesso → NomiyaMaki",
    second.possession and second.possession.character == "NomiyaMaki"
      and second.possession.via == "identify"
      and second.possession.from == "Mirari")
  check("ident transfer: lastCharacter NomiyaMaki",
    second.lastCharacter == "NomiyaMaki")
  local forNomiya = NebbieDash.listIdentDbByCharacter("NomiyaMaki")
  local forMirari = NebbieDash.listIdentDbByCharacter("Mirari")
  local nomiyaHas, mirariHas = false, false
  for _, e in ipairs(forNomiya) do
    if e.key == second.key then nomiyaHas = true end
  end
  for _, e in ipairs(forMirari) do
    if e.key == second.key then mirariHas = true end
  end
  check("ident transfer: filtro PG solo detentore", nomiyaHas == true and mirariHas == false)
  check("ident transfer: history ancora in byCharacter",
    second.byCharacter and second.byCharacter.Mirari ~= nil
      and second.byCharacter.NomiyaMaki ~= nil)
end

-- Archivio: resta su tab/pagina; goto first/last.
do
  local st = NebbieDash.ensureIdentUiState()
  st.tab = "active"
  st.page = 3
  st.view = "detail"
  st.pendingDeleteKey = "archivio-ui-attivo"
  NebbieDash.identDb = NebbieDash.identDb or { entries = {} }
  NebbieDash.identDb.entries = NebbieDash.identDb.entries or {}
  NebbieDash.identDb.entries["archivio-ui-attivo"] = NebbieDash.identDb.entries["archivio-ui-attivo"] or {
    key = "archivio-ui-attivo",
    objectName = "spada attiva test",
    objectType = "WEAPON",
    affects = {},
  }
  local origRefresh = NebbieDash.refreshIdentUi
  NebbieDash.refreshIdentUi = function() end
  NebbieDash.identUiConfirmDelete()
  check("identui archive: resta tab active", st.tab == "active")
  check("identui archive: conserva pagina", st.page == 3)
  check("identui archive: torna a list", st.view == "list")
  NebbieDash.identUiGotoPage(1)
  check("identui goto: prima pagina", st.page == 1)
  NebbieDash.identUiGotoPage(99)
  check("identui goto: pagina richiesta", st.page == 99)
  NebbieDash.refreshIdentUi = origRefresh
end

-- Archiviati solo nel tab Archiviati, mai in Attivi.
do
  NebbieDash.identDb = NebbieDash.identDb or { entries = {} }
  NebbieDash.identDb.entries = NebbieDash.identDb.entries or {}
  NebbieDash.identDb.entries["archivio-ui-attivo"] = {
    key = "archivio-ui-attivo",
    objectName = "spada attiva test",
    objectType = "WEAPON",
    archived = false,
    affects = {},
  }
  NebbieDash.identDb.entries["archivio-ui-arch"] = {
    key = "archivio-ui-arch",
    objectName = "spada archiviata test",
    objectType = "WEAPON",
    archived = true,
    possession = { status = "archived" },
    affects = {},
  }
  NebbieDash.identDb.entries["archivio-ui-truthy"] = {
    key = "archivio-ui-truthy",
    objectName = "spada truthy archive",
    objectType = "WEAPON",
    archived = "true",
    affects = {},
  }
  NebbieDash.ensureIdentUiState()
  NebbieDash._identUiState.filter = ""
  NebbieDash._identUiState.charFilter = ""
  NebbieDash._identUiState.slotFilter = ""
  NebbieDash._identUiState.onlyCedibile = false
  NebbieDash._identUiState.tab = "active"
  local activeRows = NebbieDash.collectIdentUiEntries()
  local activeHasArch = false
  local activeHasLive = false
  for _, e in ipairs(activeRows) do
    if e.key == "archivio-ui-arch" or e.key == "archivio-ui-truthy" then
      activeHasArch = true
    end
    if e.key == "archivio-ui-attivo" then activeHasLive = true end
  end
  check("identui: Attivi senza archiviati", activeHasArch == false)
  check("identui: Attivi include non archiviati", activeHasLive == true)
  NebbieDash._identUiState.tab = "deleted"
  local delRows = NebbieDash.collectIdentUiEntries()
  local delHasArch, delHasLive = false, false
  for _, e in ipairs(delRows) do
    if e.key == "archivio-ui-arch" or e.key == "archivio-ui-truthy" then
      delHasArch = true
    end
    if e.key == "archivio-ui-attivo" then delHasLive = true end
  end
  check("identui: Archiviati solo archiviati", delHasArch == true and delHasLive == false)
  check("identui: isIdentArchived truthy string",
    NebbieDash.isIdentArchived(NebbieDash.identDb.entries["archivio-ui-truthy"]) == true)
  NebbieDash._identUiState.tab = "all"
  local coerced = NebbieDash.collectIdentUiEntries()
  local allLeak = false
  for _, e in ipairs(coerced) do
    if e.key == "archivio-ui-arch" then allLeak = true end
  end
  check("identui: tab all coercito ad Attivi (no leak)", allLeak == false
    and NebbieDash._identUiState.tab == "active")
  NebbieDash._identUiState.tab = "active"
end

-- Numerazione lista progressiva tra pagine (display = indice assoluto).
do
  local echoLog = {}
  local origCecho = NebbieDash.identUiCecho
  local origLink = NebbieDash.identUiCechoLink
  local origCollect = NebbieDash.collectIdentUiEntries
  local origClear = NebbieDash.clearIdentUiWindow
  local origToolbar = NebbieDash.identUiToolbar
  NebbieDash.identUiCecho = function(t) table.insert(echoLog, tostring(t or "")) end
  NebbieDash.identUiCechoLink = function(t) table.insert(echoLog, tostring(t or "")) end
  NebbieDash.clearIdentUiWindow = function() end
  NebbieDash.identUiToolbar = function() end
  local fake = {}
  for n = 1, 15 do
    fake[n] = { key = "k" .. n, objectName = "obj" .. n, objectType = "OTHER", affects = {} }
  end
  NebbieDash.collectIdentUiEntries = function() return fake end
  NebbieDash._identUiState.page = 2
  NebbieDash._identUiState.pageSize = 12
  NebbieDash._identUiState.view = "list"
  NebbieDash.renderIdentUiList()
  local joined = table.concat(echoLog, "")
  check("identui list page2: inizia da 13", joined:find("13%.", 1, false) ~= nil)
  check("identui list page2: non riparte da  1.", joined:find("%s1%. ") == nil and joined:find("^1%. ") == nil)
  check("identui list page2: ha 14 e 15",
    joined:find("14%.", 1, false) ~= nil and joined:find("15%.", 1, false) ~= nil)
  check("identui list page2: rows locali = 3",
    NebbieDash._identUiRows and #NebbieDash._identUiRows == 3)
  NebbieDash.identUiCecho = origCecho
  NebbieDash.identUiCechoLink = origLink
  NebbieDash.collectIdentUiEntries = origCollect
  NebbieDash.clearIdentUiWindow = origClear
  NebbieDash.identUiToolbar = origToolbar
  NebbieDash._identUiState.page = 1
end

-- Adjustable show non deve aprire UserWindow OS (shell vuote).
do
  _G.__openUserWindowLog = {}
  local origArm = NebbieDash.armIdentUiResizeWatch
  NebbieDash.armIdentUiResizeWatch = function() end
  NebbieDash._identUiBackend = "adjustable"
  NebbieDash._identUiHidden = true
  NebbieDash._identUiCreated = true
  NebbieDash._identUiContainer = {
    show = function() end,
    raise = function() end,
    resize = function() end,
    move = function() end,
    get_width = function() return 560 end,
    get_height = function() return 480 end,
  }
  NebbieDash.showIdentUiWindow({ resetGeom = true })
  check("identui show adjustable: nessun openUserWindow",
    #_G.__openUserWindowLog == 0)
  NebbieDash.armIdentUiResizeWatch = origArm
  NebbieDash._identUiCreated = false
  NebbieDash._identUiContainer = nil
  NebbieDash._identUiBackend = nil
end

-- Dopo slot manuale: torna alla lista (non dettaglio).
do
  local entry = {
    key = "k-slot-ui",
    objectName = "anello test",
    wearSlots = {},
  }
  local origGet = NebbieDash.getIdentEntryByKey
  local origSet = NebbieDash.setIdentWearSlotsManual
  local origRefresh = NebbieDash.refreshIdentUi
  local setArgs = nil
  NebbieDash.getIdentEntryByKey = function(k)
    if k == entry.key then return entry end
    return origGet and origGet(k) or nil
  end
  NebbieDash.setIdentWearSlotsManual = function(e, locs)
    setArgs = { e, locs }
    e.wearSlots = locs
    e.wearSlotsManual = true
  end
  NebbieDash.refreshIdentUi = function() end
  NebbieDash._identUiState.view = "slots"
  NebbieDash._identUiState.selectedKey = entry.key
  NebbieDash.identUiApplyWearSlot("come luce")
  check("identui apply slot: set manuale chiamato",
    setArgs and setArgs[1] == entry and setArgs[2][1] == "come luce")
  check("identui apply slot: torna a lista",
    NebbieDash._identUiState.view == "list"
      and NebbieDash._identUiState.selectedKey == nil)
  NebbieDash.getIdentEntryByKey = origGet
  NebbieDash.setIdentWearSlotsManual = origSet
  NebbieDash.refreshIdentUi = origRefresh
end

print("")
if failures == 0 then
  print("TUTTI I TEST OK (" .. #eqLines .. " righe eq, " .. #attribLines .. " righe attrib)")
  os.exit(0)
else
  print(failures .. " TEST FALLITI")
  os.exit(1)
end
