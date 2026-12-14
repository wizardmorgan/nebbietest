-- Nebbie Complete Dashboard Package — core installer logic
--
-- Package Mudlet nuovo e minimo per Nebbie Arcane, nato da un'analisi da zero
-- (vedi docs/mudlet/analysis/). NON e' un patch di nebbie-play-all: e' un package
-- indipendente, pensato per un solo profilo Mudlet condiviso da piu' personaggi con
-- switch sequenziale (un PG alla volta, rilevato dal nome nel prompt).
--
-- Fonti/decisioni documentate in docs/mudlet/analysis/DESIGN-OPTIONS.md (D1..D4) e
-- docs/mudlet/analysis/RECOMMENDATION.md. Pattern prompt/eq basati su dati reali
-- forniti dall'utente (docs/mudlet/analysis/Q&A.md, Round 3).

local PKG_VER = "1.16.59"
local PKG_REPO = "wizardmorgan/nebbie-mudlet-dashboard"
local PKG_FILE = "nebbie-complete-dashboard-package.mpackage"
-- @main su jsDelivr puo' restare stale (osservato: restava 1.15.56 mentre tip
-- era 1.15.59). npackageupdate risolve lo SHA tip via GitHub API e scarica
-- pinnato a quel commit. Installazione manuale: lua installPackage("URL")
-- (NON esiste un bottone "Installa da URL" in Package Manager).
local PKG_MPACKAGE_URL =
  "https://cdn.jsdelivr.net/gh/" .. PKG_REPO .. "@main/" .. PKG_FILE
-- Versione remota: preferire raw.githubusercontent (jsDelivr @main puo' restare stale).
local PKG_CORE_RAW_URL =
  "https://raw.githubusercontent.com/" .. PKG_REPO .. "/main/nebbie-complete-dashboard-package-core.lua"
local PKG_CORE_JSDELIVR_URL =
  "https://cdn.jsdelivr.net/gh/" .. PKG_REPO .. "@main/nebbie-complete-dashboard-package-core.lua"
local PKG_GITHUB_TIP_URL =
  "https://api.github.com/repos/" .. PKG_REPO .. "/commits/main"

local _prevPkgVer = NebbieDash and NebbieDash._loadedVer
-- Non uscire in anticipo dal chunk core (alias/trigger del package possono essere
-- appena stati rimontati da installPackage): serve sempre rieseguire boot() in coda.
if NebbieDash and _prevPkgVer and _prevPkgVer ~= PKG_VER then
  NebbieDash._mainLoaded = false
  NebbieDash._lastBootTime = nil
  -- Stato CTUW vive nella tabella NebbieDash anche dopo uninstall/reinstall
  -- del package: senza reset, un debounce 90s saltava l'auto-install in silenzio.
  NebbieDash._windowMoveWarnAt = nil
  NebbieDash._ctuwInstallPending = nil
  NebbieDash._ctuwInstallAttempt = 0
  NebbieDash._ctuwDownloadSaveTo = nil
  NebbieDash._ctuwInstallStartedAt = nil
  NebbieDash._ctuwGaveUp = nil
  NebbieDash._bootAnnounceAt = nil
end

NebbieDash = NebbieDash or {}
NebbieDash.version = PKG_VER
NebbieDash._loadedVer = PKG_VER
NebbieDash._upgradeFromVer = (_prevPkgVer and _prevPkgVer ~= PKG_VER) and _prevPkgVer or nil
NebbieDash.package = "nebbie-complete-dashboard-package"
NebbieDash.PACKAGE_UPDATE_URL = PKG_MPACKAGE_URL

function NebbieDash.echoManualInstallHint(url)
  url = url or NebbieDash.PACKAGE_UPDATE_URL or PKG_MPACKAGE_URL
  cecho("<orange>Installazione manuale (non c'e' un bottone \"Installa da URL\" in Alt+O):\n")
  cecho("<white>lua installPackage(\"" .. url .. "\")\n")
  cecho("<grey>Oppure trascina il link .mpackage sul profilo Mudlet (4.11+).\n")
end

-- Self-update: funzioni su _G + tempTimer stringa, cosi' l'install sopravvive a
-- uninstallPackage (che rimuove alias/script del package prima di installPackage).
function _G.NebbieDashPostPackageInstall(pkg)
  pkg = pkg or "nebbie-complete-dashboard-package"
  tempTimer(0.6, function()
    NebbieDash = NebbieDash or {}
    NebbieDash._mainLoaded = false
    NebbieDash._lastBootTime = nil
    if type(NebbieDash.boot) == "function" then
      local bok, berr = pcall(NebbieDash.boot)
      if not bok then
        cecho("<red>[NebbieDash] boot dopo update fallito: " .. tostring(berr) .. "\n")
      end
    end
    local vRun = (NebbieDash and NebbieDash.version) or "?"
    local vPkg = ""
    if type(getPackageInfo) == "function" then
      vPkg = getPackageInfo(pkg, "version") or ""
    end
    if vPkg == "" then
      cecho("<red>Package non risulta installato.\n")
    else
      cecho("<green>[NebbieDash] Package Manager: <white>" .. vPkg ..
        "<green> — in esecuzione: <white>v" .. vRun .. "<green>.\n")
      if vPkg ~= vRun then
        cecho("<orange>Versioni diverse: riavvia Mudlet o digita <yellow>nfix<orange>.\n")
      end
    end
  end)
end

function NebbieDash.mpackageUrlForSha(sha)
  sha = tostring(sha or ""):match("^%s*([0-9a-fA-F]+)") or ""
  if #sha < 7 then return PKG_MPACKAGE_URL end
  -- jsDelivr accetta SHA corto o pieno; preferiamo i primi 7 (come git).
  local short = sha:sub(1, 7)
  return "https://cdn.jsdelivr.net/gh/" .. PKG_REPO .. "@" .. short .. "/" .. PKG_FILE
end

function NebbieDash.parseGithubCommitSha(body)
  if type(body) ~= "string" or body == "" then return nil end
  -- commits/main: {"sha":"abcdef..."}  (primo sha nel JSON)
  return body:match('"sha"%s*:%s*"([0-9a-fA-F]+)"')
end

function _G.NebbieDashOnPackageDownloadDone(_, saveTo)
  -- Check versione remota (boot / npackagecheck): non confondere con update.
  local vcheck = _G.NebbieDashPendingVerCheck
  if vcheck and vcheck.saveTo and saveTo == vcheck.saveTo then
    _G.NebbieDashPendingVerCheck = nil
    if type(NebbieDash.finishRemotePackageCheckFromFile) == "function" then
      NebbieDash.finishRemotePackageCheckFromFile(saveTo, {
        force = vcheck.force,
        quietOk = vcheck.quietOk,
      })
    end
    return
  end

  -- Fase 1: risoluzione tip di main via GitHub API.
  local resolve = _G.NebbieDashPendingRefResolve
  if resolve and resolve.saveTo and saveTo == resolve.saveTo then
    _G.NebbieDashPendingRefResolve = nil
    local body = ""
    local f = io.open(saveTo, "r")
    if f then
      body = f:read("*a") or ""
      f:close()
    end
    pcall(function() os.remove(saveTo) end)
    local sha = NebbieDash.parseGithubCommitSha(body)
    local pkg = resolve.pkg or "nebbie-complete-dashboard-package"
    local url
    if sha then
      url = NebbieDash.mpackageUrlForSha(sha)
      cecho("<grey>Tip main risolto: <white>" .. sha:sub(1, 7) ..
        "<grey> → scarico package pinnato (evita cache jsDelivr @main).\n")
      cecho("<grey>" .. url .. "\n")
    else
      url = PKG_MPACKAGE_URL
      cecho("<orange>[NebbieDash] SHA tip non letto dall'API; fallback su @main (puo' essere stale).\n")
      NebbieDash.echoManualInstallHint(url)
    end
    NebbieDash.runPackageUpdateInstall(url, pkg, resolve.hadInstalledVer)
    return
  end

  -- Fase 2: .mpackage scaricato → installPackage.
  local pending = _G.NebbieDashPendingPackageInstall
  if not pending or not pending.saveTo or saveTo ~= pending.saveTo then return end
  if pending.installStarted then return end
  pending.installStarted = true
  local pkg = pending.pkg or "nebbie-complete-dashboard-package"
  cecho("<grey>Installo il file scaricato...\n")
  if type(installPackage) ~= "function" then
    _G.NebbieDashPendingPackageInstall = nil
    return
  end
  local ok, err = pcall(installPackage, saveTo)
  _G.NebbieDashPendingPackageInstall = nil
  if not ok then
    cecho("<red>installPackage fallito: " .. tostring(err) .. "\n")
    return
  end
  _G.NebbieDashPostPackageInstall(pkg)
end

function _G.NebbieDashOnPackageDownloadError(_, msg, saveTo)
  local vcheck = _G.NebbieDashPendingVerCheck
  if vcheck and vcheck.saveTo and saveTo == vcheck.saveTo then
    _G.NebbieDashPendingVerCheck = nil
    if type(NebbieDash.handleRemotePackageVersionResult) == "function" then
      NebbieDash.handleRemotePackageVersionResult(nil, {
        force = vcheck.force,
        quietOk = vcheck.quietOk,
      })
    else
      NebbieDash._remoteUpdateCheckPending = nil
    end
    if vcheck.force then
      cecho("<red>[NebbieDash] Check versione fallito: " .. tostring(msg) .. "\n")
    end
    return
  end
  local resolve = _G.NebbieDashPendingRefResolve
  if resolve and resolve.saveTo and saveTo == resolve.saveTo then
    _G.NebbieDashPendingRefResolve = nil
    cecho("<red>Risoluzione tip main fallita: " .. tostring(msg) .. "\n")
    cecho("<orange>Fallback su @main (puo' essere cache vecchia).\n")
    NebbieDash.echoManualInstallHint(PKG_MPACKAGE_URL)
    NebbieDash.runPackageUpdateInstall(PKG_MPACKAGE_URL, resolve.pkg, resolve.hadInstalledVer)
    return
  end
  local pending = _G.NebbieDashPendingPackageInstall
  if not pending or saveTo ~= pending.saveTo then return end
  local url = pending.url or PKG_MPACKAGE_URL
  _G.NebbieDashPendingPackageInstall = nil
  cecho("<red>Download .mpackage fallito: " .. tostring(msg) .. "\n")
  NebbieDash.echoManualInstallHint(url)
end

function NebbieDash.ensurePackageDownloadHandlers()
  if type(registerAnonymousEventHandler) ~= "function" then return end
  if _G._NebbieDashPkgDownloadHandlersInstalled then return end
  registerAnonymousEventHandler("sysDownloadDone", "_G.NebbieDashOnPackageDownloadDone")
  registerAnonymousEventHandler("sysDownloadError", "_G.NebbieDashOnPackageDownloadError")
  _G._NebbieDashPkgDownloadHandlersInstalled = true
end

function NebbieDash.cleanMpackageUrl(url)
  url = url or PKG_MPACKAGE_URL
  return (url:match("^([^%?]+)")) or url
end

function NebbieDash.isValidMpackageInstallUrl(url)
  -- Rifiuta query string: installPackage(URL?cb=) e' fragile; il cache-bust
  -- va solo su downloadFile (vedi NebbieDashRunPendingPackageInstall).
  if type(url) ~= "string" or url == "" then return false end
  if url:find("?", 1, true) then return false end
  local clean = NebbieDash.cleanMpackageUrl(url)
  return clean:match("%.mpackage%s*$") ~= nil
    and clean:match("^https://") ~= nil
end

function _G.NebbieDashRunPendingPackageInstall()
  local pending = _G.NebbieDashPendingPackageInstall
  if not pending or pending.started then return end
  pending.started = true
  local url = pending.url
  local pkg = pending.pkg or "nebbie-complete-dashboard-package"
  if not url or url == "" then
    _G.NebbieDashPendingPackageInstall = nil
    return
  end
  local cleanUrl = NebbieDash.cleanMpackageUrl(url)
  pending.url = cleanUrl

  if type(downloadFile) == "function" and type(installPackage) == "function" then
    NebbieDash.ensurePackageDownloadHandlers()
    local home = (type(getMudletHomeDir) == "function" and getMudletHomeDir()) or "."
    pending.saveTo = home .. "/nebbie-dash-update.mpackage"
    pending.installStarted = false
    pcall(function() os.remove(pending.saveTo) end)
    cecho("<grey>Scarico '" .. pkg .. "'...\n")
    -- Cache-bust query su URL gia' pinnato allo SHA (jsDelivr ignora spesso ?cb su @main).
    downloadFile(pending.saveTo, cleanUrl .. "?cb=" .. tostring(os.time()))
    return true
  end

  cecho("<grey>Scarico e installo '" .. pkg .. "' da GitHub...\n")
  if type(installPackage) ~= "function" then
    cecho("<red>installPackage non disponibile.\n")
    NebbieDash.echoManualInstallHint(cleanUrl)
    _G.NebbieDashPendingPackageInstall = nil
    return false
  end
  local ok, err = pcall(installPackage, cleanUrl)
  _G.NebbieDashPendingPackageInstall = nil
  if not ok then
    cecho("<red>installPackage fallito: " .. tostring(err) .. "\n")
    return false
  end
  _G.NebbieDashPostPackageInstall(pkg)
  return true
end

function _G.NebbieDashOnUninstallSchedulePackageInstall(_, packageName)
  if packageName and packageName ~= "nebbie-complete-dashboard-package" then return end
  local pending = _G.NebbieDashPendingPackageInstall
  if not pending or pending.started or pending.timerScheduled then return end
  pending.timerScheduled = true
  tempTimer(0.2, "_G.NebbieDashRunPendingPackageInstall()")
end

function NebbieDash.ensurePackageUpdateEventHandler()
  if type(registerAnonymousEventHandler) ~= "function" then return end
  if _G._NebbieDashPkgUpdateHandlerInstalled then return end
  registerAnonymousEventHandler("sysUninstallPackage", "_G.NebbieDashOnUninstallSchedulePackageInstall")
  _G._NebbieDashPkgUpdateHandlerInstalled = true
end

function NebbieDash.parsePkgVerFromCoreLua(text)
  if not text then return nil end
  return text:match('local%s+PKG_VER%s*=%s*"([^"]+)"')
end

function NebbieDash.fetchRemotePackageVersionSync()
  if type(getHttp) ~= "function" then return nil end
  local urls = {
    PKG_CORE_RAW_URL .. "?cb=" .. tostring(os.time()),
    PKG_CORE_JSDELIVR_URL .. "?cb=" .. tostring(os.time()),
  }
  for _, url in ipairs(urls) do
    local ok, body = pcall(getHttp, url)
    if ok and type(body) == "string" then
      local ver = NebbieDash.parsePkgVerFromCoreLua(body)
      if ver then return ver end
    end
  end
  return nil
end

function NebbieDash.runPackageUpdateInstall(installUrl, pkg, hadInstalledVer)
  pkg = pkg or NebbieDash.package or "nebbie-complete-dashboard-package"
  local cleanUrl = NebbieDash.cleanMpackageUrl(installUrl or PKG_MPACKAGE_URL)
  _G.NebbieDashPendingPackageInstall = {
    url = cleanUrl,
    pkg = pkg,
    started = false,
    timerScheduled = false,
  }
  NebbieDash.ensurePackageUpdateEventHandler()
  NebbieDash._mainLoaded = false
  NebbieDash._lastBootTime = nil

  if hadInstalledVer and type(uninstallPackage) == "function" then
    cecho("<grey>Disinstallo '" .. pkg .. "' (installazione tra un attimo)...\n")
    tempTimer(0.45, "_G.NebbieDashRunPendingPackageInstall()")
    _G.NebbieDashPendingPackageInstall.timerScheduled = true
    tempTimer(0.05, function()
      local uok, uerr = pcall(uninstallPackage, pkg)
      if not uok then
        cecho("<red>uninstallPackage fallito: " .. tostring(uerr) .. "\n")
        NebbieDash.echoManualInstallHint(cleanUrl)
        _G.NebbieDashPendingPackageInstall = nil
      end
    end)
    return true
  end

  cecho("<grey>Scarico e installo da GitHub...\n")
  tempTimer(0.05, "_G.NebbieDashRunPendingPackageInstall()")
  _G.NebbieDashPendingPackageInstall.timerScheduled = true
  return true
end

-- Prima risolve lo SHA tip di main (API GitHub), poi uninstall+download pinnato.
function NebbieDash.startPackageUpdateResolveTip(pkg, hadInstalledVer)
  pkg = pkg or NebbieDash.package or "nebbie-complete-dashboard-package"
  if type(downloadFile) ~= "function" then
    cecho("<orange>[NebbieDash] downloadFile assente — uso URL @main direttamente.\n")
    NebbieDash.runPackageUpdateInstall(PKG_MPACKAGE_URL, pkg, hadInstalledVer)
    return
  end
  NebbieDash.ensurePackageDownloadHandlers()
  local home = (type(getMudletHomeDir) == "function" and getMudletHomeDir()) or "."
  local saveTo = home .. "/nebbie-dash-main-tip.json"
  pcall(function() os.remove(saveTo) end)
  _G.NebbieDashPendingRefResolve = {
    saveTo = saveTo,
    pkg = pkg,
    hadInstalledVer = hadInstalledVer and true or false,
  }
  cecho("<grey>Risolvo tip di <white>main<grey> via GitHub API...\n")
  downloadFile(saveTo, PKG_GITHUB_TIP_URL .. "?cb=" .. tostring(os.time()))
end

function NebbieDash.cmdPackageUpdate(argStr)
  argStr = (argStr or ""):match("^%s*(.-)%s*$"):lower()
  local force = (argStr == "force" or argStr == "forza")
  local pkg = NebbieDash.package or "nebbie-complete-dashboard-package"
  local installedVer = ""
  if type(getPackageInfo) == "function" then
    installedVer = getPackageInfo(pkg, "version") or ""
  end
  local remoteVer = NebbieDash.fetchRemotePackageVersionSync()
  cecho("<yellow>[NebbieDash] Aggiornamento da " .. PKG_REPO .. " (main)...\n")
  cecho("<grey>Package Manager (installato): <white>" .. (installedVer ~= "" and installedVer or "—") ..
    "<grey> — in esecuzione ora: <white>" .. (NebbieDash.version or "?") .. "\n")
  if remoteVer then
    cecho("<grey>Ultima versione nota (getHttp): <white>" .. remoteVer .. "\n")
  else
    cecho("<grey>Versione remota: <white>risolvo tip main (SHA) poi scarico package pinnato\n")
  end
  if not force and remoteVer and installedVer ~= "" and remoteVer == installedVer and remoteVer == NebbieDash.version then
    cecho("<yellow>Sei gia' alla <white>" .. remoteVer ..
      "<yellow>. Reinstallo comunque (o usa <white>npackageupdate force<yellow>).\n")
  end
  if type(installPackage) ~= "function" then
    cecho("<red>installPackage non disponibile — scarica il .mpackage a mano da GitHub.\n")
    return
  end
  if installedVer ~= "" and type(uninstallPackage) ~= "function" then
    cecho("<orange>uninstallPackage non disponibile — disinstalla da Package Manager e reinstalla.\n")
    return
  end
  cecho("<green>Avvio aggiornamento — attendi risoluzione tip, poi Package Manager / v… pronto.\n")
  tempTimer(0.05, function()
    NebbieDash.startPackageUpdateResolveTip(pkg, installedVer ~= "")
  end)
end

function NebbieDash.parseVersionParts(ver)
  local parts = {}
  for n in (ver or ""):gmatch("%d+") do
    table.insert(parts, tonumber(n) or 0)
  end
  return parts
end

function NebbieDash.versionLessThan(a, b)
  local pa, pb = NebbieDash.parseVersionParts(a), NebbieDash.parseVersionParts(b)
  local n = math.max(#pa, #pb)
  for i = 1, n do
    local da, db = pa[i] or 0, pb[i] or 0
    if da < db then return true end
    if da > db then return false end
  end
  return false
end

-- Confronto versione Package Manager vs codice. Nota: la tab "Aggiornamenti"
-- di Alt+O elenca SOLO pacchetti del repository ufficiale mpkg.
function NebbieDash.printPackageVersionHint()
  if type(getPackageInfo) ~= "function" then return end
  local pkg = NebbieDash.package or "nebbie-complete-dashboard-package"
  local vPkg = getPackageInfo(pkg, "version") or ""
  local vRun = NebbieDash.version or "?"
  local web = getPackageInfo(pkg, "website") or ""
  if web == "" then
    cecho("<yellow>[NebbieDash] Package senza campo <white>website<yellow>. "
      .. "Aggiorna con <yellow>npackageupdate<yellow> oppure:\n")
    NebbieDash.echoManualInstallHint(NebbieDash.PACKAGE_UPDATE_URL)
  elseif vPkg ~= "" and vPkg ~= vRun then
    cecho("<orange>[NebbieDash] Package Manager: <white>v" .. vPkg ..
      "<orange> — in esecuzione: <white>v" .. vRun ..
      "<orange>. Usa <yellow>npackageupdate<orange> oppure:\n")
    NebbieDash.echoManualInstallHint(NebbieDash.PACKAGE_UPDATE_URL)
  end
end

-- Avviso se su GitHub (main) c'e' un PKG_VER piu' recente di quello in esecuzione.
-- Usato al boot / alla connessione (throttled) e da `npackagecheck`.
NebbieDash.REMOTE_PKG_CHECK_COOLDOWN = 6 * 3600

function NebbieDash.announcePackageUpdateAvailable(remoteVer)
  remoteVer = tostring(remoteVer or "?")
  local localVer = tostring(NebbieDash.version or "?")
  -- Evita doppio messaggio (cache 1.16.52 + fetch 1.16.53 nella stessa sessione).
  if NebbieDash._remoteUpdateAnnouncedVer == remoteVer then  -- pragma: allowlist secret
    return
  end
  -- Se abbiamo gia' annunciato una versione e arriva una piu' nuova, aggiorna
  -- l'avviso una sola volta (senza ripetere quella precedente).
  if NebbieDash._remoteUpdateAnnouncedVer  -- pragma: allowlist secret
      and not NebbieDash.versionLessThan(NebbieDash._remoteUpdateAnnouncedVer, remoteVer)  -- pragma: allowlist secret
      and NebbieDash._remoteUpdateAnnouncedVer ~= remoteVer then  -- pragma: allowlist secret
    return
  end
  NebbieDash._remoteUpdateAnnouncedVer = remoteVer  -- pragma: allowlist secret
  NebbieDash._remoteUpdateReminded = true  -- pragma: allowlist secret
  cecho("<yellow>[NebbieDash] Nuova versione disponibile: <white>v" .. remoteVer ..
    "<yellow> (tua: <white>v" .. localVer ..
    "<yellow>). Digita <white>npackageupdate<yellow> per aggiornare.\n")
end

function NebbieDash.handleRemotePackageVersionResult(remoteVer, opts)
  opts = opts or {}
  local force = opts.force and true or false
  local quietOk = (opts.quietOk ~= false) and not force
  NebbieDash._remoteUpdateCheckPending = nil  -- pragma: allowlist secret
  NebbieDash.uiState = NebbieDash.uiState or {}  -- pragma: allowlist secret
  local localVer = NebbieDash.version or ""  -- pragma: allowlist secret
  if not remoteVer or remoteVer == "" then
    -- Fallimento rete: consenti un nuovo tentativo (es. al connect).
    NebbieDash._remoteUpdateCheckDone = nil  -- pragma: allowlist secret
    if force or not quietOk then
      cecho("<orange>[NebbieDash] Impossibile leggere la versione remota (rete/GitHub).\n")  -- pragma: allowlist secret
    end
    return false
  end
  NebbieDash.uiState.lastRemotePkgCheck = os.time()  -- pragma: allowlist secret
  NebbieDash.uiState.lastRemotePkgVer = remoteVer  -- pragma: allowlist secret
  if type(NebbieDash.saveUiStore) == "function" then  -- pragma: allowlist secret
    pcall(NebbieDash.saveUiStore)  -- pragma: allowlist secret
  end
  if NebbieDash.versionLessThan(localVer, remoteVer) then  -- pragma: allowlist secret
    NebbieDash.announcePackageUpdateAvailable(remoteVer)  -- pragma: allowlist secret
    return true
  end
  if force or not quietOk then
    cecho("<green>[NebbieDash] Sei aggiornato: <white>v" .. localVer ..  -- pragma: allowlist secret
      "<green> (remoto main: <white>v" .. remoteVer .. "<green>).\n")
  end
  return false
end

function NebbieDash.shouldScheduleRemotePackageCheck(force)
  if force then return true end
  if NebbieDash._remoteUpdateCheckPending then return false end  -- pragma: allowlist secret
  if NebbieDash._remoteUpdateCheckDone then return false end  -- pragma: allowlist secret
  NebbieDash.uiState = NebbieDash.uiState or {}  -- pragma: allowlist secret
  local now = os.time()
  local last = tonumber(NebbieDash.uiState.lastRemotePkgCheck) or 0  -- pragma: allowlist secret
  local known = NebbieDash.uiState.lastRemotePkgVer  -- pragma: allowlist secret
  local localVer = NebbieDash.version or ""  -- pragma: allowlist secret
  local cooldown = NebbieDash.REMOTE_PKG_CHECK_COOLDOWN or 21600  -- pragma: allowlist secret
  local behindKnown = known and known ~= ""
    and NebbieDash.versionLessThan(localVer, known)  -- pragma: allowlist secret

  if behindKnown then
    -- Gia' sappiamo che sei indietro: un reminder da cache (dedupe), e fetch
    -- solo fuori cooldown per scoprire versioni ancora piu' nuove.
    local dueNet = (now - last) >= cooldown
    if not dueNet then
      NebbieDash.announcePackageUpdateAvailable(known)  -- pragma: allowlist secret
      return false
    end
    return true
  end

  -- Cache assente o allineata alla tua versione: serve un fetch per scoprire
  -- main piu' avanti (es. eri a 1.16.53, cache=1.16.53, uscito 1.16.54).
  -- Una volta per caricamento package (_remoteUpdateCheckDone); niente cooldown
  -- lungo che nasconde l'update fino a 6 ore.
  return true
end


function NebbieDash.finishRemotePackageCheckFromFile(saveTo, opts)
  local body = ""
  local f = io.open(saveTo, "r")
  if f then
    body = f:read("*a") or ""
    f:close()
  end
  pcall(function() os.remove(saveTo) end)
  local remoteVer = NebbieDash.parsePkgVerFromCoreLua(body)
  return NebbieDash.handleRemotePackageVersionResult(remoteVer, opts)
end

function NebbieDash.scheduleRemotePackageUpdateCheck(opts)
  opts = opts or {}
  local force = opts.force and true or false
  if not NebbieDash.shouldScheduleRemotePackageCheck(force) then
    return false
  end
  NebbieDash._remoteUpdateCheckPending = true
  NebbieDash._remoteUpdateCheckDone = true
  NebbieDash.ensurePackageDownloadHandlers()

  -- Preferisci downloadFile (async, non blocca Mudlet). Fallback getHttp sync.
  if type(downloadFile) == "function" then
    local home = (type(getMudletHomeDir) == "function" and getMudletHomeDir()) or "."
    local saveTo = home .. "/nebbie-dash-remote-ver.lua"
    pcall(function() os.remove(saveTo) end)
    _G.NebbieDashPendingVerCheck = {
      saveTo = saveTo,
      force = force,
      quietOk = (opts.quietOk ~= false) and not force,
    }
    downloadFile(saveTo, PKG_CORE_RAW_URL .. "?cb=" .. tostring(os.time()))
    return true
  end

  local remoteVer = NebbieDash.fetchRemotePackageVersionSync()
  NebbieDash.handleRemotePackageVersionResult(remoteVer, {
    force = force,
    quietOk = (opts.quietOk ~= false) and not force,
  })
  return true
end

function NebbieDash.cmdPackageCheck(_argStr)
  NebbieDash._remoteUpdateCheckDone = nil
  NebbieDash._remoteUpdateCheckPending = nil
  cecho("<grey>[NebbieDash] Controllo versione su GitHub (main)...\n")
  NebbieDash.scheduleRemotePackageUpdateCheck({ force = true, quietOk = false })
end

-- ---------------------------------------------------------------------------
-- Elenco canonico delle posizioni indossabili (eqWhere[] server / constants.cpp),
-- in un ordine di visualizzazione fisso. Usato per mostrare anche gli slot NON
-- occupati ("(vuoto)") e per il picker manuale nidentui [slot].
-- L'occupazione si decide confrontando il TESTO della posizione con quello
-- letto dalla riga `eq` reale (mai il numero di slot del gioco).
-- NebbieDash.EQ_SLOTS e' un alias per migrateStore() (dati vecchi per indice).
-- ---------------------------------------------------------------------------
NebbieDash.EQ_SLOT_ORDER = {
  "come luce",
  "sul dito destro",
  "sul dito sinistro",
  "intorno al collo",
  "intorno al collo",
  "sul corpo",
  "in testa",
  "sulle gambe",
  "ai piedi",
  "sulle mani",
  "sulle braccia",
  "come scudo",
  "intorno al corpo",
  "intorno alla vita",
  "al polso destro",
  "al polso sinistro",
  "impugnato",
  "tenuto",
  "sulla schiena",
  "all'orecchio destro",
  "all'orecchio sinistro",
  "davanti agli occhi",
}
NebbieDash.EQ_SLOTS = NebbieDash.EQ_SLOT_ORDER
-- Slot aggiuntivo indicato dall'utente ma non ancora osservato/confermato in
-- un output reale di `eq`: tenuto nascosto di default (nclanslot per
-- attivarlo) per non mostrare "(vuoto)" su una posizione che potrebbe non
-- esistere per tutti i personaggi/classi.
NebbieDash.EQ_SLOT_CLAN = "simbolo del clan"
NebbieDash.showClanSlot = false

-- ---------------------------------------------------------------------------
-- Persistenza per personaggio (D3-B, confermata dall'utente)
-- ---------------------------------------------------------------------------
NebbieDash.persistEnabled = true

-- Cartella dati condivisa: <mudlet>/profiles/ndashboard/ (Windows es.
-- C:/Users/.../.config/mudlet/profiles/ndashboard). Indice in
-- profiles/nebbie-dash-config-root.txt (percorso assoluto scritto al boot).
function NebbieDash.mudletProfileHome()
  return (type(getMudletHomeDir) == "function" and getMudletHomeDir()) or "."
end

function NebbieDash.normalizePathSlashes(path)
  return (path or ""):gsub("\\", "/")
end

function NebbieDash.mudletProfilesDir()
  local home = NebbieDash.normalizePathSlashes(NebbieDash.mudletProfileHome())
  if not home or home == "" or home == "." then return home end
  local profiles = home:match("^(.+/profiles)/[^/]+$")
  if profiles then return profiles end
  if home:match("/profiles$") then return home end
  return home
end

function NebbieDash.configRootPointerPath()
  return NebbieDash.mudletProfilesDir() .. "/nebbie-dash-config-root.txt"
end

function NebbieDash.configRoot()
  return NebbieDash.mudletProfilesDir() .. "/ndashboard"
end

function NebbieDash.ensureDirectory(path)
  path = NebbieDash.normalizePathSlashes(path)
  if type(io.exists) == "function" and io.exists(path) then return true end
  if type(lfs) == "table" and type(lfs.mkdir) == "function" then
    pcall(lfs.mkdir, path)
    if type(io.exists) == "function" and io.exists(path) then return true end
  end
  local win = package.config:sub(1, 1) == "\\"
  if win then
    os.execute('mkdir "' .. path:gsub("/", "\\") .. '" 2>nul')
  else
    os.execute('mkdir -p "' .. path .. '" 2>/dev/null')
  end
  return type(io.exists) == "function" and io.exists(path)
end

function NebbieDash.writeConfigRootPointer()
  local profiles = NebbieDash.mudletProfilesDir()
  local root = NebbieDash.configRoot()
  if not profiles or profiles == "" then return end
  NebbieDash.ensureDirectory(root)
  local pointer = NebbieDash.configRootPointerPath()
  local f = io.open(pointer, "w")
  if not f then return end
  f:write(
    "# Cartella dati NebbieDash (condivisa tra tutti i profili Mudlet)\n" ..
    "# Percorso assoluto — apri questa cartella in Explorer/Finder:\n" ..
    root .. "\n"
  )
  f:close()
end

function NebbieDash.ensureConfigDir()
  NebbieDash.ensureDirectory(NebbieDash.configRoot())
  NebbieDash.writeConfigRootPointer()
end

function NebbieDash.ensureDefaultConfigFiles()
  NebbieDash.ensureSpellShortcutsFile()
  NebbieDash.ensureCastSpellsFile()
  NebbieDash.ensureSpeedwalkFile()
  NebbieDash.ensureHungerMacrosFile()
  NebbieDash.ensureItemKeywordsFile()
  NebbieDash.ensureBatchCommandsFile()
  NebbieDash.ensureIdentBatchCommandsFile()
  NebbieDash.ensureBatchItemsFile()
  NebbieDash.ensurePreferencesFile()
  NebbieDash.ensureSoundsFile()
  NebbieDash.ensureDigLootFile()
end

function NebbieDash.preferencesPath()
  return NebbieDash.configPath("nebbie-dash-preferences.txt")
end

function NebbieDash.ensurePreferencesFile()
  local path = NebbieDash.preferencesPath()
  if type(io.exists) == "function" and io.exists(path) then return end
  local f = io.open(path, "w")
  if not f then return end
  f:write(
    "# NebbieDash — preferenze globali (cartella profiles/ndashboard)\n" ..
    "# Dopo modifiche: npreferencesreload (o riavvio Mudlet)\n" ..
    "#\n" ..
    "# sidebar_mode = float    # float = pannello trascinabile (più spazio al testo centrale)\n" ..
    "# sidebar_mode = dock     # dock = bordo sinistro classico Mudlet\n" ..
    "# weapon_swap_delay = 0.5 # secondi tra i comandi di usa / cambio arma\n" ..
    "# sanity_neq_on_login = on  # se l'equip in cache è vuoto ma marcato sincronizzato, invia eq\n" ..
    "# text_highlights = on      # gemme/metalli + evidenziazioni aura/disarm/dig/sanc\n" ..
    "# chat_window = on          # finestra floating per say/gt/tell/whisper/ask/gossip/shout\n" ..
    "# dig_tool = pic              # keyword corta: matcha piccone e pick\n" ..
    "# dig_combat =              # keyword arma combat per umber (vuoto = arma tolta da ndig)\n" ..
    "# dig_retry_sec = 24        # secondi tra un dig fallito e il ripristino\n" ..
    "sidebar_mode = dock\n" ..
    "weapon_swap_delay = 0.5\n" ..
    "sanity_neq_on_login = on\n" ..
    "text_highlights = on\n" ..
    "chat_window = on\n" ..
    "dig_tool = pic\n" ..
    "dig_combat =\n" ..
    "dig_retry_sec = 24\n" ..
    "# gold_alert = on           # avvisa se G: scende senza split/give/drop/pagamenti\n" ..
    "gold_alert = on\n" ..
    "# ident_sync_url = https://nebbie.wizmorgan.it/nebbie-ident\n" ..
    "# ident_sync_token = <segreto>\n" ..
    "# ident_sync_on_boot = off\n" ..
    "# ident_sync_skip_prompt = off\n" ..
    "# ident_exclude_chars = Sirio\n" ..
    "# auto_install_convert_to_userwindow = on  # installa convertToUserWindow se manca\n" ..
    "ident_sync_url = https://nebbie.wizmorgan.it/nebbie-ident\n" ..
    "ident_sync_token = \n" ..
    "ident_sync_on_boot = off\n" ..
    "ident_sync_skip_prompt = off\n" ..
    "ident_exclude_chars = Sirio\n" ..
    "ach_auto_refresh = on\n" ..
    "ach_sync = on\n" ..
    "# ach_page_size = 15        # max achievement per pagina in nach (5-50)\n" ..
    "ach_page_size = 15\n" ..
    "# ach_port = 4000           # raccogli achievement solo su questa porta (0 = tutte)\n" ..
    "ach_port = 4000\n" ..
    "# group_follow = on         # segui capo (Head of group) in portal/pool\n" ..
    "group_follow = on\n" ..
    "# sigilli_gt = on           # gt automatico su \"I sigilli cedono su ogni cumulo\"\n" ..
    "sigilli_gt = on\n" ..
    "# sigilli_gt_text = ...     # testo inviato con gt (nsigilli set ...)\n" ..
    "sigilli_gt_text = sigilli cedono!\n" ..
    "# font_size = 15            # font MiniConsole dashboard (nfont; non sync VPS)\n" ..
    "font_size = 15\n" ..
    "auto_install_convert_to_userwindow = on\n"
  )
  f:close()
end

function NebbieDash.parsePreferencesBool(v)
  v = (v or ""):lower():match("^%s*(.-)%s*$")
  return v == "on" or v == "yes" or v == "true" or v == "1"
end

function NebbieDash.loadPreferences()
  NebbieDash.migrateConfigFileIfNeeded("nebbie-dash-preferences.txt")
  NebbieDash.prefs = NebbieDash.prefs or {
    sidebar_mode = "dock",
    weapon_swap_delay = 0.5,
    sanity_neq_on_login = true,
    text_highlights = true,
    chat_window = true,
    gold_alert = true,
    dig_tool = "pic",
    dig_combat = "",
    dig_retry_sec = 24,
    ident_sync_url = "https://nebbie.wizmorgan.it/nebbie-ident",
    ident_sync_token = "",
    ident_sync_on_boot = false,
    ident_sync_skip_prompt = false,
    ident_exclude_chars = "Sirio",
    ach_auto_refresh = true,
    ach_sync = true,
    ach_page_size = 15,
    ach_port = 4000,
    group_follow = true,
    sigilli_gt = true,
    sigilli_gt_text = "sigilli cedono!",
    font_size = 15,
    auto_install_convert_to_userwindow = true,
  }
  local path = NebbieDash.preferencesPath()
  local fPrefs = io.open(path, "r")
  if fPrefs then
    for line in fPrefs:lines() do
      local key, val = line:match("^%s*([%w_]+)%s*=%s*(.+)%s*$")
      if key and val and not key:match("^#") then
        val = val:gsub("%s*#.*$", ""):match("^%s*(.-)%s*$")
        if key == "sidebar_mode" and (val == "float" or val == "dock") then
          NebbieDash.prefs.sidebar_mode = val
        elseif key == "weapon_swap_delay" then
          local n = tonumber(val)
          if n and n >= 0.1 and n <= 3 then NebbieDash.prefs.weapon_swap_delay = n end
        elseif key == "sanity_neq_on_login" then
          NebbieDash.prefs.sanity_neq_on_login = NebbieDash.parsePreferencesBool(val)
        elseif key == "text_highlights" then
          NebbieDash.prefs.text_highlights = NebbieDash.parsePreferencesBool(val)
        elseif key == "chat_window" then
          NebbieDash.prefs.chat_window = NebbieDash.parsePreferencesBool(val)
        elseif key == "gold_alert" then
          NebbieDash.prefs.gold_alert = NebbieDash.parsePreferencesBool(val)
        elseif key == "dig_tool" then
          NebbieDash.prefs.dig_tool = val
        elseif key == "dig_combat" then
          NebbieDash.prefs.dig_combat = val
        elseif key == "dig_retry_sec" then
          local n = tonumber(val)
          if n and n >= 5 and n <= 120 then NebbieDash.prefs.dig_retry_sec = n end
        elseif key == "ident_sync_url" then
          NebbieDash.prefs.ident_sync_url = val:gsub("/+$", "")
        elseif key == "ident_sync_token" then
          NebbieDash.prefs.ident_sync_token = val
        elseif key == "ident_sync_on_boot" then
          NebbieDash.prefs.ident_sync_on_boot = NebbieDash.parsePreferencesBool(val)
        elseif key == "ident_sync_skip_prompt" then
          NebbieDash.prefs.ident_sync_skip_prompt = NebbieDash.parsePreferencesBool(val)
        elseif key == "ident_exclude_chars" then
          NebbieDash.prefs.ident_exclude_chars = val
        elseif key == "ach_auto_refresh" then
          NebbieDash.prefs.ach_auto_refresh = NebbieDash.parsePreferencesBool(val)
        elseif key == "ach_sync" then
          NebbieDash.prefs.ach_sync = NebbieDash.parsePreferencesBool(val)
          elseif key == "ach_page_size" then
            local n = tonumber(val)
            if n and n >= 5 and n <= 50 then NebbieDash.prefs.ach_page_size = math.floor(n) end
          elseif key == "ach_port" then
            local n = tonumber(val)
            -- 0 = qualsiasi porta; altrimenti 1-65535.
            if n and n >= 0 and n <= 65535 then NebbieDash.prefs.ach_port = math.floor(n) end
          elseif key == "group_follow" then
            NebbieDash.prefs.group_follow = NebbieDash.parsePreferencesBool(val)
          elseif key == "sigilli_gt" then
            NebbieDash.prefs.sigilli_gt = NebbieDash.parsePreferencesBool(val)  -- pragma: allowlist secret
          elseif key == "sigilli_gt_text" then
            NebbieDash.prefs.sigilli_gt_text = val  -- pragma: allowlist secret
          elseif key == "font_size" then
            local n = tonumber(val)
            if n and n >= 6 and n <= 24 then NebbieDash.prefs.font_size = math.floor(n) end
          elseif key == "auto_install_convert_to_userwindow" then
            NebbieDash.prefs.auto_install_convert_to_userwindow = NebbieDash.parsePreferencesBool(val)
          end
      end
    end
    fPrefs:close()
  end
  NebbieDash.sidebarMode = NebbieDash.prefs.sidebar_mode
  NebbieDash.weaponSwapDelay = NebbieDash.prefs.weapon_swap_delay or NebbieDash.weaponSwapDelay
  NebbieDash.textHighlights = NebbieDash.prefs.text_highlights ~= false
  NebbieDash.chatEnabled = NebbieDash.prefs.chat_window ~= false
  NebbieDash.goldAlert = NebbieDash.prefs.gold_alert ~= false
  if not NebbieDash.prefs.ident_sync_url or NebbieDash.prefs.ident_sync_url == "" then
    NebbieDash.prefs.ident_sync_url = "https://nebbie.wizmorgan.it/nebbie-ident"
  end
  if NebbieDash.prefs.ident_exclude_chars == nil or NebbieDash.prefs.ident_exclude_chars == "" then
    NebbieDash.prefs.ident_exclude_chars = "Sirio"
  end
  if NebbieDash.prefs.ach_auto_refresh == nil then
    NebbieDash.prefs.ach_auto_refresh = true
  end
  if NebbieDash.prefs.ach_sync == nil then
    NebbieDash.prefs.ach_sync = true
  end
  if NebbieDash.prefs.auto_install_convert_to_userwindow == nil then
    NebbieDash.prefs.auto_install_convert_to_userwindow = true
  end
  -- Migrazione one-shot da nebbie-dash-ui.lua (1.16.37) se prefs non ha font_size.
  if NebbieDash.prefs.font_size == nil then
    local legacy = NebbieDash.uiState and tonumber(NebbieDash.uiState.fontSize)
    if legacy and legacy >= 6 and legacy <= 24 then
      NebbieDash.prefs.font_size = math.floor(legacy)
    else
      NebbieDash.prefs.font_size = 15
    end
  end
  local fs = tonumber(NebbieDash.prefs.font_size) or 15
  if fs < 6 then fs = 6 end
  if fs > 24 then fs = 24 end
  NebbieDash.prefs.font_size = math.floor(fs)
  NebbieDash.fontSize = NebbieDash.prefs.font_size
  -- nach: righe per pagina (prefs ach_page_size; default 15).
  local aps = tonumber(NebbieDash.prefs.ach_page_size) or 15
  if aps < 5 then aps = 5 end
  if aps > 50 then aps = 50 end
  NebbieDash.prefs.ach_page_size = math.floor(aps)
  NebbieDash.ACH_PAGE_SIZE = NebbieDash.prefs.ach_page_size
  -- nach: solo porta di produzione (default 4000; 0 = qualsiasi).
  local aport = tonumber(NebbieDash.prefs.ach_port)
  if aport == nil then aport = 4000 end
  if aport < 0 then aport = 0 end
  if aport > 65535 then aport = 65535 end
  NebbieDash.prefs.ach_port = math.floor(aport)
  if NebbieDash.prefs.group_follow == nil then
    NebbieDash.prefs.group_follow = true
  end
  NebbieDash.groupFollow = NebbieDash.prefs.group_follow ~= false
  if NebbieDash.prefs.sigilli_gt == nil then  -- pragma: allowlist secret
    NebbieDash.prefs.sigilli_gt = true  -- pragma: allowlist secret
  end
  NebbieDash.sigilliGt = NebbieDash.prefs.sigilli_gt ~= false  -- pragma: allowlist secret
  if NebbieDash.prefs.sigilli_gt_text == nil or NebbieDash.prefs.sigilli_gt_text == "" then  -- pragma: allowlist secret
    NebbieDash.prefs.sigilli_gt_text = "sigilli cedono!"  -- pragma: allowlist secret
  end
  NebbieDash.sigilliGtText = tostring(NebbieDash.prefs.sigilli_gt_text)  -- pragma: allowlist secret
end

function NebbieDash.savePreferencesFile()
  NebbieDash.ensureConfigDir()
  local path = NebbieDash.preferencesPath()
  local f = io.open(path, "w")
  if not f then return end
  local fontSize = tonumber(NebbieDash.fontSize)
    or tonumber(NebbieDash.prefs and NebbieDash.prefs.font_size)
    or 15
  local achPage = tonumber(NebbieDash.prefs and NebbieDash.prefs.ach_page_size)
    or tonumber(NebbieDash.ACH_PAGE_SIZE)
    or 15
  if achPage < 5 then achPage = 5 end
  if achPage > 50 then achPage = 50 end
  local achPort = tonumber(NebbieDash.prefs and NebbieDash.prefs.ach_port)
  if achPort == nil then achPort = 4000 end
  if achPort < 0 then achPort = 0 end
  if achPort > 65535 then achPort = 65535 end
  f:write(
    "# NebbieDash — preferenze (npreferencesreload)\n" ..
    "sidebar_mode = " .. tostring(NebbieDash.sidebarMode or NebbieDash.prefs.sidebar_mode or "float") .. "\n" ..
    "weapon_swap_delay = " .. tostring(NebbieDash.weaponSwapDelay or 0.5) .. "\n" ..
    "sanity_neq_on_login = " .. ((NebbieDash.prefs and NebbieDash.prefs.sanity_neq_on_login) and "on" or "off") .. "\n" ..
    "text_highlights = " .. ((NebbieDash.prefs and NebbieDash.prefs.text_highlights ~= false) and "on" or "off") .. "\n" ..
    "chat_window = " .. ((NebbieDash.chatEnabled ~= false) and "on" or "off") .. "\n" ..
    "gold_alert = " .. ((NebbieDash.goldAlert ~= false) and "on" or "off") .. "\n" ..
    "dig_tool = " .. tostring((NebbieDash.prefs and NebbieDash.prefs.dig_tool) or "pic") .. "\n" ..
    "dig_combat = " .. tostring((NebbieDash.prefs and NebbieDash.prefs.dig_combat) or "") .. "\n" ..
    "dig_retry_sec = " .. tostring((NebbieDash.prefs and NebbieDash.prefs.dig_retry_sec) or 24) .. "\n" ..
    "ident_sync_url = " .. tostring((NebbieDash.prefs and NebbieDash.prefs.ident_sync_url) or "https://nebbie.wizmorgan.it/nebbie-ident") .. "\n" ..
    "ident_sync_token = " .. tostring((NebbieDash.prefs and NebbieDash.prefs.ident_sync_token) or "") .. "\n" ..
    "ident_sync_on_boot = " .. ((NebbieDash.prefs and NebbieDash.prefs.ident_sync_on_boot) and "on" or "off") .. "\n" ..
    "ident_sync_skip_prompt = " .. ((NebbieDash.prefs and NebbieDash.prefs.ident_sync_skip_prompt) and "on" or "off") .. "\n" ..
    "ident_exclude_chars = " .. tostring((NebbieDash.prefs and NebbieDash.prefs.ident_exclude_chars) or "Sirio") .. "\n" ..
    "ach_auto_refresh = " .. ((NebbieDash.prefs and NebbieDash.prefs.ach_auto_refresh ~= false) and "on" or "off") .. "\n" ..
    "ach_sync = " .. ((NebbieDash.prefs and NebbieDash.prefs.ach_sync ~= false) and "on" or "off") .. "\n" ..
    "ach_page_size = " .. tostring(math.floor(achPage)) .. "\n" ..
    "ach_port = " .. tostring(math.floor(achPort)) .. "\n" ..
    "group_follow = " .. ((NebbieDash.groupFollow ~= false) and "on" or "off") .. "\n" ..
    "sigilli_gt = " .. ((NebbieDash.sigilliGt ~= false) and "on" or "off") .. "\n" ..  -- pragma: allowlist secret
    "sigilli_gt_text = " .. tostring(
      (NebbieDash.sigilliGtText and NebbieDash.sigilliGtText ~= "" and NebbieDash.sigilliGtText)  -- pragma: allowlist secret
        or (NebbieDash.prefs and NebbieDash.prefs.sigilli_gt_text)  -- pragma: allowlist secret
        or "sigilli cedono!") .. "\n" ..
    "font_size = " .. tostring(math.floor(fontSize)) .. "\n" ..
    "auto_install_convert_to_userwindow = " ..
      ((NebbieDash.prefs and NebbieDash.prefs.auto_install_convert_to_userwindow ~= false) and "on" or "off") .. "\n"
  )
  f:close()
end

function NebbieDash.legacyNebbieDashHomePath(filename)
  local home = os.getenv("HOME") or os.getenv("USERPROFILE")
  if not home or home == "" then return nil end
  return NebbieDash.normalizePathSlashes(home) .. "/NebbieDash/" .. filename
end

function NebbieDash.configPath(filename)
  return NebbieDash.configRoot() .. "/" .. filename
end

function NebbieDash.legacyProfilePath(filename)
  return NebbieDash.mudletProfileHome() .. "/" .. filename
end

function NebbieDash.migrateConfigFileIfNeeded(filename)
  if type(io.exists) ~= "function" then return end
  NebbieDash.ensureConfigDir()
  local newPath = NebbieDash.configPath(filename)
  if io.exists(newPath) then return end
  local tryPaths = {
    NebbieDash.legacyProfilePath(filename),
    NebbieDash.legacyNebbieDashHomePath(filename),
  }
  for _, oldPath in ipairs(tryPaths) do
    if oldPath and io.exists(oldPath) then
      local rf = io.open(oldPath, "rb")
      if rf then
        local content = rf:read("*a")
        rf:close()
        local wf = io.open(newPath, "wb")
        if wf then
          wf:write(content or "")
          wf:close()
          cecho("<yellow>[NebbieDash] Copiato in ndashboard: <white>" .. newPath .. "\n")
        end
      end
      return
    end
  end
end

function NebbieDash.storePath()
  return NebbieDash.configPath("nebbie-complete-dashboard-package-chars.lua")
end

function NebbieDash.loadStore()
  NebbieDash.chars = NebbieDash.chars or {}
  NebbieDash.migrateConfigFileIfNeeded("nebbie-complete-dashboard-package-chars.lua")
  local path = NebbieDash.storePath()
  if type(io.exists) == "function" and io.exists(path) then
    pcall(function() table.load(path, NebbieDash.chars) end)
  end
  NebbieDash.migrateStore()
end

-- Versioni precedenti salvavano data.eq[slot] come stringa (solo item, niente
-- posizione). Converte al volo il formato vecchio { [slot] = "testo" } nel
-- nuovo { [slot] = { location = ..., item = ... } } senza perdere dati salvati
-- su disco da installazioni precedenti del package.
function NebbieDash.migrateStore()
  for _, data in pairs(NebbieDash.chars or {}) do
    if type(data.eq) == "table" then
      for slot, entry in pairs(data.eq) do
        if type(entry) == "string" then
          data.eq[slot] = { location = NebbieDash.EQ_SLOTS[slot] or "?", item = entry }
        end
      end
    end
    -- Versioni precedenti (< 1.7.0) salvavano solo data.spells (lista delle
    -- spell attive all'ultima sincronizzazione, sostituita ad ogni attrib).
    -- Costruisce da questa il nuovo elenco cumulativo/persistente
    -- (knownSpellOrder) e lo stato attivo separato (activeSpells), senza
    -- perdere le spell gia' note da installazioni precedenti.
    if type(data.spells) == "table" and not data.knownSpellOrder then
      data.knownSpellOrder = {}
      data.activeSpells = {}
      for _, s in ipairs(data.spells) do
        if s.name then
          table.insert(data.knownSpellOrder, s.name)
          data.activeSpells[s.name] = s.ticks
        end
      end
    end
    if type(data.weapons) ~= "table" then
      data.weapons = {}
    end
  end
end

function NebbieDash.saveStore()
  if not NebbieDash.persistEnabled then return end
  pcall(function() table.save(NebbieDash.storePath(), NebbieDash.chars) end)
end

function NebbieDash.uiStorePath()
  return NebbieDash.configPath("nebbie-dash-ui.lua")
end

function NebbieDash.loadUiStore()
  NebbieDash.migrateConfigFileIfNeeded("nebbie-dash-ui.lua")
  NebbieDash.uiState = NebbieDash.uiState or { speedwalkSectionCollapsed = {} }
  local path = NebbieDash.uiStorePath()
  if type(io.exists) == "function" and io.exists(path) then
    pcall(function() table.load(path, NebbieDash.uiState) end)
  end
  NebbieDash.uiState.speedwalkSectionCollapsed = NebbieDash.uiState.speedwalkSectionCollapsed or {}
  local gr = NebbieDash.uiState.guiRatios
  if type(gr) == "table" and type(gr.equip) == "number" then
    NebbieDash.guiRatios = NebbieDash.guiRatios or {}
    NebbieDash.guiRatios.equip = math.max(0.1, math.min(0.9, gr.equip))
    NebbieDash.guiRatios.manualEquip = gr.manualEquip == true
  end
  if NebbieDash.uiState.showClanSlot == true then
    NebbieDash.showClanSlot = true
  end
  -- Larghezza colonna Equip (drag bordo / nwidth) — resta in ui.lua (per-macchina).
  local ew = tonumber(NebbieDash.uiState.equipWidth)
  if ew and ew >= 150 and ew <= 900 then
    NebbieDash.guiWidthEquip = math.floor(ew)
  end
  if NebbieDash.uiState.autoWidthEquip == false then
    NebbieDash.autoWidthEquip = false
    NebbieDash.autoWidthRight = false
  elseif NebbieDash.uiState.autoWidthEquip == true then
    NebbieDash.autoWidthEquip = true
    NebbieDash.autoWidthRight = true
  end
  -- font_size vive in nebbie-dash-preferences.txt (caricato dopo).
end

function NebbieDash.persistGuiRatios()
  NebbieDash.uiState = NebbieDash.uiState or {}
  NebbieDash.uiState.guiRatios = {
    equip = NebbieDash.guiRatios and NebbieDash.guiRatios.equip,
    manualEquip = NebbieDash.guiRatios and NebbieDash.guiRatios.manualEquip,
  }
  NebbieDash.saveUiStore()
end

-- Salva larghezza Equip e flag auto (drag bordo destro / nwidth).
function NebbieDash.persistEquipWidth()
  NebbieDash.uiState = NebbieDash.uiState or {}
  local w = tonumber(NebbieDash.guiWidthEquip)
  if w and w >= 150 and w <= 900 then
    NebbieDash.uiState.equipWidth = math.floor(w)
  end
  NebbieDash.uiState.autoWidthEquip = NebbieDash.autoWidthEquip ~= false
  NebbieDash.saveUiStore()
end

function NebbieDash.persistFontSize()
  NebbieDash.prefs = NebbieDash.prefs or {}
  NebbieDash.prefs.font_size = NebbieDash.fontSize
  if type(NebbieDash.savePreferencesFile) == "function" then
    pcall(NebbieDash.savePreferencesFile)
  end
end

-- Font delle MiniConsole NebbieDash (indipendente dal font del main Mudlet).
function NebbieDash.applyFontSizeToAllWindows(size)
  size = tonumber(size) or NebbieDash.fontSize or 15
  NebbieDash.fontSize = size
  NebbieDash.prefs = NebbieDash.prefs or {}
  NebbieDash.prefs.font_size = size
  local names = {}
  for _, win in ipairs(NebbieDash.GUI_WINDOWS or {}) do
    names[#names + 1] = win
  end
  for _, win in ipairs({
    "NebbieDashChat",
    "NebbieDashAch",
    "NebbieDashHelpWin",
    "NebbieDashSwUi",
  }) do
    names[#names + 1] = win
  end
  if NebbieDash.IDENT_UI_CONSOLE then
    names[#names + 1] = NebbieDash.IDENT_UI_CONSOLE
  end
  if type(setMiniConsoleFontSize) == "function" then
    for _, win in ipairs(names) do
      pcall(setMiniConsoleFontSize, win, size)
    end
  end
  -- Geyser MiniConsole API (alcune finestre floating)
  local geyserTargets = {
    NebbieDash._chatGeyser,
    NebbieDash._ach and NebbieDash._ach.console,
  }
  for _, g in ipairs(geyserTargets) do
    if g and type(g.setFontSize) == "function" then
      pcall(function() g:setFontSize(size) end)
    end
  end
end

function NebbieDash.saveUiStore()
  if not NebbieDash.persistEnabled then return end
  pcall(function() table.save(NebbieDash.uiStorePath(), NebbieDash.uiState or {}) end)
end

function NebbieDash.isSpeedwalkSectionCollapsed(sectionKey)
  local t = (NebbieDash.uiState and NebbieDash.uiState.speedwalkSectionCollapsed) or {}
  return t[sectionKey] == true
end

function NebbieDash.toggleSpeedwalkSection(itemIndex)
  local item = (NebbieDash.speedwalkItems or {})[itemIndex]
  if not item or item.kind ~= "section" then return end
  NebbieDash.uiState = NebbieDash.uiState or { speedwalkSectionCollapsed = {} }
  NebbieDash.uiState.speedwalkSectionCollapsed[item.key] =
    not NebbieDash.isSpeedwalkSectionCollapsed(item.key)
  NebbieDash.saveUiStore()
  NebbieDash.refreshSpeedwalkPanel()
  if NebbieDash._swUiCreated and not NebbieDash._swUiHidden then
    NebbieDash.refreshSwUi()
  end
end

function NebbieDash.getCharData(name)
  NebbieDash.chars = NebbieDash.chars or {}
  if not NebbieDash.chars[name] then
    NebbieDash.chars[name] = { eq = {}, knownSpellOrder = {}, activeSpells = {}, weapons = {}, lastSeen = nil }
  end
  return NebbieDash.chars[name]
end

-- ---------------------------------------------------------------------------
-- Rilevamento personaggio attivo (D1-A + D1-C + D1-B override manuale)
-- ---------------------------------------------------------------------------
function NebbieDash.setCurrentCharacter(name, manual)
  if not name or name == "" then return end
  if NebbieDash.currentChar == name then
    NebbieDash.getCharData(name).lastSeen = os.time()
    return
  end
  NebbieDash.currentChar = name
  NebbieDash.resetGoldAlertBaseline(nil)
  local data = NebbieDash.getCharData(name)
  data.lastSeen = os.time()
  -- Ogni volta che si (ri)diventa questo personaggio, le spell "conosciute"
  -- tornano tutte rosse (non confermate) finche' non si rilancia `attrib`:
  -- richiesto esplicitamente dall'utente, per non fidarsi di uno stato
  -- attivo potenzialmente vecchio dopo un cambio di personaggio (le durate
  -- residue mostrate prima non erano un conto alla rovescia in tempo
  -- reale, quindi diventerebbero presto inattendibili).
  data.activeSpells = {}
  NebbieDash.saveStore()
  NebbieDash.refreshDashboard()
  if type(raiseEvent) == "function" then
    pcall(raiseEvent, "nebbieDashCharacterChanged", name, manual and true or false)
  end
  if type(NebbieDash.achOnCharacterChanged) == "function" then
    NebbieDash.achOnCharacterChanged(name)
  end
  if not manual then
    tempTimer(1.2, function()
      NebbieDash.maybeSanityResyncEq(name)
    end)
  end
  cecho("<cyan>[NebbieDash] Personaggio attivo: <yellow>" .. name .. "\n")
end

function NebbieDash.onInstallPackageEvent(event, packageName)
  if packageName and packageName ~= NebbieDash.package then return end
  NebbieDash._mainLoaded = false
  NebbieDash._lastBootTime = nil
  tempTimer(0, function()
    if type(NebbieDash.boot) == "function" then NebbieDash.boot() end
    tempTimer(0.2, function() NebbieDash.printPackageVersionHint() end)
  end)
end

function NebbieDash.onUninstallPackageEvent(event, packageName)
  if packageName and packageName ~= NebbieDash.package then return end
  NebbieDash._mainLoaded = false
  if type(NebbieDash.teardownTriggers) == "function" then NebbieDash.teardownTriggers() end
end

function NebbieDash.onConnectionEvent()
  -- Reset difensivo: alla (ri)connessione non sappiamo ancora con certezza chi sia
  -- collegato finche' non arriva un prompt valido (D1-C, MUDLET-WIKI-NOTES.md §5-6).
  -- IMPORTANTE (bug segnalato dall'utente): prima di questo fix, `currentChar`
  -- restava impostato al PERSONAGGIO PRECEDENTE finche' non arrivava un nuovo
  -- prompt — e un prompt arriva solo DOPO che invii un comando al gioco. Se
  -- lanciavi uno spell su te stesso (o cliccavi qualcosa nel pannello) subito
  -- dopo esserti riconnesso con un personaggio diverso, ma PRIMA di inviare
  -- un qualsiasi altro comando, il bersaglio/i dati usati erano ancora quelli
  -- del vecchio personaggio, senza alcun avviso. Ora invece il pannello
  -- mostra chiaramente "nessun personaggio rilevato" finche' non arriva un
  -- prompt fresco, cosi' non si rischia piu' di agire sul personaggio
  -- sbagliato senza accorgersene.
  NebbieDash.currentChar = nil
  NebbieDash.resetGoldAlertBaseline(nil)
  NebbieDash._awaitingPromptAfterConnect = true
  NebbieDash._sanityNeqForChar = {}
  if NebbieDash._ach then
    NebbieDash._ach.autoDone = {}
  end
  NebbieDash.refreshDashboard()
  -- Avviso update: al connect (throttled 6h); reminder se gia' noto che sei indietro.
  tempTimer(2.5, function()
    if type(NebbieDash.scheduleRemotePackageUpdateCheck) == "function" then
      NebbieDash.scheduleRemotePackageUpdateCheck({ quietOk = true })
    end
  end)
end

-- ---------------------------------------------------------------------------
-- Parsing prompt (D2-0) — pattern Lua, NON quelli del codice legacy (bug noto:
-- il codice legacy richiede "H:%d+" senza spazio e "X:" maiuscolo; il prompt
-- reale ha "H: %d+" con spazio e "x:" minuscolo — vedi Q&A.md Round 3).
-- ---------------------------------------------------------------------------
-- Numeri del prompt con separatori migliaia IT/EN: "20.473.670" / "20,473,670"
-- (osservato su prompt reale NomiyaMaki: G:20.473.670 e x:-67.358.500).
function NebbieDash.parseGroupedInt(raw)
  if raw == nil then return nil end
  raw = tostring(raw):match("^%s*(.-)%s*$") or ""
  if raw == "" then return nil end
  local sign = ""
  if raw:sub(1, 1) == "-" then
    sign = "-"
    raw = raw:sub(2)
  elseif raw:sub(1, 1) == "+" then
    raw = raw:sub(2)
  end
  -- Solo cifre + separatori; rifiuta altro (evita di mangiare pezzi di prompt).
  if not raw:match("^[%d%.,]+$") then return nil end
  local digits = raw:gsub("[%.,]", "")
  if digits == "" then return nil end
  return tonumber(sign .. digits)
end

function NebbieDash.parsePromptLine(text)
  if not text or text == "" then return nil end
  -- xfield: accettare punti/virgole migliaia (altrimenti x:-67.358.500 → -67).
  local name, hp, hpmax, mana, manamax, move, movemax, xfieldRaw =
    text:match("^(%S+)%s+H:%s*(%d+)/(%d+)%s+M:%s*(%d+)/(%d+)%s+V:%s*(%d+)/(%d+)%s+[Xx]:%s*(%-?[%d%.,]+)")
  if not name then return nil end
  -- Spazio dopo G: opzionale; migliaia con . o , (G:20.473.670).
  local goldRaw = text:match("[Gg]:%s*(%-?[%d%.,]+)")
  local codes = text:match("%[%[([^%]]*)%]%]")
  return {
    name = name,
    hp = tonumber(hp), hpmax = tonumber(hpmax),
    mana = tonumber(mana), manamax = tonumber(manamax),
    move = tonumber(move), movemax = tonumber(movemax),
    xfield = NebbieDash.parseGroupedInt(xfieldRaw),
    gold = NebbieDash.parseGroupedInt(goldRaw),
    codes = codes,
  }
end

-- Prompt immortale/builder (es. Sirio). Formati reali (comm.cpp / prompt #):
--   "Sirio R1000 [On//60]>>"   default Dio  (%N R%R [%iI/%iN/%iS]>>)
--   "Sirio R1000>>"            nome + room senza flag
--   "R1000 [On//60]>>"         prompt #41 (senza nome)
--   "R1000>>"                  prompt #40 (senza nome)
-- Il trigger " M:" non matcha mai questi formati.
-- NOTA: tempRegexTrigger usa PCRE, NON pattern Lua (%s/%d).
function NebbieDash.parseImmortalPromptLine(text)
  if not text or text == "" then return nil end
  text = NebbieDash.stripColors(text):match("^%s*(.-)%s*$") or ""
  local function okName(n)
    return type(n) == "string" and n:match("^[%a][%w_%-]*$") ~= nil
  end
  -- Nome + Rroom + [flags]>>
  local name, room = text:match("^(%S+)%s+R(%d+)%s+%[[^%]]*%]%s*>>%s*$")
  if okName(name) then
    return { name = name, immortal = true, room = tonumber(room) }
  end
  -- Nome + Rroom>> (senza brackets)
  name, room = text:match("^(%S+)%s+R(%d+)%s*>>%s*$")
  if okName(name) then
    return { name = name, immortal = true, room = tonumber(room) }
  end
  -- Solo Rroom [flags]>>  o  Rroom>>  (prompt 40/41): nome da GMCP / currentChar
  room = text:match("^R(%d+)%s+%[[^%]]*%]%s*>>%s*$")
    or text:match("^R(%d+)%s*>>%s*$")
  if room then
    local fromGmcp = NebbieDash.readGmcpCharBaseName and NebbieDash.readGmcpCharBaseName()
    local who = fromGmcp or NebbieDash.currentChar
    if okName(who) then
      return { name = who, immortal = true, room = tonumber(room), namelessPrompt = true }
    end
    return { name = nil, immortal = true, room = tonumber(room), namelessPrompt = true }
  end
  return nil
end

function NebbieDash.isAnyPromptLine(text)
  return NebbieDash.parsePromptLine(text) or NebbieDash.parseImmortalPromptLine(text)
      or (text and NebbieDash.stripColors(text):match("^%s*>>%s*$")
        and { name = NebbieDash.currentChar or "?" })
end

function NebbieDash.onPromptLine()
  local text = line
  if (not text or text == "") and type(getCurrentLine) == "function" then
    text = getCurrentLine()
  end
  text = NebbieDash.stripColors(text or ""):match("^%s*(.-)%s*$") or ""
  local parsed = NebbieDash.parsePromptLine(text)
  if not parsed then
    parsed = NebbieDash.parseImmortalPromptLine(text)
  end
  if not parsed then return end
  if not parsed.name or parsed.name == "" then
    local fromGmcp = NebbieDash.readGmcpCharBaseName and NebbieDash.readGmcpCharBaseName()
    if fromGmcp and fromGmcp ~= "" then
      parsed.name = fromGmcp
    end
  end
  if not parsed.name or parsed.name == "" then return end
  NebbieDash.stats = parsed
  NebbieDash.setCurrentCharacter(parsed.name, false)
  NebbieDash._awaitingPromptAfterConnect = false
  if parsed.gold ~= nil then
    NebbieDash._goldSeenVia = "prompt"
    NebbieDash.checkGoldAlertFromPrompt(parsed.gold)
  end
  NebbieDash.updateVitalsDisplay()
  NebbieDash.enforceTriggerHygiene()
  if NebbieDash._batch and NebbieDash._batch.active and NebbieDash._batch.awaitingOutput then
    NebbieDash.onBatchPrompt(text)
  end
  if type(NebbieDash.achOnPrompt) == "function" then
    NebbieDash.achOnPrompt()
  end
end

-- ---------------------------------------------------------------------------
-- Capture "eq" (D2-C / D2-0) — state machine attivata/disattivata con
-- enableTrigger()/disableTrigger() invece di un trigger multiline con margine
-- fisso, per gestire un numero variabile di righe (incluso il word-wrap, M6).
-- ---------------------------------------------------------------------------
-- Timeout di sicurezza (secondi) per chiudere una cattura eq/attrib rimasta
-- "aperta" (nessuna riga vuota/prompt riconosciuta dopo l'ultima riga utile:
-- puo' succedere se il formato reale del blocco di gioco ha una variante non
-- prevista). Senza questo timeout una cattura bloccata resterebbe attiva per
-- sempre e i dati non verrebbero MAI aggiornati anche rilanciando eq/attrib
-- (bug segnalato: "gli spell rimangono rossi anche dopo attrib").
NebbieDash.captureTimeoutSec = 4

-- Watchdog "a inattivita'": ad ogni riga rilevante (vedi onEqCaptureLine)
-- cap.activity viene incrementato; se allo scadere del timeout non e'
-- cambiato da quando e' stato programmato, la cattura viene chiusa. Se
-- invece sono arrivate altre righe nel frattempo, si riprogramma un altro
-- giro: cosi' una risposta lenta del gioco non taglia la cattura a meta',
-- ma una cattura davvero bloccata si chiude comunque entro pochi secondi
-- dall'ultima riga ricevuta.
function NebbieDash.armEqWatchdog(gen)
  tempTimer(NebbieDash.captureTimeoutSec, function()
    local cap = NebbieDash._eqCapture
    if not cap or NebbieDash._eqCaptureGen ~= gen then return end
    if cap.activity ~= cap.watchedActivity then
      cap.watchedActivity = cap.activity
      NebbieDash.armEqWatchdog(gen)
    else
      NebbieDash.finishEqCapture()
    end
  end)
end

function NebbieDash.startEqCapture()
  NebbieDash._eqCaptureGen = (NebbieDash._eqCaptureGen or 0) + 1
  local gen = NebbieDash._eqCaptureGen
  NebbieDash._eqCapture = { slots = {}, lastSlot = nil, activity = 0, watchedActivity = 0 }
  NebbieDash._eqCaptureStartedAt = os.time()
  if NebbieDash._eqLineTrig then
    pcall(enableTrigger, NebbieDash._eqLineTrig)
  end
  NebbieDash.armEqWatchdog(gen)
end

function NebbieDash.finishEqCapture()
  local cap = NebbieDash._eqCapture
  NebbieDash._eqCapture = nil
  NebbieDash._eqCaptureStartedAt = nil
  if NebbieDash._eqLineTrig then
    pcall(disableTrigger, NebbieDash._eqLineTrig)
  end
  if not cap then return end
  local slotCount = NebbieDash.countSlots(cap.slots)
  local name = NebbieDash.currentChar
  if not name then return end
  local data = NebbieDash.getCharData(name)
  if slotCount == 0 then
    cecho("<orange>[NebbieDash] Cattura eq incompleta (0 slot) — equip non modificato. Riprova <yellow>neq<orange>.\n")
    return
  end
  NebbieDash.syncClanSlotFromCapturedEq(cap.slots)
  data.eq = cap.slots
  data.eqUpdated = os.time()
  NebbieDash.refreshHungerBackKeywordFromEq(data, true)
  NebbieDash.saveStore()
  local wearLearned = NebbieDash.syncIdentWearSlotsFromEqSlots(cap.slots)
  NebbieDash.refreshDashboard()
  cecho("<green>[NebbieDash] " .. NebbieDash.formatEquipCaptureSummary(data, slotCount) .. "\n")
  if wearLearned and wearLearned > 0 then
    cecho("<grey>[NebbieDash] Ident: aggiornati <white>" .. tostring(wearLearned)
      .. "<grey> slot da eq.\n")
  end
end

function NebbieDash.countSlots(slots)
  local n = 0
  for _ in pairs(slots or {}) do n = n + 1 end
  return n
end

function NebbieDash.canonicalEquipPositionCount()
  local n = #NebbieDash.EQ_SLOT_ORDER
  if NebbieDash.showClanSlot then n = n + 1 end
  return n
end

function NebbieDash.countOccupiedEquipRows(data)
  local occupied, empty = 0, 0
  for _, row in ipairs(NebbieDash.buildEquipRows(data)) do
    if row.empty then empty = empty + 1 else occupied = occupied + 1 end
  end
  return occupied, empty
end

function NebbieDash.syncClanSlotFromCapturedEq(slots)
  for _, entry in pairs(slots or {}) do
    local loc = (entry and entry.location or ""):lower():match("^%s*(.-)%s*$")
    if loc == NebbieDash.EQ_SLOT_CLAN:lower() then
      if not NebbieDash.showClanSlot then
        NebbieDash.showClanSlot = true
        NebbieDash.uiState = NebbieDash.uiState or {}
        NebbieDash.uiState.showClanSlot = true
        NebbieDash.saveUiStore()
        cecho("<grey>[NebbieDash] Rilevato <white>simbolo del clan<grey> in eq — slot clan attivato (nclanslot off per nasconderlo).\n")
      end
      return
    end
  end
end

function NebbieDash.formatEquipCaptureSummary(data, linesFromGame)
  local occupied, empty = NebbieDash.countOccupiedEquipRows(data)
  local positions = NebbieDash.canonicalEquipPositionCount()
  local msg = string.format(
    "Equip aggiornato: %d occupati, %d vuoti su %d posizioni",
    occupied, empty, positions)
  if linesFromGame and linesFromGame ~= occupied then
    msg = msg .. string.format(" (%d righe numerate in eq)", linesFromGame)
  end
  if empty > 0 then
    local names = {}
    for _, row in ipairs(NebbieDash.buildEquipRows(data)) do
      if row.empty then table.insert(names, row.location) end
    end
    if #names <= 3 then
      msg = msg .. " — vuoto: " .. table.concat(names, ", ")
    end
  end
  return msg
end

-- Trigger "sempre presente" ma disabilitato salvo durante la cattura: costo
-- nullo sulle righe normali di gioco (i trigger disabilitati non vengono
-- valutati — vedi MUDLET-WIKI-NOTES.md §1, principio di shielding/locking).
function NebbieDash.onEqCaptureLine()
  local cap = NebbieDash._eqCapture
  if not cap then return end
  cap.activity = cap.activity + 1
  local text = line
  if (not text or text == "") and type(getCurrentLine) == "function" then
    text = getCurrentLine()
  end
  text = text or ""

  if NebbieDash.parsePromptLine(text) or text:match("^>>%s*$") then
    if NebbieDash.countSlots(cap.slots) > 0 then
      NebbieDash.finishEqCapture()
    end
    return
  end

  -- La posizione (es. "ai piedi") viene letta dalla riga stessa, MAI da una
  -- tabella statica: il numero di slot da solo non e' un identificatore
  -- affidabile della posizione sul corpo (varia in base a cosa il PG ha
  -- effettivamente indosso in quel momento) — bug osservato: con la vecchia
  -- tabella statica EQ_SLOTS uno slot "spostato" faceva comparire l'oggetto
  -- sotto l'etichetta sbagliata (es. stivali mostrati come "ai piedi" quando
  -- invece occupavano un altro indice, lasciando "davanti agli occhi" vuoto).
  local slot, location, item = text:match("^%[%s*(%d+)%]%s+<([^>]+)>%s*(.+)$")
  if slot then
    slot = tonumber(slot)
    cap.slots[slot] = { location = location:match("^%s*(.-)%s*$"), item = item:match("^%s*(.-)%s*$") }
    cap.lastSlot = slot
    return
  end

  if text:match("^%s*$") then
    if NebbieDash.countSlots(cap.slots) > 0 then
      NebbieDash.finishEqCapture()
    end
    return
  end

  -- Riga di continuazione (word-wrap, M6): concatenata all'ultimo slot letto.
  if cap.lastSlot and cap.slots[cap.lastSlot] then
    local entry = cap.slots[cap.lastSlot]
    entry.item = entry.item .. " " .. text:match("^%s*(.-)%s*$")
  end
end

-- ---------------------------------------------------------------------------
-- Capture "attrib" (Spell attivi) — stessa tecnica enable/disable di sopra.
-- Formato base confermato da esempio utente: "Spell : 'nome' - N"
-- (AGENT-PROMPT-ANALISI-ZERO.txt righe 77-82). Formato completo del blocco
-- (es. eventuali sezioni debuff) NON ancora confermato — vedi REQUIREMENTS.md
-- M5, aperto/non bloccante per la release 1.
-- ---------------------------------------------------------------------------
-- Stesso watchdog "a inattivita'" usato per la cattura eq — vedi
-- armEqWatchdog() per la spiegazione. Necessario anche qui: e' la causa piu'
-- probabile del bug "gli spell rimangono rossi anche dopo attrib" se il
-- formato reale del blocco finale (riga vuota/prompt) ha una variante non
-- prevista dal parser (formato non ancora confermato al 100%, vedi
-- REQUIREMENTS.md M5): senza watchdog la cattura resterebbe aperta per
-- sempre e data.spells non verrebbe mai sostituito.
function NebbieDash.armAttribWatchdog(gen)
  tempTimer(NebbieDash.captureTimeoutSec, function()
    local cap = NebbieDash._attribCapture
    if not cap or NebbieDash._attribCaptureGen ~= gen then return end
    if cap.activity ~= cap.watchedActivity then
      cap.watchedActivity = cap.activity
      NebbieDash.armAttribWatchdog(gen)
    else
      NebbieDash.finishAttribCapture()
    end
  end)
end

function NebbieDash.startAttribCapture()
  NebbieDash._attribCaptureGen = (NebbieDash._attribCaptureGen or 0) + 1
  local gen = NebbieDash._attribCaptureGen
  NebbieDash._attribCapture = { spells = {}, activity = 0, watchedActivity = 0 }
  NebbieDash._attribCaptureStartedAt = os.time()
  if NebbieDash._attribLineTrig then
    pcall(enableTrigger, NebbieDash._attribLineTrig)
  end
  NebbieDash.armAttribWatchdog(gen)
end

-- Elenco spell "conosciute" per un personaggio (2026-08-10): a differenza
-- di prima (dove attrib SOSTITUIVA data.spells, facendo sparire dal
-- pannello qualunque spell non piu' attiva), ora si mantiene un elenco
-- CUMULATIVO e persistente di tutti i nomi di spell mai visti attivi per
-- quel personaggio (data.knownSpellOrder), cosi' restano sempre visibili e
-- cliccabili per rilanciarle, anche da spente. Lo stato "attivo ora" resta
-- separato (data.activeSpells, nome -> tick) e viene AZZERATO ogni volta
-- che si cambia personaggio (vedi setCurrentCharacter), cosi' al rientro su
-- un personaggio tutte le sue spell conosciute appaiono rosse finche' non
-- si rilancia `attrib` per confermare quali sono davvero ancora attive.
function NebbieDash.finishAttribCapture()
  local cap = NebbieDash._attribCapture
  NebbieDash._attribCapture = nil
  NebbieDash._attribCaptureStartedAt = nil
  if NebbieDash._attribLineTrig then
    pcall(disableTrigger, NebbieDash._attribLineTrig)
  end
  if not cap then return end
  local name = NebbieDash.currentChar
  if not name then return end
  local data = NebbieDash.getCharData(name)
  data.knownSpellOrder = data.knownSpellOrder or {}
  local known = {}
  for _, n in ipairs(data.knownSpellOrder) do known[n] = true end
  local activeMap = {}
  for _, s in ipairs(cap.spells) do
    activeMap[s.name] = s.ticks
    if not known[s.name] then
      table.insert(data.knownSpellOrder, s.name)
      known[s.name] = true
    end
  end
  data.activeSpells = activeMap
  data.spellsUpdated = os.time()
  NebbieDash.saveStore()
  NebbieDash.refreshDashboard()
  local digQuiet = NebbieDash._digAuto and NebbieDash._digAuto.quietAttrib
  if not digQuiet then
    cecho("<green>[NebbieDash] Spell attivi aggiornati (" .. tostring(#cap.spells) .. " attive, " ..
      tostring(#data.knownSpellOrder) .. " conosciute in totale).\n")
  end
  if type(NebbieDash.digAutoOnAttribFinished) == "function" then
    NebbieDash.digAutoOnAttribFinished()
  end
end

function NebbieDash.onAttribCaptureLine()
  local cap = NebbieDash._attribCapture
  if not cap then return end
  cap.activity = cap.activity + 1
  local text = line
  if (not text or text == "") and type(getCurrentLine) == "function" then
    text = getCurrentLine()
  end
  text = text or ""

  if NebbieDash.parsePromptLine(text) or text:match("^>>%s*$") then
    NebbieDash.finishAttribCapture()
    return
  end

  local spellName, ticks = text:match("Spell%s*:%s*'([^']+)'%s*%-%s*(%d+)")
  if spellName then
    table.insert(cap.spells, { name = spellName, ticks = tonumber(ticks) })
    return
  end

  if cap._started and text:match("^%s*$") then
    NebbieDash.finishAttribCapture()
    return
  end
  if text:match("Spells attivi") then
    cap._started = true
  end
end

-- ---------------------------------------------------------------------------
-- Comandi manuali (nessun invio automatico eq/attrib al boot — vedi
-- MUDLET-WIKI-NOTES.md §5-6 e RECOMMENDATION.md §3)
-- ---------------------------------------------------------------------------
function NebbieDash.cmdResyncEq()
  NebbieDash.startEqCapture()
  send("eq", false)
end

function NebbieDash.cmdResyncAttrib()
  NebbieDash.startAttribCapture()
  send("attrib", false)
end

function NebbieDash.cmdResyncAll()
  NebbieDash.cmdResyncEq()
  tempTimer(1.5, function() NebbieDash.cmdResyncAttrib() end)
end

-- ---------------------------------------------------------------------------
-- Motore generico di lancio spell/skill/potere psionico (c/r/m + argomento)
-- Fonte: src/spell_parser.cpp del server (ACTION_FUNC(do_cast)) usa
-- old_search_block(argument, 1, qend-1, spells, 0) per matchare il nome tra
-- apici anche abbreviato (es. 'word of r' -> "word of recall"): il motore di
-- gioco fa gia' da solo il fuzzy-match, qui ci limitiamo a incapsulare
-- l'argomento tra apici singoli e a inviare il comando giusto per prefisso.
-- Confermato dall'utente: mago/chierico usano "cast", sorcerer "recall",
-- psionico "mind". Vedi docs/mudlet/analysis/MUD-SPELL-SKILL-LIST.md.
-- ---------------------------------------------------------------------------
NebbieDash.CAST_PREFIX = { c = "cast", r = "recall", m = "mind" }
NebbieDash.spellShortcuts = {}
NebbieDash.castSpellPanelList = {}
NebbieDash._spellShortcutAliases = {}

-- Alias riservati (comandi Nebbie + prefissi c/r/m): non usabili come shortcut spell.
NebbieDash.SHORTCUT_RESERVED = {
  c = true, r = true, m = true,
  nhelp = true, nfix = true, ntriggers = true, neq = true, nattrib = true, nresync = true, ngui = true,
  nlayout = true, nchar = true, nclass = true, nfont = true, nwidth = true, nitemlen = true,
  nspellwarn = true, nspeedwalks = true, nspeeddelay = true, nheights = true, nleftheights = true,
  nclanslot = true, nloot = true, nautoloot = true, nautosplit = true, nsplit = true,
  ngroupfollow = true, nsigilli = true,
  nautostand = true, nautodisarm = true, nautofeed = true, nhungermacros = true, nitemkeywords = true,
  nforgetspell = true, nbatch = true, nbatchreload = true, nbatchverify = true,
  nidentbatch = true, nidentbatchreload = true, nspellaliases = true, nspellaliasesreload = true,
  nidentdb = true, nidentdbreload = true,
  nknowdb = true, nknowdbreload = true,
  npackageupdate = true, npackagecheck = true,
  nchat = true,
  nach = true,
  nachievements = true,
  ngoldalert = true,
  nidentui = true,
  nidentsync = true, nidentpull = true, nidentpush = true,
  ncfgsync = true, ncfgpull = true, ncfgpush = true,
  nswui = true,
  nsw = true,
  usa = true,
  ndig = true,
  ndigloot = true,
  nconfigdir = true,
  nsidebar = true,
  npreferencesreload = true,
  nkeys = true,
}

function NebbieDash.spellShortcutsPath()
  return NebbieDash.configPath("nebbie-spell-shortcuts.txt")
end

function NebbieDash.castSpellsPath()
  return NebbieDash.configPath("nebbie-cast-spells.txt")
end

function NebbieDash.ensureSpellShortcutsFile()
  local path = NebbieDash.spellShortcutsPath()
  if type(io.exists) == "function" and io.exists(path) then return end
  local f = io.open(path, "w")
  if not f then return end
  f:write(
    "# Shortcut — due tipi:\n" ..
    "# 1) Spell (cast/recall/mind da nclass):\n" ..
    "#   min = minor heal\n" ..
    "#   min / min bob / c min bob -> cast 'minor heal' …\n" ..
    "# 2) Comando grezzo (prefisso ! — niente cast, testo cosi' com'e'):\n" ..
    "#   via = !pray darkstar aiuto\n" ..
    "#   via -> pray darkstar aiuto\n" ..
    "#   via x -> pray darkstar aiuto x  (argomenti extra appesi in coda)\n" ..
    "# Formato: shortcut = nome spell   oppure   shortcut = !comando\n" ..
    "# Dopo modifiche: nspellaliasesreload\n" ..
    "#\n" ..
    "he = heal\n" ..
    "min = minor heal\n" ..
    "ts = true sight\n"
  )
  f:close()
end

-- File del vecchio pannello spell GUI (rimosso). Non viene piu' creato;
-- se esiste ancora lo leggiamo solo come lista extra di nomi spell noti.
function NebbieDash.ensureCastSpellsFile()
  -- no-op: cast-spells.txt e' legacy (pannello GUI rimosso).
end

-- Ritorna key, body, isRaw. isRaw=true se body inizia con '!' (comando grezzo).
function NebbieDash.parseSpellShortcutLine(line2)  -- pragma: allowlist secret
  local key, body = line2:match("^(%S+)%s*=%s*(.+)$")
  if not (key and body) then
    key, body = line2:match("^(%S+)%s+(.+)$")
  end
  if not (key and body) then return nil, nil, false end
  key = key:match("^%s*(.-)%s*$")
  body = body:match("^%s*(.-)%s*$")
  if not key or key == "" or not body or body == "" then return nil, nil, false end
  local isRaw = false
  if body:sub(1, 1) == "!" then
    isRaw = true
    body = body:sub(2):match("^%s*(.-)%s*$") or ""
    if body == "" then return nil, nil, false end
  end
  return key, body, isRaw
end

function NebbieDash.loadSpellCastConfig()
  NebbieDash.ensureSpellShortcutsFile()
  NebbieDash.spellShortcuts = {}
  local path = NebbieDash.spellShortcutsPath()
  local f = io.open(path, "r")
  if f then
    for rawLine in f:lines() do
      local line2 = rawLine:match("^%s*(.-)%s*$")
      if line2 ~= "" and line2:sub(1, 1) ~= "#" then
        local key, body, isRaw = NebbieDash.parseSpellShortcutLine(line2)  -- pragma: allowlist secret
        if key and body and key ~= "" and body ~= "" then
          local lk = key:lower()
          if NebbieDash.SHORTCUT_RESERVED[lk] then
            cecho("<orange>[NebbieDash] Shortcut ignorato (riservato): " .. key .. "\n")
          else
            NebbieDash.spellShortcuts[lk] = {  -- pragma: allowlist secret
              key = key,
              spell = body,
              raw = isRaw and true or false,
            }
          end
        end
      end
    end
    f:close()
  end

  -- Legacy: vecchio cast-spells.txt (pannello GUI). Solo nomi per il parser c/r/m.
  NebbieDash.castSpellPanelList = {}
  local panelPath = NebbieDash.castSpellsPath()
  local pf = io.open(panelPath, "r")
  if pf then
    for rawLine in pf:lines() do
      local line2 = rawLine:match("^%s*(.-)%s*$")
      if line2 ~= "" and line2:sub(1, 1) ~= "#" and not line2:find("=") then
        table.insert(NebbieDash.castSpellPanelList, line2)
      end
    end
    pf:close()
  end
end

function NebbieDash.getCastPrefixForCharacter(charName)
  if not charName then return "c" end
  return NebbieDash.getCharData(charName).castPrefix or "c"
end

-- Invia sempre con bersaglio esplicito (PG attivo se omesso). cast/recall/mind
-- da nclass del personaggio attivo (persistente per PG).
function NebbieDash.sendCastSpell(spellName, target, prefixOverride)
  spellName = (spellName or ""):match("^%s*(.-)%s*$")
  if spellName == "" then return false end
  local charName = NebbieDash.currentChar
  if not charName then
    cecho("<orange>[NebbieDash] Nessun personaggio attivo — attendi il prompt o usa nchar.\n")
    return false
  end
  target = (target or ""):match("^%s*(.-)%s*$")
  if target == "" then
    target = charName
  end
  local prefix = prefixOverride or NebbieDash.getCastPrefixForCharacter(charName)
  local cmdWord = NebbieDash.CAST_PREFIX[prefix]
  if not cmdWord then return false end
  send(cmdWord .. " '" .. spellName .. "' " .. target, false)
  return true
end

-- Comando grezzo da shortcut con '!': niente cast/apici; argomenti extra in coda.
function NebbieDash.sendRawShortcutCommand(cmd, extraArgs)  -- pragma: allowlist secret
  cmd = (cmd or ""):match("^%s*(.-)%s*$") or ""
  if cmd == "" then return false end
  extraArgs = (extraArgs or ""):match("^%s*(.-)%s*$") or ""
  if extraArgs ~= "" then
    cmd = cmd .. " " .. extraArgs
  end
  send(cmd, false)
  return true
end

-- Nomi spell/skill dal server (analysis/MUD-SPELL-SKILL-LIST.md).
-- Usati da parseQuickCastArgument per non spezzare "know monster" ecc.
NebbieDash.SPELL_NAMES = {  -- pragma: allowlist secret
  'armor',
  'teleport',
  'bless',
  'blindness',
  'burning hands',
  'call lightning',
  'charm person',
  'chill touch',
  'clone',
  'colour spray',
  'control weather',
  'create food',
  'create water',
  'cure blind',
  'cure critic',
  'cure light',
  'curse',
  'detect evil',
  'detect invisibility',
  'detect magic',
  'detect poison',
  'dispel evil',
  'earthquake',
  'enchant weapon',
  'energy drain',
  'fireball',
  'harm',
  'heal',
  'invisibility',
  'lightning bolt',
  'locate object',
  'magic missile',
  'poison',
  'protection from evil',
  'remove curse',
  'sanctuary',
  'shocking grasp',
  'sleep',
  'strength',
  'summon',
  'ventriloquate',
  'word of recall',
  'remove poison',
  'sense life',
  'sneak',
  'hide',
  'steal',
  'backstab',
  'pick',
  'kick',
  'bash',
  'rescue',
  'identify',
  'infravision',
  'cause light',
  'cause critical',
  'flamestrike',
  'dispel good',
  'weakness',
  'dispel magic',
  'knock',
  'know alignment',
  'animate dead',
  'paralyze',
  'remove paralysis',
  'fear',
  'acid blast',
  'water breath',
  'fly',
  'cone of cold',
  'meteor swarm',
  'ice storm',
  'shield',
  'monsum one',
  'monsum two',
  'monsum three',
  'monsum four',
  'monsum five',
  'monsum six',
  'monsum seven',
  'fireshield',
  'charm monster',
  'cure serious',
  'cause serious',
  'refresh',
  'second wind',
  'turn',
  'succor',
  'create light',
  'continual light',
  'calm',
  'stone skin',
  'conjure elemental',
  'true sight',
  'minor creation',
  'faerie fire',
  'faerie fog',
  'cacaodemon',
  'polymorph self',
  'mana',
  'astral walk',
  'resurrection',
  'heroes feast',
  'group fly',
  'breath',
  'web',
  'minor track',
  'major track',
  'golem',
  'find familiar',
  'changestaff',
  'holy word',
  'unholy word',
  'power word kill',
  'power word blind',
  'chain lightning',
  'scare',
  'aid',
  'command',
  'change form',
  'feeblemind',
  'shillelagh',
  'goodberry',
  'elemental blade',
  'animal growth',
  'insect growth',
  'creeping death',
  'commune',
  'animal summon one',
  'animal summon two',
  'animal summon three',
  'fire servant',
  'earth servant',
  'water servant',
  'wind servant',
  'reincarnate',
  'charm vegetable',
  'vegetable growth',
  'tree',
  'animate rock',
  'tree travel',
  'travelling',
  'animal friendship',
  'invis to animals',
  'slow poison',
  'entangle',
  'snare',
  'gust of wind',
  'barkskin',
  'sunray',
  'warp weapon',
  'heat stuff',
  'find traps',
  'firestorm',
  'haste',
  'slowness',
  'dust devil',
  'know monster',
  'transport via plant',
  'speak with plants',
  'silence',
  'sending',
  'teleport without error',
  'portal',
  'dragon ride',
  'mount',
  'minor heal',
  'mantra',
  'first aid',
  'sign language',
  'riding',
  'switch opponents',
  'dodge',
  'remove trap',
  'retreat',
  'quivering palm',
  'safe fall',
  'feign death',
  'hunt',
  'find trap',
  'spring leap',
  'disarm',
  'read magic',
  'evaluate',
  'spy',
  'doorbash',
  'swim',
  'necromancy',
  'vegetable lore',
  'demonology',
  'animal lore',
  'reptile lore',
  'people lore',
  'giant lore',
  'other lore',
  'disguise',
  'climb',
  'finger',
  'geyser',
  'mirror images',
  'tspy',
  'eavesdrop',
  'parry',
  'miner',
  'green slime',
  'berserk',
  'tan',
  'avoid back attack',
  'find food',
  'find water',
  'pray',
  'memorizing',
  'bellow',
  'darkness',
  'minor invulnerability',
  'major invulnerability',
  'protection from drain',
  'protection from breath',
  'anti magic shell',
  'doorway',
  'psi portal',
  'psi summon',
  'psi invisibility',
  'canibalize',
  'flame shroud',
  'aura sight',
  'great sight',
  'psionic blast',
  'hypnosis',
  'meditate',
  'scry',
  'adrenalize',
  'brew',
  'ration',
  'warcry',
  'blessing',
  'lay on hands',
  'heroic rescue',
  'dual wield',
  'psi shield',
  'protection from evil group',
  'prismatic spray',
  'incendiary cloud',
  'disintegrate',
  'language common',
  'language elvish',
  'language halfling',
  'language dwarvish',
  'language orcish',
  'language giantish',
  'language ogre',
  'language gnomish',
  'esp',
  'comprehend languages',
  'protection from fire',
  'protection from cold',
  'protection from energy',
  'protection from electricity',
  'enchant armor',
  'messenger',
  'protection fire breath',
  'protection frost breath',
  'protection electric breath',
  'protection acid breath',
  'protection gas breath',
  'wizardeye',
  'mind burn',
  'clairvoyance',
  'psionic danger sense',
  'psionic disintegrate',
  'telekinesis',
  'levitation',
  'cell adjustment',
  'chameleon',
  'psionic strength',
  'mind over body',
  'probability travel',
  'psionic teleport',
  'domination',
  'mind wipe',
  'psychic crush',
  'tower of iron will',
  'mindblank',
  'psychic impersonation',
  'ultra blast',
  'intensify',
  'spot',
  'immolation',
  'quest',
  'daimoku',
  'forge',
  'determine',
  'equilibrium',
  'minor harm',
}

-- True se `candidate` e' prefisso (case-insensitive) di un nome spell noto
-- (lista server + pannello + shortcut + conosciute del PG).
function NebbieDash.isSpellNamePrefix(candidate)  -- pragma: allowlist secret
  candidate = tostring(candidate or ""):lower():match("^%s*(.-)%s*$") or ""
  if candidate == "" then return false end
  local function hit(spell)
    spell = tostring(spell or ""):lower():match("^%s*(.-)%s*$") or ""
    if spell == "" then return false end
    return spell == candidate or spell:sub(1, #candidate) == candidate
  end
  for _, spell in ipairs(NebbieDash.SPELL_NAMES or {}) do  -- pragma: allowlist secret
    if hit(spell) then return true end
  end
  for _, spell in ipairs(NebbieDash.castSpellPanelList or {}) do  -- pragma: allowlist secret
    if hit(spell) then return true end
  end
  for _, entry in pairs(NebbieDash.spellShortcuts or {}) do  -- pragma: allowlist secret
    if entry and not entry.raw and hit(entry.spell) then return true end
  end
  local charName = NebbieDash.currentChar  -- pragma: allowlist secret
  if charName then
    local data = NebbieDash.chars and NebbieDash.chars[charName]  -- pragma: allowlist secret
    for _, spell in ipairs((data and data.knownSpellOrder) or {}) do
      if hit(spell) then return true end
    end
  end
  return false
end

-- c/r/m <spell> [bersaglio] — spezza al confine corretto usando la lista spell.
-- Prefisso piu' lungo di parole che matcha un nome spell (o sua abbreviazione
-- come fa il MUD); il resto e' bersaglio. Cosi' `c know monster` non diventa
-- cast 'know' monster, e `c know monster bob` manda cast 'know monster' bob.
function NebbieDash.parseQuickCastArgument(argument)
  argument = (argument or ""):match("^%s*(.-)%s*$") or ""
  if argument == "" then return nil, nil end
  local words = {}
  for w in argument:gmatch("%S+") do
    table.insert(words, w)
  end
  if #words == 0 then return nil, nil end
  if #words == 1 then
    return words[1], nil
  end
  for i = #words, 1, -1 do
    local spellPart = table.concat(words, " ", 1, i)
    if NebbieDash.isSpellNamePrefix(spellPart) then  -- pragma: allowlist secret
      if i == #words then
        return spellPart, nil
      end
      return spellPart, table.concat(words, " ", i + 1)
    end
  end
  -- Nessun match in lista: fallback storico a 2 token (spell + bersaglio),
  -- altrimenti tutto nome spell (3+).
  if #words == 2 then
    return words[1], words[2]
  end
  return argument, nil
end

-- Se il primo token e' uno shortcut (es. min / via), espande body + resto args.
-- Terzo valore: true se shortcut grezzo (!comando).
function NebbieDash.expandSpellShortcutArgument(argument)  -- pragma: allowlist secret
  argument = (argument or ""):match("^%s*(.-)%s*$") or ""
  if argument == "" then return nil, nil, false end
  local words = {}
  for w in argument:gmatch("%S+") do
    table.insert(words, w)
  end
  if #words == 0 then return nil, nil, false end
  local entry = NebbieDash.spellShortcuts and NebbieDash.spellShortcuts[words[1]:lower()]  -- pragma: allowlist secret
  if not entry or not entry.spell then return nil, nil, false end
  local rest = nil
  if #words > 1 then
    rest = table.concat(words, " ", 2)
  end
  return entry.spell, rest, entry.raw and true or false  -- pragma: allowlist secret
end

function NebbieDash.cmdQuickCast(prefix, argument, target)
  local cmdWord = NebbieDash.CAST_PREFIX[(prefix or ""):lower()]
  if not cmdWord then return end
  argument = (argument or ""):match("^%s*(.-)%s*$")
  if argument == "" then
    cecho("<orange>[NebbieDash] Uso: " .. prefix .. " <spell|shortcut> [bersaglio] — bersaglio default: PG attivo\n")  -- pragma: allowlist secret
    return
  end
  if not target then
    local expSpell, expRest, expRaw = NebbieDash.expandSpellShortcutArgument(argument)  -- pragma: allowlist secret
    if expSpell then
      if expRaw then  -- pragma: allowlist secret
        -- Shortcut grezzo: ignora c/r/m, manda il comando cosi' com'e'.
        NebbieDash.sendRawShortcutCommand(expSpell, expRest)  -- pragma: allowlist secret
        return
      end
      argument = expSpell
      target = expRest
    else
      local spellPart, targetPart = NebbieDash.parseQuickCastArgument(argument)  -- pragma: allowlist secret
      argument = spellPart
      target = targetPart
    end
  end
  NebbieDash.sendCastSpell(argument, target, (prefix or ""):lower())
end

function NebbieDash.cmdSpellShortcut(shortcutKey, targetArg)
  local lk = (shortcutKey or ""):lower()
  local entry = NebbieDash.spellShortcuts[lk]
  if not entry then return end
  if entry.raw then  -- pragma: allowlist secret
    NebbieDash.sendRawShortcutCommand(entry.spell, targetArg)  -- pragma: allowlist secret
    return
  end
  NebbieDash.sendCastSpell(entry.spell, targetArg, nil)
end

-- Escape per regex PCRE (tempAlias / alias XML). NON usare escape da pattern Lua.
function NebbieDash.regexEscapePattern(s)
  return (tostring(s or "")):gsub("([%^%$%(%)%%%.%[%]%*%+%-%?\\|])", "\\%1")
end

-- Pattern PCRE degli alias shortcut (testabile senza Mudlet).
function NebbieDash.spellShortcutAliasPatterns(key)  -- pragma: allowlist secret
  local esc = NebbieDash.regexEscapePattern(key)  -- pragma: allowlist secret
  return "^" .. esc .. "$", "^" .. esc .. "\\s+(.+)$"
end

function NebbieDash.teardownSpellShortcutAliases()
  for _, id in ipairs(NebbieDash._spellShortcutAliases or {}) do
    if id then pcall(function() killAlias(id) end) end
  end
  NebbieDash._spellShortcutAliases = {}
end

function NebbieDash.installSpellShortcutAliases()
  NebbieDash.teardownSpellShortcutAliases()
  if type(tempAlias) ~= "function" then return end
  for lk, entry in pairs(NebbieDash.spellShortcuts or {}) do  -- pragma: allowlist secret
    local patExact, patArgs = NebbieDash.spellShortcutAliasPatterns(entry.key)  -- pragma: allowlist secret
    local id1 = tempAlias(patExact,
      string.format([[NebbieDash.cmdSpellShortcut(%q)]], lk))
    -- PCRE: \\s = spazio (tempAlias NON usa pattern Lua %s).
    local id2 = tempAlias(patArgs,
      string.format([[NebbieDash.cmdSpellShortcut(%q, matches[2])]], lk))
    table.insert(NebbieDash._spellShortcutAliases, id1)
    table.insert(NebbieDash._spellShortcutAliases, id2)
  end
end

function NebbieDash.teardownSpellShortcutTriggers()
  NebbieDash.teardownSpellShortcutAliases()
end

function NebbieDash.installSpellShortcutTriggers()  -- pragma: allowlist secret
  NebbieDash.installSpellShortcutAliases()
end

function NebbieDash.cmdListSpellAliases()
  cecho("<cyan><b>Shortcut</b> — file: " .. NebbieDash.spellShortcutsPath() .. "\n")  -- pragma: allowlist secret
  cecho("<grey>Spell: <yellow>min bob<grey> = <yellow>c minor heal bob<grey>. "
    .. "Grezzo: <yellow>via = !pray darkstar aiuto<grey> manda il comando cosi' com'e'.\n")
  local n = 0
  local keys = {}
  for _, entry in pairs(NebbieDash.spellShortcuts or {}) do  -- pragma: allowlist secret
    n = n + 1
    keys[#keys + 1] = entry
  end
  table.sort(keys, function(a, b)
    return tostring(a.key):lower() < tostring(b.key):lower()
  end)
  for _, entry in ipairs(keys) do
    if entry.raw then  -- pragma: allowlist secret
      cecho(string.format("<yellow>%-12s<white> -> <cyan>!%s\n", entry.key, entry.spell))
    else
      cecho(string.format("<yellow>%-12s<white> -> %s\n", entry.key, entry.spell))
    end
  end
  if n == 0 then
    cecho("<grey>(nessuno — es. 'min = minor heal' oppure 'via = !pray darkstar aiuto')\n")
  end
  local name = NebbieDash.currentChar
  if name then
    local p = NebbieDash.getCastPrefixForCharacter(name)
    cecho("<grey>nclass per " .. name .. ": <yellow>" .. p ..
      "<grey> (" .. NebbieDash.CAST_PREFIX[p] .. ") — solo shortcut spell, non i grezzi !\n")  -- pragma: allowlist secret
  end
end

function NebbieDash.cmdReloadSpellAliases()
  NebbieDash.loadSpellCastConfig()
  NebbieDash.installSpellShortcutTriggers()  -- pragma: allowlist secret
  NebbieDash.refreshDashboard()
  local c = 0
  for _ in pairs(NebbieDash.spellShortcuts or {}) do c = c + 1 end  -- pragma: allowlist secret
  cecho("<green>[NebbieDash] Shortcut spell ricaricati: <white>" ..  -- pragma: allowlist secret
    tostring(c) .. "<green> (digita <yellow>nspellaliases<green> per l'elenco).\n")
end

-- ---------------------------------------------------------------------------
-- Speedwalk (file di configurazione scritto a mano dall'utente — vedi
-- Q&A.md Round 5). Formato per riga, deciso in accordo con l'utente:
--   (descrizione cliccabile) direzioni separate da virgola
-- Una direzione puo' avere un numero davanti per ripeterla N volte, es.
-- "u,3w,n,s,2d" = up, west, west, west, north, south, down, down. Righe
-- vuote o che iniziano con # sono ignorate. Le direzioni vengono inviate
-- cosi' come scritte (es. "u", "w", "n"...): NON le traduciamo in parole
-- intere, perche' il gioco stesso accetta le forme brevi come comandi di
-- movimento.
-- ---------------------------------------------------------------------------
NebbieDash.speedwalks = {}
NebbieDash.speedwalkItems = {}
-- speedwalk: un invio istantaneo di tutte le direzioni una via l'altra
-- rischia di perdere passi se il gioco impone un tempo minimo (\"lag\") tra
-- un movimento e l'altro. Regolabile con nspeeddelay se serve un valore
-- diverso.
NebbieDash.speedwalkDelay = 0.35
NebbieDash.weaponSwapDelay = 0.5
NebbieDash._weaponSwapBusy = false

function NebbieDash.speedwalkPath()
  return NebbieDash.configPath("nebbie-speedwalks.txt")
end

function NebbieDash.ensureSpeedwalkFile()
  local path = NebbieDash.speedwalkPath()
  if type(io.exists) == "function" and io.exists(path) then return end
  local f = io.open(path, "w")
  if not f then return end
  f:write(
    "# File di configurazione speedwalk — nebbie-complete-dashboard-package\n" ..
    "#\n" ..
    "# Una riga per speedwalk, formato (due varianti):\n" ..
    "#   (descrizione cliccabile) direzioni separate da virgola\n" ..
    "#   direzioni separate da virgola (descrizione cliccabile)\n" ..
    "# Sezione collassabile nel pannello (obbligatorio il prefisso >>):\n" ..
    "#   (>> titolo sezione)\n" ..
    "# Le righe percorso sotto restano in quella sezione fino alla prossima (>> ...).\n" ..
    "# Nota opzionale: stessa riga dopo le direzioni \"... (testo nota)\" oppure riga\n" ..
    "# separata con sole parentesi \"(testo nota)\" (NON usare >> sulle note).\n" ..
    "#\n" ..
    "# Le direzioni si scrivono come le invieresti tu in gioco (es. n, s, e, w,\n" ..
    "# u, d, ne, nw, se, sw...). Se vuoi ripetere la stessa direzione piu' volte\n" ..
    "# di fila, metti il numero di ripetizioni subito prima, senza spazi.\n" ..
    "#\n" ..
    "# Esempio (spiegato): \"u,3w,n,s,2d\" significa: up, west, west, west,\n" ..
    "# north, south, down, down.\n" ..
    "#\n" ..
    "# Le righe che iniziano con # e le righe vuote vengono ignorate.\n" ..
    "# Dopo aver modificato questo file, digita 'nspeedwalks' in gioco per\n" ..
    "# ricaricarlo senza dover riavviare Mudlet.\n" ..
    "#\n" ..
    "# Esempio (rimuovi il # iniziale per attivarlo):\n" ..
    "# (dalla fontana) u,3w,n,s,2d\n"
  )
  f:close()
end

function NebbieDash.parseSpeedwalkDirs(dirString)
  local steps = {}
  for rawToken in (dirString or ""):gmatch("[^,]+") do
    local token = rawToken:match("^%s*(.-)%s*$")
    if token ~= "" then
      local count, dir = token:match("^(%d+)(%a+)$")
      if not dir then
        dir = token
        count = 1
      end
      count = tonumber(count) or 1
      for _ = 1, count do
        table.insert(steps, dir)
      end
    end
  end
  return steps
end

function NebbieDash.stripUtf8Bom(s)
  if not s or #s < 3 then return s end
  if s:byte(1) == 0xEF and s:byte(2) == 0xBB and s:byte(3) == 0xBF then
    return s:sub(4)
  end
  return s
end

function NebbieDash.isSpeedwalkDirToken(part)
  part = (part or ""):match("^%s*(.-)%s*$"):lower()
  if part == "" then return false end
  local dirs = {
    n = true, ne = true, nw = true, s = true, se = true, sw = true,
    e = true, w = true, u = true, d = true,
  }
  local _, rest = part:match("^(%d+)(.+)$")
  if rest then part = rest end
  return dirs[part] == true
end

function NebbieDash.isSpeedwalkSectionMarkerLine(line2)
  return line2 and line2:match("^%(%s*>%s*>") ~= nil and line2:match("^%(.+%)$") ~= nil
end

function NebbieDash.parseSpeedwalkSectionLine(rawLine)
  local line2 = NebbieDash.stripUtf8Bom(rawLine):match("^%s*(.-)%s*$")
  if line2 == "" or line2:sub(1, 1) == "#" then return nil end
  local title = line2:match("^%(%s*>%s*>%s*(.-)%)$")
  if not title then return nil end
  title = title:match("^%s*(.-)%s*$")
  if title == "" then return nil end
  return { kind = "section", title = title, key = title }
end

function NebbieDash.parseSpeedwalkParenNoteLine(rawLine)
  local line2 = NebbieDash.stripUtf8Bom(rawLine):match("^%s*(.-)%s*$")
  if line2 == "" or line2:sub(1, 1) == "#" then return nil end
  if NebbieDash.isSpeedwalkSectionMarkerLine(line2) then return nil end
  -- Righe (desc) dirs … o dirs (desc) hanno testo fuori da un'unica coppia di
  -- parentesi: non sono note standalone (es. hell … (w medusa…) finisce con )
  -- ma contiene ) desc) dirs (nota)).
  if NebbieDash.parseSpeedwalkLine(rawLine) then return nil end
  if not line2:match("^%([^)]*%)%s*$") then return nil end
  local note = line2:match("^%((.-)%)$")
  if not note then return nil end
  note = note:match("^%s*(.-)%s*$")
  if note == "" then return nil end
  return note
end

function NebbieDash.splitSpeedwalkTrailingNote(dirPart)
  dirPart = (dirPart or ""):match("^%s*(.-)%s*$")
  if dirPart == "" then return dirPart, nil end
  local body, note = dirPart:match("^(.-)%s+%((.-)%)$")
  if not body or not note then return dirPart, nil end
  body = body:match("^%s*(.-)%s*$")
  local norm = NebbieDash.normalizeSpeedwalkDirString(body)
  if #NebbieDash.parseSpeedwalkDirs(norm) > 0 then
    return body, note:match("^%s*(.-)%s*$")
  end
  return dirPart, nil
end

function NebbieDash.parseSpeedwalkLine(rawLine)
  local line2 = NebbieDash.stripUtf8Bom(rawLine):match("^%s*(.-)%s*$")
  if line2 == "" or line2:sub(1, 1) == "#" then return nil end
  if NebbieDash.isSpeedwalkSectionMarkerLine(line2) then return nil end
  local note = nil
  local desc, dirString = line2:match("^%((.-)%)%s+(.+)$")
  if desc then
    dirString, note = NebbieDash.splitSpeedwalkTrailingNote(dirString)
  else
    dirString, desc = line2:match("^(.+)%s+%((.-)%)$")
    if desc and dirString and not line2:match("^%(") then
      note = nil
    end
  end
  if not desc or not dirString then return nil end
  dirString = NebbieDash.normalizeSpeedwalkDirString(dirString)
  local steps = NebbieDash.parseSpeedwalkDirs(dirString)
  if #steps == 0 then return nil end
  return {
    desc = desc:match("^%s*(.-)%s*$"),
    dirString = dirString,
    steps = steps,
    note = note,
  }
end

function NebbieDash.normalizeSpeedwalkDirString(dirString)
  local tokens = {}
  for rawChunk in (dirString or ""):gmatch("[^,]+") do
    local chunk = rawChunk:match("^%s*(.-)%s*$")
    if chunk ~= "" then
      if chunk:find("%s") then
        local parts = {}
        for part in chunk:gmatch("%S+") do table.insert(parts, part) end
        local allShortDirs = #parts > 1
        for _, part in ipairs(parts) do
          if not NebbieDash.isSpeedwalkDirToken(part) then
            allShortDirs = false
            break
          end
        end
        if allShortDirs then
          for _, part in ipairs(parts) do table.insert(tokens, part) end
        else
          table.insert(tokens, chunk)
        end
      else
        table.insert(tokens, chunk)
      end
    end
  end
  return table.concat(tokens, ",")
end

-- Motivo umano se una riga non vuota/commento non e' diventata uno speedwalk (per nspeedwalks).
function NebbieDash.speedwalkLineSkipReason(rawLine)
  local line2 = NebbieDash.stripUtf8Bom(rawLine or ""):match("^%s*(.-)%s*$")
  if line2 == "" or line2:sub(1, 1) == "#" then return nil end
  if NebbieDash.parseSpeedwalkSectionLine(rawLine) then return nil end
  if NebbieDash.parseSpeedwalkLine(rawLine) then return nil end
  if NebbieDash.parseSpeedwalkParenNoteLine(rawLine) then return nil end
  local desc, dirString = line2:match("^%((.-)%)%s+(.+)$")
  if desc then
    dirString = NebbieDash.splitSpeedwalkTrailingNote(dirString)
  elseif not line2:match("^%(") then
    dirString, desc = line2:match("^(.+)%s+%((.-)%)$")
  end
  if not desc or not dirString then
    return "formato: (descrizione) dir1,dir2,... oppure dir1,dir2,... (descrizione)"
  end
  dirString = NebbieDash.normalizeSpeedwalkDirString(dirString)
  if #NebbieDash.parseSpeedwalkDirs(dirString) == 0 then
    return "nessuna direzione valida (usa virgole tra i passi, es. u,n,2w,n)"
  end
  return nil
end

function NebbieDash.loadSpeedwalks()
  NebbieDash.ensureSpeedwalkFile()
  NebbieDash.speedwalks = {}
  NebbieDash.speedwalkItems = {}
  NebbieDash.speedwalkLoadSkipped = {}
  local path = NebbieDash.speedwalkPath()
  local f = io.open(path, "r")
  if not f then
    NebbieDash.speedwalkLoadOpenFailed = true
    return false
  end
  NebbieDash.speedwalkLoadOpenFailed = false
  local lineNum = 0
  local currentSectionKey = nil
  for rawLine in f:lines() do
    lineNum = lineNum + 1
    local section = NebbieDash.parseSpeedwalkSectionLine(rawLine)
    if section then
      currentSectionKey = section.key
      table.insert(NebbieDash.speedwalkItems, section)
    else
      local entry = NebbieDash.parseSpeedwalkLine(rawLine)
      if entry then
        entry.kind = "walk"
        entry.walkIndex = #NebbieDash.speedwalks + 1
        entry.sectionKey = currentSectionKey
        table.insert(NebbieDash.speedwalks, {
          desc = entry.desc,
          dirString = entry.dirString,
          steps = entry.steps,
          note = entry.note,
        })
        table.insert(NebbieDash.speedwalkItems, entry)
      else
        local parenNote = NebbieDash.parseSpeedwalkParenNoteLine(rawLine)
        if parenNote then
          local last = NebbieDash.speedwalkItems[#NebbieDash.speedwalkItems]
          if last and last.kind == "walk" then
            last.note = last.note and (last.note .. "\n" .. parenNote) or parenNote
            local sw = NebbieDash.speedwalks[last.walkIndex]
            if sw then sw.note = last.note end
          end
        else
          local reason = NebbieDash.speedwalkLineSkipReason(rawLine)
          if reason then
            table.insert(NebbieDash.speedwalkLoadSkipped, {
              line = lineNum,
              reason = reason,
              preview = NebbieDash.truncate(rawLine:match("^%s*(.-)%s*$"), 72),
            })
          end
        end
      end
    end
  end
  f:close()
  return true
end

function NebbieDash.cmdReloadSpeedwalks()
  local path = NebbieDash.speedwalkPath()
  local ok = NebbieDash.loadSpeedwalks()
  NebbieDash.refreshDashboard()
  if NebbieDash._swUiCreated and not NebbieDash._swUiHidden then
    NebbieDash.refreshSwUi()
  end
  if not ok then
    cecho("<red>[NebbieDash] Impossibile leggere " .. path .. " — controlla permessi o percorso.\n")
    cecho("<grey>Modifica i file in <white>" .. NebbieDash.configRoot() .. "<grey> (cartella condivisa, vedi <yellow>nconfigdir<grey>).\n")
    return
  end
  cecho("<green>[NebbieDash] Speedwalk ricaricati: " .. #NebbieDash.speedwalks .. " — " .. path .. "\n")
  cecho("<grey>File condiviso in ndashboard (come ident). VPS remota: non attiva su questo package — solo cartella locale/sync disco.\n")
  for _, item in ipairs(NebbieDash.speedwalkItems or {}) do
    if item.kind == "section" then
      cecho("<grey>  [sezione] <yellow>" .. item.title .. "\n")
    elseif item.kind == "walk" then
      cecho("<grey>    <cyan>" .. item.desc .. "<grey> (" .. #item.steps .. " passi)\n")
    end
  end
  local skipped = NebbieDash.speedwalkLoadSkipped or {}
  if #skipped > 0 then
    cecho("<orange>[NebbieDash] " .. #skipped .. " riga/e ignorata/e (non contano nel pannello):\n")
    for _, item in ipairs(skipped) do
      cecho("<orange>  riga " .. item.line .. ": " .. item.reason .. " — " .. item.preview .. "\n")
    end
  end
  if #NebbieDash.speedwalks == 0 and #skipped == 0 then
    cecho("<grey>Aggiungi righe attive (non commentate) tipo: (nome percorso) u,3w,n,s\n")
  end
  cecho("<grey>Lista path: <yellow>nswui<grey> — larghezza Equip <yellow>nwidth auto<grey>. Sezione file: <yellow>(>> titolo)<grey>.\n")
end

-- Ripetizione generica di un comando digitato direttamente al prompt, es.
-- ".4s" invia "s" quattro volte (equivalente a scrivere "s" e premere invio
-- 4 volte), con la stessa pausa tra un invio e l'altro gia' usata per gli
-- speedwalk (NebbieDash.speedwalkDelay) — stesso motivo: non perdere passi
-- per lag di movimento. Funziona con qualunque comando, non solo direzioni
-- (es. ".3 kill goblin"). Limite massimo di sicurezza a 99 ripetizioni per
-- evitare di intasare la coda comandi per un refuso (es. ".400s").
function NebbieDash.cmdRepeat(countStr, cmdStr)
  local count = tonumber(countStr)
  cmdStr = (cmdStr or ""):match("^%s*(.-)%s*$")
  if not count or count < 1 or cmdStr == "" then return end
  if count > 99 then
    cecho("<orange>[NebbieDash] Troppe ripetizioni richieste (" .. count .. "), limitate a 99.\n")
    count = 99
  end
  for i = 1, count do
    tempTimer(NebbieDash.speedwalkDelay * (i - 1), function() send(cmdStr, false) end)
  end
end

function NebbieDash.cmdSetSpeedDelay(str)
  local delay = tonumber(str)
  if not delay or delay < 0 or delay > 10 then
    cecho("<orange>[NebbieDash] Uso: nspeeddelay <secondi tra 0 e 10> (attuale: " .. NebbieDash.speedwalkDelay .. ")\n")
    return
  end
  NebbieDash.speedwalkDelay = delay
  cecho("<green>[NebbieDash] Pausa tra i movimenti impostata a " .. delay .. "s.\n")
end

-- Motore speedwalk a stato: un passo alla volta, conferma movimento
-- (Uscite: / buio) o fail-trigger → pausa con ripresa dall'indice.
-- ---------------------------------------------------------------------------
NebbieDash._swRun = NebbieDash._swRun or {
  status = "idle", -- idle | running | paused
  walkIndex = nil,
  desc = "",
  steps = {},
  nextStep = 1,
  awaitingMove = false,
  pauseReason = nil,
  timerId = nil,
  waitTimerId = nil,
  generation = 0,
}

function NebbieDash.swRunClearTimers()
  local run = NebbieDash._swRun
  if not run then return end
  if run.timerId and type(killTimer) == "function" then
    pcall(killTimer, run.timerId)
  end
  if run.waitTimerId and type(killTimer) == "function" then
    pcall(killTimer, run.waitTimerId)
  end
  run.timerId = nil
  run.waitTimerId = nil
end

function NebbieDash.swRunStatusLine()
  local run = NebbieDash._swRun or {}
  local total = #(run.steps or {})
  local i = tonumber(run.nextStep) or 1
  if (run.status or "idle") == "idle" or total == 0 then
    return "idle"
  end
  local done = math.max(0, i - 1)
  if run.awaitingMove then done = math.max(0, i - 1) end
  local label = run.desc ~= "" and run.desc or ("#" .. tostring(run.walkIndex or "?"))
  local st = run.status or "idle"
  local extra = run.pauseReason and (" — " .. run.pauseReason) or ""
  return string.format("%s  %s  %d/%d%s", st, label, done, total, extra)
end

function NebbieDash.swRunNotify(msg, color)
  color = color or "green"
  cecho("<" .. color .. ">[NebbieDash] " .. msg .. "\n")
  if NebbieDash._swUiCreated and not NebbieDash._swUiHidden then
    NebbieDash.refreshSwUi()
  end
end

function NebbieDash.isSpeedwalkMoveOkLine(text)
  text = NebbieDash.stripColors(text or "")
  if text:match("^Uscite:") then return true end
  if text:match("^E' molto buio qui") or text:match("^È molto buio qui") then return true end
  return false
end

function NebbieDash.isSpeedwalkFailLine(text)
  text = NebbieDash.stripColors(text or "")
  if text:match("^Non puoi andare da quella parte") then return true, "uscita bloccata" end
  if text:match("^La porta .+ chius") then return true, "porta chiusa" end
  if text:match("e' chiusa") or text:match("è chiusa") then
    if text:lower():match("porta") then return true, "porta chiusa" end
  end
  if text:match("^Non puoi vedere nulla, stai dormendo") then return true, "dormi" end
  if text:match("^Non riesci a vedere un tubo") then return true, "cieco" end
  if text:match("^Non vedi nient'altro che stelle") then return true, "incosciente" end
  if text:match("^Inciampi e cadi per terra") then return true, "caduta" end
  if text:match("^Ti disarmano e") then return true, "disarmato" end
  return false, nil
end

function NebbieDash.swRunWatchdogSeconds()
  local d = tonumber(NebbieDash.speedwalkDelay) or 0.35
  return math.max(2.0, d * 5 + 1.0)
end

function NebbieDash.swRunArmWatchdog(gen)
  local run = NebbieDash._swRun
  if not run then return end
  if run.waitTimerId and type(killTimer) == "function" then
    pcall(killTimer, run.waitTimerId)
  end
  run.waitTimerId = nil
  if type(tempTimer) ~= "function" then return end
  run.waitTimerId = tempTimer(NebbieDash.swRunWatchdogSeconds(), function()
    local r = NebbieDash._swRun
    if not r or r.generation ~= gen then return end
    if r.status == "running" and r.awaitingMove then
      NebbieDash.swRunPause("timeout senza conferma stanza")
    end
  end)
end

function NebbieDash.swRunSendCurrent()
  local run = NebbieDash._swRun
  if not run or run.status ~= "running" then return end
  local steps = run.steps or {}
  local i = tonumber(run.nextStep) or 1
  if i < 1 or i > #steps then
    NebbieDash.swRunFinish(true)
    return
  end
  local dir = steps[i]
  run.awaitingMove = true
  run.pauseReason = nil
  run.lastSentCmd = dir
  local gen = run.generation
  if type(send) == "function" then
    send(dir, false)
  end
  NebbieDash.swRunArmWatchdog(gen)
  if NebbieDash._swUiCreated and not NebbieDash._swUiHidden then
    NebbieDash.refreshSwUi()
  end
end

function NebbieDash.swRunScheduleNext(delay)
  local run = NebbieDash._swRun
  if not run or run.status ~= "running" then return end
  NebbieDash.swRunClearTimers()
  local gen = run.generation
  delay = tonumber(delay) or (NebbieDash.speedwalkDelay or 0.35)
  if delay <= 0 or type(tempTimer) ~= "function" then
    NebbieDash.swRunSendCurrent()
    return
  end
  run.timerId = tempTimer(delay, function()
    local r = NebbieDash._swRun
    if not r or r.generation ~= gen or r.status ~= "running" then return end
    NebbieDash.swRunSendCurrent()
  end)
end

function NebbieDash.swRunFinish(ok)
  local run = NebbieDash._swRun
  if not run then return end
  local desc = run.desc or ""
  NebbieDash.swRunClearTimers()
  run.status = "idle"
  run.awaitingMove = false
  run.pauseReason = nil
  run.walkIndex = nil
  run.steps = {}
  run.nextStep = 1
  run.generation = (run.generation or 0) + 1
  if ok then
    NebbieDash.swRunNotify("Speedwalk completato" .. (desc ~= "" and (": " .. desc) or ""), "green")
  end
  if NebbieDash._swUiCreated and not NebbieDash._swUiHidden then
    NebbieDash.refreshSwUi()
  end
end

function NebbieDash.swRunPause(reason)
  local run = NebbieDash._swRun
  if not run or run.status ~= "running" then return false end
  NebbieDash.swRunClearTimers()
  run.status = "paused"
  run.awaitingMove = false
  run.pauseReason = reason or "pausa"
  NebbieDash.swRunNotify(
    "Speedwalk in pausa @ passo " .. tostring(run.nextStep) .. "/" .. tostring(#(run.steps or {}))
      .. (reason and (" (" .. reason .. ")") or "")
      .. " — <yellow>nsw resume<green> / <yellow>nsw skip",
    "orange")
  return true
end

function NebbieDash.swRunResume(skipCurrent)
  local run = NebbieDash._swRun
  if not run or run.status ~= "paused" then
    cecho("<orange>[NebbieDash] Nessuno speedwalk in pausa.\n")
    return false
  end
  if skipCurrent then
    run.nextStep = (tonumber(run.nextStep) or 1) + 1
  end
  if (tonumber(run.nextStep) or 1) > #(run.steps or {}) then
    NebbieDash.swRunFinish(true)
    return true
  end
  run.status = "running"
  run.pauseReason = nil
  run.generation = (run.generation or 0) + 1
  NebbieDash.swRunNotify(
    "Riprendo speedwalk @ passo " .. tostring(run.nextStep) .. "/" .. tostring(#run.steps)
      .. (skipCurrent and " (skip)" or ""),
    "green")
  NebbieDash.swRunScheduleNext(0)
  return true
end

function NebbieDash.swRunStop()
  local run = NebbieDash._swRun
  if not run or run.status == "idle" then
    cecho("<grey>[NebbieDash] Nessuno speedwalk attivo.\n")
    return false
  end
  local desc = run.desc or ""
  NebbieDash.swRunClearTimers()
  run.status = "idle"
  run.awaitingMove = false
  run.pauseReason = nil
  run.steps = {}
  run.nextStep = 1
  run.walkIndex = nil
  run.generation = (run.generation or 0) + 1
  NebbieDash.swRunNotify("Speedwalk interrotto" .. (desc ~= "" and (": " .. desc) or ""), "orange")
  return true
end

function NebbieDash.swRunOnMoveOk()
  local run = NebbieDash._swRun
  if not run or run.status ~= "running" or not run.awaitingMove then return end
  run.awaitingMove = false
  if run.waitTimerId and type(killTimer) == "function" then
    pcall(killTimer, run.waitTimerId)
  end
  run.waitTimerId = nil
  run.nextStep = (tonumber(run.nextStep) or 1) + 1
  if run.nextStep > #(run.steps or {}) then
    NebbieDash.swRunFinish(true)
    return
  end
  NebbieDash.swRunScheduleNext(NebbieDash.speedwalkDelay or 0.35)
end

function NebbieDash.swRunOnFail(reason)
  local run = NebbieDash._swRun
  if not run or run.status ~= "running" then return end
  NebbieDash.swRunPause(reason or "blocco")
end

function NebbieDash.onSpeedwalkGameLine()
  local line = (type(line) == "string" and line)
    or (matches and matches[1])
    or ""
  if NebbieDash.isSpeedwalkFailLine(line) then
    local _, reason = NebbieDash.isSpeedwalkFailLine(line)
    NebbieDash.swRunOnFail(reason)
    return
  end
  if NebbieDash.isSpeedwalkMoveOkLine(line) then
    NebbieDash.swRunOnMoveOk()
  end
end

-- Avvia (o riavvia) uno speedwalk dal pannello / click.
function NebbieDash.runSpeedwalk(index)
  local entry = NebbieDash.speedwalks[index]
  if not entry then return end
  local steps = entry.steps or {}
  if #steps == 0 then
    cecho("<orange>[NebbieDash] Speedwalk senza passi.\n")
    return
  end
  local run = NebbieDash._swRun
  if run.status == "running" or run.status == "paused" then
    NebbieDash.swRunClearTimers()
  end
  run.status = "running"
  run.walkIndex = index
  run.desc = entry.desc or ""
  run.steps = {}
  for _, s in ipairs(steps) do table.insert(run.steps, s) end
  run.nextStep = 1
  run.awaitingMove = false
  run.pauseReason = nil
  run.generation = (run.generation or 0) + 1
  NebbieDash.swRunNotify(
    "Speedwalk: <white>" .. run.desc .. "<green> (" .. #run.steps .. " passi) — "
      .. "<yellow>nsw pause/stop/resume",
    "green")
  NebbieDash.swRunScheduleNext(0)
end

function NebbieDash.cmdNsw(argStr)
  argStr = (argStr or ""):match("^%s*(.-)%s*$") or ""
  local mode, rest = argStr:match("^(%S+)%s*(.-)$")
  mode = (mode or ""):lower()
  rest = (rest or ""):match("^%s*(.-)%s*$") or ""
  if mode == "" or mode == "status" or mode == "?" or mode == "help" then
    local run = NebbieDash._swRun or {}
    cecho("<green>[NebbieDash] Speedwalk: <white>" .. NebbieDash.swRunStatusLine() .. "\n")
    cecho("<grey>  <yellow>nsw pause<grey> | <yellow>nsw resume<grey> | <yellow>nsw skip<grey> | <yellow>nsw stop\n")
    cecho("<grey>  <yellow>nswui<grey> apre il pannello floating (path in profiles/ndashboard).\n")
    if mode == "help" or mode == "?" then
      cecho("<grey>Conferma passo: riga <white>Uscite:<grey> (o buio). Fail → pausa automatica.\n")
    end
    return
  end
  if mode == "pause" or mode == "pausa" then
    if not NebbieDash.swRunPause("manuale") then
      cecho("<orange>[NebbieDash] Nessuno speedwalk in corso da mettere in pausa.\n")
    end
    return
  end
  if mode == "resume" or mode == "riprendi" or mode == "continue" then
    local skip = rest:lower() == "skip" or rest:lower() == "salta"
    NebbieDash.swRunResume(skip)
    return
  end
  if mode == "skip" or mode == "salta" then
    NebbieDash.swRunResume(true)
    return
  end
  if mode == "stop" or mode == "abort" or mode == "cancel" then
    NebbieDash.swRunStop()
    return
  end
  cecho("<orange>[NebbieDash] Uso: nsw status|pause|resume|skip|stop\n")
end

function NebbieDash.cmdShowEq()
  local name = NebbieDash.currentChar
  if not name then
    cecho("<orange>[NebbieDash] Nessun personaggio rilevato ancora. Digita un comando in gioco, poi riprova.\n")
    return
  end
  local data = NebbieDash.getCharData(name)
  if not data.eqUpdated then
    cecho("<orange>[NebbieDash] Nessuna cache equip per " .. name .. " — esegui <yellow>nresync<orange> o <yellow>neq<orange>.\n")
  end
  NebbieDash.cmdResyncEq()
end

function NebbieDash.cmdShowAttrib()
  local name = NebbieDash.currentChar
  if not name then
    cecho("<orange>[NebbieDash] Nessun personaggio rilevato ancora. Digita un comando in gioco, poi riprova.\n")
    return
  end
  NebbieDash.cmdResyncAttrib()
end

function NebbieDash.cmdSetCharacter(name)
  if not name or name == "" then
    cecho("<orange>[NebbieDash] Uso: nchar NomePersonaggio\n")
    return
  end
  NebbieDash.setCurrentCharacter(name, true)
end

-- Comando di lancio da usare quando si clicca una spell attiva nel pannello
-- (vedi refreshDashboard): dipende dalla classe del personaggio corrente
-- (mago/chierico -> cast, sorcerer -> recall, psionico -> mind), non e'
-- deducibile dal nome della spell stesso, quindi va impostato una volta per
-- personaggio. Default "c" (cast) finche' non specificato.
function NebbieDash.cmdSetClass(prefix)
  prefix = (prefix or ""):lower():match("^%s*(.-)%s*$")
  if not NebbieDash.CAST_PREFIX[prefix] then
    cecho("<orange>[NebbieDash] Uso: nclass <c|r|m> (cast/recall/mind)\n")
    return
  end
  local name = NebbieDash.currentChar
  if not name then
    cecho("<orange>[NebbieDash] Nessun personaggio rilevato ancora.\n")
    return
  end
  NebbieDash.getCharData(name).castPrefix = prefix
  NebbieDash.saveStore()
  NebbieDash.refreshDashboard()
  cecho("<green>[NebbieDash] Comando di rilancio per " .. name .. " impostato su '" .. prefix .. "' (" .. NebbieDash.CAST_PREFIX[prefix] .. ").\n")
end

-- ---------------------------------------------------------------------------
-- Dashboard (miniconsole su bordo destro — MUDLET-WIKI-NOTES.md §6)
-- ---------------------------------------------------------------------------
-- Dashboard: bordo sinistro = solo Equip. Speedwalk → finestra floating `nswui`.
NebbieDash.guiWidthEquip = 260
NebbieDash.guiWidthRight = 0
NebbieDash.fontSize = 15
-- Le descrizioni oggetto sono spesso lunghe (es. "Un tubino rinforzato con
-- una grossa Union Jack (in condizioni eccellenti)") e vanno quasi sempre a
-- capo in un pannello laterale stretto; le tronchiamo per un colpo d'occhio
-- piu' pulito (il testo completo resta comunque visibile con `eq` normale).
NebbieDash.itemMaxLen = 42
-- Soglia (in tick) sotto la quale una spell attiva viene mostrata in rosso
-- invece che verde, per segnalare che sta per scadere. NOTA: riflette solo
-- il valore letto all'ultimo `nattrib`/`nresync`, NON un conto alla rovescia
-- in tempo reale — non conosciamo quanti secondi dura un tick sul server, e
-- senza quell'informazione non possiamo stimare il tempo residuo reale.
NebbieDash.spellWarnTicks = 5
-- Analogo a itemMaxLen ma per l'anteprima delle direzioni nel pannello
-- speedwalk (il comando eseguito al click usa comunque la lista completa,
-- solo l'anteprima a schermo viene troncata).
NebbieDash.speedwalkPreviewMaxLen = 96
NebbieDash.speedwalkNoteMaxLen = 96
-- Limite caratteri per l'auto-larghezza colonna destra.
NebbieDash.autoWidthRightMaxChars = 58
NebbieDash.autoWidthSidebarMaxWindowPct = 0.38
NebbieDash.autoWidthEquip = true
NebbieDash.autoWidthRight = true
NebbieDash.autoWidthMin = 180

function NebbieDash.truncate(s, maxLen)
  if not s or #s <= maxLen then return s end
  return s:sub(1, math.max(1, maxLen - 1)) .. "…"
end

-- A capo morbido per miniconsole (Mudlet non fa wrap da solo: righe troppo
-- lunghe vengono tagliate/nascoste). Preferisce virgola o spazio prima del limite.
function NebbieDash.wrapPanelText(s, maxLen)
  maxLen = maxLen or 80
  if maxLen < 8 then maxLen = 8 end
  local lines = {}
  local rest = (s or ""):match("^%s*(.-)%s*$")
  while rest and #rest > maxLen do
    local cut = maxLen
    local searchFrom = math.min(#rest, maxLen)
    local searchTo = math.max(1, searchFrom - 48)
    for i = searchFrom, searchTo, -1 do
      local c = rest:sub(i, i)
      if c == "," or c == " " then
        cut = i
        break
      end
    end
    local piece = rest:sub(1, cut):match("^%s*(.-)%s*$")
    if piece == "" then
      piece = rest:sub(1, maxLen)
      cut = maxLen
    end
    table.insert(lines, piece)
    rest = rest:sub(cut + 1):match("^%s*(.-)%s*$")
  end
  if rest and rest ~= "" then table.insert(lines, rest) end
  return lines
end

-- Colonne utili per il wrap (larghezza bordo / font meno indentazione "  " / "    ").
function NebbieDash.panelWrapCols(_side, indentCols)
  indentCols = indentCols or 0
  local w = NebbieDash.guiWidthEquip or 260
  local charW = (type(calcFontSize) == "function" and calcFontSize(NebbieDash.fontSize)) or 8
  if type(charW) == "table" then charW = charW[1] or 8 end
  charW = charW or 8
  if charW <= 0 then charW = 8 end
  return math.max(16, math.floor(w / charW) - indentCols - 1)
end

-- Costruisce l'elenco di righe da mostrare nel pannello equip: una riga per
-- ogni posizione nota in EQ_SLOT_ORDER (piu' EQ_SLOT_CLAN se showClanSlot),
-- marcata come vuota se nessun oggetto catturato da `eq` ha una posizione
-- corrispondente. Il confronto e' sul TESTO della posizione, case-insensitive
-- (mai sul numero di slot del gioco — vedi nota su EQ_SLOT_ORDER). Se due
-- posizioni condividono la stessa etichetta (es. le due collane), gli
-- oggetti catturati vengono assegnati in ordine di apparizione: non c'e' modo
-- di sapere quale dei due slot "identici" corrisponda a quale, ma nessun
-- oggetto viene perso o duplicato.
function NebbieDash.buildEquipRows(data)
  local pool = {}
  for _, entry in pairs(data.eq or {}) do
    local key = ((entry and entry.location) or "?"):lower():match("^%s*(.-)%s*$")
    pool[key] = pool[key] or {}
    table.insert(pool[key], entry)
  end
  local positions = {}
  for _, label in ipairs(NebbieDash.EQ_SLOT_ORDER) do table.insert(positions, label) end
  if NebbieDash.showClanSlot then table.insert(positions, NebbieDash.EQ_SLOT_CLAN) end

  local rows = {}
  for _, label in ipairs(positions) do
    local bucket = pool[label:lower()]
    local matched = bucket and table.remove(bucket, 1)
    table.insert(rows, { location = label, item = matched and matched.item or nil, empty = not matched })
  end
  -- Posizioni riportate dal gioco ma non presenti nell'elenco canonico sopra
  -- (mai osservate finora): mostrate comunque, per non nascondere dati reali.
  for _, bucket in pairs(pool) do
    for _, entry in ipairs(bucket) do
      table.insert(rows, { location = entry.location, item = entry.item, empty = false, unknown = true })
    end
  end
  return rows
end

function NebbieDash.guiVisible()
  return NebbieDash._guiCreated == true and NebbieDash._guiHidden ~= true
end

-- Legacy (pre-1.15.96 ripartizione Equip/Speedwalk): tenuti per nheights no-op / migrazione.
NebbieDash.guiRatios = { equip = 1.0, manualEquip = false }
NebbieDash.dividerPx = 4
-- Spessore maniglia verticale sul bordo destro della colonna Equip (drag → nwidth).
-- Lasciata libera: la MiniConsole Equip e' larga sideW - edge, cosi' la label
-- non resta sotto il console (invisibile / non cliccabile).
NebbieDash.equipEdgePx = 8
NebbieDash.GUI_WINDOWS = { "NebbieDashEquip" }
NebbieDash.ALL_GUI_ELEMENTS = {
  "NebbieDashEquip",
  "NebbieDashEquipEdge",
  -- Rimuovere residui di versioni precedenti:
  "NebbieDashSpeedwalks", "NebbieDashDivider",
}

function NebbieDash.estimateEquipContentLines(data)
  local lines = 1
  if not data or not data.eqUpdated then
    return lines + 1
  end
  for _, row in ipairs(NebbieDash.buildEquipRows(data)) do
    if row.empty then
      lines = lines + 1
    else
      lines = lines + 2
    end
  end
  return lines
end

function NebbieDash.estimateSpeedwalkContentLines()
  local lines = 1
  if #(NebbieDash.speedwalkItems or {}) == 0 and #(NebbieDash.speedwalks or {}) == 0 then
    return lines + 1
  end
  local descCols = NebbieDash.panelWrapCols("left", 0)
  local lineCols = NebbieDash.panelWrapCols("left", 2)
  local noteCols = NebbieDash.panelWrapCols("left", 4)
  for _, item in ipairs(NebbieDash.speedwalkItems or {}) do
    if item.kind == "section" then
      lines = lines + 1
    elseif item.kind == "walk" then
      if item.sectionKey and NebbieDash.isSpeedwalkSectionCollapsed(item.sectionKey) then
        -- nascosto
      else
        lines = lines + #NebbieDash.wrapPanelText(item.desc or "", descCols)
        lines = lines + #NebbieDash.wrapPanelText(item.dirString or "", lineCols)
        if item.note and item.note ~= "" then
          lines = lines + #NebbieDash.wrapPanelText(item.note, noteCols)
        end
      end
    end
  end
  if lines <= 1 and #(NebbieDash.speedwalks or {}) > 0 then
    for _, entry in ipairs(NebbieDash.speedwalks) do
      lines = lines + 1 + (entry.dirString and 1 or 0)
    end
  end
  return math.max(lines, 2)
end

function NebbieDash.computeSidebarEquipRatio(data)
  if NebbieDash.guiRatios and NebbieDash.guiRatios.manualEquip and NebbieDash.guiRatios.equip then
    return math.max(0.1, math.min(0.9, NebbieDash.guiRatios.equip))
  end
  local eqLines = NebbieDash.estimateEquipContentLines(data)
  local swLines = NebbieDash.estimateSpeedwalkContentLines()
  local total = math.max(1, eqLines + swLines)
  return math.max(0.12, math.min(0.88, eqLines / total))
end

function NebbieDash.canUseFloatingSidebar()
  return type(Adjustable) == "table" and type(Adjustable.Container) == "table"
    and type(Geyser) == "table" and type(Geyser.MiniConsole) == "table"
end

-- Package community (Edru): doppio-click su Adjustable.Container → UserWindow.
-- ATTENZIONE: mudlet.github.io serve uno STUB senza ScriptPackage (install
-- "ok" in Package Manager ma convertAdj assente) → NON usarlo.
-- Vendiamo una copia buona in deps/ sul nostro repo; fallback = raw GitHub Mudlet.
NebbieDash.CONVERT_TO_USERWINDOW_PKG = "convertToUserWindow"
NebbieDash.CONVERT_TO_USERWINDOW_URL =
  "https://raw.githubusercontent.com/" .. PKG_REPO .. "/main/deps/convertToUserWindow.mpackage"
NebbieDash.CONVERT_TO_USERWINDOW_URL_FALLBACK =
  "https://raw.githubusercontent.com/Mudlet/mudlet-package-repository/main/packages/convertToUserWindow.mpackage"
NebbieDash.CTUW_MAX_ATTEMPTS = 2

function NebbieDash.convertToUserWindowListed()
  if type(getPackageInfo) ~= "function" then return false end
  local v = getPackageInfo(NebbieDash.CONVERT_TO_USERWINDOW_PKG, "version")
  return v ~= nil and tostring(v) ~= ""
end

function NebbieDash.hasConvertToUserWindowPackage()
  -- Runtime reale: convertAdj.Init (script del package Edru).
  if type(convertAdj) == "table" and type(convertAdj.Init) == "function" then
    return true
  end
  return false
end

function NebbieDash.echoConvertToUserWindowManualInstall()
  cecho("<grey>Installazione manuale:\n")
  cecho("  <yellow>mpkg install convertToUserWindow\n")
  cecho("<grey>oppure:\n")
  cecho("<white>lua installPackage(\"" .. NebbieDash.CONVERT_TO_USERWINDOW_URL_FALLBACK .. "\")\n")
  cecho("<grey>Poi: doppio-click sulla barra titolo della finestra floating.\n")
  cecho("<grey>Preferenza: <white>auto_install_convert_to_userwindow = off"
    .. "<grey> in nebbie-dash-preferences.txt per non installare da soli.\n")
end

function NebbieDash.ctuwMarkGaveUp(reason)
  NebbieDash._ctuwGaveUp = true
  NebbieDash._ctuwInstallPending = nil
  NebbieDash._ctuwDownloadSaveTo = nil
  cecho("<red>[NebbieDash] convertToUserWindow: interrompo auto-install"
    .. (reason and (" (" .. tostring(reason) .. ")") or "") .. ".\n")
  NebbieDash.echoConvertToUserWindowManualInstall()
  cecho("<grey>─────────────────────────────────────\n")
end

function NebbieDash.onConvertToUserWindowInstalled(event, packageName)
  if packageName and packageName ~= NebbieDash.CONVERT_TO_USERWINDOW_PKG then return end
  NebbieDash._ctuwInstallPending = nil
  if type(tempTimer) == "function" then
    -- NON chiamare convertAdj.Init qui: il package lo fa gia' su sysInstall/
    -- sysLoadEvent, e Init ri-wrappa Adjustable.Container.new a ogni chiamata
    -- (rompe nidentui/nswui dopo qualche reload).
    tempTimer(1.0, function()
      if NebbieDash.hasConvertToUserWindowPackage() then
        NebbieDash._ctuwGaveUp = nil
        NebbieDash._ctuwInstallAttempt = 0
        cecho("<green>[NebbieDash] convertToUserWindow pronto su questo profilo. "
          .. "Doppio-click sulla barra titolo per staccare le finestre.\n")
        return
      end
      local attempt = NebbieDash._ctuwInstallAttempt or 1
      if NebbieDash._ctuwGaveUp or attempt >= (NebbieDash.CTUW_MAX_ATTEMPTS or 2) then
        NebbieDash.ctuwMarkGaveUp("package installato ma convertAdj assente")
        return
      end
      cecho("<orange>[NebbieDash] convertToUserWindow in Package Manager ma "
        .. "senza convertAdj (package stub?) — un retry con URL alternativo...\n")
      NebbieDash.installConvertToUserWindow({
        force = true,
        url = NebbieDash.CONVERT_TO_USERWINDOW_URL_FALLBACK,
      })
    end)
  else
    if NebbieDash.hasConvertToUserWindowPackage() then
      cecho("<green>[NebbieDash] convertToUserWindow installato su questo profilo.\n")
    else
      NebbieDash.ctuwMarkGaveUp("convertAdj assente dopo install")
    end
  end
end

function NebbieDash.ensureConvertToUserWindowHandlers()
  if NebbieDash._ctuwInstallHandlerReady then return end
  if type(registerAnonymousEventHandler) ~= "function" then return end
  registerAnonymousEventHandler("sysInstallPackage", "NebbieDash.onConvertToUserWindowInstalled")
  NebbieDash._ctuwInstallHandlerReady = true
end

function NebbieDash.ctuwDownloadPath()
  local home = (type(getMudletHomeDir) == "function" and getMudletHomeDir()) or "/tmp"
  local n = NebbieDash._ctuwInstallAttempt or 1
  return tostring(home):gsub("/+$", "")
    .. "/nebbie-dash-convertToUserWindow-" .. tostring(n) .. ".mpackage"
end

function NebbieDash.onCtuwDownloadDone(_, saveTo)
  if not NebbieDash._ctuwInstallPending then return end
  if saveTo ~= NebbieDash._ctuwDownloadSaveTo then return end
  NebbieDash._ctuwDownloadSaveTo = nil
  if type(installPackage) ~= "function" then
    NebbieDash.ctuwMarkGaveUp("installPackage non disponibile")
    return
  end
  cecho("<grey>[NebbieDash] Installo convertToUserWindow dal file scaricato...\n")
  local ok, err = pcall(installPackage, saveTo)
  if not ok then
    NebbieDash.ctuwMarkGaveUp("installPackage: " .. tostring(err))
  end
end

function NebbieDash.onCtuwDownloadError(_, msg, saveTo)
  if not NebbieDash._ctuwInstallPending then return end
  if saveTo and NebbieDash._ctuwDownloadSaveTo and saveTo ~= NebbieDash._ctuwDownloadSaveTo then
    return
  end
  NebbieDash._ctuwDownloadSaveTo = nil
  local attempt = NebbieDash._ctuwInstallAttempt or 1
  if attempt < (NebbieDash.CTUW_MAX_ATTEMPTS or 2) then
    cecho("<orange>[NebbieDash] Download CTUW fallito (" .. tostring(msg)
      .. ") — riprovo con URL alternativo...\n")
    NebbieDash._ctuwInstallPending = nil
    NebbieDash.installConvertToUserWindow({
      force = true,
      url = NebbieDash.CONVERT_TO_USERWINDOW_URL_FALLBACK,
    })
    return
  end
  NebbieDash.ctuwMarkGaveUp("download: " .. tostring(msg))
end

function NebbieDash.ensureCtuwDownloadHandlers()
  if NebbieDash._ctuwDownloadHandlersReady then return end
  if type(registerAnonymousEventHandler) ~= "function" then return end
  registerAnonymousEventHandler("sysDownloadDone", "NebbieDash.onCtuwDownloadDone")
  registerAnonymousEventHandler("sysDownloadError", "NebbieDash.onCtuwDownloadError")
  NebbieDash._ctuwDownloadHandlersReady = true
end

function NebbieDash.armCtuwInstallWatchdog()
  if type(tempTimer) ~= "function" then return end
  local attempt = NebbieDash._ctuwInstallAttempt or 1
  tempTimer(20, function()
    if NebbieDash._ctuwGaveUp then return end
    if not NebbieDash._ctuwInstallPending then return end
    if NebbieDash.hasConvertToUserWindowPackage() then
      NebbieDash._ctuwInstallPending = nil
      return
    end
    NebbieDash._ctuwInstallPending = nil
    NebbieDash._ctuwDownloadSaveTo = nil
    if attempt < (NebbieDash.CTUW_MAX_ATTEMPTS or 2) then
      cecho("<orange>[NebbieDash] convertToUserWindow non pronto dopo 20s — "
        .. "un retry...\n")
      NebbieDash.installConvertToUserWindow({
        force = true,
        url = NebbieDash.CONVERT_TO_USERWINDOW_URL_FALLBACK,
      })
    else
      NebbieDash.ctuwMarkGaveUp("timeout dopo " .. tostring(attempt) .. " tentativi")
    end
  end)
end

-- force=true: uninstall (se listed) poi reinstall. Mai oltre CTUW_MAX_ATTEMPTS.
function NebbieDash.installConvertToUserWindow(opts)
  opts = opts or {}
  local force = opts.force and true or false
  local url = opts.url or NebbieDash.CONVERT_TO_USERWINDOW_URL
  if NebbieDash.hasConvertToUserWindowPackage() and not force then
    return true
  end
  if NebbieDash._ctuwGaveUp and not opts.resetGaveUp then
    return false
  end
  if NebbieDash._ctuwInstallPending and not force then
    return false
  end
  local nextAttempt = (NebbieDash._ctuwInstallAttempt or 0) + 1
  if nextAttempt > (NebbieDash.CTUW_MAX_ATTEMPTS or 2) then
    NebbieDash.ctuwMarkGaveUp("max " .. tostring(NebbieDash.CTUW_MAX_ATTEMPTS) .. " tentativi")
    return false
  end
  if type(installPackage) ~= "function" then
    NebbieDash.ctuwMarkGaveUp("installPackage non disponibile")
    return false
  end

  NebbieDash.ensureConvertToUserWindowHandlers()
  NebbieDash.ensureCtuwDownloadHandlers()
  NebbieDash._ctuwInstallPending = true
  NebbieDash._ctuwInstallAttempt = nextAttempt
  NebbieDash._ctuwInstallStartedAt = os.time()

  local function startDownloadOrUrlInstall()
    if NebbieDash._ctuwGaveUp then return end
    NebbieDash.armCtuwInstallWatchdog()
    if type(downloadFile) == "function" and type(getMudletHomeDir) == "function" then
      local saveTo = NebbieDash.ctuwDownloadPath()
      NebbieDash._ctuwDownloadSaveTo = saveTo
      -- Evita "Couldn't save to the destination file" su file ancora aperto.
      pcall(function() os.remove(saveTo) end)
      cecho("<grey>[NebbieDash] Scarico <white>convertToUserWindow<grey> "
        .. "(tentativo " .. tostring(NebbieDash._ctuwInstallAttempt) .. ")...\n")
      local ok, err = pcall(downloadFile, saveTo, url)
      if not ok then
        NebbieDash._ctuwDownloadSaveTo = nil
        cecho("<orange>[NebbieDash] downloadFile fallita (" .. tostring(err)
          .. ") — provo installPackage(URL)...\n")
        local ok2, err2 = pcall(installPackage, url)
        if not ok2 then
          NebbieDash.ctuwMarkGaveUp("installPackage(URL): " .. tostring(err2))
        end
      end
      return
    end
    cecho("<grey>[NebbieDash] installPackage(URL) convertToUserWindow...\n")
    local ok, err = pcall(installPackage, url)
    if not ok then
      NebbieDash.ctuwMarkGaveUp("installPackage: " .. tostring(err))
    end
  end

  local listed = NebbieDash.convertToUserWindowListed()
  local broken = listed and not NebbieDash.hasConvertToUserWindowPackage()
  if listed and type(uninstallPackage) == "function" then
    cecho("<yellow>[NebbieDash] Disinstallo convertToUserWindow "
      .. (broken and "(senza convertAdj) " or "")
      .. "e reinstallo...\n")
    pcall(uninstallPackage, NebbieDash.CONVERT_TO_USERWINDOW_PKG)
    if type(tempTimer) == "function" then
      tempTimer(0.9, startDownloadOrUrlInstall)
    else
      startDownloadOrUrlInstall()
    end
  else
    cecho("\n<yellow>[NebbieDash] Installo <white>convertToUserWindow<yellow> "
      .. "su questo profilo (Mudlet: i package non sono condivisi tra profili)...\n")
    startDownloadOrUrlInstall()
  end
  return true
end

-- All'apertura profilo: se manca convertToUserWindow, installalo (default) o avvisa.
-- Il debounce 90s vale SOLO per i messaggi (Adjustable / auto-off), NON per
-- l'install CTUW: saltare l'install in silenzio era il bug visto in 1.15.97.
function NebbieDash.warnMissingWindowMoveDeps(force)
  local missingAdj = not (type(Adjustable) == "table" and type(Adjustable.Container) == "table")
  local missingCtuw = not NebbieDash.hasConvertToUserWindowPackage()
  if not missingAdj and not missingCtuw then return false end

  local announceMsg = force and true or false
  if not announceMsg then
    local t = os.time()
    if not (NebbieDash._windowMoveWarnAt and (t - NebbieDash._windowMoveWarnAt) < 90) then
      announceMsg = true
      NebbieDash._windowMoveWarnAt = t
    end
  else
    NebbieDash._windowMoveWarnAt = os.time()
  end

  if missingAdj and announceMsg then
    cecho("\n<orange>[NebbieDash] Manca <white>Adjustable.Container<orange> (Geyser). "
      .. "Aggiorna Mudlet (4.14+ consigliata).\n")
  end

  if not missingCtuw then
    return missingAdj
  end

  local auto = not (NebbieDash.prefs and NebbieDash.prefs.auto_install_convert_to_userwindow == false)
  if not auto then
    if announceMsg then
      cecho("\n<orange>[NebbieDash] Manca <white>convertToUserWindow<orange> "
        .. "(finestre staccabili). Auto-install disattivato.\n")
      NebbieDash.echoConvertToUserWindowManualInstall()
      cecho("<grey>─────────────────────────────────────\n")
    end
    return true
  end

  if NebbieDash._ctuwGaveUp and not force then
    return true
  end
  if force then
    NebbieDash._ctuwGaveUp = nil
    NebbieDash._ctuwInstallAttempt = 0
  end

  local brokenListed = NebbieDash.convertToUserWindowListed() and missingCtuw
  NebbieDash._ctuwInstallStartedAt = os.time()
  NebbieDash.installConvertToUserWindow({
    force = force or brokenListed or false,
    resetGaveUp = force and true or false,
  })
  return true
end

-- Chiamata su ogni boot (anche silenzioso): se manca CTUW, ritenta (max attempts).
function NebbieDash.maybeEnsureConvertToUserWindow()
  if NebbieDash.hasConvertToUserWindowPackage() then return end
  if NebbieDash._ctuwGaveUp then return end
  local auto = not (NebbieDash.prefs and NebbieDash.prefs.auto_install_convert_to_userwindow == false)
  if not auto then return end
  if NebbieDash._ctuwInstallPending then
    local started = NebbieDash._ctuwInstallStartedAt or 0
    if os.time() - started < 25 then return end
    NebbieDash._ctuwInstallPending = nil
    NebbieDash._ctuwDownloadSaveTo = nil
  end
  if (NebbieDash._ctuwInstallAttempt or 0) >= (NebbieDash.CTUW_MAX_ATTEMPTS or 2) then
    NebbieDash.ctuwMarkGaveUp("max tentativi gia' raggiunti")
    return
  end
  NebbieDash._ctuwInstallStartedAt = os.time()
  NebbieDash.installConvertToUserWindow({
    force = NebbieDash.convertToUserWindowListed() and true or false,
  })
end

function NebbieDash.effectiveSidebarMode()
  -- Dock (bordo sinistro Mudlet): unico layout supportato in produzione — il float
  -- Geyser non riceveva cecho() globale e lasciava pannelli neri vuoti.
  return "dock"
end

function NebbieDash.panelGeyser(win)
  if win == "NebbieDashEquip" then return NebbieDash._equipGeyser end
  if win == "NebbieDashSpeedwalks" then return NebbieDash._swGeyser end
  return nil
end

function NebbieDash.panelCecho(win, text)
  local g = NebbieDash.panelGeyser(win)
  if g and type(g.cecho) == "function" then
    g:cecho(text)
  else
    cecho(win, text)
  end
end

function NebbieDash.panelCechoLink(win, text, command, hint, paste)
  local g = NebbieDash.panelGeyser(win)
  if g and type(g.cechoLink) == "function" then
    g:cechoLink(text, command, hint, paste)
  else
    cechoLink(win, text, command, hint, paste)
  end
end

function NebbieDash.destroyFloatSidebarArtifacts()
  local wasFloat = NebbieDash._floatSidebarCreated or NebbieDash._sidebarContainer ~= nil
  if NebbieDash._sidebarContainer then
    if type(NebbieDash._sidebarContainer.delete) == "function" then
      pcall(function() NebbieDash._sidebarContainer:delete() end)
    elseif type(NebbieDash._sidebarContainer.hide) == "function" then
      pcall(function() NebbieDash._sidebarContainer:hide() end)
    end
  end
  -- Non cancellare NebbieDashEquip del dock sinistro: solo artefatti float.
  local names = { "NebbieDashSidebarContainer", "NebbieDashSpeedwalks", "NebbieDashDivider" }
  if wasFloat then table.insert(names, "NebbieDashEquip") end
  for _, name in ipairs(names) do
    if type(deleteWindow) == "function" then pcall(deleteWindow, name) end
  end
  NebbieDash._sidebarContainer = nil
  NebbieDash._equipGeyser = nil
  NebbieDash._swGeyser = nil
  NebbieDash._dividerLabel = nil
  NebbieDash._floatSidebarCreated = false
end

function NebbieDash.equipLocationCechoTag(location)
  local loc = (location or ""):lower():match("^%s*(.-)%s*$")
  if loc == "impugnato" or loc == "tenuto" then return "yellow" end
  if loc == "sulla schiena" then return "cyan" end
  if loc == "davanti agli occhi" then return "magenta" end
  return "green"
end

-- Miniconsole Mudlet/Geyser: solo tag cecho, non HTML (le <table> compaiono come testo grezzo).
function NebbieDash.renderEquipPanel(name, data)
  NebbieDash.panelCecho("NebbieDashEquip", "<cyan><b>Equip — " .. name .. "</b>\n")
  if not (data and data.eqUpdated) then
    NebbieDash.panelCecho("NebbieDashEquip",
      "<grey>(mai sincronizzato — esegui <yellow>neq<grey> o <yellow>nresync<grey>)\n")
    return
  end
  for idx, row in ipairs(NebbieDash.buildEquipRows(data)) do
    if row.empty then
      NebbieDash.panelCecho("NebbieDashEquip", string.format(
        "<grey>[%2d] <yellow>%s\n     <red><b>▢ VUOTO ▢</b>\n", idx, row.location))
    else
      local item = NebbieDash.truncate(row.item or "?", NebbieDash.itemMaxLen)
      local tag = NebbieDash.equipLocationCechoTag(row.location)
      NebbieDash.panelCecho("NebbieDashEquip", string.format(
        "<grey>[%2d] <%s>%s\n     <white>%s\n", idx, tag, row.location, item))
    end
  end
end

function NebbieDash.clearPanel(win)
  local g = NebbieDash.panelGeyser(win)
  if g and type(g.clear) == "function" then
    g:clear()
    return
  end
  if type(clearWindow) == "function" then
    pcall(clearWindow, win)
  end
end

function NebbieDash.applySidebarBorder()
  if not NebbieDash._guiCreated then return end
  if NebbieDash._guiHidden then
    setBorderLeft(0)
    return
  end
  setBorderLeft(NebbieDash.guiWidthEquip or 260)
end

function NebbieDash.maybeSanityResyncEq(charName)
  if not charName or charName == "" then return end
  if not (NebbieDash.prefs and NebbieDash.prefs.sanity_neq_on_login) then return end
  NebbieDash._sanityNeqForChar = NebbieDash._sanityNeqForChar or {}
  if NebbieDash._sanityNeqForChar[charName] then return end
  local data = NebbieDash.getCharData(charName)
  if not data.eqUpdated then return end
  if NebbieDash.countSlots(data.eq) > 0 then return end
  NebbieDash._sanityNeqForChar[charName] = true
  cecho("<yellow>[NebbieDash] Equip in cache vuoto per <white>" .. charName ..
    "<yellow> — invio automatico <white>eq<yellow> (sanity_neq_on_login).\n")
  send("eq")
  NebbieDash.startEqCapture()
end

function NebbieDash.teardownGui()
  NebbieDash._equipWidthDrag = nil
  if type(NebbieDash.stopEquipWidthDragPoll) == "function" then
    NebbieDash.stopEquipWidthDragPoll()
  end
  for _, w in ipairs(NebbieDash.ALL_GUI_ELEMENTS or {}) do
    if type(deleteWindow) == "function" then pcall(deleteWindow, w) end
  end
  if NebbieDash._sidebarContainer then
    if type(NebbieDash._sidebarContainer.delete) == "function" then
      pcall(function() NebbieDash._sidebarContainer:delete() end)
    elseif type(NebbieDash._sidebarContainer.hide) == "function" then
      pcall(function() NebbieDash._sidebarContainer:hide() end)
    end
  end
  NebbieDash._sidebarContainer = nil
  NebbieDash._equipGeyser = nil
  NebbieDash._swGeyser = nil
  NebbieDash._dividerLabel = nil
  NebbieDash._guiCreated = false
  NebbieDash._floatSidebarCreated = false
  NebbieDash._equipRatioDragReady = false
  NebbieDash._equipRatioDrag = nil
  NebbieDash._equipWidthDragReady = false
  NebbieDash._equipWidthDrag = nil
  NebbieDash._equipEdgeCreated = false
  NebbieDash.destroyChatWindow()
  NebbieDash.destroyIdentUiWindow()
  pcall(setBorderLeft, 0)
  pcall(setBorderRight, 0)
end

-- ---------------------------------------------------------------------------
-- Finestra floating chat: raccoglie say / gtell / clantell / tell / whisper /
-- ask / gossip / shout. Formati reali da act.comm.cpp (gtell/say/…) e canale
-- clan/casata (parallelo a gtell; non c'e' comando "clantell" in myst).
-- ---------------------------------------------------------------------------
NebbieDash.chatEnabled = true
NebbieDash._chatTrigs = NebbieDash._chatTrigs or {}
NebbieDash.CHAT_CHANNEL_COLORS = {
  say = "white",
  gossip = "yellow",
  gtell = "cyan",
  clantell = "orange",
  tell = "magenta",
  send = "violet",
  telep = "LightSkyBlue",
  think = "LightSteelBlue",
  sign = "LightCyan",
  whisper = "green",
  ask = "blue",
  shout = "red",
}
-- Etichette corte in nchat (gossip → gos).
NebbieDash.CHAT_CHANNEL_LABELS = {  -- pragma: allowlist secret
  gossip = "gos",
  gtell = "gt",
  clantell = "clan",
  telepathy = "telep",
  telep = "telep",
}

function NebbieDash.canUseChatWindow()
  return type(Adjustable) == "table" and type(Adjustable.Container) == "table"
    and type(Geyser) == "table" and type(Geyser.MiniConsole) == "table"
end

function NebbieDash.destroyChatWindow()
  if NebbieDash._chatContainer then
    if type(NebbieDash._chatContainer.hide) == "function" then
      pcall(function() NebbieDash._chatContainer:hide() end)
    end
    if type(NebbieDash._chatContainer.delete) == "function" then
      pcall(function() NebbieDash._chatContainer:delete() end)
    end
  end
  for _, name in ipairs({ "NebbieDashChatContainer", "NebbieDashChat" }) do
    if type(deleteWindow) == "function" then pcall(deleteWindow, name) end
  end
  NebbieDash._chatContainer = nil
  NebbieDash._chatGeyser = nil
  NebbieDash._chatCreated = false
  NebbieDash._chatHidden = false
end

function NebbieDash.chatConsoleCecho(text)
  local g = NebbieDash._chatGeyser
  if g and type(g.cecho) == "function" then
    g:cecho(text)
  elseif type(cecho) == "function" then
    cecho("NebbieDashChat", text)
  end
end

function NebbieDash.clearChatWindow()
  if NebbieDash._chatGeyser and type(NebbieDash._chatGeyser.clear) == "function" then
    pcall(function() NebbieDash._chatGeyser:clear() end)
  elseif type(clearWindow) == "function" then
    pcall(clearWindow, "NebbieDashChat")
  end
end

function NebbieDash.showChatWindow()
  if NebbieDash._chatContainer and type(NebbieDash._chatContainer.show) == "function" then
    pcall(function() NebbieDash._chatContainer:show() end)
  elseif type(showWindow) == "function" then
    pcall(showWindow, "NebbieDashChatContainer")
    pcall(showWindow, "NebbieDashChat")
  end
  NebbieDash._chatHidden = false
end

function NebbieDash.hideChatWindow()
  if NebbieDash._chatContainer and type(NebbieDash._chatContainer.hide) == "function" then
    pcall(function() NebbieDash._chatContainer:hide() end)
  elseif type(hideWindow) == "function" then
    pcall(hideWindow, "NebbieDashChatContainer")
    pcall(hideWindow, "NebbieDashChat")
  end
  NebbieDash._chatHidden = true
end

function NebbieDash.initChatWindow()
  if NebbieDash.chatEnabled == false then return end
  if not NebbieDash.canUseChatWindow() then
    cecho("<orange>[NebbieDash] Finestra chat non disponibile (serve Adjustable.Container / Geyser).\n")
    return
  end
  if NebbieDash._chatCreated and NebbieDash._chatContainer then
    NebbieDash.showChatWindow()
    return
  end
  NebbieDash.destroyChatWindow()
  local w, h = 440, 300
  NebbieDash._chatContainer = Adjustable.Container:new({
    name = "NebbieDashChatContainer",
    x = "-460",
    y = 40,
    width = w,
    height = h,
    titleText = "Nebbie — Chat",
    titleTxtColor = "white",
    adjLabelstyle = [[
      background-color: rgb(12, 12, 18);
      border: 2px solid rgb(70, 110, 70);
      border-radius: 6px;
    ]],
  })
  local pad = 4
  local titleH = 22
  NebbieDash._chatGeyser = Geyser.MiniConsole:new({
    name = "NebbieDashChat",
    x = pad,
    y = titleH,
    width = "100%-" .. tostring(pad * 2),
    height = "100%-" .. tostring(titleH + pad),
  }, NebbieDash._chatContainer)
  NebbieDash._chatGeyser:setColor(12, 12, 16, 255)
  if type(setMiniConsoleFontSize) == "function" then
    setMiniConsoleFontSize("NebbieDashChat", NebbieDash.fontSize or 10)
  end
  if type(enableScrollBar) == "function" then
    enableScrollBar("NebbieDashChat", true)
  end
  if type(setMaxLines) == "function" then
    setMaxLines("NebbieDashChat", 2000)
  end
  if type(NebbieDash._chatContainer.load) == "function" then
    pcall(function() NebbieDash._chatContainer:load() end)
  end
  NebbieDash._chatCreated = true
  NebbieDash._chatHidden = false
  NebbieDash.chatConsoleCecho(
    "<grey>Canali: say · gt · clan · tell · whisper · ask · gossip · shout\n"
      .. "Comandi: <yellow>nchat<grey> (toggle) · <yellow>nchat clear<grey> · <yellow>nchat off\n")
end

-- Parser canali chat (testo già senza colori Mudlet). Ordine: casi più specifici prima.
function NebbieDash.parseChatLine(text)
  text = NebbieDash.stripColors(text or ""):match("^%s*(.-)%s*$") or ""
  if text == "" then return nil end

  local msg = text:match("^Tu dici al gruppo '(.+)'%s*$")
  if msg then
    return { channel = "gtell", speaker = "Tu", message = msg, self = true }
  end
  -- Clantell / casata (parallelo a gtell; formati tipici IT se il canale e' attivo).
  msg = text:match("^Tu dici al clan '(.+)'%s*$")
  if msg then
    return { channel = "clantell", speaker = "Tu", message = msg, self = true }
  end
  msg = text:match("^Tu dici alla casata '(.+)'%s*$")
  if msg then
    return { channel = "clantell", speaker = "Tu", message = msg, self = true }
  end

  local target
  target, msg = text:match("^Tu dici a (.+) %(che e' AFK%) '(.+)'%s*$")
  if target and msg then
    return { channel = "tell", speaker = "Tu", target = target, message = msg, self = true, afk = true }
  end
  target, msg = text:match("^Tu dici a (.+) '(.+)'%s*$")
  if target and msg then
    return { channel = "tell", speaker = "Tu", target = target, message = msg, self = true }
  end

  -- Skill sending / messenger (skills.cpp do_sending): echo senza "Tu ".
  target, msg = text:match("^Mandi a (.+) %(che e' AFK%) il messaggio '(.+)'%s*$")
  if target and msg then
    return { channel = "send", speaker = "Tu", target = target, message = msg, self = true, afk = true }
  end
  target, msg = text:match("^Mandi a (.+) il messaggio '(.+)'%s*$")
  if target and msg then
    return { channel = "send", speaker = "Tu", target = target, message = msg, self = true }
  end

  -- telepathy (act.comm.cpp telepathy_deliver): "Tu mandi a … il pensiero".
  target, msg = text:match("^Tu mandi a (.+) il pensiero '(.+)'%s*$")
  if target and msg then
    return { channel = "telep", speaker = "Tu", target = target, message = msg, self = true }
  end

  -- Immortal think / " (do_commune): "Tu pensi :: '…'" oppure "Tu pensi || '…'".
  msg = text:match("^Tu pensi :: '(.+)'%s*$")
  if msg then
    return { channel = "think", speaker = "Tu", message = msg, self = true }
  end
  msg = text:match("^Tu pensi || '(.+)'%s*$")
  if msg then
    return { channel = "think", speaker = "Tu", message = msg, self = true, superni = true }
  end

  target, msg = text:match("^Tu sussurri a (.+), '(.+)'%s*$")
  if target and msg then
    return { channel = "whisper", speaker = "Tu", target = target, message = msg, self = true }
  end

  target, msg = text:match("^Tu chiedi a (.+), '(.+)'%s*$")
  if target and msg then
    return { channel = "ask", speaker = "Tu", target = target, message = msg, self = true }
  end

  msg = text:match("^Tu gridi '(.+)'%s*$")
  if msg then
    return { channel = "shout", speaker = "Tu", message = msg, self = true }
  end

  -- Skill sign (act.comm.cpp do_sign): echo parlante distinto da say.
  msg = text:match("^Tu hai detto '(.+)'%s*$")
  if msg then
    return { channel = "sign", speaker = "Tu", message = msg, self = true }
  end

  -- Gossip e say: stesso echo parlante "Tu dici '…'" (gossip ha $c0011).
  -- Distinguiamo con _pendingSelfGossip (sysDataSendRequest: gossip/gos).
  msg = text:match("^Tu dici '(.+)'%s*$")
  if msg then
    if NebbieDash._pendingSelfGossip then  -- pragma: allowlist secret
      NebbieDash._pendingSelfGossip = false  -- pragma: allowlist secret
      return { channel = "gossip", speaker = "Tu", message = msg, self = true }
    end
    return { channel = "say", speaker = "Tu", message = msg, self = true }
  end

  local who
  who, msg = text:match("^%[(.-)%] dice al gruppo '(.+)'%s*$")
  if who and msg then
    return { channel = "gtell", speaker = who, message = msg }
  end
  who, msg = text:match("^%[(.-)%] dice al clan '(.+)'%s*$")
  if who and msg then
    return { channel = "clantell", speaker = who, message = msg }
  end
  who, msg = text:match("^%[(.-)%] dice alla casata '(.+)'%s*$")
  if who and msg then
    return { channel = "clantell", speaker = who, message = msg }
  end
  who, msg = text:match("^%[(.-)%] vi dice '(.+)'%s*$")
  if who and msg then
    return { channel = "gossip", speaker = who, message = msg }
  end
  who, msg = text:match("^%[(.-)%] ti dice '(.+)'%s*$")
  if who and msg then
    return { channel = "tell", speaker = who, message = msg }
  end
  who, msg = text:match("^%[(.-)%] ti manda il messaggio '(.+)'%s*$")
  if who and msg then
    return { channel = "send", speaker = who, message = msg }
  end
  who, msg = text:match("^%[(.-)%] ti manda il pensiero '(.+)'%s*$")
  if who and msg then
    return { channel = "telep", speaker = who, message = msg }
  end
  -- Immortal think ricevuto: "::Nome:: '…'" / "||Nome|| '…'" (do_commune).
  who, msg = text:match("^::(.+):: '(.+)'%s*$")
  if who and msg then
    return { channel = "think", speaker = who, message = msg }
  end
  who, msg = text:match("^||(.+)|| '(.+)'%s*$")
  if who and msg then
    return { channel = "think", speaker = who, message = msg, superni = true }
  end
  who, msg = text:match("^%[(.-)%] ti sussurra '(.+)'%s*$")
  if who and msg then
    return { channel = "whisper", speaker = who, message = msg }
  end
  who, msg = text:match("^%[(.-)%] ti chiede '(.+)'%s*$")
  if who and msg then
    return { channel = "ask", speaker = who, message = msg }
  end
  who, msg = text:match("^%[(.-)%] grida '(.+)'%s*$")
  if who and msg then
    return { channel = "shout", speaker = who, message = msg }
  end
  -- Sign language room broadcast (solo se il ricevente capisce i segni).
  who, msg = text:match("^%[(.-)%], con i segni, dice '(.+)'%s*$")
  if who and msg then
    return { channel = "sign", speaker = who, message = msg }
  end
  who, msg = text:match("^%[(.-)%] dice '(.+)'%s*$")
  if who and msg then
    return { channel = "say", speaker = who, message = msg }
  end
  return nil
end

function NebbieDash.formatChatEcho(parsed)
  if not parsed then return nil end
  local color = NebbieDash.CHAT_CHANNEL_COLORS[parsed.channel] or "white"
  local who = parsed.speaker or "?"
  if parsed.self and parsed.target and parsed.target ~= "" then
    who = "Tu → " .. parsed.target
  end
  local chan = parsed.channel or "?"
  local labels = NebbieDash.CHAT_CHANNEL_LABELS or {}  -- pragma: allowlist secret
  chan = labels[chan] or chan
  return string.format("<%s>[%s]<white> %s: %s\n", color, chan, who, parsed.message or "")
end

-- True se il comando inviato e' gossip (anche abbreviazione gos / gossi…).
function NebbieDash.isGossipCommand(cmd)  -- pragma: allowlist secret
  local c = (cmd or ""):match("^%s*(.-)%s*$") or ""
  if c == "" then return false end
  local verb = (c:match("^(%S+)") or ""):lower()
  if verb == "" then return false end
  -- Prefisso di "gossip" lungo almeno 3 (gos, goss, gossip).
  if #verb >= 3 and ("gossip"):sub(1, #verb) == verb then
    return true
  end
  return false
end

function NebbieDash.appendChatParsed(parsed)
  if not parsed or NebbieDash.chatEnabled == false then return end
  if not NebbieDash._chatCreated then
    NebbieDash.initChatWindow()
  end
  if NebbieDash._chatHidden then return end
  local echo = NebbieDash.formatChatEcho(parsed)
  if echo then NebbieDash.chatConsoleCecho(echo) end
end

function NebbieDash.onChatCaptureLine()
  if NebbieDash.chatEnabled == false then return end
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  local parsed = NebbieDash.parseChatLine(text)
  if parsed then NebbieDash.appendChatParsed(parsed) end
end

function NebbieDash.teardownChatTriggers()
  for _, id in ipairs(NebbieDash._chatTrigs or {}) do
    if id then pcall(function() killTrigger(id) end) end
  end
  NebbieDash._chatTrigs = {}
end

function NebbieDash.installChatTriggers()
  NebbieDash.teardownChatTriggers()
  if NebbieDash.chatEnabled == false then return end
  if type(tempTrigger) ~= "function" then return end
  local patterns = {
    "Tu dici al gruppo '",
    "Tu dici al clan '",
    "Tu dici alla casata '",
    "Tu dici a ",
    "Mandi a ",
    "Tu mandi a ",
    "Tu sussurri a ",
    "Tu chiedi a ",
    "Tu gridi '",
    "Tu hai detto '",
    "Tu dici '",
    "] dice al gruppo '",
    "] dice al clan '",
    "] dice alla casata '",
    "] vi dice '",
    "] ti dice '",
    "] ti manda il messaggio '",
    "] ti manda il pensiero '",
    "] ti sussurra '",
    "] ti chiede '",
    "] grida '",
    "], con i segni, dice '",
    "] dice '",
    -- think immortali/superni (un solo trigger a canale: copre self e ricevuto)
    ":: '",
    "|| '",
  }
  for _, pat in ipairs(patterns) do
    local id = tempTrigger(pat, [[NebbieDash.onChatCaptureLine()]])
    table.insert(NebbieDash._chatTrigs, id)
  end
end

function NebbieDash.cmdChat(argStr)
  argStr = (argStr or ""):match("^%s*(.-)%s*$") or ""
  local mode = argStr:lower()
  if mode == "" or mode == "toggle" then
    if not NebbieDash._chatCreated then
      NebbieDash.chatEnabled = true
      NebbieDash.prefs = NebbieDash.prefs or {}
      NebbieDash.prefs.chat_window = true
      NebbieDash.savePreferencesFile()
      NebbieDash.initChatWindow()
      NebbieDash.installChatTriggers()
      cecho("<green>[NebbieDash] Finestra chat aperta (<yellow>nchat clear<green> / <yellow>nchat off<green>).\n")
      return
    end
    if NebbieDash._chatHidden then
      NebbieDash.showChatWindow()
      cecho("<green>[NebbieDash] Finestra chat mostrata.\n")
    else
      NebbieDash.hideChatWindow()
      cecho("<grey>[NebbieDash] Finestra chat nascosta (<yellow>nchat<grey> per riaprire).\n")
    end
    return
  end
  if mode == "on" or mode == "show" then
    NebbieDash.chatEnabled = true
    NebbieDash.prefs = NebbieDash.prefs or {}
    NebbieDash.prefs.chat_window = true
    NebbieDash.savePreferencesFile()
    NebbieDash.initChatWindow()
    NebbieDash.installChatTriggers()
    NebbieDash.showChatWindow()
    cecho("<green>[NebbieDash] Chat window on.\n")
    return
  end
  if mode == "off" or mode == "hide" then
    NebbieDash.hideChatWindow()
    if mode == "off" then
      NebbieDash.chatEnabled = false
      NebbieDash.prefs = NebbieDash.prefs or {}
      NebbieDash.prefs.chat_window = false
      NebbieDash.savePreferencesFile()
      NebbieDash.teardownChatTriggers()
      cecho("<grey>[NebbieDash] Chat window off (preferenza salvata).\n")
    else
      cecho("<grey>[NebbieDash] Chat window nascosta.\n")
    end
    return
  end
  if mode == "clear" or mode == "cls" then
    NebbieDash.clearChatWindow()
    cecho("<green>[NebbieDash] Chat window svuotata.\n")
    return
  end
  cecho("<orange>[NebbieDash] Uso: <yellow>nchat<orange> | <yellow>nchat on|off|clear\n")
  cecho("<grey>Raccoglie: say, gt/gtell, clantell/casata, tell, whisper, ask, gossip, shout.\n")
end

-- ---------------------------------------------------------------------------
-- Achievement per toon (port da Nebbie Achievement): nach / nachievements.
-- File: ndashboard/achievement/<PG>.lua (migra da getMudletHomeDir()/achievement).
-- ---------------------------------------------------------------------------
NebbieDash._ach = NebbieDash._ach or {
  dati = {},
  vista = { pg = nil, cat = "Tutte", ordine = "perc", completi = false, page = 1, soglia = nil },
  lettura = nil,
  visible = false,
  created = false,
  trigIds = {},
  keyId = nil,
  endTimer = nil,
}

NebbieDash.ACH_CATEGORIES = { "Tutte", "Race", "Boss", "Skill", "Quest", "Other" }
-- Default; sovrascritto da prefs ach_page_size in loadPreferences (default 15).
NebbieDash.ACH_PAGE_SIZE = 15
-- Porta su cui e' lecito raccogliere achievement (prefs ach_port; 0 = tutte).
NebbieDash.ACH_COLLECT_PORT = 4000

function NebbieDash.achPageSize()
  local n = tonumber(NebbieDash.prefs and NebbieDash.prefs.ach_page_size)
    or tonumber(NebbieDash.ACH_PAGE_SIZE)
    or 15
  if n < 5 then n = 5 end
  if n > 50 then n = 50 end
  return math.floor(n)
end

-- Porta richiesta per raccogliere (default 4000). 0 = nessuna restrizione.
function NebbieDash.achCollectPort()
  local n = tonumber(NebbieDash.prefs and NebbieDash.prefs.ach_port)
  if n == nil then n = tonumber(NebbieDash.ACH_COLLECT_PORT) or 4000 end
  if n < 0 then n = 0 end
  if n > 65535 then n = 65535 end
  return math.floor(n)
end

-- host, port, connected da Mudlet getConnectionInfo (se disponibile).
function NebbieDash.achGetConnectionInfo()
  if type(getConnectionInfo) ~= "function" then
    return nil, nil, nil
  end
  local ok, host, port, connected = pcall(getConnectionInfo)
  if not ok then return nil, nil, nil end
  return host, tonumber(port), connected
end

-- true solo se la connessione corrente e' sulla porta ammessa (es. 4000).
-- Porta 4002 (test) e altre: niente collect/refresh/live/parse.
function NebbieDash.achCollectAllowed()
  local want = NebbieDash.achCollectPort()
  if want == 0 then return true, 0, "any" end
  local host, port = NebbieDash.achGetConnectionInfo()
  if port == nil then
    return false, nil, "unknown"
  end
  if port == want then
    return true, port, host
  end
  return false, port, host
end

function NebbieDash.achRefuseCollectMsg(action)
  local want = NebbieDash.achCollectPort()
  local _, port = NebbieDash.achGetConnectionInfo()
  local cur = port and tostring(port) or "?"
  cecho(string.format(
    "<orange>[NebbieDash] Ach: %s solo su porta <yellow>%d<orange> (ora: <white>%s<orange>). Prefs: ach_port.\n",
    tostring(action or "raccolta"), want, cur))
end

function NebbieDash.achState()
  NebbieDash._ach = NebbieDash._ach or {
    dati = {},
    vista = { pg = nil, cat = "Tutte", ordine = "perc", completi = false, page = 1, soglia = nil },
    lettura = nil, visible = false, created = false, trigIds = {},
  }
  local st = NebbieDash._ach
  st.dati = st.dati or {}
  st.vista = st.vista or { pg = nil, cat = "Tutte", ordine = "perc", completi = false, page = 1, soglia = nil }
  if st.vista.page == nil then st.vista.page = 1 end
  st.trigIds = st.trigIds or {}
  return st
end

function NebbieDash.achActivePg()
  local name = NebbieDash.currentChar
  if name and name ~= "" then return name end
  return nil
end

function NebbieDash.achTrim(s)
  return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

function NebbieDash.achParseNum(s)
  return tonumber((tostring(s or ""):gsub("%.", ""))) or 0
end

function NebbieDash.achFmtNum(n)
  local s = tostring(math.floor(n or 0))
  local r = s:reverse():gsub("(%d%d%d)", "%1."):reverse()
  return (r:gsub("^%.", ""))
end

-- Contatore senza singolare/plurale: "Re Salomone ucciso" ~ "Re Salomone uccisi"
function NebbieDash.achCounterKey(cat, cont)
  local w = {}
  for p in tostring(cont or ""):lower():gmatch("%S+") do
    w[#w + 1] = (#p > 3) and p:gsub("[aeio]$", "") or p
  end
  return tostring(cat or "") .. "|" .. table.concat(w, " ")
end

function NebbieDash.achDir()
  return NebbieDash.configPath("achievement")
end

function NebbieDash.achFile(pg)
  return NebbieDash.achDir() .. "/" .. tostring(pg) .. ".lua"
end

function NebbieDash.ensureAchDir()
  if type(NebbieDash.ensureConfigDir) == "function" then
    NebbieDash.ensureConfigDir()
  end
  local d = NebbieDash.achDir()
  if type(lfs) == "table" and type(lfs.mkdir) == "function" then
    pcall(lfs.mkdir, d)
  end
  return d
end

function NebbieDash.achLegacyPaths(pg)
  local out = {}
  if type(getMudletHomeDir) == "function" then
    local home = getMudletHomeDir()
    if home and home ~= "" then
      out[#out + 1] = home .. "/achievement/" .. pg .. ".lua"
    end
  end
  if type(NebbieDash.mudletProfileHome) == "function" then
    local ph = NebbieDash.mudletProfileHome()
    if ph and ph ~= "" then
      out[#out + 1] = ph .. "/achievement/" .. pg .. ".lua"
    end
  end
  return out
end

function NebbieDash.achMigrateLegacyIfNeeded(pg)
  if not pg or pg == "" then return end
  NebbieDash.ensureAchDir()
  local newPath = NebbieDash.achFile(pg)
  if type(io.exists) == "function" and io.exists(newPath) then return end
  local fcheck = io.open(newPath, "rb")
  if fcheck then fcheck:close(); return end
  for _, oldPath in ipairs(NebbieDash.achLegacyPaths(pg)) do
    local rf = io.open(oldPath, "rb")
    if rf then
      local content = rf:read("*a")
      rf:close()
      local wf = io.open(newPath, "wb")
      if wf then
        wf:write(content or "")
        wf:close()
        cecho("<yellow>[NebbieDash] Ach: migrato <white>" .. oldPath ..
          "<yellow> -> ndashboard/achievement/\n")
      end
      return
    end
  end
end

function NebbieDash.achLoad(pg)
  if not pg or pg == "" then return nil end
  local st = NebbieDash.achState()
  NebbieDash.achMigrateLegacyIfNeeded(pg)
  local t = {}
  if type(table.load) == "function" then
    local ok = pcall(table.load, NebbieDash.achFile(pg), t)
    if ok and type(t.lista) == "table" then
      st.dati[pg] = t
    end
  end
  st.dati[pg] = st.dati[pg] or { lista = {} }
  st.dati[pg].lista = st.dati[pg].lista or {}
  return st.dati[pg]
end

function NebbieDash.achSave(pg)
  local st = NebbieDash.achState()
  local d = pg and st.dati[pg]
  if not d then return end
  NebbieDash.ensureAchDir()
  d.aggiornato = os.date("%Y-%m-%d %H:%M")
  if type(table.save) == "function" then
    pcall(table.save, NebbieDash.achFile(pg), d)
  end
end

function NebbieDash.achKnownPgs()
  local out, seen = {}, {}
  local dir = NebbieDash.achDir()
  if type(lfs) == "table" and type(lfs.dir) == "function" then
    pcall(function()
      for f in lfs.dir(dir) do
        local n = tostring(f):match("^(.+)%.lua$")
        if n and not seen[n] then
          seen[n] = true
          out[#out + 1] = n
        end
      end
    end)
  end
  local active = NebbieDash.achActivePg()
  if active and not seen[active] then
    out[#out + 1] = active
  end
  table.sort(out)
  return out
end

function NebbieDash.achParseListLine(rawLine, state)
  state = state or {}
  local l = NebbieDash.achTrim(NebbieDash.stripColors(rawLine or ""))
  local cat = l:match("^%-%-%-+%s+(%a+)%s+Achievements%s+%-%-%-+%s*$")
  if cat then
    state.cat = cat
    state.nuove = (state.nuove or 0) + 1
    return true, "cat"
  end
  local n, nome, p, m, cont = l:match("^%[%s*(%d+)%]%s+(.-)%s+([%d%.]+)/([%d%.]+)%s+(.-)%s*$")
  if n then
    state.nuove = (state.nuove or 0) + 1
    state.lista = state.lista or {}
    local nomeT = NebbieDash.achTrim(nome)
    state.lista[nomeT] = {
      num = tonumber(n),
      nome = nomeT,
      cat = state.cat or "",
      prog = NebbieDash.achParseNum(p),
      max = NebbieDash.achParseNum(m),
      cont = NebbieDash.achTrim(cont),
      t = os.time(),
    }
    return true, "row"
  end
  return false
end

-- Durante refresh silenzioso (login): togli la riga corrente dal main.
-- Prima il messaggio diceva "in silenzio" ma lo scroll restava visibile.
function NebbieDash.achIsSilentRead()
  local st = NebbieDash.achState()
  if st.silentRefresh then return true end
  if st.lettura and st.lettura.silent then return true end
  return false
end

function NebbieDash.achGagIfSilent()
  if not NebbieDash.achIsSilentRead() then return false end
  if type(deleteLine) == "function" then
    pcall(deleteLine)
    return true
  end
  return false
end

function NebbieDash.achBeginRead()
  local st = NebbieDash.achState()
  local pg = NebbieDash.achActivePg()
  if not NebbieDash.achCollectAllowed() then
    -- Non memorizzare dump da porte non ammesse (es. 4002).
    -- Non spegnere silentRefresh: altrimenti lo scroll riparte in chiaro.
    st.lettura = nil
    return
  end
  if not pg then
    -- Dopo npackageupdate il PG puo' essere nil per un attimo: NON azzerare
    -- silentRefresh, altrimenti achievements all esce in chiaro.
    st.lettura = nil
    if not st.silentRefresh then
      cecho("<orange>[NebbieDash] Ach: nessun PG attivo — attendi il prompt o nchar.\n")
    end
    return
  end
  st.lettura = { pg = pg, cat = "", lista = {}, nuove = 0, silent = st.silentRefresh and true or false }
end

function NebbieDash.achFinishRead()
  local st = NebbieDash.achState()
  local r = st.lettura
  local wasSilent = st.silentRefresh or (r and r.silent)
  st.lettura = nil
  st.silentRefresh = false
  if st.endTimer and type(killTimer) == "function" then
    pcall(killTimer, st.endTimer)
  end
  st.endTimer = nil
  if not (r and r.pg and type(r.lista) == "table" and next(r.lista)) then return end
  local d = NebbieDash.achLoad(r.pg)
  d.lista = r.lista
  NebbieDash.achSave(r.pg)
  local n = 0
  for _ in pairs(r.lista) do n = n + 1 end
  if wasSilent then
    cecho(string.format(
      "<grey>[NebbieDash] Ach: %s aggiornato (%d), output nascosto.\n", r.pg, n))
  else
    cecho(string.format(
      "\n<cyan>[NebbieDash] Ach: <yellow>%s<cyan>: %d achievement memorizzati.\n",
      r.pg, n))
  end
  if st.visible then NebbieDash.achDraw() end
  if type(NebbieDash.achSyncPushToon) == "function" then
    NebbieDash.achSyncPushToon(r.pg, { quiet = true })
  end
end

function NebbieDash.achUpdateLive(cat, nome, prog, maxv)
  if not NebbieDash.achCollectAllowed() then return end
  local pg = NebbieDash.achActivePg()
  if not pg then return end
  nome = NebbieDash.achTrim(nome)
  if nome == "" then return end
  local st = NebbieDash.achState()
  local d = st.dati[pg] or NebbieDash.achLoad(pg)
  local v = d.lista[nome]
  if not v then
    v = { nome = nome, cat = cat, cont = "", max = maxv }
    d.lista[nome] = v
  end
  v.prog, v.max, v.t = prog, maxv, os.time()
  if v.cat == nil or v.cat == "" then v.cat = cat end
  if v.cont ~= "" then
    local k = NebbieDash.achCounterKey(v.cat, v.cont)
    for _, x in pairs(d.lista) do
      if x ~= v and x.cont ~= "" and NebbieDash.achCounterKey(x.cat, x.cont) == k
          and x.prog < x.max then
        x.prog = math.min(prog, x.max)
      end
    end
  end
  NebbieDash.achSave(pg)
  if st.visible then NebbieDash.achDraw() end
  if type(NebbieDash.achScheduleSyncPush) == "function" then
    NebbieDash.achScheduleSyncPush(pg)
  end
end

function NebbieDash.achScheduleSyncPush(pg)
  if not pg or pg == "" then return end
  if type(NebbieDash.achSyncEnabled) ~= "function" or not NebbieDash.achSyncEnabled() then
    return
  end
  local st = NebbieDash.achState()
  st.pushPending = pg
  if st.pushTimer and type(killTimer) == "function" then
    pcall(killTimer, st.pushTimer)
  end
  if type(tempTimer) ~= "function" then
    NebbieDash.achSyncPushToon(pg, { quiet = true })
    return
  end
  st.pushTimer = tempTimer(20, function()
    local s = NebbieDash.achState()
    s.pushTimer = nil
    local who = s.pushPending
    s.pushPending = nil
    if who then NebbieDash.achSyncPushToon(who, { quiet = true }) end
  end)
end

function NebbieDash.achOnPrompt()
  local st = NebbieDash.achState()
  if st.lettura then
    tempTimer(0.2, function()
      if NebbieDash.achState().lettura then
        NebbieDash.achFinishRead()
      end
    end)
  end
end

function NebbieDash.achOnCharacterChanged(name)
  local st = NebbieDash.achState()
  if name and name ~= "" then
    if st.visible then
      st.vista.pg = name
      NebbieDash.achLoad(name)
      NebbieDash.achDraw()
    end
    if type(NebbieDash.achMaybeAutoOnLogin) == "function" then
      NebbieDash.achMaybeAutoOnLogin(name, "char")
    end
  end
end

-- Un elemento per contatore: prossimo scalino.
-- opts.ignoreSoglia: non filtrare per vista.soglia (serve per elenco bottoni).
function NebbieDash.achBuildRows(pg, opts)
  opts = opts or {}
  local st = NebbieDash.achState()
  local d = st.dati[pg] or NebbieDash.achLoad(pg)
  local gruppi = {}
  for _, v in pairs(d.lista or {}) do
    local k = (v.cont and v.cont ~= "") and NebbieDash.achCounterKey(v.cat, v.cont)
      or ("nome|" .. tostring(v.nome))
    local g = gruppi[k] or { voci = {} }
    gruppi[k] = g
    g.voci[#g.voci + 1] = v
  end
  local sogliaFiltro = nil
  if not opts.ignoreSoglia then
    sogliaFiltro = tonumber(st.vista.soglia)
  end
  local out = {}
  for _, g in pairs(gruppi) do
    table.sort(g.voci, function(a, b) return (a.max or 0) < (b.max or 0) end)
    local prossimo, fatti = nil, 0
    for _, v in ipairs(g.voci) do
      if (v.prog or 0) >= (v.max or 0) then
        fatti = fatti + 1
      elseif not prossimo then
        prossimo = v
      end
    end
    local v = prossimo or g.voci[#g.voci]
    if v and (st.vista.cat == "Tutte" or v.cat == st.vista.cat)
        and (prossimo or st.vista.completi) then
      if sogliaFiltro and (tonumber(v.max) or 0) ~= sogliaFiltro then
        -- skip: altra soglia
      else
        out[#out + 1] = {
          v = v,
          scalino = fatti + (prossimo and 1 or 0),
          tot = #g.voci,
          completo = not prossimo,
          perc = (v.max or 0) > 0 and math.min((v.prog or 0) / v.max, 1) or 0,
          mancano = math.max((v.max or 0) - (v.prog or 0), 0),
        }
      end
    end
  end
  table.sort(out, function(a, b)
    if a.completo ~= b.completo then return not a.completo end
    if st.vista.ordine == "mancano" then
      if a.mancano ~= b.mancano then return a.mancano < b.mancano end
    elseif a.perc ~= b.perc then
      return a.perc > b.perc
    end
    return tostring(a.v.nome) < tostring(b.v.nome)
  end)
  return out, d
end

-- Soglie (max) presenti nella vista corrente (cat/completi), ordinate.
function NebbieDash.achListSoglie(pg)
  local rows = NebbieDash.achBuildRows(pg, { ignoreSoglia = true })
  local seen, out = {}, {}
  for _, r in ipairs(rows) do
    local m = tonumber(r.v and r.v.max) or 0
    if m > 0 and not seen[m] then
      seen[m] = true
      out[#out + 1] = m
    end
  end
  table.sort(out)
  return out
end

function NebbieDash.achBar(perc, larg)
  larg = larg or 20
  local pieni = math.floor((perc or 0) * larg + 0.5)
  if pieni < 0 then pieni = 0 end
  if pieni > larg then pieni = larg end
  local col = perc >= 0.75 and "<green>" or (perc >= 0.4 and "<gold>" or "<grey>")
  -- Blocchi pieni/vuoti (leggibili in MiniConsole Mudlet).
  return col .. string.rep("█", pieni) .. "<dim_grey>" .. string.rep("░", larg - pieni) .. "<reset>"
end

function NebbieDash.canUseAchWindow()
  return type(Adjustable) == "table" and type(Adjustable.Container) == "table"
    and type(Geyser) == "table" and type(Geyser.MiniConsole) == "table"
end

function NebbieDash.destroyAchWindow()
  local st = NebbieDash.achState()
  if st.container then
    if type(st.container.hide) == "function" then
      pcall(function() st.container:hide() end)
    end
    if type(st.container.delete) == "function" then
      pcall(function() st.container:delete() end)
    end
  end
  for _, name in ipairs({ "NebbieDashAchContainer", "NebbieDashAch" }) do
    if type(deleteWindow) == "function" then pcall(deleteWindow, name) end
  end
  st.container = nil
  st.console = nil
  st.created = false
  st.visible = false
end

function NebbieDash.achCecho(text)
  local g = NebbieDash.achState().console
  if g and type(g.cecho) == "function" then
    pcall(function() g:cecho(text) end)
  end
end

function NebbieDash.achCechoLink(text, command, hint)
  local g = NebbieDash.achState().console
  if g and type(g.cechoLink) == "function" then
    pcall(function() g:cechoLink(text, command, hint or "", true) end)
  elseif type(cechoLink) == "function" then
    pcall(cechoLink, "NebbieDashAch", text, command, hint or "", true)
  end
end

function NebbieDash.achButton(label, active, command, hint)
  if active then
    NebbieDash.achCechoLink("<black:yellow> " .. label .. " <reset>", command, hint)
  else
    NebbieDash.achCechoLink("<cyan>" .. label .. "<reset>", command, hint)
  end
  NebbieDash.achCecho(" ")
end

function NebbieDash.initAchWindow()
  local st = NebbieDash.achState()
  if not NebbieDash.canUseAchWindow() then
    cecho("<orange>[NebbieDash] Ach: finestra non disponibile (Adjustable/Geyser).\n")
    return false
  end
  if st.created and st.container then
    if type(st.container.show) == "function" then
      pcall(function() st.container:show() end)
    end
    st.visible = true
    return true
  end
  NebbieDash.destroyAchWindow()
  st.container = Adjustable.Container:new({
    name = "NebbieDashAchContainer",
    x = "20%",
    y = "8%",
    width = 640,
    height = 560,
    titleText = "Nebbie — Achievement",
    titleTxtColor = "white",
    adjLabelstyle = [[
      background-color: rgb(12, 12, 18);
      border: 2px solid rgb(90, 90, 40);
      border-radius: 6px;
    ]],
  })
  local pad, titleH = 4, 22
  st.console = Geyser.MiniConsole:new({
    name = "NebbieDashAch",
    x = pad,
    y = titleH,
    width = "100%-" .. tostring(pad * 2),
    height = "100%-" .. tostring(titleH + pad),
  }, st.container)
  st.console:setColor(12, 12, 16, 255)
  if type(setMiniConsoleFontSize) == "function" then
    setMiniConsoleFontSize("NebbieDashAch", NebbieDash.fontSize or 10)
  end
  if type(enableScrollBar) == "function" then
    enableScrollBar("NebbieDashAch", true)
  end
  if type(setMaxLines) == "function" then
    setMaxLines("NebbieDashAch", 5000)
  end
  if type(st.container.load) == "function" then
    pcall(function() st.container:load() end)
  end
  st.created = true
  st.visible = true
  return true
end

function NebbieDash.achSetVistaPg(pg)
  local st = NebbieDash.achState()
  st.vista.pg = pg
  st.vista.page = 1
  -- Soglia puo' non esistere sul nuovo PG: tornera' a Tutte in draw se serve.
  NebbieDash.achLoad(pg)
  NebbieDash.achDraw()
end

function NebbieDash.achSetVistaCat(cat)
  local st = NebbieDash.achState()
  st.vista.cat = cat
  st.vista.page = 1
  NebbieDash.achDraw()
end

function NebbieDash.achSetVistaOrdine(ord)
  local st = NebbieDash.achState()
  st.vista.ordine = ord
  st.vista.page = 1
  NebbieDash.achDraw()
end

function NebbieDash.achSetVistaSoglia(soglia)
  local st = NebbieDash.achState()
  if soglia == nil or soglia == "" or soglia == "Tutte" or soglia == "tutte" then
    st.vista.soglia = nil
  else
    st.vista.soglia = tonumber(soglia)
  end
  st.vista.page = 1
  NebbieDash.achDraw()
end

function NebbieDash.achToggleCompleti()
  local st = NebbieDash.achState()
  st.vista.completi = not st.vista.completi
  st.vista.page = 1
  NebbieDash.achDraw()
end

function NebbieDash.achGotoPage(n)
  local st = NebbieDash.achState()
  st.vista.page = math.max(1, tonumber(n) or 1)
  NebbieDash.achDraw()
end

function NebbieDash.achPage(delta)
  local st = NebbieDash.achState()
  st.vista.page = math.max(1, (st.vista.page or 1) + (tonumber(delta) or 0))
  NebbieDash.achDraw()
end

function NebbieDash.achRequestRefresh()
  if not NebbieDash.achCollectAllowed() then
    NebbieDash.achRefuseCollectMsg("refresh")
    return false
  end
  send("achievements all", false)
  return true
end

function NebbieDash.achDraw()
  local st = NebbieDash.achState()
  if not st.console then return end
  if type(st.console.clear) == "function" then
    pcall(function() st.console:clear() end)
  elseif type(clearWindow) == "function" then
    pcall(clearWindow, "NebbieDashAch")
  end
  local pgs = NebbieDash.achKnownPgs()
  st.vista.pg = st.vista.pg or NebbieDash.achActivePg() or pgs[1]
  local pg = st.vista.pg
  local active = NebbieDash.achActivePg()
  NebbieDash.achCecho("<grey>PG: ")
  for _, p in ipairs(pgs) do
    NebbieDash.achButton(p, p == pg,
      string.format("NebbieDash.achSetVistaPg(%q)", p),
      "achievement di " .. p)
  end
  NebbieDash.achCecho("\n<grey>tipo: ")
  for _, c in ipairs(NebbieDash.ACH_CATEGORIES) do
    NebbieDash.achButton(c, st.vista.cat == c,
      string.format("NebbieDash.achSetVistaCat(%q)", c))
  end
  -- Soglie disponibili (max dello scalino mostrato), derivate dai dati.
  local soglie = pg and NebbieDash.achListSoglie(pg) or {}
  if st.vista.soglia then
    local okS = false
    for _, m in ipairs(soglie) do
      if m == st.vista.soglia then okS = true; break end
    end
    if not okS then st.vista.soglia = nil end
  end
  NebbieDash.achCecho("\n<grey>soglia: ")
  NebbieDash.achButton("Tutte", st.vista.soglia == nil,
    [[NebbieDash.achSetVistaSoglia(nil)]], "tutte le soglie")
  for _, m in ipairs(soglie) do
    NebbieDash.achButton(NebbieDash.achFmtNum(m), st.vista.soglia == m,
      string.format("NebbieDash.achSetVistaSoglia(%d)", m),
      "solo achievement con obiettivo " .. NebbieDash.achFmtNum(m))
  end
  NebbieDash.achCecho("\n<grey>ordine: ")
  NebbieDash.achButton("% completamento", st.vista.ordine == "perc",
    [[NebbieDash.achSetVistaOrdine("perc")]], "prima i piu' avanti in percentuale")
  NebbieDash.achButton("quanti mancano", st.vista.ordine == "mancano",
    [[NebbieDash.achSetVistaOrdine("mancano")]], "prima quelli a cui manca meno")
  NebbieDash.achCecho("  ")
  NebbieDash.achCechoLink(
    st.vista.completi and "<dim_grey>[nascondi completati]" or "<dim_grey>[mostra completati]",
    [[NebbieDash.achToggleCompleti()]], "")
  if pg and active and pg == active then
    NebbieDash.achCecho("  ")
    NebbieDash.achCechoLink("<green>[aggiorna]",
      [[NebbieDash.achRequestRefresh()]],
      "manda achievements all e legge tutte le pagine")
  end
  NebbieDash.achCecho("\n")
  if not pg then
    NebbieDash.achCecho("\n<grey>Nessun PG. Connettiti e premi [aggiorna].\n")
    return
  end
  local lista, d = NebbieDash.achBuildRows(pg)
  local pageSize = NebbieDash.achPageSize()
  local pages = math.max(1, math.ceil(#lista / pageSize))
  st.vista.page = st.vista.page or 1
  if st.vista.page > pages then st.vista.page = pages end
  if st.vista.page < 1 then st.vista.page = 1 end
  local from = (st.vista.page - 1) * pageSize + 1
  local to = math.min(#lista, st.vista.page * pageSize)
  NebbieDash.achCecho(string.format(
    "<dim_grey>%s, aggiornato: %s — <white>%d<dim_grey> voci, pag. <white>%d/%d<reset>\n",
    pg, d.aggiornato or "mai", #lista, st.vista.page, pages))
  if pages > 1 then
    if st.vista.page > 1 then
      NebbieDash.achCechoLink("<cyan>[<< inizio]", "NebbieDash.achGotoPage(1)", "Prima pagina")
      NebbieDash.achCecho(" ")
      NebbieDash.achCechoLink("<cyan>[< prec]", "NebbieDash.achPage(-1)", "Pagina precedente")
      NebbieDash.achCecho(" ")
    end
    if st.vista.page < pages then
      NebbieDash.achCechoLink("<cyan>[succ >]", "NebbieDash.achPage(1)", "Pagina successiva")
      NebbieDash.achCecho(" ")
      NebbieDash.achCechoLink(
        "<cyan>[fine >>]",
        string.format("NebbieDash.achGotoPage(%d)", pages),
        "Ultima pagina")
    end
    NebbieDash.achCecho("\n")
  end
  NebbieDash.achCecho("\n")
  if #lista == 0 then
    local tip = (pg == active)
      and " Premi [aggiorna] o scrivi achievements all.\n" or "\n"
    NebbieDash.achCecho("<grey>Niente da mostrare." .. tip)
    return
  end
  for i = from, to do
    local r = lista[i]
    local v = r.v
    NebbieDash.achCecho(string.format(
      "<grey>%2d. <white>%s <dim_grey>[%s]%s%s<reset>\n",
      i, v.nome, v.cat or "?",
      (v.cont and v.cont ~= "") and (" " .. v.cont) or "",
      r.tot > 1 and string.format(" · scalino %d/%d", r.scalino, r.tot) or ""))
    NebbieDash.achCecho(string.format(
      "    %s <white>%3d%%  <grey>%s/%s",
      NebbieDash.achBar(r.perc, 20), math.floor(r.perc * 100),
      NebbieDash.achFmtNum(v.prog), NebbieDash.achFmtNum(v.max)))
    if r.completo then
      NebbieDash.achCecho("  <green>completato")
    else
      NebbieDash.achCecho("  <yellow>mancano " .. NebbieDash.achFmtNum(r.mancano))
    end
    NebbieDash.achCecho("<reset>\n")
  end
  if pages > 1 and st.vista.page < pages then
    NebbieDash.achCecho("\n")
    NebbieDash.achCechoLink(
      "<cyan>[succ >] pagina successiva",
      "NebbieDash.achPage(1)",
      "Mostra i prossimi " .. tostring(pageSize))
    NebbieDash.achCecho("\n")
  end
end

function NebbieDash.achToggle()
  local st = NebbieDash.achState()
  if st.visible and st.created then
    if st.container and type(st.container.hide) == "function" then
      pcall(function() st.container:hide() end)
    end
    st.visible = false
    cecho("<grey>[NebbieDash] Ach: finestra nascosta (<yellow>nach<grey> per riaprire).\n")
    return
  end
  if not NebbieDash.initAchWindow() then return end
  st.vista.pg = st.vista.pg or NebbieDash.achActivePg()
  if st.vista.pg then NebbieDash.achLoad(st.vista.pg) end
  NebbieDash.achDraw()
  cecho("<green>[NebbieDash] Ach: finestra aperta (<yellow>nach refresh<green> / "
    .. NebbieDash.achHotkeyLabel() .. ").\n")
end

function NebbieDash.onAchListHeaderLine()
  NebbieDash.achBeginRead()
  -- Se il PG non c'era ancora, riprova a aprire la lettura subito dopo.
  local st = NebbieDash.achState()  -- pragma: allowlist secret
  if st.silentRefresh and not st.lettura and NebbieDash.achActivePg() then  -- pragma: allowlist secret
    NebbieDash.achBeginRead()  -- pragma: allowlist secret
  end
  NebbieDash.achGagIfSilent()
end

function NebbieDash.onAchPagerLine()
  local st = NebbieDash.achState()
  local r = st.lettura
  if r and (r.nuove or 0) > 0 then
    r.nuove = 0
    send("", false)
  end
  NebbieDash.achGagIfSilent()
end

function NebbieDash.onAchListBodyLine()
  local st = NebbieDash.achState()
  if not st.lettura then
    -- Righe lista senza lettura aperta: se silent, nascondile comunque.
    if st.silentRefresh then
      NebbieDash.achBeginRead()  -- pragma: allowlist secret
    end
    if not st.lettura then
      NebbieDash.achGagIfSilent()  -- pragma: allowlist secret
      return
    end
  end
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  NebbieDash.achParseListLine(text, st.lettura)
  NebbieDash.achGagIfSilent()
  if st.endTimer and type(killTimer) == "function" then
    pcall(killTimer, st.endTimer)
  end
  st.endTimer = tempTimer(4, function()
    local s = NebbieDash.achState()
    s.endTimer = nil
    if s.lettura then NebbieDash.achFinishRead() end
  end)
end

function NebbieDash.onAchLiveUpdateLine()
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  text = NebbieDash.stripColors(text or "")
  local cat, nome, p, m = text:match(
    "^(Race|Boss|Skill|Quest|Other) Achievement #%d+ '(.+)' ([%d%.]+)/([%d%.]+)")
  if not cat then return end
  NebbieDash.achUpdateLive(cat, nome, NebbieDash.achParseNum(p), NebbieDash.achParseNum(m))
end

function NebbieDash.achIsMacOs()
  local osName = ""
  if type(NebbieDash.detectHostOs) == "function" then
    osName = tostring(NebbieDash.detectHostOs() or "")
  elseif type(getOS) == "function" then
    local ok, v = pcall(getOS)
    if ok then osName = tostring(v or "") end
  end
  osName = osName:lower()
  return osName:find("mac", 1, true) ~= nil or osName:find("darwin", 1, true) ~= nil
end

function NebbieDash.achHotkeyLabel()
  -- Cmd+Shift+A su macOS e' del sistema (Search man Page Index) — non usarlo.
  -- Control = tasto ctrl fisico; su Mac anche Option+Shift+A.
  if NebbieDash.achIsMacOs() then
    return "Control+Shift+A oppure Option+Shift+A"
  end
  return "Ctrl+Shift+A"
end

function NebbieDash.teardownAchTriggers()
  local st = NebbieDash.achState()
  for _, id in ipairs(st.trigIds or {}) do
    if id then pcall(function() killTrigger(id) end) end
  end
  st.trigIds = {}
  local keyIds = st.keyIds or {}
  if st.keyId then keyIds[#keyIds + 1] = st.keyId end
  for _, id in ipairs(keyIds) do
    if id then pcall(function() killKey(id) end) end
  end
  st.keyId = nil
  st.keyIds = {}
  if st.endTimer and type(killTimer) == "function" then
    pcall(killTimer, st.endTimer)
    st.endTimer = nil
  end
end

function NebbieDash.installAchTriggers()
  NebbieDash.teardownAchTriggers()
  local st = NebbieDash.achState()
  st.trigIds = {}
  st.keyIds = {}
  local function addTrig(id)
    if id then table.insert(st.trigIds, id) end
  end
  local function addKey(id)
    if id then
      table.insert(st.keyIds, id)
      -- Compat: primo id anche in keyId (status / vecchio teardown).
      if not st.keyId then st.keyId = id end
    end
  end
  if type(tempRegexTrigger) == "function" then
    addTrig(tempRegexTrigger([[^Ecco tutti i tuoi achievements:]],
      [[NebbieDash.onAchListHeaderLine()]]))
    addTrig(tempRegexTrigger([=[^\[Batti INVIO per continuare/Q per uscire\]]=],
      [[NebbieDash.onAchPagerLine()]]))
    addTrig(tempRegexTrigger([=[^(?:\[\s*\d+\]|-{3,}\s+\w+\s+Achievements)]=],
      [[NebbieDash.onAchListBodyLine()]]))
    addTrig(tempRegexTrigger(
      [[^(Race|Boss|Skill|Quest|Other) Achievement #\d+ '(.+)' ([\d.]+)/([\d.]+)]],
      [[NebbieDash.onAchLiveUpdateLine()]]))
  elseif type(tempTrigger) == "function" then
    addTrig(tempTrigger("Ecco tutti i tuoi achievements:",
      [[NebbieDash.onAchListHeaderLine()]]))
    addTrig(tempTrigger("Achievement #",
      [[NebbieDash.onAchLiveUpdateLine()]]))
  end
  -- Hotkey: Control+Shift+A ovunque.
  -- Su Mac NON usiamo Cmd+Shift+A (conflitto macOS: Search man Page Index).
  -- Alternativa Mac: Option+Shift+A (Alt+Shift+A in Mudlet).
  if type(tempKey) == "function" and mudlet and mudlet.keymodifier and mudlet.key then
    local keyA = mudlet.key.A
    local cb = function() NebbieDash.cmdAch("") end
    addKey(tempKey(
      mudlet.keymodifier.Control + mudlet.keymodifier.Shift, keyA, cb))
    if NebbieDash.achIsMacOs() and mudlet.keymodifier.Alt then
      addKey(tempKey(
        mudlet.keymodifier.Alt + mudlet.keymodifier.Shift, keyA, cb))
    end
  end
end

function NebbieDash.printAchHelp()
  cecho("<cyan>[NebbieDash] nach — achievement per toon\n")
  cecho("<yellow>  nach<white>                 Mostra/nasconde la finestra.\n")
  cecho("<yellow>  nach refresh<white>         Manda achievements all (PG attivo).\n")
  cecho("<yellow>  nach status<white>          PG attivo, file, conteggio.\n")
  cecho("<yellow>  nach pg <nome><white>       Mostra i dati di un altro toon.\n")
  cecho("<yellow>  nach sync|pull|push<white>  Sync VPS (stesso token di nidentsync).\n")
  cecho("<grey>  Hotkey: " .. NebbieDash.achHotkeyLabel() ..
    ". File: ndashboard/achievement/<PG>.lua\n")
  cecho("<grey>  Al login: pull VPS + refresh con output nascosto (ach_auto_refresh).\n")
  cecho("<grey>  Raccolta solo su porta ach_port (default 4000; 0=tutte). Non su 4002.\n")
  cecho("<grey>  Prefs: ach_page_size, ach_port, font_size — npreferencesreload.\n")
end

function NebbieDash.cmdAch(argStr)
  argStr = (argStr or ""):match("^%s*(.-)%s*$") or ""
  local mode, rest = argStr:match("^(%S+)%s*(.-)%s*$")
  mode = (mode or ""):lower()
  rest = rest or ""
  if mode == "" or mode == "toggle" or mode == "on" or mode == "show" then
    NebbieDash.achToggle()
    return
  end
  if mode == "help" or mode == "?" then
    NebbieDash.printAchHelp()
    return
  end
  if mode == "off" or mode == "hide" then
    local st = NebbieDash.achState()
    if st.visible then NebbieDash.achToggle() end
    return
  end
  if mode == "refresh" or mode == "update" or mode == "reload" then
    local pg = NebbieDash.achActivePg()
    if not pg then
      cecho("<orange>[NebbieDash] Ach: nessun PG attivo.\n")
      return
    end
    if not NebbieDash.achCollectAllowed() then
      NebbieDash.achRefuseCollectMsg("refresh")
      return
    end
    if not NebbieDash.achState().visible then
      NebbieDash.initAchWindow()
    end
    if NebbieDash.achRequestRefresh() then
      cecho("<green>[NebbieDash] Ach: chiedo achievements all per <yellow>" .. pg .. "\n")
    end
    return
  end
  if mode == "status" or mode == "info" then
    local st = NebbieDash.achState()
    local pg = NebbieDash.achActivePg() or "(nessuno)"
    local view = st.vista.pg or "(nessuno)"
    local n = 0
    if st.vista.pg and st.dati[st.vista.pg] and st.dati[st.vista.pg].lista then
      for _ in pairs(st.dati[st.vista.pg].lista) do n = n + 1 end
    elseif st.vista.pg then
      local d = NebbieDash.achLoad(st.vista.pg)
      for _ in pairs(d.lista or {}) do n = n + 1 end
    end
    local sogliaTxt = st.vista.soglia and NebbieDash.achFmtNum(st.vista.soglia) or "Tutte"
    local nKeys = #(st.keyIds or {})
    if nKeys == 0 and st.keyId then nKeys = 1 end
    local okPort, curPort = NebbieDash.achCollectAllowed()
    local wantPort = NebbieDash.achCollectPort()
    local portTxt = (curPort and tostring(curPort)) or "?"
    local collectTxt = okPort and "si" or "no"
    cecho(string.format(
      "<green>[NebbieDash] Ach: attivo=<white>%s<green> vista=<white>%s<green> soglia=<white>%s<green> voci=%d visible=%s\n",
      tostring(pg), tostring(view), sogliaTxt, n, tostring(st.visible)))
    cecho(string.format(
      "<grey>[NebbieDash] Porta: <white>%s<grey> (ach_port=%d) raccolta=<white>%s\n",
      portTxt, wantPort, collectTxt))
    cecho("<grey>[NebbieDash] Hotkey: " .. NebbieDash.achHotkeyLabel() ..
      " (bind=" .. tostring(nKeys) .. ")\n")
    cecho("<grey>[NebbieDash] Dir: " .. NebbieDash.achDir() .. "\n")
    return
  end
  if mode == "pg" or mode == "char" or mode == "toon" then
    if rest == "" then
      cecho("<orange>[NebbieDash] Uso: nach pg <nome>\n")
      return
    end
    NebbieDash.achSetVistaPg(rest)
    if not NebbieDash.achState().visible then
      NebbieDash.achToggle()
    end
    return
  end
  if mode == "sync" then
    local pg = NebbieDash.achActivePg()
    if not pg then
      cecho("<orange>[NebbieDash] Ach: nessun PG attivo.\n")
      return
    end
    NebbieDash.achSyncPullToon(pg, function()
      NebbieDash.achSyncPushToon(pg, { quiet = false })
    end)
    return
  end
  if mode == "pull" then
    local pg = NebbieDash.achActivePg() or rest
    if not pg or pg == "" then
      cecho("<orange>[NebbieDash] Ach: nessun PG.\n")
      return
    end
    NebbieDash.achSyncPullToon(pg)
    return
  end
  if mode == "push" then
    local pg = NebbieDash.achActivePg() or rest
    if not pg or pg == "" then
      cecho("<orange>[NebbieDash] Ach: nessun PG.\n")
      return
    end
    NebbieDash.achSyncPushToon(pg, { quiet = false })
    return
  end
  NebbieDash.printAchHelp()
end


-- ---------------------------------------------------------------------------
-- Achievement VPS sync (/v1/ach) + refresh silenzioso al login toon.
-- Stesso hub/token di nidentsync. Merge: prog piu' alto vince.
-- ---------------------------------------------------------------------------
NebbieDash.ACH_SYNC_PAGE_SIZE = 30

function NebbieDash.achSyncEnabled()
  NebbieDash.prefs = NebbieDash.prefs or {}
  if NebbieDash.prefs.ach_sync == false then return false end
  return NebbieDash.identSyncConfigured() and true or false
end

function NebbieDash.achSyncBusy()
  return NebbieDash._achSync and NebbieDash._achSync.active and true or false
end

function NebbieDash.achSyncAbort(msg)
  if NebbieDash._achSync then NebbieDash._achSync.active = false end
  if msg and msg ~= "" then
    cecho("<orange>[NebbieDash] Ach sync: " .. tostring(msg) .. "\n")
  end
end

function NebbieDash.ensureAchSyncHttpHandlers()
  if NebbieDash._achSyncHttpHandlers then return end
  if type(registerAnonymousEventHandler) ~= "function" then return end
  registerAnonymousEventHandler("sysGetHttpDone", "NebbieDash.onAchSyncGetDone")
  registerAnonymousEventHandler("sysGetHttpError", "NebbieDash.onAchSyncGetError")
  registerAnonymousEventHandler("sysPostHttpDone", "NebbieDash.onAchSyncPostDone")
  registerAnonymousEventHandler("sysPostHttpError", "NebbieDash.onAchSyncPostError")
  NebbieDash._achSyncHttpHandlers = true
end

function NebbieDash.achSyncIsOurUrl(url)
  local st = NebbieDash._achSync
  if not (st and st.base and type(url) == "string") then return false end
  return url:find(st.base, 1, true) ~= nil and url:find("/v1/ach", 1, true) ~= nil
end

function NebbieDash.achNormalizeEntry(e)
  if type(e) ~= "table" then return nil end
  local nome = NebbieDash.achTrim(e.nome or "")
  if nome == "" then return nil end
  return {
    num = tonumber(e.num) or 0,
    nome = nome,
    cat = tostring(e.cat or ""),
    prog = tonumber(e.prog) or 0,
    max = tonumber(e.max) or 0,
    cont = tostring(e.cont or ""),
    t = tonumber(e.t) or 0,
  }
end

function NebbieDash.achMergeEntryLocal(existing, incoming)
  local a = NebbieDash.achNormalizeEntry(existing)
  local b = NebbieDash.achNormalizeEntry(incoming)
  if not a and not b then return nil, "skip" end
  if not a then return b, "inserted" end
  if not b then return a, "unchanged" end
  if b.prog > a.prog or (b.prog == a.prog and b.t > a.t) then
    local out = b
    out.max = math.max(a.max, b.max)
    if out.cat == "" and a.cat ~= "" then out.cat = a.cat end
    if out.cont == "" and a.cont ~= "" then out.cont = a.cont end
    return out, "updated"
  end
  local out = a
  out.max = math.max(a.max, b.max)
  if out.cat == "" and b.cat ~= "" then out.cat = b.cat end
  if out.cont == "" and b.cont ~= "" then out.cont = b.cont end
  return out, "unchanged"
end

function NebbieDash.achMergeListaIntoLocal(pg, remoteLista, meta)
  if not pg or type(remoteLista) ~= "table" then return 0, 0 end
  local d = NebbieDash.achLoad(pg)
  d.lista = d.lista or {}
  local ins, upd = 0, 0
  for nome, entry in pairs(remoteLista) do
    local key = NebbieDash.achTrim(nome)
    if key ~= "" then
      local merged, status = NebbieDash.achMergeEntryLocal(d.lista[key], entry)
      if merged then
        if status == "inserted" then ins = ins + 1
        elseif status == "updated" then upd = upd + 1 end
        d.lista[key] = merged
      end
    end
  end
  if meta and meta.aggiornato and meta.aggiornato ~= "" then
    if not d.aggiornato or d.aggiornato == "" or ins > 0 or upd > 0 then
      d.aggiornato = meta.aggiornato
    end
  end
  if ins > 0 or upd > 0 then
    NebbieDash.achSave(pg)
  end
  return ins, upd
end

function NebbieDash.achExportToonPayload(pg)
  local d = NebbieDash.achLoad(pg)
  local lista = {}
  for nome, e in pairs(d.lista or {}) do
    local ne = NebbieDash.achNormalizeEntry(e)
    if ne then lista[nome] = ne end
  end
  return {
    aggiornato = d.aggiornato or "",
    updated_at = os.time(),
    lista = lista,
  }
end

function NebbieDash.achStartSilentRefresh(pg)
  local st = NebbieDash.achState()
  if st.lettura then return end
  if NebbieDash.achActivePg() ~= pg then return end
  if not NebbieDash.achCollectAllowed() then
    st.silentRefresh = false
    return
  end
  st.silentRefresh = true
  -- Safety: se il dump non chiude, non lasciare silent appeso per sempre.
  if st.silentWatchdog and type(killTimer) == "function" then
    pcall(killTimer, st.silentWatchdog)
  end
  if type(tempTimer) == "function" then
    st.silentWatchdog = tempTimer(90, function()
      local s = NebbieDash.achState()  -- pragma: allowlist secret
      s.silentWatchdog = nil
      if s.silentRefresh and not s.lettura then
        s.silentRefresh = false
      end
    end)
  end
  send("achievements all", false)
end

function NebbieDash.achMaybeAutoOnLogin(pg, reason)
  if not pg or pg == "" then return end
  NebbieDash.prefs = NebbieDash.prefs or {}
  if NebbieDash.prefs.ach_auto_refresh == false then return end
  -- Su porte non ammesse (es. 4002) non schedulare raccolta.
  if not NebbieDash.achCollectAllowed() then return end
  local st = NebbieDash.achState()
  st.autoDone = st.autoDone or {}
  if st.autoDone[pg] then return end
  if st.lettura then return end
  st.autoDone[pg] = true
  if type(tempTimer) ~= "function" then
    NebbieDash.achLoginPipeline(pg)
    return
  end
  tempTimer(3.0, function()
    if NebbieDash.achActivePg() ~= pg then return end
    if not NebbieDash.achCollectAllowed() then return end
    NebbieDash.achLoginPipeline(pg)
  end)
end

function NebbieDash.achLoginPipeline(pg)
  if not NebbieDash.achCollectAllowed() then return end
  local function afterPull()
    NebbieDash.achStartSilentRefresh(pg)
  end
  if NebbieDash.achSyncEnabled() then
    -- Pull VPS ok anche per avere dati di produzione in sola lettura;
    -- il refresh dal MUD resta gated in achStartSilentRefresh.
    NebbieDash.achSyncPullToon(pg, afterPull, { quiet = true })
  else
    afterPull()
  end
end

function NebbieDash.achSyncPullToon(pg, onDone, opts)
  opts = opts or {}
  if not pg or pg == "" then
    if onDone then onDone(false) end
    return
  end
  if not NebbieDash.achSyncEnabled() then
    if not opts.quiet then
      cecho("<orange>[NebbieDash] Ach sync: token/URL assenti (nidentsync) o ach_sync=off.\n")
    end
    if onDone then onDone(false) end
    return
  end
  if NebbieDash.achSyncBusy() then
    if not opts.quiet then
      cecho("<orange>[NebbieDash] Ach sync: gia' in corso.\n")
    end
    if onDone then onDone(false) end
    return
  end
  local okCfg, base = NebbieDash.identSyncConfigured()
  if not okCfg then
    if onDone then onDone(false) end
    return
  end
  NebbieDash.ensureAchSyncHttpHandlers()
  NebbieDash._achSync = {
    active = true,
    mode = "pull",
    base = base,
    pg = pg,
    page = 1,
    inserted = 0,
    updated = 0,
    onDone = onDone,
    quiet = opts.quiet and true or false,
  }
  if not opts.quiet then
    cecho("<grey>[NebbieDash] Ach: pull VPS per <white>" .. pg .. "<grey>...\n")
  end
  NebbieDash.achSyncRequestPage(pg, 1)
end

function NebbieDash.achSyncRequestPage(pg, page)
  local st = NebbieDash._achSync
  if not (st and st.active) then return end
  local url = string.format(
    "%s/v1/ach?toon=%s&page=%d&page_size=%d",
    st.base,
    (tostring(pg):gsub("[^%w_%-]", function(c)
      return string.format("%%%02X", string.byte(c))
    end)),
    page,
    NebbieDash.ACH_SYNC_PAGE_SIZE or 30)
  st.expectUrl = url
  local headers = NebbieDash.identSyncHeaders()
  if type(getHTTP) ~= "function" then
    NebbieDash.achSyncAbort("getHTTP non disponibile")
    if st.onDone then st.onDone(false) end
    return
  end
  local ok, err = pcall(getHTTP, url, headers)
  if not ok then
    NebbieDash.achSyncAbort("getHTTP fallita: " .. tostring(err))
    if st.onDone then st.onDone(false) end
  end
end

function NebbieDash.onAchSyncGetDone(event, url, body)
  if not NebbieDash.achSyncIsOurUrl(url) then return end
  local st = NebbieDash._achSync
  if not (st and st.active and st.mode == "pull") then return end
  local data = NebbieDash.jsonDecode(body or "")
  if type(data) ~= "table" or data.ok == false then
    NebbieDash.achSyncAbort("risposta pull non valida")
    if st.onDone then st.onDone(false) end
    return
  end
  local ins, upd = NebbieDash.achMergeListaIntoLocal(
    st.pg, data.lista or {}, { aggiornato = data.aggiornato })
  st.inserted = (st.inserted or 0) + (ins or 0)
  st.updated = (st.updated or 0) + (upd or 0)
  local page = tonumber(data.page) or 1
  local pages = tonumber(data.pages) or 1
  if page < pages then
    NebbieDash.achSyncRequestPage(st.pg, page + 1)
    return
  end
  st.active = false
  if not st.quiet then
    cecho(string.format(
      "<green>[NebbieDash] Ach pull %s: +%d nuovi, %d aggiornati.\n",
      st.pg, st.inserted or 0, st.updated or 0))
  end
  local cb = st.onDone
  st.onDone = nil
  if NebbieDash.achState().visible then NebbieDash.achDraw() end
  if cb then cb(true) end
end

function NebbieDash.onAchSyncGetError(event, url, err)
  if url and not NebbieDash.achSyncIsOurUrl(url) then return end
  local st = NebbieDash._achSync
  if not (st and st.active and st.mode == "pull") then return end
  NebbieDash.achSyncAbort("errore GET: " .. tostring(err))
  if st.onDone then st.onDone(false) end
end

function NebbieDash.achSyncPushToon(pg, opts)
  opts = opts or {}
  if not pg or pg == "" then return end
  if not NebbieDash.achSyncEnabled() then
    if not opts.quiet then
      cecho("<orange>[NebbieDash] Ach sync: non configurato.\n")
    end
    return
  end
  if type(postHTTP) ~= "function" then
    if not opts.quiet then
      cecho("<orange>[NebbieDash] Ach sync: postHTTP non disponibile.\n")
    end
    return
  end
  local okCfg, base = NebbieDash.identSyncConfigured()
  if not okCfg then return end
  NebbieDash.ensureAchSyncHttpHandlers()
  local payload = {
    toons = {
      [pg] = NebbieDash.achExportToonPayload(pg),
    },
  }
  local body = NebbieDash.jsonEncode(payload)
  if not body then
    if not opts.quiet then
      cecho("<orange>[NebbieDash] Ach sync: JSON encode fallita.\n")
    end
    return
  end
  NebbieDash._achSync = {
    active = true,
    mode = "push",
    base = base,
    pg = pg,
    quiet = opts.quiet and true or false,
  }
  local url = base .. "/v1/ach/merge"
  local headers = NebbieDash.identSyncHeaders()
  local ok, err = pcall(postHTTP, body, url, headers)
  if not ok then
    NebbieDash.achSyncAbort("postHTTP fallita: " .. tostring(err))
  elseif not opts.quiet then
    cecho("<grey>[NebbieDash] Ach: push VPS <white>" .. pg .. "<grey>...\n")
  end
end

function NebbieDash.onAchSyncPostDone(event, url, body)
  if not NebbieDash.achSyncIsOurUrl(url) then return end
  local st = NebbieDash._achSync
  if not (st and st.active and st.mode == "push") then return end
  st.active = false
  local data = NebbieDash.jsonDecode(body or "")
  if not st.quiet then
    if type(data) == "table" and data.ok then
      cecho(string.format(
        "<green>[NebbieDash] Ach push ok (+%s / ~%s).\n",
        tostring(data.inserted or 0), tostring(data.updated or 0)))
    else
      cecho("<orange>[NebbieDash] Ach push: risposta anomala.\n")
    end
  end
end

function NebbieDash.onAchSyncPostError(event, url, err)
  if url and not NebbieDash.achSyncIsOurUrl(url) then return end
  local st = NebbieDash._achSync
  if not (st and st.active and st.mode == "push") then return end
  NebbieDash.achSyncAbort("errore POST: " .. tostring(err))
end


-- ---------------------------------------------------------------------------
-- Finestra floating gestione archivio identify (nidentui).
-- Lista filtrabile + dettaglio con azioni (elimina, cedibile, possesso, export).
-- ---------------------------------------------------------------------------
NebbieDash._identUiState = NebbieDash._identUiState or {
  filter = "",
  charFilter = "",
  slotFilter = "",
  onlyCedibile = false,
  sort = "name", -- name | recent | type | slot
  page = 1,
  pageSize = 12,
  view = "list", -- list | detail | slots
  tab = "active", -- active | deleted (Archiviati)
  selectedKey = nil,
  pendingDeleteKey = nil,
}

-- Completa i default se lo stato proviene da una versione senza `tab`
-- (altrimenti tab=nil e comportamenti ambigui).
function NebbieDash.ensureIdentUiState()
  local st = NebbieDash._identUiState
  if type(st) ~= "table" then
    NebbieDash._identUiState = {
      filter = "",
      charFilter = "",
      slotFilter = "",
      onlyCedibile = false,
      sort = "name",
      page = 1,
      pageSize = 12,
      view = "list",
      tab = "active",
      selectedKey = nil,
      pendingDeleteKey = nil,
    }
    return NebbieDash._identUiState
  end
  if st.filter == nil then st.filter = "" end
  if st.charFilter == nil then st.charFilter = "" end
  if st.slotFilter == nil then st.slotFilter = "" end
  if st.onlyCedibile == nil then st.onlyCedibile = false end
  if st.sort == nil then st.sort = "name" end
  if st.page == nil then st.page = 1 end
  if st.pageSize == nil then st.pageSize = 12 end
  if st.view == nil then st.view = "list" end
  -- "all" non e' piu' supportato: gli archiviati stanno SOLO in Archiviati.
  if st.tab == nil or st.tab == "" or st.tab == "all" then
    st.tab = "active"
  end
  return st
end

function NebbieDash.canUseIdentUiWindow()
  if type(Geyser) ~= "table" or type(Geyser.MiniConsole) ~= "table" then
    return false
  end
  if type(Adjustable) == "table" and type(Adjustable.Container) == "table" then
    return true
  end
  -- Fallback senza Adjustable (o se CTUW ha rotto Container:new).
  return type(Geyser.UserWindow) == "table"
end

-- Nome NUOVO (1.16.9): evita collisioni con UserWindow OS vuote create da
-- openUserWindow("NebbieDashIdentUiContainer") in 1.16.4–1.16.8.
NebbieDash.IDENT_UI_CONTAINER = "NebbieDashIdentUiPanel"
NebbieDash.IDENT_UI_CONSOLE = "NebbieDashIdentUi"
-- convertToUserWindow crea "<name>userWindow" al doppio-click.
NebbieDash.IDENT_UI_USERWINDOW = "NebbieDashIdentUiPaneluserWindow"
NebbieDash.IDENT_UI_LEGACY_WINDOWS = {
  "NebbieDashIdentUiContainer",
  "NebbieDashIdentUiContaineruserWindow",
  "NebbieDashIdentUiPaneluserWindow",
}
-- Size/pos di default. Preferiamo Adjustable.Container (dentro Mudlet);
-- UserWindow (finestra OS "fuori") solo come fallback.
NebbieDash.IDENT_UI_W = 560
NebbieDash.IDENT_UI_H = 480
NebbieDash.IDENT_UI_X = 80
NebbieDash.IDENT_UI_Y = 80
-- Ancoraggio destro tipico Adjustable (come nswui), resta nel main frame.
NebbieDash.IDENT_UI_ADJ_X = "-580px"
NebbieDash.IDENT_UI_ADJ_Y = "80px"

-- true se i riferimenti Lua puntano ancora a window Geyser vive.
-- Probe get_width prima di Geyser.windowList: con CTUW il container puo'
-- vivere dentro un UserWindow e non risultare come chiave top-level.
function NebbieDash.identUiWindowAlive()
  if not NebbieDash._identUiCreated then return false end
  if not NebbieDash._identUiContainer or not NebbieDash._identUiGeyser then return false end
  if type(NebbieDash._identUiGeyser.get_width) == "function" then
    local ok, w = pcall(function() return NebbieDash._identUiGeyser:get_width() end)
    if ok and tonumber(w) ~= nil then return true end
    return false
  end
  if type(Geyser) == "table" and type(Geyser.windowList) == "table" then
    local list = Geyser.windowList
    return list[NebbieDash.IDENT_UI_CONTAINER] ~= nil
      or list[NebbieDash.IDENT_UI_CONSOLE] ~= nil
      or list[NebbieDash.IDENT_UI_USERWINDOW] ~= nil
  end
  return true
end

-- Solo per Adjustable convertito da CTUW (non per Geyser.UserWindow nativo:
-- lì isUserWindow=true e unlock/changeContainer/delete del parent crashano Mudlet).
function NebbieDash.detachIdentUiFromUserWindow()
  if NebbieDash._identUiBackend == "userwindow" then return end
  local c = NebbieDash._identUiContainer
  if not c then return end
  pcall(function()
    if c.isUserWindow then
      if type(c.unlockContainer) == "function" then c:unlockContainer() end
      if type(c.changeContainer) == "function" and type(Geyser) == "table" then
        c:changeContainer(Geyser)
      end
      if type(c.setPercent) == "function" then c:setPercent(true, true) end
      c.isUserWindow = false
    end
    local uw = c.userwindow
    if uw and uw ~= c then
      if type(uw.hide) == "function" then pcall(function() uw:hide() end) end
      if type(uw.delete) == "function" then pcall(function() uw:delete() end) end
    end
    c.userwindow = nil
  end)
end

-- Chiude SOLO UserWindow orfane legacy/CTUW. Mai closeUserWindow sul nome
-- dell'Adjustable vivo: su diversi Mudlet appende o freeza il client.
function NebbieDash.closeIdentUiOrphanUserWindows()
  if type(closeUserWindow) ~= "function" then return end
  for _, name in ipairs(NebbieDash.IDENT_UI_LEGACY_WINDOWS or {}) do
    pcall(closeUserWindow, name)
  end
end

function NebbieDash.cancelIdentUiRebuildTimer()
  if NebbieDash._identUiRebuildTimer and type(killTimer) == "function" then
    pcall(killTimer, NebbieDash._identUiRebuildTimer)
  end
  NebbieDash._identUiRebuildTimer = nil
  NebbieDash._identUiRebuildPending = false
end

-- Teardown sicuro: su UserWindow nativo NON combinare :delete + deleteWindow +
-- closeUserWindow sullo stesso nome (double-free Qt → crash Mudlet).
function NebbieDash.destroyIdentUiWindow()
  NebbieDash.cancelIdentUiRebuildTimer()
  if NebbieDash._identUiResizeTimer and type(killTimer) == "function" then
    pcall(killTimer, NebbieDash._identUiResizeTimer)
  end
  NebbieDash._identUiResizeTimer = nil

  local backend = NebbieDash._identUiBackend
  local container = NebbieDash._identUiContainer
  local name = NebbieDash.IDENT_UI_CONTAINER
  local console = NebbieDash.IDENT_UI_CONSOLE

  -- Scollega i ref Lua subito: timer/refresh non devono toccare widget in delete.
  NebbieDash._identUiContainer = nil
  NebbieDash._identUiGeyser = nil
  NebbieDash._identUiCreated = false
  NebbieDash._identUiHidden = true
  NebbieDash._identUiBackend = nil
  NebbieDash._identUiRows = nil
  NebbieDash._identUiLastW = nil

  if backend == "userwindow" then
    if container and type(container.hide) == "function" then
      pcall(function() container:hide() end)
    end
    -- Una sola API di chiusura per la UserWindow nativa (solo quel nome).
    if type(closeUserWindow) == "function" then
      pcall(closeUserWindow, name)
    elseif container and type(container.delete) == "function" then
      pcall(function() container:delete() end)
    elseif type(deleteWindow) == "function" then
      pcall(deleteWindow, name)
    end
    if type(deleteWindow) == "function" then
      pcall(deleteWindow, console)
    end
    NebbieDash.closeIdentUiOrphanUserWindows()
    return
  end

  -- Adjustable / CTUW / sconosciuto: detach CTUW poi hide+delete (come nswui).
  NebbieDash._identUiBackend = backend
  NebbieDash._identUiContainer = container
  NebbieDash.detachIdentUiFromUserWindow()
  NebbieDash._identUiContainer = nil
  NebbieDash._identUiBackend = nil

  if container then
    if type(container.hide) == "function" then
      pcall(function() container:hide() end)
    end
    if type(container.delete) == "function" then
      pcall(function() container:delete() end)
    end
  end
  for _, winName in ipairs({ name, console }) do
    if type(deleteWindow) == "function" then pcall(deleteWindow, winName) end
  end
  -- Solo legacy/CTUW orfane — mai closeUserWindow(name) sull'Adjustable.
  NebbieDash.closeIdentUiOrphanUserWindows()
end

-- Wrap colonne della mini-console Ident in base alla larghezza pixel corrente.
function NebbieDash.updateIdentUiWrap()
  local name = "NebbieDashIdentUi"
  local w = nil
  local g = NebbieDash._identUiGeyser
  if g and type(g.get_width) == "function" then
    local ok, gw = pcall(function() return g:get_width() end)
    if ok then w = tonumber(gw) end
  end
  if not w and type(getWindowSize) == "function" then
    local ok, a = pcall(getWindowSize, name)
    if ok then w = tonumber(a) end
  end
  w = w or 560
  local fw = 8
  if type(calcFontSize) == "function" then
    local ok, a = pcall(calcFontSize, name)
    if ok and tonumber(a) and tonumber(a) > 0 then
      fw = tonumber(a)
    else
      ok, a = pcall(calcFontSize, NebbieDash.fontSize or 10)
      if ok and tonumber(a) and tonumber(a) > 0 then fw = tonumber(a) end
    end
  end
  local cols = math.max(40, math.floor(w / math.max(fw, 1)) - 2)
  if type(setWindowWrap) == "function" then
    pcall(setWindowWrap, name, cols)
  end
  if g and type(g.setWrap) == "function" then
    pcall(function() g:setWrap(cols) end)
  end
  NebbieDash._identUiWrapCols = cols
  return cols, w
end

-- Poll leggero: Adjustable.Container non ha un resize event portabile su tutte
-- le versioni Mudlet. Se la larghezza cambia, rifa wrap + refresh.
function NebbieDash.armIdentUiResizeWatch()
  if NebbieDash._identUiResizeTimer then return end
  if not NebbieDash._identUiCreated or NebbieDash._identUiHidden then return end
  NebbieDash._identUiResizeTimer = tempTimer(0.4, function()
    NebbieDash._identUiResizeTimer = nil
    if not NebbieDash._identUiCreated or NebbieDash._identUiHidden then return end
    local _, w = NebbieDash.updateIdentUiWrap()
    w = tonumber(w) or 0
    local last = tonumber(NebbieDash._identUiLastW) or 0
    if math.abs(w - last) >= 8 then
      NebbieDash._identUiLastW = w
      NebbieDash.refreshIdentUi()
      return
    end
    NebbieDash.armIdentUiResizeWatch()
  end)
end

function NebbieDash.identUiCecho(text)
  local g = NebbieDash._identUiGeyser
  if g and type(g.cecho) == "function" then
    g:cecho(text)
  elseif type(cecho) == "function" then
    cecho("NebbieDashIdentUi", text)
  end
end

function NebbieDash.identUiCechoLink(text, command, hint)
  local g = NebbieDash._identUiGeyser
  if g and type(g.cechoLink) == "function" then
    g:cechoLink(text, command, hint or "", true)
  elseif type(cechoLink) == "function" then
    cechoLink("NebbieDashIdentUi", text, command, hint or "", true)
  else
    NebbieDash.identUiCecho(text)
  end
end

function NebbieDash.clearIdentUiWindow()
  if NebbieDash._identUiGeyser and type(NebbieDash._identUiGeyser.clear) == "function" then
    pcall(function() NebbieDash._identUiGeyser:clear() end)
  elseif type(clearWindow) == "function" then
    pcall(clearWindow, "NebbieDashIdentUi")
  end
end

function NebbieDash.wipeIdentUiSavedState()
  -- Adjustable.Container:load() ripristina pos/size/hidden da file e con CTUW
  -- puo' lasciare la UI "viva" ma invisibile (il tuo debug: alive=true adjustable).
  local home = (type(getMudletHomeDir) == "function" and getMudletHomeDir()) or nil
  if not home or home == "" then return end
  home = tostring(home):gsub("/+$", "")
  local name = NebbieDash.IDENT_UI_CONTAINER
  local paths = {
    home .. "/AdjustableContainer/" .. name .. ".lua",
    home .. "/AdjustableContainers/" .. name .. ".lua",
    home .. "/adjustable_container_" .. name .. ".lua",
  }
  for _, p in ipairs(paths) do
    pcall(os.remove, p)
  end
end

function NebbieDash.forceIdentUiGeometry(w, h, x, y)
  w = tonumber(w) or NebbieDash.IDENT_UI_W or 560
  h = tonumber(h) or NebbieDash.IDENT_UI_H or 480
  local c = NebbieDash._identUiContainer
  if not c then return end
  local ws, hs = w .. "px", h .. "px"
  local xs, ys
  if NebbieDash._identUiBackend == "adjustable" then
    xs = (type(x) == "string" and x) or NebbieDash.IDENT_UI_ADJ_X or "-580px"
    ys = (type(y) == "string" and y) or NebbieDash.IDENT_UI_ADJ_Y or "80px"
  else
    x = tonumber(x) or NebbieDash.IDENT_UI_X or 80
    y = tonumber(y) or NebbieDash.IDENT_UI_Y or 80
    xs, ys = x .. "px", y .. "px"
  end
  -- Geyser preferisce stringhe con unita' ("560px").
  pcall(function()
    if type(c.resize) == "function" then c:resize(ws, hs) end
    if type(c.move) == "function" then c:move(xs, ys) end
  end)
  if type(resizeWindow) == "function" then
    pcall(resizeWindow, NebbieDash.IDENT_UI_CONTAINER, w, h)
  end
  if NebbieDash._identUiBackend ~= "adjustable" and type(moveWindow) == "function" then
    pcall(moveWindow, NebbieDash.IDENT_UI_CONTAINER,
      tonumber(x) or NebbieDash.IDENT_UI_X or 80,
      tonumber(y) or NebbieDash.IDENT_UI_Y or 80)
  end
end

-- true se w/h sono inutilizzabili (stato sballato post-chiusura Mudlet).
function NebbieDash.identUiGeometryLooksBroken()
  local c = NebbieDash._identUiContainer
  if not c then return true end
  local w, h = nil, nil
  pcall(function()
    if type(c.get_width) == "function" then w = tonumber(c:get_width()) end
    if type(c.get_height) == "function" then h = tonumber(c:get_height()) end
  end)
  if not w or not h then return false end
  return w < 120 or h < 80 or w > 4000 or h > 3000
end

function NebbieDash.showIdentUiWindow(opts)
  opts = opts or {}
  local c = NebbieDash._identUiContainer
  if opts.resetGeom or NebbieDash.identUiGeometryLooksBroken() then
    NebbieDash.forceIdentUiGeometry()
  end
  -- Se CTUW ha staccato l'Adjustable, mostra il parent UserWindow reale
  -- (oggetto Geyser), NON openUserWindow(nome) — crea shell OS VUOTE.
  local ctuwParent = c and c.isUserWindow and c.userwindow
  if ctuwParent and type(ctuwParent.show) == "function" then
    pcall(function() ctuwParent:show() end)
  end
  if c and type(c.show) == "function" then
    pcall(function() c:show() end)
  end
  if type(showWindow) == "function" then
    pcall(showWindow, NebbieDash.IDENT_UI_CONTAINER)
    pcall(showWindow, NebbieDash.IDENT_UI_CONSOLE)
    if ctuwParent then
      pcall(showWindow, NebbieDash.IDENT_UI_USERWINDOW)
    end
  end
  if c and type(c.raise) == "function" then
    pcall(function() c:raise() end)
  end
  if type(raiseWindow) == "function" then
    pcall(raiseWindow, NebbieDash.IDENT_UI_CONTAINER)
    pcall(raiseWindow, NebbieDash.IDENT_UI_CONSOLE)
    if ctuwParent then
      pcall(raiseWindow, NebbieDash.IDENT_UI_USERWINDOW)
    end
  end
  -- openUserWindow SOLO per backend UserWindow nativo (Geyser.UserWindow:new).
  -- Su Adjustable NON chiamarlo mai: apre finestre OS vuote omonime e, con
  -- doppio-clic CTUW, ne restano due.
  if NebbieDash._identUiBackend == "userwindow"
      and type(openUserWindow) == "function"
      and (opts.forceOpen or NebbieDash._identUiHidden) then
    pcall(openUserWindow, NebbieDash.IDENT_UI_CONTAINER)
  end
  NebbieDash._identUiHidden = false
  NebbieDash.armIdentUiResizeWatch()
end

function NebbieDash.hideIdentUiWindow()
  local c = NebbieDash._identUiContainer
  if c and c.isUserWindow and c.userwindow and type(c.userwindow.hide) == "function" then
    pcall(function() c.userwindow:hide() end)
  end
  if c and type(c.hide) == "function" then
    pcall(function() c:hide() end)
  elseif type(hideWindow) == "function" then
    pcall(hideWindow, NebbieDash.IDENT_UI_CONTAINER)
    pcall(hideWindow, NebbieDash.IDENT_UI_CONSOLE)
    pcall(hideWindow, NebbieDash.IDENT_UI_USERWINDOW)
  end
  NebbieDash._identUiHidden = true
  if NebbieDash._identUiResizeTimer and type(killTimer) == "function" then
    pcall(killTimer, NebbieDash._identUiResizeTimer)
  end
  NebbieDash._identUiResizeTimer = nil
end

function NebbieDash.createIdentUiShell(w, h)
  w = tonumber(w) or NebbieDash.IDENT_UI_W or 560
  h = tonumber(h) or NebbieDash.IDENT_UI_H or 480
  local x = tonumber(NebbieDash.IDENT_UI_X) or 80
  local y = tonumber(NebbieDash.IDENT_UI_Y) or 80
  local adjX = NebbieDash.IDENT_UI_ADJ_X or "-580px"
  local adjY = NebbieDash.IDENT_UI_ADJ_Y or "80px"
  -- "Npx" per UserWindow; Adjustable usa ancoraggio relativo (dentro Mudlet).
  local xs, ys, ws, hs = x .. "px", y .. "px", w .. "px", h .. "px"
  local backend = nil
  local container = nil
  local errUw, errAdj = nil, nil

  -- Preferisci Adjustable: resta DENTRO Mudlet (nswui-like). Mai :load() —
  -- era la causa della UI "alive ma invisibile" con CTUW.
  -- UserWindow (finestra OS) solo se Adjustable non e' disponibile/rotto.
  if type(Adjustable) == "table" and type(Adjustable.Container) == "table" then
    local ok, res = pcall(function()
      return Adjustable.Container:new({
        name = NebbieDash.IDENT_UI_CONTAINER,
        x = adjX,
        y = adjY,
        width = w,
        height = h,
        titleText = "Nebbie — Ident DB",
        titleTxtColor = "white",
        adjLabelstyle = [[
          background-color: rgb(14, 14, 20);
          border: 2px solid rgb(120, 90, 50);
          border-radius: 6px;
        ]],
      })
    end)
    if ok and res then
      container = res
      backend = "adjustable"
    else
      errAdj = tostring(res)
    end
  end

  if not container and type(Geyser) == "table" and type(Geyser.UserWindow) == "table" then
    local ok, res = pcall(function()
      return Geyser.UserWindow:new({
        name = NebbieDash.IDENT_UI_CONTAINER,
        x = xs,
        y = ys,
        width = ws,
        height = hs,
      })
    end)
    if ok and res then
      container = res
      backend = "userwindow"
      pcall(function()
        if type(res.setTitle) == "function" then
          res:setTitle("Nebbie — Ident DB")
        end
      end)
    else
      errUw = tostring(res)
    end
  end

  if not container then
    return nil, nil, "Adjustable=" .. tostring(errAdj) .. " UserWindow=" .. tostring(errUw)
  end

  -- Doppio-clic: convertToUserWindow (se installato) stacca in UserWindow OS
  -- e un secondo doppio-clic la riporta dentro. Non sovrascrivere il callback
  -- CTUW (in 1.16.8 era azzerato per le shell vuote; ora openUserWindow non
  -- gira più su Adjustable, quindi il dblclick è di nuovo sicuro).

  local pad = 4
  local titleH = (backend == "adjustable") and 22 or 4
  local okMc, mcOrErr = pcall(function()
    return Geyser.MiniConsole:new({
      name = NebbieDash.IDENT_UI_CONSOLE,
      x = pad,
      y = titleH,
      width = "100%-" .. tostring(pad * 2),
      height = "100%-" .. tostring(titleH + pad),
    }, container)
  end)
  if not okMc or not mcOrErr then
    pcall(function()
      if type(container.delete) == "function" then container:delete() end
    end)
    return nil, nil, "MiniConsole=" .. tostring(mcOrErr)
  end
  return container, mcOrErr, backend
end

function NebbieDash.initIdentUiWindow()
  if not NebbieDash.canUseIdentUiWindow() then
    cecho("<orange>[NebbieDash] Finestra ident non disponibile (serve Geyser MiniConsole).\n")
    return false
  end
  NebbieDash.cancelIdentUiRebuildTimer()
  -- Riusa solo Adjustable dentro Mudlet. Se e' ancora UserWindow nativo
  -- (sessioni 1.16.4–1.16.8) o Adjustable staccato da CTUW, ricrea Adjustable.
  if NebbieDash.identUiWindowAlive() and NebbieDash._identUiBackend == "adjustable" then
    local c = NebbieDash._identUiContainer
    if not (c and c.isUserWindow) then
      NebbieDash.showIdentUiWindow()
      NebbieDash.refreshIdentUi()
      return true
    end
  end
  NebbieDash.destroyIdentUiWindow()
  NebbieDash.wipeIdentUiSavedState()
  local container, mc, backendOrErr = NebbieDash.createIdentUiShell(
    NebbieDash.IDENT_UI_W, NebbieDash.IDENT_UI_H)
  if not container or not mc then
    cecho("<red>[NebbieDash] Creazione Ident UI fallita: "
      .. tostring(backendOrErr) .. "\n")
    cecho("<grey>Prova <yellow>nidentui rebuild<grey>.\n")
    NebbieDash.destroyIdentUiWindow()
    return false
  end
  NebbieDash._identUiContainer = container
  NebbieDash._identUiGeyser = mc
  NebbieDash._identUiBackend = backendOrErr
  pcall(function() NebbieDash._identUiGeyser:setColor(14, 14, 18, 255) end)
  if type(setMiniConsoleFontSize) == "function" then
    pcall(setMiniConsoleFontSize, NebbieDash.IDENT_UI_CONSOLE, NebbieDash.fontSize or 10)
  end
  if type(enableScrollBar) == "function" then
    pcall(enableScrollBar, NebbieDash.IDENT_UI_CONSOLE, true)
  end
  if type(setMaxLines) == "function" then
    pcall(setMaxLines, NebbieDash.IDENT_UI_CONSOLE, 4000)
  end
  -- Mai Adjustable:load() su Ident UI (fonte dello stato invisibile).
  NebbieDash._identUiCreated = true
  NebbieDash.showIdentUiWindow({ resetGeom = true })
  NebbieDash.updateIdentUiWrap()
  NebbieDash.refreshIdentUi()
  NebbieDash.armIdentUiResizeWatch()
  return true
end

function NebbieDash.isIdentArchived(entry)
  if type(entry) ~= "table" then return false end
  -- Qualsiasi truthy (true/1/"true") da sync/JSON; non solo == true.
  local a = entry.archived
  if a == true or a == 1 or a == "1" or a == "true" or a == "yes" then
    return true
  end
  local st = entry.possession and entry.possession.status
  if st == "archived" or st == "destroyed" then
    return true
  end
  return false
end

function NebbieDash.identLifecycleStatus(entry)
  if not entry then return "unknown" end
  if entry.archived then
    local via = entry.archiveVia or (entry.possession and entry.possession.via)
    if via == "destroy" or (entry.possession and entry.possession.status == "destroyed") then
      return "destroyed"
    end
    return "archived"
  end
  local st = entry.possession and entry.possession.status
  return st or "unknown"
end

-- Soft-delete: tiene la scheda identify, la nasconde da Attivi (tab Deleted).
function NebbieDash.archiveIdentEntry(key, reason, via)
  key = key or ""
  if key == "" then return false, "chiave vuota" end
  NebbieDash.identDb = NebbieDash.identDb or { entries = {} }
  NebbieDash.identDb.entries = NebbieDash.identDb.entries or {}
  local entry = NebbieDash.identDb.entries[key]
  if not entry then return false, "non trovato" end
  local now = os.time()
  entry.archived = true
  entry.archivedAt = now
  entry.archiveReason = reason or "manual"
  entry.archiveVia = via or "manual"
  entry.lastAt = math.max(tonumber(entry.lastAt) or 0, now)
  local prevChar = entry.possession and entry.possession.character
  entry.possession = {
    status = (via == "destroy") and "destroyed" or "archived",
    character = nil,
    at = now,
    via = via or "archive",
    from = prevChar,
    displaySeen = entry.possession and entry.possession.displaySeen,
  }
  if NebbieDash._identDropPending and NebbieDash._identDropPending.key == key then
    NebbieDash._identDropPending = nil
  end
  local st = NebbieDash._identUiState
  if st and st.selectedKey == key then
    st.selectedKey = nil
    st.view = "list"
  end
  if st and st.pendingDeleteKey == key then
    st.pendingDeleteKey = nil
  end
  NebbieDash.scheduleIdentDbSave()
  return true, entry
end

function NebbieDash.restoreIdentEntry(key)
  key = key or ""
  local entry = NebbieDash.identDb and NebbieDash.identDb.entries and NebbieDash.identDb.entries[key]
  if not entry then return false, "non trovato" end
  local now = os.time()
  entry.archived = false
  entry.archivedAt = nil
  entry.archiveReason = nil
  entry.archiveVia = nil
  entry.lastAt = math.max(tonumber(entry.lastAt) or 0, now)
  entry.possession = {
    status = "unknown",
    character = nil,
    at = now,
    via = "restore",
    from = nil,
    displaySeen = entry.possession and entry.possession.displaySeen,
  }
  NebbieDash.scheduleIdentDbSave()
  return true, entry
end

-- Hard purge (solo esplicito): rimuove del tutto dal DB.
function NebbieDash.purgeIdentEntry(key)
  key = key or ""
  if key == "" then return false, "chiave vuota" end
  NebbieDash.identDb = NebbieDash.identDb or { entries = {} }
  NebbieDash.identDb.entries = NebbieDash.identDb.entries or {}
  if not NebbieDash.identDb.entries[key] then return false, "non trovato" end
  NebbieDash.identDb.entries[key] = nil
  if NebbieDash._identDropPending and NebbieDash._identDropPending.key == key then
    NebbieDash._identDropPending = nil
  end
  local st = NebbieDash._identUiState
  if st and st.selectedKey == key then
    st.selectedKey = nil
    st.view = "list"
  end
  if st and st.pendingDeleteKey == key then
    st.pendingDeleteKey = nil
  end
  NebbieDash.scheduleIdentDbSave()
  return true
end

-- Retrocompat: delete = soft archive (non purge).
function NebbieDash.deleteIdentEntry(key)
  return NebbieDash.archiveIdentEntry(key, "manual", "manual")
end

function NebbieDash.markIdentDestroyedByItemText(itemText)
  itemText = itemText or ""
  local entry = select(1, NebbieDash.matchIdentEntryByItemText(itemText, {
    preferChar = NebbieDash.currentChar,
    includeArchived = false,
  }))
  if not entry then
    -- prova anche senza filtro cedibile / preferChar largo
    entry = select(1, NebbieDash.matchIdentEntryByItemText(itemText, {
      preferChar = NebbieDash.currentChar,
      onlyCedibile = false,
    }))
  end
  if not entry or not entry.key then return nil end
  NebbieDash.archiveIdentEntry(entry.key, "destroyed", "destroy")
  return entry
end

function NebbieDash.onIdentDestroyLine()
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  text = NebbieDash.stripColors(text):match("^%s*(.-)%s*$") or ""
  local item = text:match("^Distruggi%s+(.+)%.%s*$")
  if not item then return end
  local entry = NebbieDash.markIdentDestroyedByItemText(item)
  if entry then
    cecho(string.format(
      "<orange>[NebbieDash] Ident: <white>%s<orange> → distrutto (tab Deleted, ripristinabile).\\n",
      entry.objectName or item))
    if NebbieDash._identUiCreated and not NebbieDash._identUiHidden then
      NebbieDash.refreshIdentUi()
    end
  end
end

function NebbieDash.getIdentEntryByKey(key)
  return NebbieDash.identDb and NebbieDash.identDb.entries and NebbieDash.identDb.entries[key]
end

function NebbieDash.collectIdentUiEntries()
  local st = NebbieDash.ensureIdentUiState()
  local tab = st.tab or "active"
  if tab ~= "deleted" then tab = "active" end
  st.tab = tab
  -- Archiviati SOLO nel tab deleted/Archiviati; Attivi non li include mai.
  local includeArch = (tab == "deleted")
  local listOpts = { includeArchived = includeArch }
  local results
  if st.charFilter and st.charFilter ~= "" then
    results = NebbieDash.listIdentDbByCharacter(st.charFilter, listOpts)
  else
    results = NebbieDash.searchIdentDb(st.filter or "", listOpts)
  end
  local filtered = {}
  for _, e in ipairs(results) do
    local arch = NebbieDash.isIdentArchived(e)
    if tab == "deleted" then
      if arch then table.insert(filtered, e) end
    else
      if not arch then table.insert(filtered, e) end
    end
  end
  results = filtered
  if st.charFilter and st.charFilter ~= "" and st.filter and st.filter ~= "" then
    local q = st.filter:lower()
    filtered = {}
    for _, e in ipairs(results) do
      local hay = table.concat({
        e.objectName or "", e.objectType or "", e.flags or "",
        table.concat(e.affects or {}, " "),
        table.concat(NebbieDash.identWearSlotsList(e), " "),
      }, " "):lower()
      if hay:find(q, 1, true) then table.insert(filtered, e) end
    end
    results = filtered
  end
  if st.onlyCedibile then
    filtered = {}
    for _, e in ipairs(results) do
      if e.cedibile then table.insert(filtered, e) end
    end
    results = filtered
  end
  if st.slotFilter and st.slotFilter ~= "" then
    local needle = st.slotFilter:lower()
    filtered = {}
    for _, e in ipairs(results) do
      if NebbieDash.identEntryMatchesWearSlotFilter(e, needle) then
        table.insert(filtered, e)
      end
    end
    results = filtered
  end
  local sort = st.sort or "name"
  table.sort(results, function(a, b)
    if sort == "recent" then
      return (a.lastAt or 0) > (b.lastAt or 0)
    end
    if sort == "type" then
      local ta, tb = a.objectType or "", b.objectType or ""
      if ta ~= tb then return ta < tb end
    end
    if sort == "slot" then
      local sa = NebbieDash.primaryIdentWearSlot(a) or "\xff"
      local sb = NebbieDash.primaryIdentWearSlot(b) or "\xff"
      if sa ~= sb then return sa < sb end
    end
    return (a.objectName or "") < (b.objectName or "")
  end)
  return results
end

function NebbieDash.identUiToolbar()
  local st = NebbieDash.ensureIdentUiState()
  local tab = st.tab or "active"
  NebbieDash.identUiCecho("<grey>Totale DB: <white>" .. tostring(NebbieDash.identDbEntryCount())
    .. "  <grey>| filtro: <yellow>" .. ((st.filter ~= "" and st.filter) or "(nessuno)")
    .. "  <grey>| PG: <yellow>" .. ((st.charFilter ~= "" and st.charFilter) or "tutti")
    .. "  <grey>| sort: <yellow>" .. tostring(st.sort)
    .. (st.onlyCedibile and "  <green>[solo cedibili]" or "")
    .. "\n")
  NebbieDash.identUiCechoLink(
    tab == "active" and "<green>[Attivi]" or "<grey>[Attivi]",
    "NebbieDash.identUiSetTab(\"active\")", "Solo schede non archiviate")
  NebbieDash.identUiCecho(" ")
  NebbieDash.identUiCechoLink(
    tab == "deleted" and "<orange>[Archiviati]" or "<grey>[Archiviati]",
    "NebbieDash.identUiSetTab(\"deleted\")", "Solo archiviati / distrutti (ripristinabili)")
  NebbieDash.identUiCecho("\n")
  NebbieDash.identUiCechoLink("<cyan>[lista]", "NebbieDash.identUiShowList()", "Torna alla lista")
  NebbieDash.identUiCecho(" ")
  NebbieDash.identUiCechoLink("<cyan>[refresh]", "NebbieDash.refreshIdentUi()", "Ricarica vista")
  NebbieDash.identUiCecho(" ")
  NebbieDash.identUiCechoLink("<yellow>[sort nome]", "NebbieDash.identUiSetSort(\"name\")", "Ordina per nome")
  NebbieDash.identUiCecho(" ")
  NebbieDash.identUiCechoLink("<yellow>[sort data]", "NebbieDash.identUiSetSort(\"recent\")", "Ordina per ultimo ident")
  NebbieDash.identUiCecho(" ")
  NebbieDash.identUiCechoLink("<yellow>[sort tipo]", "NebbieDash.identUiSetSort(\"type\")", "Ordina per tipo")
  NebbieDash.identUiCecho(" ")
  NebbieDash.identUiCechoLink("<yellow>[sort slot]", "NebbieDash.identUiSetSort(\"slot\")", "Ordina per slot indossabile")
  NebbieDash.identUiCecho("\n")
  NebbieDash.identUiCechoLink(
    st.onlyCedibile and "<green>[cedibili: ON]" or "<grey>[cedibili: off]",
    "NebbieDash.identUiToggleCedibileFilter()",
    "Mostra solo oggetti cedibili")
  NebbieDash.identUiCecho(" ")
  local slotLab = (st.slotFilter ~= "" and st.slotFilter) or "tutti"
  NebbieDash.identUiCechoLink(
    "<cyan>[slot: " .. slotLab .. "]",
    "NebbieDash.identUiOpenSlotFilterPicker()",
    "Filtra per slot indossabile")
  NebbieDash.identUiCecho(" ")
  if NebbieDash.currentChar and NebbieDash.currentChar ~= ""
      and not NebbieDash.isIdentExcludedChar(NebbieDash.currentChar) then
    NebbieDash.identUiCechoLink(
      "<magenta>[PG: " .. NebbieDash.currentChar .. "]",
      string.format("NebbieDash.identUiSetCharFilter(%q)", NebbieDash.currentChar),
      "Filtra possesso/ident del PG attivo")
    NebbieDash.identUiCecho(" ")
  end
  NebbieDash.identUiCechoLink("<grey>[reset filtri]", "NebbieDash.identUiResetFilters()", "Azzera filtri")
  NebbieDash.identUiCecho("\n")
  -- Niente <...> letterali in cecho (sono tag colore); usiamo [arg].
  NebbieDash.identUiCecho(
    "<grey>Comandi: <yellow>nidentui filter [testo]<grey> · <yellow>nidentui slot [pos]<grey> · "
      .. "<yellow>nidentui char [Pg]<grey> · <yellow>nidentui del [ogg]\n")
  NebbieDash.identUiCecho(
    "<grey>Allarga la finestra: il testo si riadatta da solo. Slot: da eq (neq) o tag manuale.\n")
  NebbieDash.identUiCecho("<grey>─────────────────────────────────────\n")
end

function NebbieDash.refreshIdentUi()
  if not NebbieDash._identUiCreated or NebbieDash._identUiHidden then return end
  NebbieDash.ensureIdentUiState()
  NebbieDash.updateIdentUiWrap()
  NebbieDash.clearIdentUiWindow()
  NebbieDash.identUiToolbar()
  local st = NebbieDash._identUiState
  if st.view == "slots" and st.selectedKey then
    NebbieDash.renderIdentUiSlotPicker(st.selectedKey)
  elseif st.view == "detail" and st.selectedKey then
    NebbieDash.renderIdentUiDetail(st.selectedKey)
  else
    NebbieDash.renderIdentUiList()
  end
  NebbieDash.armIdentUiResizeWatch()
end

function NebbieDash.renderIdentUiList()
  local st = NebbieDash._identUiState
  local all = NebbieDash.collectIdentUiEntries()
  local pageSize = st.pageSize or 12
  local pages = math.max(1, math.ceil(#all / pageSize))
  if st.page > pages then st.page = pages end
  if st.page < 1 then st.page = 1 end
  local from = (st.page - 1) * pageSize + 1
  local to = math.min(#all, st.page * pageSize)
  NebbieDash.identUiCecho(string.format(
    "<green>%d risultati<grey> — pagina <white>%d/%d\n", #all, st.page, pages))
  if #all == 0 then
    NebbieDash.identUiCecho("<orange>(nessuna entry — prova nidentui reset oppure identify in gioco)\n")
    return
  end
  if pages > 1 then
    if st.page > 1 then
      NebbieDash.identUiCechoLink(
        "<cyan>[«« inizio]", "NebbieDash.identUiGotoPage(1)", "Prima pagina")
      NebbieDash.identUiCecho("  ")
      NebbieDash.identUiCechoLink(
        "<cyan>[« prec]", "NebbieDash.identUiPage(-1)", "Pagina precedente")
      NebbieDash.identUiCecho("  ")
    end
    if st.page < pages then
      NebbieDash.identUiCechoLink(
        "<cyan>[succ »]", "NebbieDash.identUiPage(1)", "Pagina successiva")
      NebbieDash.identUiCecho("  ")
      NebbieDash.identUiCechoLink(
        "<cyan>[fine »»]",
        string.format("NebbieDash.identUiGotoPage(%d)", pages),
        "Ultima pagina")
    end
    NebbieDash.identUiCecho("\n")
  end

  NebbieDash._identUiRows = {}
  local rowIdx = 0
  -- Numero visualizzato = indice assoluto nella lista filtrata (continua
  -- tra le pagine: pag.2 parte da pageSize+1, non da 1).
  local numWidth = math.max(2, #tostring(#all))
  local numFmt = "<grey>%" .. tostring(numWidth) .. "d. "
  for i = from, to do
    local entry = all[i]
    rowIdx = rowIdx + 1
    NebbieDash._identUiRows[rowIdx] = entry
    local poss = entry.possession
    local possTxt = ""
    if poss and poss.status == "held" and poss.character then
      possTxt = " <grey>@" .. poss.character
    elseif poss and poss.status == "ground" then
      possTxt = " <orange>@terra"
    end
    local ced = entry.cedibile and " <green>●" or " <grey>○"
    local rare = entry.rare and " <orange>R" or ""
    local slotTxt = ""
    local slots = NebbieDash.identWearSlotsList(entry)
    if #slots > 0 then
      slotTxt = " <cyan>[" .. table.concat(slots, "/") .. "]"
    end
    NebbieDash.identUiCecho(string.format(numFmt, i))
    NebbieDash.identUiCechoLink(
      "<yellow>" .. (entry.objectName or "?"),
      string.format("NebbieDash.identUiOpenRow(%d)", rowIdx),
      "Apri dettaglio")
    NebbieDash.identUiCecho(string.format(
      " <white>(%s)%s%s%s%s\n",
      entry.objectType or "?", ced, rare, slotTxt, possTxt))
    NebbieDash.identUiCecho("    ")
    NebbieDash.identUiCechoLink(
      "<red>[x]",
      string.format("NebbieDash.identUiAskDelete(%d)", rowIdx),
      "Elimina entry")
    NebbieDash.identUiCecho(" ")
    NebbieDash.identUiCechoLink(
      entry.cedibile and "<green>[ced]" or "<grey>[ced]",
      string.format("NebbieDash.identUiToggleCedibileRow(%d)", rowIdx),
      "Toggle cedibile")
    NebbieDash.identUiCecho(" ")
    NebbieDash.identUiCechoLink(
      "<cyan>[slot]",
      string.format("NebbieDash.identUiOpenSlotEditor(%d)", rowIdx),
      "Imposta slot indossabile")
    if entry.affects and #entry.affects > 0 then
      -- Niente troncatura fissa: il wrap della mini-console segue la larghezza.
      NebbieDash.identUiCecho("\n    <grey>" .. table.concat(entry.affects, " | "))
    end
    NebbieDash.identUiCecho("\n")
  end
end

function NebbieDash.renderIdentUiDetail(key)
  local entry = NebbieDash.getIdentEntryByKey(key)
  if not entry then
    NebbieDash.identUiCecho("<orange>Entry non trovata.\n")
    NebbieDash._identUiState.view = "list"
    NebbieDash._identUiState.selectedKey = nil
    return
  end
  NebbieDash._identUiRows = { entry }
  for _, lineTxt in ipairs(NebbieDash.formatIdentDbEntry(entry, true)) do
    NebbieDash.identUiCecho(lineTxt .. "\n")
  end
  local slots = NebbieDash.identWearSlotsList(entry)
  if #slots > 0 then
    NebbieDash.identUiCecho("  <grey>slot:<cyan> " .. table.concat(slots, ", ")
      .. (entry.wearSlotsManual and " <grey>(manuale)" or " <grey>(da eq/tag)") .. "\n")
  else
    NebbieDash.identUiCecho("  <grey>slot:<white> (sconosciuto — indossa + neq, oppure [imposta slot])\n")
  end
  if entry.archived then
    NebbieDash.identUiCecho("<orange>Stato: Deleted ("
      .. tostring(NebbieDash.identLifecycleStatus(entry))
      .. (entry.archiveReason and (", " .. entry.archiveReason) or "")
      .. ")\n")
  end
  if entry.formerNames and #entry.formerNames > 0 then
    NebbieDash.identUiCecho("<grey>Nomi precedenti: <white>"
      .. table.concat(entry.formerNames, ", ") .. "\n")
  end
  NebbieDash.identUiCecho("<grey>─────────────────────────────────────\n")
  NebbieDash.identUiCecho("<white>Azioni: ")
  local pending = NebbieDash._identUiState.pendingDeleteKey == key
  if entry.archived then
    NebbieDash.identUiCechoLink(
      "<green>[ripristina]",
      "NebbieDash.identUiRestoreSelected()",
      "Torna in Attivi")
    NebbieDash.identUiCecho(" ")
    NebbieDash.identUiCechoLink(
      "<red>[purge definitivo]",
      "NebbieDash.identUiPurgeSelected()",
      "Cancella dal DB senza ripristino")
  elseif pending then
    NebbieDash.identUiCechoLink(
      "<red><b>[CONFERMA ARCHIVIA]</b>",
      "NebbieDash.identUiConfirmDelete()",
      "Sposta in Deleted (ripristinabile)")
    NebbieDash.identUiCecho(" ")
    NebbieDash.identUiCechoLink(
      "<grey>[annulla]",
      "NebbieDash.identUiCancelDelete()",
      "Annulla")
  else
    NebbieDash.identUiCechoLink(
      "<red>[archivia]",
      "NebbieDash.identUiAskDelete(1)",
      "Sposta in tab Deleted")
  end
  NebbieDash.identUiCecho(" ")
  NebbieDash.identUiCechoLink(
    entry.cedibile and "<green>[togli cedibile]" or "<yellow>[rendi cedibile]",
    "NebbieDash.identUiToggleCedibileRow(1)",
    "Toggle flag cedibile")
  NebbieDash.identUiCecho(" ")
  NebbieDash.identUiCechoLink(
    "<cyan>[imposta slot]",
    "NebbieDash.identUiOpenSlotEditor(1)",
    "Scegli slot indossabile")
  if #slots > 0 then
    NebbieDash.identUiCecho(" ")
    NebbieDash.identUiCechoLink(
      "<grey>[pulisci slot]",
      "NebbieDash.identUiClearWearSlots()",
      "Rimuovi slot salvati")
  end
  NebbieDash.identUiCecho("\n")
  if NebbieDash.currentChar and NebbieDash.currentChar ~= "" then
    NebbieDash.identUiCechoLink(
      "<magenta>[possesso → " .. NebbieDash.currentChar .. "]",
      string.format("NebbieDash.identUiAssignHold(%q)", NebbieDash.currentChar),
      "Assegna possesso al PG attivo")
    NebbieDash.identUiCecho(" ")
  end
  local who = (entry.possession and entry.possession.character)
    or entry.lastCharacter
  if who and who ~= "" then
    NebbieDash.identUiCechoLink(
      "<cyan>[export CSV " .. who .. "]",
      string.format("NebbieDash.identUiExportChar(%q)", who),
      "Esporta CSV identify di questo PG")
  end
  NebbieDash.identUiCecho("\n")
end

function NebbieDash.identUiShowList()
  local st = NebbieDash._identUiState
  st.view = "list"
  st.selectedKey = nil
  st.pendingDeleteKey = nil
  NebbieDash.refreshIdentUi()
end

function NebbieDash.identUiOpenRow(idx)
  local entry = NebbieDash._identUiRows and NebbieDash._identUiRows[idx]
  if not entry then return end
  local st = NebbieDash._identUiState
  st.view = "detail"
  st.selectedKey = entry.key
  st.pendingDeleteKey = nil
  NebbieDash.refreshIdentUi()
end

function NebbieDash.identUiAskDelete(idx)
  local entry = NebbieDash._identUiRows and NebbieDash._identUiRows[idx]
  if not entry or not entry.key then return end
  NebbieDash._identUiState.pendingDeleteKey = entry.key
  if NebbieDash._identUiState.view ~= "detail" then
    NebbieDash._identUiState.view = "detail"
    NebbieDash._identUiState.selectedKey = entry.key
  end
  NebbieDash.refreshIdentUi()
  cecho("<orange>[NebbieDash] Conferma archivio (Deleted) di <white>"
    .. (entry.objectName or entry.key) .. "<orange> nella finestra Ident.\n")
end

function NebbieDash.identUiCancelDelete()
  NebbieDash._identUiState.pendingDeleteKey = nil
  NebbieDash.refreshIdentUi()
end

function NebbieDash.identUiSetTab(tab)
  local st = NebbieDash.ensureIdentUiState()
  tab = tab or "active"
  if tab == "all" or (tab ~= "active" and tab ~= "deleted") then
    tab = "active"
  end
  st.tab = tab
  st.page = 1
  st.view = "list"
  NebbieDash.refreshIdentUi()
end

function NebbieDash.identUiConfirmDelete()
  local st = NebbieDash.ensureIdentUiState()
  local key = st.pendingDeleteKey
  if not key then return end
  local entry = NebbieDash.getIdentEntryByKey(key)
  local name = entry and entry.objectName or key
  -- Conserva tab + pagina correnti (non saltare ad Archiviati / pagina 1).
  local keepTab = st.tab or "active"
  local keepPage = tonumber(st.page) or 1
  local ok = NebbieDash.archiveIdentEntry(key, "manual", "manual")
  if ok then
    cecho("<green>[NebbieDash] Ident archiviato (vedi <yellow>[Archiviati]<green>): <white>"
      .. tostring(name) .. "<green> (ripristinabile).\n")
  else
    cecho("<orange>[NebbieDash] Archivio fallito per <white>" .. tostring(key) .. "\n")
  end
  st.pendingDeleteKey = nil
  st.view = "list"
  st.selectedKey = nil
  st.tab = keepTab
  st.page = keepPage
  NebbieDash.refreshIdentUi()
end

function NebbieDash.identUiRestoreSelected()
  local key = NebbieDash._identUiState.selectedKey
  if not key then return end
  local entry = NebbieDash.getIdentEntryByKey(key)
  local name = entry and entry.objectName or key
  local ok = NebbieDash.restoreIdentEntry(key)
  if ok then
    cecho("<green>[NebbieDash] Ident ripristinato: <white>" .. tostring(name) .. "\n")
    NebbieDash._identUiState.tab = "active"
    NebbieDash._identUiState.view = "list"
    NebbieDash._identUiState.selectedKey = nil
  else
    cecho("<orange>[NebbieDash] Ripristino fallito.\n")
  end
  NebbieDash.refreshIdentUi()
end

function NebbieDash.identUiPurgeSelected()
  local key = NebbieDash._identUiState.selectedKey
  if not key then return end
  local entry = NebbieDash.getIdentEntryByKey(key)
  local name = entry and entry.objectName or key
  local ok = NebbieDash.purgeIdentEntry(key)
  if ok then
    cecho("<orange>[NebbieDash] Ident rimosso definitivamente: <white>" .. tostring(name) .. "\n")
    NebbieDash._identUiState.view = "list"
    NebbieDash._identUiState.selectedKey = nil
  end
  NebbieDash.refreshIdentUi()
end

function NebbieDash.identUiToggleCedibileRow(idx)
  local entry = NebbieDash._identUiRows and NebbieDash._identUiRows[idx]
  if not entry then return end
  NebbieDash.setIdentCedibile(entry, not entry.cedibile, true)
  cecho(string.format(
    "<green>[NebbieDash] <white>%s<green> → %s\n",
    entry.objectName or "?",
    entry.cedibile and "cedibile" or "non cedibile"))
  NebbieDash.refreshIdentUi()
end

function NebbieDash.identUiAssignHold(charName)
  local key = NebbieDash._identUiState.selectedKey
  local entry = NebbieDash.getIdentEntryByKey(key)
  if not entry then return end
  NebbieDash.setIdentPossession(entry, "held", charName, "hold", nil,
    entry.possession and entry.possession.character)
  cecho(string.format(
    "<green>[NebbieDash] Possesso <white>%s<green> → <yellow>%s\n",
    entry.objectName or "?", charName))
  NebbieDash.refreshIdentUi()
end

function NebbieDash.identUiExportChar(charName)
  NebbieDash.exportIdentDbCsvForCharacter(charName)
end

function NebbieDash.identUiSetSort(sort)
  NebbieDash._identUiState.sort = sort or "name"
  NebbieDash._identUiState.page = 1
  NebbieDash._identUiState.view = "list"
  NebbieDash.refreshIdentUi()
end

function NebbieDash.identUiToggleCedibileFilter()
  local st = NebbieDash._identUiState
  st.onlyCedibile = not st.onlyCedibile
  st.page = 1
  st.view = "list"
  NebbieDash.refreshIdentUi()
end

function NebbieDash.identUiSetCharFilter(charName)
  local st = NebbieDash._identUiState
  if st.charFilter == charName then
    st.charFilter = ""
  else
    st.charFilter = charName or ""
  end
  st.page = 1
  st.view = "list"
  NebbieDash.refreshIdentUi()
end

function NebbieDash.identUiSetSlotFilter(slotLabel)
  local st = NebbieDash._identUiState
  slotLabel = NebbieDash.normalizeWearSlotLabel(slotLabel or "")
  if st.slotFilter == slotLabel then
    st.slotFilter = ""
  else
    st.slotFilter = slotLabel
  end
  st.page = 1
  st.view = "list"
  st.selectedKey = nil
  NebbieDash.refreshIdentUi()
end

function NebbieDash.identUiOpenSlotFilterPicker()
  local st = NebbieDash._identUiState
  st.view = "list"
  st.selectedKey = nil
  NebbieDash.clearIdentUiWindow()
  NebbieDash.identUiToolbar()
  NebbieDash.identUiCecho("<green>Filtro slot — scegli una posizione (o reset):\n")
  NebbieDash.identUiCechoLink(
    "<grey>[tutti / reset slot]",
    "NebbieDash.identUiSetSlotFilter(\"\")",
    "Togli filtro slot")
  NebbieDash.identUiCecho("\n")
  for _, loc in ipairs(NebbieDash.identWearSlotChoices()) do
    NebbieDash.identUiCechoLink(
      "<cyan>[" .. loc .. "]",
      string.format("NebbieDash.identUiSetSlotFilter(%q)", loc),
      "Filtra oggetti per " .. loc)
    NebbieDash.identUiCecho("  ")
  end
  NebbieDash.identUiCecho("\n")
  NebbieDash.identUiCechoLink("<grey>[« lista]", "NebbieDash.identUiShowList()", "Torna alla lista")
  NebbieDash.identUiCecho("\n")
end

function NebbieDash.identUiOpenSlotEditor(idx)
  local entry = NebbieDash._identUiRows and NebbieDash._identUiRows[idx]
  if not entry or not entry.key then return end
  local st = NebbieDash._identUiState
  st.view = "slots"
  st.selectedKey = entry.key
  st.pendingDeleteKey = nil
  NebbieDash.refreshIdentUi()
end

function NebbieDash.renderIdentUiSlotPicker(key)
  local entry = NebbieDash.getIdentEntryByKey(key)
  if not entry then
    NebbieDash._identUiState.view = "list"
    NebbieDash.renderIdentUiList()
    return
  end
  NebbieDash._identUiRows = { entry }
  NebbieDash.identUiCecho("<green>Imposta slot per <yellow>" .. (entry.objectName or "?") .. "\n")
  local cur = NebbieDash.identWearSlotsList(entry)
  if #cur > 0 then
    NebbieDash.identUiCecho("<grey>Attuali: <cyan>" .. table.concat(cur, ", ") .. "\n")
  else
    NebbieDash.identUiCecho("<grey>Attuali: (nessuno)\n")
  end
  NebbieDash.identUiCecho("<grey>Click = imposta quello slot (sostituisce). Si possono aggiungere altri da eq.\n")
  for _, loc in ipairs(NebbieDash.identWearSlotChoices()) do
    local mark = ""
    for _, s in ipairs(cur) do
      if s == loc then mark = " <green>✓"; break end
    end
    NebbieDash.identUiCechoLink(
      "<cyan>[" .. loc .. "]" .. mark,
      string.format("NebbieDash.identUiApplyWearSlot(%q)", loc),
      "Imposta slot " .. loc)
    NebbieDash.identUiCecho("\n")
  end
  NebbieDash.identUiCechoLink(
    "<grey>[pulisci slot]",
    "NebbieDash.identUiClearWearSlots()",
    "Rimuovi tutti gli slot")
  NebbieDash.identUiCecho("  ")
  NebbieDash.identUiCechoLink(
    "<yellow>[« lista]",
    "NebbieDash.identUiShowList()",
    "Torna alla lista")
  NebbieDash.identUiCecho("\n")
end

function NebbieDash.identUiApplyWearSlot(loc)
  local key = NebbieDash._identUiState.selectedKey
  local entry = NebbieDash.getIdentEntryByKey(key)
  if not entry then return end
  NebbieDash.setIdentWearSlotsManual(entry, { loc })
  cecho(string.format(
    "<green>[NebbieDash] Slot <white>%s<green> → <cyan>%s\n",
    entry.objectName or "?", loc))
  -- Dopo il tag manuale torna alla lista (non al dettaglio): flusso tipico
  -- e' [slot] dalla lista → scegli → vedi subito lo slot in riga.
  local st = NebbieDash._identUiState
  st.view = "list"
  st.selectedKey = nil
  st.pendingDeleteKey = nil
  NebbieDash.refreshIdentUi()
end

function NebbieDash.identUiClearWearSlots()
  local key = NebbieDash._identUiState.selectedKey
  local entry = NebbieDash.getIdentEntryByKey(key)
  if not entry then return end
  entry.wearSlots = {}
  entry.wearSlotsManual = true
  NebbieDash.scheduleIdentDbSave()
  cecho("<green>[NebbieDash] Slot azzerati per <white>" .. (entry.objectName or "?") .. "\n")
  local st = NebbieDash._identUiState
  if st.view == "slots" then
    st.view = "list"
    st.selectedKey = nil
    st.pendingDeleteKey = nil
  end
  NebbieDash.refreshIdentUi()
end

function NebbieDash.identUiResetFilters()
  local st = NebbieDash.ensureIdentUiState()
  st.filter = ""
  st.charFilter = ""
  st.slotFilter = ""
  st.onlyCedibile = false
  st.sort = "name"
  st.page = 1
  st.view = "list"
  st.tab = "active"
  st.pendingDeleteKey = nil
  NebbieDash.refreshIdentUi()
end

function NebbieDash.identUiPage(delta)
  local st = NebbieDash.ensureIdentUiState()
  st.page = (st.page or 1) + (delta or 0)
  st.view = "list"
  NebbieDash.refreshIdentUi()
end

function NebbieDash.identUiGotoPage(page)
  local st = NebbieDash.ensureIdentUiState()
  st.page = math.max(1, tonumber(page) or 1)
  st.view = "list"
  NebbieDash.refreshIdentUi()
end

function NebbieDash.cmdIdentUi(argStr)
  argStr = (argStr or ""):match("^%s*(.-)%s*$") or ""
  local mode, rest = argStr:match("^(%S+)%s+(.-)%s*$")
  if not mode then mode, rest = argStr, "" end
  mode = (mode or ""):lower()

  if mode == "off" or mode == "hide" or mode == "close" then
    if NebbieDash._identUiCreated then NebbieDash.hideIdentUiWindow() end
    cecho("<grey>[NebbieDash] Finestra Ident nascosta (<yellow>nidentui<grey> per riaprire).\n")
    return
  end

  if mode == "rebuild" or mode == "force" or mode == "new" then
    -- Sincrono: il defer 0.2s lasciava rebuild "appeso" e un secondo
    -- `nidentui` creava un'altra finestra mentre il timer era ancora in coda.
    NebbieDash.cancelIdentUiRebuildTimer()
    NebbieDash.destroyIdentUiWindow()
    if not NebbieDash.initIdentUiWindow() then
      cecho("<red>[NebbieDash] nidentui rebuild fallito (vedi messaggio sopra).\n")
      return
    end
    NebbieDash.showIdentUiWindow({ resetGeom = true })
    cecho("<green>[NebbieDash] Finestra Ident ricostruita"
      .. (NebbieDash._identUiBackend and (" (" .. NebbieDash._identUiBackend .. ")") or "")
      .. " "
      .. tostring(NebbieDash.IDENT_UI_W) .. "x" .. tostring(NebbieDash.IDENT_UI_H)
      .. ".\n")
    return
  end

  if mode == "debug" or mode == "status" then
    cecho("<green>[NebbieDash] nidentui debug\n")
    cecho("<grey>  created=<white>" .. tostring(NebbieDash._identUiCreated)
      .. "<grey> hidden=<white>" .. tostring(NebbieDash._identUiHidden)
      .. "<grey> alive=<white>" .. tostring(NebbieDash.identUiWindowAlive())
      .. "<grey> backend=<white>" .. tostring(NebbieDash._identUiBackend) .. "\n")
    cecho("<grey>  container=<white>" .. tostring(NebbieDash._identUiContainer ~= nil)
      .. "<grey> geyser=<white>" .. tostring(NebbieDash._identUiGeyser ~= nil) .. "\n")
    local c = NebbieDash._identUiContainer
    local g = NebbieDash._identUiGeyser
    if c then
      local cx, cy, cw, ch = "?", "?", "?", "?"
      pcall(function()
        if type(c.get_x) == "function" then cx = tostring(c:get_x()) end
        if type(c.get_y) == "function" then cy = tostring(c:get_y()) end
        if type(c.get_width) == "function" then cw = tostring(c:get_width()) end
        if type(c.get_height) == "function" then ch = tostring(c:get_height()) end
      end)
      cecho("<grey>  geom x=<white>" .. cx .. "<grey> y=<white>" .. cy
        .. "<grey> w=<white>" .. cw .. "<grey> h=<white>" .. ch .. "\n")
      cecho("<grey>  isUserWindow=<white>" .. tostring(c.isUserWindow)
        .. "<grey> hasUserwindow=<white>" .. tostring(c.userwindow ~= nil) .. "\n")
      if type(c.windowList) == "table" then
        cecho("<grey>  parent.windowList console=<white>"
          .. tostring(c.windowList[NebbieDash.IDENT_UI_CONSOLE] ~= nil) .. "\n")
      end
    end
    if g and type(g.get_width) == "function" then
      local ok, gw = pcall(function() return g:get_width() end)
      cecho("<grey>  console get_width=<white>"
        .. tostring(ok and gw or ("err:" .. tostring(gw))) .. "\n")
    end
    cecho("<grey>  convertAdj=<white>"
      .. tostring(type(convertAdj) == "table" and type(convertAdj.Init) == "function")
      .. "<grey> Geyser.UserWindow=<white>"
      .. tostring(type(Geyser) == "table" and type(Geyser.UserWindow) == "table")
      .. "\n")
    if type(Geyser) == "table" and type(Geyser.windowList) == "table" then
      local list = Geyser.windowList
      cecho("<grey>  windowList container=<white>"
        .. tostring(list[NebbieDash.IDENT_UI_CONTAINER] ~= nil)
        .. "<grey> console=<white>" .. tostring(list[NebbieDash.IDENT_UI_CONSOLE] ~= nil)
        .. "<grey> userWindow=<white>"
        .. tostring(list[NebbieDash.IDENT_UI_USERWINDOW] ~= nil) .. "\n")
    end
    return
  end

  if mode == "filter" or mode == "cerca" or mode == "q" then
    NebbieDash._identUiState.filter = rest or ""
    NebbieDash._identUiState.page = 1
    NebbieDash._identUiState.view = "list"
    if not NebbieDash.initIdentUiWindow() then return end
    return
  end

  if mode == "char" or mode == "pg" then
    NebbieDash._identUiState.charFilter = rest or ""
    NebbieDash._identUiState.page = 1
    NebbieDash._identUiState.view = "list"
    if not NebbieDash.initIdentUiWindow() then return end
    return
  end

  if mode == "slot" or mode == "wear" then
    local slotArg = (rest or ""):match("^%s*(.-)%s*$") or ""
    if slotArg == "" or slotArg == "all" or slotArg == "tutti" or slotArg == "reset" then
      NebbieDash._identUiState.slotFilter = ""
    else
      NebbieDash._identUiState.slotFilter = NebbieDash.normalizeWearSlotLabel(slotArg)
    end
    NebbieDash._identUiState.page = 1
    NebbieDash._identUiState.view = "list"
    if not NebbieDash.initIdentUiWindow() then return end
    return
  end

  if mode == "reset" then
    NebbieDash.identUiResetFilters()
    if not NebbieDash.initIdentUiWindow() then return end
    return
  end

  if mode == "del" or mode == "delete" or mode == "rm" then
    local results = NebbieDash.searchIdentDb(rest)
    if not results or #results == 0 then
      cecho("<orange>[NebbieDash] Nessun identify per <white>" .. tostring(rest) .. "\n")
      return
    end
    if #results > 1 then
      cecho("<orange>[NebbieDash] Query ambigua (" .. tostring(#results)
        .. "). Apri <yellow>nidentui<orange> e elimina dalla lista, oppure specifica meglio.\n")
      for i, e in ipairs(results) do
        if i > 8 then break end
        cecho(string.format("  <grey>%s<white> %s\n", e.key or "?", e.objectName or "?"))
      end
      return
    end
    local entry = results[1]
    local ok = NebbieDash.deleteIdentEntry(entry.key)
    if ok then
      cecho("<green>[NebbieDash] Ident eliminato: <white>" .. tostring(entry.objectName) .. "\n")
      if NebbieDash.identUiWindowAlive() and not NebbieDash._identUiHidden then
        NebbieDash.refreshIdentUi()
      end
    end
    return
  end

  if mode == "help" or mode == "?" then
    cecho("<green>[NebbieDash] nidentui — gestore floating archivio identify\n")
    cecho("<grey>  <yellow>nidentui<grey>              apri / mostra finestra\n")
    cecho("<grey>  <yellow>nidentui filter [testo]<grey>  filtra nome/flags/affects\n")
    cecho("<grey>  <yellow>nidentui slot [pos]<grey>     filtra per slot (es. dito, impugnato)\n")
    cecho("<grey>  <yellow>nidentui char [Pg]<grey>     filtra per personaggio\n")
    cecho("<grey>  <yellow>nidentui del [oggetto]<grey>  elimina (se univoco)\n")
    cecho("<grey>  <yellow>nidentui reset<grey>         azzera filtri\n")
    cecho("<grey>  <yellow>nidentui rebuild<grey>       ricrea la finestra (se non si apre)\n")
    cecho("<grey>  <yellow>nidentui debug<grey>         stato window / CTUW\n")
    cecho("<grey>  <yellow>nidentui off<grey>            nascondi finestra\n")
    cecho("<grey>In finestra: nome=dettaglio, [slot]=tag manuale, sort slot, wrap al resize.\n")
    cecho("<grey>Slot automatici: dopo <yellow>neq/nresync<grey> se l'oggetto e' in equip.\n")
    return
  end

  if mode == "toggle" then
    if NebbieDash.identUiWindowAlive() and not NebbieDash._identUiHidden then
      NebbieDash.hideIdentUiWindow()
      cecho("<grey>[NebbieDash] Finestra Ident nascosta (<yellow>nidentui<grey> per riaprire).\n")
      return
    end
  end

  if not NebbieDash.initIdentUiWindow() then return end
  if mode == "" or mode == "on" or mode == "show" or mode == "open" or mode == "toggle" then
    -- Sempre show+refresh (come nswui): load() o stato stale non devono
    -- lasciare la UI "aperta" solo a parole.
    NebbieDash.showIdentUiWindow()
    NebbieDash.refreshIdentUi()
    cecho("<green>[NebbieDash] Finestra Ident aperta (<yellow>nidentui help<green> per comandi).\n")
    return
  end
  -- testo libero = filtro
  NebbieDash._identUiState.filter = argStr
  NebbieDash._identUiState.page = 1
  NebbieDash._identUiState.view = "list"
  NebbieDash.showIdentUiWindow()
  NebbieDash.refreshIdentUi()
end

-- ---------------------------------------------------------------------------
-- Finestra floating speedwalk (nswui) — lista path + stato run/pause/resume.
-- Path da profiles/ndashboard/nebbie-speedwalks.txt (stessa cartella degli ident).
-- ---------------------------------------------------------------------------
function NebbieDash.canUseSwUiWindow()
  return NebbieDash.canUseChatWindow()
end

function NebbieDash.destroySwUiWindow()
  if NebbieDash._swUiContainer then
    if type(NebbieDash._swUiContainer.hide) == "function" then
      pcall(function() NebbieDash._swUiContainer:hide() end)
    end
    if type(NebbieDash._swUiContainer.delete) == "function" then
      pcall(function() NebbieDash._swUiContainer:delete() end)
    end
  end
  for _, name in ipairs({ "NebbieDashSwUiContainer", "NebbieDashSwUi" }) do
    if type(deleteWindow) == "function" then pcall(deleteWindow, name) end
  end
  NebbieDash._swUiContainer = nil
  NebbieDash._swUiGeyser = nil
  NebbieDash._swUiCreated = false
  NebbieDash._swUiHidden = false
end

function NebbieDash.swUiCecho(text)
  local g = NebbieDash._swUiGeyser
  if g and type(g.cecho) == "function" then
    g:cecho(text)
  elseif type(cecho) == "function" then
    cecho("NebbieDashSwUi", text)
  end
end

function NebbieDash.swUiCechoLink(text, command, hint)
  local g = NebbieDash._swUiGeyser
  if g and type(g.cechoLink) == "function" then
    g:cechoLink(text, command, hint or "", true)
  elseif type(cechoLink) == "function" then
    cechoLink("NebbieDashSwUi", text, command, hint or "", true)
  else
    NebbieDash.swUiCecho(text)
  end
end

function NebbieDash.clearSwUiWindow()
  if NebbieDash._swUiGeyser and type(NebbieDash._swUiGeyser.clear) == "function" then
    pcall(function() NebbieDash._swUiGeyser:clear() end)
  elseif type(clearWindow) == "function" then
    pcall(clearWindow, "NebbieDashSwUi")
  end
end

function NebbieDash.showSwUiWindow()
  if NebbieDash._swUiContainer and type(NebbieDash._swUiContainer.show) == "function" then
    pcall(function() NebbieDash._swUiContainer:show() end)
  elseif type(showWindow) == "function" then
    pcall(showWindow, "NebbieDashSwUiContainer")
    pcall(showWindow, "NebbieDashSwUi")
  end
  NebbieDash._swUiHidden = false
end

function NebbieDash.hideSwUiWindow()
  if NebbieDash._swUiContainer and type(NebbieDash._swUiContainer.hide) == "function" then
    pcall(function() NebbieDash._swUiContainer:hide() end)
  elseif type(hideWindow) == "function" then
    pcall(hideWindow, "NebbieDashSwUiContainer")
    pcall(hideWindow, "NebbieDashSwUi")
  end
  NebbieDash._swUiHidden = true
end

function NebbieDash.initSwUiWindow()
  if not NebbieDash.canUseSwUiWindow() then
    cecho("<orange>[NebbieDash] Finestra speedwalk non disponibile (serve Adjustable.Container / Geyser).\n")
    return false
  end
  if NebbieDash._swUiCreated and NebbieDash._swUiContainer then
    NebbieDash.showSwUiWindow()
    NebbieDash.refreshSwUi()
    return true
  end
  NebbieDash.destroySwUiWindow()
  local w, h = 480, 420
  NebbieDash._swUiContainer = Adjustable.Container:new({
    name = "NebbieDashSwUiContainer",
    x = "-500",
    y = 60,
    width = w,
    height = h,
    titleText = "Nebbie — Speedwalk",
    titleTxtColor = "white",
    adjLabelstyle = [[
      background-color: rgb(12, 16, 22);
      border: 2px solid rgb(50, 110, 140);
      border-radius: 6px;
    ]],
  })
  local pad = 4
  local titleH = 22
  NebbieDash._swUiGeyser = Geyser.MiniConsole:new({
    name = "NebbieDashSwUi",
    x = pad,
    y = titleH,
    width = "100%-" .. tostring(pad * 2),
    height = "100%-" .. tostring(titleH + pad),
  }, NebbieDash._swUiContainer)
  NebbieDash._swUiGeyser:setColor(12, 16, 22, 255)
  if type(setMiniConsoleFontSize) == "function" then
    setMiniConsoleFontSize("NebbieDashSwUi", NebbieDash.fontSize or 10)
  end
  if type(enableScrollBar) == "function" then
    enableScrollBar("NebbieDashSwUi", true)
  end
  if type(setMaxLines) == "function" then
    setMaxLines("NebbieDashSwUi", 4000)
  end
  if type(NebbieDash._swUiContainer.load) == "function" then
    pcall(function() NebbieDash._swUiContainer:load() end)
  end
  NebbieDash._swUiCreated = true
  -- load() puo' nascondere: forza show come per nidentui.
  NebbieDash.showSwUiWindow()
  NebbieDash.refreshSwUi()
  return true
end

function NebbieDash.refreshSwUi()
  if not NebbieDash._swUiCreated or NebbieDash._swUiHidden then return end
  NebbieDash.clearSwUiWindow()
  NebbieDash.swUiCecho("<cyan><b>Speedwalk</b>  <grey>(" .. NebbieDash.speedwalkPath() .. ")\n")
  NebbieDash.swUiCecho("<white>Stato: <yellow>" .. NebbieDash.swRunStatusLine() .. "\n")
  NebbieDash.swUiCechoLink("<orange>[Pausa]", "NebbieDash.cmdNsw(\"pause\")", "nsw pause", true)
  NebbieDash.swUiCecho("  ")
  NebbieDash.swUiCechoLink("<green>[Riprendi]", "NebbieDash.cmdNsw(\"resume\")", "nsw resume", true)
  NebbieDash.swUiCecho("  ")
  NebbieDash.swUiCechoLink("<yellow>[Skip]", "NebbieDash.cmdNsw(\"skip\")", "nsw skip", true)
  NebbieDash.swUiCecho("  ")
  NebbieDash.swUiCechoLink("<red>[Stop]", "NebbieDash.cmdNsw(\"stop\")", "nsw stop", true)
  NebbieDash.swUiCecho("  ")
  NebbieDash.swUiCechoLink("<cyan>[Ricarica]", "NebbieDash.cmdReloadSpeedwalks()", "nspeedwalks", true)
  NebbieDash.swUiCecho("\n<grey>────────────────────────────────────\n")
  if #(NebbieDash.speedwalkItems or {}) == 0 and #(NebbieDash.speedwalks or {}) == 0 then
    NebbieDash.swUiCecho("<grey>(nessun path — modifica nebbie-speedwalks.txt poi [Ricarica])\n")
    return
  end
  for i, item in ipairs(NebbieDash.speedwalkItems or {}) do
    if item.kind == "section" then
      local collapsed = NebbieDash.isSpeedwalkSectionCollapsed(item.key)
      local icon = collapsed and "▶" or "▼"
      NebbieDash.swUiCechoLink("<yellow><b>" .. icon .. " " .. item.title .. "</b>",
        string.format("NebbieDash.toggleSpeedwalkSection(%d)", i),
        collapsed and "Espandi" or "Collassa", true)
      NebbieDash.swUiCecho("\n")
    elseif item.kind == "walk" then
      if item.sectionKey and NebbieDash.isSpeedwalkSectionCollapsed(item.sectionKey) then
        -- nascosto
      else
        local nsteps = item.steps and #item.steps or 0
        NebbieDash.swUiCechoLink("<cyan>" .. tostring(item.desc),
          string.format("NebbieDash.runSpeedwalk(%d)", item.walkIndex),
          "Avvia: " .. tostring(item.desc), true)
        NebbieDash.swUiCecho("<grey>  (" .. tostring(nsteps) .. ") " .. tostring(item.dirString or "") .. "\n")
        if item.note and item.note ~= "" then
          NebbieDash.swUiCecho("<grey>  (" .. item.note:gsub("\n", " / ") .. ")\n")
        end
      end
    end
  end
end

function NebbieDash.cmdSwUi(argStr)
  argStr = (argStr or ""):match("^%s*(.-)%s*$") or ""
  local mode = (argStr:match("^(%S+)") or ""):lower()
  if mode == "off" or mode == "hide" or mode == "close" then
    if NebbieDash._swUiCreated then NebbieDash.hideSwUiWindow() end
    cecho("<grey>[NebbieDash] Finestra Speedwalk nascosta (<yellow>nswui<grey> per riaprire).\n")
    return
  end
  if mode == "help" or mode == "?" then
    cecho("<green>[NebbieDash] nswui — pannello floating speedwalk\n")
    cecho("<grey>  <yellow>nswui<grey>     apri / mostra\n")
    cecho("<grey>  <yellow>nswui off<grey> nascondi\n")
    cecho("<grey>  <yellow>nsw pause|resume|skip|stop|status\n")
    cecho("<grey>Path: <white>" .. NebbieDash.speedwalkPath() .. "\n")
    return
  end
  -- Rileggi dal disco (utile se ndashboard e' sincronizzata tra macchine).
  NebbieDash.loadSpeedwalks()
  if not NebbieDash.initSwUiWindow() then return end
  NebbieDash.showSwUiWindow()
  NebbieDash.refreshSwUi()
  cecho("<green>[NebbieDash] Finestra Speedwalk aperta (<yellow>nsw help<green> per controllo corsa).\n")
end

function NebbieDash.equipDividerPointerY(event)
  if type(getMousePosition) == "function" then
    local _x, y = getMousePosition()
    if type(y) == "number" then return y end
  end
  if type(event) == "table" then
    return event.y or event.yPos or event["y-pos"] or 0
  end
  return 0
end

function NebbieDash.equipEdgePointerX(event)
  if type(getMousePosition) == "function" then
    local x = getMousePosition()
    if type(x) == "number" then return x end
  end
  if type(event) == "table" then
    return event.x or event.xPos or event["x-pos"] or 0
  end
  return 0
end

-- Clamp larghezza colonna Equip (stessi limiti di nwidth).
function NebbieDash.clampEquipWidth(w)
  w = tonumber(w) or NebbieDash.guiWidthEquip or 260
  return math.max(150, math.min(900, math.floor(w)))
end

function NebbieDash.setEquipWidthFromPointerX(x)
  local w = NebbieDash.clampEquipWidth(x)
  NebbieDash.autoWidthEquip = false
  NebbieDash.autoWidthRight = false
  if w == NebbieDash.guiWidthEquip then
    -- Anche se uguale, riposiziona la maniglia (mouse sul bordo).
    NebbieDash.positionEquipEdge()
    return
  end
  NebbieDash.guiWidthEquip = w
  if type(setBorderLeft) == "function" then
    pcall(setBorderLeft, w)
  end
  NebbieDash.positionGUI()
end

function NebbieDash.setEquipHeightRatioFromPointerY(y)
  local _w, h = getMainWindowSize()
  h = h or 600
  local usableH = math.max(1, h - (NebbieDash.dividerPx or 4))
  local ratio = math.max(0.1, math.min(0.9, (y or 0) / usableH))
  NebbieDash.guiRatios = NebbieDash.guiRatios or {}
  NebbieDash.guiRatios.equip = ratio
  NebbieDash.guiRatios.manualEquip = true
  NebbieDash.positionGUI()
end

function NebbieDash.onEquipDividerPress(event)
  if event and event.button and event.button ~= "LeftButton" then return end
  NebbieDash._equipRatioDrag = true
  NebbieDash.setEquipHeightRatioFromPointerY(NebbieDash.equipDividerPointerY(event))
end

function NebbieDash.onEquipDividerMove(event)
  if not NebbieDash._equipRatioDrag then return end
  NebbieDash.setEquipHeightRatioFromPointerY(NebbieDash.equipDividerPointerY(event))
end

function NebbieDash.onEquipDividerRelease(_event)
  if not NebbieDash._equipRatioDrag then return end
  NebbieDash._equipRatioDrag = nil
  NebbieDash.persistGuiRatios()
end

function NebbieDash.stopEquipWidthDragPoll()
  if NebbieDash._equipWidthDragTimer and type(killTimer) == "function" then
    pcall(killTimer, NebbieDash._equipWidthDragTimer)
  end
  NebbieDash._equipWidthDragTimer = nil
end

-- setLabelMoveCallback riceve move solo finche' il mouse resta DENTRO la
-- label (8px): appena trascini fuori, si ferma. Poll finche' il drag e' attivo.
function NebbieDash.startEquipWidthDragPoll()
  NebbieDash.stopEquipWidthDragPoll()
  if type(tempTimer) ~= "function" then return end
  local function tick()
    NebbieDash._equipWidthDragTimer = nil
    if not NebbieDash._equipWidthDrag then return end
    NebbieDash.setEquipWidthFromPointerX(NebbieDash.equipEdgePointerX(nil))
    NebbieDash._equipWidthDragTimer = tempTimer(0.03, tick)
  end
  NebbieDash._equipWidthDragTimer = tempTimer(0.03, tick)
end

function NebbieDash.onEquipEdgePress(event)
  if type(event) == "table" and event.button and event.button ~= "LeftButton" then
    return
  end
  NebbieDash._equipWidthDrag = true
  NebbieDash.setEquipWidthFromPointerX(NebbieDash.equipEdgePointerX(event))
  NebbieDash.startEquipWidthDragPoll()
end

function NebbieDash.onEquipEdgeMove(event)
  if not NebbieDash._equipWidthDrag then return end
  NebbieDash.setEquipWidthFromPointerX(NebbieDash.equipEdgePointerX(event))
end

function NebbieDash.onEquipEdgeRelease(_event)
  if not NebbieDash._equipWidthDrag then return end
  NebbieDash._equipWidthDrag = nil
  NebbieDash.stopEquipWidthDragPoll()
  NebbieDash.persistEquipWidth()
  if NebbieDash._guiCreated and NebbieDash._guiHidden ~= true then
    NebbieDash.refreshDashboard()
  end
end

function NebbieDash.setupEquipDividerDrag()
  if NebbieDash._equipRatioDragReady then return end
  if type(setLabelClickCallback) ~= "function"
    or type(setLabelMoveCallback) ~= "function"
    or type(setLabelReleaseCallback) ~= "function" then
    return
  end
  if type(setLabelCursor) == "function" then
    pcall(setLabelCursor, "NebbieDashDivider", "splitVCursor")
  end
  if type(setLabelToolTip) == "function" then
    setLabelToolTip("NebbieDashDivider", "Trascina per regolare altezza Equip / Speedwalk (oppure nheights)")
  end
  setLabelClickCallback("NebbieDashDivider", "NebbieDash.onEquipDividerPress")
  setLabelMoveCallback("NebbieDashDivider", "NebbieDash.onEquipDividerMove")
  setLabelReleaseCallback("NebbieDashDivider", "NebbieDash.onEquipDividerRelease")
  NebbieDash._equipRatioDragReady = true
end

function NebbieDash.setupEquipEdgeDrag()
  if NebbieDash._equipWidthDragReady then return end
  if type(setLabelClickCallback) ~= "function"
    or type(setLabelMoveCallback) ~= "function"
    or type(setLabelReleaseCallback) ~= "function" then
    return
  end
  if type(setLabelCursor) == "function" then
    pcall(setLabelCursor, "NebbieDashEquipEdge", "splitHCursor")
  end
  if type(setLabelToolTip) == "function" then
    setLabelToolTip("NebbieDashEquipEdge",
      "Trascina per regolare la larghezza della colonna Equip (oppure nwidth)")
  end
  setLabelClickCallback("NebbieDashEquipEdge", "NebbieDash.onEquipEdgePress")
  setLabelMoveCallback("NebbieDashEquipEdge", "NebbieDash.onEquipEdgeMove")
  setLabelReleaseCallback("NebbieDashEquipEdge", "NebbieDash.onEquipEdgeRelease")
  NebbieDash._equipWidthDragReady = true
end

function NebbieDash.initDockSidebar()
  local sideW = NebbieDash.guiWidthEquip or 260
  local edge = NebbieDash.equipEdgePx or 8
  local consoleW = math.max(120, sideW - edge)
  setBorderLeft(sideW)
  setBorderRight(0)
  createMiniConsole("NebbieDashEquip", 0, 0, consoleW, 0)
  if type(enableScrollBar) == "function" then
    enableScrollBar("NebbieDashEquip", true)
  end
  if type(setMaxLines) == "function" then
    setMaxLines("NebbieDashEquip", 400)
  end
  -- Maniglia verticale sul bordo destro della colonna (drag → larghezza).
  NebbieDash._equipEdgeCreated = false
  NebbieDash._equipWidthDragReady = false
  NebbieDash.ensureEquipEdgeLabel()
  -- Rimuovi pannello speedwalk / divider di versioni precedenti (ora c'e' nswui).
  for _, win in ipairs({ "NebbieDashSpeedwalks", "NebbieDashDivider" }) do
    if type(deleteWindow) == "function" then pcall(deleteWindow, win)
    elseif type(hideWindow) == "function" then pcall(hideWindow, win) end
  end
end

function NebbieDash.initFloatSidebar()
  setBorderLeft(0)
  setBorderRight(0)
  if NebbieDash._floatSidebarCreated and NebbieDash._sidebarContainer then return end
  local sideW = NebbieDash.guiWidthEquip or 280
  NebbieDash._sidebarContainer = Adjustable.Container:new({
    name = "NebbieDashSidebarContainer",
    x = 0, y = 0,
    width = sideW, height = "100%",
    titleText = "Nebbie — Equip + Speedwalk",
    titleTxtColor = "white",
    adjLabelstyle = [[
      background-color: rgb(10, 10, 16);
      border: 2px solid rgb(70, 70, 100);
      border-radius: 8px;
    ]],
  })
  local pad = 4
  local titleH = 26
  NebbieDash._equipGeyser = Geyser.MiniConsole:new({
    name = "NebbieDashEquip",
    x = pad, y = titleH, width = sideW - pad * 2, height = 200,
  }, NebbieDash._sidebarContainer)
  NebbieDash._equipGeyser:setColor(15, 15, 15, 255)
  if type(enableScrollBar) == "function" then
    enableScrollBar("NebbieDashEquip", true)
  end
  NebbieDash._dividerLabel = Geyser.Label:new({
    name = "NebbieDashDivider",
    x = pad, y = titleH + 200, width = sideW - pad * 2, height = NebbieDash.dividerPx,
  }, NebbieDash._sidebarContainer)
  NebbieDash._dividerLabel:setStyleSheet("background-color: rgb(90, 90, 100);")
  NebbieDash._swGeyser = Geyser.MiniConsole:new({
    name = "NebbieDashSpeedwalks",
    x = pad, y = titleH + 200 + NebbieDash.dividerPx, width = sideW - pad * 2, height = 200,
  }, NebbieDash._sidebarContainer)
  NebbieDash._swGeyser:setColor(15, 15, 15, 255)
  if type(enableScrollBar) == "function" then
    enableScrollBar("NebbieDashSpeedwalks", true)
  end
  NebbieDash._floatSidebarCreated = true
end

function NebbieDash.destroyLegacyGuiWindows()
  if NebbieDash._floatSidebarCreated or NebbieDash._sidebarContainer then
    NebbieDash.destroyFloatSidebarArtifacts()
  end
  local legacy = {
    "NebbieDashSpells", "NebbieDashWeapons", "NebbieDashDividerLeft",
    "NebbieDashAttrib", "NebbieDashSidebarContainer",
    "NebbieDashSpeedwalks", "NebbieDashDivider",
    -- Non cancellare NebbieDashEquipEdge qui: e' gestito da ALL_GUI_ELEMENTS / teardownGui.
  }
  for _, win in ipairs(legacy) do
    if type(deleteWindow) == "function" then
      pcall(deleteWindow, win)
    elseif type(hideWindow) == "function" then
      pcall(hideWindow, win)
    end
  end
  if type(setBorderRight) == "function" then
    pcall(setBorderRight, 0)
  end
end

function NebbieDash.initGUI()
  if NebbieDash._guiCreated then return end
  NebbieDash.destroyFloatSidebarArtifacts()
  NebbieDash.sidebarMode = "dock"
  NebbieDash.initDockSidebar()
  for _, win in ipairs(NebbieDash.GUI_WINDOWS) do
    setMiniConsoleFontSize(win, NebbieDash.fontSize)
    setBackgroundColor(win, 15, 15, 15, 255)
  end
  NebbieDash._guiCreated = true
  NebbieDash.destroyLegacyGuiWindows()
  NebbieDash.positionGUI()
  NebbieDash.refreshDashboard()
  -- getMainWindowSize() puo' non essere ancora affidabile nello stesso istante
  -- in cui la GUI viene creata (geometria Qt non ancora assestata all'avvio
  -- del profilo): riesegui il posizionamento un istante dopo per evitare che
  -- un pannello resti a altezza 0 (visto come "una sola barra" a schermo).
  tempTimer(0, [[NebbieDash.positionGUI()]])
end

-- Calcola quanti caratteri servono per mostrare senza andare a capo tutto il
-- contenuto del pannello equip (colonna sinistra): titolo + una riga per ogni
-- posizione nota (occupata o "(vuoto)").
function NebbieDash.computeEquipMaxChars(data)
  local maxChars = 20
  local name = NebbieDash.currentChar
  if name then
    maxChars = math.max(maxChars, #("Equip — " .. name))
  end
  if data and data.eqUpdated then
    for _, row in ipairs(NebbieDash.buildEquipRows(data)) do
      if row.empty then
        maxChars = math.max(maxChars, #row.location + 14) -- "[NN] " + " (vuoto)"
      else
        local item = NebbieDash.truncate(row.item or "?", NebbieDash.itemMaxLen)
        maxChars = math.max(maxChars, #row.location + 5, #item + 5)
      end
    end
  end
  return maxChars
end

-- Larghezza bordo sinistro da contenuto Equip.
function NebbieDash.computeSidebarMaxChars(data)
  local maxChars = NebbieDash.computeEquipMaxChars(data)
  return math.min(maxChars, NebbieDash.autoWidthRightMaxChars or 58)
end

function NebbieDash.applyAutoWidth()
  if not NebbieDash._guiCreated then return end
  local name = NebbieDash.currentChar
  local data = name and NebbieDash.getCharData(name) or nil
  local charW = calcFontSize(NebbieDash.fontSize) or 8
  local mainW = select(1, getMainWindowSize()) or 1024
  local maxSidebar = math.floor(mainW * (NebbieDash.autoWidthSidebarMaxWindowPct or 0.38))

  if NebbieDash.autoWidthEquip or NebbieDash.autoWidthRight then
    local chars = NebbieDash.computeSidebarMaxChars(data) + 3
    local cap = NebbieDash.autoWidthRightMaxChars or 58
    local w = math.floor(charW * math.min(chars, cap))
    w = math.max(NebbieDash.autoWidthMin, math.min(w, maxSidebar))
    if w ~= NebbieDash.guiWidthEquip then
      NebbieDash.guiWidthEquip = w
    end
  end
  NebbieDash.applySidebarBorder()
  setBorderRight(0)
end

-- Stile maniglia: barra chiara visibile sul bordo destro della colonna Equip.
function NebbieDash.applyEquipEdgeStyle()
  if type(setBackgroundColor) == "function" then
    pcall(setBackgroundColor, "NebbieDashEquipEdge", 140, 145, 170, 255)
  end
  if type(setLabelStyleSheet) == "function" then
    pcall(setLabelStyleSheet, "NebbieDashEquipEdge",
      "background-color: rgb(120, 125, 155);"
        .. " border-left: 1px solid rgb(190, 195, 220);"
        .. " border-right: 1px solid rgb(50, 50, 70);")
  end
  if type(echo) == "function" then
    -- Centro verticale: tre linee tipo "grip" (ASCII, leggibile in gioco).
    pcall(echo, "NebbieDashEquipEdge", "")
  end
end

-- Crea la maniglia di resize se manca (es. upgrade a caldo senza teardown completo).
function NebbieDash.ensureEquipEdgeLabel()
  if NebbieDash._equipEdgeCreated then return end
  if type(createLabel) ~= "function" then return end
  local edge = NebbieDash.equipEdgePx or 8
  local sideW = NebbieDash.guiWidthEquip or 260
  -- fillBackground=1, enableClickthrough=0 (7° arg): altrimenti i click passano.
  -- Attenzione: enableClickthrough(name) ABILITA il pass-through (rompe il drag);
  -- serve disableClickthrough(name).
  pcall(createLabel, "NebbieDashEquipEdge", math.max(0, sideW - edge), 0, edge, 100, 1, 0)
  NebbieDash.applyEquipEdgeStyle()
  if type(disableClickthrough) == "function" then
    pcall(disableClickthrough, "NebbieDashEquipEdge")
  end
  NebbieDash._equipEdgeCreated = true
  NebbieDash._equipWidthDragReady = false
  NebbieDash.setupEquipEdgeDrag()
end

function NebbieDash.positionEquipEdge()
  if not NebbieDash._guiCreated then return end
  NebbieDash.ensureEquipEdgeLabel()
  if NebbieDash._guiHidden then
    if type(hideWindow) == "function" then pcall(hideWindow, "NebbieDashEquipEdge") end
    return
  end
  local _w, h = getMainWindowSize()
  h = h or 600
  local sideW = NebbieDash.guiWidthEquip or 260
  local edge = NebbieDash.equipEdgePx or 8
  -- Fascia libera a destra del MiniConsole Equip (non sovrapposta).
  local x = math.max(0, sideW - edge)
  if type(moveWindow) == "function" then
    pcall(moveWindow, "NebbieDashEquipEdge", x, 0)
  end
  if type(resizeWindow) == "function" then
    pcall(resizeWindow, "NebbieDashEquipEdge", edge, h)
  end
  if type(showWindow) == "function" then
    pcall(showWindow, "NebbieDashEquipEdge")
  end
  NebbieDash.applyEquipEdgeStyle()
  -- Re-applica ad ogni position: dopo 1.16.46 poteva restare clickthrough on.
  if type(disableClickthrough) == "function" then
    pcall(disableClickthrough, "NebbieDashEquipEdge")
  end
  if type(raiseWindow) == "function" then
    pcall(raiseWindow, "NebbieDashEquipEdge")
  end
  if not NebbieDash._equipWidthDragReady then
    NebbieDash.setupEquipEdgeDrag()
  end
end

function NebbieDash.positionGUI()
  if not NebbieDash._guiCreated then return end
  local _w, h = getMainWindowSize()
  h = h or 600
  local sideW = NebbieDash.guiWidthEquip or 260
  local edge = NebbieDash.equipEdgePx or 8
  -- Console piu' stretta della border: lascia spazio alla maniglia di drag.
  local consoleW = math.max(120, sideW - edge)
  moveWindow("NebbieDashEquip", 0, 0)
  resizeWindow("NebbieDashEquip", consoleW, h)
  NebbieDash.positionEquipEdge()
  NebbieDash.positionHelpButton()
end

-- ---------------------------------------------------------------------------
-- Tasto "Comandi" — richiesto esplicitamente ("tasto custom nell'interfaccia
-- di mudlet che mostri una finestra di testo con tutti i comandi"). Mudlet
-- non offre un modo affidabile per creare/verificare da script una vera voce
-- di toolbar nativa (quella si configura solo via editor pacchetti/XML
-- "Action", non testabile qui senza un'istanza Mudlet reale): usiamo invece
-- una label fluttuante ancorata in cima allo schermo, cliccabile come un
-- pulsante, sempre visibile (anche con `ngui` disattivato) — vedi
-- MUDLET-WIKI-NOTES.md per i dettagli.
-- ---------------------------------------------------------------------------
NebbieDash.helpButtonW = 90
NebbieDash.helpButtonH = 22

function NebbieDash.initHelpButton()
  if NebbieDash._helpButtonCreated then return end
  createLabel("NebbieDashHelpBtn", 0, 0, NebbieDash.helpButtonW, NebbieDash.helpButtonH, 1)
  setBackgroundColor("NebbieDashHelpBtn", 60, 60, 90, 255)
  cecho("NebbieDashHelpBtn", "<center><white><b>? Comandi</b>")
  setLabelClickCallback("NebbieDashHelpBtn", "NebbieDash.toggleHelp")
  setLabelToolTip("NebbieDashHelpBtn", "Mostra/nascondi l'elenco dei comandi NebbieDash")
  NebbieDash._helpButtonCreated = true
  NebbieDash.positionHelpButton()
end

function NebbieDash.positionHelpButton()
  if not NebbieDash._helpButtonCreated then return end
  local w = select(1, getMainWindowSize()) or 800
  -- Centrato in orizzontale sull'area di testo centrale (tra bordo sinistro
  -- equip e bordo destro spell/speedwalk), cosi' non si sovrappone mai ai
  -- nostri pannelli anche quando sono ridimensionati.
  local leftW = 0
    if NebbieDash._guiCreated and NebbieDash._guiHidden ~= true then
    leftW = NebbieDash.guiWidthEquip or 0
  end
  local centerAreaW = math.max(0, w - leftW)
  local x = leftW + math.max(0, math.floor((centerAreaW - NebbieDash.helpButtonW) / 2))
  moveWindow("NebbieDashHelpBtn", x, 2)
  if NebbieDash._helpWinCreated then
    NebbieDash.positionHelpWindow()
  end
end

function NebbieDash.positionHelpWindow()
  local w, h = getMainWindowSize()
  w, h = w or 800, h or 600
  local winW = math.min(600, math.max(300, math.floor(w * 0.6)))
  local winH = math.min(500, math.max(200, math.floor(h * 0.6)))
  moveWindow("NebbieDashHelpWin", math.floor((w - winW) / 2), NebbieDash.helpButtonH + 6)
  resizeWindow("NebbieDashHelpWin", winW, winH)
end

-- Elenco comandi per nhelp / "? Comandi".
-- Formato: { section = "Titolo" } oppure { "comando", "descrizione" }.
-- Dentro ogni sezione i comandi sono in ordine alfabetico (per nome).
-- Aggiornare SEMPRE qui + USAGE.md quando si aggiunge/rinomina un alias
-- in build-nebbie-complete-dashboard-package.py.
NebbieDash.HELP_TEXT = {
  { section = "Aiuto e package" },
  { "nfix", "Reinstalla trigger/GUI senza disinstallare il package." },
  { "nhelp", "Mostra/nascondi questa finestra." },
  { "nkeys", "Info tastierino numerico / shortcut da command line." },
  { "npackagecheck", "Controlla se su GitHub c'e' una versione piu' nuova." },
  { "npackageupdate [force]", "Aggiorna il .mpackage da GitHub (main)." },
  { "ntriggers", "Reinstalla i trigger senza riavviare Mudlet." },

  { section = "Personaggio e pannelli" },
  { "nattrib", "Invia attrib e aggiorna spell in cache." },
  { "nchar <nome>", "Forza il personaggio attivo (es. nchar Sirio)." },
  { "nclanslot <on|off>", "Mostra/nascondi lo slot simbolo del clan." },
  { "neq", "Invia eq e aggiorna il pannello equip." },
  { "nfont [N|+|-]", "Font dashboard (prefs font_size; 6-24; default 15)." },
  { "ngui", "Mostra/nascondi il pannello Equip." },
  { "nitemlen <n>", "Lunghezza max descrizioni oggetti in equip." },
  { "nlayout", "Ripristina larghezza/font di default." },
  { "nresync", "Invia eq + attrib al MUD e aggiorna cache." },
  { "nwidth [auto|<px>]", "Larghezza colonna Equip (o trascina il bordo destro)." },

  { section = "Spell e cast" },
  { "<shortcut> [bersaglio]", "Alias globali da nebbie-spell-shortcuts.txt." },
  { "c / r / m <spell> [bersaglio]", "Lancia spell (cast/recall/mind); default bersaglio = PG." },
  { "nclass <c|r|m>", "Prefisso lancio spell per il PG attivo." },
  { "nforgetspell <nome>", "Toglie una spell dall'elenco del PG attivo." },
  { "nspellaliases", "Elenco shortcut (spell o !comando grezzo)." },
  { "nspellaliasesreload", "Ricarica shortcut da ndashboard." },
  { "nspellwarn <n>", "Sotto quanti tick una spell attiva diventa rossa." },

  { section = "Equip e armi" },
  { "nitemkeywords", "Ricarica parole chiave oggetti (ndashboard)." },
  { "usa <keyword>", "Cambio arma da zaino (rem/get/wield/put/wear)." },

  { section = "Dig / miniera" },
  { "ndig", "Impugna dig_tool dallo zaino; al primo dig avvia automine." },
  { "ndig combat <kw>", "Arma umber: get+wield e put dig_tool in zaino." },
  { "ndig help", "Riassunto opzioni dig." },
  { "ndig loot", "Come ndigloot: ricarica nebbie-dig-loot.txt." },
  { "ndig off", "Ferma automine e ripristina arma dig_combat." },
  { "ndig status", "Stato armed/active, tool, combat, retry, suoni." },
  { "ndig testsound [kind]", "Prova suono dig (humber/dig_done/dig_warn; mac afplay)." },
  { "ndig tool <kw>", "Keyword attrezzo (default: pic → piccone/pick)." },
  { "ndigloot", "Ricarica keep/exclude/drop per loot a filone esaurito." },

  { section = "Loot, oro e gruppo" },
  { "nautoloot <on|off>", "Loot monete automatico a fine fight (default on)." },
  { "nautosplit <on|off>", "Split automatico col gruppo dopo loot (default on)." },
  { "ngoldalert [on|off|status]", "Allarme se G: scende senza spesa volontaria." },
  { "ngroupcmd …", "Comando di gruppo (vedi USAGE)." },
  { "ngroupfollow [on|off|status|refresh]", "Segui il capo (Head of group) in portal/pool." },
  { "nloot", "Prende monete dal cadavere (corp / pile of bones)." },
  { "nsigilli [on|off|status|set …]", "gt automatico su \"I sigilli cedono su ogni cumulo\"." },
  { "nsplit <n>", "Split manuale col gruppo." },

  { section = "Fame, sete e automatici" },
  { ".<n><comando>", "Ripete il comando N volte (es. .4s)." },
  { "nautodisarm <on|off>", "Recupero arma dopo disarmo (default on)." },
  { "nautofeed <on|off>", "Macro fame/sete automatica (default on)." },
  { "nautostand <on|off>", "Stand automatico dopo caduta (default on)." },
  { "nhungermacros", "Ricarica nebbie-hunger-macros.txt." },

  { section = "Speedwalk" },
  { "nspeeddelay <sec>", "Ritardo tra passi speedwalk / ripetizioni .Ncmd." },
  { "nspeedwalks", "Ricarica nebbie-speedwalks.txt (ndashboard)." },
  { "nsw pause|resume|skip|stop|status", "Controlla la corsa speedwalk." },
  { "nswui [off]", "Finestra floating speedwalk (lista + pausa/riprendi)." },

  { section = "Chat" },
  { "nchat [on|off|clear]", "Finestra chat (say/gt/tell/send/telep/think/sign/…)." },

  { section = "Achievement" },
  { "nach / nachievements", "Finestra achievement per toon (Ctrl+Shift+A; Mac anche Option+Shift+A)." },
  { "nach pg <nome>", "Mostra i dati di un altro toon." },
  { "nach refresh", "Manda achievements all e memorizza (PG attivo)." },
  { "nach status", "PG attivo, vista, conteggio, cartella file." },
  { "nach sync|pull|push", "Sync achievement VPS (stesso token nidentsync)." },

  { section = "Identify e know" },
  { "nidentbatch …", "Batch identify admin (oload + identify; profilo Sirio)." },
  { "nidentbatchreload", "Ricarica config batch identify." },
  { "nidentdb …", "Cerca/hold/cedibile/export identify (vedi USAGE)." },
  { "nidentdbreload", "Ricarica nebbie-ident-db.lua dal disco." },
  { "nidentpull / nidentpush", "Solo pull o solo push verso l'hub sync." },
  { "nidentsync [token|skip|setup|status|…]", "Sync identify con hub VPS." },
  { "nidentui [filter|slot|char|del|reset|rebuild]", "Finestra floating archivio identify." },
  { "nknowdb [query|race …]", "Archivio know monster (ndashboard)." },
  { "nknowdbreload", "Ricarica nebbie-know-db.lua dal disco." },

  { section = "Batch admin" },
  { "nbatch …", "Batch comandi su CSV (profilo Sirio)." },
  { "nbatchreload", "Ricarica file batch." },
  { "nbatchverify …", "Verifica log batch vs CSV atteso." },

  { section = "Preferenze e file" },
  { "ncfgpull / ncfgpush", "Solo pull o solo push config ndashboard." },
  { "ncfgsync [sync|pull|push|list|status]", "Sync file config (merge additivo, hub ident)." },
  { "nconfigdir", "Mostra cartella profiles/ndashboard." },
  { "npreferencesreload", "Ricarica preferenze e highlight da ndashboard." },
}

function NebbieDash.buildHelpText()
  local lines = {
    "<cyan><b>NebbieDash — comandi</b>  <grey>v" .. tostring(NebbieDash.version or "?"),
    "",
  }
  for _, entry in ipairs(NebbieDash.HELP_TEXT) do
    if entry.section then
      table.insert(lines, "")
      table.insert(lines, "<cyan><b>— " .. entry.section .. " —</b>")
    elseif entry[1] and entry[2] then
      table.insert(lines, string.format("<yellow>%-36s<white> %s", entry[1], entry[2]))
    end
  end
  table.insert(lines, "")
  table.insert(lines, "<grey>Dettagli: analysis/USAGE.md  ·  ndig help  ·  nidentui help")
  return lines
end

function NebbieDash.refreshHelpWindowContent()
  if not NebbieDash._helpWinCreated then return end
  clearWindow("NebbieDashHelpWin")
  for _, l in ipairs(NebbieDash.buildHelpText()) do
    cecho("NebbieDashHelpWin", l .. "\n")
  end
  cechoLink("NebbieDashHelpWin", "<orange>[chiudi]", "NebbieDash.toggleHelp()", "Chiudi questa finestra", true)
  cecho("NebbieDashHelpWin", "\n")
end

function NebbieDash.toggleHelp()
  if not NebbieDash._helpWinCreated then
    createMiniConsole("NebbieDashHelpWin", 0, 0, 10, 10)
    setBackgroundColor("NebbieDashHelpWin", 10, 10, 20, 255)
    setMiniConsoleFontSize("NebbieDashHelpWin", NebbieDash.fontSize)
    NebbieDash._helpWinCreated = true
    NebbieDash.positionHelpWindow()
    NebbieDash.refreshHelpWindowContent()
    showWindow("NebbieDashHelpWin")
    NebbieDash._helpWinVisible = true
    return
  end
  if NebbieDash._helpWinVisible then
    hideWindow("NebbieDashHelpWin")
    NebbieDash._helpWinVisible = false
  else
    NebbieDash.positionHelpWindow()
    NebbieDash.refreshHelpWindowContent()
    showWindow("NebbieDashHelpWin")
    NebbieDash._helpWinVisible = true
  end
end

function NebbieDash.toggleGUI()
  if not NebbieDash._guiCreated then
    NebbieDash.initGUI()
    NebbieDash._guiHidden = false
  else
    NebbieDash._guiHidden = not NebbieDash._guiHidden
    if NebbieDash._guiHidden then
      for _, win in ipairs(NebbieDash.ALL_GUI_ELEMENTS) do hideWindow(win) end
      setBorderLeft(0)
      setBorderRight(0)
    else
      for _, win in ipairs(NebbieDash.ALL_GUI_ELEMENTS) do showWindow(win) end
      NebbieDash.applySidebarBorder()
      setBorderRight(0)
      NebbieDash.positionGUI()
    end
  end
  NebbieDash.refreshDashboard()
end

function NebbieDash.resetLayout()
  NebbieDash.guiWidthEquip = 260
  NebbieDash.guiWidthRight = 0
  NebbieDash.fontSize = 15
  NebbieDash.autoWidthEquip = true
  NebbieDash.autoWidthRight = true
  NebbieDash.guiRatios = { equip = 0.5, manualEquip = false }
  NebbieDash.persistGuiRatios()
  NebbieDash.persistEquipWidth()
  NebbieDash.applyFontSizeToAllWindows(15)
  NebbieDash.persistFontSize()
  if NebbieDash._guiCreated then
    NebbieDash.applySidebarBorder()
    setBorderRight(0)
    NebbieDash.applyAutoWidth()
    NebbieDash.positionGUI()
    NebbieDash.refreshDashboard()
  end
  cecho("<green>[NebbieDash] Layout ripristinato: larghezza auto, Equip/Speedwalk proporzionali al testo, font 15.\n")
end

function NebbieDash.cmdSetFont(sizeStr)
  sizeStr = (sizeStr or ""):match("^%s*(.-)%s*$") or ""
  local cur = tonumber(NebbieDash.fontSize) or 15
  local size = nil
  if sizeStr == "" or sizeStr == "?" or sizeStr:lower() == "status" then
    cecho("<green>[NebbieDash] Font dashboard: <white>" .. cur ..
      "<green> (prefs <yellow>font_size<green>; Mudlet main separato). "
      .. "Uso: <yellow>nfont <6-24><green> | <yellow>nfont +<green> | <yellow>nfont -<green>\n")
    return
  end
  if sizeStr == "+" or sizeStr:lower() == "up" or sizeStr:lower() == "bigger" then
    size = math.min(24, cur + 1)
  elseif sizeStr == "-" or sizeStr:lower() == "down" or sizeStr:lower() == "smaller" then
    size = math.max(6, cur - 1)
  else
    size = tonumber(sizeStr)
  end
  if not size or size < 6 or size > 24 then
    cecho("<orange>[NebbieDash] Uso: nfont <6-24> | nfont + | nfont -  (attuale: " .. cur .. ")\n")
    return
  end
  size = math.floor(size)
  NebbieDash.applyFontSizeToAllWindows(size)
  NebbieDash.persistFontSize()
  if NebbieDash._guiCreated then
    NebbieDash.applyAutoWidth()
    NebbieDash.positionGUI()
    NebbieDash.refreshDashboard()
  end
  cecho("<green>[NebbieDash] Font dashboard (equip/chat/nach/ident/…) impostato a <white>" .. size .. "\n")
end

-- Larghezza bordo sinistro (colonna Equip). Anche: trascina il bordo destro della colonna.
function NebbieDash.cmdSetWidth(argStr)
  argStr = (argStr or ""):match("^%s*(.-)%s*$")
  if argStr == "" or argStr:lower() == "auto" then
    NebbieDash.autoWidthEquip = true
    NebbieDash.autoWidthRight = true
    NebbieDash.persistEquipWidth()
    NebbieDash.refreshDashboard()
    cecho("<green>[NebbieDash] Larghezza colonna Equip: automatica.\n")
    return
  end
  local width = tonumber(argStr)
  if not width or width < 150 or width > 900 then
    cecho("<orange>[NebbieDash] Uso: nwidth <numero 150-900> oppure <yellow>nwidth auto\n")
    cecho("<grey>Oppure trascina il bordo destro della colonna Equip.\n")
    return
  end
  NebbieDash.autoWidthEquip = false
  NebbieDash.autoWidthRight = false
  NebbieDash.guiWidthEquip = NebbieDash.clampEquipWidth(width)
  NebbieDash.persistEquipWidth()
  if NebbieDash._guiCreated then
    setBorderLeft(NebbieDash.guiWidthEquip)
    setBorderRight(0)
    NebbieDash.positionGUI()
  end
  cecho("<green>[NebbieDash] Larghezza colonna Equip impostata a "
    .. NebbieDash.guiWidthEquip .. " (manuale).\n")
end

function NebbieDash.cmdSetHeights(_pctStr)
  cecho("<grey>[NebbieDash] nheights: lo speedwalk non e' piu' nella colonna sinistra. "
    .. "Usa <yellow>nswui<grey> per la lista path.\n")
end

function NebbieDash.cmdSetLeftHeights(_pctStr)
  cecho("<grey>[NebbieDash] nleftheights: obsoleto — la colonna sinistra e' solo Equip.\n")
end

function NebbieDash.cmdConfigDir(_arg)
  NebbieDash.ensureConfigDir()
  NebbieDash.ensureDefaultConfigFiles()
  cecho("<cyan><b>Config NebbieDash</b>\n")
  cecho("<grey>Cartella dati (modifica speedwalk, spell, macro, …):\n<white>" ..
    NebbieDash.configRoot() .. "\n")
  cecho("<grey>File indice in profiles (percorso scritto qui):\n<white>" ..
    NebbieDash.configRootPointerPath() .. "\n")
  cecho("<grey>Profilo Mudlet attivo: <white>" .. NebbieDash.mudletProfileHome() .. "\n")
end

function NebbieDash.cmdReloadPreferences()
  NebbieDash.loadPreferences()
  NebbieDash.loadSoundsConfig()
  NebbieDash.weaponSwapDelay = NebbieDash.prefs.weapon_swap_delay or NebbieDash.weaponSwapDelay
  NebbieDash.chatEnabled = NebbieDash.prefs.chat_window ~= false
  NebbieDash.groupFollow = NebbieDash.prefs.group_follow ~= false
  NebbieDash.sigilliGt = NebbieDash.prefs.sigilli_gt ~= false  -- pragma: allowlist secret
  NebbieDash.sigilliGtText = tostring(  -- pragma: allowlist secret
    (NebbieDash.prefs.sigilli_gt_text and NebbieDash.prefs.sigilli_gt_text ~= ""  -- pragma: allowlist secret
      and NebbieDash.prefs.sigilli_gt_text) or "sigilli cedono!")  -- pragma: allowlist secret
  NebbieDash.installTextHighlightTriggers()
  NebbieDash.installDigAutomineTriggers()
  if NebbieDash.chatEnabled then
    NebbieDash.initChatWindow()
    NebbieDash.installChatTriggers()
  else
    NebbieDash.teardownChatTriggers()
    NebbieDash.hideChatWindow()
  end
  if type(NebbieDash.applyFontSizeToAllWindows) == "function" then
    pcall(function() NebbieDash.applyFontSizeToAllWindows(NebbieDash.fontSize) end)
  end
  if NebbieDash._ach and NebbieDash._ach.visible and type(NebbieDash.achDraw) == "function" then
    pcall(NebbieDash.achDraw)
  end
  cecho("<green>[NebbieDash] Preferenze ricaricate da <white>" .. NebbieDash.preferencesPath() ..
    "<green> (sidebar=" .. tostring(NebbieDash.effectiveSidebarMode()) ..
    ", weapon_swap_delay=" .. tostring(NebbieDash.weaponSwapDelay) ..
    ", text_highlights=" .. ((NebbieDash.textHighlights ~= false) and "on" or "off") ..
    ", chat_window=" .. ((NebbieDash.chatEnabled ~= false) and "on" or "off") ..
    ", group_follow=" .. ((NebbieDash.groupFollow ~= false) and "on" or "off") ..
    ", sigilli_gt=" .. ((NebbieDash.sigilliGt ~= false) and "on" or "off") ..  -- pragma: allowlist secret
    ", ach_page_size=" .. tostring(NebbieDash.achPageSize()) ..
    ", font_size=" .. tostring(NebbieDash.fontSize or 15) .. ").\n")
end

function NebbieDash.cmdSetSidebar(modeStr)
  modeStr = (modeStr or ""):lower():match("^%s*(.-)%s*$")
  if modeStr == "float" then
    cecho("<grey>[NebbieDash] Modalita' float disabilitata (pannelli neri in Mudlet) — uso <yellow>dock<grey>.\n")
    modeStr = "dock"
  end
  if modeStr ~= "dock" then
    cecho("<orange>[NebbieDash] Uso: nsidebar <yellow>dock<orange> (attuale: dock)\n")
    return
  end
  NebbieDash.prefs = NebbieDash.prefs or {}
  NebbieDash.prefs.sidebar_mode = modeStr
  NebbieDash.sidebarMode = modeStr
  NebbieDash.savePreferencesFile()
  NebbieDash.teardownGui()
  NebbieDash.initGUI()
  NebbieDash.refreshDashboard()
  cecho("<green>[NebbieDash] Sidebar impostata su <yellow>" .. modeStr ..
    "<green>. Modifica anche <white>nebbie-dash-preferences.txt<green>.\n")
end

function NebbieDash.cmdSetItemLen(lenStr)
  local len = tonumber(lenStr)
  if not len or len < 10 or len > 300 then
    cecho("<orange>[NebbieDash] Uso: nitemlen <numero tra 10 e 300> (attuale: " .. NebbieDash.itemMaxLen .. ")\n")
    return
  end
  NebbieDash.itemMaxLen = len
  NebbieDash.refreshDashboard()
  cecho("<green>[NebbieDash] Lunghezza max descrizione oggetto impostata a " .. len .. ".\n")
end

function NebbieDash.cmdSetSpellWarn(_ticksStr)
  cecho("<grey>[NebbieDash] nspellwarn: obsoleto (pannello spell GUI rimosso).\n")
end

-- Rimuove manualmente una spell dall'elenco "conosciuto" del personaggio
-- attivo (richiesto esplicitamente, 2026-08-10: l'utente ha segnalato che,
-- passando da un personaggio all'altro, restavano visibili spell che quel
-- personaggio non puo' lanciare — es. "mirror images"/"shield" mai
-- realmente appartenenti a lui, probabilmente salvate per errore in una
-- sessione precedente al fix del cambio-personaggio del Round 13, e MAI
-- rimosse dall'elenco cumulativo perche' l'elenco "conosciuto" persistente
-- non si ripulisce mai da solo). Nessuna euristica per classe qui: e'
-- l'utente a sapere quali spell non gli appartengono, l'elenco delle spell
-- per classe non e' un dato che abbiamo/possiamo inventare.
function NebbieDash.cmdForgetSpell(argStr)
  local query = (argStr or ""):match("^%s*(.-)%s*$")
  local name = NebbieDash.currentChar
  if not name then
    cecho("<orange>[NebbieDash] Nessun personaggio attivo.\n")
    return
  end
  if query == "" then
    cecho("<orange>[NebbieDash] Uso: nforgetspell <nome spell> — rimuove una spell "
      .. "memorizzata per errore dall'elenco del personaggio attivo (es. nforgetspell mirror images).\n")
    return
  end
  local data = NebbieDash.getCharData(name)
  local matched = nil
  for i, s in ipairs(NebbieDash.castSpellPanelList or {}) do
    if s:lower() == query:lower() then
      matched = s
      table.remove(NebbieDash.castSpellPanelList, i)
      break
    end
  end
  if not matched then
    for i, s in ipairs(data.knownSpellOrder or {}) do
      if s:lower() == query:lower() then
        matched = s
        table.remove(data.knownSpellOrder, i)
        break
      end
    end
  end
  if not matched then
    cecho("<orange>[NebbieDash] '" .. query .. "' non e' nell'elenco spell di " .. name .. ".\n")  -- pragma: allowlist secret
    return
  end
  if data.activeSpells then data.activeSpells[matched] = nil end
  NebbieDash.saveStore()
  NebbieDash.refreshDashboard()
  cecho("<green>[NebbieDash] Rimossa '" .. matched .. "' dall'elenco del personaggio.\n")  -- pragma: allowlist secret
end

-- ---------------------------------------------------------------------------
-- Scadenza spell in tempo reale (richiesto esplicitamente, 2026-08-10): fino
-- ad ora una spell diventava rossa solo al successivo `attrib` manuale. Con
-- questi trigger diventa rossa SUBITO al messaggio di scadenza reale, senza
-- aspettare che l'utente rilanci `attrib`. Testi REALI forniti dall'utente
-- (uno per spell, nessuno inventato). Esplicitamente ESCLUSO dall'utente:
-- "Senti i tuoi movimenti accellerare rapidamente." — e' la scadenza di
-- "slowness", un DEBUFF (rallentamento subito, non un buff lanciato da noi),
-- quindi non va trattato come le altre.
-- ---------------------------------------------------------------------------
NebbieDash.SPELL_EXPIRY_PATTERNS = {
  { text = "Non ti senti piu' cosi' invulnerabile.", spell = "sanctuary" },
  { text = "Perdi la tua armatura Divina.", spell = "armor" },
  { text = "Perdi l'aiuto Divino.", spell = "aid" },
  { text = "L'alone d'argento nei tuoi occhi scompare.", spell = "true sight" },
  { text = "Il globo di oscurita' che ti avvolgeva scompare.", spell = "darkness" },
  -- constants.cpp SPELL_FIRESHIELD wear-off (dopo strip colori Mudlet).
  { text = "Lo scudo di fuoco che ti proteggeva si dissolve.", spell = "fireshield" },
}

function NebbieDash.onSpellExpiredLine(spellName)
  local name = NebbieDash.currentChar
  if not name then return end
  local data = NebbieDash.getCharData(name)
  if data.activeSpells and data.activeSpells[spellName] ~= nil then
    data.activeSpells[spellName] = nil
    NebbieDash.saveStore()
    NebbieDash.refreshDashboard()
  end
end

-- Mostra/nasconde lo slot 22 "simbolo del clan" (non ancora confermato in un
-- output reale di `eq` — vedi nota su EQ_SLOT_CLAN).
function NebbieDash.cmdSetClanSlot(argStr)
  local v = (argStr or ""):lower():match("^%s*(.-)%s*$")
  if v == "on" or v == "1" or v == "true" then
    NebbieDash.showClanSlot = true
  elseif v == "off" or v == "0" or v == "false" then
    NebbieDash.showClanSlot = false
  else
    cecho("<orange>[NebbieDash] Uso: nclanslot <on|off> (attuale: " .. (NebbieDash.showClanSlot and "on" or "off") .. ")\n")
    return
  end
  NebbieDash.uiState = NebbieDash.uiState or {}
  NebbieDash.uiState.showClanSlot = NebbieDash.showClanSlot
  NebbieDash.saveUiStore()
  NebbieDash.refreshDashboard()
  cecho("<green>[NebbieDash] Slot 'simbolo del clan': " .. (NebbieDash.showClanSlot and "attivato" or "disattivato") .. ".\n")
end

function NebbieDash.refreshDashboard()
  if not NebbieDash._guiCreated or NebbieDash._guiHidden then return end
  NebbieDash.applyAutoWidth()
  NebbieDash.positionGUI()
  NebbieDash.refreshSpeedwalkPanel()
  local name = NebbieDash.currentChar
  NebbieDash.clearPanel("NebbieDashEquip")
  if not name then
    NebbieDash.panelCecho("NebbieDashEquip", "<grey>Nessun personaggio rilevato.\n")
    return
  end
  NebbieDash.renderEquipPanel(name, NebbieDash.getCharData(name))
end

-- Speedwalk non e' piu' nella colonna sinistra: aggiorna solo nswui se aperta.
function NebbieDash.refreshSpeedwalkPanel()
  if NebbieDash._swUiCreated and not NebbieDash._swUiHidden
      and type(NebbieDash.refreshSwUi) == "function" then
    NebbieDash.refreshSwUi()
  end
end

function NebbieDash.updateVitalsDisplay()
  -- Placeholder minimo: la release 1 si concentra su equip/spell (R5/R11-R12);
  -- una vera barra HP/Mana/Move e' rimandata a una fase successiva (fuori dal
  -- gap risolto ora) e va progettata separatamente se richiesta.
end


-- ---------------------------------------------------------------------------
-- Allarme monete sottratte (prompt G: e/o GMCP char.base.gold)
--
-- Il furto riuscito (do_steal) e' SILENZIOSO per la vittima. Segnali:
--   1) campo G:/g: sul prompt (serve G:%g o g:%g nel prompt del PG)
--   2) GMCP char.base.gold (inviato dal server a ogni prompt se GMCP e' on)
-- Sopprimiamo i cali attesi da azioni volontarie (split, give coin, drop coin,
-- pagamenti shop/asta) sia dai comandi inviati sia dagli echo di conferma.
-- ---------------------------------------------------------------------------
NebbieDash.goldAlert = true
NebbieDash.GOLD_SPEND_GRACE_SEC = 3.0
-- Rent: addebito pensione avviene al rientro in gioco (menu), oltre la grace breve.
NebbieDash.GOLD_CHARGE_TTL_SEC = 1800

function NebbieDash.armGoldSpendExpected(reason, seconds)
  local sec = tonumber(seconds) or NebbieDash.GOLD_SPEND_GRACE_SEC or 3.0
  local untilAt = os.clock() + sec
  if (NebbieDash._goldSpendExpectedUntil or 0) < untilAt then
    NebbieDash._goldSpendExpectedUntil = untilAt
  end
  NebbieDash._goldSpendReason = reason or NebbieDash._goldSpendReason
end

function NebbieDash.goldSpendExpectedNow()
  local untilAt = NebbieDash._goldSpendExpectedUntil or 0
  return os.clock() <= untilAt
end

function NebbieDash.enqueueExpectedGoldCharge(amount, reason, ttlSec)
  amount = tonumber(amount)
  if not amount or amount <= 0 then return end
  local ttl = tonumber(ttlSec) or NebbieDash.GOLD_CHARGE_TTL_SEC or 1800
  local entry = {
    amount = amount,
    reason = reason or "charge",
    expires = os.time() + ttl,
  }
  NebbieDash._expectedGoldCharges = NebbieDash._expectedGoldCharges or {}
  table.insert(NebbieDash._expectedGoldCharges, entry)
  -- Retrocompat: ultimo addebito anche in forma singola (rent/status).
  NebbieDash._expectedGoldCharge = entry
end

function NebbieDash.noteExpectedGoldCharge(amount, reason, ttlSec)
  NebbieDash.enqueueExpectedGoldCharge(amount, reason, ttlSec)
end

function NebbieDash.consumeExpectedGoldCharge(delta)
  delta = tonumber(delta)
  if not delta then return false end
  local now = os.time()
  local q = NebbieDash._expectedGoldCharges
  if type(q) == "table" then
    for i = #q, 1, -1 do
      local e = q[i]
      if not e or (e.expires and now > e.expires) then
        table.remove(q, i)
      end
    end
    for i, exp in ipairs(q) do
      if exp.amount == delta then
        table.remove(q, i)
        NebbieDash._expectedGoldCharge = q[#q]
        return true
      end
    end
  end
  local exp = NebbieDash._expectedGoldCharge
  if not exp or not exp.amount then return false end
  if exp.expires and now > exp.expires then
    NebbieDash._expectedGoldCharge = nil
    return false
  end
  if delta ~= exp.amount then return false end
  NebbieDash._expectedGoldCharge = nil
  return true
end

function NebbieDash.resetGoldAlertBaseline(gold)
  NebbieDash._lastPromptGold = gold
  NebbieDash._goldAlertReady = (gold ~= nil)
end

function NebbieDash.isVoluntaryGoldCommand(cmd)
  cmd = (cmd or ""):lower():match("^%s*(.-)%s*$") or ""
  if cmd == "" then return false end
  -- togli eventuale prefisso di ripetizione tipo ".3 give ..."
  cmd = cmd:gsub("^%.%d+%s*", "")
  if cmd:match("^split%s+") or cmd == "split" then return true end
  if cmd:match("^nsplit%s+") then return true end
  -- give 100 coin bob / give 100 monet ...
  if cmd:match("^give%s+%d+%s+coin") or cmd:match("^give%s+%d+%s+monet") then return true end
  if cmd:match("^give%s+all%.?coin") or cmd:match("^give%s+all%.?monet") then return true end
  if cmd:match("^drop%s+%d+%s+coin") or cmd:match("^drop%s+%d+%s+monet") then return true end
  if cmd:match("^drop%s+all%.?coin") or cmd:match("^drop%s+all%.?monet") then return true end
  if cmd:match("^drop%s+coin") or cmd:match("^drop%s+monet") then return true end
  if cmd:match("^buy%s+") or cmd:match("^purchase%s+") then return true end
  -- Cassetta account (es. "account buy platino unico") — non inizia con buy.
  if cmd:match("^account%s+buy") or cmd:match("^account%s+purchase") then return true end
  if cmd:match("^offer%s+") or cmd:match("^bid%s+") then return true end
  if cmd:match("^asta%s+") or cmd:match("^auction%s+") then return true end
  -- rent: l'addebito reale arriva dopo il menu; vedi noteExpectedGoldCharge sulla riga pensione
  if cmd == "rent" or cmd:match("^rent%s+") then return true end
  if cmd:match("^deposit%s+") or cmd == "deposit" then return true end
  -- Sage / practice (prac learning = COSTO_PRAC 1e6, altre lezioni a pagamento)
  if cmd:match("^prac%s+") or cmd == "prac" then return true end
  if cmd:match("^practice%s+") or cmd == "practice" then return true end
  if cmd:match("^practise%s+") or cmd == "practise" then return true end
  -- Altri acquisti / spese volontarie (server)
  if cmd:match("^associa%s+") or cmd == "associa" then return true end
  if cmd:match("^associate%s+") or cmd == "associate" then return true end
  if cmd:match("^mail%s+") or cmd == "mail" then return true end
  -- Resurrect (magic2.cpp) costa oro al cast
  if cmd:match("resurrect") then return true end
  return false
end

-- Importo da conferma pagamento (es. cassetta account):
-- "Hai pagato 6.000.000 monete."
function NebbieDash.parseHaiPagatoAmount(text)
  text = NebbieDash.stripColors(text or ""):match("^%s*(.-)%s*$") or ""
  if text == "" then return nil end
  local raw = text:match("^Hai pagato ([%d%.,]+) monete")
  return NebbieDash.parseGroupedInt(raw)
end

-- Importo offerta asta (auction.cpp + talk_auction Banditore).
-- Server: "Un offerta di N monete e' stata ricevuta per ..."
-- Linea reale: "[Il Banditore] 'Un offerta di 100 monete e' stata ricevuta..."
-- (anche "Un'offerta" con apostrofo). Non ancorare a ^: c'e' il prefisso Banditore.
function NebbieDash.parseAuctionBidAmount(text)
  text = NebbieDash.stripColors(text or ""):match("^%s*(.-)%s*$") or ""
  if text == "" then return nil end
  -- Server: "Un offerta" (spazio); italiano corretto / display: "Un'offerta".
  local raw = text:match("Un'?%s*offerta di ([%d%.,]+) monete e' stata ricevuta")
  return NebbieDash.parseGroupedInt(raw)
end

-- Importo da tell shopkeeper (shop.cpp message_buy / myst.shp).
-- Es. "[Gwynyar] ti dice 'That'll be 3.750 coins, please.'"
function NebbieDash.parseShopBuyGoldAmount(text)
  text = NebbieDash.stripColors(text or ""):match("^%s*(.-)%s*$") or ""
  if text == "" then return nil end
  local raw =
    text:match("[Tt]hat'll be%s+%-+%s*say%s+([%d%.,]+)%s+coins")
    or text:match("[Tt]hat'll be%s+([%d%.,]+)%s+coins")
    or text:match("[Pp]er sole%s+([%d%.,]+)%s+monete")
    or text:match("[Ii]n totale fanno%s+([%d%.,]+)%s+monete")
    or text:match("[Ss]ono%s+([%d%.,]+)%s+monete")
    or text:match("sono solo%s*([%d%.,]+)%.?%s*monete")
    or text:match("[Pp]er%s+([%d%.,]+)%s+monete ti ho rifilato")
    or text:match("Derubato ancora una volta%.%.%. solo%s+([%d%.,]+)%s+monete")
    or text:match("Mia moglie mi bastonera'%.%.%.%.%.(%d[%d%.,]*)%s+monete")
  return NebbieDash.parseGroupedInt(raw)
end

function NebbieDash.isVoluntaryGoldSpendLine(text)
  text = NebbieDash.stripColors(text or ""):match("^%s*(.-)%s*$") or ""
  if text == "" then return false end
  if text:match("^Hai diviso ") then return true end
  if text:match("^Dai una moneta ") then return true end
  -- Importi con migliaia: "Dai 3.500 monete d'oro a Leoven..." (give oro)
  if text:match("^Dai [%d%.,]+ monete") then return true end
  -- Riparazione / servizi: "Dai a X N monete d'oro."
  if text:match("^Dai a .+ [%d%.,]+ monete") then return true end
  if text:match("^Posi una moneta%.%s*$") then return true end
  if text:match("^Posi alcune monete%.%s*$") then return true end
  if text:match("^Paghi [%d%.,]+ monete") then return true end
  -- Cassetta account / pagamenti: "Hai pagato 6.000.000 monete."
  if NebbieDash.parseHaiPagatoAmount(text) then return true end
  if text:match("^Hai pagato ") then return true end
  -- Conferma cassetta di sicurezza account (anche senza importo sulla stessa riga)
  if text:match("cassetta di sicurezza di account") then return true end
  if text:match("forziere di platino") or text:match("forziere di oro")
      or text:match("forziere di argento") or text:match("forziere di ferro") then
    return true
  end
  -- Asta: tell Banditore — vedi parseAuctionBidAmount
  if NebbieDash.parseAuctionBidAmount(text) then return true end
  -- Shop buy (EN/IT): tell del mercante — vedi parseShopBuyGoldAmount
  if NebbieDash.parseShopBuyGoldAmount(text) then return true end
  if text:match("^You now have ") then return true end
  -- Sage: acquisto sessioni practice (spec_procs2.cpp learning)
  if text:match("Adesso puoi imparare di nuovo") then return true end
  if text:match("Per te un prezzo di favore") then return true end
  -- Principe: associa vassallo (act.off.cpp)
  if text:match("Il che ti costa [%d%.,]+ monete") then return true end
  -- Resurrect (magic2.cpp)
  if text:match("Con un arcano rituale") then return true end
  -- Rent editor (pedit.cpp)
  if text:match("ho abbassato il costo d'affitto") then return true end
  -- Banca gilda (gilde.cpp)
  if text:match("contribuito alla prosperita' della gilda") then return true end
  if text:match("deposita [%d%.,]+ monete nelle casse della gilda") then return true end
  -- Slot machine (spec_procs2.cpp)
  if text:match("tira la leva della slot machine") then return true end
  if text:match("Gli slot cominciano a girare") then return true end
  -- Guildmaster: monete → XP (prac <numero>)
  if text:match("Hai scelto di usare: [%d%.,]+ monete") then return true end
  -- Posta (mail.cpp, messaggi spesso in inglese)
  if text:match("I'll take [%d%.,]+ coins for the delivery") then return true end
  if text:match("starts to write a note") then return true end
  -- Banca normale (spec_procs.cpp)
  if text:match("^La ringraziamo%.") then return true end
  if text:match("^Tassa applicata alla sua operazione:") then return true end
  return false
end

function NebbieDash.parseRentPensionAmount(text)
  text = NebbieDash.stripColors(text or ""):match("^%s*(.-)%s*$") or ""
  -- reception.cpp: "Il conto della pensione e' di %ld monete."
  local raw = text:match("^Il conto della pensione e' di ([%d%.,]+) monete")
  return NebbieDash.parseGroupedInt(raw)
end

function NebbieDash.onGoldSpendConfirmLine()
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  local auctionAmt = NebbieDash.parseAuctionBidAmount(text)
  if auctionAmt then
    NebbieDash.enqueueExpectedGoldCharge(auctionAmt, "auction", 120)
    NebbieDash.armGoldSpendExpected("auction", 30)
    return
  end
  local shopAmt = NebbieDash.parseShopBuyGoldAmount(text)
  if shopAmt then
    -- G: puo' aggiornarsi solo al prossimo comando/prompt (oltre 3.5s).
    NebbieDash.enqueueExpectedGoldCharge(shopAmt, "shop", 120)
    NebbieDash.armGoldSpendExpected("shop", 30)
    return
  end
  local paidAmt = NebbieDash.parseHaiPagatoAmount(text)
  if paidAmt then
    -- Cassetta account / pagamenti con importo esplicito.
    NebbieDash.enqueueExpectedGoldCharge(paidAmt, "hai-pagato", 120)
    NebbieDash.armGoldSpendExpected("hai-pagato", 30)
    return
  end
  if NebbieDash.isVoluntaryGoldSpendLine(text) then
    NebbieDash.armGoldSpendExpected("echo", 8)
  end
end

function NebbieDash.onRentPensionLine()
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  local amt = NebbieDash.parseRentPensionAmount(text)
  if amt then
    -- Sopravvive al menu rent → rientro (grace a clock non basta).
    NebbieDash.noteExpectedGoldCharge(amt, "rent", NebbieDash.GOLD_CHARGE_TTL_SEC)
  end
end

function NebbieDash.isDigCommand(cmd)
  local c = tostring(cmd or ""):gsub("[\r\n]+$", "")
  c = c:match("^%s*(.-)%s*$") or ""
  return c:lower() == "dig"
end

function NebbieDash.onDataSendRequest(_, cmd)
  do
    if NebbieDash.isDigCommand(cmd)
        and type(NebbieDash.digAutoActivateFromDigCommand) == "function" then
      NebbieDash.digAutoActivateFromDigCommand()
    end
  end
  -- Distingue gossip self ("Tu dici…") da say in nchat.
  if NebbieDash.isGossipCommand(cmd) then  -- pragma: allowlist secret
    NebbieDash._pendingSelfGossip = true  -- pragma: allowlist secret
  else
    -- Altro comando: non attribuire il prossimo "Tu dici" al gossip.
    local low = ((cmd or ""):match("^%s*(%S+)") or ""):lower()
    if low ~= "" and low ~= "gos" then
      NebbieDash._pendingSelfGossip = false  -- pragma: allowlist secret
    end
  end
  local run = NebbieDash._swRun
  if run and run.status == "running" then
    local c = (cmd or ""):match("^%s*(.-)%s*$") or ""
    if c ~= "" and c ~= (run.lastSentCmd or "") then
      -- Controllo manuale durante la corsa → pausa (non i nostri send del motore).
      local low = c:lower()
      if low:match("^[neswud]$") or low:match("^[nesw][ew]$")
          or low:match("^enter ") or low:match("^apri ") or low:match("^open ")
          or low:match("^north") or low:match("^south") or low:match("^east")
          or low:match("^west") or low:match("^up") or low:match("^down") then
        NebbieDash.swRunPause("comando manuale: " .. c)
      end
    end
  end
  if NebbieDash.isVoluntaryGoldCommand(cmd) then
    local low = (cmd or ""):lower()
    -- rent: grace lunga di cortesia; l'importo preciso arriva dalla riga pensione
    if low:match("^%s*rent") then
      NebbieDash.armGoldSpendExpected("rent", 120)
    elseif low:match("^%s*buy%s+") or low:match("^%s*purchase%s+")
        or low:match("^%s*account%s+buy") or low:match("^%s*account%s+purchase") then
      -- Shop / cassetta account: G: spesso al prompt successivo.
      NebbieDash.armGoldSpendExpected("buy", 30)
    elseif low:match("^%s*bid%s+") or low:match("^%s*offer%s+")
        or low:match("^%s*asta%s+") or low:match("^%s*auction%s+") then
      NebbieDash.armGoldSpendExpected("bid", 30)
    else
      NebbieDash.armGoldSpendExpected("cmd", 3.5)
    end
  end
end

function NebbieDash.readGmcpCharBase()
  if type(gmcp) ~= "table" then return nil end
  if type(gmcp.char) == "table" and type(gmcp.char.base) == "table" then
    return gmcp.char.base
  end
  if type(gmcp.Char) == "table" and type(gmcp.Char.Base) == "table" then
    return gmcp.Char.Base
  end
  return nil
end

function NebbieDash.readGmcpCharBaseGold()
  local base = NebbieDash.readGmcpCharBase()
  if not base then return nil end
  local g = base.gold or base.Gold
  if g == nil then return nil end
  return tonumber(g)
end

function NebbieDash.readGmcpCharBaseName()
  local base = NebbieDash.readGmcpCharBase()
  if not base then return nil end
  local n = base.name or base.Name
  if type(n) ~= "string" then return nil end
  n = n:match("^%s*(.-)%s*$") or ""
  if n == "" then return nil end
  if not n:match("^[%a][%w_%-]*$") then return nil end
  return n
end

function NebbieDash.onGmcpCharBase()
  -- Nome PG: affidabile al login da menu / riconnessione (anche se il prompt
  -- immortale e' senza %N, es. prompt #40/#41, o il trigger testo non scatta).
  local name = NebbieDash.readGmcpCharBaseName()
  if name then
    NebbieDash.setCurrentCharacter(name, false)
    NebbieDash._awaitingPromptAfterConnect = false
  end
  local gold = NebbieDash.readGmcpCharBaseGold()
  if gold == nil then return end
  NebbieDash._goldSeenVia = "gmcp"
  NebbieDash.checkGoldAlertFromPrompt(gold)
end

function NebbieDash.hideGoldTheftBanner()
  if NebbieDash._goldAlertLabelTimer and type(killTimer) == "function" then
    pcall(killTimer, NebbieDash._goldAlertLabelTimer)
  end
  NebbieDash._goldAlertLabelTimer = nil
  local name = "NebbieDashGoldAlert"
  if type(hideWindow) == "function" then pcall(hideWindow, name) end
  if type(deleteLabel) == "function" then
    pcall(deleteLabel, name)
  elseif type(deleteWindow) == "function" then
    pcall(deleteWindow, name)
  end
end

-- Banner floating centrato: l'avviso in coda al prompt si perde nel flusso.
function NebbieDash.showGoldTheftBanner(prev, gold, delta)
  if type(createLabel) ~= "function" then return end
  NebbieDash.hideGoldTheftBanner()
  local name = "NebbieDashGoldAlert"
  local mw, mh = 1024, 768
  if type(getMainWindowSize) == "function" then
    local ok, a, b = pcall(getMainWindowSize)
    if ok and a and b then mw, mh = a, b end
  end
  local w, h = 460, 78
  local x = math.max(8, math.floor((mw - w) / 2))
  local y = math.max(8, math.floor(mh * 0.12))
  local okCreate = pcall(createLabel, name, x, y, w, h, 1)
  if not okCreate then return end
  if type(setLabelStyleSheet) == "function" then
    pcall(setLabelStyleSheet, name, [[
      background-color: rgba(150, 18, 18, 235);
      border: 3px solid rgb(255, 210, 60);
      border-radius: 10px;
      font-size: 15px;
      font-weight: bold;
      color: white;
      qproperty-alignment: 'AlignCenter';
      padding: 10px;
    ]])
  end
  local body = string.format("MONETE SOTTRATTE!\nG:%d  →  %d   (-%d)", prev, gold, delta)
  if type(echo) == "function" then
    pcall(echo, name, body)
  end
  if type(showWindow) == "function" then pcall(showWindow, name) end
  if type(moveWindow) == "function" then pcall(moveWindow, name, x, y) end
  if type(resizeWindow) == "function" then pcall(resizeWindow, name, w, h) end
  if type(tempTimer) == "function" then
    NebbieDash._goldAlertLabelTimer = tempTimer(7, [[NebbieDash.hideGoldTheftBanner()]])
  end
end

function NebbieDash.announceGoldTheft(prev, gold, delta)
  -- Differito a fine tick: cosi' non resta attaccato in coda alla riga del prompt.
  local function paint()
    if type(moveCursorEnd) == "function" then pcall(moveCursorEnd, "main") end
    cecho("\n")
    cecho("<red>########################################################\n")
    cecho(string.format(
      "<yellow>[NebbieDash] <white>*** <red>MONETE SOTTRATTE <white>***  G:%d → %d <red>(-%d)\n",
      prev, gold, delta))
    cecho("<red>########################################################\n")
    cecho("\n")
    NebbieDash.showGoldTheftBanner(prev, gold, delta)
    if type(NebbieDash.playHighlightSound) == "function" then
      pcall(NebbieDash.playHighlightSound, "gold_loss")
    end
    -- Anche nella finestra chat, se aperta (piu' facile da notare).
    if NebbieDash.chatEnabled ~= false and type(NebbieDash.chatConsoleCecho) == "function" then
      pcall(NebbieDash.chatConsoleCecho,
        string.format("<red>[GOLD] sottratte: G:%d → %d (-%d)\n", prev, gold, delta))
    end
  end
  if type(tempTimer) == "function" then
    tempTimer(0, paint)
  else
    paint()
  end
end

function NebbieDash.checkGoldAlertFromPrompt(gold)
  if NebbieDash.goldAlert == false then
    NebbieDash._lastPromptGold = gold
    return
  end
  if gold == nil then return end
  if not NebbieDash._goldAlertReady or NebbieDash._lastPromptGold == nil then
    NebbieDash.resetGoldAlertBaseline(gold)
    return
  end
  local prev = NebbieDash._lastPromptGold
  NebbieDash._lastPromptGold = gold
  if gold >= prev then return end
  local delta = prev - gold
  -- Morte: make_corpse azzera GET_GOLD (fight.cpp) → G:0. Non e' un furto.
  if gold == 0 then
    return
  end
  if NebbieDash.goldSpendExpectedNow() then
    return
  end
  -- Rent/pensione (o altri addebiti con importo noto) anche dopo menu/login.
  if NebbieDash.consumeExpectedGoldCharge(delta) then
    return
  end
  NebbieDash.announceGoldTheft(prev, gold, delta)
end

function NebbieDash.printGoldAlertStatus()
  local on = NebbieDash.goldAlert ~= false
  cecho("<yellow>[NebbieDash] Allarme monete: <white>" .. (on and "on" or "off") .. "\n")
  if NebbieDash._goldAlertReady and NebbieDash._lastPromptGold ~= nil then
    cecho("<grey>Ultimo G: monitorato: <white>" .. tostring(NebbieDash._lastPromptGold) ..
      "<grey> (via " .. tostring(NebbieDash._goldSeenVia or "prompt") .. ")\n")
  else
    cecho("<orange>Nessun valore oro visto ancora.\n")
    cecho("<grey>Serve <white>G:%g<grey> (o <white>g:%g<grey>) nel prompt, oppure GMCP attivo ")
    cecho("<grey>(il server manda <white>char.base.gold<grey> a ogni prompt).\n")
    cecho("<grey>Esempio prompt: <white>prompt %N H:%h/%H M:%m/%M V:%v/%V x:%x G:%g >>\n")
  end
  if NebbieDash.goldSpendExpectedNow() then
    cecho("<grey>Grace spesa volontaria attiva (split/give/drop/acquisto recenti).\n")
  end
end

function NebbieDash.cmdSetGoldAlert(argStr)
  argStr = (argStr or ""):match("^%s*(.-)%s*$"):lower()
  if argStr == "on" then
    NebbieDash.goldAlert = true
  elseif argStr == "off" then
    NebbieDash.goldAlert = false
  elseif argStr == "" or argStr == "status" or argStr == "stato" then
    NebbieDash.printGoldAlertStatus()
    cecho("<grey>Uso: ngoldalert <on|off|status>\n")
    return
  else
    cecho("<orange>[NebbieDash] Uso: ngoldalert <on|off|status>\n")
    NebbieDash.printGoldAlertStatus()
    return
  end
  NebbieDash.prefs = NebbieDash.prefs or {}
  NebbieDash.prefs.gold_alert = NebbieDash.goldAlert and true or false
  NebbieDash.savePreferencesFile()
  cecho("<green>[NebbieDash] Allarme monete sottratte: " ..
    ((NebbieDash.goldAlert ~= false) and "on" or "off") .. " <grey>(salvato).\n")
  NebbieDash.printGoldAlertStatus()
end


-- ---------------------------------------------------------------------------
-- Loot (soldi dal cadavere) + split automatico col gruppo.
-- Prima automazione di gioco (oltre a equip/spell/speedwalk), richiesta
-- esplicitamente dall'utente con testi REALI copiati dal gioco (nessuna
-- regex qui e' inventata):
--   - `get all.coin corp` su un cadavere: 1 mucchio → "Prendi … da $p." +
--     "C'erano N monete." (o "C'era una miserabile moneta."); ≥2 mucchi →
--     una sola riga di riepilogo (NebbieArcane Server act.obj_get.cpp):
--     "Raccogli da $p K mucchi di monete, TOT monete in tutto."
--     (da terra: "Raccogli K mucchi di monete, TOT monete in tutto.")
--     Gli altri in stanza vedono "$n raccoglie …" SENZA "in tutto" → no split.
--   - `get all.coin pile` per non-morti ("pile of bones"), stessa dinamica.
--   - `group` risponde "But you are a member of no group?!" da soli, oppure
--     un blocco che inizia con `Your group "<nome>" consists of:` se in
--     gruppo.
--   - Fine combattimento (testo REALE fornito dall'utente il 2026-08-10):
--     "Uno Spazzino is dead! R.I.P." seguito da "La tua parte di esperienza
--     e' di N punti." (anche con N=0/1, sempre presente se hai contribuito
--     al combattimento — usato come segnale per il loot automatico invece
--     della riga "is dead!" perche' quest'ultima si vede anche per uccisioni
--     altrui a cui non hai partecipato).
-- ---------------------------------------------------------------------------
NebbieDash.autoSplit = true
NebbieDash.autoLoot = true

function NebbieDash.stripColors(text)
  if not text then return "" end
  text = text:gsub("%$c%d%d%d%d", "")
  text = text:gsub("\27%[[%d;]*m", "")
  return text
end

function NebbieDash.parseLootCoinAmount(text)
  text = NebbieDash.stripColors(text or "")
  text = text:match("^%s*(.-)%s*$") or ""
  -- Echo stanza / tell: "Qualcuno C'erano …" o "$n raccoglie …"
  if text:match("^%S+%s+C'erano") or text:match("^%S+%s+C'era") then
    return nil
  end
  if text:match("^%S+%s+[Rr]accoglie") then
    return nil
  end
  -- Migliaia con . o , (stesso problema di exp 28.845): altrimenti autosplit
  -- non parte dopo get riuscito, es. "C'erano 60.000 monete."
  local raw = text:match("^C'erano%s+([%d%.,]+)%s+monete%.%s*$")
  if raw then
    return NebbieDash.parseGroupedInt(raw)
  end
  if text:match("^C'era una miserabile moneta%.%s*$") then
    return 1
  end
  -- ≥2 mucchi nello stesso get (riepilogo server, senza riga C'erano):
  -- "Raccogli da il corpo di … 2 mucchi di monete, 60.000 monete in tutto."
  local _piles, total = text:match(
    "^Raccogli da .- (%d+) mucchi di monete, ([%d%.,]+) monete in tutto%.?%s*$")
  if total then
    return NebbieDash.parseGroupedInt(total)
  end
  _piles, total = text:match(
    "^Raccogli (%d+) mucchi di monete, ([%d%.,]+) monete in tutto%.?%s*$")
  if total then
    return NebbieDash.parseGroupedInt(total)
  end
  return nil
end

function NebbieDash.isGroupSoloLine(text)
  text = NebbieDash.stripColors(text or "")
  return text:match("^But you are a member of no group") ~= nil
end

function NebbieDash.isGroupHeaderLine(text)
  text = NebbieDash.stripColors(text or "")
  return text:match("^Your group .-consists of:") ~= nil
end

-- Solo le due righe di fine combattimento reali (non "La tua parte e' di N monete"
-- dello split altrui, achievement, ecc.).
-- N puo' avere punti/virgole migliaia (es. "28.845") anche se il server sprintf
-- usa %d: alcuni client/proxy o formati locali li mostrano raggruppati; senza
-- [%d%.,]+ isCombatExpLine falliva e nautoloot non partiva (caso Sauron).
function NebbieDash.isCombatExpLine(text)
  text = NebbieDash.stripColors(text or ""):match("^%s*(.-)%s*$") or ""
  if text:match("^La tua parte di esperienza e' di [%d%.,]+ punti%.%s*$") then return true end
  -- Variante senza "punti" (fight.cpp)
  if text:match("^La tua parte di esperienza e' di [%d%.,]+%.%s*$") then return true end
  if text:match("^La tua esperienza e' aumentata di [%d%.,]+ punti%.%s*$") then return true end
  return false
end

-- Segnale di fine combattimento: due formati REALI confermati dall'utente —
-- "La tua parte di esperienza e' di N punti." (quota di gruppo) e "La tua
-- esperienza e' aumentata di N punti." (uccisione in solitaria, testo
-- fornito il 2026-08-10 con "Gwynyar is dead!"/"A mindflayer is dead!" ecc.
-- — senza questo secondo shield l'autoloot non scattava affatto per le
-- uccisioni in solitaria con questa frase). Entrambi sempre attivi (stesso
-- principio degli altri trigger a riga singola). Fanno scattare `nloot` da
-- solo se `nautoloot` e' attivo, cosi' non serve piu' digitarlo manualmente
-- dopo ogni uccisione.
function NebbieDash.onCombatEndLine()
  if not NebbieDash.autoLoot then return end
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  if not NebbieDash.isCombatExpLine(text) then return end
  NebbieDash.scheduleAutoLoot()
end

function NebbieDash.scheduleAutoLoot()
  local now = os.clock()
  if NebbieDash._lastAutoLootClock and (now - NebbieDash._lastAutoLootClock) < 0.6 then
    return
  end
  NebbieDash._lastAutoLootClock = now
  if NebbieDash._autoLootDelayTimer and type(killTimer) == "function" then
    pcall(killTimer, NebbieDash._autoLootDelayTimer)
  end
  -- Breve attesa: il cadavere compare spesso un attimo dopo la riga exp; evita
  -- get a vuoto e riduce i doppi invii se piu' trigger scattano sulla stessa riga.
  NebbieDash._autoLootDelayTimer = tempTimer(0.35, function()
    NebbieDash._autoLootDelayTimer = nil
    NebbieDash.cmdLoot()
  end)
end

-- ---------------------------------------------------------------------------
-- Rialzarsi da terra e recupero arma dopo un disarmo — richiesti esplicita-
-- mente come "unico trigger di combattimento" che serve ora (2026-08-10),
-- basati su testi REALI forniti dall'utente:
--   - Caduta: "Illyari schiva il tuo urto. Inciampi e cadi per terra." → la
--     parte fissa e' "Inciampi e cadi per terra." (il resto della frase
--     varia in base a chi/cosa causa la caduta — l'utente segnala che
--     questo e' SOLO UNO dei possibili messaggi di caduta: se ce ne sono
--     altri andranno aggiunti quando forniti, non li invento).
--   - Disarmo (arma a terra): "Ti disarmano e la Flamberga di Boris vola dalla tua presa."
--     — get + wield dopo breve delay (oggetto caduto).
--   - Disarmo (resta in mano, rune): es. "Ti disarmano e Nordagh, La rosa spinosa dei Noor ti sfugge
--     dalle mani, ma le rune del luogo non la lasciano cadere." — solo wield (override da
--     nebbie-item-keywords.txt se il nome in riga non coincide con le keyword MUD).
-- ---------------------------------------------------------------------------
NebbieDash.autoStand = true
NebbieDash.autoDisarmRecover = true

-- Parole italiane da scartare per ottenere le parole chiave dell'oggetto dal
-- suo nome descrittivo (articoli, preposizioni semplici/articolate,
-- congiunzioni). Elenco deliberatamente conservativo: in caso di dubbio è
-- meglio lasciare una parola di troppo (il gioco la ignorerebbe comunque se
-- non è un suo keyword) che scartarne una che serve.
NebbieDash.ITEM_STOPWORDS = {
  ["il"] = true, ["lo"] = true, ["la"] = true, ["i"] = true, ["gli"] = true, ["le"] = true,
  ["un"] = true, ["uno"] = true, ["una"] = true,
  ["di"] = true, ["da"] = true, ["in"] = true, ["con"] = true, ["su"] = true, ["per"] = true,
  ["tra"] = true, ["fra"] = true, ["e"] = true, ["ed"] = true, ["a"] = true, ["ad"] = true,
  ["del"] = true, ["dello"] = true, ["della"] = true, ["dei"] = true, ["degli"] = true, ["delle"] = true,
  ["al"] = true, ["allo"] = true, ["alla"] = true, ["ai"] = true, ["agli"] = true, ["alle"] = true,
  ["dal"] = true, ["dallo"] = true, ["dalla"] = true, ["dai"] = true, ["dagli"] = true, ["dalle"] = true,
  ["nel"] = true, ["nello"] = true, ["nella"] = true, ["nei"] = true, ["negli"] = true, ["nelle"] = true,
  ["sul"] = true, ["sullo"] = true, ["sulla"] = true, ["sui"] = true, ["sugli"] = true, ["sulle"] = true,
  -- Forme troncate davanti apostrofo (l'apostrofo viene sostituito da uno
  -- spazio prima del filtro, quindi "dell'Infinito" arriva come due parole
  -- separate "dell" e "infinito").
  ["l"] = true, ["d"] = true, ["dell"] = true, ["nell"] = true, ["sull"] = true, ["dall"] = true, ["all"] = true,
}

-- Rimuove suffissi tra parentesi dall'eq (condizioni, alone luminoso, ecc.):
-- non fanno parte delle keyword MUD per get/rem/wield.
function NebbieDash.stripItemParentheticals(name)
  name = name or ""
  name = name:gsub("%s*%b()", "")
  name = name:gsub("%s+", " ")
  return name:match("^%s*(.-)%s*$") or ""
end

-- Estrae le parole chiave "significative" da un nome oggetto descrittivo,
-- scartando gli articoli/preposizioni sopra (anche nella forma con
-- apostrofo, es. "l'Infinito" → "infinito"). Restituisce una stringa
-- minuscola pronta per essere usata come argomento di `get`/`wield`.
function NebbieDash.extractItemKeywords(name)
  name = NebbieDash.stripItemParentheticals(name)
  name = (name or ""):lower():gsub("'", " "):gsub("[%.,!]", "")
  local words = {}
  for word in name:gmatch("%S+") do
    if not NebbieDash.ITEM_STOPWORDS[word] then
      table.insert(words, word)
    end
  end
  return table.concat(words, " ")
end

-- Shield su substring fissa (sempre attivo, riga singola, stesso principio
-- degli altri trigger a riga singola di questo file).
function NebbieDash.onFallLine()
  NebbieDash.swRunOnFail("caduta")
  if not NebbieDash.autoStand then return end
  send("stand", false)
end

-- Parole chiave per get/wield dopo disarmo (nome preso dalla riga di gioco).
function NebbieDash.resolveDisarmKeywords(weaponName)
  local override = NebbieDash.findItemKeywordOverride(weaponName)
  if override and override ~= "" then return override, true end
  local stripped = NebbieDash.stripItemParentheticals(weaponName):lower():match("^%s*(.-)%s*$") or ""
  if stripped == "" then return "", false end
  -- Oggetti con articolo inglese (es. "the ebony kris"): tenere il nome intero.
  -- `get ebony kris` altrimenti e' interpretato come "prendi ebony dal contenitore kris".
  if stripped:match("^the ") or stripped:match("^a ") or stripped:match("^an ") then
    return stripped, false
  end
  return NebbieDash.extractItemKeywords(weaponName), false
end

function NebbieDash.onDisarmLine()
  NebbieDash.swRunOnFail("disarmato")
  if not NebbieDash.autoDisarmRecover then return end
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  text = NebbieDash.stripColors(text):match("^%s*(.-)%s*$") or ""
  local weaponName, wieldOnly
  weaponName = text:match("^Ti disarmano e (.-) ti sfugge dalle mani")
  if weaponName then
    wieldOnly = true
  else
    weaponName = text:match("^Ti disarmano e (.+) vola dalla tua presa%.?%s*$")
    wieldOnly = false
  end
  if not weaponName then return end
  weaponName = weaponName:match("^%s*(.-)%s*$")
  local keywords = NebbieDash.resolveDisarmKeywords(weaponName)
  if keywords == "" then return end
  if wieldOnly then
    send("wield " .. keywords, false)
  else
    send("get " .. keywords, false)
    tempTimer(0.5, function() send("wield " .. keywords, false) end)
  end
end

function NebbieDash.cmdSetAutoStand(argStr)
  argStr = (argStr or ""):match("^%s*(.-)%s*$"):lower()
  if argStr == "on" then
    NebbieDash.autoStand = true
  elseif argStr == "off" then
    NebbieDash.autoStand = false
  else
    cecho("<orange>[NebbieDash] Uso: nautostand <on|off> (attuale: " ..
      (NebbieDash.autoStand and "on" or "off") .. ")\n")
    return
  end
  cecho("<green>[NebbieDash] Rialzarsi automaticamente da terra: " .. (NebbieDash.autoStand and "on" or "off") .. ".\n")
end

function NebbieDash.cmdSetAutoDisarmRecover(argStr)
  argStr = (argStr or ""):match("^%s*(.-)%s*$"):lower()
  if argStr == "on" then
    NebbieDash.autoDisarmRecover = true
  elseif argStr == "off" then
    NebbieDash.autoDisarmRecover = false
  else
    cecho("<orange>[NebbieDash] Uso: nautodisarm <on|off> (attuale: " ..
      (NebbieDash.autoDisarmRecover and "on" or "off") .. ")\n")
    return
  end
  cecho("<green>[NebbieDash] Recupero automatico arma dopo disarmo: " .. (NebbieDash.autoDisarmRecover and "on" or "off") .. ".\n")
end

-- ---------------------------------------------------------------------------
-- Gestione armi: elenco persistente per personaggio, con tipo di danno
-- (slash/blunt/pierce) e cambio con un click (2026-08-10).
-- Testi REALI forniti dall'utente:
--   - Impugnare: si presume "Impugni <nome arma>." (confermato dall'utente
--     via risposta a scelta multipla "generic_wield", non con un copia-incolla
--     letterale — se in gioco il testo risultasse diverso, va corretto qui).
--   - `identify` (spell/comando che l'utente esegue lui stesso quando vuole,
--     NON automatizzato: costa una "ondata di stanchezza", quindi non va
--     scatenato in automatico ad ogni wield) risponde su piu' righe, dove le
--     due che servono sono:
--       Oggetto: 'spada elf slayer', Tipo di Oggetto WEAPON
--       Tipo di danno: 'SLASH'
--     (viste separatamente, senza bisogno di una capture multi-riga con
--     inizio/fine: bastano due trigger a riga singola che si "passano" il
--     dato tra una riga e l'altra).
-- ---------------------------------------------------------------------------

-- Vero se due parole chiave condividono almeno una parola (case-insensitive):
-- usato per collegare la keyword vista al wield (euristica/override da
-- nebbie-item-keywords.txt) con quella "canonica" riportata da `identify`,
-- che nella pratica raramente coincidono parola per parola.
function NebbieDash.keywordsOverlap(a, b)
  local wordsB = {}
  for w in (b or ""):lower():gmatch("%S+") do wordsB[w] = true end
  for w in (a or ""):lower():gmatch("%S+") do
    if wordsB[w] then return true end
  end
  return false
end

function NebbieDash.findWeaponByKeyword(data, keyword)
  keyword = (keyword or ""):lower()
  if keyword == "" then return nil end
  for _, w in ipairs(data.weapons or {}) do
    if (w.keyword or ""):lower() == keyword then return w end
  end
  for _, w in ipairs(data.weapons or {}) do
    if NebbieDash.keywordsOverlap(w.keyword or "", keyword) then return w end
  end
  return nil
end

-- Legge lo slot "impugnato" dal pannello equip gia' sincronizzato (nessuna
-- chiamata aggiuntiva al gioco) e ne restituisce la parola chiave risolta,
-- oppure stringa vuota se non impugni nulla o l'equip non e' sincronizzato.
function NebbieDash.currentWieldedKeyword(data)
  if not data or not data.eqUpdated then return "" end
  for _, row in ipairs(NebbieDash.buildEquipRows(data)) do
    if not row.empty and row.location == "impugnato" then
      return NebbieDash.resolveItemKeywords(row.item)
    end
  end
  return ""
end

function NebbieDash.eqItemNamesMatch(cachedItem, gameName)
  if not cachedItem or cachedItem == "" or not gameName or gameName == "" then return false end
  local a = NebbieDash.stripItemParentheticals(cachedItem):lower():match("^%s*(.-)%s*$")
  local b = NebbieDash.stripItemParentheticals(gameName):lower():match("^%s*(.-)%s*$")
  if a == b then return true end
  return NebbieDash.keywordsOverlap(a, b)
end

-- Aggiorna la cache equip (da `eq`) senza rifare neq: usato su messaggi MUD di
-- rem/wield/wear durante il cambio arma automatico.
local function eqEntryLocationCanon(entry)
  if not entry then return "" end
  return (entry.location or ""):lower():match("^%s*(.-)%s*$") or ""
end

function NebbieDash.patchCachedEqLocation(data, locationLabel, itemText)
  if not data or not data.eqUpdated then return false end
  data.eq = data.eq or {}
  local canon = (locationLabel or ""):lower():match("^%s*(.-)%s*$")
  if canon == "" then return false end
  local canonLabel, orderIdx = nil, nil
  for idx, label in ipairs(NebbieDash.EQ_SLOT_ORDER) do
    if label:lower() == canon then
      canonLabel = label
      orderIdx = idx
      break
    end
  end
  if not canonLabel then return false end

  local matchingSlots = {}
  for slot, entry in pairs(data.eq) do
    if eqEntryLocationCanon(entry) == canon then
      table.insert(matchingSlots, slot)
    end
  end
  table.sort(matchingSlots, function(a, b) return a < b end)

  if itemText == nil or itemText == "" then
    for _, slot in ipairs(matchingSlots) do
      data.eq[slot] = nil
    end
  else
    local item = itemText:match("^%s*(.-)%s*$")
    local preferSlot = (#matchingSlots > 0) and matchingSlots[1] or nil
    for slot, entry in pairs(data.eq) do
      if eqEntryLocationCanon(entry) == canon then
        data.eq[slot] = nil
      end
    end
    -- I numeri di slot in cache seguono l'output di `eq` del gioco (es. 16 =
    -- tenuto), non l'indice in EQ_SLOT_ORDER (16 = impugnato): non sovrascrivere
    -- un'altra posizione se l'indice canonico e' già occupato.
    local slotIdx = preferSlot
    if not slotIdx and orderIdx then
      local occupant = data.eq[orderIdx]
      if not occupant or eqEntryLocationCanon(occupant) == canon then
        slotIdx = orderIdx
      end
    end
    if not slotIdx then
      local maxK = 0
      for slot in pairs(data.eq) do
        if type(slot) == "number" and slot > maxK then maxK = slot end
      end
      slotIdx = maxK + 1
      if slotIdx < 1 then slotIdx = orderIdx or 1 end
    end
    data.eq[slotIdx] = { location = canonLabel, item = item }
  end
  data.eqUpdated = os.time()
  NebbieDash.saveStore()
  NebbieDash.refreshDashboard()
  return true
end

-- Guard cambio arma / fame: evita che un "Smetti di usare <zaino>" in ritardo
-- (dopo che _weaponSwapBusy e' gia' sceso) svuoti lo slot «sulla schiena»
-- quando il wear e' gia' avvenuto o e' ancora in volo.
function NebbieDash.beginWeaponSwapGuard(data)
  NebbieDash._weaponSwapBusy = true
  NebbieDash._weaponSwapGen = (NebbieDash._weaponSwapGen or 0) + 1
  NebbieDash._weaponSwapBackItem = nil
  if data and data.eqUpdated then
    for _, row in ipairs(NebbieDash.buildEquipRows(data)) do
      if not row.empty and row.location == "sulla schiena" then
        NebbieDash._weaponSwapBackItem = row.item
        break
      end
    end
  end
  return NebbieDash._weaponSwapGen
end

function NebbieDash.endWeaponSwapGuard(gen, restoreIfEmpty)
  if gen and NebbieDash._weaponSwapGen ~= gen then return end
  -- Chiude busy subito (nuovo `usa` permesso), ma lo stash resta finche'
  -- restoreIfEmpty=true: altrimenti onWearBackLine → end(..., false) azzera lo
  -- stash e un "Smetti di usare" in ritardo svuota «sulla schiena».
  NebbieDash._weaponSwapBusy = false
  if NebbieDash._hungerMacroPending and type(NebbieDash.runHungerMacro) == "function" then
    NebbieDash._hungerMacroPending = false
    tempTimer(0.35, function() NebbieDash.runHungerMacro() end)
  end
  if not restoreIfEmpty then return end
  local stash = NebbieDash._weaponSwapBackItem
  NebbieDash._weaponSwapBackItem = nil
  if not stash or stash == "" then return end
  local name = NebbieDash.currentChar
  if not name then return end
  local data = NebbieDash.getCharData(name)
  if not data or not data.eqUpdated then return end
  for _, row in ipairs(NebbieDash.buildEquipRows(data)) do
    if not row.empty and row.location == "sulla schiena" then
      return
    end
  end
  NebbieDash.patchCachedEqLocation(data, "sulla schiena", stash)
end

function NebbieDash.shouldPreserveBackSlot(_itemName)
  if NebbieDash._hungerMacroBusy or NebbieDash._weaponSwapBusy then
    return true
  end
  -- Finche' resta lo stash del cambio arma, NON svuotare la schiena su rem:
  -- anche se il nome $p non matcha perfettamente la cache (eqItemNamesMatch).
  local stash = NebbieDash._weaponSwapBackItem
  if stash and stash ~= "" then
    return true
  end
  return false
end

function NebbieDash.onStopUsingLine()
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  local itemName = text:match("^Smetti di usare (.+)%.%s*$")
  if not itemName then return end
  local name = NebbieDash.currentChar
  if not name then return end
  local data = NebbieDash.getCharData(name)
  if not data.eqUpdated then return end
  for _, row in ipairs(NebbieDash.buildEquipRows(data)) do
    if not row.empty and row.location == "impugnato" then
      if NebbieDash.eqItemNamesMatch(row.item, itemName) then
        NebbieDash.patchCachedEqLocation(data, "impugnato", nil)
        return
      end
    end
  end
  for _, row in ipairs(NebbieDash.buildEquipRows(data)) do
    if not row.empty and row.location == "sulla schiena" then
      if NebbieDash.eqItemNamesMatch(row.item, itemName) then
        -- Durante usa/fame il rem zaino non deve lasciare lo slot vuoto: il wear
        -- ripristina, e un rem in ritardo dopo il wear non deve ri-svuotare.
        if not NebbieDash.shouldPreserveBackSlot(itemName) then
          NebbieDash.patchCachedEqLocation(data, "sulla schiena", nil)
        end
        return
      end
    end
  end
end

function NebbieDash.onWearBackLine()
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  text = NebbieDash.stripColors(text)
  local itemName = text:match("^Ti metti (.+) sulle spalle%.%s*$")
  if not itemName then return end
  local name = NebbieDash.currentChar
  if not name then return end
  local data = NebbieDash.getCharData(name)
  if not data.eqUpdated then return end
  NebbieDash.patchCachedEqLocation(data, "sulla schiena", itemName)
  if NebbieDash._weaponSwapBusy then
    NebbieDash._weaponSwapBackItem = itemName
    NebbieDash.endWeaponSwapGuard(NebbieDash._weaponSwapGen, false)
  end
end

function NebbieDash.onWieldLine()
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  local weaponName = text:match("^Impugni (.+)%.%s*$")
  if not weaponName then return end
  local name = NebbieDash.currentChar
  if not name then return end
  local data = NebbieDash.getCharData(name)
  data.weapons = data.weapons or {}
  local keyword = NebbieDash.resolveItemKeywords(weaponName)
  local existing = NebbieDash.findWeaponByKeyword(data, keyword)
  if not existing then
    table.insert(data.weapons, { displayName = weaponName, keyword = keyword, type = nil })
    NebbieDash.saveStore()
    NebbieDash.refreshDashboard()
  elseif existing.displayName ~= weaponName then
    existing.displayName = weaponName
    NebbieDash.saveStore()
    NebbieDash.refreshDashboard()
  end
  NebbieDash.patchCachedEqLocation(data, "impugnato", weaponName)
end

-- Vedi nota sopra: aggiornata/creata solo quando l'utente esegue `identify`
-- di sua iniziativa, mai in automatico.
function NebbieDash.onIdentifyObjectLine()
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  local keyword, objType = text:match("^Oggetto: '([^']+)', Tipo di Oggetto (%S+)$")
  if not keyword then return end
  NebbieDash._pendingIdentify = { keyword = keyword:lower(), isWeapon = (objType == "WEAPON") }
end

function NebbieDash.onIdentifyDamageLine()
  local pending = NebbieDash._pendingIdentify
  NebbieDash._pendingIdentify = nil
  if not pending or not pending.isWeapon then return end
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  local dmgType = text:match("^Tipo di danno: '([^']+)'")
  if not dmgType then return end
  local name = NebbieDash.currentChar
  if not name then return end
  local data = NebbieDash.getCharData(name)
  data.weapons = data.weapons or {}
  local entry = NebbieDash.findWeaponByKeyword(data, pending.keyword)
  if entry then
    entry.type = dmgType:lower()
    entry.keyword = pending.keyword -- la keyword di `identify` e' quella "canonica" riportata dal gioco: la preferiamo.
  else
    table.insert(data.weapons, { displayName = pending.keyword, keyword = pending.keyword, type = dmgType:lower() })
  end
  NebbieDash.saveStore()
  NebbieDash.refreshDashboard()
end

-- ---------------------------------------------------------------------------
-- Archivio identify condiviso (profiles/ndashboard/nebbie-ident-db.lua)
--
-- Ogni volta che un personaggio fa identify (spell o pergamena), il blocco
-- "La conoscenza ti pervade: … Vieni sopraffatt…" viene catturato e salvato
-- in un DB comune a tutti i profili Mudlet. Persistenza deferred/coalesced
-- (tempTimer) per non lagare il gioco; i trigger catch-all (^) restano
-- disabilitati fuori dalla cattura (stesso schema di eq/attrib).
-- ---------------------------------------------------------------------------
NebbieDash.identDb = NebbieDash.identDb or { entries = {} }
NebbieDash.IDENT_DB_SAVE_DELAY = 0.2
NebbieDash.IDENT_CAPTURE_TIMEOUT = 3
-- Hint fonte (spell/scroll) valido solo pochi secondi prima di "La conoscenza…".
NebbieDash.IDENT_SOURCE_HINT_TTL = 8

function NebbieDash.identDbPath()
  return NebbieDash.configPath("nebbie-ident-db.lua")
end

function NebbieDash.migrateIdentCedibileFlags()
  for _, entry in pairs((NebbieDash.identDb and NebbieDash.identDb.entries) or {}) do
    if entry.cedibile == nil and not entry.cedibileManual then
      NebbieDash.applyCedibileFromFlags(entry, entry.flags)
    end
  end
end

-- Personaggi esclusi dall'archivio identify (default: Sirio, immortale batch).
-- Non salvano identify, non compaiono in GUI/filtri, non entrano in sync;
-- le entry gia' "di Sirio" vengono archiviate in Deleted.
NebbieDash.IDENT_EXCLUDED_CHARS_DEFAULT = { "Sirio" }

function NebbieDash.identExcludedCharSet()
  local set = {}
  local raw = (NebbieDash.prefs and NebbieDash.prefs.ident_exclude_chars) or ""
  if raw == "" then
    for _, name in ipairs(NebbieDash.IDENT_EXCLUDED_CHARS_DEFAULT or {}) do
      set[tostring(name):lower()] = true
    end
    return set
  end
  for name in tostring(raw):gmatch("[^,]+") do
    name = name:match("^%s*(.-)%s*$") or ""
    if name ~= "" then set[name:lower()] = true end
  end
  return set
end

function NebbieDash.isIdentExcludedChar(name)
  name = tostring(name or ""):match("^%s*(.-)%s*$") or ""
  if name == "" then return false end
  return NebbieDash.identExcludedCharSet()[name:lower()] == true
end

function NebbieDash.isIdentEntryFromExcludedChar(entry)
  if type(entry) ~= "table" then return false end
  if NebbieDash.isIdentExcludedChar(entry.lastCharacter) then return true end
  local by = entry.byCharacter
  if type(by) == "table" then
    local n, allEx = 0, true
    for who, _ in pairs(by) do
      n = n + 1
      if not NebbieDash.isIdentExcludedChar(who) then allEx = false end
    end
    if n > 0 and allEx then return true end
  end
  return false
end

-- Archivia entry identate (solo) da esclusi; toglie Sirio da byCharacter/possesso residui.
function NebbieDash.purgeIdentEntriesFromExcludedChars()
  NebbieDash.identDb = NebbieDash.identDb or { entries = {} }
  NebbieDash.identDb.entries = NebbieDash.identDb.entries or {}
  local toArchive = {}
  for key, entry in pairs(NebbieDash.identDb.entries) do
    if type(entry) == "table" and NebbieDash.isIdentEntryFromExcludedChar(entry) then
      table.insert(toArchive, key)
    end
  end
  local archived = 0
  for _, key in ipairs(toArchive) do
    local entry = NebbieDash.identDb.entries[key]
    if entry and not entry.archived then
      NebbieDash.archiveIdentEntry(key, "excluded-char", "exclude-char")
      archived = archived + 1
    end
  end
  local scrubbed = 0
  for _, entry in pairs(NebbieDash.identDb.entries) do
    if type(entry) == "table" then
      -- Non toccare entry gia' archiviate come excluded-char: restano
      -- riconoscibili (lastCharacter/byCharacter Sirio) e restano fuori sync.
      if entry.archiveReason == "excluded-char" then
        -- leave as-is
      else
        local changed = false
        if type(entry.byCharacter) == "table" then
          for who, _ in pairs(entry.byCharacter) do
            if NebbieDash.isIdentExcludedChar(who) then
              entry.byCharacter[who] = nil
              changed = true
            end
          end
        end
        if NebbieDash.isIdentExcludedChar(entry.lastCharacter) then
          entry.lastCharacter = "unknown"
          changed = true
        end
        local poss = entry.possession
        if poss and NebbieDash.isIdentExcludedChar(poss.character) then
          entry.possession = {
            status = "unknown", character = nil, at = os.time(),
            via = "exclude-char", from = poss.character,
            displaySeen = poss.displaySeen,
          }
          changed = true
        end
        if changed then scrubbed = scrubbed + 1 end
      end
    end
  end
  if archived > 0 or scrubbed > 0 then
    NebbieDash.scheduleIdentDbSave()
  end
  return archived, scrubbed
end

function NebbieDash.copyIdentEntriesForSync()
  local out = {}
  for key, entry in pairs((NebbieDash.identDb and NebbieDash.identDb.entries) or {}) do
    if type(entry) == "table"
        and entry.archiveReason ~= "excluded-char"
        and not NebbieDash.isIdentEntryFromExcludedChar(entry) then
      local copy = NebbieDash.deepCopyTable(entry)
      if type(copy.byCharacter) == "table" then
        for who, _ in pairs(copy.byCharacter) do
          if NebbieDash.isIdentExcludedChar(who) then copy.byCharacter[who] = nil end
        end
      end
      if copy.possession and NebbieDash.isIdentExcludedChar(copy.possession.character) then
        copy.possession = {
          status = "unknown", character = nil, at = copy.possession.at,
          via = "exclude-char", from = copy.possession.character,
          displaySeen = copy.possession.displaySeen,
        }
      end
      if NebbieDash.isIdentExcludedChar(copy.lastCharacter) then
        copy.lastCharacter = "unknown"
      end
      out[key] = copy
    end
  end
  return out
end

function NebbieDash.loadIdentDb()
  NebbieDash.ensureConfigDir()
  NebbieDash.identDb = NebbieDash.identDb or { entries = {} }
  NebbieDash.identDb.entries = NebbieDash.identDb.entries or {}
  local path = NebbieDash.identDbPath()
  if type(io.exists) == "function" and io.exists(path) then
    local loaded = {}
    local ok = pcall(function() table.load(path, loaded) end)
    if ok and type(loaded.entries) == "table" then
      NebbieDash.identDb = loaded
      NebbieDash.identDb.entries = NebbieDash.identDb.entries or {}
      NebbieDash.migrateIdentCedibileFlags()
      NebbieDash.purgeIdentEntriesFromExcludedChars()
      NebbieDash.repairManualWearSlotsOverflow()
    elseif ok and type(loaded) == "table" and loaded.objectName then
      -- file corrotto/parziale: ignora
    end
  end
  -- Riprendi slot da cache eq gia' nota (A), senza attendere un nuovo neq.
  -- (salta entry con wearSlotsManual — vedi syncIdentWearSlotsFromEqSlots).
  for _, data in pairs(NebbieDash.chars or {}) do
    if data and data.eq then
      NebbieDash.syncIdentWearSlotsFromEqSlots(data.eq)
    end
  end
end

-- Il sync eq pre-1.16.13 poteva aggiungere slot a entry gia' taggate a mano.
-- Il picker manuale imposta un solo slot: se manuale e N>1, tieni il primo.
function NebbieDash.repairManualWearSlotsOverflow()
  local entries = NebbieDash.identDb and NebbieDash.identDb.entries
  if type(entries) ~= "table" then return 0 end
  local fixed = 0
  for _, entry in pairs(entries) do
    if entry and entry.wearSlotsManual then
      local list = NebbieDash.identWearSlotsList(entry)
      if #list > 1 then
        entry.wearSlots = { list[1] }
        entry.wearSlotsSource = "manual"
        fixed = fixed + 1
      end
    end
  end
  if fixed > 0 then
    NebbieDash.scheduleIdentDbSave()
  end
  return fixed
end

function NebbieDash.saveIdentDb()
  if not NebbieDash.persistEnabled then return end
  NebbieDash.ensureConfigDir()
  NebbieDash.identDb = NebbieDash.identDb or { entries = {} }
  pcall(function() table.save(NebbieDash.identDbPath(), NebbieDash.identDb) end)
end

function NebbieDash.flushIdentDbSave()
  NebbieDash._identDbSavePending = false
  NebbieDash._identDbSaveTimer = nil
  NebbieDash.saveIdentDb()
end

function NebbieDash.scheduleIdentDbSave()
  if NebbieDash._identDbSavePending then return end
  NebbieDash._identDbSavePending = true
  if type(tempTimer) == "function" then
    NebbieDash._identDbSaveTimer = tempTimer(NebbieDash.IDENT_DB_SAVE_DELAY or 0.2, function()
      NebbieDash.flushIdentDbSave()
    end)
  else
    NebbieDash.flushIdentDbSave()
  end
end

function NebbieDash.normalizeIdentObjectKey(name)
  return ((name or ""):lower():match("^%s*(.-)%s*$")) or ""
end

-- Chiave archivio senza suffisso #N (es. "mantello ...#2" → "mantello ...").
function NebbieDash.identBaseKeyFromKey(key)
  key = NebbieDash.normalizeIdentObjectKey(key)
  return (key:match("^(.-)#%d+$")) or key
end

function NebbieDash.identAffectsSignature(affects)
  local parts = {}
  for _, a in ipairs(affects or {}) do
    local t = (a or ""):lower():match("^%s*(.-)%s*$") or ""
    if t ~= "" then table.insert(parts, t) end
  end
  table.sort(parts)
  return table.concat(parts, " | ")
end

-- Firma delle caratteristiche immagazzinate: stesso nome + stessa firma = stesso
-- pezzo (upsert). Stesso nome + firma diversa = nuova entry con suffisso #2, #3…
function NebbieDash.identStatsSignature(entry)
  if not entry then return "" end
  local function n(v)
    if v == nil then return "" end
    return tostring(v)
  end
  return table.concat({
    n(entry.objectType):lower(),
    n(entry.flags):lower(),
    n(entry.vnumOriginario),
    n(entry.weight),
    n(entry.value),
    n(entry.rent),
    entry.rare and "1" or "0",
    n(entry.acApply),
    n(entry.damageDice):lower(),
    n(entry.damageType):lower(),
    NebbieDash.identAffectsSignature(entry.affects),
  }, "\n")
end

function NebbieDash.identStatsEqual(a, b)
  return NebbieDash.identStatsSignature(a) == NebbieDash.identStatsSignature(b)
end

-- Cerca entry con stesso nome oggetto e stesse caratteristiche; altrimenti nil.
function NebbieDash.findIdentEntryMatchingStats(parsed)
  if not parsed or not parsed.objectName then return nil, nil end
  local base = NebbieDash.normalizeIdentObjectKey(parsed.objectName)
  if base == "" then return nil, nil end
  for key, entry in pairs((NebbieDash.identDb and NebbieDash.identDb.entries) or {}) do
    local entryBase = entry.baseKey
      or NebbieDash.identBaseKeyFromKey(key)
      or NebbieDash.normalizeIdentObjectKey(entry.objectName)
    if entryBase == base and NebbieDash.identStatsEqual(entry, parsed) then
      return key, entry
    end
  end
  return nil, nil
end

-- Alloca chiave: nome normalizzato, oppure nome#2, nome#3… se già preso da
-- un pezzo con caratteristiche diverse.
function NebbieDash.allocIdentDbKey(baseKey)
  baseKey = NebbieDash.normalizeIdentObjectKey(baseKey)
  local entries = (NebbieDash.identDb and NebbieDash.identDb.entries) or {}
  if not entries[baseKey] then return baseKey end
  local n = 2
  while entries[baseKey .. "#" .. n] do
    n = n + 1
  end
  return baseKey .. "#" .. n
end

-- Parser completo del blocco identify (spell o pergamena). Accetta sia il
-- formato mortale (senza V-Number) sia quello immortale/batch.
function NebbieDash.parseIdentifyFull(lines)
  local entry = {
    objectName = nil,
    objectType = nil,
    flags = nil,
    vnumOriginario = nil,
    weight = nil,
    value = nil,
    rent = nil,
    rare = false,
    acApply = nil,
    damageDice = nil,
    damageType = nil,
    affects = {},
  }
  for _, raw in ipairs(lines or {}) do
    local text = NebbieDash.stripColors(raw or ""):match("^%s*(.-)%s*$") or ""
    if text == "" then
      -- skip
    else
      if not entry.objectName then
        local n, t, v = text:match(
          "^Oggetto: '([^']+)', Tipo di Oggetto (%S+) V%-Number Originario: (%d+)%s*$")
        if n then
          entry.objectName, entry.objectType, entry.vnumOriginario = n, t, v
        else
          n, t = text:match("^Oggetto: '([^']+)', Tipo di Oggetto (%S+)%s*$")
          if n then
            entry.objectName, entry.objectType = n, t
          end
        end
      end
      if not entry.vnumOriginario then
        entry.vnumOriginario = text:match("V%-Number Originario:%s*(%d+)")
      end
      if not entry.flags then
        entry.flags = text:match("^L'oggetto e':%s*(.-)%s*$")
        if entry.flags then
          entry.flags = entry.flags:match("^%s*(.-)%s*$")
        end
      end
      local w, val, rent = text:match(
        "^Peso:%s*([%d%.]+),%s*Valore:%s*([%d%.]+),%s*Costo di rent:%s*([%d%.]+)")
      if w then
        entry.weight = tonumber(w)
        entry.value = tonumber(val)
        entry.rent = tonumber(rent)
        if text:find("%[RARO%]", 1) then entry.rare = true end
      end
      local ac = text:match("^AC%-apply di ([%d%.]+)%.%s*$")
      if ac then entry.acApply = tonumber(ac) end
      local dice = text:match("^Dado di danno:%s*'([^']+)'")
      if dice then entry.damageDice = dice end
      local dmg = text:match("^Tipo di danno:%s*'([^']+)'")
      if dmg then entry.damageType = dmg end
      local aff = text:match("Ti puo' dare%s*:%s*(.-)%s*$")
      if aff and aff ~= "" then
        table.insert(entry.affects, aff)
      end
    end
  end
  if not entry.objectName or entry.objectName == "" then return nil end
  if not entry.objectType or entry.objectType == "" then return nil end
  return entry
end

function NebbieDash.upsertIdentRecord(parsed, character, source)
  if not parsed or not parsed.objectName then return nil end
  if NebbieDash.isIdentExcludedChar(character) then return nil end
  local baseKey = NebbieDash.normalizeIdentObjectKey(parsed.objectName)
  if baseKey == "" then return nil end
  NebbieDash.identDb = NebbieDash.identDb or { entries = {} }
  NebbieDash.identDb.entries = NebbieDash.identDb.entries or {}
  local now = os.time()
  local key, existing = NebbieDash.findIdentEntryMatchingStats(parsed)
  -- Rename oedit: stesso vnum+stats ma nome diverso → riusa entry e tiene formerNames.
  if not key and parsed.vnumOriginario then
    for k, e in pairs(NebbieDash.identDb.entries) do
      if tostring(e.vnumOriginario or "") == tostring(parsed.vnumOriginario)
          and NebbieDash.identStatsEqual(e, parsed) then
        key, existing = k, e
        break
      end
    end
  end
  if not key then
    key = NebbieDash.allocIdentDbKey(baseKey)
    existing = {}
  end
  existing.key = key
  existing.baseKey = baseKey
  if existing.objectName and existing.objectName ~= ""
      and existing.objectName ~= parsed.objectName then
    existing.formerNames = existing.formerNames or {}
    local seen = false
    for _, n in ipairs(existing.formerNames) do
      if n == existing.objectName then seen = true break end
    end
    if not seen then table.insert(existing.formerNames, existing.objectName) end
  end
  existing.objectName = parsed.objectName
  -- Re-identify di pezzo archiviato → ripristina in Attivi.
  if existing.archived then
    existing.archived = false
    existing.archivedAt = nil
    existing.archiveReason = nil
    existing.archiveVia = nil
  end
  existing.objectType = parsed.objectType
  existing.flags = parsed.flags
  existing.vnumOriginario = parsed.vnumOriginario
  existing.weight = parsed.weight
  existing.value = parsed.value
  existing.rent = parsed.rent
  existing.rare = parsed.rare and true or false
  existing.acApply = parsed.acApply
  existing.damageDice = parsed.damageDice
  existing.damageType = parsed.damageType
  existing.affects = parsed.affects or {}
  existing.statsSig = NebbieDash.identStatsSignature(parsed)
  existing.lastAt = now
  existing.lastSource = source or existing.lastSource
  existing.byCharacter = existing.byCharacter or {}
  local who = character or NebbieDash.currentChar or "unknown"
  if who == "" then who = "unknown" end
  existing.lastCharacter = who
  existing.byCharacter[who] = {
    at = now,
    source = source or (existing.byCharacter[who] and existing.byCharacter[who].source),
  }
  -- Identify = pezzo di chi lo identa: sposta possesso anche se era di un altro toon.
  local prevHolder = existing.possession and existing.possession.character
  NebbieDash.setIdentPossession(existing, "held", who, "identify", nil, prevHolder)
  if prevHolder and prevHolder ~= "" and prevHolder:lower() ~= tostring(who):lower()
      and not NebbieDash.isIdentExcludedChar(prevHolder) then
    cecho(string.format(
      "<grey>[NebbieDash] Ident: <white>%s<grey> possesso <yellow>%s<grey> → <green>%s\n",
      existing.objectName or key, prevHolder, who))
  end
  NebbieDash.applyCedibileFromFlags(existing, existing.flags)
  NebbieDash.identDb.entries[key] = existing
  if NebbieDash._identUiCreated and not NebbieDash._identUiHidden then
    NebbieDash.refreshIdentUi()
  end
  return existing
end

-- PROCAREA-REWARD → cedibile automatico (inventario trasferibile). Override
-- manuale con nidentdb cedibile / noncedibile (cedibileManual).
function NebbieDash.flagsHaveProcareReward(flags)
  return (flags or ""):upper():find("PROCAREA%-REWARD", 1, false) ~= nil
end

function NebbieDash.applyCedibileFromFlags(entry, flags)
  if not entry then return end
  if entry.cedibileManual then return end
  entry.cedibile = NebbieDash.flagsHaveProcareReward(flags) and true or false
end

function NebbieDash.setIdentCedibile(entry, cedibile, manual)
  if not entry then return nil end
  entry.cedibile = cedibile and true or false
  if manual then
    entry.cedibileManual = true
  end
  NebbieDash.scheduleIdentDbSave()
  return entry
end

function NebbieDash.isIdentEntryCedibile(entry)
  return entry and entry.cedibile == true
end

-- Normalizza il nome oggetto da messaggi give/drop (articoli, dall'/dell', …)
-- per poterlo confrontare con la keyword da identify.
function NebbieDash.normalizeIdentItemText(text)
  text = NebbieDash.stripColors(text or ""):lower()
  text = text:match("^%s*(.-)%s*$") or ""
  text = text:gsub("^l'", ""):gsub("^un'", "")
  text = text:gsub("^il%s+", ""):gsub("^la%s+", ""):gsub("^lo%s+", "")
  text = text:gsub("^un%s+", ""):gsub("^una%s+", ""):gsub("^uno%s+", "")
  text = text:gsub("^gli%s+", ""):gsub("^le%s+", ""):gsub("^i%s+", "")
  text = text:gsub("dall'", " "):gsub("dell'", " "):gsub("all'", " "):gsub("nell'", " ")
  text = text:gsub("%sdal%s+", " "):gsub("%sdel%s+", " "):gsub("%sal%s+", " ")
  text = text:gsub("%sdei%s+", " "):gsub("%sdegli%s+", " "):gsub("%sdelle%s+", " ")
  text = text:gsub("%sdi%s+", " "):gsub("%sda%s+", " ")
  text = text:gsub("%s+", " ")
  return text:match("^%s*(.-)%s*$") or ""
end

function NebbieDash.identTokenSet(text)
  local set = {}
  for w in NebbieDash.normalizeIdentItemText(text):gmatch("%S+") do
    if #w >= 3 then set[w] = true end
  end
  return set
end

function NebbieDash.identTokenCount(set)
  local n = 0
  for _ in pairs(set or {}) do n = n + 1 end
  return n
end

function NebbieDash.identTokenOverlapScore(a, b)
  local sa, sb = NebbieDash.identTokenSet(a), NebbieDash.identTokenSet(b)
  local n = 0
  for w, _ in pairs(sa) do
    if sb[w] then n = n + 1 end
  end
  return n
end

-- Score stretto: niente match su un solo token generico (es. "anello" →
-- "anello varco…"). Richiede copertura alta sul set piu' corto.
function NebbieDash.identMatchQuality(itemText, entryName)
  local needle = NebbieDash.normalizeIdentItemText(itemText)
  local hay = NebbieDash.normalizeIdentItemText(entryName)
  if needle == "" or hay == "" then return 0 end
  if needle == hay then return 100 end
  local sa, sb = NebbieDash.identTokenSet(needle), NebbieDash.identTokenSet(hay)
  local na, nb = NebbieDash.identTokenCount(sa), NebbieDash.identTokenCount(sb)
  if na == 0 or nb == 0 then return 0 end
  local score = 0
  for w, _ in pairs(sa) do
    if sb[w] then score = score + 1 end
  end
  if score == 0 then return 0 end
  -- Un solo token nel messaggio: accetta solo se anche l'entry e' mono-token
  -- e coincide (altrimenti "anello" agganciava pezzi lunghi omonimi).
  if na == 1 then
    if nb == 1 and score == 1 then return score end
    return 0
  end
  local shorter = math.min(na, nb)
  local need = math.max(2, math.ceil(shorter * 0.75))
  if score < need then return 0 end
  return score
end

-- Trova la migliore entry in archivio per un testo give/drop/eq.
-- opts.onlyCedibile: solo entry marcate cedibili (give/drop automatici).
-- opts.preferChar: preferisci possesso di quel PG in caso di parita'.
function NebbieDash.matchIdentEntryByItemText(itemText, opts)
  opts = opts or {}
  local needle = NebbieDash.normalizeIdentItemText(itemText)
  if needle == "" then return nil, 0 end
  local preferChar = opts.preferChar and tostring(opts.preferChar):lower() or nil
  local best, bestScore, secondScore = nil, 0, 0
  for _, entry in pairs((NebbieDash.identDb and NebbieDash.identDb.entries) or {}) do
    if NebbieDash.isIdentArchived(entry) and opts.includeArchived ~= true then
      -- soft-deleted: non matchano give/drop/destroy di default
    elseif opts.onlyCedibile and not NebbieDash.isIdentEntryCedibile(entry) then
      -- skip non cedibili
    else
      local score = NebbieDash.identMatchQuality(needle, entry.objectName or "")
      if entry.possession and entry.possession.displaySeen then
        local alt = NebbieDash.identMatchQuality(needle, entry.possession.displaySeen)
        if alt > score then score = alt end
      end
      for _, alias in ipairs(entry.formerNames or {}) do
        local alt = NebbieDash.identMatchQuality(needle, alias)
        if alt > score then score = alt end
      end
      if score > 0 then
        local preferBoost = 0
        if preferChar and entry.possession and entry.possession.status == "held"
            and entry.possession.character
            and tostring(entry.possession.character):lower() == preferChar then
          preferBoost = 0.5
        end
        local effective = score + preferBoost
        if effective > bestScore then
          secondScore = bestScore
          best, bestScore = entry, effective
        elseif effective > secondScore then
          secondScore = effective
        end
      end
    end
  end
  if bestScore < 1 then return nil, 0 end
  -- Ambiguita': due entry con score quasi uguale → non aggiornare in automatico.
  if secondScore > 0 and (bestScore - secondScore) < 0.6 then
    return nil, 0
  end
  return best, math.floor(bestScore)
end

function NebbieDash.setIdentPossession(entry, status, character, via, displaySeen, fromChar)
  if not entry then return nil end
  if status == "held" and NebbieDash.isIdentExcludedChar(character) then
    return nil
  end
  local now = os.time()
  local prev = entry.possession and entry.possession.character
  entry.possession = {
    status = status or "unknown",
    character = (status == "held") and character or nil,
    at = now,
    via = via,
    from = fromChar or prev,
    displaySeen = displaySeen or (entry.possession and entry.possession.displaySeen),
  }
  if status == "held" and character and character ~= "" then
    entry.byCharacter = entry.byCharacter or {}
    entry.byCharacter[character] = entry.byCharacter[character] or { at = now }
    entry.byCharacter[character].at = now
  end
  NebbieDash.scheduleIdentDbSave()
  return entry
end

function NebbieDash.parseGiveLine(text)
  text = NebbieDash.stripColors(text or ""):match("^%s*(.-)%s*$") or ""
  local item, target = text:match("^Dai%s+(.+)%s+a%s+(%S+)%.%s*$")
  if not item or not target then return nil end
  return { item = item, target = target }
end

function NebbieDash.parseDropLine(text)
  text = NebbieDash.stripColors(text or ""):match("^%s*(.-)%s*$") or ""
  local item = text:match("^Posi%s+(.+)%.%s*$")
  if not item then return nil end
  return { item = item }
end

function NebbieDash.onIdentGiveLine()
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  local parsed = NebbieDash.parseGiveLine(text)
  if not parsed then return end
  local entry = select(1, NebbieDash.matchIdentEntryByItemText(parsed.item, {
    onlyCedibile = true,
    preferChar = NebbieDash.currentChar,
  }))
  if not entry then return end
  local fromChar = NebbieDash.currentChar or (entry.possession and entry.possession.character)
  NebbieDash.setIdentPossession(entry, "held", parsed.target, "give", parsed.item, fromChar)
  cecho(string.format(
    "<green>[NebbieDash] Ident: <white>%s<green> passato a <yellow>%s<green> (da %s).\n",
    entry.objectName or parsed.item, parsed.target, tostring(fromChar or "?")))
end

function NebbieDash.onIdentDropLine()
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  local parsed = NebbieDash.parseDropLine(text)
  if not parsed then return end
  local entry = select(1, NebbieDash.matchIdentEntryByItemText(parsed.item, {
    onlyCedibile = true,
    preferChar = NebbieDash.currentChar,
  }))
  if not entry then return end
  local fromChar = NebbieDash.currentChar or (entry.possession and entry.possession.character)
  NebbieDash.setIdentPossession(entry, "ground", nil, "drop", parsed.item, fromChar)
  NebbieDash._identDropPending = {
    key = entry.key,
    objectName = entry.objectName,
    displaySeen = parsed.item,
    from = fromChar,
    at = os.time(),
  }
  cecho(string.format(
    "<orange>[NebbieDash] Ident: <white>%s<orange> → oggetto lasciato in terra (da %s).\n",
    entry.objectName or parsed.item, tostring(fromChar or "?")))
  cecho("<grey>Chi lo raccoglie? Digita <yellow>nidentdb hold <NomePg><grey> (es. <yellow>nidentdb hold Sirio<grey>).\n")
end

function NebbieDash.cmdIdentDbHold(charName)
  charName = (charName or ""):match("^%s*(.-)%s*$") or ""
  if charName == "" then
    cecho("<orange>[NebbieDash] Uso: <yellow>nidentdb hold <NomePg><orange> — assegna l'oggetto lasciato in terra.\n")
    return
  end
  local pending = NebbieDash._identDropPending
  if not pending or not pending.key then
    cecho("<orange>[NebbieDash] Nessun drop in attesa. Fai un <white>drop<orange> di un oggetto già in archivio identify, oppure <yellow>nidentdb hold <oggetto> <NomePg><orange>.\n")
    return
  end
  local entry = NebbieDash.identDb.entries and NebbieDash.identDb.entries[pending.key]
  if not entry then
    NebbieDash._identDropPending = nil
    cecho("<orange>[NebbieDash] Entry identify del drop non trovata più in archivio.\n")
    return
  end
  NebbieDash.setIdentPossession(entry, "held", charName, "hold", pending.displaySeen, pending.from)
  NebbieDash._identDropPending = nil
  cecho(string.format(
    "<green>[NebbieDash] Ident: <white>%s<green> ora in possesso di <yellow>%s<green>.\n",
    entry.objectName or "?", charName))
end

function NebbieDash.cmdIdentDbHoldExplicit(objectQuery, charName)
  objectQuery = (objectQuery or ""):match("^%s*(.-)%s*$") or ""
  charName = (charName or ""):match("^%s*(.-)%s*$") or ""
  if objectQuery == "" or charName == "" then
    cecho("<orange>[NebbieDash] Uso: <yellow>nidentdb hold <oggetto> <NomePg>\n")
    return
  end
  local results = NebbieDash.searchIdentDb(objectQuery)
  if not results or #results == 0 then
    local entry = select(1, NebbieDash.matchIdentEntryByItemText(objectQuery))
    if entry then results = { entry } end
  end
  if not results or #results == 0 then
    cecho("<orange>[NebbieDash] Nessun identify per <white>" .. objectQuery .. "\n")
    return
  end
  local entry = results[1]
  local fromChar = entry.possession and entry.possession.character
  NebbieDash.setIdentPossession(entry, "held", charName, "hold", objectQuery, fromChar)
  if NebbieDash._identDropPending and NebbieDash._identDropPending.key == entry.key then
    NebbieDash._identDropPending = nil
  end
  cecho(string.format(
    "<green>[NebbieDash] Ident: <white>%s<green> ora in possesso di <yellow>%s<green>.\n",
    entry.objectName or "?", charName))
end

function NebbieDash.noteIdentSourceHint(source)
  if not source or source == "" then return end
  NebbieDash._identSourceHint = { source = source, at = os.time() }
end

function NebbieDash.consumeIdentSourceHint()
  local hint = NebbieDash._identSourceHint
  NebbieDash._identSourceHint = nil
  if not hint or not hint.at then return nil end
  if (os.time() - hint.at) > (NebbieDash.IDENT_SOURCE_HINT_TTL or 8) then
    return nil
  end
  return hint.source
end

function NebbieDash.onIdentSourceSpellLine()
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  text = NebbieDash.stripColors(text)
  if text:find("Pronunci le parole, 'identify'", 1, true)
      or text:find('Pronunci le parole, "identify"', 1, true) then
    NebbieDash.noteIdentSourceHint("spell")
  end
end

function NebbieDash.onIdentSourceScrollLine()
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  text = NebbieDash.stripColors(text)
  if text:find("pergamena di identificazione", 1, true) then
    NebbieDash.noteIdentSourceHint("scroll")
  end
end

function NebbieDash.isIdentFatigueLine(text)
  text = NebbieDash.stripColors(text or "")
  return text:match("^Vieni sopraffatt[oa] da un'ondata di stanchezza%.%s*$") ~= nil
end

function NebbieDash.armIdentCaptureWatchdog(gen)
  if type(tempTimer) ~= "function" then return end
  tempTimer(NebbieDash.IDENT_CAPTURE_TIMEOUT or 3, function()
    local cap = NebbieDash._identCapture
    if not cap or NebbieDash._identCaptureGen ~= gen then return end
    if cap.activity ~= cap.watchedActivity then
      cap.watchedActivity = cap.activity
      NebbieDash.armIdentCaptureWatchdog(gen)
    else
      NebbieDash.finishIdentArchiveCapture()
    end
  end)
end

function NebbieDash.startIdentArchiveCapture()
  if NebbieDash._identCapture then
    NebbieDash.finishIdentArchiveCapture()
  end
  NebbieDash._identCaptureGen = (NebbieDash._identCaptureGen or 0) + 1
  local gen = NebbieDash._identCaptureGen
  NebbieDash._identCapture = {
    lines = {},
    character = NebbieDash.currentChar or "unknown",
    source = NebbieDash.consumeIdentSourceHint(),
    activity = 0,
    watchedActivity = 0,
    startedAt = os.time(),
  }
  if NebbieDash._identLineTrig then
    pcall(enableTrigger, NebbieDash._identLineTrig)
  end
  NebbieDash.armIdentCaptureWatchdog(gen)
end

function NebbieDash.onIdentKnowledgeLine()
  NebbieDash.startIdentArchiveCapture()
end

function NebbieDash.onIdentArchiveLine()
  local cap = NebbieDash._identCapture
  if not cap then
    if NebbieDash._identLineTrig then pcall(disableTrigger, NebbieDash._identLineTrig) end
    return
  end
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  text = NebbieDash.stripColors(text or "")
  local trimmed = text:match("^%s*(.-)%s*$") or ""
  if NebbieDash.isIdentFatigueLine(trimmed) then
    NebbieDash.finishIdentArchiveCapture()
    return
  end
  if NebbieDash.isAnyPromptLine(trimmed) then
    NebbieDash.finishIdentArchiveCapture()
    return
  end
  if trimmed ~= "" then
    table.insert(cap.lines, trimmed)
    cap.activity = (cap.activity or 0) + 1
  end
end

function NebbieDash.finishIdentArchiveCapture()
  local cap = NebbieDash._identCapture
  NebbieDash._identCapture = nil
  if NebbieDash._identLineTrig then
    pcall(disableTrigger, NebbieDash._identLineTrig)
  end
  if not cap then return end
  local parsed = NebbieDash.parseIdentifyFull(cap.lines)
  if not parsed then return end
  -- Preferisci currentChar al momento della chiusura (switch PG mid-capture).
  local who = NebbieDash.currentChar or cap.character or "unknown"
  if NebbieDash.isIdentExcludedChar(who) then
    return -- Sirio/esclusi: non archiviamo identify
  end
  NebbieDash.upsertIdentRecord(parsed, who, cap.source)
end

function NebbieDash.identDbEntryCount()
  local n = 0
  for _ in pairs((NebbieDash.identDb and NebbieDash.identDb.entries) or {}) do
    n = n + 1
  end
  return n
end

function NebbieDash.searchIdentDb(query, opts)
  opts = opts or {}
  query = (query or ""):lower():match("^%s*(.-)%s*$") or ""
  local results = {}
  for _, entry in pairs((NebbieDash.identDb and NebbieDash.identDb.entries) or {}) do
    if NebbieDash.isIdentEntryFromExcludedChar(entry) and opts.includeExcluded ~= true then
      -- skip Sirio/esclusi
    elseif NebbieDash.isIdentArchived(entry) and opts.includeArchived ~= true then
      -- skip Deleted
    elseif query == "" then
      table.insert(results, entry)
    else
      local possChar = entry.possession and entry.possession.character or ""
      local possStatus = entry.possession and entry.possession.status or ""
      local hay = table.concat({
        entry.objectName or "",
        entry.objectType or "",
        entry.flags or "",
        entry.vnumOriginario or "",
        table.concat(entry.affects or {}, " "),
        table.concat(NebbieDash.identWearSlotsList(entry), " "),
        entry.lastCharacter or "",
        possChar,
        possStatus,
        entry.possession and entry.possession.displaySeen or "",
      }, " "):lower()
      if hay:find(query, 1, true) then
        table.insert(results, entry)
      end
    end
  end
  table.sort(results, function(a, b)
    return (a.objectName or "") < (b.objectName or "")
  end)
  return results
end

-- true se l'entry "appartiene" a charName per filtri UI/export.
-- Con possesso held: conta SOLO il detentore attuale (re-identify sposta il pezzo).
-- Senza possesso held: lastCharacter, poi (se includeHistory) byCharacter.
function NebbieDash.identEntryMatchesCharacter(entry, charName, opts)
  opts = opts or {}
  if type(entry) ~= "table" then return false end
  charName = (charName or ""):match("^%s*(.-)%s*$") or ""
  if charName == "" then return true end
  local needle = charName:lower()
  local function nameHit(who)
    if not who or who == "" then return false end
    local w = tostring(who):lower()
    return w == needle or w:find(needle, 1, true) ~= nil
  end
  local poss = entry.possession
  if poss and poss.status == "held" and poss.character and poss.character ~= "" then
    return nameHit(poss.character)
  end
  if nameHit(entry.lastCharacter) then return true end
  if opts.includeHistory == false then return false end
  for who, _ in pairs(entry.byCharacter or {}) do
    if nameHit(who) then return true end
  end
  return false
end

function NebbieDash.listIdentDbByCharacter(charName, opts)
  opts = opts or {}
  charName = (charName or ""):match("^%s*(.-)%s*$") or ""
  if NebbieDash.isIdentExcludedChar(charName) then return {} end
  local results = {}
  for _, entry in pairs((NebbieDash.identDb and NebbieDash.identDb.entries) or {}) do
    if NebbieDash.isIdentEntryFromExcludedChar(entry) and opts.includeExcluded ~= true then
      -- skip Sirio
    elseif NebbieDash.isIdentArchived(entry) and opts.includeArchived ~= true then
      -- skip
    elseif NebbieDash.identEntryMatchesCharacter(entry, charName, opts) then
      table.insert(results, entry)
    end
  end
  table.sort(results, function(a, b)
    return (a.lastAt or 0) > (b.lastAt or 0)
  end)
  return results
end

-- ---------------------------------------------------------------------------
-- Slot indossabili sull'archivio identify.
-- L'identify del MUD non stampa wear_flags: impariamo dallo slot di `eq`
-- (A) e/o da tag manuale in nidentui (B).
-- ---------------------------------------------------------------------------
-- Slot bilaterali (L/R) → un solo nome in UI/DB ident (dito, polso, orecchio).
-- Accetta anche forme corte da filtro (`nidentui slot dito`).
function NebbieDash.normalizeWearSlotLabel(loc)
  loc = tostring(loc or ""):lower():match("^%s*(.-)%s*$") or ""
  -- Apostrofo tipografico → ASCII (output Mudlet a volte differisce).
  loc = loc:gsub("’", "'"):gsub("‘", "'")
  if loc == "sul dito destro" or loc == "sul dito sinistro"
      or loc == "alle dita" or loc == "dito" or loc == "dita" then
    return "alle dita"
  end
  if loc == "al polso destro" or loc == "al polso sinistro"
      or loc == "ai polsi" or loc == "polso" or loc == "polsi" then
    return "ai polsi"
  end
  if loc == "all'orecchio destro" or loc == "all'orecchio sinistro"
      or loc == "alle orecchie" or loc == "orecchio" or loc == "orecchie" then
    return "alle orecchie"
  end
  return loc
end

function NebbieDash.identWearSlotChoices()
  local seen, out = {}, {}
  for _, loc in ipairs(NebbieDash.EQ_SLOT_ORDER or {}) do
    local n = NebbieDash.normalizeWearSlotLabel(loc)
    if n ~= "" and not seen[n] then
      seen[n] = true
      table.insert(out, n)
    end
  end
  if NebbieDash.showClanSlot then
    local n = NebbieDash.normalizeWearSlotLabel(NebbieDash.EQ_SLOT_CLAN)
    if n ~= "" and not seen[n] then table.insert(out, n) end
  end
  return out
end

function NebbieDash.identWearSlotsList(entry)
  if not entry then return {} end
  local out, seen = {}, {}
  for _, loc in ipairs(entry.wearSlots or {}) do
    local n = NebbieDash.normalizeWearSlotLabel(loc)
    if n ~= "" and not seen[n] then
      seen[n] = true
      table.insert(out, n)
    end
  end
  return out
end

function NebbieDash.primaryIdentWearSlot(entry)
  local slots = NebbieDash.identWearSlotsList(entry)
  return slots[1]
end

function NebbieDash.identEntryMatchesWearSlotFilter(entry, needle)
  needle = NebbieDash.normalizeWearSlotLabel(needle)
  if needle == "" then return true end
  for _, loc in ipairs(NebbieDash.identWearSlotsList(entry)) do
    if loc == needle or loc:find(needle, 1, true) then return true end
  end
  return false
end

function NebbieDash.addIdentWearSlot(entry, location, source)
  if not entry then return false end
  -- Tag manuale: eq/resync non devono riaggiungere altri slot (dopo rebuild
  -- loadIdentDb richiamava sync eq e ripristinava i multi-slot).
  if entry.wearSlotsManual and source ~= "manual" then
    return false
  end
  local loc = NebbieDash.normalizeWearSlotLabel(location)
  if loc == "" or loc == "?" then return false end
  entry.wearSlots = entry.wearSlots or {}
  for _, s in ipairs(entry.wearSlots) do
    if NebbieDash.normalizeWearSlotLabel(s) == loc then return false end
  end
  table.insert(entry.wearSlots, loc)
  if source == "manual" then
    entry.wearSlotsManual = true
  elseif not entry.wearSlotsSource then
    entry.wearSlotsSource = source or "eq"
  end
  return true
end

function NebbieDash.setIdentWearSlotsManual(entry, locations)
  if not entry then return end
  local out, seen = {}, {}
  for _, loc in ipairs(locations or {}) do
    local n = NebbieDash.normalizeWearSlotLabel(loc)
    if n ~= "" and not seen[n] then
      seen[n] = true
      table.insert(out, n)
    end
  end
  entry.wearSlots = out
  entry.wearSlotsManual = true
  entry.wearSlotsSource = "manual"
  NebbieDash.scheduleIdentDbSave()
end

function NebbieDash.identItemMatchesEqText(ident, eqItemText)
  if not ident or not eqItemText or eqItemText == "" then return false end
  local key = NebbieDash.normalizeIdentObjectKey(ident.objectName or "")
  if key == "" then return false end
  local itemLow = tostring(eqItemText):lower():match("^%s*(.-)%s*$") or ""
  if itemLow == "" then return false end
  if itemLow == key then return true end
  if itemLow:find(key, 1, true) or key:find(itemLow, 1, true) then return true end
  return NebbieDash.keywordsOverlap(itemLow, key)
end

-- Dopo un eq riuscito: aggiunge agli identify matchati lo slot visto in equip.
-- Salta entry con wearSlotsManual (il tag utente ha priorita').
function NebbieDash.syncIdentWearSlotsFromEqSlots(slots)
  if not slots then return 0 end
  NebbieDash.identDb = NebbieDash.identDb or { entries = {} }
  NebbieDash.identDb.entries = NebbieDash.identDb.entries or {}
  local added = 0
  for _, eqEntry in pairs(slots) do
    local item = type(eqEntry) == "table" and (eqEntry.item or "") or tostring(eqEntry or "")
    local loc = type(eqEntry) == "table" and (eqEntry.location or "") or ""
    if item ~= "" and loc ~= "" then
      for _, ident in pairs(NebbieDash.identDb.entries) do
        if not ident.wearSlotsManual
            and NebbieDash.identItemMatchesEqText(ident, item) then
          if NebbieDash.addIdentWearSlot(ident, loc, "eq") then
            added = added + 1
          end
        end
      end
    end
  end
  if added > 0 then
    NebbieDash.scheduleIdentDbSave()
    if NebbieDash._identUiCreated and not NebbieDash._identUiHidden then
      NebbieDash.refreshIdentUi()
    end
  end
  return added
end

-- Incrocia nome identify con la cache eq dei personaggi (neq/nresync).
function NebbieDash.findIdentEqHolders(objectName)
  local key = NebbieDash.normalizeIdentObjectKey(objectName)
  local holders = {}
  if key == "" then return holders end
  for charName, data in pairs(NebbieDash.chars or {}) do
    for slot, entry in pairs((data and data.eq) or {}) do
      local item = type(entry) == "table" and (entry.item or "") or tostring(entry or "")
      local loc = type(entry) == "table" and (entry.location or slot) or slot
      if item ~= "" then
        local itemLow = item:lower()
        if itemLow == key
            or itemLow:find(key, 1, true)
            or key:find(itemLow, 1, true)
            or NebbieDash.keywordsOverlap(item, key) then
          table.insert(holders, {
            character = charName,
            location = loc,
            item = item,
            slot = slot,
          })
        end
      end
    end
  end
  table.sort(holders, function(a, b)
    if a.character == b.character then
      return tostring(a.location) < tostring(b.location)
    end
    return a.character < b.character
  end)
  return holders
end

function NebbieDash.formatIdentDbEntry(entry, withHolders)
  if not entry then return {} end
  local lines = {}
  local variant = (entry.key or ""):match("#(%d+)$")
  local head = string.format("<yellow>%s<white> (%s)",
    entry.objectName or "?", entry.objectType or "?")
  if variant then
    head = head .. string.format(" <orange>#%s<white>", variant)
  end
  if entry.vnumOriginario then
    head = head .. " vnumOrig=" .. tostring(entry.vnumOriginario)
  end
  if entry.rare then head = head .. " <orange>[RARO]" end
  if entry.cedibile then
    head = head .. " <green>[cedibile]"
  elseif entry.cedibileManual then
    head = head .. " <grey>[non cedibile]"
  end
  table.insert(lines, head)
  if entry.flags and entry.flags ~= "" then
    table.insert(lines, "  <grey>flags:<white> " .. entry.flags)
  end
  local stats = {}
  if entry.weight ~= nil then table.insert(stats, "peso " .. tostring(entry.weight)) end
  if entry.value ~= nil then table.insert(stats, "val " .. tostring(entry.value)) end
  if entry.rent ~= nil then table.insert(stats, "rent " .. tostring(entry.rent)) end
  if entry.acApply ~= nil then table.insert(stats, "AC " .. tostring(entry.acApply)) end
  if entry.damageDice then table.insert(stats, "dado " .. entry.damageDice) end
  if entry.damageType then table.insert(stats, "dmg " .. entry.damageType) end
  if #stats > 0 then
    table.insert(lines, "  <grey>stats:<white> " .. table.concat(stats, ", "))
  end
  if entry.affects and #entry.affects > 0 then
    table.insert(lines, "  <grey>affects:<white> " .. table.concat(entry.affects, " | "))
  end
  local wear = NebbieDash.identWearSlotsList(entry)
  if #wear > 0 then
    local tag = entry.wearSlotsManual and "manuale" or "eq/tag"
    table.insert(lines, "  <grey>slot:<cyan> " .. table.concat(wear, ", ")
      .. " <grey>(" .. tag .. ")")
  end
  local when = entry.lastAt and os.date("%Y-%m-%d %H:%M", entry.lastAt) or "?"
  local src = entry.lastSource and (" (" .. entry.lastSource .. ")") or ""
  table.insert(lines, string.format(
    "  <grey>ultimo ident:<white> %s%s <grey>@ %s",
    tostring(entry.lastCharacter or "?"), src, when))
  local poss = entry.possession
  if poss then
    local pwhen = poss.at and os.date("%Y-%m-%d %H:%M", poss.at) or "?"
    if poss.status == "ground" then
      table.insert(lines, string.format(
        "  <orange>possesso:<white> oggetto lasciato in terra <grey>(da %s @ %s)",
        tostring(poss.from or "?"), pwhen))
    elseif poss.status == "held" and poss.character then
      local via = poss.via and (" via " .. poss.via) or ""
      table.insert(lines, string.format(
        "  <grey>possesso:<white> %s%s <grey>@ %s",
        poss.character, via, pwhen))
    end
  end
  if withHolders then
    local holders = NebbieDash.findIdentEqHolders(entry.objectName)
    if #holders == 0 then
      table.insert(lines, "  <grey>in equip:<white> (nessun match nella cache eq — prova nresync)")
    else
      for _, h in ipairs(holders) do
        table.insert(lines, string.format(
          "  <grey>in equip:<white> %s <grey>@<white> %s <grey>(%s)",
          h.character, tostring(h.location), h.item))
      end
    end
  end
  return lines
end

function NebbieDash.csvEscapeField(value)
  local s = tostring(value == nil and "" or value)
  if s:find('[,"\r\n]', 1) then
    return '"' .. s:gsub('"', '""') .. '"'
  end
  return s
end

function NebbieDash.identExportCsvPath(charName)
  local safe = (charName or "unknown"):gsub("[^%w%-_]", "_")
  if safe == "" then safe = "unknown" end
  local stamp = os.date("%d-%m-%Y-%H-%M-%S")
  return NebbieDash.configPath(safe .. "-" .. stamp .. ".csv")
end

function NebbieDash.formatIdentEntryCsvRow(entry)
  local affects = table.concat(entry.affects or {}, " | ")
  local poss = entry.possession or {}
  return {
    entry.key or "",
    entry.objectName or "",
    entry.objectType or "",
    entry.flags or "",
    entry.vnumOriginario or "",
    entry.weight ~= nil and tostring(entry.weight) or "",
    entry.value ~= nil and tostring(entry.value) or "",
    entry.rent ~= nil and tostring(entry.rent) or "",
    entry.rare and "1" or "0",
    entry.acApply ~= nil and tostring(entry.acApply) or "",
    entry.damageDice or "",
    entry.damageType or "",
    affects,
    entry.cedibile and "1" or "0",
    entry.cedibileManual and "1" or "0",
    entry.lastCharacter or "",
    entry.lastSource or "",
    entry.lastAt and os.date("%Y-%m-%d %H:%M:%S", entry.lastAt) or "",
    poss.status or "",
    poss.character or "",
    poss.via or "",
  }
end

NebbieDash.IDENT_CSV_HEADER = {
  "key", "objectName", "objectType", "flags", "vnumOriginario",
  "weight", "value", "rent", "rare", "acApply", "damageDice", "damageType",
  "affects", "cedibile", "cedibileManual",
  "lastCharacter", "lastSource", "lastAt",
  "possessionStatus", "possessionCharacter", "possessionVia",
}

function NebbieDash.cmdIdentDbSetCedibile(query, cedibile)
  query = (query or ""):match("^%s*(.-)%s*$") or ""
  if query == "" then
    cecho("<orange>[NebbieDash] Uso: <yellow>nidentdb "
      .. (cedibile and "cedibile" or "noncedibile") .. " <oggetto>\n")
    return
  end
  local results = NebbieDash.searchIdentDb(query)
  if not results or #results == 0 then
    local entry = select(1, NebbieDash.matchIdentEntryByItemText(query))
    if entry then results = { entry } end
  end
  if not results or #results == 0 then
    cecho("<orange>[NebbieDash] Nessun identify per <white>" .. query .. "\n")
    return
  end
  if #results > 1 then
    cecho("<orange>[NebbieDash] Query ambigua (" .. tostring(#results)
      .. " entry). Specifica meglio il nome.\n")
    for i, entry in ipairs(results) do
      if i > 8 then break end
      cecho(string.format("  <grey>%s<white> %s\n",
        entry.key or "?", entry.objectName or "?"))
    end
    return
  end
  local entry = results[1]
  NebbieDash.setIdentCedibile(entry, cedibile, true)
  cecho(string.format(
    "<green>[NebbieDash] Ident: <white>%s<green> ora %s.\n",
    entry.objectName or entry.key or "?",
    cedibile and "cedibile (give/drop tracciati)" or "non cedibile"))
end

function NebbieDash.exportIdentDbCsvForCharacter(charName)
  charName = (charName or ""):match("^%s*(.-)%s*$") or ""
  if charName == "" then
    cecho("<orange>[NebbieDash] Uso: <yellow>nidentdb export <NomePg>\n")
    return nil
  end
  local results = NebbieDash.listIdentDbByCharacter(charName)
  if not results or #results == 0 then
    cecho("<orange>[NebbieDash] Nessun identify in archivio per PG <white>" .. charName .. "\n")
    return nil
  end
  NebbieDash.ensureConfigDir()
  local path = NebbieDash.identExportCsvPath(charName)
  local f, err = io.open(path, "w")
  if not f then
    cecho("<red>[NebbieDash] Impossibile scrivere CSV: <white>" .. tostring(err) .. "\n")
    return nil
  end
  local header = {}
  for _, col in ipairs(NebbieDash.IDENT_CSV_HEADER) do
    table.insert(header, NebbieDash.csvEscapeField(col))
  end
  f:write(table.concat(header, ",") .. "\n")
  for _, entry in ipairs(results) do
    local cols = NebbieDash.formatIdentEntryCsvRow(entry)
    local row = {}
    for _, c in ipairs(cols) do
      table.insert(row, NebbieDash.csvEscapeField(c))
    end
    f:write(table.concat(row, ",") .. "\n")
  end
  f:close()
  cecho(string.format(
    "<green>[NebbieDash] Export identify: <white>%d<green> righe → <yellow>%s\n",
    #results, path))
  return path
end

function NebbieDash.cmdIdentDb(argStr)
  argStr = (argStr or ""):match("^%s*(.-)%s*$") or ""
  local mode, rest = argStr:match("^(%S+)%s+(.-)%s*$")
  if not mode then
    mode, rest = argStr, ""
  end
  mode = (mode or ""):lower()

  if argStr == "" or mode == "help" or mode == "?" then
    cecho("<green>[NebbieDash] Archivio identify: <white>" ..
      tostring(NebbieDash.identDbEntryCount()) ..
      "<green> oggetti in <white>" .. NebbieDash.identDbPath() .. "\n")
    cecho("<grey>Uso: <yellow>nidentdb <query><grey> | <yellow>nidentdb where <query><grey> | <yellow>nidentdb char <nome>\n")
    cecho("<grey>     <yellow>nidentdb hold <NomePg><grey> | <yellow>nidentdb hold <oggetto> <NomePg>\n")
    cecho("<grey>     <yellow>nidentdb cedibile <oggetto><grey> | <yellow>nidentdb noncedibile <oggetto>\n")
    cecho("<grey>     <yellow>nidentdb del <oggetto><grey> | <yellow>nidentdb ui<grey> (= nidentui)\n")
    cecho("<grey>     <yellow>nidentdb export <NomePg><grey> | <yellow>nidentdbreload\n")
    cecho("<grey>Give/drop aggiornano solo oggetti <white>cedibili<grey> (auto con PROCAREA-REWARD).\n")
    cecho("<grey>Stesso nome + stesse stats/affects = aggiorna; stats diverse = nuova entry #2/#3…\n")
    return
  end

  if mode == "ui" or mode == "gui" or mode == "window" then
    NebbieDash.cmdIdentUi(rest)
    return
  end

  if mode == "del" or mode == "delete" or mode == "rm" then
    NebbieDash.cmdIdentUi("del " .. (rest or ""))
    return
  end

  if mode == "hold" then
    -- "hold Sirio" (drop pendente) oppure "hold mantello Sirio" (oggetto + PG).
    local objPart, charPart = rest:match("^(.+)%s+(%S+)$")
    if objPart and charPart and objPart:match("%S") then
      NebbieDash.cmdIdentDbHoldExplicit(objPart, charPart)
    else
      NebbieDash.cmdIdentDbHold(rest)
    end
    return
  end

  if mode == "cedibile" then
    NebbieDash.cmdIdentDbSetCedibile(rest, true)
    return
  end
  if mode == "noncedibile" then
    NebbieDash.cmdIdentDbSetCedibile(rest, false)
    return
  end

  if mode == "export" then
    NebbieDash.exportIdentDbCsvForCharacter(rest)
    return
  end

  local results
  local withHolders = false
  if mode == "where" then
    withHolders = true
    results = NebbieDash.searchIdentDb(rest)
  elseif mode == "char" then
    results = NebbieDash.listIdentDbByCharacter(rest)
  else
    results = NebbieDash.searchIdentDb(argStr)
  end

  if not results or #results == 0 then
    cecho("<orange>[NebbieDash] Nessun identify in archivio per <white>" .. argStr .. "\n")
    return
  end
  local limit = 25
  cecho("<green>[NebbieDash] " .. tostring(#results) .. " identify"
    .. (#results > limit and (" (mostro i primi " .. limit .. ")") or "")
    .. ":\n")
  for i, entry in ipairs(results) do
    if i > limit then break end
    for _, lineTxt in ipairs(NebbieDash.formatIdentDbEntry(entry, withHolders or mode == "where")) do
      cecho(lineTxt .. "\n")
    end
  end
end

function NebbieDash.cmdReloadIdentDb()
  NebbieDash.loadIdentDb()
  cecho("<green>[NebbieDash] Ident DB ricaricato: <white>" ..
    tostring(NebbieDash.identDbEntryCount()) ..
    "<green> oggetti (<white>" .. NebbieDash.identDbPath() .. "<green>).\n")
end

-- Mudlet getHTTP/postHTTP espongono il body solo se < ~10k caratteri: il pull
-- e' quindi a pagine (/v1/ident?page=N). Il push manda tutto il DB locale e
-- riceve un riepilogo compatto. Auth: Bearer token nelle preferenze.
-- Comandi: nidentsync | nidentpull | nidentpush | nidentsync status|url|token
-- ---------------------------------------------------------------------------
NebbieDash.IDENT_SYNC_PAGE_SIZE = 5
-- URL sync fissa (solo il token e' richiesto all'utente).
NebbieDash.IDENT_SYNC_DEFAULT_URL = "https://nebbie.wizmorgan.it/nebbie-ident"

function NebbieDash.jsonEncode(value)
  if type(yajl) == "table" and type(yajl.to_string) == "function" then
    local ok, encoded = pcall(yajl.to_string, value)
    if ok and type(encoded) == "string" then return encoded end
  end
  return NebbieDash.jsonEncodePure(value)
end

function NebbieDash.jsonDecode(text)
  if type(text) ~= "string" then return nil end
  if type(yajl) == "table" and type(yajl.to_value) == "function" then
    local ok, decoded = pcall(yajl.to_value, text)
    if ok then return decoded end
  end
  return NebbieDash.jsonDecodePure(text)
end

function NebbieDash.jsonEncodePure(value)
  local t = type(value)
  if value == nil then return "null" end
  if t == "boolean" then return value and "true" or "false" end
  if t == "number" then return tostring(value) end
  if t == "string" then
    local s = value
      :gsub("\\", "\\\\")
      :gsub('"', '\\"')
      :gsub("\n", "\\n")
      :gsub("\r", "\\r")
      :gsub("\t", "\\t")
    return '"' .. s .. '"'
  end
  if t ~= "table" then return "null" end
  local isArray = true
  local n = 0
  for k, _ in pairs(value) do
    n = n + 1
    if type(k) ~= "number" or k < 1 or math.floor(k) ~= k then
      isArray = false
      break
    end
  end
  if isArray then
    for i = 1, n do
      if value[i] == nil then isArray = false break end
    end
  end
  if isArray then
    local parts = {}
    for i = 1, n do
      parts[i] = NebbieDash.jsonEncodePure(value[i])
    end
    return "[" .. table.concat(parts, ",") .. "]"
  end
  local parts = {}
  for k, v in pairs(value) do
    if type(k) == "string" then
      table.insert(parts, NebbieDash.jsonEncodePure(k) .. ":" .. NebbieDash.jsonEncodePure(v))
    end
  end
  table.sort(parts)
  return "{" .. table.concat(parts, ",") .. "}"
end

function NebbieDash.jsonDecodePure(text)
  local i = 1
  local function peek() return text:sub(i, i) end
  local function get()
    local c = text:sub(i, i)
    i = i + 1
    return c
  end
  local function skip()
    while text:sub(i, i):match("%s") do i = i + 1 end
  end
  local parseValue
  local function parseString()
    if get() ~= '"' then return nil end
    local out = {}
    while true do
      local c = get()
      if c == "" then return nil end
      if c == '"' then break end
      if c == "\\" then
        local e = get()
        if e == "n" then table.insert(out, "\n")
        elseif e == "r" then table.insert(out, "\r")
        elseif e == "t" then table.insert(out, "\t")
        elseif e == '"' or e == "\\" or e == "/" then table.insert(out, e)
        elseif e == "u" then
          local hex = text:sub(i, i + 3)
          i = i + 4
          local code = tonumber(hex, 16) or 32
          if code < 128 then table.insert(out, string.char(code))
          else table.insert(out, "?") end
        else
          table.insert(out, e)
        end
      else
        table.insert(out, c)
      end
    end
    return table.concat(out)
  end
  local function parseNumber()
    local s, e = text:find("^-?%d+%.?%d*[eE]?[+-]?%d*", i)
    if not s then return nil end
    local n = tonumber(text:sub(s, e))
    i = e + 1
    return n
  end
  local function parseArray()
    get() -- [
    local arr = {}
    skip()
    if peek() == "]" then get() return arr end
    while true do
      local v = parseValue()
      if v == nil and peek() ~= "n" then return nil end
      table.insert(arr, v)
      skip()
      local c = get()
      if c == "]" then break end
      if c ~= "," then return nil end
      skip()
    end
    return arr
  end
  local function parseObject()
    get() -- {
    local obj = {}
    skip()
    if peek() == "}" then get() return obj end
    while true do
      skip()
      local key = parseString()
      if not key then return nil end
      skip()
      if get() ~= ":" then return nil end
      skip()
      local val = parseValue()
      obj[key] = val
      skip()
      local c = get()
      if c == "}" then break end
      if c ~= "," then return nil end
    end
    return obj
  end
  parseValue = function()
    skip()
    local c = peek()
    if c == '"' then return parseString() end
    if c == "{" then return parseObject() end
    if c == "[" then return parseArray() end
    if c == "t" and text:sub(i, i + 3) == "true" then i = i + 4 return true end
    if c == "f" and text:sub(i, i + 4) == "false" then i = i + 5 return false end
    if c == "n" and text:sub(i, i + 3) == "null" then i = i + 4 return nil end
    if c == "-" or c:match("%d") then return parseNumber() end
    return nil
  end
  local ok, val = pcall(parseValue)
  if not ok then return nil end
  return val
end

function NebbieDash.deepCopyTable(value)
  if type(value) ~= "table" then return value end
  local out = {}
  for k, v in pairs(value) do
    out[k] = NebbieDash.deepCopyTable(v)
  end
  return out
end

function NebbieDash.identEntryLastAt(entry)
  if type(entry) ~= "table" then return 0 end
  return tonumber(entry.lastAt) or 0
end

function NebbieDash.mergeIdentByCharacter(a, b)
  local out = {}
  if type(a) == "table" then
    for who, info in pairs(a) do out[who] = NebbieDash.deepCopyTable(info) end
  end
  if type(b) == "table" then
    for who, info in pairs(b) do
      local cur = out[who]
      if type(cur) ~= "table" then
        out[who] = NebbieDash.deepCopyTable(info)
      elseif type(info) == "table" then
        if (tonumber(info.at) or 0) >= (tonumber(cur.at) or 0) then
          out[who] = NebbieDash.deepCopyTable(info)
        end
      end
    end
  end
  return out
end

-- Merge una entry remota nella locale. Ritorna "inserted"|"updated"|"unchanged".
function NebbieDash.mergeIdentEntryLocal(existing, incoming)
  if type(existing) ~= "table" then
    return NebbieDash.deepCopyTable(incoming), "inserted"
  end
  if type(incoming) ~= "table" then
    return existing, "unchanged"
  end
  local atEx = NebbieDash.identEntryLastAt(existing)
  local atIn = NebbieDash.identEntryLastAt(incoming)
  if atIn > atEx then
    local merged = NebbieDash.deepCopyTable(incoming)
    merged.byCharacter = NebbieDash.mergeIdentByCharacter(existing.byCharacter, incoming.byCharacter)
    return merged, "updated"
  end
  local merged = NebbieDash.deepCopyTable(existing)
  local before = NebbieDash.jsonEncodePure(existing.byCharacter or {})
  merged.byCharacter = NebbieDash.mergeIdentByCharacter(existing.byCharacter, incoming.byCharacter)
  local after = NebbieDash.jsonEncodePure(merged.byCharacter or {})
  if atIn < atEx then
    return merged, (before ~= after) and "updated" or "unchanged"
  end
  return merged, (before ~= after) and "updated" or "unchanged"
end

function NebbieDash.mergeIdentDbFromRemoteEntries(remoteEntries)
  NebbieDash.identDb = NebbieDash.identDb or { entries = {} }
  NebbieDash.identDb.entries = NebbieDash.identDb.entries or {}
  local inserted, updated, unchanged = 0, 0, 0
  if type(remoteEntries) ~= "table" then
    return inserted, updated, unchanged
  end
  for key, remote in pairs(remoteEntries) do
    if type(key) == "string" and key ~= "" and type(remote) == "table" then
      local existing = NebbieDash.identDb.entries[key]
      local merged, status = NebbieDash.mergeIdentEntryLocal(existing, remote)
      if type(merged) == "table" then
        merged.key = merged.key or key
        NebbieDash.identDb.entries[key] = merged
      end
      if status == "inserted" then inserted = inserted + 1
      elseif status == "updated" then updated = updated + 1
      else unchanged = unchanged + 1 end
    end
  end
  NebbieDash.purgeIdentEntriesFromExcludedChars()
  return inserted, updated, unchanged
end

function NebbieDash.identSyncConfigured()
  local url = NebbieDash.prefs and NebbieDash.prefs.ident_sync_url or ""
  local token = NebbieDash.prefs and NebbieDash.prefs.ident_sync_token or ""
  url = (url or ""):match("^%s*(.-)%s*$") or ""
  token = (token or ""):match("^%s*(.-)%s*$") or ""
  if url == "" or token == "" then return false, url, token end
  if not url:match("^https?://") then return false, url, token end
  url = url:gsub("/+$", "")
  return true, url, token
end

function NebbieDash.identSyncHeaders()
  local ok, _, token = NebbieDash.identSyncConfigured()
  if not ok then return nil end
  return {
    ["Authorization"] = "Bearer " .. token,
    ["X-Nebbie-Token"] = token,
    ["Accept"] = "application/json",
    ["Content-Type"] = "application/json",
  }
end

function NebbieDash.identSyncMaskUrl(url)
  return (url or ""):gsub("://([^/@]+)@", "://***@")
end

function NebbieDash.identSyncBusy()
  return NebbieDash._identSync and NebbieDash._identSync.active and true or false
end

function NebbieDash.identSyncAbort(msg)
  if NebbieDash._identSync then NebbieDash._identSync.active = false end
  if msg and msg ~= "" then
    cecho("<orange>[NebbieDash] Ident sync: " .. msg .. "\n")
  end
end

function NebbieDash.ensureIdentSyncHttpHandlers()
  if NebbieDash._identSyncHttpHandlers then return end
  if type(registerAnonymousEventHandler) ~= "function" then return end
  registerAnonymousEventHandler("sysGetHttpDone", "NebbieDash.onIdentSyncGetDone")
  registerAnonymousEventHandler("sysGetHttpError", "NebbieDash.onIdentSyncGetError")
  registerAnonymousEventHandler("sysPostHttpDone", "NebbieDash.onIdentSyncPostDone")
  registerAnonymousEventHandler("sysPostHttpError", "NebbieDash.onIdentSyncPostError")
  NebbieDash._identSyncHttpHandlers = true
end

function NebbieDash.identSyncIsOurUrl(url)
  local st = NebbieDash._identSync
  if not st or not st.base then return false end
  url = tostring(url or "")
  return url:find(st.base, 1, true) ~= nil
end

function NebbieDash.startIdentSyncPull(mode)
  local okCfg, base, _token = NebbieDash.identSyncConfigured()
  if not okCfg then
    cecho("<orange>[NebbieDash] Configura ident_sync_url e ident_sync_token "
      .. "(preferenze o nidentsync url|token).\n")
    return
  end
  if type(getHTTP) ~= "function" then
    cecho("<orange>[NebbieDash] getHTTP non disponibile in questa Mudlet — aggiorna Mudlet.\n")
    return
  end
  if NebbieDash.identSyncBusy() then
    cecho("<orange>[NebbieDash] Ident sync gia' in corso.\n")
    return
  end
  NebbieDash.ensureIdentSyncHttpHandlers()
  NebbieDash._identSync = {
    active = true,
    mode = mode or "sync", -- sync|pull|push
    base = base,
    page = 1,
    pages = nil,
    pullInserted = 0,
    pullUpdated = 0,
    pullUnchanged = 0,
  }
  cecho("<grey>[NebbieDash] Ident sync: pull da <white>" ..
    NebbieDash.identSyncMaskUrl(base) .. "<grey> ...\n")
  NebbieDash.identSyncRequestPage(1)
end

function NebbieDash.identSyncRequestPage(page)
  local st = NebbieDash._identSync
  if not st or not st.active then return end
  local url = string.format(
    "%s/v1/ident?page=%d&page_size=%d",
    st.base, page, NebbieDash.IDENT_SYNC_PAGE_SIZE or 5)
  st.expectGetUrl = url
  st.page = page
  local headers = NebbieDash.identSyncHeaders()
  local ok, err = pcall(getHTTP, url, headers)
  if not ok then
    NebbieDash.identSyncAbort("getHTTP fallita: " .. tostring(err))
  end
end

function NebbieDash.onIdentSyncGetDone(_, url, body)
  if not NebbieDash.identSyncIsOurUrl(url) then return end
  local st = NebbieDash._identSync
  if not st or not st.active then return end
  if st.expectGetUrl and tostring(url) ~= tostring(st.expectGetUrl) then return end
  local data = NebbieDash.jsonDecode(body or "")
  if type(data) ~= "table" or data.ok ~= true then
    NebbieDash.identSyncAbort("risposta pull non valida")
    return
  end
  local ins, upd, unc = NebbieDash.mergeIdentDbFromRemoteEntries(data.entries or {})
  st.pullInserted = (st.pullInserted or 0) + ins
  st.pullUpdated = (st.pullUpdated or 0) + upd
  st.pullUnchanged = (st.pullUnchanged or 0) + unc
  st.pages = tonumber(data.pages) or st.page
  local page = tonumber(data.page) or st.page
  if page < (st.pages or page) then
    NebbieDash.identSyncRequestPage(page + 1)
    return
  end
  NebbieDash.scheduleIdentDbSave()
  cecho(string.format(
    "<green>[NebbieDash] Ident pull ok: +%d nuovi, %d aggiornati, %d invariati (pagine %d).\n",
    st.pullInserted or 0, st.pullUpdated or 0, st.pullUnchanged or 0, st.pages or 1))
  if st.mode == "pull" then
    st.active = false
    return
  end
  NebbieDash.identSyncStartPush()
end

function NebbieDash.onIdentSyncGetError(_, err, url)
  if url and not NebbieDash.identSyncIsOurUrl(url) then return end
  if not (NebbieDash._identSync and NebbieDash._identSync.active) then return end
  NebbieDash.identSyncAbort("errore GET: " .. tostring(err))
end

function NebbieDash.identSyncStartPush()
  local st = NebbieDash._identSync
  if not st then return end
  if type(postHTTP) ~= "function" then
    NebbieDash.identSyncAbort("postHTTP non disponibile — pull fatto, push saltato")
    return
  end
  local okCfg, base = NebbieDash.identSyncConfigured()
  if not okCfg then
    NebbieDash.identSyncAbort("config sync assente")
    return
  end
  st.base = base
  st.active = true
  local url = base .. "/v1/ident/merge"
  st.expectPostUrl = url
  NebbieDash.identDb = NebbieDash.identDb or { entries = {} }
  local payload = {
    entries = NebbieDash.copyIdentEntriesForSync(),
  }
  local body = NebbieDash.jsonEncode(payload)
  if type(body) ~= "string" or body == "" then
    NebbieDash.identSyncAbort("serializzazione JSON fallita")
    return
  end
  cecho("<grey>[NebbieDash] Ident sync: push (" ..
    tostring(NebbieDash.identDbEntryCount()) .. " oggetti)...\n")
  local headers = NebbieDash.identSyncHeaders()
  local ok, err = pcall(postHTTP, body, url, headers)
  if not ok then
    NebbieDash.identSyncAbort("postHTTP fallita: " .. tostring(err))
  end
end

function NebbieDash.onIdentSyncPostDone(_, url, body)
  if not NebbieDash.identSyncIsOurUrl(url) then return end
  local st = NebbieDash._identSync
  if not st or not st.active then return end
  if st.expectPostUrl and tostring(url) ~= tostring(st.expectPostUrl) then return end
  local data = NebbieDash.jsonDecode(body or "")
  st.active = false
  if type(data) ~= "table" or data.ok ~= true then
    cecho("<orange>[NebbieDash] Ident push: risposta non valida.\n")
    return
  end
  cecho(string.format(
    "<green>[NebbieDash] Ident push ok: +%d / ~%d / =%d — totale hub %d.\n",
    tonumber(data.inserted) or 0,
    tonumber(data.updated) or 0,
    tonumber(data.unchanged) or 0,
    tonumber(data.total) or 0))
  NebbieDash.prefs = NebbieDash.prefs or {}
  NebbieDash.prefs.ident_sync_last_ok = os.time()
  -- non riscriviamo il token in chiaro oltre al file preferenze gia' esistente
end

function NebbieDash.onIdentSyncPostError(_, err, url)
  if url and not NebbieDash.identSyncIsOurUrl(url) then return end
  if not (NebbieDash._identSync and NebbieDash._identSync.active) then return end
  NebbieDash.identSyncAbort("errore POST: " .. tostring(err))
end

function NebbieDash.cmdIdentSync(argStr)
  argStr = (argStr or ""):match("^%s*(.-)%s*$") or ""
  local mode, rest = argStr:match("^(%S+)%s*(.-)%s*$")
  mode = (mode or ""):lower()
  rest = rest or ""
  if mode == "" or mode == "sync" or mode == "full" then
    NebbieDash.startIdentSyncPull("sync")
    return
  end
  if mode == "pull" then
    NebbieDash.startIdentSyncPull("pull")
    return
  end
  if mode == "push" then
    if NebbieDash.identSyncBusy() then
      cecho("<orange>[NebbieDash] Ident sync gia' in corso.\n")
      return
    end
    local okCfg = NebbieDash.identSyncConfigured()
    if not okCfg then
      cecho("<orange>[NebbieDash] Configura ident_sync_url e ident_sync_token.\n")
      return
    end
    NebbieDash.ensureIdentSyncHttpHandlers()
    local ok, base = NebbieDash.identSyncConfigured()
    NebbieDash._identSync = { active = true, mode = "push", base = base }
    NebbieDash.identSyncStartPush()
    return
  end
  if mode == "status" or mode == "info" then
    local ok, url = NebbieDash.identSyncConfigured()
    local showUrl = url
    if not showUrl or showUrl == "" then
      showUrl = (NebbieDash.prefs and NebbieDash.prefs.ident_sync_url)
        or NebbieDash.IDENT_SYNC_DEFAULT_URL
        or "https://nebbie.wizmorgan.it/nebbie-ident"
    end
    cecho("<green>[NebbieDash] Ident sync URL: <white>" ..
      NebbieDash.identSyncMaskUrl(showUrl) ..
      (ok and "" or " <grey>(token mancante)") .. "\n")
    cecho("<grey>Token: <white>" ..
      ((NebbieDash.prefs and NebbieDash.prefs.ident_sync_token or "") ~= "" and "impostato" or "mancante") ..
      "<grey> — on_boot: <white>" ..
      ((NebbieDash.prefs and NebbieDash.prefs.ident_sync_on_boot) and "on" or "off") ..
      "<grey> — skip_prompt: <white>" ..
      ((NebbieDash.prefs and NebbieDash.prefs.ident_sync_skip_prompt) and "on" or "off") .. "\n")
    if NebbieDash.identSyncBusy() then
      cecho("<yellow>Stato: sync in corso.\n")
    end
    return
  end
  if mode == "url" then
    if rest == "" then
      cecho("<orange>[NebbieDash] Uso: nidentsync url <https://host[/prefisso]>\n")
      return
    end
    rest = rest:gsub("/+$", "")
    if not rest:match("^https?://") then
      cecho("<orange>[NebbieDash] URL deve iniziare con http:// o https://\n")
      return
    end
    NebbieDash.prefs = NebbieDash.prefs or {}
    NebbieDash.prefs.ident_sync_url = rest
    NebbieDash.savePreferencesFile()
    cecho("<green>[NebbieDash] ident_sync_url salvato: <white>" ..
      NebbieDash.identSyncMaskUrl(rest) .. "\n")
    return
  end
  if mode == "token" then
    if rest == "" then
      NebbieDash.promptIdentSyncTokenSetup(true)
      return
    end
    NebbieDash.applyIdentSyncToken(rest)
    return
  end
  if mode == "skip" or mode == "later" or mode == "dopo" then
    NebbieDash.prefs = NebbieDash.prefs or {}
    NebbieDash.prefs.ident_sync_skip_prompt = true
    NebbieDash.savePreferencesFile()
    cecho("<grey>[NebbieDash] Ok: non ripropongo il setup sync all'avvio. "
      .. "Quando vuoi: <yellow>nidentsync token <segreto>\n")
    return
  end
  if mode == "setup" or mode == "prompt" then
    NebbieDash.prefs = NebbieDash.prefs or {}
    NebbieDash.prefs.ident_sync_skip_prompt = false
    NebbieDash.promptIdentSyncTokenSetup(true)
    return
  end
  if mode == "onboot" or mode == "boot" then
    local v = rest:lower()
    if v ~= "on" and v ~= "off" then
      cecho("<orange>[NebbieDash] Uso: nidentsync onboot <on|off>\n")
      return
    end
    NebbieDash.prefs = NebbieDash.prefs or {}
    NebbieDash.prefs.ident_sync_on_boot = (v == "on")
    NebbieDash.savePreferencesFile()
    cecho("<green>[NebbieDash] ident_sync_on_boot = " .. v .. "\n")
    return
  end
  cecho("<orange>[NebbieDash] Uso: nidentsync [sync|pull|push|status|token …|skip|setup|onboot on|off]\n")
end

function NebbieDash.cmdIdentPull()
  NebbieDash.cmdIdentSync("pull")
end

function NebbieDash.cmdIdentPush()
  NebbieDash.cmdIdentSync("push")
end

-- ---------------------------------------------------------------------------
-- Sync file di configurazione ndashboard (stesso hub/token degli ident).
-- Merge **additivo**: aggiunge chiavi/righe mancanti, non sovrascrive valori
-- gia' presenti (ne' in locale ne' sull'hub).
-- Comandi: ncfgsync | ncfgpull | ncfgpush | ncfgsync status|list
-- ---------------------------------------------------------------------------
NebbieDash.CFG_SYNC_PAGE_SIZE = 40

-- Catalogo file syncabili. kind:
--   kv_eq     → "key = value" (shortcuts, sounds-like)
--   kv_colon  → "Name: rest" (hunger, item-keywords)
--   lines     → una riga = un entry (speedwalks, cast-spells)
--   dig_loot  → "keep|exclude|drop keyword"
--   prefs     → preferenze whitelist (mai token)
NebbieDash.CFG_SYNC_FILES = {
  {
    name = "nebbie-spell-shortcuts.txt",
    kind = "kv_eq",
    reload = function()
      if type(NebbieDash.loadSpellCastConfig) == "function" then
        NebbieDash.loadSpellCastConfig()
      end
      -- Dopo il pull le chiavi in memoria non bastano: rimontare i tempAlias.
      if type(NebbieDash.installSpellShortcutTriggers) == "function" then  -- pragma: allowlist secret
        NebbieDash.installSpellShortcutTriggers()  -- pragma: allowlist secret
      end
    end,
  },
  {
    name = "nebbie-cast-spells.txt",
    kind = "lines",
    reload = function()
      if type(NebbieDash.loadSpellCastConfig) == "function" then
        NebbieDash.loadSpellCastConfig()
      end
      if type(NebbieDash.installSpellShortcutTriggers) == "function" then  -- pragma: allowlist secret
        NebbieDash.installSpellShortcutTriggers()  -- pragma: allowlist secret
      end
    end,
  },
  {
    name = "nebbie-speedwalks.txt",
    kind = "lines",
    reload = function()
      if type(NebbieDash.loadSpeedwalks) == "function" then
        NebbieDash.loadSpeedwalks()
      end
      if NebbieDash._swUiVisible and type(NebbieDash.showSwUiWindow) == "function" then
        pcall(NebbieDash.showSwUiWindow)
      end
    end,
  },
  {
    name = "nebbie-hunger-macros.txt",
    kind = "kv_colon",
    reload = function()
      if type(NebbieDash.loadHungerMacros) == "function" then
        NebbieDash.loadHungerMacros()
      end
    end,
  },
  {
    name = "nebbie-item-keywords.txt",
    kind = "kv_colon",
    reload = function()
      if type(NebbieDash.loadItemKeywords) == "function" then
        NebbieDash.loadItemKeywords()
      end
    end,
  },
  {
    name = "nebbie-dig-loot.txt",
    kind = "dig_loot",
    reload = function()
      if type(NebbieDash.loadDigLootRules) == "function" then
        NebbieDash.loadDigLootRules()
      end
    end,
  },
  {
    name = "nebbie-dash-preferences.txt",
    kind = "prefs",
    reload = function()
      if type(NebbieDash.loadPreferences) == "function" then
        NebbieDash.loadPreferences()
      end
    end,
  },
  {
    name = "nebbie-batch-commands.txt",
    kind = "lines",
  },
  {
    name = "nebbie-ident-batch-commands.txt",
    kind = "lines",
  },
  {
    name = "nebbie-batch-items.csv",
    kind = "lines",
  },
}

NebbieDash.CFG_SYNC_PREFS_KEYS = {
  dig_tool = true,
  dig_combat = true,
  dig_retry_sec = true,
  text_highlights = true,
  chat_window = true,
  gold_alert = true,
  weapon_swap_delay = true,
  sanity_neq_on_login = true,
  sidebar_mode = true,
  ident_exclude_chars = true,
  ident_sync_on_boot = true,
  auto_install_convert_to_userwindow = true,
}

function NebbieDash.cfgSyncSpecByName(name)
  for _, spec in ipairs(NebbieDash.CFG_SYNC_FILES or {}) do
    if spec.name == name then return spec end
  end
  return nil
end

function NebbieDash.cfgSyncReadDataLines(path)
  local lines = {}
  local f = io.open(path, "r")
  if not f then return lines end
  for raw in f:lines() do
    table.insert(lines, raw)
  end
  f:close()
  return lines
end

function NebbieDash.cfgSyncExportEntries(spec)
  local path = NebbieDash.configPath(spec.name)
  local entries = {}
  local lines = NebbieDash.cfgSyncReadDataLines(path)
  if spec.kind == "kv_eq" then
    for _, raw in ipairs(lines) do
      local line2 = raw:match("^%s*(.-)%s*$") or ""
      if line2 ~= "" and line2:sub(1, 1) ~= "#" then
        -- parseSpellShortcutLine toglie il '!' dal body: va rimesso in export
        -- altrimenti i grezzi (via = !pray …) partono come spell cast.
        local key, val, isRaw = NebbieDash.parseSpellShortcutLine(line2)  -- pragma: allowlist secret
        if key and val and key ~= "" then
          local lk = key:lower()
          if not entries[lk] then
            local rhs = isRaw and ("!" .. val) or val  -- pragma: allowlist secret
            entries[lk] = key .. " = " .. rhs
          end
        end
      end
    end
  elseif spec.kind == "kv_colon" then
    for _, raw in ipairs(lines) do
      local line2 = raw:match("^%s*(.-)%s*$") or ""
      if line2 ~= "" and line2:sub(1, 1) ~= "#" then
        local name, rest = line2:match("^([^:]+):%s*(.+)$")
        if name and rest then
          name = name:match("^%s*(.-)%s*$")
          rest = rest:match("^%s*(.-)%s*$")
          local lk = name:lower()
          if lk ~= "" and not entries[lk] then
            entries[lk] = name .. ": " .. rest
          end
        end
      end
    end
  elseif spec.kind == "dig_loot" then
    for _, raw in ipairs(lines) do
      local kind, kw = NebbieDash.parseDigLootLine(raw)
      if kind and kw then
        local key = kind .. "|" .. kw:lower()
        if not entries[key] then
          entries[key] = kind .. " " .. kw
        end
      end
    end
  elseif spec.kind == "prefs" then
    for _, raw in ipairs(lines) do
      local line2 = raw:match("^%s*(.-)%s*$") or ""
      if line2 ~= "" and line2:sub(1, 1) ~= "#" then
        local k, v = line2:match("^([%w_]+)%s*=%s*(.-)%s*$")
        if k and NebbieDash.CFG_SYNC_PREFS_KEYS[k] then
          entries[k] = k .. " = " .. tostring(v)
        end
      end
    end
  else -- lines
    for _, raw in ipairs(lines) do
      local line2 = raw:match("^%s*(.-)%s*$") or ""
      if line2 ~= "" and line2:sub(1, 1) ~= "#" then
        local key = line2:lower()
        if not entries[key] then
          entries[key] = line2
        end
      end
    end
  end
  return entries
end

function NebbieDash.cfgSyncLocalKeys(spec)
  local keys = {}
  for k, _ in pairs(NebbieDash.cfgSyncExportEntries(spec)) do
    keys[k] = true
  end
  return keys
end

-- Aggiunge in coda al file solo le righe le cui chiavi non esistono gia'.
function NebbieDash.cfgSyncAppendMissing(spec, remoteEntries)
  if type(remoteEntries) ~= "table" then return 0 end
  local path = NebbieDash.configPath(spec.name)
  NebbieDash.ensureConfigDir()
  local existing = NebbieDash.cfgSyncLocalKeys(spec)
  local toAdd = {}
  for key, line in pairs(remoteEntries) do
    if type(key) == "string" and key ~= "" and type(line) == "string" and line ~= "" then
      if not existing[key] then
        table.insert(toAdd, { key = key, line = line })
      end
    end
  end
  table.sort(toAdd, function(a, b) return a.key < b.key end)
  if #toAdd == 0 then return 0 end
  -- Assicura file esistente (scheletro default se manca).
  if spec.name == "nebbie-dig-loot.txt" and type(NebbieDash.ensureDigLootFile) == "function" then
    NebbieDash.ensureDigLootFile()
  elseif spec.name == "nebbie-spell-shortcuts.txt" then
    NebbieDash.ensureSpellShortcutsFile()
  elseif spec.name == "nebbie-cast-spells.txt" then
    NebbieDash.ensureCastSpellsFile()
  elseif spec.name == "nebbie-speedwalks.txt" and type(NebbieDash.ensureSpeedwalkFile) == "function" then
    NebbieDash.ensureSpeedwalkFile()
  elseif spec.name == "nebbie-hunger-macros.txt" then
    NebbieDash.ensureHungerMacrosFile()
  elseif spec.name == "nebbie-item-keywords.txt" then
    NebbieDash.ensureItemKeywordsFile()
  elseif spec.name == "nebbie-dash-preferences.txt" then
    NebbieDash.ensurePreferencesFile()
  end
  local f = io.open(path, "a")
  if not f then return 0 end
  f:write("\n# --- sync hub " .. os.date("%Y-%m-%d %H:%M") .. " ---\n")
  for _, row in ipairs(toAdd) do
    f:write(row.line .. "\n")
    existing[row.key] = true
  end
  f:close()
  return #toAdd
end

function NebbieDash.cfgSyncBusy()
  return NebbieDash._cfgSync and NebbieDash._cfgSync.active and true or false
end

function NebbieDash.cfgSyncAbort(msg)
  if NebbieDash._cfgSync then NebbieDash._cfgSync.active = false end
  if msg and msg ~= "" then
    cecho("<orange>[NebbieDash] Config sync: " .. msg .. "\n")
  end
end

function NebbieDash.ensureCfgSyncHttpHandlers()
  if NebbieDash._cfgSyncHttpHandlers then return end
  if type(registerAnonymousEventHandler) ~= "function" then return end
  registerAnonymousEventHandler("sysGetHttpDone", "NebbieDash.onCfgSyncGetDone")
  registerAnonymousEventHandler("sysGetHttpError", "NebbieDash.onCfgSyncGetError")
  registerAnonymousEventHandler("sysPostHttpDone", "NebbieDash.onCfgSyncPostDone")
  registerAnonymousEventHandler("sysPostHttpError", "NebbieDash.onCfgSyncPostError")
  NebbieDash._cfgSyncHttpHandlers = true
end

function NebbieDash.cfgSyncIsOurUrl(url)
  local st = NebbieDash._cfgSync
  if not st or not st.base then return false end
  url = tostring(url or "")
  return url:find(st.base, 1, true) ~= nil and url:find("/v1/config", 1, true) ~= nil
end

function NebbieDash.startCfgSyncPull(mode)
  local okCfg, base = NebbieDash.identSyncConfigured()
  if not okCfg then
    cecho("<orange>[NebbieDash] Config sync: serve lo stesso token di nidentsync "
      .. "(nidentsync token <segreto>).\n")
    return
  end
  if type(getHTTP) ~= "function" then
    cecho("<orange>[NebbieDash] getHTTP non disponibile — aggiorna Mudlet.\n")
    return
  end
  if NebbieDash.cfgSyncBusy() then
    cecho("<orange>[NebbieDash] Config sync gia' in corso.\n")
    return
  end
  if NebbieDash.identSyncBusy() then
    cecho("<orange>[NebbieDash] Ident sync in corso — riprova dopo.\n")
    return
  end
  NebbieDash.ensureCfgSyncHttpHandlers()
  local queue = {}
  for _, spec in ipairs(NebbieDash.CFG_SYNC_FILES or {}) do
    table.insert(queue, spec.name)
  end
  NebbieDash._cfgSync = {
    active = true,
    mode = mode or "sync",
    base = base,
    fileQueue = queue,
    fileIndex = 0,
    page = 1,
    pullInserted = 0,
    filesTouched = 0,
  }
  cecho("<grey>[NebbieDash] Config sync: pull da <white>" ..
    NebbieDash.identSyncMaskUrl(base) .. "<grey> ...\n")
  NebbieDash.cfgSyncPullNextFile()
end

function NebbieDash.cfgSyncPullNextFile()
  local st = NebbieDash._cfgSync
  if not st or not st.active then return end
  st.fileIndex = (st.fileIndex or 0) + 1
  local name = st.fileQueue and st.fileQueue[st.fileIndex]
  if not name then
    cecho(string.format(
      "<green>[NebbieDash] Config pull ok: +%d righe/chiavi nuove (%d file toccati).\n",
      st.pullInserted or 0, st.filesTouched or 0))
    if st.mode == "pull" then
      st.active = false
      return
    end
    NebbieDash.cfgSyncStartPush()
    return
  end
  st.currentFile = name
  st.page = 1
  st.fileInserted = 0
  NebbieDash.cfgSyncRequestPage(name, 1)
end

function NebbieDash.cfgSyncRequestPage(fileName, page)
  local st = NebbieDash._cfgSync
  if not st or not st.active then return end
  local url = string.format(
    "%s/v1/config?file=%s&page=%d&page_size=%d",
    st.base,
    tostring(fileName):gsub("([^%w%-_%.~])", function(c)
      return string.format("%%%02X", string.byte(c))
    end),
    page,
    NebbieDash.CFG_SYNC_PAGE_SIZE or 40)
  st.expectGetUrl = url
  st.page = page
  local headers = NebbieDash.identSyncHeaders()
  local ok, err = pcall(getHTTP, url, headers)
  if not ok then
    NebbieDash.cfgSyncAbort("getHTTP fallita: " .. tostring(err))
  end
end

function NebbieDash.onCfgSyncGetDone(_, url, body)
  if not NebbieDash.cfgSyncIsOurUrl(url) then return end
  local st = NebbieDash._cfgSync
  if not st or not st.active then return end
  if st.expectGetUrl and tostring(url) ~= tostring(st.expectGetUrl) then return end
  local data = NebbieDash.jsonDecode(body or "")
  if type(data) ~= "table" or data.ok ~= true then
    NebbieDash.cfgSyncAbort("risposta pull non valida (" .. tostring(st.currentFile) .. ")")
    return
  end
  local spec = NebbieDash.cfgSyncSpecByName(st.currentFile)
  local n = 0
  if spec then
    n = NebbieDash.cfgSyncAppendMissing(spec, data.entries or {})
    if n > 0 then
      st.pullInserted = (st.pullInserted or 0) + n
      st.fileInserted = (st.fileInserted or 0) + n
      if type(spec.reload) == "function" then
        pcall(spec.reload)
      end
    end
  end
  local page = tonumber(data.page) or st.page or 1
  local pages = tonumber(data.pages) or page
  if page < pages then
    NebbieDash.cfgSyncRequestPage(st.currentFile, page + 1)
    return
  end
  if (st.fileInserted or 0) > 0 then
    st.filesTouched = (st.filesTouched or 0) + 1
    cecho("<grey>[NebbieDash] Config: <white>" .. tostring(st.currentFile) ..
      "<grey> +" .. tostring(st.fileInserted) .. "\n")
  end
  NebbieDash.cfgSyncPullNextFile()
end

function NebbieDash.onCfgSyncGetError(_, err, url)
  if url and not NebbieDash.cfgSyncIsOurUrl(url) then return end
  if not (NebbieDash._cfgSync and NebbieDash._cfgSync.active) then return end
  NebbieDash.cfgSyncAbort("errore GET: " .. tostring(err))
end

function NebbieDash.cfgSyncStartPush()
  local st = NebbieDash._cfgSync
  if not st then return end
  if type(postHTTP) ~= "function" then
    NebbieDash.cfgSyncAbort("postHTTP non disponibile — pull fatto, push saltato")
    return
  end
  local okCfg, base = NebbieDash.identSyncConfigured()
  if not okCfg then
    NebbieDash.cfgSyncAbort("config sync assente")
    return
  end
  st.base = base
  st.active = true
  local files = {}
  local total = 0
  for _, spec in ipairs(NebbieDash.CFG_SYNC_FILES or {}) do
    local entries = NebbieDash.cfgSyncExportEntries(spec)
    local count = 0
    for _ in pairs(entries) do count = count + 1 end
    if count > 0 then
      files[spec.name] = { entries = entries }
      total = total + count
    end
  end
  local url = base .. "/v1/config/merge"
  st.expectPostUrl = url
  local body = NebbieDash.jsonEncode({ files = files })
  if type(body) ~= "string" or body == "" then
    NebbieDash.cfgSyncAbort("serializzazione JSON fallita")
    return
  end
  cecho("<grey>[NebbieDash] Config sync: push (" .. tostring(total) .. " chiavi)...\n")
  local headers = NebbieDash.identSyncHeaders()
  local ok, err = pcall(postHTTP, body, url, headers)
  if not ok then
    NebbieDash.cfgSyncAbort("postHTTP fallita: " .. tostring(err))
  end
end

function NebbieDash.onCfgSyncPostDone(_, url, body)
  if not NebbieDash.cfgSyncIsOurUrl(url) then return end
  local st = NebbieDash._cfgSync
  if not st or not st.active then return end
  if st.expectPostUrl and tostring(url) ~= tostring(st.expectPostUrl) then return end
  local data = NebbieDash.jsonDecode(body or "")
  st.active = false
  if type(data) ~= "table" or data.ok ~= true then
    cecho("<orange>[NebbieDash] Config push: risposta non valida.\n")
    return
  end
  cecho(string.format(
    "<green>[NebbieDash] Config push ok: +%d nuove / =%d gia' presenti (hub file=%d).\n",
    tonumber(data.inserted) or 0,
    tonumber(data.unchanged) or 0,
    tonumber(data.files) or 0))
end

function NebbieDash.onCfgSyncPostError(_, err, url)
  if url and not NebbieDash.cfgSyncIsOurUrl(url) then return end
  if not (NebbieDash._cfgSync and NebbieDash._cfgSync.active) then return end
  NebbieDash.cfgSyncAbort("errore POST: " .. tostring(err))
end

function NebbieDash.cmdCfgSync(argStr)
  argStr = (argStr or ""):match("^%s*(.-)%s*$") or ""
  local mode, rest = argStr:match("^(%S+)%s*(.-)%s*$")
  mode = (mode or ""):lower()
  rest = rest or ""
  if mode == "" or mode == "sync" or mode == "full" then
    NebbieDash.startCfgSyncPull("sync")
    return
  end
  if mode == "pull" then
    NebbieDash.startCfgSyncPull("pull")
    return
  end
  if mode == "push" then
    if NebbieDash.cfgSyncBusy() or NebbieDash.identSyncBusy() then
      cecho("<orange>[NebbieDash] Sync gia' in corso.\n")
      return
    end
    if not NebbieDash.identSyncConfigured() then
      cecho("<orange>[NebbieDash] Configura nidentsync token prima.\n")
      return
    end
    NebbieDash.ensureCfgSyncHttpHandlers()
    local ok, base = NebbieDash.identSyncConfigured()
    NebbieDash._cfgSync = { active = true, mode = "push", base = base }
    NebbieDash.cfgSyncStartPush()
    return
  end
  if mode == "list" or mode == "files" then
    cecho("<cyan>[NebbieDash] File config syncabili (merge additivo):\n")
    for _, spec in ipairs(NebbieDash.CFG_SYNC_FILES or {}) do
      local n = 0
      for _ in pairs(NebbieDash.cfgSyncExportEntries(spec)) do n = n + 1 end
      cecho("<yellow>  " .. spec.name .. "<grey>  kind=" .. tostring(spec.kind) ..
        "  locali=" .. tostring(n) .. "\n")
    end
    cecho("<grey>Esclusi: sounds (path macchina), chars/ui cache, ident/know DB "
      .. "(hanno sync dedicati).\n")
    return
  end
  if mode == "status" or mode == "info" or mode == "help" or mode == "?" then
    local ok, url = NebbieDash.identSyncConfigured()
    cecho("<green>[NebbieDash] Config sync usa lo stesso hub/token di nidentsync.\n")
    cecho("<grey>URL: <white>" .. NebbieDash.identSyncMaskUrl(
      url ~= "" and url or (NebbieDash.IDENT_SYNC_DEFAULT_URL or "")) ..
      (ok and "" or " <orange>(token mancante)") .. "\n")
    cecho("<grey>Comandi: <yellow>ncfgsync<grey> | <yellow>ncfgpull<grey> | <yellow>ncfgpush<grey> | <yellow>ncfgsync list\n")
    cecho("<grey>Merge: aggiunge solo righe/chiavi mancanti, non sovrascrive.\n")
    return
  end
  cecho("<orange>[NebbieDash] Uso: ncfgsync [sync|pull|push|list|status]\n")
end

function NebbieDash.cmdCfgPull()
  NebbieDash.cmdCfgSync("pull")
end

function NebbieDash.cmdCfgPush()
  NebbieDash.cmdCfgSync("push")
end

function NebbieDash.applyIdentSyncToken(token)
  token = (token or ""):match("^%s*(.-)%s*$") or ""
  if token == "" then
    cecho("<orange>[NebbieDash] Token vuoto.\n")
    return false
  end
  if token:lower() == "skip" or token:lower() == "dopo" or token:lower() == "later" then
    NebbieDash.cmdIdentSync("skip")
    return false
  end
  NebbieDash.prefs = NebbieDash.prefs or {}
  local defaultUrl = NebbieDash.IDENT_SYNC_DEFAULT_URL
    or "https://nebbie.wizmorgan.it/nebbie-ident"
  if not NebbieDash.prefs.ident_sync_url or NebbieDash.prefs.ident_sync_url == "" then
    NebbieDash.prefs.ident_sync_url = defaultUrl
  end
  NebbieDash.prefs.ident_sync_token = token
  NebbieDash.prefs.ident_sync_skip_prompt = true
  NebbieDash.savePreferencesFile()
  cecho("<green>[NebbieDash] Token sync salvato. URL: <white>"
    .. NebbieDash.identSyncMaskUrl(NebbieDash.prefs.ident_sync_url) .. "\n")
  cecho("<grey>Avvio sync… (<yellow>nidentsync status<grey> per verificare)\n")
  if type(tempTimer) == "function" then
    tempTimer(0.4, function()
      if not NebbieDash.identSyncBusy() then
        NebbieDash.startIdentSyncPull("sync")
      end
    end)
  else
    NebbieDash.startIdentSyncPull("sync")
  end
  return true
end

-- Prompt all'avvio / su richiesta: chiede SOLO il token (URL fissa).
function NebbieDash.promptIdentSyncTokenSetup(force)
  local ok = NebbieDash.identSyncConfigured()
  if ok and not force then return end
  -- Durante npackageupdate boot() puo' partire 2–3 volte: un solo prompt.
  if not force then
    local now = os.time()
    if NebbieDash._identSyncPromptAt and (now - NebbieDash._identSyncPromptAt) < 90 then
      return
    end
    NebbieDash._identSyncPromptAt = now
  else
    NebbieDash._identSyncPromptAt = os.time()
  end
  local url = (NebbieDash.prefs and NebbieDash.prefs.ident_sync_url)
    or NebbieDash.IDENT_SYNC_DEFAULT_URL
    or "https://nebbie.wizmorgan.it/nebbie-ident"
  if url == "" then
    url = "https://nebbie.wizmorgan.it/nebbie-ident"
    NebbieDash.prefs = NebbieDash.prefs or {}
    NebbieDash.prefs.ident_sync_url = url
  end
  cecho("\n<yellow>[NebbieDash] Sync identify non configurata (manca il token).\n")
  cecho("<grey>URL (fissa): <white>" .. url .. "\n")
  cecho("<grey>Inserisci il token con:\n")
  cecho("  <yellow>nidentsync token <il-tuo-token>\n")
  if type(cechoLink) == "function" then
    cecho("<grey>Oppure: ")
    cechoLink("<cyan>[più tardi]",
      [[NebbieDash.cmdIdentSync("skip")]],
      "Non chiedere più all'avvio; potrai configurare dopo", true)
    cecho("  ")
    cechoLink("<cyan>[ripeti istruzioni]",
      [[NebbieDash.promptIdentSyncTokenSetup(true)]],
      "Mostra di nuovo queste istruzioni", true)
    cecho("\n")
  else
    cecho("<grey>Oppure: <yellow>nidentsync skip<grey> (configuri dopo)\n")
  end
  cecho("<grey>─────────────────────────────────────\n")
end

function NebbieDash.maybeIdentSyncOnBoot()
  if type(tempTimer) ~= "function" then return end
  -- Un solo timer: boot ripetuti (install/PostInstall/sysInstall) lo riarmano.
  if NebbieDash._identSyncBootTimer and type(killTimer) == "function" then
    pcall(killTimer, NebbieDash._identSyncBootTimer)
    NebbieDash._identSyncBootTimer = nil
  end
  NebbieDash._identSyncBootTimer = tempTimer(2.0, function()
    NebbieDash._identSyncBootTimer = nil
    NebbieDash.prefs = NebbieDash.prefs or {}
    -- Assicura URL di default anche su preferenze vecchie.
    if not NebbieDash.prefs.ident_sync_url or NebbieDash.prefs.ident_sync_url == "" then
      NebbieDash.prefs.ident_sync_url = NebbieDash.IDENT_SYNC_DEFAULT_URL
        or "https://nebbie.wizmorgan.it/nebbie-ident"
    end
    local configured = NebbieDash.identSyncConfigured()
    if not configured then
      if NebbieDash.prefs.ident_sync_skip_prompt then
        return
      end
      NebbieDash.promptIdentSyncTokenSetup(false)
      return
    end
    if NebbieDash.prefs.ident_sync_on_boot then
      if NebbieDash.identSyncBusy() then return end
      NebbieDash.startIdentSyncPull("sync")
    end
  end)
end



-- ---------------------------------------------------------------------------
-- Archivio know monster (condiviso profiles/ndashboard) — stesso schema di
-- nidentdb. Cattura il blocco di cast 'know monster' (format string da
-- spell_know_monster in magic3.cpp). Numeri GetApprox: noisy, si aggiornano
-- a ogni cast. Colori/aggiunte testo stile dadomud: criteri in seguito.
-- ---------------------------------------------------------------------------
NebbieDash.KNOW_DB_SAVE_DELAY = 0.2
NebbieDash.KNOW_CAPTURE_TIMEOUT = 3
NebbieDash.KNOW_SOURCE_HINT_TTL = 8

function NebbieDash.knowDbPath()
  return NebbieDash.configPath("nebbie-know-db.lua")
end

function NebbieDash.loadKnowDb()
  NebbieDash.ensureConfigDir()
  NebbieDash.knowDb = NebbieDash.knowDb or { entries = {} }
  NebbieDash.knowDb.entries = NebbieDash.knowDb.entries or {}
  local path = NebbieDash.knowDbPath()
  if type(io.exists) == "function" and io.exists(path) then
    local loaded = {}
    local ok = pcall(function() table.load(path, loaded) end)
    if ok and type(loaded.entries) == "table" then
      NebbieDash.knowDb = loaded
      NebbieDash.knowDb.entries = NebbieDash.knowDb.entries or {}
    end
  end
end

function NebbieDash.saveKnowDb()
  if not NebbieDash.persistEnabled then return end
  NebbieDash.ensureConfigDir()
  NebbieDash.knowDb = NebbieDash.knowDb or { entries = {} }
  pcall(function() table.save(NebbieDash.knowDbPath(), NebbieDash.knowDb) end)
end

function NebbieDash.flushKnowDbSave()
  NebbieDash._knowDbSavePending = false
  NebbieDash._knowDbSaveTimer = nil
  NebbieDash.saveKnowDb()
end

function NebbieDash.scheduleKnowDbSave()
  if NebbieDash._knowDbSavePending then return end
  NebbieDash._knowDbSavePending = true
  if type(tempTimer) == "function" then
    NebbieDash._knowDbSaveTimer = tempTimer(NebbieDash.KNOW_DB_SAVE_DELAY or 0.2, function()
      NebbieDash.flushKnowDbSave()
    end)
  else
    NebbieDash.flushKnowDbSave()
  end
end

function NebbieDash.normalizeKnowMonsterKey(name)
  return ((name or ""):lower():match("^%s*(.-)%s*$")) or ""
end

-- Spezza la lista tipi (FIRE COLD …). I token "+N" NON sono tipi: sono la
-- soglia di hitroll dell'arma (armi da +0 a +N fanno 0 danni vs quella
-- resist/immune). Restituisce bits, hitrollMax (numero N oppure nil).
function NebbieDash.splitKnowBitList(text)
  local out = {}
  local hitrollMax = nil
  for token in (text or ""):gmatch("%S+") do
    token = token:gsub("[%.%,%;%:]+$", "")
    local hr = token:match("^%+(%d+)$")
    if hr then
      local n = tonumber(hr)
      if n and (not hitrollMax or n > hitrollMax) then
        hitrollMax = n
      end
    elseif token ~= "" and not token:match("^%-%d+$") then
      table.insert(out, token)
    end
  end
  return out, hitrollMax
end

-- Se un tipo è sia immune sia resistente, vince immune: resta solo in immune.
function NebbieDash.filterKnowResistantByImmune(resistant, immune)
  if not resistant or #resistant == 0 then return resistant or {} end
  if not immune or #immune == 0 then return resistant end
  local immSet = {}
  for _, t in ipairs(immune) do
    immSet[(t or ""):upper()] = true
  end
  local out = {}
  for _, t in ipairs(resistant) do
    if not immSet[(t or ""):upper()] then
      table.insert(out, t)
    end
  end
  return out
end

function NebbieDash.applyKnowImmuneWins(entry)
  if not entry then return entry end
  if entry.resistant and entry.immune then
    entry.resistant = NebbieDash.filterKnowResistantByImmune(entry.resistant, entry.immune)
  end
  return entry
end

-- Parser del blocco know monster (righe già senza colori ANSI Mudlet).
-- Livelli caster (codice, non help): razza sempre; exp>5; livello>10; hate>15;
-- hits>20; susc>25; resist>30; immune>35; attacchi>40; danno>45.
function NebbieDash.parseKnowMonsterFull(lines)
  local entry = {
    monsterName = nil,
    race = nil,
    exp = nil,
    warriorLevel = nil,
    hateRace = nil,
    hateClass = nil,
    hits = nil,
    susceptible = nil,
    resistant = nil,
    immune = nil,
    hitrollResistMax = nil, -- armi +0..+N fanno 0 vs quella resist
    hitrollImmuneMax = nil, -- idem vs quella immune
    attacks = nil,
    damageDice = nil,
  }
  for _, raw in ipairs(lines or {}) do
    local text = NebbieDash.stripColors(raw or ""):match("^%s*(.-)%s*$") or ""
    if text == "" then
      -- skip
    elseif text:match("^Non e' realmente un mostro%.%s*$") then
      return nil
    else
      local name, race = text:match("^(.+) e' di razza (.+)%.%s*$")
      if name and race then
        entry.monsterName = name
        entry.race = race:match("^%s*(.-)%s*$")
      end
      local nExp, exp = text:match("^(.+) ha circa (%d+) punti esperienza%.%s*$")
      if nExp and exp then
        entry.monsterName = entry.monsterName or nExp
        entry.exp = tonumber(exp)
      end
      local nLev, lev = text:match(
        "^(.+) combatte piu' o meno come un guerriero del (%d+)%^ livello%.%s*$")
      if nLev and lev then
        entry.monsterName = entry.monsterName or nLev
        entry.warriorLevel = tonumber(lev)
      end
      local nHr, hr = text:match("^(.+) sembra odiare la razza dei (.+)%.%s*$")
      if nHr and hr then
        entry.monsterName = entry.monsterName or nHr
        entry.hateRace = hr:match("^%s*(.-)%s*$")
      end
      local nHc, hc = text:match("^(.+) sembra odiare la classe (.+)%.%s*$")
      if nHc and hc then
        entry.monsterName = entry.monsterName or nHc
        entry.hateClass = hc:match("^%s*(.-)%s*$")
      end
      local nHit, hits = text:match("^Probabilmente (.+) ha (%d+) punti vita%.%s*$")
      if nHit and hits then
        entry.monsterName = entry.monsterName or nHit
        entry.hits = tonumber(hits)
      end
      local nSus, sus = text:match("^(.+) e' suscettibile a (.+)%.%s*$")
      if nSus and sus then
        entry.monsterName = entry.monsterName or nSus
        entry.susceptible = select(1, NebbieDash.splitKnowBitList(sus))
      end
      local nRes, res = text:match("^(.+) e' resistente a (.+)%.%s*$")
      if nRes and res then
        entry.monsterName = entry.monsterName or nRes
        local bits, hrMax = NebbieDash.splitKnowBitList(res)
        entry.resistant = bits
        if hrMax ~= nil then entry.hitrollResistMax = hrMax end
      end
      local nImm, imm = text:match("^(.+) e' immune a (.+)%.%s*$")
      if nImm and imm then
        entry.monsterName = entry.monsterName or nImm
        local bits, hrMax = NebbieDash.splitKnowBitList(imm)
        entry.immune = bits
        if hrMax ~= nil then entry.hitrollImmuneMax = hrMax end
      end
      local nAtt, att = text:match("^(.+) ha circa (%d+)%.0 attacchi per turno%.%s*$")
      if nAtt and att then
        entry.monsterName = entry.monsterName or nAtt
        entry.attacks = tonumber(att)
      end
      local dA, dB = text:match(
        "^Ognuno dei quali fa circa (%d+)d(%d+) punti di danno%.%s*$")
      if dA and dB then
        entry.damageDice = tostring(dA) .. "d" .. tostring(dB)
      end
    end
  end
  if not entry.monsterName or entry.monsterName == "" then return nil end
  if not entry.race or entry.race == "" then return nil end
  return NebbieDash.applyKnowImmuneWins(entry)
end

-- Soglia hitroll effettiva (max tra resist e immune): armi +0..+N → 0 danni.
function NebbieDash.knowHitrollThreshold(entry)
  if not entry then return nil end
  local a, b = entry.hitrollResistMax, entry.hitrollImmuneMax
  if a and b then return math.max(a, b) end
  return a or b
end

-- Tag corto da appendere al look in stanza (solo info critiche).
function NebbieDash.formatKnowRoomTag(entry)
  if not entry then return nil end
  local resistant = NebbieDash.filterKnowResistantByImmune(entry.resistant, entry.immune)
  local parts = {}
  if entry.warriorLevel ~= nil then
    table.insert(parts, "L" .. tostring(entry.warriorLevel))
  end
  if entry.susceptible and #entry.susceptible > 0 then
    table.insert(parts, "SUSC:" .. table.concat(entry.susceptible, ","))
  end
  if entry.immune and #entry.immune > 0 then
    table.insert(parts, "IMM:" .. table.concat(entry.immune, ","))
  end
  if resistant and #resistant > 0 then
    table.insert(parts, "RESI:" .. table.concat(resistant, ","))
  end
  local hr = NebbieDash.knowHitrollThreshold(entry)
  if hr ~= nil then
    -- Serve arma con hitroll > N (es. +4 → serve +5).
    table.insert(parts, "HR>+" .. tostring(hr))
  end
  if #parts == 0 then return nil end
  return " [" .. table.concat(parts, " | ") .. "]"
end

function NebbieDash.normalizeKnowNameForMatch(name)
  name = (name or ""):lower():match("^%s*(.-)%s*$") or ""
  name = name:gsub("^l'", ""):gsub("^un'", "")
  name = name:gsub("^il%s+", ""):gsub("^la%s+", ""):gsub("^lo%s+", "")
  name = name:gsub("^un%s+", ""):gsub("^una%s+", ""):gsub("^uno%s+", "")
  name = name:gsub("^gli%s+", ""):gsub("^le%s+", ""):gsub("^i%s+", "")
  return name:match("^%s*(.-)%s*$") or ""
end

-- Trova la migliore entry know per una riga di presenza in stanza.
function NebbieDash.findKnowEntryForRoomLine(text)
  text = NebbieDash.stripColors(text or ""):lower()
  if text == "" then return nil end
  local best, bestScore = nil, 0
  for _, entry in pairs((NebbieDash.knowDb and NebbieDash.knowDb.entries) or {}) do
    local name = entry.monsterName or ""
    local nameLow = name:lower()
    local score = 0
    if nameLow ~= "" and text:find(nameLow, 1, true) then
      score = 100 + #nameLow
    else
      local bare = NebbieDash.normalizeKnowNameForMatch(name)
      if bare ~= "" and #bare >= 4 and text:find(bare, 1, true) then
        score = 50 + #bare
      end
    end
    if score > bestScore then
      best, bestScore = entry, score
    end
  end
  if bestScore < 50 then return nil end
  return best
end

function NebbieDash.onKnowRoomPresenceLine()
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  text = NebbieDash.stripColors(text or "")
  -- Solo righe di presenza in stanza (look / entrata).
  if not (text:find(" e' qui", 1, true)
      or text:find(" sono qui", 1, true)
      or text:find(" vola qui", 1, true)
      or text:find(" giace qui", 1, true)
      or text:find(" sta dormendo qui", 1, true)
      or text:find(" sta riposando qui", 1, true)
      or text:find(" sta galleggiando qui", 1, true)) then
    return
  end
  local entry = NebbieDash.findKnowEntryForRoomLine(text)
  if not entry then return end
  local tag = NebbieDash.formatKnowRoomTag(entry)
  if not tag then return end
  if type(decho) == "function" then
    decho("<255,200,0>" .. tag)
  elseif type(cecho) == "function" then
    cecho("<yellow>" .. tag)
  end
end

function NebbieDash.upsertKnowRecord(parsed, character, source)
  if not parsed or not parsed.monsterName then return nil end
  local key = NebbieDash.normalizeKnowMonsterKey(parsed.monsterName)
  if key == "" then return nil end
  NebbieDash.knowDb = NebbieDash.knowDb or { entries = {} }
  NebbieDash.knowDb.entries = NebbieDash.knowDb.entries or {}
  local now = os.time()
  local existing = NebbieDash.knowDb.entries[key] or {}
  existing.key = key
  existing.monsterName = parsed.monsterName
  existing.race = parsed.race
  -- Merge: aggiorna i campi presenti; conserva quelli noti da cast di livello
  -- più alto se il cast corrente non li ha rivelati.
  if parsed.exp ~= nil then existing.exp = parsed.exp end
  if parsed.warriorLevel ~= nil then existing.warriorLevel = parsed.warriorLevel end
  if parsed.hateRace ~= nil then existing.hateRace = parsed.hateRace end
  if parsed.hateClass ~= nil then existing.hateClass = parsed.hateClass end
  if parsed.hits ~= nil then existing.hits = parsed.hits end
  if parsed.susceptible ~= nil then existing.susceptible = parsed.susceptible end
  if parsed.resistant ~= nil then existing.resistant = parsed.resistant end
  if parsed.immune ~= nil then existing.immune = parsed.immune end
  if parsed.hitrollResistMax ~= nil then
    existing.hitrollResistMax = math.max(existing.hitrollResistMax or 0, parsed.hitrollResistMax)
  end
  if parsed.hitrollImmuneMax ~= nil then
    existing.hitrollImmuneMax = math.max(existing.hitrollImmuneMax or 0, parsed.hitrollImmuneMax)
  end
  if parsed.attacks ~= nil then existing.attacks = parsed.attacks end
  if parsed.damageDice ~= nil then existing.damageDice = parsed.damageDice end
  NebbieDash.applyKnowImmuneWins(existing)
  existing.lastAt = now
  existing.lastCharacter = character or existing.lastCharacter or "unknown"
  existing.lastSource = source or existing.lastSource
  existing.byCharacter = existing.byCharacter or {}
  local who = character or "unknown"
  existing.byCharacter[who] = {
    at = now,
    source = source or (existing.byCharacter[who] and existing.byCharacter[who].source),
  }
  NebbieDash.knowDb.entries[key] = existing
  NebbieDash.scheduleKnowDbSave()
  return existing
end

function NebbieDash.noteKnowSourceHint(source)
  if not source or source == "" then return end
  NebbieDash._knowSourceHint = { source = source, at = os.time() }
end

function NebbieDash.consumeKnowSourceHint()
  local hint = NebbieDash._knowSourceHint
  NebbieDash._knowSourceHint = nil
  if not hint or not hint.at then return nil end
  if (os.time() - hint.at) > (NebbieDash.KNOW_SOURCE_HINT_TTL or 8) then
    return nil
  end
  return hint.source
end

function NebbieDash.onKnowSourceSpellLine()
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  text = NebbieDash.stripColors(text)
  if text:find("Pronunci le parole, 'know monster'", 1, true)
      or text:find('Pronunci le parole, "know monster"', 1, true) then
    NebbieDash.noteKnowSourceHint("spell")
  end
end

function NebbieDash.armKnowCaptureWatchdog(gen)
  if type(tempTimer) ~= "function" then return end
  tempTimer(NebbieDash.KNOW_CAPTURE_TIMEOUT or 3, function()
    local cap = NebbieDash._knowCapture
    if not cap or NebbieDash._knowCaptureGen ~= gen then return end
    if cap.activity ~= cap.watchedActivity then
      cap.watchedActivity = cap.activity
      NebbieDash.armKnowCaptureWatchdog(gen)
    else
      NebbieDash.finishKnowArchiveCapture()
    end
  end)
end

function NebbieDash.startKnowMonsterCapture()
  if NebbieDash._knowCapture then
    NebbieDash.finishKnowArchiveCapture()
  end
  NebbieDash._knowCaptureGen = (NebbieDash._knowCaptureGen or 0) + 1
  local gen = NebbieDash._knowCaptureGen
  NebbieDash._knowCapture = {
    lines = {},
    character = NebbieDash.currentChar or "unknown",
    source = NebbieDash.consumeKnowSourceHint(),
    activity = 0,
    watchedActivity = 0,
    startedAt = os.time(),
  }
  if NebbieDash._knowLineTrig then
    pcall(enableTrigger, NebbieDash._knowLineTrig)
  end
  NebbieDash.armKnowCaptureWatchdog(gen)
end

-- Prima riga utile del blocco: "<Nome> e' di razza <Razza>."
function NebbieDash.onKnowMonsterRaceLine()
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  text = NebbieDash.stripColors(text or "")
  local trimmed = text:match("^%s*(.-)%s*$") or ""
  if not trimmed:match("e' di razza ") then return end
  NebbieDash.startKnowMonsterCapture()
  local cap = NebbieDash._knowCapture
  if not cap then return end
  table.insert(cap.lines, trimmed)
  cap.activity = (cap.activity or 0) + 1
end

function NebbieDash.onKnowArchiveLine()
  local cap = NebbieDash._knowCapture
  if not cap then
    if NebbieDash._knowLineTrig then pcall(disableTrigger, NebbieDash._knowLineTrig) end
    return
  end
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  text = NebbieDash.stripColors(text or "")
  local trimmed = text:match("^%s*(.-)%s*$") or ""
  if NebbieDash.isAnyPromptLine(trimmed) then
    NebbieDash.finishKnowArchiveCapture()
    return
  end
  -- Evita di duplicare la riga razza già inserita dallo start handler.
  if #cap.lines == 1 and trimmed == cap.lines[1] then
    return
  end
  if trimmed ~= "" then
    table.insert(cap.lines, trimmed)
    cap.activity = (cap.activity or 0) + 1
  end
end

function NebbieDash.echoKnowMonsterSummary(entry)
  if not entry then return end
  local name = entry.monsterName or "?"
  if entry.warriorLevel ~= nil then
    cecho(string.format(
      "<yellow>[Know]<white> %s <grey>— livello ~<yellow>%d\n",
      name, entry.warriorLevel))
  else
    cecho(string.format("<yellow>[Know]<white> %s\n", name))
  end
  if entry.susceptible and #entry.susceptible > 0 then
    cecho("<yellow>[Know] <red>SUSCETTIBILE:<yellow> "
      .. table.concat(entry.susceptible, " ") .. "\n")
  end
  if entry.immune and #entry.immune > 0 then
    cecho("<yellow>[Know] <cyan>IMMUNE:<white> "
      .. table.concat(entry.immune, " ") .. "\n")
  end
  if entry.resistant and #entry.resistant > 0 then
    cecho("<yellow>[Know] <green>RESISTENTE:<white> "
      .. table.concat(entry.resistant, " ")
      .. " <grey>(esclusi tipi già immune)\n")
  end
  local hr = NebbieDash.knowHitrollThreshold(entry)
  if hr ~= nil then
    cecho(string.format(
      "<yellow>[Know] <orange>HITROLL:<white> armi +0..+%d → 0 danni; serve arma +%d o superiore.\n",
      hr, hr + 1))
  end
end

-- Evidenziazioni live sulle righe del cast know monster (text_highlights).
function NebbieDash.onKnowHighlightLevelLine()
  if NebbieDash.textHighlights == false then return end
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  text = NebbieDash.stripColors(text)
  local lev = text:match("guerriero del (%d+)%^")
  if not lev then return end
  -- Solo "51^" (livello), non tutta la riga.
  NebbieDash.hlColorSpan(lev .. "^", 255, 255, 0, 0, 0, 128)
end

function NebbieDash.onKnowHighlightSusceptibleLine()
  if NebbieDash.textHighlights == false then return end
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  text = NebbieDash.stripColors(text)
  local span = text:match("(e' suscettibile a .+)$")
  if not span then return end
  -- Molto evidente: giallo su rosso.
  NebbieDash.hlColorSpan(span, 255, 255, 0, 180, 0, 0)
end

function NebbieDash.onKnowHighlightResistantLine()
  if NebbieDash.textHighlights == false then return end
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  text = NebbieDash.stripColors(text)
  local span = text:match("(e' resistente a .+)$")
  if not span then return end
  NebbieDash.hlColorSpan(span, 200, 255, 200, 0, 80, 0)
end

function NebbieDash.onKnowHighlightImmuneLine()
  if NebbieDash.textHighlights == false then return end
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  text = NebbieDash.stripColors(text)
  local span = text:match("(e' immune a .+)$")
  if not span then return end
  NebbieDash.hlColorSpan(span, 255, 255, 255, 0, 60, 160)
end

function NebbieDash.finishKnowArchiveCapture()
  local cap = NebbieDash._knowCapture
  NebbieDash._knowCapture = nil
  if NebbieDash._knowLineTrig then
    pcall(disableTrigger, NebbieDash._knowLineTrig)
  end
  if not cap then return end
  local parsed = NebbieDash.parseKnowMonsterFull(cap.lines)
  if not parsed then return end
  NebbieDash.upsertKnowRecord(parsed, cap.character, cap.source)
  NebbieDash.echoKnowMonsterSummary(parsed)
end

function NebbieDash.knowDbEntryCount()
  local n = 0
  for _ in pairs((NebbieDash.knowDb and NebbieDash.knowDb.entries) or {}) do
    n = n + 1
  end
  return n
end

function NebbieDash.searchKnowDb(query)
  query = (query or ""):lower():match("^%s*(.-)%s*$") or ""
  local results = {}
  for _, entry in pairs((NebbieDash.knowDb and NebbieDash.knowDb.entries) or {}) do
    if query == "" then
      table.insert(results, entry)
    else
      local hay = table.concat({
        entry.monsterName or "",
        entry.race or "",
        entry.hateRace or "",
        entry.hateClass or "",
        table.concat(entry.susceptible or {}, " "),
        table.concat(entry.resistant or {}, " "),
        table.concat(entry.immune or {}, " "),
        entry.damageDice or "",
        entry.lastCharacter or "",
      }, " "):lower()
      if hay:find(query, 1, true) then
        table.insert(results, entry)
      end
    end
  end
  table.sort(results, function(a, b)
    return (a.monsterName or "") < (b.monsterName or "")
  end)
  return results
end

function NebbieDash.listKnowDbByRace(raceQuery)
  raceQuery = (raceQuery or ""):lower():match("^%s*(.-)%s*$") or ""
  local results = {}
  for _, entry in pairs((NebbieDash.knowDb and NebbieDash.knowDb.entries) or {}) do
    local race = (entry.race or ""):lower()
    if raceQuery == "" or race == raceQuery or race:find(raceQuery, 1, true) then
      table.insert(results, entry)
    end
  end
  table.sort(results, function(a, b)
    return (a.monsterName or "") < (b.monsterName or "")
  end)
  return results
end

function NebbieDash.formatKnowDbEntry(entry)
  if not entry then return {} end
  local resistant = NebbieDash.filterKnowResistantByImmune(entry.resistant, entry.immune)
  local lines = {}
  table.insert(lines, string.format("<yellow>%s<white> — razza <cyan>%s",
    entry.monsterName or "?", entry.race or "?"))
  if entry.warriorLevel ~= nil then
    table.insert(lines, string.format("  <yellow>livello ~%d", entry.warriorLevel))
  end
  local stats = {}
  if entry.exp ~= nil then table.insert(stats, "exp~" .. tostring(entry.exp)) end
  if entry.hits ~= nil then table.insert(stats, "hp~" .. tostring(entry.hits)) end
  if entry.attacks ~= nil then table.insert(stats, "att " .. tostring(entry.attacks)) end
  if entry.damageDice then table.insert(stats, "dmg " .. entry.damageDice) end
  if #stats > 0 then
    table.insert(lines, "  <grey>approx:<white> " .. table.concat(stats, ", "))
  end
  if entry.hateRace and entry.hateRace ~= "" then
    table.insert(lines, "  <grey>odia razza:<white> " .. entry.hateRace)
  end
  if entry.hateClass and entry.hateClass ~= "" then
    table.insert(lines, "  <grey>odia classe:<white> " .. entry.hateClass)
  end
  if entry.susceptible and #entry.susceptible > 0 then
    table.insert(lines, "  <red>SUSCETTIBILE:<yellow> "
      .. table.concat(entry.susceptible, " "))
  end
  if entry.immune and #entry.immune > 0 then
    table.insert(lines, "  <cyan>IMMUNE:<white> " .. table.concat(entry.immune, " "))
  end
  if resistant and #resistant > 0 then
    table.insert(lines, "  <green>RESISTENTE:<white> " .. table.concat(resistant, " "))
  end
  local hr = NebbieDash.knowHitrollThreshold(entry)
  if hr ~= nil then
    table.insert(lines, string.format(
      "  <orange>HITROLL:<white> +0..+%d inutili; serve arma +%d+",
      hr, hr + 1))
  end
  local when = entry.lastAt and os.date("%Y-%m-%d %H:%M", entry.lastAt) or "?"
  local src = entry.lastSource and (" (" .. entry.lastSource .. ")") or ""
  table.insert(lines, string.format(
    "  <grey>ultimo know:<white> %s%s <grey>@ %s",
    tostring(entry.lastCharacter or "?"), src, when))
  return lines
end

function NebbieDash.cmdKnowDb(argStr)
  argStr = (argStr or ""):match("^%s*(.-)%s*$") or ""
  local mode, rest = argStr:match("^(%S+)%s+(.-)%s*$")
  if not mode then
    mode, rest = argStr, ""
  end
  mode = (mode or ""):lower()

  if argStr == "" or mode == "help" or mode == "?" then
    cecho("<green>[NebbieDash] Archivio know monster: <white>" ..
      tostring(NebbieDash.knowDbEntryCount()) ..
      "<green> mostri in <white>" .. NebbieDash.knowDbPath() .. "\n")
    cecho("<grey>Uso: <yellow>nknowdb <query><grey> | <yellow>nknowdb race <razza><grey> | <yellow>nknowdbreload\n")
    cecho("<grey>Si aggiorna automaticamente a ogni cast 'know monster' riuscito (NPC).\n")
    return
  end

  local results
  if mode == "race" then
    results = NebbieDash.listKnowDbByRace(rest)
  else
    results = NebbieDash.searchKnowDb(argStr)
  end

  if not results or #results == 0 then
    cecho("<orange>[NebbieDash] Nessun know monster in archivio per <white>" .. argStr .. "\n")
    return
  end
  local limit = 40
  cecho("<green>[NebbieDash] Know monster: <white>" .. tostring(#results) ..
    ( #results > limit and (" (mostra primi " .. limit .. ")") or "" ) .. "\n")
  for i, entry in ipairs(results) do
    if i > limit then break end
    for _, lineTxt in ipairs(NebbieDash.formatKnowDbEntry(entry)) do
      cecho(lineTxt .. "\n")
    end
  end
end

function NebbieDash.cmdReloadKnowDb()
  NebbieDash.loadKnowDb()
  cecho("<green>[NebbieDash] Know DB ricaricato: <white>" ..
    tostring(NebbieDash.knowDbEntryCount()) ..
    "<green> mostri (<white>" .. NebbieDash.knowDbPath() .. "<green>).\n")
end

-- ---------------------------------------------------------------------------
-- Evidenziazioni testo (portate da dadomud): gemme/metalli + allarmi combat/dig.
-- Solo colore / testo aggiuntivo / suono opzionale — nessuna automazione dig.
-- Preferenza: text_highlights = on|off. Suoni: nebbie-dash-sounds.txt
-- ---------------------------------------------------------------------------
NebbieDash.textHighlights = true

-- Liste da AutoColor_Gemme / AutoColor_Metalli (dadomud).
NebbieDash.AUTO_COLOR_GEMS = {
  { pattern = "Una pietra di rubino",       r = 255, g = 45,  b = 85,  descrizione = "WP: Burn Hands | EQ: Resi Fire" },
  { pattern = "Una pietra di zaffiro",      r = 46,  g = 95,  b = 255, descrizione = "WP: Chill | EQ: Resi cold" },
  { pattern = "Una pietra di ametista",     r = 178, g = 102, b = 255, descrizione = "WP: Magic Miss | EQ: Resi Energy" },
  { pattern = "Una pietra di granato",      r = 192, g = 41,  b = 60,  descrizione = "WP: +1 Hit&Dam | EQ: AC -10" },
  { pattern = "Una pietra di smeraldo",     r = 46,  g = 204, b = 113, descrizione = "WP: Acid | EQ: Resi Acid" },
  { pattern = "Una pietra d'opale",         r = 232, g = 232, b = 245, descrizione = "Scrying (x2)" },
  { pattern = "Una pietra di topazio",      r = 255, g = 179, b = 0,   descrizione = "WP: Shock. Grasp | EQ: Resi Elec" },
  { pattern = "Una pietra di diamante",     r = 255, g = 255, b = 255, descrizione = "Artifact" },
  { pattern = "Una pietra di agata",        r = 210, g = 105, b = 30,  descrizione = "WP: Poison | EQ: Immu Poison" },
  { pattern = "Una pietra di lapislazzuli", r = 76,  g = 111, b = 255, descrizione = "+5 Mana Reg" },
  { pattern = "Una pietra di spinello blu", r = 76,  g = 111, b = 255, descrizione = "-2 SF" },
}

NebbieDash.AUTO_COLOR_METALS = {
  { pattern = "Una pepita di rame",      r = 200, g = 113, b = 55  },
  { pattern = "Una pepita di stagno",    r = 191, g = 196, b = 201 },
  { pattern = "Una pepita di mithril",   r = 174, g = 238, b = 238 },
  { pattern = "Una pepita di platino",   r = 229, g = 228, b = 226 },
  { pattern = "Una pepita d'adamantite", r = 138, g = 43,  b = 226 },
  { pattern = "Una pepita d'oro",        r = 255, g = 215, b = 0   },
  { pattern = "Una pepita di piombo",    r = 92,  g = 98,  b = 112 },
  { pattern = "Del minerale ferroso",    r = 183, g = 65,  b = 14  },
  { pattern = "Una pietra di carbone",   r = 110, g = 110, b = 110 },
}

function NebbieDash.soundsPath()
  return NebbieDash.configPath("nebbie-dash-sounds.txt")
end

function NebbieDash.ensureSoundsFile()
  local path = NebbieDash.soundsPath()
  if type(io.exists) == "function" and io.exists(path) then return end
  NebbieDash.ensureConfigDir()
  local f = io.open(path, "w")
  if not f then return end
  f:write(
    "# NebbieDash — percorsi suono opzionali (vuoto = silenzioso)\n" ..
    "# Dopo modifiche: npreferencesreload oppure ntriggers\n" ..
    "# Vuoto = prova suoni di sistema (Linux freedesktop / Windows Media / macOS Sounds).\n" ..
    "# Esempio Windows: C:/Users/tu/.config/mudlet/profiles/ndashboard/sounds/humber.mp3\n" ..
    "humber =\n" ..
    "dig_done =\n" ..
    "sanc_gone =\n" ..
    "fireshield_gone =\n" ..
    "aura_loss =\n" ..
    "gold_loss =\n"
  )
  f:close()
end

function NebbieDash.loadSoundsConfig()
  NebbieDash.migrateConfigFileIfNeeded("nebbie-dash-sounds.txt")
  NebbieDash.ensureSoundsFile()
  NebbieDash.sounds = NebbieDash.sounds or {
    humber = "",
    dig_done = "",
    sanc_gone = "",
    fireshield_gone = "",
    aura_loss = "",
    gold_loss = "",
  }
  if NebbieDash.sounds.gold_loss == nil then NebbieDash.sounds.gold_loss = "" end
  if NebbieDash.sounds.fireshield_gone == nil then NebbieDash.sounds.fireshield_gone = "" end  -- pragma: allowlist secret
  local path = NebbieDash.soundsPath()
  if type(io.exists) ~= "function" or not io.exists(path) then return end
  local f = io.open(path, "r")
  if not f then return end
  for line in f:lines() do
    local key, val = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
    if key and not key:match("^#") then
      val = (val or ""):gsub("%s*#.*$", ""):match("^%s*(.-)%s*$") or ""
      if NebbieDash.sounds[key] ~= nil then
        NebbieDash.sounds[key] = val
      end
    end
  end
  f:close()
end

-- Riproduce un file audio. Su macOS Mudlet playSoundFile spesso non gestisce
-- gli .aiff di sistema → fallback afplay. Su Linux prova playSoundFile poi
-- paplay/ffplay se disponibili.
function NebbieDash.shellQuote(s)
  return "'" .. tostring(s or ""):gsub("'", "'\\''") .. "'"
end

function NebbieDash.playSoundPath(path, opts)
  opts = opts or {}
  path = (path or ""):match("^%s*(.-)%s*$") or ""
  if path == "" then return false, "empty" end
  if type(io.exists) == "function" and not io.exists(path) then
    local f = io.open(path, "rb")
    if f then f:close() else return false, "missing" end
  end
  local osname = NebbieDash.detectHostOs()
  local ext = (path:match("%.([%w]+)$") or ""):lower()
  local preferAfplay = (osname == "macos")
    or ext == "aiff" or ext == "aif" or ext == "caf"
  local function tryAfplay()
    -- Background: non bloccare Mudlet sul suono.
    local cmd = "afplay " .. NebbieDash.shellQuote(path) .. " >/dev/null 2>&1 &"
    local ok = pcall(os.execute, cmd)
    return ok
  end
  local function tryPlaySoundFile()
    if type(playSoundFile) ~= "function" then return false end
    local ok = pcall(playSoundFile, path)
    return ok == true
  end
  local function tryLinuxCli()
    local q = NebbieDash.shellQuote(path)
    for _, bin in ipairs({ "paplay", "pw-play", "ffplay -nodisp -autoexit -loglevel quiet" }) do
      local cmd = bin .. " " .. q .. " >/dev/null 2>&1 &"
      if pcall(os.execute, cmd) then return true end
    end
    return false
  end
  if preferAfplay then
    if tryAfplay() then return true, "afplay" end
    if tryPlaySoundFile() then return true, "playSoundFile" end
    return false, "afplay_failed"
  end
  if tryPlaySoundFile() then return true, "playSoundFile" end
  if osname == "linux" and tryLinuxCli() then return true, "cli" end
  if osname == "macos" and tryAfplay() then return true, "afplay" end
  return false, "no_player"
end

function NebbieDash.playHighlightSound(key)
  local path = NebbieDash.sounds and NebbieDash.sounds[key]
  if not path or path == "" then return end
  NebbieDash.playSoundPath(path)
end

function NebbieDash.hlColorSpan(text, r, g, b, br, bg, bb)
  if type(selectString) ~= "function" or not text or text == "" then return end
  selectString(text, 1)
  if type(setFgColor) == "function" then setFgColor(r, g, b) end
  if br and type(setBgColor) == "function" then setBgColor(br, bg, bb) end
  if type(resetFormat) == "function" then resetFormat() end
end

function NebbieDash.hlColorWholeLine(r, g, b, br, bg, bb)
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  text = NebbieDash.stripColors(text)
  if text == "" then return end
  NebbieDash.hlColorSpan(text, r, g, b, br, bg, bb)
end

function NebbieDash.onAutoColorGem(pattern, r, g, b, descrizione)
  if NebbieDash.textHighlights == false then return end
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  local needle = pattern
  if type(selectString) == "function" then
    local ok = selectString(needle, 1)
    if ok == false or ok == 0 then
      -- fallback: prova a colorare comunque la riga se contiene il pattern
      if not text:find(needle, 1, true) then return end
      selectString(needle, 1)
    end
    if type(setFgColor) == "function" then setFgColor(r, g, b) end
    if type(resetFormat) == "function" then resetFormat() end
  end
  if descrizione and descrizione ~= "" and type(decho) == "function" then
    decho("<128,128,128> [" .. descrizione .. "]")
  end
end

function NebbieDash.onAutoColorMetal(pattern, r, g, b)
  if NebbieDash.textHighlights == false then return end
  if type(selectString) == "function" then
    selectString(pattern, 1)
    if type(setFgColor) == "function" then setFgColor(r, g, b) end
    if type(resetFormat) == "function" then resetFormat() end
  end
end

-- Banner stile RESANK: rosso su giallo, ripetuto N volte (default 1).
function NebbieDash.echoHighlightBanner(msg, times)  -- pragma: allowlist secret
  if type(echo) ~= "function" then return end
  msg = tostring(msg or "")
  if msg == "" then return end
  times = tonumber(times) or 1
  if times < 1 then times = 1 end
  echo("\n")
  for _ = 1, times do
    if type(setFgColor) == "function" then setFgColor(255, 0, 0) end
    if type(setBgColor) == "function" then setBgColor(255, 255, 0) end
    echo(msg .. "\n")
    if type(resetFormat) == "function" then resetFormat() end
  end
end

function NebbieDash.onHighlightPerditaAura()
  if NebbieDash.textHighlights == false then return end
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  text = NebbieDash.stripColors(text)
  local nome = text:match("^L'aura bianca che avvolgeva il corpo di (.+) si spegne%.%s*$")
  if not nome then return end
  NebbieDash.hlColorSpan(text, 255, 255, 0)
  NebbieDash.hlColorSpan(nome, 255, 0, 0, 255, 255, 0)
  NebbieDash.echoHighlightBanner("RESANK " .. nome, 1)  -- pragma: allowlist secret
  NebbieDash.playHighlightSound("aura_loss")
end

function NebbieDash.onHighlightPerditaAuraDispel()
  if NebbieDash.textHighlights == false then return end
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  text = NebbieDash.stripColors(text)
  local nome = text:match("^L'aura di luce Divina che avvolge (.+) scompare%.%s*$")
  if not nome then return end
  NebbieDash.hlColorSpan(text, 255, 255, 0)
  NebbieDash.hlColorSpan(nome, 255, 0, 0, 255, 255, 0)
  NebbieDash.echoHighlightBanner("RESANK " .. nome, 3)  -- pragma: allowlist secret
  NebbieDash.playHighlightSound("aura_loss")
end

function NebbieDash.onHighlightDisarmOkAltri()
  if NebbieDash.textHighlights == false then return end
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  text = NebbieDash.stripColors(text)
  local nome = text:match("^Con una mossa d'arti marziali (%w+) disorienta l'avversario")
  if not nome then return end
  NebbieDash.hlColorWholeLine(0, 255, 0)
  if type(moveCursorEnd) == "function" then moveCursorEnd() end
  if type(decho) == "function" then
    decho("\n<0,150,0:255,255,255>Grande " .. nome .. "! bel disarm! <r>\n")
  end
end

function NebbieDash.onHighlightDisarmFailAltri()
  if NebbieDash.textHighlights == false then return end
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  text = NebbieDash.stripColors(text)
  local nome = text:match("^(%w+) tenta una elegante mossa d'arti marziali, ma finisce rovinosamente a terra%.")
  if not nome then return end
  NebbieDash.hlColorSpan(text, 255, 0, 0)
  if type(moveCursorEnd) == "function" then moveCursorEnd() end
  if type(decho) == "function" then
    for _ = 1, 3 do
      if type(moveCursorEnd) == "function" then moveCursorEnd() end
      decho("\n<255,255,0:255,0,0> Mannaggia " .. nome .. "! Rotoli come un birillo! <r>\n")
    end
  end
end

function NebbieDash.onHighlightSancWarning()
  if NebbieDash.textHighlights == false then return end
  -- Rosso su bianco (NON riusare per fireshield).
  NebbieDash.hlColorWholeLine(255, 0, 0, 255, 255, 255)
end

function NebbieDash.onHighlightSancGone()
  if NebbieDash.textHighlights == false then return end
  -- Bianco su rosso (NON riusare per fireshield) + banner RESANC x3 stile RESANK.
  NebbieDash.hlColorWholeLine(255, 255, 255, 255, 0, 0)
  NebbieDash.echoHighlightBanner("RESANC", 3)  -- pragma: allowlist secret
  NebbieDash.playHighlightSound("sanc_gone")
end

-- Fireshield: palette fuoco distinta da sanctuary (niente rosso/bianco).
-- Warning: nero su arancio; dissolve: giallo su arancio scuro + REFIRE x3.
function NebbieDash.onHighlightFireshieldWarning()  -- pragma: allowlist secret
  if NebbieDash.textHighlights == false then return end  -- pragma: allowlist secret
  NebbieDash.hlColorWholeLine(0, 0, 0, 255, 140, 0)  -- pragma: allowlist secret
end

function NebbieDash.onHighlightFireshieldGone()  -- pragma: allowlist secret
  if NebbieDash.textHighlights == false then return end  -- pragma: allowlist secret
  NebbieDash.hlColorWholeLine(255, 255, 0, 160, 40, 0)  -- pragma: allowlist secret
  NebbieDash.echoHighlightBanner("REFIRE", 3)  -- pragma: allowlist secret
  if type(NebbieDash.playSystemOrConfiguredSound) == "function" then  -- pragma: allowlist secret
    NebbieDash.playSystemOrConfiguredSound("fireshield_gone", "dig_warn")  -- pragma: allowlist secret
  else
    NebbieDash.playHighlightSound("fireshield_gone")  -- pragma: allowlist secret
  end
end

function NebbieDash.onHighlightWieldSlot()
  if NebbieDash.textHighlights == false then return end
  -- Solo la stringa "<impugnato>", non il nome dell'arma a seguire.
  NebbieDash.hlColorSpan("<impugnato>", 0, 0, 255, 0, 170, 0)
end

function NebbieDash.onHighlightHumber()
  if NebbieDash.textHighlights == false then return end
  -- Stile "humber" (rosso su giallo). Con dig automine attivo lo swap e' altrove;
  -- qui solo evidenziazione (+ suono configurato o di sistema).
  NebbieDash.hlColorWholeLine(255, 0, 0, 255, 255, 0)
  if type(NebbieDash.playSystemOrConfiguredSound) == "function" then
    NebbieDash.playSystemOrConfiguredSound("humber", "humber")
  else
    NebbieDash.playHighlightSound("humber")
  end
end

function NebbieDash.onHighlightDigDone()
  if NebbieDash.textHighlights == false then return end
  NebbieDash.hlColorWholeLine(24, 202, 53, 255, 255, 255)
  if type(NebbieDash.playSystemOrConfiguredSound) == "function" then
    NebbieDash.playSystemOrConfiguredSound("dig_done", "dig_done")
  else
    NebbieDash.playHighlightSound("dig_done")
  end
end

function NebbieDash.teardownTextHighlightTriggers()
  for _, id in ipairs(NebbieDash._hlTrigIds or {}) do
    if id then pcall(function() killTrigger(id) end) end
  end
  NebbieDash._hlTrigIds = {}
end

function NebbieDash.installTextHighlightTriggers()
  NebbieDash.teardownTextHighlightTriggers()
  NebbieDash._hlTrigIds = {}
  if NebbieDash.textHighlights == false then return end
  local function add(id)
    if id then table.insert(NebbieDash._hlTrigIds, id) end
  end

  for _, voce in ipairs(NebbieDash.AUTO_COLOR_GEMS) do
    local pat, r, g, b, desc = voce.pattern, voce.r, voce.g, voce.b, voce.descrizione
    add(tempTrigger(pat, string.format(
      "NebbieDash.onAutoColorGem(%q,%d,%d,%d,%q)", pat, r, g, b, desc)))
  end
  for _, voce in ipairs(NebbieDash.AUTO_COLOR_METALS) do
    local pat, r, g, b = voce.pattern, voce.r, voce.g, voce.b
    add(tempTrigger(pat, string.format(
      "NebbieDash.onAutoColorMetal(%q,%d,%d,%d)", pat, r, g, b)))
  end

  add(tempRegexTrigger(
    "^L'aura bianca che avvolgeva il corpo di (.+) si spegne\\.$",
    [[NebbieDash.onHighlightPerditaAura()]]))
  add(tempRegexTrigger(
    "^L'aura di luce Divina che avvolge (.+) scompare\\.$",
    [[NebbieDash.onHighlightPerditaAuraDispel()]]))
  add(tempRegexTrigger(
    "^Con una mossa d'arti marziali (\\w+) disorienta l'avversario",
    [[NebbieDash.onHighlightDisarmOkAltri()]]))
  add(tempRegexTrigger(
    "^(\\w+) tenta una elegante mossa d'arti marziali, ma finisce rovinosamente a terra\\.",
    [[NebbieDash.onHighlightDisarmFailAltri()]]))
  add(tempTrigger(
    "L'aura bianca che ti circonda inizia a diventare meno intensa.",
    [[NebbieDash.onHighlightSancWarning()]]))
  add(tempTrigger(
    "L'aura bianca che ti circondava svanisce.",
    [[NebbieDash.onHighlightSancGone()]]))
  -- Fireshield (constants.cpp): colori fuoco, non quelli di sanctuary.
  add(tempTrigger(
    "Lo scudo di fuoco che ti avvolge proteggendoti perde di intensita'.",
    [[NebbieDash.onHighlightFireshieldWarning()]]))  -- pragma: allowlist secret
  add(tempTrigger(
    "Lo scudo di fuoco che ti proteggeva si dissolve.",
    [[NebbieDash.onHighlightFireshieldGone()]]))  -- pragma: allowlist secret
  add(tempTrigger("<impugnato>", [[NebbieDash.onHighlightWieldSlot()]]))
  add(tempTrigger(
    "ACCIDENTI!!! Qualcosa si muove nel punto in cui hai scavato!",
    [[NebbieDash.onHighlightHumber()]]))
  add(tempTrigger(
    "Qui non si riesce piu' a scavare, il filone sembra esaurito!",
    [[NebbieDash.onHighlightDigDone()]]))
  -- Know monster: livello / susc / resi / immune (vedi echoKnowMonsterSummary).
  add(tempTrigger("combatte piu' o meno come un guerriero del",
    [[NebbieDash.onKnowHighlightLevelLine()]]))
  add(tempTrigger("e' suscettibile a ",
    [[NebbieDash.onKnowHighlightSusceptibleLine()]]))
  add(tempTrigger("e' resistente a ",
    [[NebbieDash.onKnowHighlightResistantLine()]]))
  add(tempTrigger("e' immune a ",
    [[NebbieDash.onKnowHighlightImmuneLine()]]))
  -- Annotazioni look stanza accanto al nome mob già in archivio know.
  add(tempTrigger(" e' qui", [[NebbieDash.onKnowRoomPresenceLine()]]))
  add(tempTrigger(" sono qui", [[NebbieDash.onKnowRoomPresenceLine()]]))
  add(tempTrigger(" vola qui", [[NebbieDash.onKnowRoomPresenceLine()]]))
  add(tempTrigger(" giace qui", [[NebbieDash.onKnowRoomPresenceLine()]]))
end

function NebbieDash.resolveWeaponTargetFromArg(data, argStr)
  argStr = (argStr or ""):match("^%s*(.-)%s*$")
  argStr = argStr:gsub("^['\"]", ""):gsub("['\"]$", "")
  if argStr == "" then return nil end
  local needle = argStr:lower()
  local best, bestLen = nil, 0
  for _, w in ipairs(data.weapons or {}) do
    local kw = (w.keyword or ""):lower()
    local dn = (w.displayName or ""):lower()
    if kw == needle or dn == needle then return w end
    if kw:find(needle, 1, true) or dn:find(needle, 1, true) then
      local score = math.max(#needle, #kw)
      if score > bestLen then best, bestLen = w, score end
    end
    if NebbieDash.keywordsOverlap(kw, needle) or NebbieDash.keywordsOverlap(dn, needle) then
      if #kw > bestLen then best, bestLen = w, #kw end
    end
  end
  if best then
    best.userKeyword = argStr
    return best
  end
  return { keyword = argStr, displayName = argStr, userKeyword = argStr }
end

function NebbieDash.runWeaponSwap(target)
  local name = NebbieDash.currentChar
  if not name or not target then return false end
  if NebbieDash._weaponSwapBusy then
    cecho("<orange>[NebbieDash] Cambio arma gia' in corso.\n")
    return false
  end
  local data = NebbieDash.getCharData(name)
  NebbieDash.loadItemKeywords()
  local currentKeyword = NebbieDash.currentWieldedKeyword(data)
  local resolvedKw = NebbieDash.resolveWeaponSwapKeyword(target)
  if currentKeyword ~= "" and resolvedKw ~= "" and NebbieDash.keywordsOverlap(currentKeyword, resolvedKw) then
    cecho("<orange>[NebbieDash] Stai gia' impugnando " .. (target.displayName or resolvedKw) .. ".\n")
    return false
  end
  local steps, err = NebbieDash.buildWeaponSwapSteps(data, target)
  if not steps then
    if err == "no_backpack" then
      cecho("<orange>[NebbieDash] Nessuno zaino rilevato (slot 'sulla schiena') — esegui <yellow>neq<orange> prima.\n")
    end
    return false
  end
  local gen = NebbieDash.beginWeaponSwapGuard(data)
  NebbieDash.runCommandSequence(steps, NebbieDash.weaponSwapDelay)
  -- Timeout generoso: le risposte MUD (soprattutto rem/wear zaino) possono
  -- arrivare dopo l'ultimo send; altrimenti un rem in ritardo svuota la schiena.
  local timeout = (NebbieDash.weaponSwapDelay or 0.5) * #steps + 4.0
  tempTimer(timeout, function()
    NebbieDash.endWeaponSwapGuard(gen, true)
  end)
  return true
end

-- ---------------------------------------------------------------------------
-- Automine dig (port da dadomud): ndig + trigger gated.
-- ndig = rem zaino, get pic (piccone/pick), rem arma, wield, put arma, wear zaino.
-- Al primo `dig` inviato al MUD partono retry / umber swap / sanc / vein done.
-- Fame/sete: resta nautofeed (niente doppio mangia dadomud).
-- ---------------------------------------------------------------------------

NebbieDash._digAuto = NebbieDash._digAuto or {
  armed = false,
  active = false,
  digPending = false,
  digPendingTimer = nil,
  verifyingSanctuary = false,
  quietAttrib = false,
  stashedCombat = "",
  currentWield = "",
}

function NebbieDash.digAutoState()
  NebbieDash._digAuto = NebbieDash._digAuto or {
    armed = false, active = false, digPending = false,
    digPendingTimer = nil, verifyingSanctuary = false,
    quietAttrib = false, stashedCombat = "", currentWield = "",
  }
  if NebbieDash._digAuto.currentWield == nil then
    NebbieDash._digAuto.currentWield = ""
  end
  return NebbieDash._digAuto
end

function NebbieDash.digToolKeyword()
  local t = NebbieDash.prefs and NebbieDash.prefs.dig_tool
  t = (t or "pic"):match("^%s*(.-)%s*$") or "pic"
  if t == "" then t = "pic" end
  return t
end

function NebbieDash.digCombatKeyword()
  local st = NebbieDash.digAutoState()
  local pref = NebbieDash.prefs and NebbieDash.prefs.dig_combat
  pref = (pref or ""):match("^%s*(.-)%s*$") or ""
  if pref ~= "" then return pref end
  if st.stashedCombat and st.stashedCombat ~= "" then return st.stashedCombat end
  return ""
end

function NebbieDash.digRetrySec()
  local n = NebbieDash.prefs and tonumber(NebbieDash.prefs.dig_retry_sec)
  if n and n >= 5 and n <= 120 then return n end
  return 24
end

function NebbieDash.digLootPath()
  return NebbieDash.configPath("nebbie-dig-loot.txt")
end

function NebbieDash.ensureDigLootFile()
  local path = NebbieDash.digLootPath()
  if type(io.exists) == "function" and io.exists(path) then return end
  NebbieDash.ensureConfigDir()
  local f = io.open(path, "w")
  if not f then return end
  f:write(
    "# File loot dig — nebbie-complete-dashboard-package\n" ..
    "# Usato quando il filone e' esaurito (dopo inv): mette in zaino i keep,\n" ..
    "# toglie gli exclude dallo zaino, droppa il resto elencato in drop.\n" ..
    "#\n" ..
    "# Sintassi (una regola per riga):\n" ..
    "#   keep <keyword>      put all.<keyword> <zaino>\n" ..
    "#   exclude <keyword>   get all.<keyword> <zaino>  (dopo i keep)\n" ..
    "#   drop <keyword>      drop all.<keyword>         (lascia a terra)\n" ..
    "#\n" ..
    "# Keyword = come le vuole il MUD (es. oro, mithril, pietra, carbone).\n" ..
    "# Ordine consigliato: keep specifici, poi keep pietra, exclude carbone,\n" ..
    "# poi drop dei rifiuti (pepita residua, minerale, carbone, …).\n" ..
    "#\n" ..
    "# Dopo modifiche: ndigloot  oppure  ndig loot\n" ..
    "#\n" ..
    "keep oro\n" ..
    "keep mithril\n" ..
    "keep acciaio\n" ..
    "keep pietra\n" ..
    "exclude carbone\n" ..
    "drop pepita\n" ..
    "drop minerale\n" ..
    "drop carbone\n" ..
    "drop resina\n"
  )
  f:close()
end

function NebbieDash.parseDigLootLine(rawLine)
  local line2 = (rawLine or ""):match("^%s*(.-)%s*$") or ""
  if line2 == "" or line2:sub(1, 1) == "#" then return nil end
  local kind, kw = line2:match("^(%S+)%s+(.+)$")
  if not kind or not kw then return nil end
  kind = kind:lower()
  kw = kw:match("^%s*(.-)%s*$") or ""
  kw = kw:gsub("%s*#.*$", ""):match("^%s*(.-)%s*$") or ""
  if kw == "" then return nil end
  if kind ~= "keep" and kind ~= "exclude" and kind ~= "drop" then return nil end
  return kind, kw
end

function NebbieDash.loadDigLootRules()
  NebbieDash.ensureDigLootFile()
  NebbieDash.digLoot = { keep = {}, exclude = {}, drop = {} }
  local path = NebbieDash.digLootPath()
  local f = io.open(path, "r")
  if not f then return end
  for raw in f:lines() do
    local kind, kw = NebbieDash.parseDigLootLine(raw)
    if kind then
      table.insert(NebbieDash.digLoot[kind], kw)
    end
  end
  f:close()
end

function NebbieDash.cmdReloadDigLoot()
  NebbieDash.loadDigLootRules()
  local d = NebbieDash.digLoot or { keep = {}, exclude = {}, drop = {} }
  cecho(string.format(
    "<green>[NebbieDash] Dig loot: keep=%d exclude=%d drop=%d da <white>%s\n",
    #(d.keep or {}), #(d.exclude or {}), #(d.drop or {}), NebbieDash.digLootPath()))
  for _, kw in ipairs(d.keep or {}) do
    cecho("<grey>  keep <white>" .. kw .. "\n")
  end
  for _, kw in ipairs(d.exclude or {}) do
    cecho("<grey>  exclude <white>" .. kw .. "\n")
  end
  for _, kw in ipairs(d.drop or {}) do
    cecho("<grey>  drop <white>" .. kw .. "\n")
  end
end

function NebbieDash.digAutoBuildVeinLootSteps()
  local name = NebbieDash.currentChar
  if not name then return nil, "no_char" end
  local data = NebbieDash.getCharData(name)
  NebbieDash.loadItemKeywords()
  if not NebbieDash.digLoot then NebbieDash.loadDigLootRules() end
  local rules = NebbieDash.digLoot or { keep = {}, exclude = {}, drop = {} }
  local backPhrase, backOverride = NebbieDash.findBackpackKeywords(data)
  if backPhrase == "" then return nil, "no_backpack" end
  local backKw = NebbieDash.macroBackpackKeywordFromPhrase(backPhrase, backOverride)
  if backKw == "" then return nil, "no_backpack" end
  local steps = {}
  table.insert(steps, "rem " .. backKw)
  for _, kw in ipairs(rules.keep or {}) do
    table.insert(steps, "put all." .. kw .. " " .. backKw)
  end
  for _, kw in ipairs(rules.exclude or {}) do
    table.insert(steps, "get all." .. kw .. " " .. backKw)
  end
  for _, kw in ipairs(rules.drop or {}) do
    table.insert(steps, "drop all." .. kw)
  end
  table.insert(steps, "wear " .. backKw)
  -- Come dadomud: lascia 1 moneta a terra per marcare la stanza scavata.
  table.insert(steps, "drop 1 coin")
  return steps, nil
end

function NebbieDash.digAutoRunVeinLoot()
  local steps, err = NebbieDash.digAutoBuildVeinLootSteps()
  if not steps then
    if err == "no_backpack" then
      cecho("<orange>[NebbieDash] Dig loot: nessuno zaino (schiena) — fai <yellow>neq<orange>. Loot saltato; droppo comunque 1 coin.\n")
    else
      cecho("<orange>[NebbieDash] Dig loot: personaggio non rilevato — loot saltato; droppo comunque 1 coin.\n")
    end
    -- Anche senza loot: marca stanza come dadomud.
    tempTimer(0.4, function()
      send("drop 1 coin", false)
    end)
    return false
  end
  local delay = NebbieDash.weaponSwapDelay or 0.5
  -- Piccolo ritardo dopo inv cosi' l'output inventario arriva prima dei put.
  tempTimer(0.4, function()
    NebbieDash.runCommandSequence(steps, delay)
  end)
  cecho(string.format(
    "<green>[NebbieDash] Dig: filone esaurito — inv + loot zaino + drop 1 coin (%d comandi).\n",
    #steps))
  return true
end


function NebbieDash.detectHostOs()
  if type(getOS) == "function" then
    local ok, osname = pcall(getOS)
    if ok and type(osname) == "string" and osname ~= "" then
      local low = osname:lower()
      if low:find("win", 1, true) then return "windows" end
      if low:find("mac", 1, true) or low:find("darwin", 1, true) then return "macos" end
      return "linux"
    end
  end
  if package.config:sub(1, 1) == "\\" then return "windows" end
  return "linux"
end

NebbieDash.SYSTEM_SOUND_CANDIDATES = {
  linux = {
    humber = {
      "/usr/share/sounds/freedesktop/stereo/dialog-warning.oga",
      "/usr/share/sounds/freedesktop/stereo/bell.oga",
      "/usr/share/sounds/alsa/Noise.wav",
    },
    dig_done = {
      "/usr/share/sounds/freedesktop/stereo/complete.oga",
      "/usr/share/sounds/freedesktop/stereo/message.oga",
      "/usr/share/sounds/freedesktop/stereo/bell.oga",
    },
    dig_warn = {
      "/usr/share/sounds/freedesktop/stereo/dialog-error.oga",
      "/usr/share/sounds/freedesktop/stereo/dialog-warning.oga",
      "/usr/share/sounds/freedesktop/stereo/bell.oga",
    },
  },
  windows = {
    humber = {
      "C:/Windows/Media/Windows Exclamation.wav",
      "C:/Windows/Media/Windows Ding.wav",
      "C:/Windows/Media/chord.wav",
    },
    dig_done = {
      "C:/Windows/Media/Windows Notify.wav",
      "C:/Windows/Media/tada.wav",
      "C:/Windows/Media/chimes.wav",
    },
    dig_warn = {
      "C:/Windows/Media/Windows Critical Stop.wav",
      "C:/Windows/Media/Windows Ding.wav",
      "C:/Windows/Media/chord.wav",
    },
  },
  macos = {
    humber = {
      "/System/Library/Sounds/Sosumi.aiff",
      "/System/Library/Sounds/Basso.aiff",
      "/System/Library/Sounds/Funk.aiff",
    },
    dig_done = {
      "/System/Library/Sounds/Glass.aiff",
      "/System/Library/Sounds/Ping.aiff",
      "/System/Library/Sounds/Hero.aiff",
    },
    dig_warn = {
      "/System/Library/Sounds/Basso.aiff",
      "/System/Library/Sounds/Sosumi.aiff",
      "/System/Library/Sounds/Funk.aiff",
    },
  },
}

function NebbieDash.resolveSystemSound(kind)
  local osname = NebbieDash.detectHostOs()
  local tableByOs = NebbieDash.SYSTEM_SOUND_CANDIDATES[osname]
    or NebbieDash.SYSTEM_SOUND_CANDIDATES.linux
  local list = tableByOs and tableByOs[kind]
  if type(list) ~= "table" then return nil end
  for _, p in ipairs(list) do
    if type(io.exists) == "function" and io.exists(p) then
      return p
    end
    -- Fallback senza io.exists: prova open
    local f = io.open(p, "rb")
    if f then f:close(); return p end
  end
  return nil
end

function NebbieDash.playSystemOrConfiguredSound(key, systemKind)
  local path = NebbieDash.sounds and NebbieDash.sounds[key]
  if path and path ~= "" then
    NebbieDash.playHighlightSound(key)
    return true
  end
  local sys = NebbieDash.resolveSystemSound(systemKind or key)
  if not sys then return false end
  local ok = NebbieDash.playSoundPath(sys)
  return ok == true
end

function NebbieDash.cmdDigTestSound(which)
  which = ((which or ""):match("^%s*(.-)%s*$") or ""):lower()
  if which == "" then which = "humber" end
  local map = {
    humber = "humber",
    dig_done = "dig_done",
    done = "dig_done",
    dig_warn = "dig_warn",
    warn = "dig_warn",
    sanc = "dig_warn",
    sanc_gone = "dig_warn",
  }
  local kind = map[which]
  if not kind then
    cecho("<orange>[NebbieDash] Uso: ndig testsound [humber|dig_done|dig_warn]\n")
    return
  end
  local cfg = NebbieDash.sounds and NebbieDash.sounds[kind]
  local path = (cfg and cfg ~= "" and cfg) or NebbieDash.resolveSystemSound(kind)
  if not path then
    cecho("<orange>[NebbieDash] Nessun file suono per <yellow>" .. kind ..
      "<orange> (OS=" .. tostring(NebbieDash.detectHostOs()) .. ").\n")
    return
  end
  local ok, how = NebbieDash.playSoundPath(path)
  if ok then
    cecho(string.format(
      "<green>[NebbieDash] Test suono <yellow>%s<green> via <white>%s<green>: %s\n",
      kind, tostring(how), path))
  else
    cecho(string.format(
      "<orange>[NebbieDash] Test suono FALLITO (%s) per <yellow>%s<orange>: %s\n",
      tostring(how), kind, path))
  end
end

function NebbieDash.digAutoCancelRetry()
  local st = NebbieDash.digAutoState()
  if st.digPendingTimer and type(killTimer) == "function" then
    pcall(killTimer, st.digPendingTimer)
  end
  st.digPendingTimer = nil
  st.digPending = false
end

-- opts.restoreCombat (default true): dopo lo stop, ripristina dig_combat
-- (arma umber) e ripone dig_tool nello zaino — come uscire da ndig.
function NebbieDash.digAutoStop(msg, opts)
  opts = opts or {}
  local restoreCombat = opts.restoreCombat
  if restoreCombat == nil then restoreCombat = true end
  local st = NebbieDash.digAutoState()
  NebbieDash.digAutoCancelRetry()
  st.armed = false
  st.active = false
  st.verifyingSanctuary = false
  st.quietAttrib = false
  if msg then
    cecho("<orange>[NebbieDash] Dig automine: " .. msg .. "\n")
  end
  if not restoreCombat then return end
  local combat = NebbieDash.digCombatKeyword()
  if combat == "" then
    cecho("<orange>[NebbieDash] Dig off: nessuna arma combat (ndig combat <kw>) da ripristinare.\n")
    return
  end
  -- Gia' in mano l'arma combat (es. umber in corso): non rifare lo swap.
  if st.currentWield and st.currentWield ~= ""
      and NebbieDash.keywordsOverlap(st.currentWield, combat) then
    cecho("<green>[NebbieDash] Dig off: gia' impugnato <yellow>" .. combat .. "<green>.\n")
    return
  end
  local putAway = NebbieDash.digToolKeyword()
  if st.currentWield and st.currentWield ~= ""
      and not NebbieDash.keywordsOverlap(st.currentWield, combat) then
    putAway = st.currentWield
  end
  cecho("<green>[NebbieDash] Dig off: ripristino <yellow>" .. combat ..
    "<green>, ripongo <yellow>" .. putAway .. "<green>.\n")
  NebbieDash.digAutoRunSwap(combat, "dig_combat", { putAwayKw = putAway })
end

function NebbieDash.digAutoScheduleRetry()
  local st = NebbieDash.digAutoState()
  if not st.active then return end
  NebbieDash.digAutoCancelRetry()
  st.digPending = true
  local sec = NebbieDash.digRetrySec()
  st.digPendingTimer = tempTimer(sec, function()
    local s = NebbieDash.digAutoState()
    s.digPendingTimer = nil
    if s.digPending and s.active then
      s.digPending = false
      send("dig", false)
    else
      s.digPending = false
    end
  end)
end

function NebbieDash.digAutoIsEngaged()
  local st = NebbieDash.digAutoState()
  return st.armed or st.active
end

function NebbieDash.digAutoActivateFromDigCommand()
  local st = NebbieDash.digAutoState()
  if not st.armed and not st.active then return end
  if not st.active then
    st.active = true
    st.armed = true
    cecho("<green>[NebbieDash] Dig automine attivo (retry/umber/sanc/vein).\n")
  end
end

-- Se armed ma active non e' partito (sysDataSendRequest assente / dig via
-- send() script), attiva al primo feedback dig dal MUD.
function NebbieDash.digAutoEnsureActiveFromWorld()
  local st = NebbieDash.digAutoState()
  if st.active then return true end
  if not st.armed then return false end
  NebbieDash.digAutoActivateFromDigCommand()
  return st.active == true
end

-- opts.handsEmpty: mani vuote (frantumi) → solo get+wield, niente rem/put.
-- opts.putAwayKw: keyword da rimuovere e rimettere in zaino (stile dadomud
-- config.armaattuale). Se assente, ricava dall'eq cache (puo' fallire se
-- eq non sincronizzato → manca il put: per umber usare sempre putAwayKw).
function NebbieDash.digAutoBuildSwapSteps(weaponKw, opts)
  opts = opts or {}
  local name = NebbieDash.currentChar
  if not name then return nil, "no_char" end
  local data = NebbieDash.getCharData(name)
  NebbieDash.loadItemKeywords()
  local backPhrase, backOverride = NebbieDash.findBackpackKeywords(data)
  if backPhrase == "" then return nil, "no_backpack" end
  weaponKw = (weaponKw or ""):match("^%s*(.-)%s*$") or ""
  if weaponKw == "" then return nil, "no_weapon" end
  local backKw = NebbieDash.macroBackpackKeywordFromPhrase(backPhrase, backOverride)
  local putAwayKw = ""
  if not opts.handsEmpty then
    putAwayKw = ((opts.putAwayKw or ""):match("^%s*(.-)%s*$")) or ""
    if putAwayKw == "" then
      local wieldPhrase = NebbieDash.currentWieldedKeyword(data)
      if wieldPhrase ~= "" and data.eqUpdated then
        local wieldItem = nil
        for _, row in ipairs(NebbieDash.buildEquipRows(data)) do
          if not row.empty and row.location == "impugnato" then
            wieldItem = row.item
            break
          end
        end
        if wieldItem then
          local resolved, isOv = NebbieDash.resolveItemKeywords(wieldItem)
          putAwayKw = NebbieDash.macroBackpackKeywordFromPhrase(resolved, isOv)
        else
          putAwayKw = NebbieDash.macroBackpackKeywordFromPhrase(wieldPhrase, false)
        end
      end
    end
  end
  local doPutAway = putAwayKw ~= "" and not NebbieDash.keywordsOverlap(putAwayKw, weaponKw)
  local steps = {}
  table.insert(steps, "rem " .. backKw)
  table.insert(steps, "get " .. weaponKw .. " " .. backKw)
  if doPutAway then
    table.insert(steps, "rem " .. putAwayKw)
  end
  table.insert(steps, "wield " .. weaponKw)
  if doPutAway then
    table.insert(steps, "put " .. putAwayKw .. " " .. backKw)
  end
  table.insert(steps, "wear " .. backKw)
  return steps, nil, putAwayKw
end

function NebbieDash.digAutoFlushPendingSwap()
  local pend = NebbieDash._digSwapPending
  if not pend then return end
  NebbieDash._digSwapPending = nil
  NebbieDash.digAutoRunSwap(pend.weaponKw, pend.label, pend.opts)
end

function NebbieDash.digAutoRunSwap(weaponKw, label, opts)
  if NebbieDash._hungerMacroBusy then
    -- Fame/sete sta usando lo zaino: coda il cambio dig e riparti dopo.
    NebbieDash._digSwapPending = {
      weaponKw = weaponKw, label = label, opts = opts,
    }
    cecho("<orange>[NebbieDash] Dig: attendo fine macro fame/sete prima del cambio arma.\n")
    return true
  end
  if NebbieDash._weaponSwapBusy then
    cecho("<orange>[NebbieDash] Dig: cambio arma gia' in corso.\n")
    return false
  end
  local steps, err = NebbieDash.digAutoBuildSwapSteps(weaponKw, opts)
  if not steps then
    if err == "no_backpack" then
      cecho("<orange>[NebbieDash] Dig: nessuno zaino (schiena) — fai <yellow>neq<orange> prima.\n")
    elseif err == "no_weapon" then
      cecho("<orange>[NebbieDash] Dig: keyword arma mancante (" .. (label or "?") .. ").\n")
    else
      cecho("<orange>[NebbieDash] Dig: personaggio non rilevato.\n")
    end
    return false
  end
  local name = NebbieDash.currentChar
  local data = NebbieDash.getCharData(name)
  local gen = NebbieDash.beginWeaponSwapGuard(data)
  NebbieDash.runCommandSequence(steps, NebbieDash.weaponSwapDelay)
  local timeout = (NebbieDash.weaponSwapDelay or 0.5) * #steps + 4.0
  tempTimer(timeout, function()
    NebbieDash.endWeaponSwapGuard(gen, true)
  end)
  -- Traccia cosa abbiamo in mano (come dadomud config.armaattuale).
  NebbieDash.digAutoState().currentWield = weaponKw
  return true
end

function NebbieDash.digAutoEquipTool()
  local st = NebbieDash.digAutoState()
  local name = NebbieDash.currentChar
  if not name then
    cecho("<orange>[NebbieDash] Nessun personaggio — attendi prompt o nchar.\n")
    return false
  end
  local data = NebbieDash.getCharData(name)
  NebbieDash.loadItemKeywords()
  local current = NebbieDash.currentWieldedKeyword(data)
  if current ~= "" then
    -- Stasha l'arma combat se non configurata esplicitamente.
    local pref = NebbieDash.prefs and NebbieDash.prefs.dig_combat
    pref = (pref or ""):match("^%s*(.-)%s*$") or ""
    if pref == "" then
      st.stashedCombat = current
    end
  end
  local tool = NebbieDash.digToolKeyword()
  local putAway = current
  if putAway == "" then putAway = st.currentWield end
  local ok = NebbieDash.digAutoRunSwap(tool, "dig_tool", {
    putAwayKw = (putAway ~= "" and not NebbieDash.keywordsOverlap(putAway, tool)) and putAway or nil,
  })
  if ok then
    st.armed = true
    st.active = false
    st.currentWield = tool
    NebbieDash.digAutoCancelRetry()
    cecho(string.format(
      "<green>[NebbieDash] Dig pronto: impugnato <yellow>%s<green>. Digita <yellow>dig<green> per avviare le automazioni.\n",
      tool))
    local combat = NebbieDash.digCombatKeyword()
    if combat ~= "" then
      cecho("<grey>[NebbieDash] Dig combat (umber): <white>" .. combat .. "\n")
    else
      cecho("<orange>[NebbieDash] Nessuna arma combat nota — imposta <yellow>ndig combat <kw><orange>.\n")
    end
  end
  return ok
end

function NebbieDash.digAutoRequestSanctuaryCheck()
  local st = NebbieDash.digAutoState()
  if not st.active then return end
  st.verifyingSanctuary = true
  st.quietAttrib = true
  send("att", false)
end

function NebbieDash.digAutoOnAttribFinished()
  local st = NebbieDash.digAutoState()
  if not st.verifyingSanctuary then return end
  st.verifyingSanctuary = false
  st.quietAttrib = false
  if not st.active then return end
  local name = NebbieDash.currentChar
  local data = name and NebbieDash.getCharData(name)
  local hasSanc = false
  if data and type(data.activeSpells) == "table" then
    for k, _ in pairs(data.activeSpells) do
      if tostring(k):lower() == "sanctuary" then
        hasSanc = true
        break
      end
    end
  end
  if hasSanc then
    send("dig", false)
  else
    local who = name or ""
    if who == "" then who = "me" end
    send("cast 'sanctuary' " .. who, false)
    tempTimer(2.0, function()
      local s = NebbieDash.digAutoState()
      if s.active then send("dig", false) end
    end)
  end
end

-- --- Trigger handlers (active, oppure armed→active al primo feedback MUD) ---

function NebbieDash.onDigGataLine()
  if not NebbieDash.digAutoEnsureActiveFromWorld() then return end
  NebbieDash.digAutoScheduleRetry()
end

function NebbieDash.onDigVeinDoneLine()
  if not NebbieDash.digAutoEnsureActiveFromWorld() then return end
  NebbieDash.digAutoCancelRetry()
  NebbieDash.playSystemOrConfiguredSound("dig_done", "dig_done")
  if type(NebbieDash.armGoldSpendExpected) == "function" then
    NebbieDash.armGoldSpendExpected("dig_vein", 8)
  end
  send("inv", false)
  NebbieDash.digAutoRunVeinLoot()
end

function NebbieDash.onDigHumberInLine()
  if not NebbieDash.digAutoEnsureActiveFromWorld() then return end
  local st = NebbieDash.digAutoState()
  NebbieDash.digAutoCancelRetry()
  NebbieDash.playSystemOrConfiguredSound("humber", "humber")
  local combat = NebbieDash.digCombatKeyword()
  if combat == "" then
    cecho("<orange>[NebbieDash] Dig umber: manca arma combat (ndig combat <kw>).\n")
    return
  end
  -- Sempre rem+put del dig_tool (non solo se eq cache ha impugnato).
  local putAway = NebbieDash.digToolKeyword()
  if st.currentWield and st.currentWield ~= "" then
    putAway = st.currentWield
  end
  cecho("<orange>[NebbieDash] Dig umber: impugnato <yellow>" .. combat ..
    "<orange>, ripongo <yellow>" .. putAway .. "<orange>.\n")
  NebbieDash.digAutoRunSwap(combat, "dig_combat", { putAwayKw = putAway })
end

function NebbieDash.onDigHumberOutLine()
  if not NebbieDash.digAutoEnsureActiveFromWorld() then return end
  local st = NebbieDash.digAutoState()
  local who = NebbieDash.currentChar or ""
  if who ~= "" then
    send("cast 'heal' " .. who, false)
  end
  local tool = NebbieDash.digToolKeyword()
  -- Riponi arma combat, riprendi dig_tool (come dadomud armaattuale → dig).
  local putAway = NebbieDash.digCombatKeyword()
  if putAway == "" and st.currentWield and st.currentWield ~= "" then
    putAway = st.currentWield
  end
  cecho("<orange>[NebbieDash] Dig: umber morto — riprendo <yellow>" .. tool ..
    "<orange>, ripongo <yellow>" .. (putAway ~= "" and putAway or "?") .. "<orange>.\n")
  NebbieDash.digAutoRunSwap(tool, "dig_tool", {
    putAwayKw = (putAway ~= "" and putAway) or nil,
  })
  tempTimer((NebbieDash.weaponSwapDelay or 0.5) * 6 + 0.5, function()
    local s = NebbieDash.digAutoState()
    if not s.active then return end
    NebbieDash.digAutoRequestSanctuaryCheck()
  end)
end

function NebbieDash.onDigSancGoneLine()
  if not NebbieDash.digAutoEnsureActiveFromWorld() then return end
  NebbieDash.digAutoCancelRetry()
  NebbieDash.playSystemOrConfiguredSound("sanc_gone", "dig_warn")
  NebbieDash.digAutoRequestSanctuaryCheck()
end

function NebbieDash.onDigRefreshWarnLine()
  if not NebbieDash.digAutoEnsureActiveFromWorld() then return end
  local who = NebbieDash.currentChar or ""
  if who ~= "" then
    send("cast 'refresh' " .. who, false)
  end
end

function NebbieDash.onDigTrueSightGoneLine()
  if not NebbieDash.digAutoEnsureActiveFromWorld() then return end
  local who = NebbieDash.currentChar or ""
  if who ~= "" then
    send("cast 'true sight' " .. who, false)
  end
end

-- True se la riga frantumi riguarda un attrezzo da scavo (non uno scudo/arma
-- generica). Il MUD stampa "$p cade a terra in frantumi." con short desc
-- (es. "Piccone …" oppure "A mining pick …").
function NebbieDash.digLineLooksLikeBrokenTool(text, toolKw)
  local lower = NebbieDash.stripColors(tostring(text or "")):lower()
  if lower:find("piccone", 1, true) then return true end
  if lower:find("mining pick", 1, true) then return true end
  if lower:find("%f[%w]pick%f[%W]") then return true end
  if lower:find("%f[%w]pala%f[%W]") then return true end
  toolKw = ((toolKw or ""):match("^%s*(.-)%s*$") or ""):lower()
  if toolKw ~= "" and lower:find(toolKw, 1, true) then return true end
  return false
end

-- Dig senza tool in mano (skills.cpp): riprova get+wield dig_tool.
function NebbieDash.onDigNoToolLine()
  local st = NebbieDash.digAutoState()
  if not st.active and not st.armed then return end
  NebbieDash.digAutoCancelRetry()
  NebbieDash.playSystemOrConfiguredSound("dig_warn", "dig_warn")
  local tool = NebbieDash.digToolKeyword()
  cecho("<orange>[NebbieDash] Dig: manca attrezzo — prendo <yellow>" ..
    tool .. "<orange> dallo zaino.\n")
  local ok = NebbieDash.digAutoRunSwap(tool, "dig_tool", { handsEmpty = true })
  if not ok then
    NebbieDash.digAutoStop("nessun attrezzo disponibile — automine fermato.")
    return
  end
  if st.active then
    tempTimer((NebbieDash.weaponSwapDelay or 0.5) * 4 + 0.5, function()
      local s = NebbieDash.digAutoState()
      if not s.active then return end
      NebbieDash.digAutoRequestSanctuaryCheck()
    end)
  end
end

function NebbieDash.onDigPickBrokenLine()
  if not NebbieDash.digAutoEnsureActiveFromWorld() then return end
  local st = NebbieDash.digAutoState()
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  local tool = NebbieDash.digToolKeyword()
  if not NebbieDash.digLineLooksLikeBrokenTool(text, tool) then
    return
  end
  NebbieDash.digAutoCancelRetry()
  NebbieDash.playSystemOrConfiguredSound("dig_warn", "dig_warn")
  -- Mani gia' vuote: solo get+wield (niente rem/put stale). Pulisci cache impugnato.
  local name = NebbieDash.currentChar
  if name and type(NebbieDash.patchCachedEqLocation) == "function" then
    local data = NebbieDash.getCharData(name)
    if data and data.eqUpdated then
      NebbieDash.patchCachedEqLocation(data, "impugnato", nil)
    end
  end
  cecho("<orange>[NebbieDash] Dig: piccone in frantumi — prendo <yellow>" ..
    tool .. "<orange> dallo zaino.\n")
  NebbieDash.digAutoRunSwap(tool, "dig_tool", { handsEmpty = true })
  tempTimer((NebbieDash.weaponSwapDelay or 0.5) * 4 + 0.5, function()
    local s = NebbieDash.digAutoState()
    if not s.active then return end
    NebbieDash.digAutoRequestSanctuaryCheck()
  end)
end

function NebbieDash.teardownDigAutomineTriggers()
  for _, id in ipairs(NebbieDash._digTrigIds or {}) do
    if id then pcall(function() killTrigger(id) end) end
  end
  NebbieDash._digTrigIds = {}
  if NebbieDash._digAliasId then
    pcall(function() killAlias(NebbieDash._digAliasId) end)
    NebbieDash._digAliasId = nil
  end
end

function NebbieDash.installDigAutomineTriggers()
  NebbieDash.teardownDigAutomineTriggers()
  NebbieDash._digTrigIds = {}
  if type(tempTrigger) == "function" then
    local function add(pat, code)
      local id = tempTrigger(pat, code)
      if id then table.insert(NebbieDash._digTrigIds, id) end
    end
    add("Fai una mossa maldestra e non riesci a scavare.",
      [[NebbieDash.onDigGataLine()]])
    add("fondo trovi qualcosa.",
      [[NebbieDash.onDigGataLine()]])
    add("Qui non si riesce piu' a scavare, il filone sembra esaurito!",
      [[NebbieDash.onDigVeinDoneLine()]])
    add("ACCIDENTI!!! Qualcosa si muove nel punto in cui hai scavato!",
      [[NebbieDash.onDigHumberInLine()]])
    add("Il tuo sangue si gela al grido di morte di Un umber hulk.",
      [[NebbieDash.onDigHumberOutLine()]])
    add("L'aura bianca che ti circondava svanisce.",
      [[NebbieDash.onDigSancGoneLine()]])
    add("L'aura bianca che ti circonda inizia a diventare meno intensa.",
      [[NebbieDash.onDigRefreshWarnLine()]])
    add("La tua visione torna normale.",
      [[NebbieDash.onDigTrueSightGoneLine()]])
    -- skills.cpp do_miner senza tool in mano
    add("Forse usando l'attrezzo adatto",
      [[NebbieDash.onDigNoToolLine()]])
    -- fight.cpp MakeScrap: "$p cade a terra in frantumi." (Piccone / A mining pick / …)
    add("cade a terra in frantumi",
      [[NebbieDash.onDigPickBrokenLine()]])
  end
  -- Alias dedicato: send() da script/altri alias spesso NON alza
  -- sysDataSendRequest, quindi active restava false dopo un dig "riuscito".
  if type(tempAlias) == "function" then
    NebbieDash._digAliasId = tempAlias([[^dig$]], [[
      NebbieDash.digAutoActivateFromDigCommand()
      send("dig", false)
    ]])
  end
end

function NebbieDash.printDigHelp()
  cecho("<cyan>[NebbieDash] ndig — automine (dig / miniera)\n")
  cecho("<yellow>  ndig<white>                 Impugna dig_tool dallo zaino (armed).\n")
  cecho("<yellow>  dig<white>                  Attiva automine (alias/send/feedback MUD).\n")
  cecho("<yellow>  ndig off<white>             Ferma automine e ripristina dig_combat.\n")
  cecho("<yellow>  ndig status<white>          Stato, tool, combat, suoni.\n")
  cecho("<yellow>  ndig testsound [kind]<white> Prova humber/dig_done/dig_warn (mac: afplay).\n")
  cecho("<yellow>  ndig tool <kw><white>       Keyword attrezzo (default: pic).\n")
  cecho("<yellow>  ndig combat <kw><white>     Arma umber (get+wield, put dig_tool in zaino).\n")
  cecho("<yellow>  ndig loot / ndigloot<white> Ricarica nebbie-dig-loot.txt.\n")
  cecho("<grey>  Piccone rotto ($p in frantumi) → nuovo tool. Fame/sete non si pesta sullo zaino.\n")
  cecho("<grey>  Filone esaurito → inv + loot zaino + drop 1 coin.\n")
  cecho("<grey>  Elenco completo: <yellow>nhelp<grey> (sezione Dig / miniera).\n")
end

function NebbieDash.cmdDig(argStr)
  argStr = (argStr or ""):match("^%s*(.-)%s*$") or ""
  local mode, rest = argStr:match("^(%S+)%s*(.-)%s*$")
  mode = (mode or ""):lower()
  rest = rest or ""

  if mode == "help" or mode == "?" then
    NebbieDash.printDigHelp()
    return
  end
  if mode == "" or mode == "on" or mode == "start" or mode == "equip" then
    NebbieDash.digAutoEquipTool()
    return
  end
  if mode == "off" or mode == "stop" then
    NebbieDash.digAutoStop("disattivato.")
    return
  end
  if mode == "loot" or mode == "lootreload" then
    NebbieDash.cmdReloadDigLoot()
    return
  end
  if mode == "status" or mode == "info" then
    local st = NebbieDash.digAutoState()
    cecho(string.format(
      "<green>[NebbieDash] Dig: armed=%s active=%s tool=<white>%s<green> combat=<white>%s<green> retry=%ds\n",
      tostring(st.armed), tostring(st.active),
      NebbieDash.digToolKeyword(),
      NebbieDash.digCombatKeyword() ~= "" and NebbieDash.digCombatKeyword() or "(none)",
      NebbieDash.digRetrySec()))
    local hum = NebbieDash.resolveSystemSound("humber")
    local done = NebbieDash.resolveSystemSound("dig_done")
    cecho("<grey>[NebbieDash] Suono sistema humber: " ..
      (hum or "(non trovato)") .. "\n")
    cecho("<grey>[NebbieDash] Suono sistema dig_done: " ..
      (done or "(non trovato)") .. "\n")
    cecho("<grey>[NebbieDash] OS=" .. tostring(NebbieDash.detectHostOs()) ..
      " — prova: <yellow>ndig testsound humber\n")
    return
  end
  if mode == "testsound" or mode == "testsounds" or mode == "sound" then
    NebbieDash.cmdDigTestSound(rest)
    return
  end
  if mode == "tool" then
    if rest == "" then
      cecho("<orange>[NebbieDash] Uso: ndig tool <keyword>  (attuale: " ..
        NebbieDash.digToolKeyword() .. ")\n")
      return
    end
    NebbieDash.prefs = NebbieDash.prefs or {}
    NebbieDash.prefs.dig_tool = rest
    if type(NebbieDash.savePreferencesFile) == "function" then
      pcall(NebbieDash.savePreferencesFile)
    end
    cecho("<green>[NebbieDash] dig_tool = <white>" .. rest .. "\n")
    return
  end
  if mode == "combat" then
    if rest == "" then
      cecho("<orange>[NebbieDash] Uso: ndig combat <keyword>  (attuale: " ..
        (NebbieDash.digCombatKeyword() ~= "" and NebbieDash.digCombatKeyword() or "(none)") .. ")\n")
      return
    end
    NebbieDash.prefs = NebbieDash.prefs or {}
    NebbieDash.prefs.dig_combat = rest
    NebbieDash.digAutoState().stashedCombat = rest
    if type(NebbieDash.savePreferencesFile) == "function" then
      pcall(NebbieDash.savePreferencesFile)
    end
    cecho("<green>[NebbieDash] dig_combat = <white>" .. rest .. "\n")
    return
  end
  NebbieDash.printDigHelp()
end


function NebbieDash.cmdUsa(argStr)
  local name = NebbieDash.currentChar
  if not name then
    cecho("<orange>[NebbieDash] Nessun personaggio rilevato — attendi il prompt o usa nchar.\n")
    return
  end
  argStr = (argStr or ""):match("^%s*(.-)%s*$")
  if argStr == "" then
    cecho("<orange>[NebbieDash] Uso: usa <parola-chiave> (es. usa redentore)\n")
    return
  end
  local data = NebbieDash.getCharData(name)
  local target = NebbieDash.resolveWeaponTargetFromArg(data, argStr)
  target.userKeyword = argStr
  NebbieDash.runWeaponSwap(target)
end

-- Legacy: indice pannello armi rimosso — usa cmdUsa con keyword.
function NebbieDash.cmdSwapWeapon(idx)
  local name = NebbieDash.currentChar
  if not name then return end
  local data = NebbieDash.getCharData(name)
  local target = data.weapons and data.weapons[idx]
  if target then NebbieDash.runWeaponSwap(target) end
end

-- ---------------------------------------------------------------------------
-- Fame/sete: macro configurabile per personaggio (2026-08-10).
-- Testi REALI forniti dall'utente per il trigger: "Hai Fame." / "Hai sete."
-- (nota le maiuscole diverse: "Fame" con la F maiuscola, "sete" tutto
-- minuscolo — copiate esattamente cosi' dall'utente, non uniformate).
--
-- A differenza di loot/disarmo, qui la sequenza di comandi VARIA per
-- personaggio in un modo che non si puo' derivare automaticamente (l'utente
-- lo dice esplicitamente: "o variazioni a seconda del personaggio") — solo
-- la parola chiave dello ZAINO (slot "sulla schiena") si puo' derivare
-- automaticamente dal pannello equip, col resto della sequenza (es. il nome
-- dell'oggetto da bere dentro lo zaino) che resta specifico del personaggio
-- e va scritto a mano. Per questo si usa un file di configurazione (stesso
-- principio degli speedwalk) con un segnaposto "{zaino}" che viene
-- sostituito con la parola chiave derivata al momento dell'esecuzione.
-- ---------------------------------------------------------------------------
NebbieDash.autoFeed = true
NebbieDash.hungerMacros = {}

function NebbieDash.hungerMacrosPath()
  return NebbieDash.configPath("nebbie-hunger-macros.txt")
end

function NebbieDash.ensureHungerMacrosFile()
  local path = NebbieDash.hungerMacrosPath()
  if type(io.exists) == "function" and io.exists(path) then return end
  local f = io.open(path, "w")
  if not f then return end
  f:write(
    "# File di configurazione fame/sete — nebbie-complete-dashboard-package\n" ..
    "#\n" ..
    "# Una riga per personaggio, formato:\n" ..
    "#   NomePersonaggio: comando1, comando2, ...\n" ..
    "#\n" ..
    "# Scatta quando il gioco mostra \"Hai Fame.\" o \"Hai sete.\" (se\n" ..
    "# nautofeed e' attivo, default si).\n" ..
    "#\n" ..
    "# Il segnaposto {zaino} viene sostituito automaticamente con la parola\n" ..
    "# chiave dell'oggetto nello slot \"sulla schiena\" del personaggio (letta\n" ..
    "# dal pannello equip, non serve scriverla a mano e non serve conoscerla\n" ..
    "# in anticipo).\n" ..
    "#\n" ..
    "# Per ripetere un comando N volte, come nell'alias \".Ncomando\" digitato\n" ..
    "# in gioco, scrivi \".N comando\" come singolo passo (es. \".5 drink cornu\").\n" ..
    "#\n" ..
    "# Le righe che iniziano con # e le righe vuote vengono ignorate.\n" ..
    "# Dopo aver modificato questo file, digita 'nhungermacros' in gioco per\n" ..
    "# ricaricarlo senza dover riavviare Mudlet.\n" ..
    "#\n" ..
    "# Esempio (rimuovi il # iniziale e adatta al tuo personaggio/oggetto):\n" ..
    "# Mirari: rem {zaino}, get cornucopia {zaino}, .5 drink cornu, put cornu {zaino}, wear {zaino}\n"
  )
  f:close()
end

function NebbieDash.parseHungerMacroLine(rawLine)
  local line2 = rawLine:match("^%s*(.-)%s*$")
  if line2 == "" or line2:sub(1, 1) == "#" then return nil end
  local name, macro = line2:match("^([^:]+):%s*(.+)$")
  if not name then return nil end
  return name:match("^%s*(.-)%s*$"), macro:match("^%s*(.-)%s*$")
end

function NebbieDash.loadHungerMacros()
  NebbieDash.ensureHungerMacrosFile()
  NebbieDash.hungerMacros = {}
  local path = NebbieDash.hungerMacrosPath()
  local f = io.open(path, "r")
  if not f then return end
  for rawLine in f:lines() do
    local name, macro = NebbieDash.parseHungerMacroLine(rawLine)
    if name then NebbieDash.hungerMacros[name] = macro end
  end
  f:close()
end

function NebbieDash.cmdReloadHungerMacros()
  NebbieDash.loadHungerMacros()
  local count = 0
  for _ in pairs(NebbieDash.hungerMacros) do count = count + 1 end
  cecho("<green>[NebbieDash] Macro fame/sete ricaricate (" .. count .. ") da " .. NebbieDash.hungerMacrosPath() .. "\n")
end

-- Come cmdRepeat, ma per un singolo "passo" dentro una macro piu' ampia:
-- se il passo inizia con ".N " lo espande in N copie del comando che segue,
-- altrimenti lo lascia come singolo passo. Usata per interpretare la stessa
-- sintassi ".Ncomando"/".N comando" anche dentro le macro fame/sete, senza
-- passare dall'alias di Mudlet (che intercetta solo l'input digitato
-- dall'utente, non i comandi inviati via script).
function NebbieDash.expandMacroSteps(macroStr)
  local steps = {}
  for rawStep in (macroStr or ""):gmatch("[^,]+") do
    local step = rawStep:match("^%s*(.-)%s*$")
    if step ~= "" then
      local count, cmd = step:match("^%.(%d+)%s*(.+)$")
      if count then
        count = tonumber(count)
        for _ = 1, count do table.insert(steps, cmd) end
      else
        table.insert(steps, step)
      end
    end
  end
  return steps
end

-- Trova la parola chiave dell'oggetto nello slot "sulla schiena" (lo zaino)
-- per il personaggio attivo, usando lo stesso pannello equip gia'
-- sincronizzato (nessuna chiamata aggiuntiva al gioco). Vuota se non c'e'
-- nulla in quello slot o l'equip non e' mai stato sincronizzato.
function NebbieDash.findBackpackKeywords(data)
  if not data or not data.eqUpdated then return "", false end
  for _, row in ipairs(NebbieDash.buildEquipRows(data)) do
    if not row.empty and row.location == "sulla schiena" then
      return NebbieDash.resolveItemKeywords(row.item)
    end
  end
  return "", false
end

-- Parola chiave stabile per {zaino} nelle macro fame/sete (rem/get/put/wear).
function NebbieDash.macroBackpackKeywordFromPhrase(phrase, isOverride)
  if not phrase or phrase == "" then return "" end
  if isOverride then return phrase end
  local kw = NebbieDash.pickItemCommandKeyword(phrase, false, {})
  if kw and kw ~= "" then return kw end
  return NebbieDash.lastKeyword(phrase)
end

function NebbieDash.refreshHungerBackKeywordFromEq(data, force)
  if not data or not data.eqUpdated then return end
  if not force and data.hungerBackKeyword and data.hungerBackKeyword ~= "" then return end
  local phrase, isOverride = NebbieDash.findBackpackKeywords(data)
  local kw = NebbieDash.macroBackpackKeywordFromPhrase(phrase, isOverride)
  if kw ~= "" then
    data.hungerBackKeyword = kw
  end
end

function NebbieDash.resolveMacroBackpackKeyword(data)
  if not data then return "" end
  if data.hungerBackKeyword and data.hungerBackKeyword ~= "" then
    return data.hungerBackKeyword
  end
  local phrase, isOverride = NebbieDash.findBackpackKeywords(data)
  if phrase == "" then return "" end
  local kw = NebbieDash.macroBackpackKeywordFromPhrase(phrase, isOverride)
  if kw ~= "" then
    data.hungerBackKeyword = kw
    NebbieDash.saveStore()
  end
  return kw
end

-- Il "{zaino}" sostituito e' l'ULTIMA parola chiave estratta (tipicamente il
-- nome proprio dell'oggetto, es. "Korred"), non tutta la frase multi-parola:
-- test in gioco (2026-08-10) hanno mostrato che passare la frase intera
-- ("borsa inesauribile korred") a `wear` confonde il parser del MUD, che
-- interpreta l'ultima parola aggiuntiva come una posizione del corpo
-- invece che come parte della descrizione dell'oggetto (risposta osservata:
-- "Non puoi indossare nulla su un inesauribile."). L'esempio originale
-- fornito dall'utente usava comunque una singola parola ("korred"), non la
-- frase completa. Usata solo come ULTIMA risorsa se non c'e' un override
-- nel file nebbie-item-keywords.txt (vedi sotto).
function NebbieDash.lastKeyword(phrase)
  local last = nil
  for word in (phrase or ""):gmatch("%S+") do last = word end
  return last or ""
end

function NebbieDash.pickItemCommandKeyword(phrase, isOverride, avoidPhrases)
  phrase = (phrase or ""):match("^%s*(.-)%s*$") or ""
  if phrase == "" then return "" end
  if isOverride then return phrase end
  local last = NebbieDash.lastKeyword(phrase)
  for _, avoid in ipairs(avoidPhrases or {}) do
    if avoid and avoid ~= "" and NebbieDash.keywordsOverlap(last, avoid) then
      return phrase
    end
  end
  if last ~= "" then return last end
  return phrase
end

function NebbieDash.runCommandSequence(steps, delaySec)
  delaySec = delaySec or NebbieDash.weaponSwapDelay or 0.5
  for i, cmd in ipairs(steps or {}) do
    tempTimer(delaySec * (i - 1), function() send(cmd, false) end)
  end
end

function NebbieDash.buildWeaponSwapSteps(data, target)
  local backPhrase, backOverride = NebbieDash.findBackpackKeywords(data)
  if backPhrase == "" then return nil, "no_backpack" end
  local weaponKw = NebbieDash.resolveWeaponSwapKeyword(target)
  weaponKw = (weaponKw or ""):match("^%s*(.-)%s*$")
  if weaponKw == "" then return nil, "no_weapon" end
  local wieldPhrase = NebbieDash.currentWieldedKeyword(data)
  local wieldConfirmed = wieldPhrase ~= "" and data.eqUpdated
  local backKw = NebbieDash.macroBackpackKeywordFromPhrase(backPhrase, backOverride)
  local wieldKw = ""
  if wieldConfirmed then
    local wieldItem = nil
    for _, row in ipairs(NebbieDash.buildEquipRows(data)) do
      if not row.empty and row.location == "impugnato" then
        wieldItem = row.item
        break
      end
    end
    if wieldItem then
      local resolved, isOv = NebbieDash.resolveItemKeywords(wieldItem)
      wieldKw = NebbieDash.macroBackpackKeywordFromPhrase(resolved, isOv)
    else
      wieldKw = NebbieDash.macroBackpackKeywordFromPhrase(wieldPhrase, false)
    end
  end

  local steps = {}
  table.insert(steps, "rem " .. backKw)
  table.insert(steps, "get " .. weaponKw .. " " .. backKw)
  if wieldConfirmed and wieldKw ~= "" and not NebbieDash.keywordsOverlap(wieldKw, weaponKw) then
    table.insert(steps, "rem " .. wieldKw)
  end
  table.insert(steps, "wield " .. weaponKw)
  if wieldConfirmed and wieldKw ~= "" and not NebbieDash.keywordsOverlap(wieldKw, weaponKw) then
    table.insert(steps, "put " .. wieldKw .. " " .. backKw)
  end
  table.insert(steps, "wear " .. backKw)
  return steps, nil
end

-- ---------------------------------------------------------------------------
-- Parole chiave per oggetto, condivise tra TUTTI i personaggi (2026-08-10).
-- L'euristica automatica (extractItemKeywords, sopra) funziona per alcuni
-- oggetti ma non per altri (es. l'utente ha confermato che passare tutte le
-- parole non-stopword di "Borsa Inesauribile dei Korred" a `wear` confonde
-- il gioco), e l'utente segnala che l'oggetto da cui prendere la cornucopia
-- "potrà cambiare" nel tempo. Invece di indovinare, l'utente puo' scrivere
-- QUI la parola chiave esatta e verificata per ogni oggetto per nome
-- (indipendente dal personaggio, quindi condivisa tra tutti — un dato oggetto
-- ha sempre le stesse parole chiave in game, non cambia da personaggio a
-- personaggio). Se un oggetto non ha una riga qui, si ricade sull'euristica
-- automatica (extractItemKeywords).
-- ---------------------------------------------------------------------------
NebbieDash.itemKeywordOverrides = {}

function NebbieDash.itemKeywordsPath()
  return NebbieDash.configPath("nebbie-item-keywords.txt")
end

function NebbieDash.ensureItemKeywordsFile()
  local path = NebbieDash.itemKeywordsPath()
  if type(io.exists) == "function" and io.exists(path) then return end
  local f = io.open(path, "w")
  if not f then return end
  f:write(
    "# File di parole chiave per oggetto — nebbie-complete-dashboard-package\n" ..
    "#\n" ..
    "# Una riga per oggetto, formato:\n" ..
    "#   Nome esatto dell'oggetto (come mostrato in eq): parola chiave da usare\n" ..
    "#\n" ..
    "# Vale per TUTTI i personaggi (un dato oggetto ha sempre le stesse parole\n" ..
    "# chiave in game). Usata per: recupero disarmo, {zaino} fame/sete,\n" ..
    "# **cambio arma** (alias usa), zaino sulla schiena.\n" ..
    "# Nome a sinistra: testo come in `eq` (senza parentesi condizione/alone)\n" ..
    "# oppure una parola distintiva contenuta nel nome (es. flamberga).\n" ..
    "# l'estrazione automatica (rimozione di articoli/preposizioni italiane)\n" ..
    "# come prima — questo file serve solo per i casi in cui NON funziona.\n" ..
    "#\n" ..
    "# Le righe che iniziano con # e le righe vuote vengono ignorate.\n" ..
    "# Dopo aver modificato questo file, digita 'nitemkeywords' in gioco per\n" ..
    "# ricaricarlo senza dover riavviare Mudlet.\n" ..
    "#\n" ..
    "# Esempi (rimuovi il # iniziale e adatta ai tuoi oggetti):\n" ..
    "# Borsa Inesauribile dei Korred: korred\n" ..
    "# la Flamberga di Boris: flamberga boris\n" ..
    "# flamberga: flamberga boris\n" ..
    "# It's a Beautiful Day: beautiful\n" ..
    "# nordagh: nordagh\n"
  )
  f:close()
end

function NebbieDash.parseItemKeywordLine(rawLine)
  local line2 = rawLine:match("^%s*(.-)%s*$")
  if line2 == "" or line2:sub(1, 1) == "#" then return nil end
  local itemName, keywords = line2:match("^([^:]+):%s*(.+)$")
  if not itemName then return nil end
  itemName = itemName:match("^%s*(.-)%s*$"):lower()
  keywords = keywords:match("^%s*(.-)%s*$"):lower()
  if itemName == "" or keywords == "" then return nil end
  return itemName, keywords
end

function NebbieDash.loadItemKeywords()
  NebbieDash.ensureItemKeywordsFile()
  NebbieDash.itemKeywordOverrides = {}
  local path = NebbieDash.itemKeywordsPath()
  local f = io.open(path, "r")
  if not f then return end
  for rawLine in f:lines() do
    local itemName, keywords = NebbieDash.parseItemKeywordLine(rawLine)
    if itemName then NebbieDash.itemKeywordOverrides[itemName] = keywords end
  end
  f:close()
end

function NebbieDash.cmdReloadItemKeywords()
  NebbieDash.loadItemKeywords()
  local count = 0
  for _ in pairs(NebbieDash.itemKeywordOverrides) do count = count + 1 end
  cecho("<green>[NebbieDash] Parole chiave oggetti ricaricate (" .. count .. ") da " .. NebbieDash.itemKeywordsPath() .. "\n")
end

-- Punto unico usato da disarmo e macro fame/sete per ottenere le parole
-- chiave di un oggetto: preferisce l'override esplicito dal file (se
-- presente), altrimenti ricade sull'euristica automatica. Il secondo valore
-- di ritorno indica se e' stato usato un override esplicito (utile per
-- decidere se applicare ulteriori restrizioni euristiche, es. lastKeyword).
function NebbieDash.findItemKeywordOverride(itemName)
  local stripped = NebbieDash.stripItemParentheticals(itemName or ""):lower():match("^%s*(.-)%s*$")
  if stripped == "" then return nil end
  local overrides = NebbieDash.itemKeywordOverrides or {}
  if overrides[stripped] then return overrides[stripped] end
  local raw = (itemName or ""):lower():match("^%s*(.-)%s*$")
  if overrides[raw] then return overrides[raw] end
  -- Match parziale: es. riga "flamberga: flamberga boris" vale per "La Flamberga di Boris".
  local bestKw, bestLen = nil, 0
  for pat, kw in pairs(overrides) do
    if #pat >= 3 and stripped:find(pat, 1, true) and #pat > bestLen then
      bestKw, bestLen = kw, #pat
    end
  end
  return bestKw
end

function NebbieDash.resolveItemKeywords(itemName)
  local stripped = NebbieDash.stripItemParentheticals(itemName)
  local override = NebbieDash.findItemKeywordOverride(itemName)
  if override then return override, true end
  return NebbieDash.extractItemKeywords(stripped), false
end

function NebbieDash.resolveWeaponSwapKeyword(target)
  if not target then return "" end
  local userKw = (target.userKeyword or ""):match("^%s*(.-)%s*$")
  if userKw ~= "" then
    local ov = NebbieDash.findItemKeywordOverride(userKw)
    if ov and ov ~= "" then return ov end
    local disp = (target.displayName or ""):match("^%s*(.-)%s*$")
    if disp ~= "" and disp:lower():find(userKw:lower(), 1, true) then
      local fromDisp = select(1, NebbieDash.resolveItemKeywords(disp))
      if fromDisp ~= "" then return fromDisp end
    end
    if userKw:find("%s") then return userKw end
    return userKw
  end
  local disp = (target.displayName or target.keyword or ""):match("^%s*(.-)%s*$")
  if disp ~= "" then
    local fromDisp, isOverride = NebbieDash.resolveItemKeywords(disp)
    if fromDisp ~= "" then return fromDisp end
  end
  local idKw = (target.keyword or ""):match("^%s*(.-)%s*$")
  if idKw ~= "" then
    local fromId, isOverrideId = NebbieDash.resolveItemKeywords(idKw)
    if isOverrideId and fromId ~= "" then return fromId end
    if target.type then return idKw end
  end
  return idKw
end

function NebbieDash.runHungerMacro()
  local name = NebbieDash.currentChar
  if not name then return end
  if NebbieDash._hungerMacroBusy then
    NebbieDash._hungerMacroPending = true
    return
  end
  -- Non togliere lo zaino mentre dig/cambio arma lo sta usando.
  if NebbieDash._weaponSwapBusy then
    NebbieDash._hungerMacroPending = true
    return
  end
  local macro = NebbieDash.hungerMacros[name]
  if not macro then
    cecho("<orange>[NebbieDash] Nessuna macro fame/sete configurata per " .. name ..
      " — scrivila in " .. NebbieDash.hungerMacrosPath() .. " poi digita <yellow>nhungermacros<orange>.\n")
    return
  end
  local data = NebbieDash.getCharData(name)
  local backpackKeyword = NebbieDash.resolveMacroBackpackKeyword(data)
  if backpackKeyword == "" then
    cecho("<orange>[NebbieDash] Fame/sete: slot «sulla schiena» vuoto o equip non sincronizzato — <yellow>neq<orange> poi riprova.\n")
    return
  end
  local substituted = macro:gsub("{zaino}", backpackKeyword)
  local steps = NebbieDash.expandMacroSteps(substituted)
  if #steps == 0 then return end
  NebbieDash._hungerMacroBusy = true
  NebbieDash._hungerMacroBusySince = os.time()
  local delay = NebbieDash.speedwalkDelay or 0.5
  for i, cmd in ipairs(steps) do
    tempTimer(delay * (i - 1), function() send(cmd, false) end)
  end
  tempTimer(delay * (#steps - 1) + 1.0, function()
    NebbieDash._hungerMacroBusy = false
    NebbieDash._hungerMacroBusySince = nil
    if type(NebbieDash.digAutoFlushPendingSwap) == "function" then
      NebbieDash.digAutoFlushPendingSwap()
    end
    if NebbieDash._hungerMacroPending then
      NebbieDash._hungerMacroPending = false
      tempTimer(0.35, function() NebbieDash.runHungerMacro() end)
    end
  end)
end

-- Fame e sete arrivano spesso su due righe consecutive: un solo avvio macro (debounce
-- breve), non un cooldown di secondi che blocca la fame successiva nella stessa sessione.
function NebbieDash.onHungerThirstLine()
  if not NebbieDash.autoFeed then return end
  if NebbieDash._hungerDebounceTimer and type(killTimer) == "function" then
    pcall(killTimer, NebbieDash._hungerDebounceTimer)
  end
  NebbieDash._hungerDebounceTimer = tempTimer(0.1, function()
    NebbieDash._hungerDebounceTimer = nil
    NebbieDash.runHungerMacro()
  end)
end

function NebbieDash.enforceTriggerHygiene()
  -- Stesso sessione, nessun update: a volte restano attivi trigger "catch-all" (^)
  -- (eq/attrib/batch) o il lock fame bloccato — tappa il resto o sembra tutto morto.
  if not NebbieDash._eqCapture and NebbieDash._eqLineTrig then
    pcall(disableTrigger, NebbieDash._eqLineTrig)
  end
  if not NebbieDash._attribCapture and NebbieDash._attribLineTrig then
    pcall(disableTrigger, NebbieDash._attribLineTrig)
  end
  if not NebbieDash._identCapture and NebbieDash._identLineTrig then
    pcall(disableTrigger, NebbieDash._identLineTrig)
  end
  if not NebbieDash._knowCapture and NebbieDash._knowLineTrig then
    pcall(disableTrigger, NebbieDash._knowLineTrig)
  end
  if not NebbieDash._batch or not NebbieDash._batch.active then
    NebbieDash.batchDisableLineCapture()
  end
  if not NebbieDash._groupCheckActive then
    if NebbieDash._groupSoloTrig then pcall(disableTrigger, NebbieDash._groupSoloTrig) end
    if NebbieDash._groupHeaderTrig then pcall(disableTrigger, NebbieDash._groupHeaderTrig) end
  end
  if NebbieDash._eqCapture and NebbieDash._eqCaptureStartedAt then
    if os.time() - NebbieDash._eqCaptureStartedAt > 12 then
      NebbieDash.finishEqCapture()
    end
  end
  if NebbieDash._attribCapture and NebbieDash._attribCaptureStartedAt then
    if os.time() - NebbieDash._attribCaptureStartedAt > 12 then
      NebbieDash.finishAttribCapture()
    end
  end
  if NebbieDash._identCapture and NebbieDash._identCapture.startedAt then
    if os.time() - NebbieDash._identCapture.startedAt > 12 then
      NebbieDash.finishIdentArchiveCapture()
    end
  end
  if NebbieDash._knowCapture and NebbieDash._knowCapture.startedAt then
    if os.time() - NebbieDash._knowCapture.startedAt > 12 then
      NebbieDash.finishKnowArchiveCapture()
    end
  end
  if NebbieDash._hungerMacroBusy and NebbieDash._hungerMacroBusySince then
    if os.time() - NebbieDash._hungerMacroBusySince > 30 then
      NebbieDash._hungerMacroBusy = false
      NebbieDash._hungerMacroBusySince = nil
    end
  end
end

function NebbieDash.cmdReinstallTriggers()
  NebbieDash.installTriggers()
  if type(NebbieDash.installSigilliAliases) == "function" then  -- pragma: allowlist secret
    NebbieDash.installSigilliAliases()  -- pragma: allowlist secret
  end
  cecho("<green>[NebbieDash] Trigger (e alias nsigilli) reinstallati ("  -- pragma: allowlist secret
    .. (NebbieDash.version or "?") .. ").\n")  -- pragma: allowlist secret
end

-- Mudlet non elimina i Key del package quando cambiano nome (es. 1.15.47 num/nav → 1.15.48).
-- Restano duplicati in cima all'albero Keys e sotto nebbie-complete-dashboard-package.
function NebbieDash.killKeysByName(name)
  if not name or name == "" then return 0 end
  local removed = 0
  if type(findItems) == "function" then
    local ok, ids = pcall(function() return findItems(name, "key", true) end)
    if ok and type(ids) == "table" then
      for _, id in ipairs(ids) do
        if type(disableKey) == "function" then pcall(function() disableKey(id) end) end
        if type(killKey) == "function" then pcall(function() killKey(id) end) end
        removed = removed + 1
      end
    end
  end
  if type(exists) == "function" and type(killKey) == "function" then
    local tries = 0
    while (exists(name, "key") or 0) > 0 and tries < 16 do
      pcall(function() killKey(name) end)
      tries = tries + 1
      removed = removed + 1
    end
  end
  return removed
end

function NebbieDash.purgeLegacyKeypadKeys(silent)
  local dirs = { "look", "north", "south", "east", "west", "up", "down" }
  local total = 0
  for _, d in ipairs(dirs) do
    total = total + NebbieDash.killKeysByName("nebbie-keypad " .. d .. " num")
    total = total + NebbieDash.killKeysByName("nebbie-keypad " .. d .. " nav")
  end
  if total > 0 and not silent then
    cecho("<yellow>[NebbieDash] Rimossi " .. total ..
      " tasti keypad legacy (duplicati num/nav da versioni ≤1.15.47).\n")
  end
  return total
end

function NebbieDash.cmdReinstallKeys()
  local n = NebbieDash.purgeLegacyKeypadKeys(false)
  if n == 0 then
    cecho("<grey>[NebbieDash] Nessun tasto legacy num/nav da rimuovere.\n")
  end
  cecho("<cyan>[NebbieDash] Tastierino <white>numerico<cyan> (Nebbie Keypad): 2/4/6/8 movimento, 5 look, 9/3 su/giù — <white>non<grey> le frecce della tastiera.\n")
  cecho("<grey>Num Lock <white>ON<grey>. Dopo aggiornamento: disattiva eventuali key «nav» vecchie in Mudlet → Keys.\n")
  cecho("<grey>Shortcut spell da command line (anche tasti numerici): file <white>nebbie-spell-shortcuts.txt<grey> — <yellow>nspellaliasesreload<grey>.\n")
  cecho("<grey>Reinstalla da: <white>" .. (NebbieDash.PACKAGE_UPDATE_URL or "?") .. "\n")
end

function NebbieDash.cmdSetAutoFeed(argStr)
  argStr = (argStr or ""):match("^%s*(.-)%s*$"):lower()
  if argStr == "on" then
    NebbieDash.autoFeed = true
  elseif argStr == "off" then
    NebbieDash.autoFeed = false
  else
    cecho("<orange>[NebbieDash] Uso: nautofeed <on|off> (attuale: " ..
      (NebbieDash.autoFeed and "on" or "off") .. ")\n")
    return
  end
  cecho("<green>[NebbieDash] Macro automatica fame/sete: " .. (NebbieDash.autoFeed and "on" or "off") .. ".\n")
end

function NebbieDash.cmdSetAutoLoot(argStr)
  argStr = (argStr or ""):match("^%s*(.-)%s*$"):lower()
  if argStr == "on" then
    NebbieDash.autoLoot = true
  elseif argStr == "off" then
    NebbieDash.autoLoot = false
  else
    cecho("<orange>[NebbieDash] Uso: nautoloot <on|off> (attuale: " ..
      (NebbieDash.autoLoot and "on" or "off") .. ")\n")
    return
  end
  cecho("<green>[NebbieDash] Loot automatico dopo ogni combattimento: " .. (NebbieDash.autoLoot and "on" or "off") .. ".\n")
end

-- Riga di conferma loot riuscito ("C'erano N monete."): shield su substring
-- fissa "C'erano" (vedi MUDLET-WIKI-NOTES.md §1 su shielding/costo dei
-- trigger), poi verifica precisa col pattern completo dentro l'handler.
-- Sempre attivo (costo trascurabile, stesso principio del trigger prompt
-- " M: " gia' presente): non richiede uno stato di "cattura" perche' e' una
-- riga singola e autosufficiente, a differenza dei blocchi eq/attrib.
function NebbieDash.onLootLine()
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  local amount = NebbieDash.parseLootCoinAmount(text)
  if not amount then return end
  cecho("<green>[NebbieDash] Bottino: " .. amount .. " monete.\n")
  if NebbieDash.autoSplit then
    NebbieDash.startSplitFlow(amount)
  end
end

-- Invia i due comandi di loot noti (cadavere normale + pile of bones): solo
-- uno dei due potra' avere successo per singolo cadavere, l'altro risponde
-- con un semplice "Non vedi nessun ..." innocuo che non fa scattare nulla.
function NebbieDash.cmdLoot()
  if NebbieDash._lootFlowActive then return end
  NebbieDash._lootFlowActive = true
  NebbieDash._lootFlowGen = (NebbieDash._lootFlowGen or 0) + 1
  local gen = NebbieDash._lootFlowGen
  if NebbieDash._lootPileTimer and type(killTimer) == "function" then
    pcall(killTimer, NebbieDash._lootPileTimer)
    NebbieDash._lootPileTimer = nil
  end
  send("get all.coin corp", false)
  NebbieDash._lootPileTimer = tempTimer(0.5, function()
    if NebbieDash._lootFlowGen ~= gen then return end
    NebbieDash._lootPileTimer = nil
    send("get all.coin pile", false)
    tempTimer(0.15, function()
      if NebbieDash._lootFlowGen == gen then
        NebbieDash._lootFlowActive = false
      end
    end)
  end)
end

-- Stesso watchdog "a inattivita'" gia' usato per le catture eq/attrib (vedi
-- armEqWatchdog): se ne' "But you are a member of no group" ne' "Your
-- group " arrivano entro pochi secondi (formato imprevisto, lag, ecc.), il
-- controllo si annulla da solo invece di lasciare i trigger di verifica
-- attivi per sempre.
function NebbieDash.armSplitWatchdog(gen)
  tempTimer(NebbieDash.captureTimeoutSec, function()
    if NebbieDash._groupCheckGen == gen and NebbieDash._groupCheckActive then
      NebbieDash.finishSplitFlow(false)
    end
  end)
end

-- Probe "group" prima dello split: da soli non inviamo split (richiesta utente).
-- Se un controllo e' GIA' in corso (loot ravvicinati), NON avviarne un secondo:
-- accumula l'importo; un solo "group", un solo split (somma) se sei in gruppo.
function NebbieDash.startSplitFlow(amount)
  amount = tonumber(amount)
  if not amount or amount <= 0 then return end
  if NebbieDash._groupCheckActive then
    NebbieDash._pendingSplitAmount = (NebbieDash._pendingSplitAmount or 0) + amount
    return
  end
  NebbieDash._pendingSplitAmount = amount
  NebbieDash._groupCheckActive = true
  NebbieDash._groupCheckGen = (NebbieDash._groupCheckGen or 0) + 1
  local gen = NebbieDash._groupCheckGen
  if NebbieDash._groupSoloTrig then pcall(enableTrigger, NebbieDash._groupSoloTrig) end
  if NebbieDash._groupHeaderTrig then pcall(enableTrigger, NebbieDash._groupHeaderTrig) end
  NebbieDash.armSplitWatchdog(gen)
  send("group", false)
end

function NebbieDash.finishSplitFlow(grouped)
  NebbieDash._groupCheckActive = false
  if NebbieDash._groupSoloTrig then pcall(disableTrigger, NebbieDash._groupSoloTrig) end
  if NebbieDash._groupHeaderTrig then pcall(disableTrigger, NebbieDash._groupHeaderTrig) end
  local amount = NebbieDash._pendingSplitAmount
  NebbieDash._pendingSplitAmount = nil
  if grouped and amount then
    NebbieDash.armGoldSpendExpected("autosplit", 3.5)
    send("split " .. tostring(amount), false)
    cecho("<green>[NebbieDash] Split automatico: " .. amount .. " monete.\n")
  elseif amount and not grouped then
    cecho("<grey>[NebbieDash] Nessuno split (non sei in gruppo).\n")
  end
end

function NebbieDash.onGroupSoloLine()
  if not NebbieDash._groupCheckActive then return end
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  if not NebbieDash.isGroupSoloLine(text) then return end
  NebbieDash.finishSplitFlow(false)
end

function NebbieDash.onGroupHeaderLine()
  if not NebbieDash._groupCheckActive then return end
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  if not NebbieDash.isGroupHeaderLine(text) then return end
  NebbieDash.finishSplitFlow(true)
end

function NebbieDash.cmdSetAutoSplit(argStr)
  argStr = (argStr or ""):match("^%s*(.-)%s*$"):lower()
  if argStr == "on" then
    NebbieDash.autoSplit = true
  elseif argStr == "off" then
    NebbieDash.autoSplit = false
  else
    cecho("<orange>[NebbieDash] Uso: nautosplit <on|off> (attuale: " ..
      (NebbieDash.autoSplit and "on" or "off") .. ")\n")
    return
  end
  cecho("<green>[NebbieDash] Split automatico dopo loot: " .. (NebbieDash.autoSplit and "on" or "off") .. ".\n")
end

-- ---------------------------------------------------------------------------
-- Group follow: segui il capo (riga con "(Head of group)") in portal / pool.
-- Capo aggiornato da ogni listing `group`; non dipende dal nome fisso.
-- Portal:  "<Nome> enters a misty portal, and vanishes!" → enter portal
-- Pool:    "<Nome> entra nella piscina. ..." → enter pool
-- ---------------------------------------------------------------------------
NebbieDash.groupFollow = true
NebbieDash.groupLeader = nil

-- "    Cataklisma      (Head of group) HP:99% ..."
function NebbieDash.parseGroupLeaderName(text)
  text = NebbieDash.stripColors(text or "")
  text = text:match("^%s*(.-)%s*$") or ""
  -- Capo = primo token della riga che contiene (Head of group).
  local name = text:match("^(%S+).-%([Hh]ead of [Gg]roup%)")
  if name and name ~= "" then return name end
  return nil
end

function NebbieDash.setGroupLeader(name, quiet)
  name = tostring(name or ""):match("^%s*(.-)%s*$") or ""
  if name == "" then
    NebbieDash.groupLeader = nil
    return
  end
  local prev = NebbieDash.groupLeader
  NebbieDash.groupLeader = name
  if not quiet and prev ~= name then
    cecho("<grey>[NebbieDash] Group follow: capo =<white>" .. name .. "\n")
  end
end

function NebbieDash.clearGroupLeader(quiet)
  if NebbieDash.groupLeader and not quiet then
    cecho("<grey>[NebbieDash] Group follow: nessun capo (fuori dal gruppo).\n")
  end
  NebbieDash.groupLeader = nil
end

function NebbieDash.groupFollowEnabled()
  return NebbieDash.groupFollow ~= false
end

function NebbieDash.groupFollowIsSelf(leader)
  local me = NebbieDash.currentChar
  if not me or me == "" or not leader then return false end
  return tostring(me):lower() == tostring(leader):lower()
end

function NebbieDash.groupFollowCanFire(leader)
  if not NebbieDash.groupFollowEnabled() then return false end
  if not leader or leader == "" then return false end
  if NebbieDash.groupFollowIsSelf(leader) then return false end
  local now = os.time()
  if NebbieDash._groupFollowAt and (now - NebbieDash._groupFollowAt) < 2 then
    return false
  end
  return true
end

function NebbieDash.groupFollowSend(cmd, leader, kind)
  if not NebbieDash.groupFollowCanFire(leader) then return false end
  NebbieDash._groupFollowAt = os.time()
  send(cmd, false)
  cecho(string.format(
    "<green>[NebbieDash] Group follow: <yellow>%s<green> (dopo <white>%s<green>, %s).\n",
    cmd, tostring(leader), tostring(kind or "?")))
  return true
end

function NebbieDash.onGroupLeaderSeenLine()
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  local name = NebbieDash.parseGroupLeaderName(text)
  if not name then return end
  NebbieDash.setGroupLeader(name, true)
end

function NebbieDash.onGroupFollowSoloLine()
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  if not NebbieDash.isGroupSoloLine(text) then return end
  NebbieDash.clearGroupLeader(true)
end

-- "<Nome> enters a misty portal, and vanishes!"
function NebbieDash.isGroupFollowPortalLine(text, leader)
  text = NebbieDash.stripColors(text or "")
  text = text:match("^%s*(.-)%s*$") or ""
  if not leader or leader == "" then return false end
  local esc = tostring(leader):gsub("(%W)", "%%%1")
  return text:match("^" .. esc .. " enters a misty portal, and vanishes!") ~= nil
end

-- "<Nome> entra nella piscina. Le acque colorate lo/la avvolgono inghiottendolo/a."
function NebbieDash.isGroupFollowPoolLine(text, leader)
  text = NebbieDash.stripColors(text or "")
  text = text:match("^%s*(.-)%s*$") or ""
  if not leader or leader == "" then return false end
  local esc = tostring(leader):gsub("(%W)", "%%%1")
  if text:match("^" .. esc .. " entra nella piscina%.") then return true end
  if text:find(leader, 1, true) and text:find("entra nella piscina", 1, true) then
    return true
  end
  return false
end

function NebbieDash.onGroupFollowPortalLine()
  local leader = NebbieDash.groupLeader
  if not leader then return end
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  if not NebbieDash.isGroupFollowPortalLine(text, leader) then return end
  NebbieDash.groupFollowSend("enter portal", leader, "portal")
end

function NebbieDash.onGroupFollowPoolLine()
  local leader = NebbieDash.groupLeader
  if not leader then return end
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  if not NebbieDash.isGroupFollowPoolLine(text, leader) then return end
  NebbieDash.groupFollowSend("enter pool", leader, "pool")
end

function NebbieDash.cmdGroupFollow(argStr)
  argStr = (argStr or ""):match("^%s*(.-)%s*$") or ""
  local mode = (argStr:match("^(%S+)") or ""):lower()
  if mode == "" or mode == "status" or mode == "info" then
    cecho(string.format(
      "<green>[NebbieDash] Group follow: <white>%s<green> capo=<white>%s\n",
      NebbieDash.groupFollowEnabled() and "on" or "off",
      tostring(NebbieDash.groupLeader or "(sconosciuto — digita group)")))
    cecho("<grey>  Portal → enter portal; piscina → enter pool. Capo = (Head of group).\n")
    return
  end
  if mode == "on" then
    NebbieDash.groupFollow = true
    NebbieDash.prefs = NebbieDash.prefs or {}
    NebbieDash.prefs.group_follow = true
    if type(NebbieDash.savePreferencesFile) == "function" then
      pcall(NebbieDash.savePreferencesFile)
    end
    cecho("<green>[NebbieDash] Group follow: on"
      .. (NebbieDash.groupLeader and (" (capo " .. NebbieDash.groupLeader .. ")") or " (digita group per il capo)")
      .. ".\n")
    return
  end
  if mode == "off" then
    NebbieDash.groupFollow = false
    NebbieDash.prefs = NebbieDash.prefs or {}
    NebbieDash.prefs.group_follow = false
    if type(NebbieDash.savePreferencesFile) == "function" then
      pcall(NebbieDash.savePreferencesFile)
    end
    cecho("<green>[NebbieDash] Group follow: off.\n")
    return
  end
  if mode == "refresh" or mode == "group" then
    send("group", false)
    cecho("<green>[NebbieDash] Group follow: chiedo group per aggiornare il capo.\n")
    return
  end
  cecho("<orange>[NebbieDash] Uso: ngroupfollow [on|off|status|refresh]\n")
end

-- ---------------------------------------------------------------------------
-- Sigilli → gt: quando compare "I sigilli cedono su ogni cumulo", manda
-- `gt <testo>` al gruppo. Testo e on/off in prefs (nsigilli / sigilli_gt*).
-- ---------------------------------------------------------------------------
NebbieDash.SIGILLI_GT_PHRASE = "I sigilli cedono su ogni cumulo"  -- pragma: allowlist secret
NebbieDash.sigilliGt = true  -- pragma: allowlist secret
NebbieDash.sigilliGtText = "sigilli cedono!"  -- pragma: allowlist secret

function NebbieDash.sigilliGtEnabled()  -- pragma: allowlist secret
  return NebbieDash.sigilliGt ~= false  -- pragma: allowlist secret
end

function NebbieDash.sigilliGtMessage()  -- pragma: allowlist secret
  local t = NebbieDash.sigilliGtText  -- pragma: allowlist secret
  if (not t or t == "") and NebbieDash.prefs then  -- pragma: allowlist secret
    t = NebbieDash.prefs.sigilli_gt_text  -- pragma: allowlist secret
  end
  t = tostring(t or ""):match("^%s*(.-)%s*$") or ""
  return t
end

-- La riga (dopo strip colori) DEVE COMINCIARE con la frase; non basta
-- che la contenga in mezzo.
function NebbieDash.isSigilliGtLine(text)  -- pragma: allowlist secret
  text = NebbieDash.stripColors(text or "")  -- pragma: allowlist secret
  -- Solo trim spazi iniziali (prompt/padding); la frase resta in testa.
  text = text:match("^%s*(.*)$") or ""
  local phrase = NebbieDash.SIGILLI_GT_PHRASE or "I sigilli cedono su ogni cumulo"  -- pragma: allowlist secret
  return text:sub(1, #phrase) == phrase
end

function NebbieDash.sigilliGtCanFire()  -- pragma: allowlist secret
  if not NebbieDash.sigilliGtEnabled() then return false end  -- pragma: allowlist secret
  local msg = NebbieDash.sigilliGtMessage()  -- pragma: allowlist secret
  if msg == "" then return false end
  local now = os.time()
  if NebbieDash._sigilliGtAt and (now - NebbieDash._sigilliGtAt) < 3 then  -- pragma: allowlist secret
    return false
  end
  return true
end

function NebbieDash.sigilliGtSend()  -- pragma: allowlist secret
  if not NebbieDash.sigilliGtCanFire() then return false end  -- pragma: allowlist secret
  local msg = NebbieDash.sigilliGtMessage()  -- pragma: allowlist secret
  NebbieDash._sigilliGtAt = os.time()  -- pragma: allowlist secret
  send("gt " .. msg, false)
  cecho("<green>[NebbieDash] Sigilli: inviato <yellow>gt " .. msg .. "\n")  -- pragma: allowlist secret
  return true
end

function NebbieDash.onSigilliGtLine()  -- pragma: allowlist secret
  local text = line or (type(getCurrentLine) == "function" and getCurrentLine()) or ""
  if not NebbieDash.isSigilliGtLine(text) then return end  -- pragma: allowlist secret
  NebbieDash.sigilliGtSend()  -- pragma: allowlist secret
end

function NebbieDash.cmdSigilliGt(argStr)  -- pragma: allowlist secret
  argStr = (argStr or ""):match("^%s*(.-)%s*$") or ""
  local mode, rest = argStr:match("^(%S+)%s*(.-)%s*$")
  mode = (mode or ""):lower()
  rest = rest or ""
  if mode == "" or mode == "status" or mode == "info" then
    cecho(string.format(
      "<green>[NebbieDash] Sigilli gt: <white>%s<green> testo=<white>%s\n",  -- pragma: allowlist secret
      NebbieDash.sigilliGtEnabled() and "on" or "off",  -- pragma: allowlist secret
      NebbieDash.sigilliGtMessage()))  -- pragma: allowlist secret
    cecho("<grey>  Trigger: riga che comincia con \"" .. (NebbieDash.SIGILLI_GT_PHRASE or "") ..  -- pragma: allowlist secret
      "\" → gt <testo>. Prefs sigilli_gt / sigilli_gt_text.\n")
    return
  end
  if mode == "on" then
    NebbieDash.sigilliGt = true  -- pragma: allowlist secret
    NebbieDash.prefs = NebbieDash.prefs or {}  -- pragma: allowlist secret
    NebbieDash.prefs.sigilli_gt = true  -- pragma: allowlist secret
    if type(NebbieDash.savePreferencesFile) == "function" then  -- pragma: allowlist secret
      pcall(NebbieDash.savePreferencesFile)  -- pragma: allowlist secret
    end
    cecho("<green>[NebbieDash] Sigilli gt: on (testo: " .. NebbieDash.sigilliGtMessage() .. ").\n")  -- pragma: allowlist secret
    return
  end
  if mode == "off" then
    NebbieDash.sigilliGt = false  -- pragma: allowlist secret
    NebbieDash.prefs = NebbieDash.prefs or {}  -- pragma: allowlist secret
    NebbieDash.prefs.sigilli_gt = false  -- pragma: allowlist secret
    if type(NebbieDash.savePreferencesFile) == "function" then  -- pragma: allowlist secret
      pcall(NebbieDash.savePreferencesFile)  -- pragma: allowlist secret
    end
    cecho("<green>[NebbieDash] Sigilli gt: off.\n")  -- pragma: allowlist secret
    return
  end
  if mode == "set" or mode == "text" or mode == "testo" then
    if rest == "" then
      cecho("<orange>[NebbieDash] Uso: nsigilli set <testo da mandare con gt>\n")  -- pragma: allowlist secret
      return
    end
    -- Solo ASCII per messaggi in gioco (regola package).
    if rest:match("[\128-\255]") then
      cecho("<orange>[NebbieDash] Il testo gt deve essere solo ASCII (niente accenti).\n")  -- pragma: allowlist secret
      return
    end
    NebbieDash.sigilliGtText = rest  -- pragma: allowlist secret
    NebbieDash.prefs = NebbieDash.prefs or {}  -- pragma: allowlist secret
    NebbieDash.prefs.sigilli_gt_text = rest  -- pragma: allowlist secret
    if type(NebbieDash.savePreferencesFile) == "function" then  -- pragma: allowlist secret
      pcall(NebbieDash.savePreferencesFile)  -- pragma: allowlist secret
    end
    cecho("<green>[NebbieDash] Sigilli gt testo: <white>" .. rest .. "\n")  -- pragma: allowlist secret
    return
  end
  cecho("<orange>[NebbieDash] Uso: nsigilli [on|off|status|set <testo>]\n")  -- pragma: allowlist secret
end

-- Alias runtime: dopo npackageupdate Mudlet a volte aggiorna lo script ma
-- non crea i nuovi Alias XML → `nsigilli` finisce al MUD senza risposta.
-- Rimuove gli alias package omonimi e li rimonta con tempAlias a ogni boot.
function NebbieDash.teardownSigilliAliases()  -- pragma: allowlist secret
  for _, id in ipairs(NebbieDash._sigilliAliasIds or {}) do  -- pragma: allowlist secret
    if id then pcall(function() killAlias(id) end) end
  end
  NebbieDash._sigilliAliasIds = {}  -- pragma: allowlist secret
  if type(killAlias) == "function" then
    pcall(function() killAlias("nebbie-dash-sigilli") end)  -- pragma: allowlist secret
    pcall(function() killAlias("nebbie-dash-sigilli-args") end)  -- pragma: allowlist secret
  end
end

function NebbieDash.installSigilliAliases()  -- pragma: allowlist secret
  NebbieDash.teardownSigilliAliases()  -- pragma: allowlist secret
  if type(tempAlias) ~= "function" then return end
  NebbieDash._sigilliAliasIds = {}  -- pragma: allowlist secret
  -- PCRE (\\s), non pattern Lua %s — come gli alias XML del package.
  local id1 = tempAlias([[^nsigilli\s*$]], [[NebbieDash.cmdSigilliGt("")]])  -- pragma: allowlist secret
  local id2 = tempAlias([[^nsigilli\s+(.+)$]], [[NebbieDash.cmdSigilliGt(matches[2])]])  -- pragma: allowlist secret
  if id1 then table.insert(NebbieDash._sigilliAliasIds, id1) end  -- pragma: allowlist secret
  if id2 then table.insert(NebbieDash._sigilliAliasIds, id2) end  -- pragma: allowlist secret
end

function NebbieDash.cmdSplit(argStr)
  local amount = tonumber((argStr or ""):match("^%s*(%d+)%s*$"))
  if not amount then
    cecho("<orange>[NebbieDash] Uso: nsplit <numero>\n")
    return
  end
  NebbieDash.armGoldSpendExpected("nsplit", 3.5)
  send("split " .. tostring(amount), false)
end

-- ---------------------------------------------------------------------------
-- Batch admin (nbatch) — utility Sirio, comandi da file di configurazione.
-- Confermato dall'utente (2026-09-21): solo con Sirio connesso al MUD,
-- attesa prompt tra un comando e l'altro, stop su errore MUD, log completo
-- per nome-toon in <Toon>-YYYY-MM-DD.txt sotto la home Mudlet.
-- Ogni sequenza batch inizia con `nchar Sirio` (comando Mudlet locale, non MUD).
-- ---------------------------------------------------------------------------
NebbieDash.BATCH_EXECUTOR = "Sirio"
NebbieDash.batchTimeoutSec = 45
NebbieDash.batchCommands = {}
NebbieDash.batchItems = {}
NebbieDash.identBatchCommands = {}

-- Pattern di errore noti (server Nebbie, act.wizard.cpp / do_oload / do_osave).
NebbieDash.BATCH_ERROR_PATTERNS = {
  "There is no such object.",
  "Hum, non ho idea di dove sia!",
  "Il v-number non e' valido.",
  "Il secondo valore non e' corretto.",
  "Mi dispiace ma non hai accesso a quella zona.",
  "Sorry, private items.",
  "When monkeys fly out of Ripper",
  "Questo oggetto non e' qui!",
  "Quale oggetto vuoi modificare?",
  "Nessun mobile od oggetto con quel nome nel mondo.",
  "Non hai con te niente del genere.",
  "Non hai niente del genere!",
}

-- Segnale menu oedit (output reale utente 2026-09-21): riga "-->" dopo "Menu:".
NebbieDash.BATCH_MENU_READY_PATTERN = "^%-%->%s*$"

function NebbieDash.batchCommandsPath()
  return NebbieDash.configPath("nebbie-batch-commands.txt")
end

function NebbieDash.batchItemsPath()
  return NebbieDash.configPath("nebbie-batch-items.csv")
end

function NebbieDash.identBatchCommandsPath()
  return NebbieDash.configPath("nebbie-ident-batch-commands.txt")
end

function NebbieDash.identBatchResultsPath()
  return NebbieDash.configPath("nebbie-ident-results-" .. os.date("%Y-%m-%d") .. ".csv")
end

function NebbieDash.batchLogPath(nomeToon)
  local date = os.date("%Y-%m-%d")
  return NebbieDash.configPath((nomeToon or "unknown") .. "-" .. date .. ".txt")
end

function NebbieDash.ensureBatchCommandsFile()
  local path = NebbieDash.batchCommandsPath()
  if type(io.exists) == "function" and io.exists(path) then return end
  local f = io.open(path, "w")
  if not f then return end
  f:write(
    "# Sequenza comandi batch — una riga = un comando (MUD o Mudlet locale).\n" ..
    "# Placeholder: $1 nome-toon (CSV), $2 chiave normalizzata (minuscolo, trattini),\n" ..
    "# $3 vnum-attuale, $4 vnum-originale.\n" ..
    "# Dopo modifiche: nbatchreload (o riavvia Mudlet).\n" ..
    "#\n" ..
    "# Prima riga obbligatoria: nchar Sirio (imposta PG attivo nel pacchetto).\n" ..
    "# Se manca, viene aggiunta automaticamente all'avvio del batch.\n" ..
    "#\n" ..
    "# Esempio workflow osave (Sirio):\n" ..
    "nchar Sirio\n" ..
    "oload $3\n" ..
    "stat $2\n" ..
    "oedit $2\n" ..
    "[enter]\n" ..
    "cast 'identify' $2\n" ..
    "osave $2 $3 $4\n" ..
    "stat $2\n" ..
    "cast 'identify' $2\n" ..
    "#\n" ..
    "# [enter] = invio vuoto (es. uscita menu oedit). Dopo 'oedit ...' il batch\n" ..
    "# attende la riga '-->' nel log, poi [enter], poi il prompt Sirio.\n"
  )
  f:close()
end

function NebbieDash.ensureIdentBatchCommandsFile()
  local path = NebbieDash.identBatchCommandsPath()
  if type(io.exists) == "function" and io.exists(path) then return end
  local f = io.open(path, "w")
  if not f then return end
  f:write(
    "# Sequenza identify batch — una riga = un comando (MUD o Mudlet locale).\n" ..
    "# Placeholder: $1 nome-toon, $2 key (CSV), $3 vnum-attuale, $4 vnum-originale.\n" ..
    "# Input righe: nebbie-batch-items.csv (stesso CSV di nbatch).\n" ..
    "# Output: nebbie-ident-results-YYYY-MM-DD.csv (un file per tutte le righe).\n" ..
    "# Colonne output: object-name,type,extra-flags,vnum-attuale,vnum-originario,affect-1..5\n" ..
    "# (affect-N = testo dopo \"Ti puo' dare :\" in identify, max 5). Nessun log per-toon.\n" ..
    "# Dopo modifiche: nidentbatchreload (o riavvia Mudlet).\n" ..
    "#\n" ..
    "# Workflow aggiornamento campi name:\n" ..
    "# 1) oload $3 -> 'Adesso hai <short desc>.'\n" ..
    "# 2) cast identify / junk: $o o $ed = ED + nome-toon ($1). Mai $2 (key CSV).\n" ..
    "#    NON usare 'stat': cerca nel MONDO, non l'oggetto oloadato in inventario Sirio.\n" ..
    "# 3) il CSV output prende il nome completo da identify (es. ...EDEchoes)\n" ..
    "# Prima riga: nchar Sirio (preposta automaticamente se manca).\n" ..
    "#\n" ..
    "nchar Sirio\n" ..
    "oload $3\n" ..
    "cast 'identify' $ed\n" ..
    "junk $ed\n"
  )
  f:close()
end

function NebbieDash.ensureBatchItemsFile()
  local path = NebbieDash.batchItemsPath()
  if type(io.exists) == "function" and io.exists(path) then return end
  local f = io.open(path, "w")
  if not f then return end
  f:write(
    "# CSV oggetti batch — prima riga = intestazione obbligatoria.\n" ..
    "# Colonne: nome-toon,key,vnum-attuale,vnum-originale\n" ..
    "# key: testo libero; $2 nei comandi = minuscolo con spazi -> trattini.\n" ..
    "# Righe # e vuote ignorate. Dopo modifiche: nbatchreload.\n" ..
    "nome-toon,key,vnum-attuale,vnum-originale\n" ..
    "GreenBlade,equilibrio EDGreenBlade,34424,9030\n" ..
    "GreenBlade,egida foresta EDGreenBlade,34512,15809\n"
  )
  f:close()
end

function NebbieDash.parseCsvLine(rawLine)
  local fields = {}
  local field = {}
  local inQuotes = false
  local i = 1
  while i <= #rawLine do
    local ch = rawLine:sub(i, i)
    if ch == '"' then
      if inQuotes and rawLine:sub(i + 1, i + 1) == '"' then
        table.insert(field, '"')
        i = i + 1
      else
        inQuotes = not inQuotes
      end
    elseif ch == "," and not inQuotes then
      table.insert(fields, table.concat(field))
      field = {}
    else
      table.insert(field, ch)
    end
    i = i + 1
  end
  table.insert(fields, table.concat(field))
  for idx, value in ipairs(fields) do
    fields[idx] = value:match("^%s*(.-)%s*$")
  end
  return fields
end

function NebbieDash.normalizeBatchKey(raw)
  local key = (raw or ""):lower()
  key = key:gsub("%s+", "-")
  key = key:gsub("-+", "-")
  return key
end

function NebbieDash.batchEdToonKey(nomeToon)
  return "ED" .. (nomeToon or "")
end

function NebbieDash.substituteBatchVars(template, row, batch)
  local out = template or ""
  out = out:gsub("%$o", function()
    return NebbieDash.batchEdToonKey(row and row.nomeToon)
  end)
  out = out:gsub("%$ed", function()
    return NebbieDash.batchEdToonKey(row.nomeToon)
  end)
  out = out:gsub("%$(%d)", function(n)
    n = tonumber(n)
    if n == 1 then return row.nomeToon or "" end
    if n == 2 then return row.keyNorm or "" end
    if n == 3 then return tostring(row.vnumAttuale or "") end
    if n == 4 then return tostring(row.vnumOriginale or "") end
    return ""
  end)
  return out
end

function NebbieDash.loadBatchCommands()
  NebbieDash.ensureBatchCommandsFile()
  NebbieDash.batchCommands = {}
  local path = NebbieDash.batchCommandsPath()
  local f = io.open(path, "r")
  if not f then return end
  for rawLine in f:lines() do
    local line2 = rawLine:match("^%s*(.-)%s*$")
    if line2 ~= "" and line2:sub(1, 1) ~= "#" then
      table.insert(NebbieDash.batchCommands, line2)
    end
  end
  f:close()
end

function NebbieDash.loadIdentBatchCommands()
  NebbieDash.ensureIdentBatchCommandsFile()
  NebbieDash.identBatchCommands = {}
  local path = NebbieDash.identBatchCommandsPath()
  local f = io.open(path, "r")
  if not f then return end
  for rawLine in f:lines() do
    local line2 = rawLine:match("^%s*(.-)%s*$")
    if line2 ~= "" and line2:sub(1, 1) ~= "#" then
      table.insert(NebbieDash.identBatchCommands, line2)
    end
  end
  f:close()
  NebbieDash.validateIdentBatchCommands()
end

function NebbieDash.validateIdentBatchCommands()
  local warnings = {}
  for _, cmd in ipairs(NebbieDash.identBatchCommands or {}) do
    if cmd:match("^stat%s") then
      table.insert(warnings,
        "riga 'stat ...' — stat cerca nel MONDO, non l'oggetto oloadato; usa solo identify/junk con $ed")
    end
    if cmd:find("%$2", 1, true) then
      table.insert(warnings,
        "placeholder $2 (key CSV) — usa $ed o $o (= ED+nome-toon da colonna $1)")
    end
  end
  if #warnings > 0 then
    cecho("<orange>[NebbieDash] Attenzione nebbie-ident-batch-commands.txt:\n")
    for _, msg in ipairs(warnings) do
      cecho("<orange>  - " .. msg .. "\n")
    end
  end
end

function NebbieDash.csvEscapeField(value)
  value = tostring(value or "")
  if value:find('[,"\n\r]') then
    return '"' .. value:gsub('"', '""') .. '"'
  end
  return value
end

-- Output identify reale (2026-09-22):
--   Oggetto: 'verse13 move lips EDEchoes', Tipo di Oggetto ARMOR V-Number Originario: 8304
--   L'oggetto e': ORGANIC MAGIC ... EDIT PERSONAL
--   Ti puo' dare : RESISTANCE by SLASH
NebbieDash.IDENT_BATCH_AFFECT_COUNT = 5

function NebbieDash.parseIdentifyBatchAffects(lines)
  local affects = {}
  for _, text in ipairs(lines or {}) do
    local aff = text:match("Ti puo' dare%s*:%s*(.-)%s*$")
    if aff and aff ~= "" then
      table.insert(affects, aff)
    end
  end
  return affects
end

function NebbieDash.parseIdentifyBatchOutput(lines)
  local objName, objType, flags, vnumOriginario
  for _, text in ipairs(lines or {}) do
    if not objName then
      objName, objType, vnumOriginario = text:match(
        "Oggetto: '([^']+)', Tipo di Oggetto (%S+) V%-Number Originario: (%d+)")
    end
    if not vnumOriginario then
      vnumOriginario = text:match("V%-Number Originario:%s*(%d+)")
    end
    if not flags then
      flags = text:match("^L'oggetto e':%s*(.-)%s*$")
    end
  end
  return objName, objType, flags, vnumOriginario
end

NebbieDash.IDENT_BATCH_CSV_HEADER =
  "object-name,type,extra-flags,vnum-attuale,vnum-originario," ..
  "affect-1,affect-2,affect-3,affect-4,affect-5"

function NebbieDash.identBatchEnsureResultsHeader(resultsPath)
  if type(io.exists) == "function" and io.exists(resultsPath) then
    local f = io.open(resultsPath, "r")
    if f then
      local first = f:read("*l")
      f:close()
      if first and first ~= "" then
        return true
      end
    end
  end
  local f = io.open(resultsPath, "a")
  if not f then
    return false, "impossibile creare CSV: " .. tostring(resultsPath)
  end
  f:write(NebbieDash.IDENT_BATCH_CSV_HEADER .. "\n")
  f:close()
  return true
end

function NebbieDash.identBatchAppendRow(row, rowLines, resultsPath)
  local objName, objType, flags, vnumOriginario = NebbieDash.parseIdentifyBatchOutput(rowLines)
  if not objName or objName == "" or not objType or objType == "" then
    return false, "identify non parsato per riga CSV: " .. tostring(row.rawLine or row.keyNorm or "?")
  end
  if not vnumOriginario or vnumOriginario == "" then
    return false, "V-Number Originario non parsato per riga CSV: " .. tostring(row.rawLine or "?")
  end
  local okHeader, headerErr = NebbieDash.identBatchEnsureResultsHeader(resultsPath)
  if not okHeader then
    return false, headerErr
  end
  local affects = NebbieDash.parseIdentifyBatchAffects(rowLines)
  local cols = {
    NebbieDash.csvEscapeField(objName),
    NebbieDash.csvEscapeField(objType),
    NebbieDash.csvEscapeField(flags or ""),
    NebbieDash.csvEscapeField(row.vnumAttuale or ""),
    NebbieDash.csvEscapeField(vnumOriginario),
  }
  for i = 1, NebbieDash.IDENT_BATCH_AFFECT_COUNT do
    table.insert(cols, NebbieDash.csvEscapeField(affects[i] or ""))
  end
  local line = table.concat(cols, ",")
  local f = io.open(resultsPath, "a")
  if not f then
    return false, "impossibile scrivere CSV: " .. tostring(resultsPath)
  end
  f:write(line .. "\n")
  f:close()
  return true
end

-- Righe gia' scritte nel CSV risultati (colonna vnum-attuale = campo 4).
function NebbieDash.identBatchLoadProcessedVnums(resultsPath)
  local done = {}
  local f = io.open(resultsPath, "r")
  if not f then return done end
  local headerDone = false
  for rawLine in f:lines() do
    local line2 = rawLine:match("^%s*(.-)%s*$")
    if line2 ~= "" then
      if not headerDone then
        headerDone = true
      else
        local fields = NebbieDash.parseCsvLine(line2)
        local vnum = fields[4]
        if vnum and vnum ~= "" then
          done[vnum] = true
        end
      end
    end
  end
  f:close()
  return done
end

function NebbieDash.identBatchFilterUnprocessedRows(rows, processedVnums)
  local out = {}
  for _, row in ipairs(rows or {}) do
    local vnum = row.vnumAttuale or ""
    if vnum == "" or not processedVnums[vnum] then
      table.insert(out, row)
    end
  end
  return out
end

function NebbieDash.identBatchParseFilter(filterStr)
  filterStr = (filterStr or ""):match("^%s*(.-)%s*$") or ""
  if filterStr:lower():match("^resume$") or filterStr:lower():match("^resume%s+") then
    local toon = filterStr:match("^[Rr]esume%s+(.*)$") or ""
    toon = toon:match("^%s*(.-)%s*$") or ""
    return true, toon
  end
  return false, filterStr
end

function NebbieDash.loadBatchItems()
  NebbieDash.ensureBatchItemsFile()
  NebbieDash.batchItems = {}
  local path = NebbieDash.batchItemsPath()
  local f = io.open(path, "r")
  if not f then return end
  local headerDone = false
  for rawLine in f:lines() do
    local line2 = rawLine:match("^%s*(.-)%s*$")
    if line2 ~= "" and line2:sub(1, 1) ~= "#" then
      if not headerDone then
        headerDone = true
      else
        local fields = NebbieDash.parseCsvLine(line2)
        if #fields >= 4 then
          table.insert(NebbieDash.batchItems, {
            nomeToon = fields[1],
            keyRaw = fields[2],
            keyNorm = NebbieDash.normalizeBatchKey(fields[2]),
            vnumAttuale = fields[3],
            vnumOriginale = fields[4],
            rawLine = line2,
          })
        end
      end
    end
  end
  f:close()
end

function NebbieDash.filterBatchRows(rows, filterStr)
  filterStr = (filterStr or ""):match("^%s*(.-)%s*$")
  if filterStr == "" then return rows end
  local want = filterStr:lower()
  local out = {}
  for _, row in ipairs(rows or {}) do
    if (row.nomeToon or ""):lower() == want then
      table.insert(out, row)
    end
  end
  return out
end

function NebbieDash.batchDetectError(lines)
  for _, text in ipairs(lines or {}) do
    for _, pattern in ipairs(NebbieDash.BATCH_ERROR_PATTERNS) do
      if text:find(pattern, 1, true) then
        return true, text
      end
    end
  end
  return false
end

function NebbieDash.batchOloadSucceeded(lines)
  for _, text in ipairs(lines or {}) do
    if text:match("^Adesso hai .+%.%s*$") then
      return true
    end
  end
  return false
end

function NebbieDash.batchIsOloadCommand(template)
  return (template or ""):match("^oload%s") ~= nil
end

function NebbieDash.batchStepHasPrompt(lines)
  for _, text in ipairs(lines or {}) do
    if NebbieDash.isAnyPromptLine(text) then
      return true
    end
  end
  return false
end

-- oload: attende sia "Adesso hai ..." sia un prompt (ordine variabile: sysmess puo'
-- far comparire il prompt prima del messaggio oload).
function NebbieDash.batchOloadStepReady(lines, promptText)
  if not NebbieDash.batchOloadSucceeded(lines) then
    return false
  end
  if promptText and NebbieDash.isAnyPromptLine(promptText) then
    return true
  end
  return NebbieDash.batchStepHasPrompt(lines)
end

function NebbieDash.batchTryCompleteOloadStep(promptText)
  local b = NebbieDash._batch
  if not b or not b.active or not b.awaitingOutput or b.waitMode ~= "prompt" then
    return false
  end
  if not NebbieDash.batchOloadStepReady(b.stepLines, promptText) then
    return false
  end
  NebbieDash.onBatchStepComplete(promptText)
  return true
end

function NebbieDash.batchTemplateUsesOloadKey(template)
  local t = template or ""
  return t:find("$o", 1, true) ~= nil or t:find("$ed", 1, true) ~= nil
end

function NebbieDash.batchAppendToLog(nomeToon, text)
  local b = NebbieDash._batch
  if b and b.mode == "ident" then
    return true
  end
  local path = NebbieDash.batchLogPath(nomeToon)
  local f = io.open(path, "a")
  if not f then
    cecho("<red>[NebbieDash] Impossibile scrivere log: " .. path .. "\n")
    return false
  end
  f:write(text)
  f:close()
  return true
end

function NebbieDash.batchEnsureLogSection(b, row)
  local header = string.format(
    "\n========== batch %s (%s) ==========\n",
    os.date("%Y-%m-%d %H:%M:%S"),
    b.filterLabel or "tutte"
  )
  local rowHeader = string.format(
    "\n--- riga %d — %s ---\nCSV: %s\n",
    b.rowIdx,
    os.date("%H:%M:%S"),
    row.rawLine or ""
  )
  if b.currentLogToon ~= row.nomeToon then
    b.currentLogToon = row.nomeToon
    b.logSectionStarted = false
  end
  if not b.logSectionStarted then
    NebbieDash.batchAppendToLog(row.nomeToon, header)
    b.logSectionStarted = true
  end
  NebbieDash.batchAppendToLog(row.nomeToon, rowHeader)
end

function NebbieDash.batchEnableLineCapture()
  if NebbieDash._batchLineTrig then
    pcall(function() killTrigger(NebbieDash._batchLineTrig) end)
  end
  if type(tempRegexTrigger) == "function" then
    NebbieDash._batchLineTrig = tempRegexTrigger("^", [[NebbieDash.onBatchLine()]])
  end
end

function NebbieDash.batchDisableLineCapture()
  if NebbieDash._batchLineTrig then
    pcall(function() killTrigger(NebbieDash._batchLineTrig) end)
    NebbieDash._batchLineTrig = nil
  end
end

function NebbieDash.batchIsEnterCommand(template)
  return (template or ""):match("^%s*%[enter%]%s*$") ~= nil
end

function NebbieDash.batchIsNcharCommand(template)
  return (template or ""):match("^%s*nchar%s+") ~= nil
end

function NebbieDash.batchCommandsWithNcharPrefix(commands)
  local out = {}
  if not commands or #commands == 0 then
    return { "nchar Sirio" }
  end
  local first = (commands[1] or ""):match("^%s*(.-)%s*$")
  if first:lower():match("^nchar%s+sirio%s*$") then
    return commands
  end
  table.insert(out, "nchar Sirio")
  for _, cmd in ipairs(commands) do
    table.insert(out, cmd)
  end
  return out
end

function NebbieDash.batchRunNcharCommand(template, row)
  local substituted = NebbieDash.substituteBatchVars(template, row)
  local name = substituted:match("^%s*nchar%s+(.+)$")
  if name then
    name = name:match("^%s*(.-)%s*$")
  end
  if name and name ~= "" then
    NebbieDash.cmdSetCharacter(name)
  end
end

function NebbieDash.batchSetsMenuWait(sentCmd)
  return (sentCmd or ""):match("^oedit%s") ~= nil
end

function NebbieDash.batchOutputHasMenuReady(lines)
  for _, text in ipairs(lines or {}) do
    if text:match(NebbieDash.BATCH_MENU_READY_PATTERN) then
      return true
    end
  end
  return false
end

function NebbieDash.batchPrepareCommand(template, row, batch)
  if NebbieDash.batchIsEnterCommand(template) then
    return "", "[enter]", "prompt"
  end
  if NebbieDash.batchIsNcharCommand(template) then
    local logLabel = NebbieDash.substituteBatchVars(template, row, batch):match("^%s*(.-)%s*$")
    return nil, logLabel, "local"
  end
  if NebbieDash.batchTemplateUsesOloadKey(template) then
    if not row or not row.nomeToon or row.nomeToon == "" then
      return nil, template, "missing_o"
    end
    if not batch or not batch.oloadDone then
      return nil, template, "missing_o"
    end
  end
  local cmd = NebbieDash.substituteBatchVars(template, row, batch)
  local waitMode = NebbieDash.batchSetsMenuWait(cmd) and "menu" or "prompt"
  return cmd, cmd, waitMode
end

function NebbieDash.onBatchLine()
  local b = NebbieDash._batch
  if not b or not b.active or not b.awaitingOutput then return end
  local text = line
  if (not text or text == "") and type(getCurrentLine) == "function" then
    text = getCurrentLine()
  end
  text = text or ""
  table.insert(b.stepLines, text)
  if b.waitMode == "menu" and NebbieDash.batchOutputHasMenuReady(b.stepLines) then
    NebbieDash.onBatchStepComplete(nil)
    return
  end
  if b.waitMode == "prompt" then
    local tmpl = b.commands[b.cmdIdx]
    if NebbieDash.batchIsOloadCommand(tmpl) then
      NebbieDash.batchTryCompleteOloadStep(text)
    elseif NebbieDash.isAnyPromptLine(text) then
      NebbieDash.onBatchStepComplete(text)
    end
  end
end

function NebbieDash.onBatchPrompt(promptText)
  local b = NebbieDash._batch
  if not b or not b.active or not b.awaitingOutput or b.waitMode ~= "prompt" then return end
  local tmpl = b.commands[b.cmdIdx]
  if NebbieDash.batchIsOloadCommand(tmpl) then
    NebbieDash.batchTryCompleteOloadStep(promptText)
    return
  end
  NebbieDash.onBatchStepComplete(promptText)
end

function NebbieDash.onBatchStepComplete(promptText)
  local b = NebbieDash._batch
  if not b or not b.active or not b.awaitingOutput then return end
  b.awaitingOutput = false
  if b.timeoutId and type(killTimer) == "function" then
    pcall(killTimer, b.timeoutId)
    b.timeoutId = nil
  end

  if promptText and promptText ~= "" then
    local last = b.stepLines[#b.stepLines]
    if last ~= promptText then
      table.insert(b.stepLines, promptText)
    end
  end

  local block = table.concat(b.stepLines, "\n")
  if block ~= "" then
    NebbieDash.batchAppendToLog(b.currentLogToon, block .. "\n")
  end

  local err, errLine = NebbieDash.batchDetectError(b.stepLines)
  local tmpl = b.commands[b.cmdIdx]
  if err then
    if b.mode == "ident" and tmpl and tmpl:match("^stat%s") then
      NebbieDash.batchAppendToLog(b.currentLogToon,
        string.format("[NebbieDash] stat ignorato (ident batch): %s\n", tostring(errLine)))
      cecho("<orange>[NebbieDash] stat fallito (cerca nel mondo), continuo identify/junk con $ed...\n")
    else
      NebbieDash.batchStop("fermato — errore MUD: " .. tostring(errLine))
      return
    end
  end

  if tmpl and tmpl:match("^oload%s") then
    if not NebbieDash.batchOloadSucceeded(b.stepLines) then
      NebbieDash.batchStop("fermato — oload non confermato ('Adesso hai ...' mancante)")
      return
    end
    b.oloadDone = true
  end

  if b.mode == "ident" then
    b.rowLines = b.rowLines or {}
    for _, text in ipairs(b.stepLines) do
      table.insert(b.rowLines, text)
    end
    if b.cmdIdx == #b.commands then
      local row = b.rows[b.rowIdx]
      local ok, parseErr = NebbieDash.identBatchAppendRow(row, b.rowLines, b.identResultsPath)
      if not ok then
        NebbieDash.batchStop("fermato — " .. tostring(parseErr))
        return
      end
      b.rowLines = {}
    end
  end

  b.cmdIdx = b.cmdIdx + 1
  b.waitMode = "prompt"
  NebbieDash.batchRunCurrentStep()
end

function NebbieDash.batchRunCurrentStep()
  local b = NebbieDash._batch
  if not b or not b.active then return end

  if b.rowIdx > #b.rows then
    NebbieDash.batchStop("completato (" .. #b.rows .. " righe)")
    return
  end

  if b.cmdIdx > #b.commands then
    b.rowIdx = b.rowIdx + 1
    b.cmdIdx = 1
    return NebbieDash.batchRunCurrentStep()
  end

  local row = b.rows[b.rowIdx]
  if b.cmdIdx == 1 then
    NebbieDash.batchEnsureLogSection(b, row)
    b.currentLogToon = row.nomeToon
    b.oloadDone = false
    if b.mode == "ident" then
      b.rowLines = {}
    end
  end

  local template = b.commands[b.cmdIdx]
  local sendCmd, logLabel, waitMode = NebbieDash.batchPrepareCommand(template, row, b)
  if waitMode == "missing_o" then
    NebbieDash.batchStop("fermato — $o non disponibile (manca oload $3 o nome-toon CSV)")
    return
  end
  b.stepLines = {}
  b.awaitingOutput = true
  b.waitMode = waitMode
  NebbieDash.batchAppendToLog(row.nomeToon, string.format("[%s] >>> %s\n", os.date("%H:%M:%S"), logLabel))
  if b.mode == "ident" and sendCmd and sendCmd ~= "" then
    cecho("<grey>[NebbieDash ident] >>> " .. sendCmd .. "\n")
  end
  if waitMode == "local" then
    NebbieDash.batchRunNcharCommand(template, row)
    NebbieDash.onBatchStepComplete(nil)
    return
  end
  send(sendCmd, false)

  if type(tempTimer) == "function" then
    local timeoutLabel = logLabel
    b.timeoutId = tempTimer(NebbieDash.batchTimeoutSec, function()
      if b.awaitingOutput then
        local hint = (b.waitMode == "menu") and " (menu oedit, atteso '-->')" or " (atteso prompt Sirio)"
        NebbieDash.batchStop("timeout dopo: " .. timeoutLabel .. hint)
      end
    end)
  end
end

function NebbieDash.batchStop(reason)
  local b = NebbieDash._batch
  if b and b.currentLogToon then
    NebbieDash.batchAppendToLog(b.currentLogToon,
      string.format("\n--- batch terminato: %s (%s) ---\n", reason or "?", os.date("%H:%M:%S")))
  end
  NebbieDash.batchDisableLineCapture()
  if b and b.timeoutId and type(killTimer) == "function" then
    pcall(killTimer, b.timeoutId)
  end
  NebbieDash._batch = nil
  local tone = (reason and reason:find("completato")) and "green" or "orange"
  local batchLabel = (b and b.mode == "ident") and "Ident batch" or "Batch"
  cecho("<" .. tone .. ">[NebbieDash] " .. batchLabel .. ": " .. tostring(reason) .. "\n")
  if b and b.mode == "ident" and b.identResultsPath and reason and reason:find("completato") then
    cecho("<green>  CSV risultati: " .. b.identResultsPath .. "\n")
  end
end

function NebbieDash.cmdReloadBatch()
  NebbieDash.loadBatchCommands()
  NebbieDash.loadIdentBatchCommands()
  NebbieDash.loadBatchItems()
  cecho("<green>[NebbieDash] Batch ricaricato: " .. #NebbieDash.batchCommands ..
    " comandi, " .. #NebbieDash.batchItems .. " righe CSV.\n")
  cecho("<grey>  " .. NebbieDash.batchCommandsPath() .. "\n")
  cecho("<grey>  " .. NebbieDash.batchItemsPath() .. "\n")
end

function NebbieDash.cmdReloadIdentBatch()
  NebbieDash.loadIdentBatchCommands()
  NebbieDash.loadBatchItems()
  cecho("<green>[NebbieDash] Ident batch ricaricato: " .. #NebbieDash.identBatchCommands ..
    " comandi, " .. #NebbieDash.batchItems .. " righe CSV.\n")
  cecho("<grey>  " .. NebbieDash.identBatchCommandsPath() .. "\n")
  cecho("<grey>  " .. NebbieDash.batchItemsPath() .. "\n")
end

function NebbieDash.startBatchJob(mode, filterStr, commands, filterLabel, startMsg, rowsOverride)
  if NebbieDash._batch and NebbieDash._batch.active then
    cecho("<orange>[NebbieDash] Batch gia' in esecuzione.\n")
    return false
  end
  commands = NebbieDash.batchCommandsWithNcharPrefix(commands)
  if #commands == 0 then
    cecho("<orange>[NebbieDash] Nessun comando configurato.\n")
    return false
  end
  if #NebbieDash.batchItems == 0 then
    cecho("<orange>[NebbieDash] Nessuna riga in " .. NebbieDash.batchItemsPath() .. "\n")
    return false
  end

  filterStr = (filterStr or ""):match("^%s*(.-)%s*$")
  local rows = rowsOverride or NebbieDash.filterBatchRows(NebbieDash.batchItems, filterStr)
  if #rows == 0 then
    cecho("<orange>[NebbieDash] Nessuna riga CSV corrisponde al filtro" ..
      (filterStr ~= "" and (" '" .. filterStr .. "'") or "") .. ".\n")
    return false
  end

  local identResultsPath = nil
  if mode == "ident" then
    identResultsPath = NebbieDash.identBatchResultsPath()
  end

  NebbieDash._batch = {
    active = true,
    mode = mode,
    rows = rows,
    commands = commands,
    rowIdx = 1,
    cmdIdx = 1,
    stepLines = {},
    rowLines = {},
    currentLogToon = nil,
    logSectionStarted = false,
    filterLabel = filterLabel,
    awaitingOutput = false,
    waitMode = "prompt",
    identResultsPath = identResultsPath,
    oloadDone = false,
  }

  cecho("<cyan>[NebbieDash] " .. startMsg .. "\n")
  NebbieDash.batchEnableLineCapture()
  NebbieDash.batchRunCurrentStep()
  return true
end

function NebbieDash.cmdBatch(filterStr)
  NebbieDash.loadBatchCommands()
  NebbieDash.loadBatchItems()
  if #NebbieDash.batchCommands == 0 then
    cecho("<orange>[NebbieDash] Nessun comando in " .. NebbieDash.batchCommandsPath() .. "\n")
    return
  end
  filterStr = (filterStr or ""):match("^%s*(.-)%s*$")
  local label = (filterStr ~= "" and ("nbatch " .. filterStr)) or "nbatch"
  NebbieDash.startBatchJob(
    "admin",
    filterStr,
    NebbieDash.batchCommands,
    label,
    "Batch avviato: " .. #NebbieDash.filterBatchRows(NebbieDash.batchItems, filterStr) ..
      " righe, " .. #NebbieDash.batchCommands .. " comandi/riga. Log: <Toon>-YYYY-MM-DD.txt"
  )
end

function NebbieDash.cmdIdentBatch(filterStr)
  NebbieDash.loadIdentBatchCommands()
  NebbieDash.loadBatchItems()
  if #NebbieDash.identBatchCommands == 0 then
    cecho("<orange>[NebbieDash] Nessun comando in " .. NebbieDash.identBatchCommandsPath() .. "\n")
    return
  end
  local resume, toonFilter = NebbieDash.identBatchParseFilter(filterStr)
  local label
  if resume then
    label = (toonFilter ~= "" and ("nidentbatch resume " .. toonFilter)) or "nidentbatch resume"
  else
    label = (toonFilter ~= "" and ("nidentbatch " .. toonFilter)) or "nidentbatch"
  end

  local rows = NebbieDash.filterBatchRows(NebbieDash.batchItems, toonFilter)
  local skipped = 0
  local resultsPath = NebbieDash.identBatchResultsPath()
  if resume then
    local processed = NebbieDash.identBatchLoadProcessedVnums(resultsPath)
    local before = #rows
    rows = NebbieDash.identBatchFilterUnprocessedRows(rows, processed)
    skipped = before - #rows
    if skipped > 0 then
      cecho("<grey>[NebbieDash] Resume: " .. skipped ..
        " righe gia' nel CSV di oggi, saltate.\n")
      cecho("<grey>  " .. resultsPath .. "\n")
    end
    if #rows == 0 then
      cecho("<green>[NebbieDash] Ident batch resume: nessuna riga rimanente" ..
        (skipped > 0 and (" (" .. skipped .. " gia' completate).") or ".") .. "\n")
      return
    end
  end

  local startMsg
  if resume then
    startMsg = "Ident batch ripreso: " .. #rows .. " righe rimanenti" ..
      (skipped > 0 and (", " .. skipped .. " saltate (gia' in CSV)") or "") ..
      ", " .. #NebbieDash.identBatchCommands .. " comandi/riga. CSV: " ..
      resultsPath .. " (append, nessun log <Toon>-YYYY-MM-DD.txt)"
  else
    startMsg = "Ident batch avviato: " .. #rows .. " righe, " .. #NebbieDash.identBatchCommands ..
      " comandi/riga. CSV: " .. resultsPath ..
      " (nessun log <Toon>-YYYY-MM-DD.txt)"
  end

  NebbieDash.startBatchJob(
    "ident",
    toonFilter,
    NebbieDash.identBatchCommands,
    label,
    startMsg,
    rows
  )
end

function NebbieDash.rowFromCsvLine(csvLine)
  local fields = NebbieDash.parseCsvLine(csvLine or "")
  if #fields < 4 then return nil end
  return {
    nomeToon = fields[1],
    keyRaw = fields[2],
    keyNorm = NebbieDash.normalizeBatchKey(fields[2]),
    vnumAttuale = fields[3],
    vnumOriginale = fields[4],
    rawLine = csvLine,
  }
end

function NebbieDash.parseBatchLogSections(content)
  local sections = {}
  if not content or content == "" then return sections end
  local lines = {}
  for line in content:gmatch("[^\r\n]+") do
    table.insert(lines, line)
  end
  local i = 1
  while i <= #lines do
    local rowIdx, time = lines[i]:match("^--- riga (%d+) — (.+) ---$")
    if rowIdx then
      local csvLine = ""
      if lines[i + 1] and lines[i + 1]:match("^CSV: ") then
        csvLine = lines[i + 1]:sub(6)
        i = i + 1
      end
      local block = {}
      i = i + 1
      while i <= #lines do
        local l = lines[i]
        if l:match("^--- riga %d+") or l:match("^========== batch ") or l:match("^--- batch terminato") then
          break
        end
        table.insert(block, l)
        i = i + 1
      end
      table.insert(sections, {
        rowIdx = tonumber(rowIdx),
        time = time,
        csvLine = csvLine,
        lines = block,
      })
    else
      i = i + 1
    end
  end
  return sections
end

function NebbieDash.batchSectionHasCommand(blockText, logLabel)
  if not blockText or not logLabel or logLabel == "" then return false end
  if blockText:find(">>> " .. logLabel, 1, true) then return true end
  local escaped = logLabel:gsub("([%-%.%+%*%?%[%]%^%$%(%)%%])", "%%%1")
  return blockText:find("%] >>> " .. escaped, 1) ~= nil
end

function NebbieDash.batchSectionFindOsaveSuccess(blockText, vnumAttuale, vnumOriginale)
  if not blockText then return false end
  local va, vo = tostring(vnumAttuale or ""), tostring(vnumOriginale or "")
  if va == "" then return false end
  local pattern = "Ho salvato .+ con il vnum " .. va:gsub("([%-%.%+%*%?%[%]%^%$%(%)%%])", "%%%1")
    .. " %(originale " .. vo:gsub("([%-%.%+%*%?%[%]%^%$%(%)%%])", "%%%1") .. "%)"
  return blockText:find(pattern) ~= nil
end

function NebbieDash.verifyBatchSection(section, row, commands)
  local issues = {}
  if not section or not row then
    table.insert(issues, "sezione o riga CSV non valida")
    return false, issues
  end
  local blockText = table.concat(section.lines or {}, "\n")
  for _, line in ipairs(section.lines or {}) do
    local err, errLine = NebbieDash.batchDetectError({ line })
    if err then
      table.insert(issues, "errore MUD: " .. tostring(errLine))
    end
  end
  for _, tmpl in ipairs(commands or {}) do
    local _, logLabel = NebbieDash.batchPrepareCommand(tmpl, row)
    if not NebbieDash.batchSectionHasCommand(blockText, logLabel) then
      table.insert(issues, "comando mancante nel log: " .. logLabel)
    end
  end
  local wantsOsave = false
  for _, tmpl in ipairs(commands or {}) do
    if (tmpl or ""):find("osave", 1, true) then
      wantsOsave = true
      break
    end
  end
  if wantsOsave and not NebbieDash.batchSectionFindOsaveSuccess(blockText, row.vnumAttuale, row.vnumOriginale) then
    local gotVa, gotVo = blockText:match("Ho salvato .+ con il vnum (%d+) %(originale (%d+)%)")
    if gotVa then
      table.insert(issues, string.format(
        "osave: atteso vnum %s (orig %s), nel log %s (orig %s)",
        tostring(row.vnumAttuale), tostring(row.vnumOriginale), gotVa, gotVo or "?"))
    else
      table.insert(issues, "messaggio osave di successo non trovato (Ho salvato ... con il vnum ...)")
    end
  end
  return #issues == 0, issues
end

function NebbieDash.readTextFile(path)
  local f = io.open(path, "r")
  if not f then return nil end
  local content = f:read("*a")
  f:close()
  return content
end

function NebbieDash.writeTextFile(path, content)
  local f = io.open(path, "w")
  if not f then return false end
  f:write(content or "")
  f:close()
  return true
end

function NebbieDash.batchVerifyReportPath(nomeToon, dateStr)
  return NebbieDash.configPath((nomeToon or "unknown") .. "-" .. (dateStr or os.date("%Y-%m-%d")) .. ".verify.txt")
end

function NebbieDash.verifyBatchLogFile(logPath, commands, filterRows)
  local content = NebbieDash.readTextFile(logPath)
  if not content then
    return false, { "file log non leggibile: " .. tostring(logPath) }, {}
  end
  local sections = NebbieDash.parseBatchLogSections(content)
  if #sections == 0 then
    return false, { "nessuna sezione '--- riga N ---' nel log" }, {}
  end
  local expectedByCsv = {}
  for _, row in ipairs(filterRows or {}) do
    expectedByCsv[row.rawLine or ""] = row
  end
  local results = {}
  local issues = {}
  local okCount = 0
  for _, section in ipairs(sections) do
    local row = NebbieDash.rowFromCsvLine(section.csvLine)
    if not row then
      table.insert(issues, "riga " .. tostring(section.rowIdx) .. ": CSV non parsabile")
      table.insert(results, { section = section, ok = false, issues = { "CSV non parsabile" } })
    elseif expectedByCsv[row.rawLine] == nil and #filterRows > 0 then
      table.insert(issues, "riga " .. tostring(section.rowIdx) .. ": non presente nel CSV filtrato")
      table.insert(results, { section = section, row = row, ok = false, issues = { "non nel CSV atteso" } })
    else
      local ok, rowIssues = NebbieDash.verifyBatchSection(section, row, commands)
      if ok then okCount = okCount + 1 else
        for _, msg in ipairs(rowIssues) do
          table.insert(issues, "riga " .. tostring(section.rowIdx) .. " (" .. (row.keyNorm or "?") .. "): " .. msg)
        end
      end
      table.insert(results, { section = section, row = row, ok = ok, issues = rowIssues })
    end
  end
  local expectedCount = #filterRows
  if expectedCount > 0 and okCount < expectedCount then
    local seen = {}
    for _, r in ipairs(results) do
      if r.row and r.row.rawLine then seen[r.row.rawLine] = true end
    end
    for _, row in ipairs(filterRows) do
      if not seen[row.rawLine or ""] then
        table.insert(issues, "riga CSV mai eseguita (assente dal log): " .. (row.rawLine or "?"))
      end
    end
  end
  if not content:find("batch terminato: completato") then
    local reason = content:match("--- batch terminato: ([^\n]+) ---")
    if reason then
      table.insert(issues, "batch non completato: " .. reason)
    end
  end
  return #issues == 0, issues, results
end

function NebbieDash.cmdVerifyBatch(argStr)
  argStr = (argStr or ""):match("^%s*(.-)%s*$")
  NebbieDash.loadBatchCommands()
  NebbieDash.loadBatchItems()

  local toonFilter, dateStr = nil, os.date("%Y-%m-%d")
  if argStr ~= "" then
    local a, b = argStr:match("^(%S+)%s+(%d%d%d%d%-%d%d%-%d%d)$")
    if a and b then
      toonFilter, dateStr = a, b
    else
      toonFilter = argStr:match("^(%S+)$")
    end
  end

  local rows = NebbieDash.filterBatchRows(NebbieDash.batchItems, toonFilter or "")
  if toonFilter and #rows == 0 then
    cecho("<orange>[NebbieDash] nbatchverify: nessuna riga CSV per '" .. toonFilter .. "'.\n")
    return
  end
  if #rows == 0 then
    rows = NebbieDash.batchItems
  end

  local toons = {}
  local toonSet = {}
  for _, row in ipairs(rows) do
    if row.nomeToon and not toonSet[row.nomeToon] then
      toonSet[row.nomeToon] = true
      table.insert(toons, row.nomeToon)
    end
  end

  local grandOk = true
  local reportHeader = {
    "NebbieDash nbatchverify — " .. os.date("%Y-%m-%d %H:%M:%S"),
    "CSV: " .. NebbieDash.batchItemsPath(),
    "Comandi: " .. NebbieDash.batchCommandsPath(),
    "Data log: " .. dateStr,
    "",
  }

  for _, toon in ipairs(toons) do
    local toonRows = NebbieDash.filterBatchRows(rows, toon)
    local logPath = NebbieDash.batchLogPath(toon)
    local reportLines = {}
    for _, line in ipairs(reportHeader) do table.insert(reportLines, line) end
    table.insert(reportLines, "=== " .. toon .. " ===")
    table.insert(reportLines, "Log: " .. logPath)
    local ok, issues, results = NebbieDash.verifyBatchLogFile(
      logPath, NebbieDash.batchCommandsWithNcharPrefix(NebbieDash.batchCommands), toonRows)
    if not ok then grandOk = false end
    local okN, totN = 0, #results
    for _, r in ipairs(results) do if r.ok then okN = okN + 1 end end
    table.insert(reportLines, string.format("Esito: %d/%d righe OK", okN, totN))
    for _, msg in ipairs(issues) do
      table.insert(reportLines, "  FAIL: " .. msg)
    end
    if ok then
      table.insert(reportLines, "  PASS")
    end
    table.insert(reportLines, "")
    local reportPath = NebbieDash.batchVerifyReportPath(toon, dateStr)
    NebbieDash.writeTextFile(reportPath, table.concat(reportLines, "\n") .. "\n")
    cecho((ok and "<green>" or "<orange>") .. "[NebbieDash] " .. toon .. ": " .. okN .. "/" .. totN ..
      " righe OK — report " .. reportPath .. "\n")
  end

  if grandOk then
    cecho("<green>[NebbieDash] nbatchverify: tutti i log verificati OK.\n")
  else
    cecho("<orange>[NebbieDash] nbatchverify: errori trovati (vedi report .verify.txt).\n")
  end
end

-- ---------------------------------------------------------------------------
-- Installazione trigger — IDEMPOTENTE (2026-08-10): elimina prima eventuali
-- trigger dinamici creati da un boot precedente, poi li ricrea. Prima di
-- questo fix, un guard "una volta sola per sempre" (_triggersInstalled)
-- impediva a `installTriggers()` di rifare qualsiasi cosa dopo il primo
-- avvio della sessione Lua di Mudlet: reinstallare il pacchetto A CALDO
-- (senza riavviare Mudlet) faceva ripartire lo script principale — che
-- ridefinisce le funzioni, quindi la LOGICA si aggiornava — ma qualsiasi
-- trigger NUOVO introdotto dalla versione aggiornata (es. quelli per fame/
-- sete in questa stessa release) non veniva mai creato, perche' il guard
-- bloccava `installTriggers()` fin dall'inizio. Da qui il sintomo segnalato
-- "serve rilanciare Mudlet ogni volta che carico un nuovo package": non era
-- un limite di Mudlet, era che il nostro script non permetteva mai a se
-- stesso di ri-registrare i trigger dopo il primo avvio della sessione.
function NebbieDash.teardownTriggers()
  local ids = {
    NebbieDash._promptTrig, NebbieDash._promptImmTrig, NebbieDash._promptImmTrig2,
    NebbieDash._promptImmTrig3, NebbieDash._promptImmTrig4,
    NebbieDash._eqOpenTrig, NebbieDash._attribOpenTrig,
    NebbieDash._eqLineTrig, NebbieDash._attribLineTrig, NebbieDash._lootLineTrig,
    NebbieDash._lootLineTrig2, NebbieDash._lootLineTrig3,
    NebbieDash._groupSoloTrig, NebbieDash._groupHeaderTrig,
    NebbieDash._groupLeaderTrig, NebbieDash._groupFollowSoloTrig,
    NebbieDash._groupFollowPortalTrig, NebbieDash._groupFollowPoolTrig,
    NebbieDash._sigilliGtTrig,  -- pragma: allowlist secret
    NebbieDash._combatEndTrig,
    NebbieDash._combatEndTrig2,
    NebbieDash._goldHaiDivisoTrig, NebbieDash._goldDaiMonetaTrig, NebbieDash._goldDaiMoneteTrig,
    NebbieDash._goldPosiMonetaTrig, NebbieDash._goldPosiMoneteTrig, NebbieDash._goldPaghiTrig,
    NebbieDash._goldAstaTrig, NebbieDash._goldPracLearningTrig,
    NebbieDash._goldAssociaTrig, NebbieDash._goldResurrectTrig, NebbieDash._goldRentEditTrig,
    NebbieDash._goldGuildDepTrig, NebbieDash._goldSlotTrig, NebbieDash._goldPracCoinsTrig,
    NebbieDash._goldMailTrig, NebbieDash._goldBankThanksTrig, NebbieDash._goldDaiATrig,
    NebbieDash._goldShopEnTrig, NebbieDash._goldShopItPerSoleTrig,
    NebbieDash._goldShopItInTotaleTrig, NebbieDash._goldShopYouNowHaveTrig,
    NebbieDash._goldRentPensionTrig,
    NebbieDash._fallTrig, NebbieDash._disarmTrig, NebbieDash._hungerTrig, NebbieDash._thirstTrig,
    NebbieDash._wieldTrig, NebbieDash._identifyObjTrig, NebbieDash._identifyDmgTrig,
    NebbieDash._identKnowledgeTrig, NebbieDash._identSourceSpellTrig, NebbieDash._identSourceScrollTrig,
    NebbieDash._identLineTrig, NebbieDash._identGiveTrig, NebbieDash._identDropTrig, NebbieDash._identDestroyTrig,
    NebbieDash._knowRaceTrig, NebbieDash._knowSourceSpellTrig, NebbieDash._knowLineTrig,
    NebbieDash._stopUsingTrig, NebbieDash._wearBackTrig, NebbieDash._wearBackTrig2,
  }
  for _, id in ipairs(ids) do
    if id then pcall(function() killTrigger(id) end) end
  end
  for _, id in ipairs(NebbieDash._spellExpiryTrigs or {}) do
    if id then pcall(function() killTrigger(id) end) end
  end
  NebbieDash._spellExpiryTrigs = {}
  for _, id in ipairs(NebbieDash._swRunTrigs or {}) do
    if id then pcall(function() killTrigger(id) end) end
  end
  NebbieDash._swRunTrigs = {}
  NebbieDash.teardownChatTriggers()
  NebbieDash.teardownTextHighlightTriggers()
  NebbieDash.teardownSpellShortcutTriggers()
  if type(NebbieDash.teardownDigAutomineTriggers) == "function" then
    NebbieDash.teardownDigAutomineTriggers()
  end
  if type(NebbieDash.teardownAchTriggers) == "function" then
    NebbieDash.teardownAchTriggers()
  end
end

function NebbieDash.installTriggers()
  NebbieDash.teardownTriggers()
  -- Shield " M:" (SENZA spazio dopo i due punti): esistono almeno due
  -- formati di prompt reali (vedi Q&A.md Round 14) — uno con spazio dopo i
  -- due punti ("M: 532/532", personaggio NomiyaMaki) e uno senza
  -- ("M:533/533", personaggio Mirari, con anche "X:" maiuscolo e separatori
  -- " - "). Lo shield precedente (" M: ", con lo spazio finale) non
  -- matchava mai il secondo formato -> onPromptLine() non veniva MAI
  -- chiamata per quel personaggio -> "nessun personaggio rilevato" per
  -- l'intera sessione, bug segnalato dall'utente. parsePromptLine() gestiva
  -- gia' correttamente entrambi i formati (spazio opzionale, X/x
  -- case-insensitive): il problema era solo nello shield del trigger, non
  -- nel parsing.
  NebbieDash._promptTrig = tempTrigger(" M:", [[NebbieDash.onPromptLine()]])
  -- Prompt immortale (Sirio ecc.): "Nome R### [....]>>"
  -- tempRegexTrigger = PCRE (NON Lua): \] \s  — il vecchio "%]%s*>>%s*$" non
  -- matchava MAI, quindi Sirio restava "nessun personaggio" senza nchar.
  NebbieDash._promptImmTrig = tempRegexTrigger("\\]\\s*>>\\s*$", [[NebbieDash.onPromptLine()]])
  -- Cintura: substring su "]>>" (formati senza spazi tra ] e >>).
  NebbieDash._promptImmTrig2 = tempTrigger("]>>", [[NebbieDash.onPromptLine()]])
  -- Prompt #40 "R1000>>" (senza ]): altrimenti niente trigger e Sirio resta sconosciuto.
  NebbieDash._promptImmTrig3 = tempRegexTrigger("^R\\d+\\s*>>\\s*$", [[NebbieDash.onPromptLine()]])
  -- "Nome R1000>>" senza brackets.
  NebbieDash._promptImmTrig4 = tempRegexTrigger("\\sR\\d+\\s*>>\\s*$", [[NebbieDash.onPromptLine()]])
  NebbieDash._eqOpenTrig = tempTrigger("Stai usando:", [[NebbieDash.startEqCapture()]])
  NebbieDash._attribOpenTrig = tempTrigger("Spells attivi", [[NebbieDash.startAttribCapture()]])
  NebbieDash._eqLineTrig = tempRegexTrigger("^", [[NebbieDash.onEqCaptureLine()]])
  NebbieDash._attribLineTrig = tempRegexTrigger("^", [[NebbieDash.onAttribCaptureLine()]])
  if NebbieDash._eqLineTrig then pcall(disableTrigger, NebbieDash._eqLineTrig) end
  if NebbieDash._attribLineTrig then pcall(disableTrigger, NebbieDash._attribLineTrig) end
  -- Loot/split (vedi sezione dedicata sopra): il trigger sulla riga di
  -- bottino e' sempre attivo (riga singola, costo trascurabile, come quello
  -- del prompt); i due trigger di verifica gruppo restano disabilitati
  -- finche' non serve un controllo (dopo un loot riuscito).
  NebbieDash._lootLineTrig = tempTrigger("C'erano", [[NebbieDash.onLootLine()]])
  NebbieDash._lootLineTrig2 = tempTrigger("C'era una miserabile moneta", [[NebbieDash.onLootLine()]])
  -- ≥2 mucchi: "Raccogli … monete in tutto." (no riga C'erano).
  NebbieDash._lootLineTrig3 = tempTrigger("monete in tutto", [[NebbieDash.onLootLine()]])
  -- Conferme spesa volontaria → grace period per allarme G:
  NebbieDash._goldHaiDivisoTrig = tempTrigger("Hai diviso ", [[NebbieDash.onGoldSpendConfirmLine()]])
  NebbieDash._goldDaiMonetaTrig = tempTrigger("Dai una moneta ", [[NebbieDash.onGoldSpendConfirmLine()]])
  NebbieDash._goldDaiMoneteTrig = tempTrigger(" monete d'oro a ", [[NebbieDash.onGoldSpendConfirmLine()]])
  NebbieDash._goldPosiMonetaTrig = tempTrigger("Posi una moneta.", [[NebbieDash.onGoldSpendConfirmLine()]])
  NebbieDash._goldPosiMoneteTrig = tempTrigger("Posi alcune monete.", [[NebbieDash.onGoldSpendConfirmLine()]])
  NebbieDash._goldPaghiTrig = tempTrigger("Paghi ", [[NebbieDash.onGoldSpendConfirmLine()]])
  -- Cassetta account / pagamenti: "Hai pagato 6.000.000 monete."
  NebbieDash._goldHaiPagatoTrig = tempTrigger("Hai pagato ", [[NebbieDash.onGoldSpendConfirmLine()]])
  NebbieDash._goldAccountSafeTrig = tempTrigger("cassetta di sicurezza di account",
    [[NebbieDash.onGoldSpendConfirmLine()]])
  -- Asta: substring "offerta di " copre "Un offerta" (server) e "Un'offerta".
  NebbieDash._goldAstaTrig = tempTrigger("offerta di ", [[NebbieDash.onGoldSpendConfirmLine()]])
  -- Sage practice a pagamento (prac learning → COSTO_PRAC)
  NebbieDash._goldPracLearningTrig = tempTrigger("Adesso puoi imparare di nuovo",
    [[NebbieDash.onGoldSpendConfirmLine()]])
  -- Altri acquisti / servizi a pagamento (echo → grace)
  NebbieDash._goldAssociaTrig = tempTrigger("Il che ti costa ",
    [[NebbieDash.onGoldSpendConfirmLine()]])
  NebbieDash._goldResurrectTrig = tempTrigger("Con un arcano rituale",
    [[NebbieDash.onGoldSpendConfirmLine()]])
  NebbieDash._goldRentEditTrig = tempTrigger("ho abbassato il costo d'affitto",
    [[NebbieDash.onGoldSpendConfirmLine()]])
  NebbieDash._goldGuildDepTrig = tempTrigger("prosperita' della gilda",
    [[NebbieDash.onGoldSpendConfirmLine()]])
  NebbieDash._goldSlotTrig = tempTrigger("leva della slot machine",
    [[NebbieDash.onGoldSpendConfirmLine()]])
  NebbieDash._goldPracCoinsTrig = tempTrigger("Hai scelto di usare:",
    [[NebbieDash.onGoldSpendConfirmLine()]])
  NebbieDash._goldMailTrig = tempTrigger("coins for the delivery",
    [[NebbieDash.onGoldSpendConfirmLine()]])
  NebbieDash._goldBankThanksTrig = tempTrigger("La ringraziamo.",
    [[NebbieDash.onGoldSpendConfirmLine()]])
  NebbieDash._goldDaiATrig = tempTrigger("Dai a ",
    [[NebbieDash.onGoldSpendConfirmLine()]])
  -- Shop buy EN/IT (myst.shp message_buy via tell): G: spesso ritarda al prompt dopo
  NebbieDash._goldShopEnTrig = tempTrigger("That'll be ",
    [[NebbieDash.onGoldSpendConfirmLine()]])
  NebbieDash._goldShopItPerSoleTrig = tempTrigger("Per sole ",
    [[NebbieDash.onGoldSpendConfirmLine()]])
  NebbieDash._goldShopItInTotaleTrig = tempTrigger("In totale fanno ",
    [[NebbieDash.onGoldSpendConfirmLine()]])
  NebbieDash._goldShopYouNowHaveTrig = tempTrigger("You now have ",
    [[NebbieDash.onGoldSpendConfirmLine()]])
  -- Rent: addebito pensione (reception.cpp) — importo esatto, anche dopo menu
  NebbieDash._goldRentPensionTrig = tempTrigger("Il conto della pensione",
    [[NebbieDash.onRentPensionLine()]])
  -- Trigger gruppo attivi solo durante startSplitFlow (vedi finishSplitFlow).
  -- Substring + validazione in handler (stripColors, pattern server reale):
  --   But you are a member of no group?!
  --   $c0015Your group "nome" consists of:
  --   $c0015Your group consists of:   (senza nome gruppo — prima non matchava)
  NebbieDash._groupSoloTrig = tempTrigger("But you are a member of no group", [[NebbieDash.onGroupSoloLine()]])
  NebbieDash._groupHeaderTrig = tempTrigger("Your group", [[NebbieDash.onGroupHeaderLine()]])
  -- Group follow: capo da "(Head of group)"; portal/pool → enter portal|pool.
  NebbieDash._groupLeaderTrig = tempTrigger("Head of group",
    [[NebbieDash.onGroupLeaderSeenLine()]])
  NebbieDash._groupFollowSoloTrig = tempTrigger("But you are a member of no group",
    [[NebbieDash.onGroupFollowSoloLine()]])
  NebbieDash._groupFollowPortalTrig = tempTrigger("enters a misty portal, and vanishes!",
    [[NebbieDash.onGroupFollowPortalLine()]])
  NebbieDash._groupFollowPoolTrig = tempTrigger("entra nella piscina",
    [[NebbieDash.onGroupFollowPoolLine()]])
  -- Sigilli zona → gt al gruppo (testo prefs sigilli_gt_text).
  NebbieDash._sigilliGtTrig = tempTrigger("I sigilli cedono su ogni cumulo",  -- pragma: allowlist secret
    [[NebbieDash.onSigilliGtLine()]])  -- pragma: allowlist secret
  NebbieDash._combatEndTrig = tempTrigger("La tua parte di esperienza", [[NebbieDash.onCombatEndLine()]])
  NebbieDash._combatEndTrig2 = tempTrigger("La tua esperienza e' aumentata di", [[NebbieDash.onCombatEndLine()]])
  NebbieDash._fallTrig = tempTrigger("Inciampi e cadi per terra.", [[NebbieDash.onFallLine()]])
  -- Shield largo: stessa riga "Ti disarmano e ..." per vola/sfugge (handler sceglie get+wield vs solo wield).
  NebbieDash._disarmTrig = tempTrigger("Ti disarmano e", [[NebbieDash.onDisarmLine()]])
  NebbieDash._hungerTrig = tempRegexTrigger("^Hai Fame\\.", [[NebbieDash.onHungerThirstLine()]])
  NebbieDash._thirstTrig = tempRegexTrigger("^Hai sete\\.", [[NebbieDash.onHungerThirstLine()]])
  -- Elenco armi (vedi sezione dedicata sopra): "Impugni " per popolare la
  -- lista da solo ad ogni wield; le due righe di `identify` per rilevarne il
  -- tipo di danno SOLO quando l'utente esegue quel comando di sua iniziativa.
  NebbieDash._wieldTrig = tempTrigger("Impugni ", [[NebbieDash.onWieldLine()]])
  NebbieDash._stopUsingTrig = tempTrigger("Smetti di usare ", [[NebbieDash.onStopUsingLine()]])
  -- PCRE (non Lua): punto = \.  e whitespace = \s
  NebbieDash._wearBackTrig = tempRegexTrigger("^Ti metti .+ sulle spalle\\.\\s*$", [[NebbieDash.onWearBackLine()]])
  -- Fallback substring se il regex fallisce su varianti spaziature.
  NebbieDash._wearBackTrig2 = tempTrigger("sulle spalle.", [[NebbieDash.onWearBackLine()]])
  NebbieDash._identifyObjTrig = tempTrigger("Tipo di Oggetto", [[NebbieDash.onIdentifyObjectLine()]])
  NebbieDash._identifyDmgTrig = tempTrigger("Tipo di danno:", [[NebbieDash.onIdentifyDamageLine()]])
  -- Archivio identify condiviso: start su "La conoscenza…"; fonte spell/scroll
  -- opzionale; catch-all (^) solo durante la cattura (disabilitato a riposo).
  NebbieDash._identKnowledgeTrig = tempTrigger("La conoscenza ti pervade:",
    [[NebbieDash.onIdentKnowledgeLine()]])
  NebbieDash._identSourceSpellTrig = tempTrigger("Pronunci le parole, 'identify'",
    [[NebbieDash.onIdentSourceSpellLine()]])
  NebbieDash._identSourceScrollTrig = tempTrigger("pergamena di identificazione",
    [[NebbieDash.onIdentSourceScrollLine()]])
  NebbieDash._identLineTrig = tempRegexTrigger("^", [[NebbieDash.onIdentArchiveLine()]])
  if NebbieDash._identLineTrig then pcall(disableTrigger, NebbieDash._identLineTrig) end
  -- Possesso: give → altro PG; drop → terra + richiesta nidentdb hold.
  NebbieDash._identGiveTrig = tempTrigger("Dai ", [[NebbieDash.onIdentGiveLine()]])
  NebbieDash._identDropTrig = tempTrigger("Posi ", [[NebbieDash.onIdentDropLine()]])
  NebbieDash._identDestroyTrig = tempTrigger("Distruggi ", [[NebbieDash.onIdentDestroyLine()]])
  -- Archivio know monster: start su "e' di razza"; catch-all solo in cattura.
  NebbieDash._knowRaceTrig = tempTrigger("e' di razza ", [[NebbieDash.onKnowMonsterRaceLine()]])
  NebbieDash._knowSourceSpellTrig = tempTrigger("Pronunci le parole, 'know monster'",
    [[NebbieDash.onKnowSourceSpellLine()]])
  NebbieDash._knowLineTrig = tempRegexTrigger("^", [[NebbieDash.onKnowArchiveLine()]])
  if NebbieDash._knowLineTrig then pcall(disableTrigger, NebbieDash._knowLineTrig) end
  -- Scadenza spell (vedi SPELL_EXPIRY_PATTERNS sopra): un trigger per riga,
  -- shield su substring esatta fornita dall'utente per ognuna.
  NebbieDash._spellExpiryTrigs = {}
  for _, entry in ipairs(NebbieDash.SPELL_EXPIRY_PATTERNS) do
    local id = tempTrigger(entry.text, string.format("NebbieDash.onSpellExpiredLine(%q)", entry.spell))
    table.insert(NebbieDash._spellExpiryTrigs, id)
  end
  NebbieDash.installTextHighlightTriggers()
  NebbieDash.installDigAutomineTriggers()
  NebbieDash.installChatTriggers()
  if type(NebbieDash.installAchTriggers) == "function" then
    NebbieDash.installAchTriggers()
  end
  -- Speedwalk: conferma stanza (Uscite:/buio) e fail espliciti.
  NebbieDash._swRunTrigs = {}
  local function swTrig(id)
    if id then table.insert(NebbieDash._swRunTrigs, id) end
  end
  swTrig(tempTrigger("Uscite:", [[NebbieDash.onSpeedwalkGameLine()]]))
  swTrig(tempTrigger("E' molto buio qui", [[NebbieDash.onSpeedwalkGameLine()]]))
  swTrig(tempTrigger("È molto buio qui", [[NebbieDash.onSpeedwalkGameLine()]]))
  swTrig(tempTrigger("Non puoi andare da quella parte", [[NebbieDash.onSpeedwalkGameLine()]]))
  swTrig(tempTrigger("Non puoi vedere nulla, stai dormendo", [[NebbieDash.onSpeedwalkGameLine()]]))
  swTrig(tempTrigger("Non riesci a vedere un tubo", [[NebbieDash.onSpeedwalkGameLine()]]))
  swTrig(tempTrigger("Non vedi nient'altro che stelle", [[NebbieDash.onSpeedwalkGameLine()]]))
  if NebbieDash._groupSoloTrig then pcall(disableTrigger, NebbieDash._groupSoloTrig) end
  if NebbieDash._groupHeaderTrig then pcall(disableTrigger, NebbieDash._groupHeaderTrig) end
  -- Anonymous event handler: registrazione additiva per (evento, handler).
  -- Chiamati per nome → sempre la versione piu' recente del codice. Evita il
  -- buco in cui `_eventHandlersRegistered=true` da un package vecchio saltava
  -- handler aggiunti dopo (es. sysDataSendRequest per dig/gold).
  if type(registerAnonymousEventHandler) == "function" then
    NebbieDash._anonHandlerKeys = NebbieDash._anonHandlerKeys or {}
    if NebbieDash._eventHandlersRegistered and not NebbieDash._anonHandlersSeeded then
      -- Migrazione: marchia solo i handler "vecchi" per evitare doppioni.
      -- NON marchiare sysDataSendRequest/gmcp: potevano mancare se il flag
      -- era true da un package precedente all'aggiunta dig/gold.
      local legacy = {
        "sysConnectionEvent::NebbieDash.onConnectionEvent",
        "sysWindowResizeEvent::NebbieDash.onWindowResize",
        "sysInstallPackage::NebbieDash.onInstallPackageEvent",
        "sysUninstallPackage::NebbieDash.onUninstallPackageEvent",
      }
      for _, k in ipairs(legacy) do
        NebbieDash._anonHandlerKeys[k] = true
      end
      NebbieDash._anonHandlersSeeded = true
    end
    local function ensureAnon(event, handlerName)
      local key = event .. "::" .. handlerName
      if NebbieDash._anonHandlerKeys[key] then return end
      registerAnonymousEventHandler(event, handlerName)
      NebbieDash._anonHandlerKeys[key] = true
    end
    ensureAnon("sysConnectionEvent", "NebbieDash.onConnectionEvent")
    ensureAnon("sysWindowResizeEvent", "NebbieDash.onWindowResize")
    ensureAnon("sysInstallPackage", "NebbieDash.onInstallPackageEvent")
    ensureAnon("sysUninstallPackage", "NebbieDash.onUninstallPackageEvent")
    ensureAnon("sysDataSendRequest", "NebbieDash.onDataSendRequest")
    -- GMCP char.base.gold (server lowercase; Mudlet puo' capitalizzare)
    ensureAnon("gmcp.char.base", "NebbieDash.onGmcpCharBase")
    ensureAnon("gmcp.Char.Base", "NebbieDash.onGmcpCharBase")
    NebbieDash._eventHandlersRegistered = true
    NebbieDash._anonHandlersSeeded = true
  end
  NebbieDash.installSpellShortcutTriggers()  -- pragma: allowlist secret
end

-- Ridisegna il pannello quando la finestra principale (o i bordi) cambiano
-- dimensione — senza questo handler positionGUI() viene chiamata solo alla
-- creazione iniziale e il layout resta "congelato" a qualunque dimensione
-- avesse la finestra in quel momento (bug osservato: ridimensionare Mudlet
-- non aggiornava i pannelli). tempTimer(0, ...) perche' la geometria di Qt
-- non e' ancora aggiornata nello stesso istante dell'evento (vedi
-- MUDLET-WIKI-NOTES.md, nota su autowrap/resize).
function NebbieDash.onWindowResize(_, _, _)
  tempTimer(0, [[NebbieDash.positionGUI()]])
end

-- ---------------------------------------------------------------------------
-- Boot — chiamato SIA dallo script "core" (che si esegue ad ogni caricamento
-- del profilo E ad ogni installazione/reinstallazione a caldo del package,
-- senza bisogno di riavviare Mudlet) SIA dallo script "boot" agganciato a
-- sysLoadEvent (ridondanza difensiva per il normale avvio del profilo). E'
-- sicuro chiamarlo piu' volte: `installTriggers()` e' idempotente (smonta e
-- rimonta), `initGUI()`/`initHelpButton()` si limitano a non far nulla se
-- gia' creati. Il piccolo guard sotto evita solo un doppio messaggio
-- "pronto" se, per qualche motivo, boot() venisse chiamato due volte nello
-- stesso istante (es. al primo avvio di Mudlet, se sia lo script "core" sia
-- l'evento sysLoadEvent scattano nello stesso momento).
function NebbieDash.migrateSharedConfigFiles()
  NebbieDash.ensureConfigDir()
  local files = {
    "nebbie-complete-dashboard-package-chars.lua",
    "nebbie-dash-ui.lua",
    "nebbie-spell-shortcuts.txt",
    "nebbie-cast-spells.txt",
    "nebbie-speedwalks.txt",
    "nebbie-hunger-macros.txt",
    "nebbie-item-keywords.txt",
    "nebbie-batch-commands.txt",
    "nebbie-batch-items.csv",
    "nebbie-ident-batch-commands.txt",
    "nebbie-dash-preferences.txt",
    "nebbie-dash-sounds.txt",
    "nebbie-dig-loot.txt",
    "nebbie-ident-db.lua",
    "nebbie-know-db.lua",
  }
  for _, f in ipairs(files) do
    NebbieDash.migrateConfigFileIfNeeded(f)
  end
  NebbieDash.ensureDefaultConfigFiles()
end

-- forceAnnounce: true da nfix (messaggio "pronto" anche se boot recente).
function NebbieDash.boot(forceAnnounce)
  local now = os.time()
  if NebbieDash._mainLoaded and NebbieDash._lastBootTime and (now - NebbieDash._lastBootTime) < 2 then
    return
  end
  NebbieDash._lastBootTime = now
  NebbieDash.migrateSharedConfigFiles()
  NebbieDash.loadStore()
  NebbieDash.loadIdentDb()
  NebbieDash.loadKnowDb()
  NebbieDash.loadUiStore()
  NebbieDash.loadPreferences()
  NebbieDash.loadSoundsConfig()
  NebbieDash.prefs.sidebar_mode = "dock"
  NebbieDash.sidebarMode = "dock"
  NebbieDash.loadSpeedwalks()
  NebbieDash.loadSpellCastConfig()
  NebbieDash.loadHungerMacros()
  NebbieDash.loadItemKeywords()
  NebbieDash.loadDigLootRules()
  NebbieDash.loadBatchCommands()
  NebbieDash.loadBatchItems()
  NebbieDash.installTriggers()
  if type(NebbieDash.installSigilliAliases) == "function" then  -- pragma: allowlist secret
    NebbieDash.installSigilliAliases()  -- pragma: allowlist secret
  end
  NebbieDash.purgeLegacyKeypadKeys(true)
  if NebbieDash._upgradeFromVer then
    NebbieDash.teardownGui()
  end
  NebbieDash.destroyLegacyGuiWindows()
  NebbieDash.initGUI()
  NebbieDash.initHelpButton()
  if NebbieDash.chatEnabled ~= false then
    NebbieDash.initChatWindow()
  end
  if type(NebbieDash.maybeIdentSyncOnBoot) == "function" then
    NebbieDash.maybeIdentSyncOnBoot()
  end
  NebbieDash._mainLoaded = true
  NebbieDash.ensurePackageDownloadHandlers()
  NebbieDash.ensurePackageUpdateEventHandler()
  -- npackageupdate richiama boot() 2–3 volte (script + sysInstall + PostInstall):
  -- UI si rimonta, ma i messaggi utente restano una sola volta.
  local announce = true
  if not forceAnnounce then
    local t = os.time()
    if NebbieDash._bootAnnounceAt and (t - NebbieDash._bootAnnounceAt) < 90 then
      announce = false
    else
      NebbieDash._bootAnnounceAt = t
    end
  else
    NebbieDash._bootAnnounceAt = os.time()
  end
  if announce then
    if NebbieDash._upgradeFromVer then
      cecho("<yellow>[NebbieDash] Aggiornamento v" .. NebbieDash._upgradeFromVer ..
        " → v" .. NebbieDash.version .. ".\n")
      cecho("<grey>[NebbieDash] Prossimi aggiornamenti: <yellow>npackageupdate<grey>. "
        .. "Se la barra e' nera: <yellow>nfix<grey>.\n")
      NebbieDash._upgradeFromVer = nil
    end
    cecho("<green>[NebbieDash] v" .. NebbieDash.version .. " pronto (" ..
      tostring(NebbieDash.effectiveSidebarMode()) .. " sidebar). Usa <yellow>nresync<green> dopo il login.\n")
    NebbieDash.printPackageVersionHint()
    NebbieDash.warnMissingWindowMoveDeps(forceAnnounce and true or false)
  else
    -- Upgrade gia' annunciato al primo boot di questa install: scarta il flag.
    NebbieDash._upgradeFromVer = nil
  end
  -- Sempre: se CTUW manca, installa (warnMissing gia' prova sul boot announce;
  -- maybeEnsure e' no-op se pending fresco o gia' presente).
  if type(NebbieDash.maybeEnsureConvertToUserWindow) == "function" then
    NebbieDash.maybeEnsureConvertToUserWindow()
  end
  -- Check GitHub: se main e' avanti, suggerisce npackageupdate (silenzioso se ok).
  if NebbieDash._bootVerCheckTimer and type(killTimer) == "function" then
    pcall(killTimer, NebbieDash._bootVerCheckTimer)
    NebbieDash._bootVerCheckTimer = nil
  end
  if type(tempTimer) == "function" then
    NebbieDash._bootVerCheckTimer = tempTimer(1.5, function()
      NebbieDash._bootVerCheckTimer = nil
      if type(NebbieDash.scheduleRemotePackageUpdateCheck) == "function" then
        NebbieDash.scheduleRemotePackageUpdateCheck({ quietOk = true })
      end
    end)
  end
end

function NebbieDash.runFix()
  NebbieDash._lastBootTime = nil
  NebbieDash._bootAnnounceAt = nil
  NebbieDash._windowMoveWarnAt = nil
  NebbieDash._ctuwInstallPending = nil
  NebbieDash._ctuwInstallAttempt = 0
  NebbieDash._ctuwDownloadSaveTo = nil
  NebbieDash._ctuwGaveUp = nil
  NebbieDash.teardownGui()
  NebbieDash.boot(true)
  cecho("<green>[NebbieDash] nfix completato.\n")
end
