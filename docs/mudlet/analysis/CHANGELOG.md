# CHANGELOG — nebbie-complete-dashboard-package

## 1.16.59 — 2026-12-14

- **ncfgsync spell-shortcuts**: l'export non perdeva piu' il `!` dei grezzi;
  dopo il pull gli alias vengono rimontati (non solo riletti in memoria).
  Ricorda: il merge resta **solo additivo** (non sovrascrive chiavi gia' presenti).

## 1.16.58 — 2026-12-14

- **Shortcut grezzi**: `via = !pray darkstar aiuto` manda il comando cosi'
  com'e' (niente cast/apici). Argomenti extra si appendono (`via x`).

## 1.16.57 — 2026-12-14

- **nspellaliases**: alias con bersaglio (`min bob`) usavano `%s` Lua invece di
  `\s` PCRE — non scattavano e il MUD rispondeva coi "sacri simboli".
  Ora `min` / `min bob` / `c min bob` espandono a `cast 'minor heal' …`.
- **help**: rimossa la riga `identify <arma>` (non e' un comando del MUD).
- **cast-spells.txt**: non piu' citato/creato — era del pannello spell GUI
  rimosso.

## 1.16.56 — 2026-12-13

- **Sanc/fireshield fine**: come RESANK dispel, banner ×3 rosso su giallo —
  `RESANC` a fine sanctuary, `REFIRE` a fine fireshield.

## 1.16.55 — 2026-12-10

- **Avviso update al login**: se la cache diceva gia' "sei a giorno" (es.
  1.16.53) non restava bloccata 6 ore senza controllare main — cosi'
  compare di nuovo la notifica quando esce una versione nuova.

## 1.16.54 — 2026-12-10

- **nchat gossip**: il tuo `gossip`/`gos` non compare piu' come `[say]`.
  In nchat si vede `[gos]` (gli altri restano gossip ricevuto → `[gos]`).
- **Avviso update**: niente piu' doppio messaggio (cache vN + fetch vN+1).
- **Ach silent**: se durante il refresh silenzioso il PG non e' ancora
  pronto, le righe restano nascoste (non riparte lo scroll in chiaro).

## 1.16.53 — 2026-12-09

- **Fireshield highlight**: warning e dissolve evidenziati nello scroll
  (nero su arancio / giallo su arancio scuro — palette distinta da
  sanctuary rosso/bianco). Messaggi da `constants.cpp`. Prefs
  `text_highlights`; suono opzionale `fireshield_gone=`.

## 1.16.52 — 2026-12-05

- **c/r/m spell a due parole**: `c know monster` non diventa piu'
  `cast 'know' monster`. Il parser spezza spell/bersaglio usando la
  lista nomi del server (prefisso piu' lungo), cosi' funzionano anche
  `true sight`, `word of recall bob`, ecc.

## 1.16.51 — 2026-12-03

- **nsigilli alias a runtime**: dopo `npackageupdate` Mudlet a volte non
  crea i nuovi Alias XML e il comando finiva al MUD senza risposta. Ora
  `boot` / `ntriggers` rimontano `nsigilli` con `tempAlias`.

## 1.16.50 — 2026-12-02

- **nsigilli match**: la riga deve *cominciare* con
  `I sigilli cedono su ogni cumulo` (non basta contenerla in mezzo).

## 1.16.49 — 2026-12-02

- **nsigilli**: quando compare `I sigilli cedono su ogni cumulo`, manda
  `gt <testo>` al gruppo. Prefs `sigilli_gt` (default on) e
  `sigilli_gt_text` (default `sigilli cedono!`). Comando
  `nsigilli [on|off|status|set <testo>]`.

## 1.16.48 — 2026-11-24

- **ngroupfollow**: segue il capo gruppo in portal/pool. Il capo e' chi
  ha `(Head of group)` nell'output di `group` (si aggiorna da solo).
  Portal → `enter portal`; piscina → `enter pool`. Prefs `group_follow`
  (default on). Non scatta se sei tu il capo.

## 1.16.47 — 2026-11-23

- **Fix drag barra Equip**: `enableClickthrough(...)` abilitava il
  pass-through dei click (barra grigia ma non trascinabile). Ora
  `disableClickthrough` + `createLabel(..., 0)`. Durante il drag un poll
  aggiorna la larghezza anche quando il mouse esce dalla maniglia (8px).

## 1.16.46 — 2026-11-22

- **Maniglia Equip visibile**: la MiniConsole non copre piu' il bordo di
  drag (lascia 8px liberi); barra grigio-blu ben visibile e cliccabile.
  Prima (1.16.45) la maniglia restava sotto il pannello e non si vedeva.

## 1.16.45 — 2026-11-22

- **Larghezza Equip trascinabile**: sul bordo destro della colonna Equip
  c'e' una maniglia verticale; trascinala per cambiare la larghezza
  (150–900 px). Disattiva l'auto-width e salva in `nebbie-dash-ui.lua`
  (come `nwidth`). `nwidth auto` / `nlayout` ripristinano l'automatico.

## 1.16.44 — 2026-11-22

- **nach raccolta solo porta 4000**: prefs `ach_port = 4000` (0 = tutte).
  Su altre porte (es. 4002) niente refresh automatico, `nach refresh`,
  parse lista né update live — cosi' i dati di produzione non si
  mescolano con il test.

## 1.16.43 — 2026-11-22

- **nach refresh silenzioso**: al login nasconde davvero lo scroll di
  `achievements all` (`deleteLine` sulle righe lista/pager). Prima il
  messaggio diceva “in silenzio” ma l’output restava visibile.

## 1.16.42 — 2026-11-22

- **nach hotkey Mac**: tolto **Cmd+Shift+A** (su macOS apre “Search man
  Page Index in Terminal”). Resta **Control+Shift+A**; su Mac anche
  **Option+Shift+A**.

## 1.16.41 — 2026-11-22

- **nach hotkey Mac**: oltre a Control+Shift+A, anche **Cmd+Shift+A**
  (`Meta` in Mudlet). Su macOS Control e Command sono tasti diversi.
  *(superseded da 1.16.42)*

## 1.16.40 — 2026-11-22

- **nach**: `ach_page_size` in `nebbie-dash-preferences.txt` (default **15**,
  range 5–50); quante voci per pagina. Ricarica con `npreferencesreload`.

## 1.16.39 — 2026-11-22

- **nach UI**: selettore **soglia** (Tutte / 1 / 10 / 100 / …) — raggruppa
  gli achievement per obiettivo (`max`) dello scalino mostrato. I bottoni
  si aggiornano dai dati del toon/filtro tipo.

## 1.16.38 — 2026-11-22

- **nfont / font_size**: default **15**; salvato in
  `nebbie-dash-preferences.txt` (`font_size = …`), non in ui.lua e non in
  ncfgsync (per-macchina).

## 1.16.37 — 2026-11-22

- **nfont**: regola il font di tutte le finestre dashboard (equip, chat,
  nach, ident, …), indipendente dal font Mudlet; `nfont +` / `nfont -`.

## 1.16.36 — 2026-11-22

- **nach UI**: pagine da **20** (era 30).

## 1.16.35 — 2026-11-22

- **nach UI**: elenco a pagine (link prec/succ); barre progresso a
  blocchi pieni (`█`/`░`) al posto di `#`/`-`. Filtri cat/ordine invariati.

## 1.16.34 — 2026-11-21

- **nach sync VPS**: `/v1/ach` sull'hub ident (stesso token); pull/push per
  toon (merge per `prog`). Al login del toon: pull + `achievements all`
  silenzioso (`ach_auto_refresh` / `ach_sync`). Richiede aggiornamento
  `tools/ident-sync-server` sul VPS.

## 1.16.33 — 2026-11-21

- **nach / nachievements**: finestra achievement per toon (port Nebbie
  Achievement). File `ndashboard/achievement/<PG>.lua`, migrazione da
  `~/…/achievement/`, update live, scalini, Ctrl+Shift+A, `nach refresh`.

## 1.16.32 — 2026-11-21

- **suoni macOS**: gli `.aiff` di sistema non partivano con `playSoundFile`
  (SDL) → fallback `afplay`; `ndig testsound [humber|dig_done|dig_warn]`.

## 1.16.31 — 2026-11-21

- **ndig**: se `dig` non attivava `active` (sysDataSendRequest assente / dig
  via script), ora: alias `^dig$`, attivazione al primo feedback MUD se
  `armed`, registrazione additiva di `sysDataSendRequest`.

## 1.16.30 — 2026-11-21

- **nchat**: think non piu' duplicato (un solo trigger `:: '` / `|| '`).

## 1.16.29 — 2026-11-21

- **nchat**: cattura anche **think** immortali (`Tu pensi :: '…'`,
  `::Nome:: '…'`) e think superni (`||`).

## 1.16.28 — 2026-11-20

- **ncfgsync**: sync dei file di config `ndashboard` sullo stesso hub/token
  di `nidentsync`. Merge **additivo** (aggiunge chiavi/righe mancanti, non
  sovrascrive). Include shortcut, cast-spells, speedwalks, hunger macros,
  item-keywords, dig-loot, preferenze whitelist, batch. Esclusi sounds e
  cache PG/UI. Server: `GET/POST /v1/config*` in `tools/ident-sync-server`.
  Comandi: `ncfgsync` / `ncfgpull` / `ncfgpush` / `ncfgsync list`.

## 1.16.27 — 2026-11-20

- **ndig off**: ripristina l'arma `dig_combat` (umber) e ripone `dig_tool`
  nello zaino. Se combat e' gia' in mano, non rifa lo swap.

## 1.16.26 — 2026-11-20

- **ndig umber**: allo swap combat/dig_tool fa sempre `rem`+`put` dell'arma
  da riporre (`dig_tool` / `dig_combat`), anche se l'eq cache non ha
  «impugnato» aggiornato — prima poteva mancare il put nello zaino.

## 1.16.25 — 2026-11-20

- **ndig**: a filone esaurito, dopo loot zaino torna anche `drop 1 coin`
  (marca stanza, come dadomud). Se lo zaino manca, droppa comunque la moneta.

## 1.16.24 — 2026-11-20

- **nhelp**: comandi divisi per sezione (ordine alfabetico in ciascuna);
  include ndig/ndigloot e alias mancanti. `ndig help` con riassunto.
  La finestra help si aggiorna a ogni riapertura.

## 1.16.23 — 2026-11-20

- **ndig**: trigger frantumi generico (`cade a terra in frantumi`) — cattura
  anche `A mining pick …`, non solo `Piccone …`. Su `Forse usando l'attrezzo
  adatto` riprende `dig_tool` invece di spegnere. Fame/sete e cambio dig non
  si pestano sullo zaino (coda reciproca).

## 1.16.22 — 2026-11-20

- **ndig**: se il piccone cade in frantumi, lo script prende un nuovo `dig_tool`
  dallo zaino **senza** `rem`/`put` dell'arma cache (mani gia' vuote). Evita
  `Non lo stai usando` / `Non hai nessun piccone` dopo la rottura.

## 1.16.21 — 2026-11-20

- **ndig loot**: a filone esaurito, dopo `inv` mette in zaino i keep e droppa
  il resto (file `nebbie-dig-loot.txt`: `keep`/`exclude`/`drop`). Default:
  oro/mithril/acciaio + pietre (no carbone). `ndigloot` / `ndig loot`.

## 1.16.20 — 2026-11-20

- **ndig**: default `dig_tool = pic` (matcha piccone e pick).

## 1.16.19 — 2026-11-20

- **ndig / automine** (da dadomud): `ndig` impugna piccone dallo zaino;
  al primo `dig` partono retry 24s, swap umber, ripresa dopo sanc/piccone
  rotto, filone esaurito (`inv`+`drop 1 coin`), refresh/true sight.
  `ndig off|tool|combat|status`. Suoni: file in `nebbie-dash-sounds.txt`
  oppure fallback suoni di sistema (Linux/Windows/macOS).

## 1.16.18 — 2026-11-18

- **nchat**: cattura anche **sign** (`Tu hai detto '…'`,
  `[Nome], con i segni, dice '…'`).

## 1.16.17 — 2026-11-18

- **nchat**: cattura anche **telepathy** (`Tu mandi a … il pensiero '…'`,
  `[Nome] ti manda il pensiero '…'`).

## 1.16.16 — 2026-11-18

- **nchat**: cattura anche skill **sending** / messenger (`Mandi a … il
  messaggio '…'`, `[Nome] ti manda il messaggio '…'`).

## 1.16.15 — 2026-11-18

- **nidentdb**: se un toon re-identa un pezzo già in DB assegnato a un altro
  toon, il **possesso passa** a chi identa (messaggio in console; filtro PG
  usa il detentore attuale, non lo storico `byCharacter`).
- **Sync VPS**: resta **manuale** (`nidentsync`) salvo `ident_sync_on_boot =
  on` all’apertura profilo — non parte da solo a ogni identify.

## 1.16.14 — 2026-11-18

- **ngoldalert**: non segnala più come furto `account buy …` (cassetta
  account / Platino) né l’echo `Hai pagato N monete.` (importo in coda).

## 1.16.13 — 2026-11-18

- **nidentui archivio**: dopo conferma resta su **stesso tab e stessa pagina**
  (non salta più ad Archiviati / pagina 1).
- **nidentui pagine**: tasti `[«« inizio]` e `[fine »»]`.
- **Slot manuali**: eq/resync/rebuild **non** riaggiungono slot se
  `wearSlotsManual`; repair al load se un tag manuale aveva N>1 slot
  (effetto del bug precedente).

## 1.16.12 — 2026-11-18

- **nidentui**: gli **archiviati** restano **solo** in `[Archiviati]` (niente
  più tab Tutti; Attivi non li mostra). `isIdentArchived` più robusto;
  reset filtri torna ad Attivi.

## 1.16.11 — 2026-11-18

- **nidentui lista**: numerazione **progressiva** tra le pagine (pag.2 continua
  da 13…, non riparte da 1).

## 1.16.10 — 2026-11-18

- **nidentui**: riattivato doppio-clic **convertToUserWindow** (stacca fuori /
  rientra in Mudlet). Era disabilitato in 1.16.8 per le shell vuote; con il
  fix di `openUserWindow` non serve più bloccarlo.

## 1.16.9 — 2026-11-18

- **nidentui rebuild**: sincrono (niente `tempTimer` — non resta più appeso
  e non apre una seconda finestra se rilanci `nidentui`); non chiama più
  `closeUserWindow` sul nome Adjustable (poteva freezare); nuovo nome
  container `NebbieDashIdentUiPanel` per evitare collisioni con shell OS
  legacy; chiude solo orfani CTUW/legacy.
- **Slot**: rimosso **`incoccata`** da equip/picker (resta `come luce`).

## 1.16.8 — 2026-11-18

- **nidentui**: fix finestre OS **vuote/duplicate** — su Adjustable `show()`
  non chiama più `openUserWindow` (creava shell vuote omonime); su rebuild
  chiude gli orfani; disabilita doppio-clic CTUW su nidentui; migra via da
  UserWindow nativo / CTUW staccato verso Adjustable dentro Mudlet.

## 1.16.7 — 2026-11-18

- **nidentui**: dopo impostazione manuale dello slot torna alla **lista**
  (non al dettaglio). Picker: link `[« lista]`.
- **nidentui create/rebuild**: preferisce **Adjustable.Container** (dentro
  Mudlet, ancorato a destra come `nswui`); UserWindow OS solo come fallback.
  Continua a **non** chiamare `:load()` (evita UI invisibile con CTUW).

## 1.16.6 — 2026-11-18

- **nidentui rebuild**: fix crash Mudlet — teardown UserWindow nativo senza
  combinare `:delete` + `deleteWindow` + `closeUserWindow` (double-free Qt);
  niente detach CTUW su backend `userwindow`; ricrea deferred (`tempTimer 0.2`);
  geometria sempre in `"Npx"`.

## 1.16.5 — 2026-11-18

- **nidentui**: size/pos di default `560x480` @ `(80,80)` su create/rebuild;
  reset automatico se geometria sballata (stato post-chiusura Mudlet).
  UserWindow resta una finestra OS (può aprirsi “fuori” da Mudlet: normale).
- **Slot wear**: aggiunti **`come luce`** e **`incoccata`** (eqWhere server)
  al picker manuale e alla lista equip.

## 1.16.4 — 2026-11-18

- **nidentui**: con Adjustable+CTUW la UI poteva risultare `alive=true` ma
  **invisibile** (stato da `:load()`). Ora usa **UserWindow nativo** (niente
  Adjustable/load), migra automaticamente le sessioni Adjustable, cancella
  i save AdjustableContainer, forza geometria/show/`openUserWindow`.

## 1.16.3 — 2026-11-18

- **nidentui + convertToUserWindow**: il check `Geyser.windowList` poteva
  dichiarare morta una UI staccata in UserWindow; destroy non puliva
  `*userWindow`; `convertAdj.Init` richiamato da noi ri-wrappava
  `Adjustable.Container.new` e poteva romperlo. Ora: alive via `get_width`,
  detach/delete del UserWindow CTUW, niente Init ridondante, fallback
  `Geyser.UserWindow` se Adjustable fallisce, `nidentui debug`.

## 1.16.2 — 2026-11-18

- **nidentui**: fix apertura inaffidabile — dopo `:load()` la finestra poteva
  restare nascosta (serviva un secondo `nidentui`); dopo update/package
  reload i riferimenti Geyser stale facevano “aprire” senza UI. Ora: check
  alive + ricrea se morta; sempre `show` dopo create/load; `nidentui rebuild`
  per forzare. Stesso show-dopo-load su `nswui`.

## 1.16.1 — 2026-11-17

- **nautosplit / loot**: riconosce il riepilogo multi-mucchio del server
  (`Raccogli da … N mucchi di monete, TOT monete in tutto.` e variante da
  terra). Prima solo `C'erano N monete.` → niente Bottino/split con ≥2
  mucchi (es. Sauron). Ignora echo stanza `$n raccoglie …`.

## 1.16.0 — 2026-11-17

- **nidentui / slot wear**: slot bilaterali unificati in un solo nome —
  dito L/R → **alle dita**, polso L/R → **ai polsi**, orecchio L/R →
  **alle orecchie** (lista, dettaglio, editor, filtro `nidentui slot dito`).

## 1.15.99 — 2026-11-17

- **convertToUserWindow**: fix loop infinito. `mudlet.github.io` serve uno
  **stub senza script** (Package Manager ok, `convertAdj` assente). Ora
  scarichiamo la copia buona da `deps/` sul nostro repo (fallback raw GitHub
  Mudlet); max **2** tentativi poi stop; path download unici; `nfix`
  resetta `gaveUp`.

## 1.15.98 — 2026-11-17

- **convertToUserWindow**: fix — dopo `npackageupdate` lo stato in memoria
  (`_windowMoveWarnAt` / pending) poteva far **saltare in silenzio**
  l’auto-install. Ora: reset CTUW ad ogni cambio versione; il debounce 90s
  limita solo i messaggi, non l’install; `maybeEnsure` su ogni boot.

## 1.15.97 — 2026-11-17

- **convertToUserWindow**: install più robusto — `downloadFile` +
  `installPackage(file)` (URL ufficiale mudlet.github.io, fallback GitHub);
  se il package risulta in Package Manager ma `convertAdj` manca (download
  senza install completa), **uninstall + reinstall**; watchdog 20s e secondo
  tentativo; ritento anche sui boot silenziosi dopo `npackageupdate`.
  `nfix` resetta lo stato pending.

## 1.15.96 — 2026-11-17

- **GUI**: colonna sinistra = **solo Equip** (rimossa la lista speedwalk sotto).
  Speedwalk solo via **`nswui`**. `nheights` / `nleftheights` / `nspellwarn`
  segnalano obsoleto.
- **nhelp**: elenco aggiornato (nswui/nsw, nidentsync, nchat, ngoldalert, …);
  puliti comandi legacy.

## 1.15.95 — 2026-11-17

- **Sirio / login**: riconoscimento PG anche da **GMCP `char.base.name`** (menu
  account e riconnessione da altro PC). Prompt immortali senza `%N` (`R###>>`,
  `R### […]>>` = prompt #40/#41) e `Nome R###>>` senza brackets.

## 1.15.94 — 2026-11-17

- **convertToUserWindow**: all’apertura profilo, se manca, **installazione
  automatica** su quel profilo (`installPackage` URL ufficiale). I package
  Mudlet restano per-profilo; non esiste un install globale. Preferenza
  `auto_install_convert_to_userwindow = off` per solo avviso.

## 1.15.93 — 2026-11-17

- **Boot**: se manca `convertToUserWindow` (package per staccare/spostare le
  finestre floating con doppio-click), avviso all’apertura del profilo con
  istruzioni `mpkg install` / `installPackage`. Anche se manca
  `Adjustable.Container` (Mudlet troppo vecchio).

## 1.15.92 — 2026-11-17

- **Boot announce**: durante `npackageupdate` il messaggio «v… pronto» (e l’hint
  versioni) compare **una sola volta**; `nfix` lo ristampa sempre.

## 1.15.91 — 2026-11-17

- **Sync prompt**: durante `npackageupdate` `boot()` può partire più volte —
  il prompt token compare **una sola volta** (debounce 90s + un solo timer).

## 1.15.90 — 2026-11-17

- **Ident / Sirio**: personaggi in `ident_exclude_chars` (default `Sirio`) non
  archiviano identify, non compaiono in GUI/filtri e non entrano in sync; entry
  già solo-Sirio vanno in Deleted al load.
- **Sync token all'avvio**: se manca il token, prompt con URL fissa
  (`https://nebbie.wizmorgan.it/nebbie-ident`). Solo parametro: token via
  `nidentsync token …`. `nidentsync skip` / link «più tardi» = configuri dopo
  (`ident_sync_skip_prompt`). `nidentsync setup` ripropone il prompt.

## 1.15.89 — 2026-11-17

- **Ident / soft-delete**: `nidentui` tab **Attivi | Deleted | Tutti**. Elimina → archivia
  (ripristinabile); purge definitivo solo da Deleted. `Distruggi …` (comando in gioco) marca
  `destroyed` e sposta in Deleted.
- **Rename oedit**: stesso `vnumOriginario` + stesse stats → aggiorna nome e tiene
  `formerNames[]` (niente doppione cieco).
- **Sync VPS**: `nidentsync` / `nidentpull` / `nidentpush` + preferenze
  `ident_sync_url` / `ident_sync_token` / `ident_sync_on_boot`. Server in
  `tools/ident-sync-server/`.

## 1.15.88 — 2026-11-17

- **nswui**: pannello floating speedwalk (lista path, sezioni, click per avviare).
- **Motore speedwalk intelligente**: un passo alla volta; conferma con `Uscite:` /
  buio; fail (uscita bloccata, caduta, disarmo, …) o timeout → pausa; ripresa con
  `nsw resume` / `nsw skip` / `nsw stop`. Controllo manuale di movimento → pausa.
- Path già in `profiles/ndashboard/nebbie-speedwalks.txt` (come gli ident). Sync
  VPS remota **non** inclusa in questa release (ramo laterale ident-sync non mergiato).

## 1.15.87 — 2026-11-17

- **nchat / clantell**: logga anche clan/casata (`Tu dici al clan/casata '…'`,
  `[Nome] dice al clan/casata '…'`). Era pronto in 1.15.70 su un branch laterale
  ma non era su `main`.

## 1.15.86 — 2026-11-17

- **nautosplit**: di nuovo controlla `group` prima di `split`. Se sei da solo
  non manda split (solo messaggio grigio). Loot multipli in coda accumulano
  l'importo in un solo controllo gruppo.

## 1.15.85 — 2026-11-17

- **nidentui resize**: allargando la finestra il testo si riadatta (`setWindowWrap`
  + refresh); niente più troncatura fissa a 70 caratteri sugli affects.
- **nidentui slot**: catalogazione per posizione indossabile — imparata da `eq`
  (`neq`/`nresync`) e/o tag manuale `[imposta slot]`. Filtri
  `nidentui slot …` / `[slot: …]`, sort `[sort slot]`.

## 1.15.84 — 2026-11-16

- **ngoldalert / asta**: match anche `Un offerta` (spazio, come in auction.cpp),
  oltre a `Un'offerta`.

## 1.15.83 — 2026-11-16

- **ngoldalert / asta**: il tell `[Il Banditore] 'Un offerta di N…'` non
  matchava (ancora a inizio riga + apostrofo). Ora legge l'importo e sopprime
  il calo G: del `bid` (anche ritardato al prompt successivo).

## 1.15.82 — 2026-11-16

- **nautosplit**: `C'erano 60.000 monete.` (migliaia con punto) non matchava
  `%d+` → loot ok ma nessuno `split`. Ora usa `parseGroupedInt` come l'exp.

## 1.15.81 — 2026-11-16

- **nautoloot**: riconosce `La tua esperienza e' aumentata di 28.845 punti.`
  (e parte di gruppo) con separatori migliaia — prima `%d+` falliva e il loot
  automatico non partiva anche con `nautoloot on`.

## 1.15.80 — 2026-11-16

- **ngoldalert / shop EN**: niente falso positivo su tell tipo
  `[Gwynyar] ti dice 'That'll be 3.750 coins, please.'` (e varianti myst.shp
  IT/EN). Registra l'importo atteso (come il rent) perche' `G:` spesso scende
  solo al prompt successivo, oltre la grace breve del comando `buy`.

## 1.15.79 — 2026-11-16

- **Avviso aggiornamento**: al boot Mudlet e alla connessione al MUD controlla
  `PKG_VER` su GitHub (`main`). Se c'e' una versione piu' nuova, stampa
  `Nuova versione disponibile… Digita npackageupdate`. Alias manuale:
  **`npackagecheck`**. Throttle 6 ore (reminder immediato se gia' noto che sei
  indietro). Non scarica da solo.

## 1.15.78 — 2026-11-16

- **ngoldalert**: altre spese volontarie dal codice server — associa, mail,
  resurrect, riparazioni (`Dai a … monete`), rent editor, deposito gilda,
  slot machine, prac monete→XP, banca (`La ringraziamo`).

## 1.15.77 — 2026-11-16

- **ngoldalert**: niente falso positivo su `prac learning` (acquisto sessioni dal
  saggio, `Adesso puoi imparare di nuovo.....` / comando `prac`/`practice`).

## 1.15.76 — 2026-11-15

- **ngoldalert**: niente falso positivo in morte (`G:` → 0, monete sul cadavere).
- **ngoldalert**: avviso più visibile — banner differito (non in coda al prompt),
  overlay floating centrato ~7s, echo anche in finestra chat se aperta.

## 1.15.75 — 2026-11-13

- **ngoldalert**: niente falso positivo sul `rent` — riconosce
  `Il conto della pensione e' di N monete.` e sopprime il calo G: di pari
  importo al rientro in gioco (la grace breve non bastava per il menu).

## 1.15.74 — 2026-11-12

- **ngoldalert**: niente falso positivo su acquisti shop tipo
  `Dai 3.500 monete d'oro a …` (il punto migliaia faceva fallire il match
  della spesa volontaria). Stesso fix per `Paghi` / offerte asta.

## 1.15.73 — 2026-11-12

- **ngoldalert / prompt**: numeri con separatori migliaia (`G:20.473.670`,
  `x:-67.358.500`) — prima leggeva solo `20` / `-67`.

## 1.15.72 — 2026-11-12

- **ngoldalert fix**: parsing `G:` / `g:` con spazio opzionale (`G: 123`);
  monitoraggio anche via GMCP `char.base.gold`; alias `ngoldalert` senza
  argomenti mostra stato/diagnostica (se non vedi mai un G:, manca `%g` nel
  prompt o GMCP).

## 1.15.71 — 2026-11-12

- **Allarme monete sottratte** (`ngoldalert`): monitora `G:` sul prompt e
  avvisa se scende senza un’azione volontaria. Il furto riuscito è
  silenzioso per la vittima — l’unico segnale affidabile è il prompt.
  Ignora split / give coin / drop coin / pagamenti shop-asta (comando inviato
  o echo `Hai diviso` / `Dai … monete` / `Posi … monete` / `Paghi`). Preferenza
  `gold_alert`; suono opzionale `gold_loss=` in `nebbie-dash-sounds.txt`.

## 1.15.67 — 2026-11-09

- **nidentui**: testo guida senza `&lt;…&gt;` (cecho li mostrava letterali);
  argomenti indicati come `[testo]` / `[Pg]`.

## 1.15.66 — 2026-11-09

- **nidentui**: finestra floating per gestire l’archivio identify — lista
  paginata, filtri (testo / PG / solo cedibili), sort, dettaglio, elimina con
  conferma, toggle cedibile, assegna possesso al PG attivo, export CSV.
  Anche `nidentdb ui` / `nidentdb del <oggetto>`.

## 1.15.65 — 2026-11-09

- **Sirio / prompt immortale**: il trigger usava pattern Lua (`%]`/`%s`) in
  `tempRegexTrigger` (PCRE) → non scattava mai; serviva sempre `nchar Sirio`.
  Corretto a `\]\s*>>\s*$` + fallback substring `]>>`. Stesso bug sul trigger
  «sulle spalle» (wear zaino).

## 1.15.64 — 2026-11-08

- **usa / slot schiena**: `onWearBackLine` chiudeva il guard con
  `endWeaponSwapGuard(false)` azzerando lo stash; un `Smetti di usare` zaino in
  ritardo svuotava «sulla schiena» e il timeout non poteva ripristinare. Ora
  `end(..., false)` spegne solo busy e lascia lo stash fino al restore del timeout.

## 1.15.63 — 2026-11-08

- **Finestra floating chat** (`nchat`): raccoglie say, gt/gtell, tell, whisper,
  ask, gossip, shout (formati `act.comm.cpp`). Preferenza `chat_window` in
  `nebbie-dash-preferences.txt`.

## 1.15.62 — 2026-11-08

- **Ident possesso (cedibile)**: give/drop aggiornano il DB solo se l’oggetto è
  `cedibile`. Auto con flag identify `PROCAREA-REWARD`; override con
  `nidentdb cedibile|noncedibile <oggetto>`. Match stretto (niente “Anello dei nani”
  → “anello varco…”).
- **usa / slot schiena**: evita che un `Smetti di usare` zaino in ritardo lasci
  «sulla schiena» vuoto; stash + restore e timeout più lungo sul cambio arma.

## 1.15.61 — 2026-11-08

- Docs/messaggi: **non esiste** “Installa da URL” in Package Manager. Istruzioni corrette:
  `lua installPackage("…")` o drag-and-drop del link sul profilo.

## 1.15.60 — 2026-11-08

- **npackageupdate**: non usa più solo jsDelivr `@main` (poteva restare stale, es.
  1.15.56). Risolve lo SHA tip di `main` via GitHub API e scarica il `.mpackage`
  pinnato a quel commit.

## 1.15.59 — 2026-11-08

- **Know al look in stanza**: accanto al nome mob già in archivio appende tag
  `[L51 | SUSC:… | IMM:… | RESI:… | HR>+4]` (info critiche; resto in `nknowdb`).
- **`+N` = soglia hitroll arma** (non un tipo): armi +0..+N → 0 danni; serve +N+1.
  ENERGY resta un tipo; `+4` è separato (`hitrollResistMax` / `hitrollImmuneMax`).

## 1.15.58 — 2026-11-08

- **Know monster highlight**: evidenzia livello (`N^`), riga suscettibile (giallo su
  rosso), resistente, immune; riepilogo `[Know]` a fine cast.
- Se un tipo è sia immune sia resistente, in archivio/riepilogo resta solo **immune**.
- Parser: tollera `HOLD .` / `POISON .`.

## 1.15.57 — 2026-11-08

- **Highlight `<impugnato>`**: colora solo la stringa `<impugnato>`, non il nome arma.
- **Autosplit**: non invia più `group` a ogni loot/cadavere; `split <importo>` diretto.

## 1.15.56 — 2026-11-08

- **Identify omonimi**: stesso nome + stesse caratteristiche (tipo/flags/peso/valore/
  rent/AC/dado/affects/…) → aggiorna la stessa entry; caratteristiche diverse →
  nuova entry con suffisso `#2`, `#3`, …
- **`nidentdb export <NomePg>`**: CSV di tutti gli identify del PG in
  `profiles/ndashboard/<NomePg>-gg-mm-aaaa-hh-mm-ss.csv`.

## 1.15.55 — 2026-11-08

- **Archivio know monster** (`nknowdb` / `nknowdb race` / `nknowdbreload`): cattura il
  blocco di `cast 'know monster'` e lo salva in `nebbie-know-db.lua` (cartella
  condivisa `profiles/ndashboard`), stesso schema di `nidentdb`.
- Merge dei campi tra cast a livelli diversi; numeri `GetApprox` aggiornati a ogni cast.
- Evidenziazioni / testo extra su look o room listing: **non** in questa release
  (criteri da definire).

## 1.15.54 — 2026-11-08

- **URL download**: canonico su **jsDelivr**
  (`cdn.jsdelivr.net/gh/wizardmorgan/nebbie-mudlet-dashboard@main/...mpackage`).
  `raw.githubusercontent.com` serviva ancora il `.mpackage` 1.15.51 dopo il push 1.15.53
  (CDN, anche con `?cb=`).

## 1.15.53 — 2026-11-08

- **`npackageupdate` ripristinato**: scarica/reinstalla da
  `wizardmorgan/nebbie-mudlet-dashboard` `main` (+ cache-bust).
  Alias `npackageupdate` / `npackageupdate force|forza`.
- Chiarito: la tab **Aggiornamenti** di Alt+O non elenca i package installati da URL
  GitHub (solo mpkg ufficiale); usare `npackageupdate` o **Installa da URL**.
- URL package allineato al repo personale (non nebbietest).

## 1.15.52 — 2026-11-08

- **Evidenziazioni testo** (da dadomud): gemme (colore + `[descrizione]`), metalli/minerali
  (solo colore); aura/RESANK, disarm altri, sanc warning/gone, `<impugnato>`, dig humber /
  filone esaurito. Preferenza `text_highlights`; suoni opzionali in `nebbie-dash-sounds.txt`.
- Nessuna automazione dig/swap armi di dadomud: solo highlight (+ suono se configurato).

## 1.15.51 — 2026-11-08

- **Archivio identify condiviso**: ogni identify (spell o pergamena) viene salvato in tempo
  reale in `profiles/ndashboard/nebbie-ident-db.lua` (comune a tutti i profili).
- Cattura leggera: trigger di start su `La conoscenza ti pervade:`; catch-all attivo solo
  durante il blocco; salvataggio deferred (0.2s) per non lagare.
- **Possesso**: `Dai il … a X.` trasferisce l’oggetto; `Posi il ….` → “lasciato in terra”
  e richiesta `nidentdb hold <NomePg>` (o `nidentdb hold <oggetto> <NomePg>`).
- Comandi: `nidentdb [query]`, `nidentdb where <query>`, `nidentdb char <nome>`,
  `nidentdb hold …`, `nidentdbreload`.

## 1.15.50 — 2026-11-06

- **Disarmo (armi trattenute da rune)**: su messaggio `... ti sfugge dalle mani, ma le rune ...`
  invia solo `wield <keyword>` (no `get`). Keyword da `nebbie-item-keywords.txt` se serve.
- Il messaggio classico `... vola dalla tua presa` resta `get` + `wield` come prima.

## 1.15.49 — 2026-10-11

- **Keys**: al boot/`nfix` rimuove i tasti legacy `nebbie-keypad * num/nav` (duplicati lasciati da
  Mudlet dopo aggiornamento package 1.15.47 → 1.15.48). Comando `nkeys` forza la pulizia.

## 1.15.48 — 2026-10-10

- **Tastierino numerico**: movimento solo sui tasti **fisici** del numpad (2/4/6/8, 5, 9/3) con
  modifier Keypad; rimossi i binding «nav» su codici freccia (intercettavano le frecce della
  tastiera estesa su Mac). **Num Lock ON**.

## 1.15.36 — 2026-10-05

- **usa (critico)**: `usa flamberga` non usava più `boris`/`noor` sbagliati — rispetta
  l'argomento digitato, risolve da `displayName`/`nebbie-item-keywords.txt` (es.
  `flamberga boris`); zaino con stessa logica delle macro fame (`korred`, non ultima parola).

## 1.15.35 — 2026-10-05

- **npackageupdate**: scarica il `.mpackage` con **`downloadFile` + `?cb=`** e installa dal
  file locale (GitHub raw serviva spesso la versione precedente con `installPackage(URL)`).
- Include **1.15.34** (GUI Equip+Speedwalk sinistra, no spell) se eri rimasto a 1.15.33.

## 1.15.34 — 2026-10-05

- **GUI**: rimosso pannello **Spell attivi**; niente bordo destro — solo colonna sinistra
  **Equip** (sopra) + **Speedwalk** (sotto). Altezze **proporzionali al testo** (righe stimate);
  override manuale con **`nheights <10-90>`** o **`nheights auto`**. Larghezza unica **`nwidth`**.
- **Equip**: slot vuoti evidenziati (**`▢ VUOTO ▢`** giallo/rosso).

## 1.15.33 — 2026-10-05

- **Config (semplificata)**: dati in **`.config/mudlet/profiles/ndashboard/`** (Windows:
  `C:\Users\<utente>\.config\mudlet\profiles\ndashboard`), condivisa tra profili Mudlet.
  File indice **`profiles/nebbie-dash-config-root.txt`** (percorso assoluto). Rimossi override
  env/`~/NebbieDash`. Al boot: crea `ndashboard` + scheletri file testo vuoti/commentati.
  Migrazione automatica da home profilo o da `~/NebbieDash`.

## 1.15.32 — 2026-10-05

- **npackageupdate (critico)**: dopo `uninstallPackage` lo script del package non arrivava mai a
  `installPackage` (profilo senza comandi `n*`). Installazione differita su `_G` + `tempTimer` con
  callback stringa; URL `.mpackage` senza `?cb=` (Mudlet rifiuta query dopo l'estensione).
- Handler di backup su `sysUninstallPackage` per schedulare l'install se il timer principale fallisce.

## 1.15.31 — 2026-10-05

- **GUI**: rimosso pannello **Armi** (colonna equip a tutta altezza).
- **usa**: alias `usa <keyword>` per cambio arma (stessa logica di prima, senza click).
- **Config centralizzata**: tutti i file `nebbie-*` e dati PG in **`~/NebbieDash/`**
  (condiviso tra profili Mudlet); migrazione automatica dalla home del profilo.
  Comando **`nconfigdir`**; override con `NEBBIE_DASH_CONFIG` o `~/NebbieDash/config-root.txt`.

## 1.15.26 — 2026-09-27

- **npackageupdate**: install in `NebbieDash.runPackageUpdateInstall` (sopravvive alla disinstallazione);
  messaggio finale con versione Package Manager vs `v… pronto`; alias `npackageupdate force|forza`;
  testo chiaro quando sei gia' all'ultima versione ma reinstalla comunque.

## 1.15.25 — 2026-09-27

- **Autoloot**: validazione rigida delle righe exp (non confonde lo split `La tua parte e' di N
  monete`); debounce anti-triplo invio; attesa ~0,35 s prima del get; un solo flusso corp→pile
  alla volta (niente pile di `tempTimer` che sparano get dopo un cambio stanza).
- **Autosplit**: invariato — parte solo dopo **`C'erano N monete.`** tuo (se un compagno loota
  prima, non parte il tuo `split`).

## 1.15.24 — 2026-09-27

- **Disarmo (critico)**: riga con colori `$c…` non matchava il pattern; nomi inglesi tipo
  `the ebony kris` generavano `get ebony kris` (interpretato come prendi *ebony* dal contenitore
  *kris*). Ora `stripColors`, nome intero con articolo inglese, override da
  `nebbie-item-keywords.txt` invariato.

## 1.15.23 — 2026-09-27

- **npackageupdate (critico)**: `uninstallPackage` dentro l'alias `npackageupdate` poteva rimuovere
  alias/trigger del package **prima** di `installPackage`, lasciando Mudlet senza comandi `n*`.
  Disinstallazione + installazione ora avvengono al tick successivo (`tempTimer(0, …)`).
- Rimosso l'early-return del chunk core sulla stessa versione (saltava `boot()` in coda allo script).

## 1.15.22 — 2026-09-27

- **Macro fame/sete (critico)**: il trigger `Hai Fame.` / `Hai sete.` continuava a scattare ma al
  secondo giro i comandi fallivano (`Cosa vuoi rimuovere?`, tazza assente, ecc.) perché `{zaino}`
  veniva ricalcolato male dopo il primo ciclo (`onStopUsingLine` + testo zaino post-`wear` senza
  match override). Ora la parola chiave zaino resta in cache per personaggio (`hungerBackKeyword`)
  e durante la macro non si svuota lo slot «sulla schiena» nella cache equip.

## 1.15.13 — 2026-09-26

- **Speedwalk hell/Korred**: righe `(desc) dirs … (nota)` non vengono più scambiate per note
  standalone; note mostrate come `(testo)` indentate, non `//`; righe `(nota)` extra unite con a capo.
- **nheights / layout**: il cap altezza speedwalk (~25%) non gonfia più il pannello spell
  (es. `nheights 10` lascia spell al 10%); `nlayout` persiste i ratio default e riposiziona i bordi.
- **Versione interna** alzata a 1.15.13.

## 1.15.12 — 2026-09-26

- **Layout speedwalk**: altezza massima ~25% finestra, default spell 78%/speedwalk 22%;
  migrazione automatica se era salvato 40/60; bordo destro max ~32% larghezza; percorsi lunghi
  (hell) non allargano più la colonna; scroll + a capo 80 col.
- **Note/sezioni** (da 1.15.10): `(>> …)` sezione; `(nota)` in coda o riga separata; hell/Korred non
  sono più falsi gruppi collassabili.
- **Versione interna** alzata a 1.15.12.

## 1.15.11 — 2026-09-26

- **npackageupdate**: disinstalla il package esistente prima di `installPackage` (Mudlet
  altrimenti rifiuta con "already installed").
- **Versione interna** alzata a 1.15.11.

## 1.15.10 — 2026-09-26

- **Speedwalk sezioni**: solo righe `(>> titolo)` aprono un gruppo collassabile (prefisso
  **`>>`** obbligatorio). Parentesi finali o righe `(nota)` restano note, non sezioni.
- **Layout pannello**: default più spazio al gioco (spell 62% / speedwalk 38%), scroll speedwalk,
  auto-larghezza destra limitata, anteprima a capo ~80 caratteri.
- **Versione interna** alzata a 1.15.10.

## 1.15.9 — 2026-09-26

- (non pubblicata separatamente — incorporata in 1.15.10)

## 1.15.8 — 2026-09-26

- **Corretto (critico)**: `config.lua` nel `.mpackage` era fermo a **1.15.4** mentre lo
  script era 1.15.6+ — Package Manager e GitHub mostravano versione sbagliata. La build
  legge ora `PKG_VER` da `nebbie-complete-dashboard-package-core.lua`.
- **Aggiornamento**: comando **`npackageupdate`** (URL branch `mudlet`); GMCP `Client.GUI`
  sul server allineato a **1.15.8** (auto-install/upgrade al login con GMCP attivo).
- **Versione interna** alzata a 1.15.8.

## 1.15.7 — 2026-09-26

- **Speedwalk**: sezioni collassabili nel pannello — riga `(titolo sezione)` poi i percorsi
  sotto; click su ▼/▶ (stato salvato in `nebbie-dash-ui.lua`). Entrambi i formati riga restano
  validi: `(desc) dirs` e `dirs (desc)`.
- **Corretto**: normalizzazione spazi→virgole per token tipo `2w` (pattern direzioni Lua).
- **Versione interna** alzata a 1.15.7.

## 1.15.6 — 2026-09-26

- **Speedwalk file**: accettate anche righe `dir1,dir2,... (descrizione)` (descrizione in
  coda); righe con solo `(titolo sezione)` come intestazione; normalizzazione spazi → virgole
  nelle direzioni (`u,n 2w,n`).
- **Versione interna** alzata a 1.15.6.

## 1.15.5 — 2026-09-26

- **nspeedwalks**: elenco speedwalk caricati (descrizione + passi), avviso per righe
  malformate (numero riga + motivo), errore se il file non si apre; strip BOM UTF-8.
  Aiuta quando si edita il file sbagliato o si omettono le parentesi `(descrizione)`.
- **Versione interna** alzata a 1.15.5.

## 1.15.4 — 2026-09-26

- **Cache equip live**: aggiorna slot **impugnato** / **sulla schiena** dai messaggi MUD
  (`Impugni`, `Smetti di usare`, `Ti metti … sulle spalle`) — niente `neq` obbligatorio
  dopo ogni click cambio arma.
- **Versione interna** alzata a 1.15.4.

## 1.15.3 — 2026-09-26

- **nebbie-item-keywords.txt**: match anche parziale sul nome eq (es. riga `flamberga:
  flamberga boris` per "La Flamberga di Boris"); vale anche al **click armi** (prima solo
  zaino/disarmo; l'arma usava solo keyword lista, spesso `boris`/`flamberga` tronche).
- **Cambio arma**: ricarica keyword file a ogni click; risoluzione da `displayName` + override.
- **Versione interna** alzata a 1.15.3.

## 1.15.2 — 2026-09-26

- **Install/upgrade**: rilevamento cambio versione in sessione (`_upgradeFromVer`); messaggio
  esplicito in boot. Documentato: disinstall + **quit Mudlet** + reinstall dal branch **`mudlet`**
  (il `.mpackage` non è su `develop`).
- **Versione interna** alzata a 1.15.2.

## 1.15.1 — 2026-09-26

- **Corretto (cambio arma da pannello)**: sequenza come **nebbie-play-all**
  (`rem` borsa → `get` → `rem` vecchia → `wield` → `put` → `wear`); pausa 0.5s;
  keyword contenitore senza collisioni (es. **noor** / Nordagh).
- **Corretto**: `Impugni` non sovrascrive la keyword fissata da **`identify`**.
- **Parole chiave oggetto**: rimosse parentesi eq `(alone luminoso)`, `(in condizioni …)`
  prima di `get`/`rem`/`wield` e lookup in **`nebbie-item-keywords.txt`**.
- **Versione interna** alzata a 1.15.1.

## 1.15.0 — 2026-09-24

- **Cast/spell (rifacimento)**: il bersaglio e' **sempre esplicito** nel comando inviato al
  MUD (`cast 'heal' NomiyaMaki` anche su se stessi). Bersaglio su altri PG: **spazio**
  (`c heal bob`), non piu' la virgola ne' l'euristica sull'abbreviazione del proprio nome.
- **Pannello spell**: elenco da file **`nebbie-cast-spells.txt`** (solo spell che tu puoi
  lanciare su te stesso — es. niente shield altrui se non sei MU). Colori tick da `attrib`
  restano per le spell in elenco.
- **Shortcut globali** stile zMUD in **`nebbie-spell-shortcuts.txt`** (`he = heal`, poi
  `he` / `he bob`); comando cast/recall/mind da **`nclass`** persistente per personaggio.
- **Comandi**: `nspellaliases`, `nspellaliasesreload`; help aggiornato per `c/r/m`.
- **Multi-parola + altri**: usa shortcut (`wor bob`) o `c` con esattamente due token
  (`c heal bob`); tre+ parole senza terzo argomento = nome spell intero sul PG attivo.
- **Versione interna** alzata a 1.15.0.

## 1.14.1 — 2026-09-23

- **Corretto (autosplit)**: riconosce la risposta **`Your group consists of:`** (gruppo senza
  nome custom) e le righe con codici colore **`$c0015`** — prima matchava solo
  `Your group "nome" consists of:` e lo split non partiva pur con loot OK.
- **Corretto (autosplit/autoloot)**: riconosce anche **`C'era una miserabile moneta.`** (1 moneta)
  per avviare lo split; ignora echo tipo `Qualcuno C'erano ...`.
- **Feedback**: messaggio a schermo quando lo split automatico viene inviato.
- **Versione interna** alzata a 1.14.1.

## 1.14.0 — 2026-09-23

- **nidentbatch CSV output**: aggiunte colonne **`affect-1` … `affect-5`** (decima colonna
  totale), con il testo dopo **`Ti puo' dare :`** nell'output di `identify` (es.
  `RESISTANCE by SLASH`, `WIS by 2`). Meno di cinque caratteristiche → colonne vuote;
  più di cinque → prime cinque only.
- **Versione interna** alzata a 1.14.0.

## 1.13.2 — 2026-09-23

- **nidentbatch resume**: ripristinato come unico modo documentato (argomento di
  `nidentbatch`, es. `nidentbatch resume astaroth`); rimosso alias `nidentbatchresume`.
  Voce **`nidentbatch resume [nome-toon]`** in **`nhelp`**.
- **Versione interna** alzata a 1.13.2.

## 1.13.1 — 2026-09-23

- **Corretto (batch oload)**: non chiude più lo step `oload` al solo prompt se manca ancora
  **`Adesso hai ...`**. Risolve falsi stop quando sysmess o lag fanno comparire il prompt
  prima del messaggio oload (es. `oload 34633` → sysmess → prompt → poi `Adesso hai un Kusazuri.`).
  Vale per **`nidentbatch`** e **`nbatch`**.
- **`nidentbatchresume [nome-toon]`**: comando dedicato (come `nidentbatchreload`) per riprendere
  il batch; compare in **`nhelp`**. Resta valido anche `nidentbatch resume` (con spazio).
- **Versione interna** alzata a 1.13.1.

## 1.13.0 — 2026-09-23

- **nidentbatch resume [nome-toon]**: riprende il batch saltando le righe il cui
  **`vnum-attuale`** ($3) è già presente nel CSV risultati del giorno
  (`nebbie-ident-results-YYYY-MM-DD.csv`). Utile dopo un errore MUD; CSV in append.
- **Versione interna** alzata a 1.13.0.

## 1.12.9 — 2026-09-23

- **nidentbatch CSV output**: aggiunta colonna **`vnum-originario`** (quinta colonna), parsata
  da `V-Number Originario: N` nell'output di `identify` (es. `6809`). Header:
  `object-name,type,extra-flags,vnum-attuale,vnum-originario`.
- **nidentbatch**: nessun log testuale per-toon (`<Toon>-YYYY-MM-DD.txt`); resta solo il CSV
  giornaliero. I log per-toon restano per **`nbatch`**.
- **Versione interna** alzata a 1.12.9.

## 1.12.8 — 2026-09-23

- **Corretto (nidentbatch)**: rimosso **`stat`** dal workflow identify — `stat` cerca oggetti
  **nel mondo**, non quelli appena `oload`ati in inventario Sirio (errore tipico su Montero/
  The Cross con EDMontero). Sequenza default: `oload $3`, `cast 'identify' $ed`, `junk $ed`.
  Se il file comandi contiene ancora `stat`, l'errore viene **ignorato** e il batch prosegue.
- **Validazione** su `nidentbatchreload`: avviso se il file usa `$2` o `stat`.
- **Log a schermo** dei comandi inviati (`[NebbieDash ident] >>> ...`).
- **`$ed`** incluso nel gate post-oload (come `$o`).
- **Versione interna** alzata a 1.12.8.

## 1.12.7 — 2026-09-23

- **nidentbatch (definitivo)**: **`$o`** e **`$ed`** = sempre **`ED` + nome-toon** (colonna
  `$1` del CSV). Rimosso ogni parsing del testo `Adesso hai ...` per la keyword
  (niente più `cross`, `lips`, `mistica` ecc.). `Adesso hai ...` serve solo a
  confermare l'oload riuscito.
- **Versione interna** alzata a 1.12.7.

## 1.12.6 — 2026-09-23

- **Corretto (nidentbatch)**: risoluzione **ibrida** di **`$o`** dopo `oload`:
  desc breve (≤2 parole significative) → keyword parsata (`The Cross` → `cross`,
  `Your lips move` → `lips`); desc lunga (≥3 parole) → **`ED`+nome-toon**
  (`la Mistica Aura dell'Ascesi` → `EDShelin`). La v1.12.5 usava sempre ED+toon
  e falliva su oggetti come The Cross / Montero. **`$ed`** resta sempre ED+toon.
  Il log batch riporta la keyword scelta (`$o -> cross`).
- **Versione interna** alzata a 1.12.6.

## 1.12.5 — 2026-09-23

- **Corretto (nidentbatch)**: **`$o`** = **`ED` + nome-toon** (colonna `$1` del CSV),
  es. `Shelin` → `EDShelin`. Non si parsa più il testo `Adesso hai ...` per la keyword
  (evita errori tipo `mistica` su titoli lunghi). Dopo `oload $3` si verifica solo
  che compaia `Adesso hai ...`; `stat`/`identify`/`junk` usano sempre la chiave ED+toon.
- **Versione interna** alzata a 1.12.5.

## 1.12.4 — 2026-09-22

- **Corretto (nidentbatch)**: dopo `oload $3`, stat/identify/junk devono usare **`$o`**
  (keyword da `Adesso hai ...`, es. `The Cross.` → `cross`, `Your lips move.` → `lips`).
  **`$ed` / ED+toon** resta nel **nome oggetto** (output identify → CSV), non punta
  all'oggetto appena oloadato in inventario Sirio.
- **Versione interna** alzata a 1.12.4.

## 1.12.3 — 2026-09-22

- **nidentbatch**: placeholder **`$ed`** = ED + nome-toon ($1), es. `Montero` →
  `EDMontero`. Sequenza default: `oload $3`, `stat $ed`, `cast 'identify' $ed`,
  `junk $ed`. In gioco la keyword **non è case-sensitive** (`EDMontero` = `edmontero`).
  Restano validi anche `ED$1` / `ed$1` nel file comandi.
- **Versione interna** alzata a 1.12.3.

## 1.12.2 — 2026-09-22

- **nidentbatch**: sequenza default aggiornata per refresh campi **name** — usa chiave
  **`ed$1`** (ed + nome-toon) invece di `$2`: `oload $3`, `stat ed$1`,
  `cast 'identify' ed$1`, `junk ed$1`. Formato CSV output invariato.
- **Versione interna** alzata a 1.12.2.

## 1.12.1 — 2026-09-22

- **Batch (`nbatch`, `nidentbatch`)**: ogni sequenza inizia con **`nchar Sirio`**
  (comando Mudlet locale, non MUD). Se manca nel file comandi, viene preposto
  automaticamente; template default e `nbatchverify` allineati.
- **Versione interna** alzata a 1.12.1.

## 1.12.0 — 2026-09-22

- **Aggiunto**: `nidentbatch [nome-toon]` — batch identify su righe
  `nebbie-batch-items.csv` (stesso input di `nbatch`); comandi in
  `nebbie-ident-batch-commands.txt` (default: `oload $3`, `stat $2`,
  `cast 'identify' $2`). Scrive **un unico CSV** `nebbie-ident-results-YYYY-MM-DD.csv`
  con colonne: object-name, type, extra-flags, vnum-attuale (parsati da output
  `identify`).
- **Aggiunto**: `nidentbatchreload` — ricarica comandi identify + CSV input.
- **`nbatchreload`**: ricarica anche i comandi identify.
- **Versione interna** alzata a 1.12.0.

## 1.11.2 — 2026-09-21

- **Aggiunto (nbatch)**: supporto workflow `oedit $2` + riga speciale `[enter]` — dopo `oedit`
  il batch attende la riga menu `-->`, poi `[enter]` invia invio vuoto e attende il prompt Sirio.
  Posizionabili ovunque nella sequenza comandi; esempio e commenti in
  `nebbie-batch-commands.txt` generato di default.
- **Aggiornato**: `nbatchverify` e `verify_batch_log.py` riconoscono `[enter]` nel log
  (`>>> [enter]`).
- **Versione interna** alzata a 1.11.2.

## 1.11.1 — 2026-09-21

- **Corretto (nbatch)**: timeout su Sirio con prompt immortale `Sirio R1000 [On//60]>>` — il
  batch attendeva solo prompt PG con `H:/M:/V:` (trigger ` M:`). Ora riconosce anche il
  formato immortale nel capture batch e via trigger dedicato; `nbatch` avanza al prompt reale.
- **Versione interna** alzata a 1.11.1.

## 1.11.0 — 2026-09-21

- **Aggiunto**: `nbatchverify [toon] [YYYY-MM-DD]` — verifica log batch vs CSV/comandi;
  report in `<Toon>-YYYY-MM-DD.verify.txt`.
- **Aggiunto**: script offline `docs/mudlet/tests/verify_batch_log.py` (+ fixture di esempio)
  per controllare i log copiati dal profilo Mudlet; opzione `--objects-dir` per i file
  `objects/<vnum>` sul server.
- **Versione interna** alzata a 1.11.0.

## 1.10.0 — 2026-09-21

- **Aggiunto**: batch admin `nbatch` / `nbatchreload` (solo con **Sirio** connesso, rilevato dal
  prompt). Due file di configurazione in `getMudletHomeDir()`:
  - `nebbie-batch-commands.txt` — sequenza comandi con placeholder `$1`..`$4`
  - `nebbie-batch-items.csv` — righe oggetto (`nome-toon,key,vnum-attuale,vnum-originale`)
- **Aggiunto**: esecuzione sequenziale con **attesa del prompt** tra un comando e l'altro; stop
  completo del batch al primo errore MUD riconosciuto.
- **Aggiunto**: log sessione completo per ogni `nome-toon` in `<Toon>-YYYY-MM-DD.txt` (sezioni
  orari per batch multipli nello stesso giorno).
- **Versione interna** alzata a 1.10.0.

## 1.9.0 — 2026-08-10

- **Aggiunto**: `nforgetspell <nome>` per rimuovere manualmente una spell erroneamente memorizzata
  dall'elenco "conosciuto" del personaggio attivo (es. spell rimaste visibili da prima del fix del
  cambio-personaggio, mai più rimosse dall'elenco cumulativo persistente).
- **Aggiunto**: le spell diventano rosse (inattive) **immediatamente** al messaggio reale di
  scadenza (es. "Perdi la tua armatura Divina.", "L'alone d'argento nei tuoi occhi scompare.") invece
  di aspettare il prossimo `attrib` manuale. Copre sanctuary/armor/aid/true sight/darkness (5 testi
  reali forniti dall'utente; esclusa esplicitamente la scadenza di "slowness", un debuff non un
  buff lanciato da noi).
- **Corretto**: l'autoloot non scattava affatto per le uccisioni in solitaria con la frase "La tua
  esperienza e' aumentata di N punti." (funzionava solo con "La tua parte di esperienza e' di N
  punti.", la variante di quota-gruppo) — aggiunto il secondo formato reale come shield aggiuntivo.
- **Corretto (bug di concorrenza, possibile causa di split inviato/non inviato in modo scorretto)**:
  loot quasi simultanei (es. più uccisioni ravvicinate da un incantesimo ad area) potevano avviare
  due controlli gruppo (`group`) in parallelo; la risposta del primo poteva chiudere anche il
  controllo del secondo senza verificare a quale generazione appartenesse davvero. Corretto
  accumulando l'importo nel controllo già in corso invece di avviarne uno nuovo in sovrapposizione:
  un solo controllo gruppo, un solo split con la somma totale.
- **Versione interna** alzata a 1.9.0.

## 1.8.2 — 2026-08-10

- **Corretto (bug grave, causa reale del pannello completamente vuoto/nessun comando funzionante
  dopo un riavvio completo di Mudlet)**: lo script build (`build-nebbie-complete-dashboard-
  package.py`) univa il codice principale e la chiamata finale a `boot()` con un separatore di
  a-capo scritto in modo errato (`"\\n\\n"` invece di `"\n\n"` nel codice Python), che finiva nel
  pacchetto come testo letterale `\n\n` invece di un vero a-capo. Il testo Lua risultante non era
  sintatticamente valido: lo script principale del pacchetto **non compilava affatto**, quindi
  nessuna delle sue funzioni veniva definita (nessun `nresync`, `nhelp`, pannelli, nulla). Il
  problema esisteva da quando questa unione era stata introdotta (v1.7.0) ma restava mascherato
  perché il codice di una versione precedente, già caricato in memoria da Mudlet in sessioni
  precedenti, continuava a funzionare — si manifestava (in silenzio, senza alcun errore visibile)
  solo dopo un riavvio COMPLETO di Mudlet, quando la memoria Lua viene ripulita del tutto.
- **Aggiunto**: il build script ora valida con `luac -p` il testo ESATTO che finirà in ciascuno dei
  due `<script>` del pacchetto (non solo `nebbie-complete-dashboard-package-core.lua` isolato, che
  da solo non avrebbe mai potuto rivelare questo bug) e interrompe la build, senza scrivere alcun
  file, se non è Lua sintatticamente valido — per evitare che questa classe di problema possa
  ripresentarsi senza essere notata prima di arrivare all'utente.
- **Versione interna** alzata a 1.8.2.

## 1.8.1 — 2026-08-10

- **Corretto (bug segnalato dall'utente al primo avvio dopo installazione pulita)**: errore
  `[NebbieDash] errore boot: ...attempt to index global 'NebbieDash' (a nil value)`. Causa: il
  pacchetto registra due `<Script>` distinti — uno principale ("core") e uno agganciato a
  `sysLoadEvent` ("boot", per la ridondanza sui riavvii) — ma Mudlet non garantisce che vengano
  eseguiti nell'ordine in cui appaiono nel file XML del pacchetto; lo script "boot" poteva quindi
  eseguirsi PRIMA che lo script "core" avesse definito la tabella globale `NebbieDash`, chiamando
  `NebbieDash.boot()` su un valore ancora `nil`. Corretto aggiungendo una guardia
  (`if type(NebbieDash) ~= "table" then return end`) prima della chiamata a `boot()` in entrambi gli
  script: sull'avvio iniziale lo script "boot" si limita a non fare nulla (va bene, il vero `boot()`
  arriva comunque dallo script "core", che a quel punto ha già definito `NebbieDash` nello stesso
  chunk); per i successivi eventi `sysLoadEvent` reali durante la sessione, `NebbieDash` esiste
  sempre già, quindi la ridondanza difensiva resta intatta.
- **Versione interna** alzata a 1.8.1.

## 1.8.0 — 2026-08-10

- **Aggiunto**: nuovo pannello "Armi" (colonna sinistra, sotto l'Equip). Elenco persistente per
  personaggio di tutte le armi impugnate almeno una volta, con il tipo di danno (slash/blunt/pierce)
  quando noto. Si popola da solo alla riga `Impugni <arma>.`; il tipo di danno viene rilevato
  leggendo l'output di `identify` (comando che l'utente esegue lui stesso quando vuole — NON
  automatizzato, dato che costa una "ondata di stanchezza"), riconoscendo le due righe reali
  `Oggetto: '<keyword>', Tipo di Oggetto WEAPON` e `Tipo di danno: '<TIPO>'`.
- **Aggiunto**: cambio arma con un click sul pannello Armi. Sequenza automatica: `rem`+`put` dell'arma
  attualmente impugnata (letta dallo slot "impugnato" del pannello Equip già sincronizzato, se
  presente) nello zaino ("sulla schiena"), poi `get`+`wield` dell'arma scelta — stesso zaino e stesso
  criterio override/euristica già usato per il recupero arma dopo un disarmo e per le macro fame/sete
  (`nitemkeywords`).
- **Aggiunto**: `nleftheights <percentuale>` per regolare manualmente la proporzione verticale tra
  Equip e Armi (analogo a `nheights` già esistente per Spell attivi/Speedwalk a destra).
- **Versione interna** alzata a 1.8.0.

## 1.7.0 — 2026-08-10

- **Aggiunto**: parole chiave per oggetto condivise tra tutti i personaggi (`nitemkeywords`, file
  `nebbie-item-keywords.txt`). Permette di fissare una volta per tutte la parola chiave esatta di un
  oggetto (per nome), usata al posto dell'euristica automatica per il recupero arma dopo un disarmo e
  per il segnaposto `{zaino}` delle macro fame/sete — utile quando l'euristica non produce la parola
  giusta (es. `wear` confuso da parole extra) o quando l'oggetto in questione può cambiare nel tempo.
- **Corretto (bug importante)**: non serviva più semplicemente reinstallare il pacchetto per
  attivare funzionalità nuove o modificate — era necessario riavviare completamente Mudlet. Causa:
  `installTriggers()` aveva un guard "una volta per sessione" che, dopo il primo avvio, bloccava
  qualunque nuova registrazione di trigger anche dopo una reinstallazione con codice aggiornato.
  Corretto rendendo `installTriggers()` idempotente (smonta e rimonta ad ogni chiamata) e invocando
  `boot()` immediatamente ad ogni (re)installazione del pacchetto, non solo al normale avvio di
  Mudlet.
- **Aggiunto**: elenco "conosciuto" persistente delle spell per personaggio. Una spell vista almeno
  una volta attiva in `attrib` per un personaggio resta per sempre visibile/cliccabile nel pannello
  (anche da scaduta, in rosso), invece di sparire quando `attrib` non la elenca più. Cambiando
  personaggio (o tornandoci), tutte le spell conosciute di quel personaggio tornano rosse finché non
  si rilancia `attrib`, per non fidarsi di uno stato attivo potenzialmente vecchio.
- **Versione interna** alzata a 1.7.0.

## 1.6.1 — 2026-08-10

- **Corretto (bug in gioco confermato dai log)**: la macro fame/sete poteva partire **due volte in
  parallelo**, perché il gioco spesso manda insieme sia `Hai Fame.` che `Hai sete.` (una riga
  ciascuna), e ognuna delle due faceva scattare il proprio trigger indipendentemente. Le due
  sequenze accavallate causavano fallimenti a catena (es. il secondo `rem` falliva con "Non lo stai
  usando." perché il primo aveva già tolto lo zaino un istante prima). Corretto con un cooldown di 3
  secondi tra un'esecuzione della macro e la successiva.
- **Corretto (bug in gioco confermato dai log)**: il segnaposto `{zaino}` veniva sostituito con
  **tutte** le parole chiave estratte dal nome dell'oggetto (es. "borsa inesauribile korred"), ma
  passare più parole a `wear` confondeva il parser del gioco, che interpretava la parola aggiuntiva
  come una posizione del corpo invece che come parte del nome dell'oggetto (risposta osservata: "Non
  puoi indossare nulla su un inesauribile."). Corretto usando solo **l'ultima** parola chiave (es.
  "korred"), come nell'esempio originale fornito dall'utente.
- **Versione interna** alzata a 1.6.1.

## 1.6.0 — 2026-08-10

- **Corretto (bug importante)**: "la dashboard non sta rilevando alcun personaggio". Causa: esiste
  almeno un secondo formato di prompt reale (personaggio `Mirari`, es. `Mirari H:655/655 M:533/533
  V:271/271 X:284016936 - */* - *-* - [[------T----]] - G:38267520 >>`), **senza spazio dopo i due
  punti** e con `X:` maiuscolo — diverso dal primo formato confermato (`NomiyaMaki H: 747/747 M:
  532/532 ... x:-238860738 *:* *:* [[D]] G:3449502 >>`, con lo spazio). Il parsing del prompt
  gestiva già entrambi i formati, ma lo "shield" del trigger che lo attiva cercava la sottostringa
  fissa `" M: "` (con lo spazio finale), che non compare mai nel secondo formato: il trigger non
  scattava **mai** per quel formato, quindi nessun personaggio veniva mai rilevato per l'intera
  sessione. Corretto restringendo lo shield a `" M:"` (senza lo spazio finale), che matcha entrambi i
  formati; il parsing preciso resta comunque affidato alla regex completa, quindi non si rischiano
  falsi positivi.
- **Aggiunto**: macro configurabile per fame/sete (`nautofeed <on|off>`, default **on**). Scatta sui
  testi reali `Hai Fame.` / `Hai sete.` ed esegue la sequenza di comandi scritta dall'utente nel file
  `nebbie-hunger-macros.txt` (una riga per personaggio, formato `NomePersonaggio: comando1, comando2,
  ...`), con il segnaposto `{zaino}` sostituito automaticamente dalla parola chiave dell'oggetto nello
  slot equip "sulla schiena" (letta dal pannello equip già sincronizzato, senza bisogno di conoscerla
  in anticipo). Dentro la macro si può usare la stessa sintassi `.N comando` della ripetizione
  generica (es. `.5 drink cornu`). Comando `nhungermacros` per ricaricare il file senza riavviare
  Mudlet. Il resto della sequenza (es. il nome dell'oggetto da bere dentro lo zaino) resta specifico
  del personaggio e va scritto a mano nel file, come richiesto esplicitamente dall'utente.
- **Versione interna** alzata a 1.6.0.

## 1.5.0 — 2026-08-10

- **Corretto**: il personaggio attivo si azzera subito alla (ri)connessione, invece di restare
  agganciato al personaggio precedente finché non arriva un nuovo prompt. Prima di questo fix, uno
  spell lanciato su se stessi (o un click nel pannello) subito dopo un cambio personaggio poteva
  colpire ancora il personaggio precedente, senza alcun avviso.
- **Corretto (difensivo)**: i due trigger di verifica gruppo (usati dallo split automatico) sono ora
  ancorati a inizio riga invece di semplici sottostringhe libere, per ridurre il rischio che del
  testo di gioco non correlato faccia scattare uno split senza essere davvero in gruppo (bug
  segnalato; causa esatta non ancora confermata con un log reale — se si ripresenta, serve quel log).
- **Aggiunto**: rialzarsi automatico (`stand`) dopo una caduta, riconosciuta dal testo `Inciampi e
  cadi per terra.`. Disattivabile con `nautostand off` (default **on**). Nota: copre solo questo
  specifico messaggio di caduta — se ce ne sono altri andranno aggiunti quando forniti.
- **Aggiunto**: recupero automatico dell'arma dopo un disarmo (`Ti disarmano e ... vola dalla tua
  presa.`): le parole chiave dell'arma vengono derivate automaticamente dal nome catturato nel
  messaggio stesso (ripulito da articoli/preposizioni italiane), poi `get`/`wield` automatici.
  Disattivabile con `nautodisarm off` (default **on**).
- **Aggiunto**: ripetizione generica di un comando col prefisso `.N`, es. `.4s` invia `s` quattro
  volte (funziona con qualsiasi comando, non solo i movimenti).
- **Versione interna** alzata a 1.5.0.

## 1.4.1 — 2026-08-10

- **Aggiunto**: loot **completamente automatico** alla fine di ogni combattimento a cui hai
  partecipato (non serve più digitare `nloot` a mano). Riconosciuto dal testo reale del gioco `La
  tua parte di esperienza e' di N punti.` (anche con N=0), che compare solo quando hai
  effettivamente contribuito al combattimento — a differenza di `X is dead! R.I.P.`, che potrebbe
  comparire anche per uccisioni non tue nella stessa stanza.
- **Aggiunto**: nuovo comando `nautoloot <on|off>` (default **on**), indipendente da `nautosplit`:
  puoi disattivare separatamente il loot automatico e/o lo split automatico.
- **Versione interna** alzata a 1.4.1.

## 1.4.0 — 2026-08-10

- **Aggiunto**: primo modulo di automazione di gioco (oltre a equip/spell/speedwalk): **loot +
  split automatico**.
  - `nloot`: prende le monete dal cadavere presente, sia normale (`get all.coin corp`) sia "pile of
    bones" di un non-morto (`get all.coin pile`) — prova entrambe le sintassi, una delle due fallirà
    sempre in modo innocuo se non applicabile.
  - Dopo un loot riuscito (riconosciuto dalla riga `C'erano N monete.`, sia se avviato con `nloot`
    sia digitato a mano), se sei in gruppo (verificato leggendo l'output di `group`) invia
    automaticamente `split N` con l'importo appena raccolto. Disattivabile con `nautosplit off`
    (default: **on**).
  - Nuovo comando `nsplit <numero>` per uno split manuale (senza passare dal loot).
- **Aggiunto (difensivo)**: stesso watchdog di inattività già introdotto in 1.3.3 per eq/attrib,
  applicato anche al controllo del gruppo dopo un loot: se `group` non risponde in modo riconosciuto
  entro pochi secondi, il controllo si annulla da solo (nessuno split "in sospeso" per sempre).
- **Nota**: rilevare automaticamente la fine di un combattimento (per lanciare `nloot` da solo senza
  doverlo digitare) resta aperto — serve il testo reale del messaggio di vittoria/morte del mostro,
  non ancora fornito (vedi Q&A.md Round 11).
- **Versione interna** alzata a 1.4.0.

## 1.3.3 — 2026-08-09

- **Aggiunto**: numero di riga tra parentesi quadre nel pannello equip (es. `[ 1] <sul dito
  destro> ...`), per somigliare visivamente al testo di `eq` sul gioco (richiesta esplicita: "mi
  piaceva come avevi messo prima il numero dello slot"). **Attenzione**: è solo la posizione della
  riga nella nostra lista, NON il numero di slot che riporta il gioco — quel numero resta
  inaffidabile come identificatore di posizione (vedi bug corretto in 1.3.0/1.2.0) e non è mai usato
  per decidere quale oggetto va in quale riga.
- **Aggiunto**: tasto **"? Comandi"** fluttuante in cima allo schermo (sempre visibile, anche con
  `ngui` disattivato). Cliccandolo si apre/chiude una finestra con l'elenco di tutti i comandi
  disponibili e una breve descrizione di ciascuno. Nuovo alias `nhelp` per aprirla/chiuderla anche
  da riga di comando. Nota tecnica: Mudlet non permette di creare/verificare da script una vera voce
  di toolbar nativa in modo affidabile (si configura solo via editor pacchetti), quindi si usa una
  label cliccabile ancorata allo schermo, che si comporta come un pulsante a tutti gli effetti.
- **Corretto (difensivo)**: aggiunto un "watchdog" di inattività (4s) alle catture di `eq`/`attrib`.
  Se il gioco manda un blocco che il parser non riconosce come "finito" (riga vuota o nuovo prompt
  non rilevati, es. per una variante di formato non ancora vista), la cattura ora si chiude comunque
  da sola dopo qualche secondo di silenzio, invece di restare bloccata per sempre. Questo è il
  sospetto principale per il bug segnalato "gli spell attivi rimangono rossi anche dopo `attrib`":
  se la cattura precedente non si era mai chiusa, i nuovi tick (e quindi il colore, che viene
  ricalcolato ad ogni aggiornamento del pannello) non venivano mai salvati. La logica di
  sostituzione dei dati è stata verificata via test automatico (vedi
  `docs/mudlet/tests/smoke_test_parsing.lua`, test "attrib: risync sostituisce") ed è corretta di
  per sé: se il problema persiste dopo questo fix, serve un esempio reale copiato dal gioco del
  blocco `attrib` completo (header, righe spell, riga finale) per capire quale variante di formato
  non viene ancora riconosciuta.
- **Versione interna** alzata a 1.3.3.

## 1.3.2 — 2026-08-09

- **Aggiunto**: sintassi esplicita con virgola per lanciare uno spell su un bersaglio QUALSIASI (non
  solo il proprio personaggio, come nel fix 1.3.1) da riga di comando: `c heal, bob` → `cast 'heal'
  bob`. Funziona anche con nomi spell multi-parola (`r word of recall, bob` → `recall 'word of
  recall' bob`) e ha precedenza sull'euristica automatica sul proprio nome introdotta in 1.3.1 (se
  scrivi la virgola, il bersaglio è sempre quello dopo la virgola). Senza virgola il comportamento
  resta quello di 1.3.1 (bersaglio automatico solo se l'ultima parola abbrevia il proprio nome,
  altrimenti tutto il testo è il nome spell).
- **Versione interna** alzata a 1.3.2.

## 1.3.1 — 2026-08-09

- **Fix**: il lancio manuale `c`/`r`/`m <nome> <bersaglio>` non funzionava quando il bersaglio era
  scritto come ultima parola (es. `c heal nom`, `c darkne nom`): l'intero testo veniva inviato come
  UN SOLO nome spell (`cast 'heal nom'`), che il gioco non riconosce, invece di separare nome e
  bersaglio (`cast 'heal' nom`, sintassi richiesta dal server — vedi `do_cast` in
  `src/spell_parser.cpp`). Ora, se l'ultima parola digitata è un'abbreviazione plausibile (prefisso,
  almeno 2 lettere) del personaggio attivo, viene staccata e usata come bersaglio esplicito
  automaticamente; il click dal pannello "Spell attivi" (che passa già un bersaglio esplicito) non
  è interessato dal cambiamento. Il caso storico senza bersaglio (es. `c word of r`) continua a
  funzionare invariato.
- **Versione interna** alzata a 1.3.1.

## 1.3.0 — 2026-08-09

- **Aggiunto**: icona e descrizione interna del package, visibili in Mudlet nella schermata
  "Gestione pacchetti" (prima mancavano entrambe). Struttura verificata direttamente nel codice
  sorgente di Mudlet (`src/dlgPackageManager.cpp`, `src/packages/echo/config.lua` come esempio
  ufficiale): `config.lua` include ora anche `author`, `icon`, `title`, `description` (markdown),
  oltre a `mpackage`/`version` gia' presenti; l'icona (`assets/nebbie-dash-icon.png`) viene inclusa
  nello zip del pacchetto in `.mudlet/Icon/<nome>`, il percorso che Mudlet si aspetta. **La
  descrizione va aggiornata ad ogni release** (promemoria lasciato nel commento sopra
  `PKG_DESCRIPTION` in `build-nebbie-complete-dashboard-package.py`).
- **Cambiato — layout**: il pannello equip si è spostato sul **bordo sinistro** (a tutta altezza),
  per "sfollare" la colonna destra come richiesto. Sulla destra restano **Spell attivi in alto** e
  **Speedwalk in basso**, ora separati da una barra divisoria visibile (colore grigio-blu, 4px). La
  suddivisione verticale tra Spell attivi e Speedwalk è regolabile con il nuovo comando
  `nheights <percentuale 10-90>` (percentuale riservata a "Spell attivi"). La larghezza automatica
  (introdotta in 1.2.0) ora si applica **separatamente** alle due colonne: `nwidth equip <n>|auto` e
  `nwidth right <n>|auto` (retrocompatibile: `nwidth <n>|auto` senza indicare il lato agisce sulla
  colonna destra, come prima).
- **Fix**: il pannello equip ora marca esplicitamente "(vuoto)" ogni posizione nota (21 slot, elenco
  in `EQ_SLOT_ORDER`) per cui `eq` non riporta alcun oggetto — prima venivano mostrati solo gli slot
  effettivamente occupati. Il confronto è sul **testo della posizione** (es. "ai piedi"), non sul
  numero di slot del gioco (che resta solo un contatore progressivo sugli oggetti indossati, non un
  identificatore di posizione — vedi fix 1.0.0/fix 3), quindi funziona indipendentemente da quanti e
  quali oggetti sono effettivamente indossati.
- **Aggiunto**: predisposto (ma **non visibile di default**, come richiesto) un 22° slot placeholder
  "simbolo del clan", non ancora confermato in un output reale di `eq`. Comando `nclanslot <on|off>`
  per attivarlo quando/se necessario.
- **Versione interna** alzata a 1.3.0.

## 1.2.0 — 2026-08-09

- **Aggiunto**: le spell cliccabili nel pannello "Spell attivi" ora includono sempre il personaggio
  attivo come bersaglio esplicito (es. click su "true sight" con `NomiyaMaki` attivo invia
  `cast 'true sight' NomiyaMaki`, non solo `cast 'true sight'`). Il gioco interpreta tutto ciò che
  segue l'apice di chiusura come nome bersaglio (`ACTION_FUNC(do_cast)`, `src/spell_parser.cpp`
  riga ~1822): per le spell "solo su se stessi" il bersaglio esplicito viene semplicemente ignorato
  dal server, quindi non ha effetti collaterali. Il lancio manuale (`c`/`r`/`m <nome>` digitato)
  resta invariato.
- **Aggiunto**: larghezza automatica del pannello destro (default). Si allarga/restringe da solo in
  base alla riga più lunga attualmente mostrata (posizione/oggetto equip, nome spell, descrizione+
  direzioni speedwalk), senza mai superare il 60% della larghezza della finestra di Mudlet — niente
  più testo tagliato "a schermo pieno" né testo che va a capo inutilmente quando il contenuto
  entrerebbe su una riga sola. Comando `nwidth <numero>` continua a permettere una larghezza fissa
  manuale come prima; `nwidth auto` torna alla modalità automatica.
- **Fix**: azzerato esplicitamente il bordo sinistro (`setBorderLeft(0)`) alla creazione della GUI.
  I bordi sono un'impostazione di profilo, non di uno script: un vecchio package (es.
  `nebbie-play-all`) può averlo impostato in passato e disinstallarlo non lo resetta da solo —
  causa più probabile della "colonna nera a sinistra" segnalata senza che questo package l'abbia
  mai richiesta. Se dovesse persistere dopo l'aggiornamento, riavviare del tutto Mudlet (non solo
  ricaricare il profilo) per eliminare eventuali widget residui creati in sessione da script ormai
  rimossi.
- **Verificato** (nessun fix necessario): il parsing degli speedwalk già gestiva correttamente sia
  descrizioni con virgole interne (es. `(paul, da astral)`, il testo tra parentesi viene preso per
  intero fino alla prima `)` chiusa, la virgola interna non confonde il parser) sia istruzioni
  multi-parola tra le direzioni (es. `enter pool`, inviata così com'è perché non inizia con un
  numero). Aggiunto test automatico dedicato con l'esempio esatto fornito
  (`docs/mudlet/tests/smoke_test_parsing.lua`).
- **Versione interna** alzata a 1.2.0.

## 1.1.0 — 2026-08-09

- **Aggiunto**: terzo pannello "Speedwalk" (bordo destro, sotto equip/spell). Legge
  `getMudletHomeDir()/nebbie-speedwalks.txt` (creato automaticamente con istruzioni se mancante),
  un file di testo che l'utente compila a mano nel formato `(descrizione) direzioni,separate,da
  virgola` (con supporto a ripetizioni tipo `3w`). Click sulla descrizione = invio automatico
  della sequenza, con una pausa configurabile (`nspeeddelay`) tra un movimento e l'altro. Comando
  `nspeedwalks` per ricaricare il file senza riavviare Mudlet.
- **Aggiunto**: le spell nel pannello "Spell attivi" sono ora cliccabili per rilanciarle (usano il
  motore `c`/`r`/`m` già presente). Comando `nclass <c|r|m>` per impostare, per personaggio, quale
  dei tre comandi usare (default `cast`). Nome della spell mostrato in rosso sotto una soglia di
  tick configurabile (`nspellwarn`, default 5) invece che verde — riflette il valore all'ultima
  sincronizzazione, non un conto alla rovescia in tempo reale (non conosciamo la durata di un tick
  sul server).
- **Versione interna** alzata a 1.1.0.

## 1.0.0 (fix 4) — 2026-08-08

- **Aggiunto**: motore generico di lancio spell/skill/potere psionico — alias `c <nome>`
  (`cast '<nome>'`, mago/chierico), `r <nome>` (`recall '<nome>'`, sorcerer), `m <nome>`
  (`mind '<nome>'`, psionico). Nessun fuzzy-matching lato Mudlet: il motore di gioco fa già il
  match per abbreviazione (verificato in `src/spell_parser.cpp`, `do_cast`/`old_search_block`).
- **Aggiunto**: `docs/mudlet/analysis/MUD-SPELL-SKILL-LIST.md`, elenco completo (300 voci) di
  spell/skill/poteri estratto dal codice sorgente del server (`spells[]` in
  `src/spell_parser.cpp`), come riferimento per scegliere eventuali alias dedicati più corti.
- **Non incluso** (in attesa di requisiti dall'utente): finestra speedwalk, alias dedicati per
  spell specifiche, click-to-recast vero e proprio nel pannello.

## 1.0.0 (fix 3) — 2026-08-08

- **Fix importante**: etichette slot equip sbagliate (es. oggetto mostrato come "ai piedi" quando
  in realtà occupava un'altra posizione). Causa: la posizione veniva presa da una tabella statica
  indicizzata per numero di slot invece che dal testo reale della riga `eq`. Ora la posizione è
  sempre letta dalla riga stessa. Vedi `LOG.md`/`USAGE.md`.
- **Cambiato**: il pannello equip mostra ora esattamente gli slot riportati dal gioco (niente più
  enumerazione fissa 1–21 con "(vuoto)" inventati — era proprio questo a rendere visibile il bug).
- **Aggiunto**: comando `nitemlen <n>` per troncare le descrizioni oggetto (default 42 caratteri)
  e ridurre il word-wrap nel pannello stretto.
- **Non incluso** (richiede conferma utente, mai discusso prima/esplicitamente fuori scope):
  finestra speedwalk, spell/skill cliccabili per rilancio, elenco slot equip non occupati.

## 1.0.0 (fix 2) — 2026-08-08

- **Fix**: il pannello non si ridimensionava mai dopo la creazione iniziale (mancava un handler
  per `sysWindowResizeEvent`), causando anche una miniconsole a altezza ~0 all'avvio ("una sola
  barra" a schermo). Vedi `LOG.md`.
- **Aggiunto**: comandi `nfont <n>` e `nwidth <n>` per regolare font (default alzato 9→11pt) e
  larghezza (default alzata 260→320px) del pannello.
- **Cambiato**: il pannello equip mostra ora sempre tutti i 21 slot, marcando `(vuoto)` quelli
  liberi, invece di ometterli.

## 1.0.0 (fix) — 2026-08-08

- **Fix**: pannelli equip/spell grigi/vuoti subito dopo l'installazione (prima di qualunque
  `nresync`/rilevamento prompt). Causa: miniconsole create senza sfondo esplicito né refresh
  iniziale. Vedi `LOG.md` (voce "Feedback post-installazione reale") e `USAGE.md`.
- **Aggiunto**: `USAGE.md` con la tabella completa degli alias e istruzioni di verifica per
  escludere residui del vecchio package.

## 1.0.0 — 2026-08-08

Prima release. Package **nuovo**, indipendente da `nebbie-play-all` (non un patch/fork).

**Perché un package nuovo e non un aggiornamento di `nebbie-play-all`**: vedi
`docs/mudlet/analysis/RECOMMENDATION.md` §3 — evidenza diretta nel codice legacy di boot
automatico incondizionato con invio implicito di comandi al MUD, refresh GUI ricorrente ogni 1
secondo, e un modello dati "un profilo Mudlet = un personaggio" incompatibile con il nuovo
requisito multi-personaggio.

### Aggiunto

- Rilevamento del personaggio attivo dal prompt di gioco (nome + HP/Mana/Move), con gestione
  esplicita del formato reale del server (spazio dopo `H:`/`M:`/`V:`, campo `x:` minuscolo) —
  root cause dei "pannelli vuoti" del package precedente, confermata con evidenza (vedi
  `docs/mudlet/analysis/LOG.md`, voce 2026-08-08 22:24).
- Cache equip/spell/config armi separata per personaggio, con switch sequenziale (un PG alla
  volta) rilevato automaticamente dal prompt, più comando manuale `nchar <nome>` come override.
- Persistenza su disco tra sessioni Mudlet (`table.save`/`table.load` in
  `getMudletHomeDir()/nebbie-complete-dashboard-package-chars.lua`), come da conferma esplicita
  dell'utente.
- Pannello dashboard su bordo destro (`setBorderRight` + 2 miniconsole: equip e spell attivi).
- Parsing completo dei 21 slot equip da `eq`, incluso il caso di descrizioni oggetto che vanno a
  capo (word-wrap) su righe di continuazione senza numero di slot.
- Parsing spell attivi da `attrib` (formato base: `Spell : 'nome' - N`).
- Comandi: `nfix`, `neq`, `nattrib`, `nresync`, `ngui`, `nlayout`, `nchar <nome>`.

### Deliberatamente NON incluso in questa release (fuori scope, vedi REQUIREMENTS.md)

- Alias multiclasse, loot automatico, tastierino numerico, HUD HP/Mana/Move a barre (presenti nel
  package legacy `nebbie-play-all`, non riportati qui — possono essere aggiunti in una release
  successiva se richiesto, eventualmente riusando SOLO i dati generati dal sorgente C++ del
  server, non l'installer legacy).
- Invio automatico di `eq`/`attrib` al boot/login (esplicitamente evitato per rispettare il
  divieto confermato nel codice legacy).
- Gestione del formato prompt/eq durante il combattimento (non ancora osservato/fornito).

### Note tecniche

- Namespace Lua: `NebbieDash` (diverso da `Nebbie` usato da `nebbie-play-all`, per evitare
  qualunque conflitto se entrambi i package fossero installati per errore).
- Nessuna riga di codice/trigger del package legacy è stata riusata.
