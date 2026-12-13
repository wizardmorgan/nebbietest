# USAGE — nebbie-complete-dashboard-package

Guida rapida ai comandi (alias) del package, scritta dopo il primo test reale dell'utente
(segnalazione barre laterali grigie + richiesta istruzioni alias, 2026-08-08).

## Come installare/aggiornare

Il file `.mpackage` aggiornato e' su branch **`main`** di
https://github.com/wizardmorgan/nebbie-mudlet-dashboard (`nebbie-complete-dashboard-package.mpackage`).

**Versione**: in Package Manager deve coincidere con `[NebbieDash] vX.Y.Z pronto` (es. **1.15.8**).
Se vedi numeri diversi, il `.mpackage` era vecchio (bug risolto in 1.15.8: `config.lua` ora
segue la stessa versione dello script).

### Installazione / aggiornamento

1. **In gioco — `npackageupdate`** (metodo consigliato da **1.15.53**): scarica il `.mpackage`
   da GitHub raw (cache-bust) e lo reinstalla. Opzionale: `npackageupdate force`.
2. **Command line Mudlet** (non esiste “Installa da URL” in Alt+O):
   ```text
   lua installPackage("https://cdn.jsdelivr.net/gh/wizardmorgan/nebbie-mudlet-dashboard@main/nebbie-complete-dashboard-package.mpackage")
   ```
   Oppure trascina il link `.mpackage` sul profilo (Mudlet 4.11+). Preferire URL
   jsDelivr (meglio pinnata a uno SHA se `@main` è in cache). La tab **Aggiornamenti**
   di Alt+O elenca solo il repository ufficiale mpkg, non i package GitHub.
3. **Avviso automatico (da 1.15.79)**: al boot di Mudlet e alla connessione al MUD il
   package confronta la tua `v…` con `PKG_VER` su GitHub (`main`). Se sei indietro:
   `Nuova versione disponibile… Digita npackageupdate`. Controllo manuale:
   **`npackagecheck`**. Non aggiorna da solo (serve `npackageupdate`).
4. **GMCP `Client.GUI` (opzionale)**: il server Nebbie può mandare URL+versione al
   login; Mudlet ha un dialog nativo. La versione lato server va tenuta allineata
   alle release: il check GitHub del package resta la fonte affidabile.

Dopo ogni aggiornamento:

- In output: **`[NebbieDash] vX.Y.Z pronto`** — deve coincidere con la versione in Package Manager.
- Se Package Manager e `v… pronto` differiscono: **`nfix`** o **chiudi e riapri Mudlet** (non solo riconnetti).
- Poi **`nresync`** dopo il login.

Installazione da file locale: bottone `+` nel Package Manager e scegli il `.mpackage` scaricato da GitHub.

### Dipendenza: finestre mobili (`convertToUserWindow`)

Per staccare/spostare le finestre floating (chat, ident, speedwalk) serve il package
community **`convertToUserWindow`** (doppio-click sulla barra titolo → UserWindow).

In Mudlet i **package sono per profilo** (non uno solo per tutti). Dalla **1.15.94**,
all’apertura di un profilo dove manca, NebbieDash lo **installa da solo**
(una volta per quel profilo). Dalla **1.15.99** usa la copia in `deps/` del
nostro repo (non `mudlet.github.io`, che pubblica uno stub senza script) e si
ferma dopo al massimo 2 tentativi. Preferenza condivisa in
`nebbie-dash-preferences.txt`:

```
auto_install_convert_to_userwindow = on
```

Metti `off` per disattivare l’auto-install e vedere solo l’avviso. Manuale:

```text
mpkg install convertToUserWindow
```

oppure
`lua installPackage("https://raw.githubusercontent.com/Mudlet/mudlet-package-repository/main/packages/convertToUserWindow.mpackage")`.

Se l’auto-install resta incompleta: `nfix` (ritenta) oppure disinstalla
`convertToUserWindow` da Package Manager e rilancia `nfix`. Se vedi un
loop di messaggi CTUW su una versione &lt; 1.15.99, aggiorna subito con
`npackageupdate` (o riavvia Mudlet e aggiorna).

Alternativa avanzata Mudlet: importarlo come **modulo** (Alt+I) con sync su più
profili — fuori scope del package Nebbie; l’auto-install per profilo è la via
semplice.

## Icona e descrizione nella "Gestione pacchetti"

Dalla 1.3.0 il pacchetto include un'icona e una descrizione interna, visibili aprendo
`Giocatore → Gestione pacchetti` in Mudlet e selezionando `nebbie-complete-dashboard-package`
nell'elenco degli installati (prima mancavano entrambe). La descrizione riassume la versione
corrente e va aggiornata ad ogni release (promemoria lasciato direttamente nel codice sorgente,
`build-nebbie-complete-dashboard-package.py`).

## Alias disponibili

Nessun alias invia comandi al MUD in automatico all'avvio (scelta deliberata, vedi
`RECOMMENDATION.md` §3): tutti vanno digitati a mano quando servono.

In gioco: **`nhelp`** (o tasto "? Comandi") mostra lo stesso elenco diviso per
sezione, in ordine alfabetico. Aggiornare sempre `HELP_TEXT` + questa tabella
quando si aggiunge un alias.

### Aiuto e package

| Alias | Cosa fa |
|---|---|
| `nfix` | Reinstalla trigger e GUI senza disinstallare il package. |
| `nhelp` | Mostra/nasconde la finestra comandi (sezioni + ordine alfabetico). |
| `nkeys` | Info tastierino / shortcut da command line. |
| `npackagecheck` | Controlla se su GitHub c’è una versione più nuova. |
| `npackageupdate [force]` | Scarica e reinstalla il `.mpackage` da GitHub (`main`). |
| `ntriggers` | Reinstalla i trigger senza riavviare Mudlet. |

### Personaggio e pannelli

| Alias | Cosa fa |
|---|---|
| `nattrib` | Invia solo `attrib` e aggiorna il pannello spell. |
| `nchar <nome>` | Forza il personaggio attivo (es. `nchar NomiyaMaki`). |
| `nclanslot <on\|off>` | Mostra/nasconde lo slot simbolo del clan. |
| `neq` | Invia solo `eq` e aggiorna il pannello equip. |
| `nfont [N\|+\|-]` | Font **dashboard** (equip/chat/nach/ident/…; default **15**). In `nebbie-dash-preferences.txt` come `font_size`. Indipendente dal font Mudlet. |
| `ngui` | Mostra/nasconde il pannello Equip. |
| `nitemlen <n>` | Caratteri max descrizione oggetto prima di "…" (10–300). |
| `nlayout` | Ripristina larghezza/font di default. |
| `nresync` | Invia `eq` + `attrib`; **usalo dopo ogni login**. |
| `nwidth <px\|auto>` | Larghezza colonna Equip (150–900) oppure `auto`. Oppure trascina il bordo destro della colonna. |

### Spell e cast

| Alias | Cosa fa |
|---|---|
| `c` / `r` / `m <spell> [bersaglio]` | `cast` / `recall` / `mind` — bersaglio sempre esplicito (default: PG). |
| `nclass <c\|r\|m>` | Prefisso spell permanente per il PG attivo. |
| `nforgetspell <nome>` | Toglie una spell dall’elenco del PG. |
| `nspellaliases` | Elenco shortcut + spell pannello + `nclass`. |
| `nspellaliasesreload` | Ricarica shortcut/cast da ndashboard. |
| `nspellwarn <n>` | Sotto quanti tick una spell attiva diventa rossa. |

### Equip e armi

| Alias | Cosa fa |
|---|---|
| `nitemkeywords` | Ricarica parole chiave oggetti (ndashboard). |
| `usa <keyword>` | Cambio arma da zaino (`rem`/`get`/`wield`/`put`/`wear`). |

### Dig / miniera

| Alias | Cosa fa |
|---|---|
| `ndig` | Impugna `dig_tool` dallo zaino; al primo `dig` avvia automine. |
| `ndig combat <kw>` | Arma per umber (default: arma tolta da `ndig`). |
| `ndig help` | Riassunto opzioni dig. |
| `ndig loot` / `ndigloot` | Ricarica `nebbie-dig-loot.txt` (keep/exclude/drop). |
| `ndig off` | Ferma automine e ripristina `dig_combat` (ripone dig_tool). |
| `ndig status` | Stato armed/active, tool, combat, suoni. |
| `ndig tool <kw>` | Keyword attrezzo (default: `pic`). |

### Loot, oro e gruppo

| Alias | Cosa fa |
|---|---|
| `nautoloot <on\|off>` | Loot monete automatico a fine fight (default on). |
| `nautosplit <on\|off>` | Split automatico col gruppo dopo loot (default on). |
| `ngoldalert [on\|off\|status]` | Allarme se `G:` scende senza spesa volontaria. |
| `ngroupfollow [on\|off\|status\|refresh]` | Segui il capo (`Head of group`) in portal/pool. |
| `nloot` | Prende monete dal cadavere (`corp` / `pile`). |
| `nsigilli [on\|off\|status\|set …]` | `gt` automatico su `I sigilli cedono su ogni cumulo`. |
| `nsplit <n>` | Split manuale col gruppo. |

### Fame, sete e automatici

| Alias | Cosa fa |
|---|---|
| `.<n><comando>` | Ripete il comando N volte (es. `.4s`). |
| `nautodisarm <on\|off>` | Recupero arma dopo disarmo (default on). |
| `nautofeed <on\|off>` | Macro fame/sete automatica (default on). |
| `nautostand <on\|off>` | Stand automatico dopo caduta (default on). |
| `nhungermacros` | Ricarica `nebbie-hunger-macros.txt`. |

### Speedwalk

| Alias | Cosa fa |
|---|---|
| `nspeeddelay <sec>` | Ritardo tra passi speedwalk. |
| `nspeedwalks` | Ricarica `nebbie-speedwalks.txt`. |
| `nsw pause\|resume\|skip\|stop\|status` | Controlla la corsa speedwalk. |
| `nswui [off]` | Finestra floating speedwalk. |

### Chat

| Alias | Cosa fa |
|---|---|
| `nchat [on\|off\|clear]` | Finestra chat (say/gt/clan/tell/send/telep/think/sign/…). |

### Identify e know

| Alias | Cosa fa |
|---|---|
| `nidentdb [query]` | Cerca nell’archivio identify (`nebbie-ident-db.lua`). |
| `nidentdb char\|where\|hold\|export …` | Filtro PG, possesso, export CSV (vedi sotto). |
| `nidentdbreload` | Ricarica l’archivio identify dal disco. |
| `nidentpull` / `nidentpush` | Solo pull o solo push verso l’hub. |
| `nidentsync …` | Sync identify VPS (`token` / `skip` / `setup` / `status`). |
| `nidentui …` | Finestra Ident DB (`filter` / `slot` / `char` / `rebuild`…). |
| `nknowdb [query\|race …]` | Archivio know monster. |
| `nknowdbreload` | Ricarica know monster dal disco. |

### Batch admin

| Alias | Cosa fa |
|---|---|
| `nbatch …` | Batch comandi su CSV (profilo Sirio). |
| `nbatchreload` | Ricarica file batch. |
| `nbatchverify …` | Verifica log batch vs CSV. |
| `nidentbatch …` | Batch identify (`oload` + identify). |
| `nidentbatchreload` | Ricarica config batch identify. |

### Preferenze e file

| Alias | Cosa fa |
|---|---|
| `ncfgpull` / `ncfgpush` | Solo pull o solo push dei file config verso l’hub. |
| `ncfgsync [sync\|list\|status]` | Sync config `ndashboard` (stesso token di `nidentsync`; merge additivo). |
| `nconfigdir` | Mostra `profiles/ndashboard` e il file root config. |
| `npreferencesreload` | Ricarica preferenze e highlight da ndashboard. |

## Evidenziazioni testo (gemme / combat / dig)

Portate da dadomud (solo colori e testi extra, **senza** automazioni dig).

- **Gemme**: colora la riga e aggiunge `[descrizione]` (es. spinello blu → `[-2 SF]`).
- **Metalli/minerali**: solo colore (pepite, ferro, carbone).
- **Aura**: perdita sanctuary su altri → evidenzia + `RESANK <nome>` (×1 o ×3 se dispel).
- **Disarm altri**: ok verde + “Grande … bel disarm!”; fail rosso + 3× “Mannaggia…”.
- **Sanc proprio**: warning rosso/bianco; aura svanita bianco/rosso + `RESANC` ×3
  (stile RESANK).
- **Fireshield**: warning nero/arancio; dissolve giallo/arancio scuro + `REFIRE` ×3
  (colori diversi da sanctuary, non si sovrappongono).
- **`<impugnato>`** in eq: blu su verde.
- **Dig**: “ACCIDENTI!!! Qualcosa si muove…” e “filone sembra esaurito!” colorati.

Attiva/disattiva con `text_highlights = on|off` in `nebbie-dash-preferences.txt`
(`npreferencesreload`). Suoni opzionali (path file) in `nebbie-dash-sounds.txt`
(`humber`, `dig_done`, `sanc_gone`, `fireshield_gone`, `aura_loss`) — vuoto = silenzioso.

## Archivio identify (`nidentdb`)

Ogni volta che un personaggio fa `cast 'identify'` / `reci …` di una pergamena di
identificazione, NebbieDash cattura il blocco che inizia con `La conoscenza ti pervade:`
e lo salva in **`profiles/ndashboard/nebbie-ident-db.lua`** (stessa cartella condivisa di
preferenze e cache PG). Non serve un comando per “salvare”: è automatico e silenzioso.

**Possesso**:
- `give …` → messaggio `Dai il … a Sirio.` trasferisce il possesso al destinatario.
- `drop …` → messaggio `Posi il ….` marca **oggetto lasciato in terra** e chiede
  `nidentdb hold <NomePg>` per indicare chi lo avrà in inventario.

Consultazione:

```
nidentdb mantello
nidentdb where mantello
nidentdb char NomiyaMaki
nidentdb hold Sirio
nidentdb hold mantello Mirari
nidentdb cedibile mantello
nidentdb noncedibile anello
nidentdb export Mirari
nidentdbreload
```

Stesso nome oggetto ma **caratteristiche diverse** (affects, AC, flags, …) → entry separate
con suffisso `#2`, `#3`, …; stesso nome **e** stesse stats → aggiorna l’entry esistente.

**Cedibile / inventario**: `give`/`drop` aggiornano il possesso **solo** se l’entry è
`cedibile`. Con identify che ha `PROCAREA-REWARD` il flag si attiva da solo; altrimenti
`nidentdb cedibile <oggetto>` / `nidentdb noncedibile <oggetto>`. Il match sul nome è stretto
(un “Anello dei nani” non deve più agganciare un “anello varco…” in archivio).

`where` mostra anche il possesso tracciato e l’incrocio con la cache equip (serve aver fatto
`nresync`/`neq` sui PG rilevanti).

### Finestra gestore (`nidentui`)

Dalla **1.15.66** puoi aprire una floating window per navigare e modificare il DB:

```
nidentui
nidentui filter mantello
nidentui char NomiyaMaki
nidentui del anello varco
nidentui reset
nidentui rebuild
nidentui debug
nidentui off
```

In finestra (click): tab **Attivi / Archiviati** (gli archiviati solo in Archiviati),
dettaglio, **archivia** (soft-delete ripristinabile) o purge definitivo da Archiviati,
toggle cedibile, sort/pagine, filtri, possesso, export CSV. Il comando di gioco
`Distruggi …` sposta l’entry in Archiviati come `destroyed`. Rename da oedit con
stesso vnum+stats aggiorna il nome e tiene i nomi precedenti.

### Sync VPS (`nidentsync` / `ncfgsync`)

Hub HTTPS tra PC. URL di default fissa:
`https://nebbie.wizmorgan.it/nebbie-ident`. All’avvio del profilo, se manca il
token e non hai scelto «più tardi», compare un prompt: inserisci solo il token
con `nidentsync token <segreto>` (oppure `nidentsync skip` / `dopo` per
configurare in seguito). Preferenze in `nebbie-dash-preferences.txt`:

```
ident_sync_url = https://nebbie.wizmorgan.it/nebbie-ident
ident_sync_token = <segreto>
ident_sync_on_boot = off
ident_sync_skip_prompt = off
ident_exclude_chars = Sirio
```

**Identify**: `nidentsync` (pull+merge+push), `nidentpull`, `nidentpush`,
`nidentsync status|token …|skip|setup|onboot on|off`.

**File config ndashboard** (1.16.28+): `ncfgsync` / `ncfgpull` / `ncfgpush` /
`ncfgsync list` — stesso token. Merge **solo additivo** (aggiunge
shortcut/path/macro/loot/… mancanti; non cambia valori già presenti). Non
sincronizza path suoni né cache PG/UI. Sul VPS serve il server aggiornato
(`tools/ident-sync-server`, endpoint `/v1/config*`).

Server: `tools/ident-sync-server/README.md`.

**Allineamento remoto**: di default **non** è automatico a ogni identify —
salva solo in locale. Per aggiornare il VPS lancia `nidentsync` (o
`nidentpush`). Opzionale: `nidentsync onboot on` / `ident_sync_on_boot = on`
sincronizza all’apertura del profilo Mudlet.

**Possesso tra toon**: se re-identi un pezzo già in DB tenuto da un altro tuo
PG, il possesso passa a chi sta identando (filtro `char` / UI seguono il
detentore attuale).

**Sirio / esclusi**: `ident_exclude_chars` (default `Sirio`) non salva identify,
non li mostra in GUI e non li sincronizza.

## Archivio know monster (`nknowdb`)

Dalla **1.15.55** ogni `cast 'know monster'` riuscito su un NPC aggiorna
`profiles/ndashboard/nebbie-know-db.lua` (condiviso tra profili). Formato dal server
(`spell_know_monster`): razza, poi a seconda del livello caster exp / livello guerriero /
hate / hp / susc / resist / immune / attacchi / dado danno (numeri approssimati).

```
nknowdb goblin
nknowdb race Goblinoid
nknowdbreload
```

I campi non rivelati dal cast corrente restano quelli di cast precedenti (merge).
Colori / testo aggiuntivo in output stile dadomud: in seguito, con criteri dedicati.

## Finestra chat (`nchat`)

Dalla **1.15.63** una finestra floating raccoglie i canali di comunicazione:

| Canale | Comandi di gioco |
|--------|------------------|
| say | `say` / `'` |
| gtell | `gt` / `gtell` |
| clantell | clan / casata (`Tu dici al clan/casata '…'`, `[Nome] dice al clan/casata '…'`) |
| tell | `tell` |
| send | `sending` / `messenger` (`Mandi a … il messaggio '…'`, `[Nome] ti manda il messaggio '…'`) |
| telep | `telepathy` (`Tu mandi a … il pensiero '…'`, `[Nome] ti manda il pensiero '…'`) |
| think | `think` / `"` immortali (`Tu pensi :: '…'`, `::Nome:: '…'`; superni `||`) |
| sign | `sign` (`Tu hai detto '…'`, `[Nome], con i segni, dice '…'`) |
| whisper | `whisper` |
| ask | `ask` |
| gossip | `gossip` |
| shout | `shout` |

```
nchat          # mostra / nasconde
nchat on|off   # attiva (preferenza) o spegne trigger+finestra
nchat clear    # svuota il log
```

Preferenza `chat_window = on|off` in `nebbie-dash-preferences.txt`. Trascinabile/ridimensionabile
(Mudlet Adjustable.Container). Nota: l’echo parlante di `gossip` è uguale a `say` (`Tu dici '…'`),
quindi in uscita compare come `[say]`; i gossip altrui (`vi dice`) sono etichettati correttamente.

## Achievement (`nach`) — da 1.16.33

Finestra floating con gli achievement **separati per toon** (file
`profiles/ndashboard/achievement/<PG>.lua`). Usa il PG attivo dal prompt
(`NebbieDash.currentChar`). Se esistono file legacy in
`getMudletHomeDir()/achievement/`, vengono migrati alla prima lettura.

```
nach                 # mostra / nasconde (Ctrl+Shift+A; su Mac anche Option+Shift+A)
nach refresh         # achievements all + paginazione automatica
nach pg Nome         # guarda un altro toon gia' salvato
nach sync|pull|push  # hub VPS (stesso token di nidentsync)
nach status
```

Preferenze (`nebbie-dash-preferences.txt`):
- `ach_auto_refresh = on` — al login del toon: pull VPS + `achievements all`
  con output nascosto (righe lista/pager cancellate dal main)
- `ach_sync = on` — abilita pull/push (serve `ident_sync_token`)
- `ach_page_size = 15` — max voci per pagina in `nach` (5–50; come `font_size`,
  locale, non sync VPS). Dopo modifica: `npreferencesreload`.
- `ach_port = 4000` — raccoglie achievement **solo** se il profilo e' collegato
  a questa porta (`getConnectionInfo`). Es. 4002 (test) viene ignorato.
  `0` = qualsiasi porta. La finestra `nach` resta usabile in sola lettura.

In finestra: filtro Race/Boss/Skill/Quest/Other, **soglia** (Tutte / 1 /
10 / 100 / … = obiettivo `max` dello scalino), ordine % o "mancano",
scalini sullo stesso contatore (solo il prossimo), **pagine** (`ach_page_size`,
default 15) con link prec/succ, barre `█░`, aggiornamento live dalle righe
`Race Achievement #N '…' p/m`.

Sul VPS va aggiornato `tools/ident-sync-server` (endpoint `/v1/ach`).
Disattiva lo script standalone "Nebbie Achievement" se lo avevi: altrimenti
doppi trigger / doppia finestra.

## Automine dig (`ndig`) — da 1.16.19

Stile dadomud (senza finestra Mine):

```
ndig                 # togli arma, prendi dig_tool dallo zaino, impugnato
dig                  # la PRIMA volta attiva le automazioni
ndig off             # ferma automine e ripristina dig_combat (put dig_tool)
ndig tool pic        # keyword corta (default: pic → piccone/pick)
ndig combat slash    # arma da usare sull'umber (default: arma tolta da ndig)
ndig status
ndig help            # riassunto opzioni
ndigloot / ndig loot # ricarica nebbie-dig-loot.txt
```

Automazioni (solo con automine attivo): retry dig ~24s su fallimento/trovato;
umber → `rem` zaino, `get` combat, `rem` dig_tool, `wield` combat, `put`
dig_tool nello zaino, `wear` zaino; alla morte heal + swap inverso (combat
→ dig_tool con `put` combat) + check sanctuary; aura svanita → `att` +
sanctuary se manca + dig; refresh / true sight; piccone rotto (`$p cade a
terra in frantumi`, es. Piccone / A mining pick) → solo `get`+`wield` di un
nuovo `dig_tool` dallo zaino; se dig senza attrezzo (`Forse usando
l'attrezzo adatto`) riprova lo stesso; filone esaurito → `inv` + loot
keep/exclude/drop + `drop 1 coin` (+ suono). Fame/sete (`nautofeed`) aspetta
se lo zaino e' occupato dal cambio dig (e viceversa).
Fame/sete: resta **`nautofeed`**. Preferenze: `dig_tool` (default `pic`), `dig_combat`,
`dig_retry_sec`. Suoni: `nebbie-dash-sounds.txt` oppure fallback sistema
(Linux freedesktop / Windows Media / macOS Sounds).

### Loot a filone esaurito (`nebbie-dig-loot.txt`)

Dopo `inv` lo script:
1. `rem` zaino
2. `put all.<keep> zaino` per ogni riga `keep`
3. `get all.<exclude> zaino` (es. carbone)
4. `drop all.<drop>` per lasciare a terra il resto
5. `wear` zaino
6. `drop 1 coin` (marca stanza, come dadomud)

Default creato al primo avvio:

```
keep oro
keep mithril
keep acciaio
keep pietra
exclude carbone
drop pepita
drop minerale
drop carbone
drop resina
```

Modifica il file in `profiles/ndashboard/nebbie-dig-loot.txt` poi `ndigloot`.

## Cambio arma (`usa`)

Dalla **1.15.31** non c'è più il pannello "Armi"; dalla **1.15.96** nemmeno lo speedwalk sotto
l'Equip: la colonna sinistra è **solo Equip**. Path speedwalk → **`nswui`**. Il pacchetto continua
a ricordare per personaggio le armi impugnate e il tipo di danno da `identify` — il cambio arma
si fa con **`usa <parola-chiave>`** (es. `usa redentore`), non con un click.

Sequenza automatica (come nebbie-play-all): `rem` zaino → `get` arma → `rem`/`put` arma
attuale → `wield` → `wear` zaino. Parole chiave: override in `nebbie-item-keywords.txt` se
presente, altrimenti euristica. Se non impugni nulla, salta a `get`+`wield`. Se l'arma
richiesta è già quella impugnata, non invia nulla.

Dalla **1.15.62** (corretto in **1.15.64**) lo slot «sulla schiena» non resta vuoto se il
messaggio `Smetti di usare` dello zaino arriva in ritardo rispetto al `wear` (stash tenuto
dopo la fine di busy fino al timeout restore; non serve `eq` a ogni `usa`).

## Cartella config (`profiles/ndashboard`)

Tutti i file `nebbie-*.txt`, cache personaggi (`nebbie-complete-dashboard-package-chars.lua`),
layout UI, log batch, ecc. stanno in:

**`<cartella Mudlet>/profiles/ndashboard/`**

Su Windows, con profilo tipico Mudlet:

**`C:\Users\<nome>\.config\mudlet\profiles\ndashboard`**

Il package crea la cartella al primo avvio e scrive anche un file indice (facile da trovare):

**`C:\Users\<nome>\.config\mudlet\profiles\nebbie-dash-config-root.txt`**

(apre quella cartella: contiene una riga con il percorso assoluto di `ndashboard`).

Comando **`nconfigdir`** in gioco stampa gli stessi percorsi. I file `.txt` partono con scheletri
commentati (speedwalk, spell shortcut, macro fame, …). All'aggiornamento da versioni precedenti,
i file vengono copiati automaticamente dalla home del profilo Mudlet o da `~/NebbieDash` se presenti.

## Loot e split automatico

Alla fine di ogni combattimento a cui partecipi (riconosciuto da due messaggi reali del gioco: "La
tua parte di esperienza è di N punti." per la quota di gruppo, oppure "La tua esperienza è aumentata
di N punti." per un'uccisione in solitaria — anche con N=0), se `nautoloot` è attivo (default sì) il
pacchetto prende da solo le monete dal cadavere presente. Appena il gioco conferma il bottino
(`C'erano N monete.` oppure, con ≥2 mucchi, `Raccogli … monete in tutto.`), se `nautosplit` è attivo (default sì) e sei in gruppo, invia da solo `split N`
con l'importo appena raccolto — verificando prima che tu sia in gruppo leggendo l'output del comando
`group`. Se non sei in gruppo, il bottino resta semplicemente tuo, senza inviare nulla. Se più loot
scattano quasi contemporaneamente (es. un incantesimo ad area che uccide più mostri in un colpo), gli
importi si accumulano in un unico controllo gruppo/split invece di avviarne più di uno in
sovrapposizione (evita split inviati/non inviati in base al controllo sbagliato).

I due automatismi sono indipendenti: puoi disattivare solo il loot (`nautoloot off`, es. se preferisci
farlo tu a mano con `nloot` quando vuoi) o solo lo split (`nautosplit off`, usando poi `nsplit
<numero>` quando ti serve), oppure entrambi.

## Group follow (portal / piscina) — da 1.16.48

Il capo non e' un nome fisso: e' sempre il toon con `(Head of group)` nell'output di `group`
(anche dopo che il capo cambia). Preferenza `group_follow = on` (default).

```
ngroupfollow              # stato (on/off + capo noto)
ngroupfollow on|off
ngroupfollow refresh      # manda group per aggiornare il capo
```

Quando il capo entra in un portale o in una piscina, il client invia da solo:

- `Cataklisma enters a misty portal, and vanishes!` → `enter portal`
- `Cataklisma entra nella piscina. …` → `enter pool`

Se sei tu il capo, non parte. Digita `group` almeno una volta (o aspetta l'autosplit che
gia' lo manda) cosi' il capo viene memorizzato.

## Sigilli → gt — da 1.16.49

Quando una riga *comincia* con `I sigilli cedono su ogni cumulo`, il client manda
da solo `gt <testo>` al gruppo. Preferenze `sigilli_gt = on` e `sigilli_gt_text`
(default `sigilli cedono!`).

```
nsigilli                 # stato
nsigilli on|off
nsigilli set avanti tutti   # testo ASCII da mandare con gt
```

Se `nsigilli` non risponde (comando che "sparisce" al MUD): `npackageupdate`
poi, se serve, `ntriggers` (rimonta anche l'alias).

## Rialzarsi e recupero arma automatici

Se cadi a terra (riconosciuto dal messaggio del gioco `Inciampi e cadi per terra.`), il pacchetto
invia da solo `stand` — disattivabile con `nautostand off`. **Nota**: questo è solo uno dei possibili
messaggi di caduta; se ne trovi altri, segnalali così vengono aggiunti.

Se vieni disarmato (`Ti disarmano e ... vola dalla tua presa.`), il pacchetto legge il nome dell'arma
direttamente da quel messaggio, lo ripulisce da articoli/preposizioni italiane per ottenere le parole
chiave con cui il gioco identifica l'oggetto (es. "la Flamberga di Boris" → "flamberga boris") e invia
da solo `get <parole chiave>` seguito da `wield <parole chiave>` — disattivabile con `nautodisarm
off`.

## Ripetizione comandi

Scrivi `.` seguito da un numero e un comando per ripeterlo quella quantità di volte, con la stessa
pausa tra un invio e l'altro già usata per gli speedwalk (`nspeeddelay`). Esempi: `.4s` invia `s`
quattro volte; `.3 kill goblin` invia `kill goblin` tre volte. Limite di sicurezza: 99 ripetizioni.

## Batch admin (`nbatch`) — solo Sirio connesso

Utility di amministrazione (non gameplay): esegue in sequenza comandi definiti da te, su righe
lette da un CSV. **Pensato per il profilo Mudlet di Sirio** (admin immortale). Ogni sequenza
inizia automaticamente con **`nchar Sirio`** (comando Mudlet locale, non inviato al MUD) per
impostare il personaggio attivo nel pacchetto.

Due file nella home del profilo Mudlet (`getMudletHomeDir()`):

| File | Contenuto |
|------|-----------|
| `nebbie-batch-commands.txt` | Un comando per riga; placeholder `$1`..`$4` |
| `nebbie-batch-items.csv` | Righe oggetto (CSV con intestazione) |

**CSV — colonne** (prima riga obbligatoria):

```
nome-toon,key,vnum-attuale,vnum-originale
GreenBlade,equilibrio EDGreenBlade,34424,9030
GreenBlade,egida foresta EDGreenBlade,34512,15809
```

- `$1` = `nome-toon` (es. `GreenBlade`) — anche nome file log
- `$2` = `key` normalizzata: **minuscolo**, spazi → **trattini** (es. `egida-foresta-edgreenblade`)
- `$3` = `vnum-attuale`, `$4` = `vnum-originale`

**Comandi Mudlet**:

| Comando | Azione |
|---------|--------|
| `nbatch` | Esegue tutte le righe CSV |
| `nbatch greenblade` | Solo righe il cui `nome-toon` matcha (case-insensitive) |
| `nbatchreload` | Ricarica entrambi i file |
| `nidentbatch` | Identify batch: stesso CSV input, output unico CSV risultati |
| `nidentbatch greenblade` | Solo righe del toon indicato |
| `nidentbatchreload` | Ricarica `nebbie-ident-batch-commands.txt` e CSV input |
| `nidentdb …` | Archivio identify live (vedi sezione dedicata sopra) |
| `nknowdb …` | Archivio know monster live (vedi sezione dedicata sopra) |

### Identify batch (`nidentbatch`) — solo Sirio connesso

Stesso **CSV input** di `nbatch` (`nebbie-batch-items.csv`, colonne `$1`..`$4`).
Comandi in un file separato:

| File | Contenuto |
|------|-----------|
| `nebbie-ident-batch-commands.txt` | Sequenza identify (default: oload $3, poi **$o**) |

| Comando | Azione |
|---------|--------|
| `nidentbatch` | Tutte le righe CSV → un file risultati |
| `nidentbatch greenblade` | Solo quel toon |
| `nidentbatch resume` | Riprende saltando righe già nel CSV di oggi (append) |
| `nidentbatch resume greenblade` | Resume solo per quel toon |
| `nidentbatchreload` | Ricarica comandi identify + CSV |

**Scopo tipico**: aggiornare i campi **name** nel CSV/server. Sequenza:

1. `oload $3` — carica l'oggetto in inventario Sirio
2. **`cast 'identify' $ed`** / **`junk $ed`** — keyword **`ED` + nome-toon** (colonna `$1`)
   (es. `Montero` → `EDMontero`, `Shelin` → `EDShelin`). Anche **`$o`** = stesso valore.
   **Non** usare `$2` (colonna key spesso vuota). **Non** usare `stat`: cerca nel mondo, non
   l'oggetto oloadato.
3. Il **CSV output** prende il **nome completo** da identify (es. `verse13 move lips EDEchoes`)

La colonna `key` del CSV può restare vuota; per stat/identify/junk conta solo **`ED`+toon**.

**Output**: un solo file per giorno, es. `nebbie-ident-results-2026-09-22.csv`
nella home del profilo. **Una riga per oggetto**, formato (10 colonne):

```
object-name,type,extra-flags,vnum-attuale,vnum-originario,affect-1,affect-2,affect-3,affect-4,affect-5
eterea armatura Fouler EDFouler,ARMOR,GLOW MAGIC ... EDIT PERSONAL,34595,6618,RESISTANCE by SLASH,WIS by 2,SPELLFAIL by -15,SAVING_ALL by -1,MANA-REGEN by 50
```

Colonne **`affect-1` … `affect-5`**: testo dopo **`Ti puo' dare :`** in identify (max 5;
se l'oggetto ne ha meno, le colonne restanti sono vuote).

Il quinto campo base è il **`V-Number Originario`** dall'output di `identify` (es. `V-Number Originario: 8304` → `8304`).
Più batch nello stesso giorno **appendono** righe allo stesso file. **Nessun** log testuale
per-toon (`<Toon>-YYYY-MM-DD.txt`) per `nidentbatch` — solo il CSV (i log per-toon restano per `nbatch`).

**Ripresa dopo errore**: se il batch si ferma (es. `Non hai con te niente del genere` su
`cast 'identify'`), le righe già identifyate restano nel CSV. Correggi il problema (oggetto
mancante, typo ED+toon, ecc.) e lancia **`nidentbatch resume`** — salta i `vnum-attuale` già
presenti nel CSV di oggi e continua con le righe rimanenti in append. Opzionale filtro toon:
`nidentbatch resume astaroth`.

**Timing oload**: se compaiono sysmess o lag tra `oload` e `Adesso hai ...`, il batch attende
entrambi (messaggio + prompt) prima di proseguire — non si ferma più al prompt intermedio.

**Autosplit**: dopo `C'erano N monete.` / `C'era una miserabile moneta.` / `Raccogli … monete in tutto.` il pacchetto invia
`group` e, se sei in gruppo, `split N`. Funziona anche con risposta **`Your group consists of:`**
(senza nome gruppo) e con codici colore Nebbie (`$c0015...`).

Sequenza comandi di default (`nebbie-ident-batch-commands.txt`):

```
nchar Sirio
oload $3
cast 'identify' $ed
junk $ed
```

### Verifica log (`nbatchverify`)

Dopo aver eseguito `nbatch`, controlla che ogni riga CSV abbia prodotto tutti i comandi
attesi e (se previsto) il messaggio `Ho salvato ... con il vnum ... (originale ...)`.

| Comando | Azione |
|---------|--------|
| `nbatchverify` | Verifica tutti i toon nel CSV (log di oggi) |
| `nbatchverify GreenBlade` | Solo quel toon, log di oggi |
| `nbatchverify GreenBlade 2026-09-21` | Toon + data esplicita |

Scrive un report in `<Toon>-YYYY-MM-DD.verify.txt` nella home del profilo.

**Verifica offline** (copia log + CSV dal profilo Mudlet sul PC):

```bash
python3 docs/mudlet/tests/verify_batch_log.py \
  --csv nebbie-batch-items.csv \
  --commands nebbie-batch-commands.txt \
  --log GreenBlade-2026-09-21.txt
```

Opzionale, se hai anche i file oggetto salvati dal server (`objects/<vnum>`):

```bash
python3 docs/mudlet/tests/verify_batch_log.py ... \
  --objects-dir /path/to/mudroot/lib/objects
```

**Comportamento**: ogni riga CSV inizia con `nchar Sirio` (se non già presente nel file
comandi). Tra un comando MUD e l'altro attende il **prompt** del gioco (o, dopo `oedit`,
la riga menu `-->`); cattura **tutto** l'output a schermo e lo appende al log. Se compare un
messaggio di errore MUD noto, **ferma** l'intero batch.

**Flag EDIT (`oedit`)**: per marcare un oggetto come modificabile puoi inserire nel file comandi
`oedit $2` (dopo `oload $3` o dove preferisci). Il batch attende la riga `-->` del menu
interattivo, poi invia la riga speciale **`[enter]`** (invio vuoto) per uscire dal menu prima
del comando successivo.

**Log**: un file per ogni `nome-toon` e giorno, es. `GreenBlade-2026-09-21.txt` nella home del
profilo. Più batch nello stesso giorno → nuova sezione con data/ora. Ogni riga CSV e ogni comando
inviato sono tracciati con timestamp.

Esempio sequenza comandi (file `nebbie-batch-commands.txt`, workflow osave):

```
nchar Sirio
oload $3
stat $2
oedit $2
[enter]
cast 'identify' $2
osave $2 $3 $4
stat $2
cast 'identify' $2
```

Comandi **locali Mudlet** (non inviati al MUD): `nchar Sirio`, `[enter]` (invio vuoto).

Sequenza identify (`nebbie-ident-batch-commands.txt`) — `nchar Sirio`, poi **`$o`** dopo oload:

```
nchar Sirio
oload $3
cast 'identify' $ed
junk $ed
```

## Fame/sete: macro configurabile per personaggio

Quando il gioco mostra `Hai Fame.` o `Hai sete.`, se `nautofeed` è attivo (default sì) il pacchetto
esegue la sequenza di comandi che **tu** scrivi in un file di testo, una riga per personaggio:

```
getMudletHomeDir()/nebbie-hunger-macros.txt
```

(stessa cartella del profilo usata per `nebbie-speedwalks.txt`, tipicamente qualcosa come
`~/.config/mudlet/profiles/<NomeProfilo>/nebbie-hunger-macros.txt` su macOS/Linux). Se il file non
esiste, viene creato automaticamente al primo avvio con la spiegazione del formato e un esempio
commentato.

**Formato di ogni riga**:

```
NomePersonaggio: comando1, comando2, ...
```

**Segnaposto `{zaino}`**: viene sostituito automaticamente con **una singola parola chiave**
(l'ultima parola significativa del nome dell'oggetto, tipicamente il nome proprio, es. "Korred" da
"Borsa Inesauribile dei Korred") dell'oggetto che il personaggio ha equipaggiato nello slot `<sulla
schiena>` (letta dal pannello equip già sincronizzato — non serve conoscerla in anticipo né
aggiornarla se cambi zaino, basta che l'equip sia aggiornato con `neq`/`nresync`). Se non hai nulla
in quello slot, `{zaino}` viene sostituito con una stringa vuota. **Nota**: si usa solo l'ultima
parola (non tutta la descrizione) perché passare più parole a comandi come `wear` può confondere il
parser del gioco, che rischia di interpretare parole aggiuntive come una posizione del corpo invece
che come parte del nome dell'oggetto.

**Protezione da doppio scatto**: il gioco spesso manda insieme sia `Hai Fame.` che `Hai sete.`; per
evitare che la macro parta due volte in parallelo (con le due sequenze di comandi che si
accavallano), c'è un "cooldown" di 3 secondi tra un'esecuzione e la successiva.

**Ripetizione**: dentro la macro puoi usare la stessa sintassi `.N comando` della ripetizione
generica per un singolo passo, es. `.5 drink cornu` invia `drink cornu` cinque volte in quel punto
della sequenza.

Esempio reale (fornito dall'utente, per un personaggio con `[18] <sulla schiena> Borsa
Inesauribile dei Korred`):

```
Mirari: rem {zaino}, get cornucopia {zaino}, .5 drink cornu, put cornu {zaino}, wear {zaino}
```

che equivale a: togliersi lo zaino, tirarne fuori la cornucopia, berne cinque volte, rimetterla
dentro e rimettersi lo zaino. **Nota**: solo la parola chiave dello zaino (`{zaino}`) viene derivata
automaticamente — il resto della sequenza (es. il nome dell'oggetto da bere dentro lo zaino, che
varia da personaggio a personaggio) va scritto a mano, perché non è ricavabile da nessun dato che il
pacchetto legge automaticamente dal gioco.

Se non c'è nessuna riga per il personaggio attivo, il pacchetto mostra solo un avviso (nessun errore,
nessun comando inviato) che ti ricorda di configurarla. Dopo aver modificato il file, digita
`nhungermacros` in gioco per ricaricarlo senza riavviare Mudlet.

## Parole chiave per oggetto, condivise tra tutti i personaggi

L'estrazione automatica delle parole chiave di un oggetto (usata per il recupero arma dopo un
disarmo e per il segnaposto `{zaino}` delle macro fame/sete) è solo un'euristica — rimuove articoli
e preposizioni italiane dal nome, ma non sempre il risultato è la parola giusta per il gioco (es.
"Non puoi indossare nulla su un inesauribile." se il gioco interpreta male una parola aggiuntiva). Se
un dato oggetto non funziona bene con l'euristica, o se preferisci semplicemente scrivere tu la
parola giusta una volta per tutte, puoi farlo in:

```
getMudletHomeDir()/nebbie-item-keywords.txt
```

(stessa cartella profilo delle altre configurazioni). Formato, una riga per oggetto:

```
Nome esatto dell'oggetto (come mostrato in eq): parola chiave da usare
```

Esempio:

```
Borsa Inesauribile dei Korred: korred
la Flamberga di Boris: flamberga boris
```

**Vale per tutti i personaggi**: un dato oggetto ha sempre le stesse parole chiave in game, quindi
non serve ripetere la riga per ogni personaggio che possiede quell'oggetto — a differenza del file
delle macro fame/sete (`nebbie-hunger-macros.txt`), che resta invece per personaggio perché la
sequenza di comandi può variare. Se un oggetto non ha una riga qui, si continua a usare l'estrazione
automatica come prima. Dopo aver modificato il file, digita `nitemkeywords` in gioco per ricaricarlo
senza riavviare Mudlet.

## Tasto "? Comandi"

In cima allo schermo, centrato tra i due pannelli laterali, compare sempre un piccolo tasto **"?
Comandi"** (indipendente da `ngui`: resta visibile anche a pannelli nascosti). Cliccandolo si apre
una finestra con l'elenco di tutti i comandi disponibili e una breve descrizione; ricliccando il
tasto (o il link "[chiudi]" dentro la finestra) la si richiude. È l'equivalente pratico di un tasto
personalizzato nell'interfaccia di Mudlet: non è tecnicamente una voce di toolbar nativa (Mudlet non
permette di crearne una in modo affidabile da script, solo dall'editor pacchetti), ma si comporta
allo stesso modo — sempre presente, cliccabile, non serve ricordare un comando.

Il rilevamento del personaggio è **automatico**: appena il prompt del gioco viene ricevuto (dopo
che scrivi un qualsiasi comando), il nome del personaggio attivo viene letto dal prompt stesso
(vedi `DESIGN-OPTIONS.md` D1) e il pannello si aggiorna da solo per quel personaggio. `nchar` serve
solo come override manuale.

## Bug corretto: serviva riavviare Mudlet dopo ogni aggiornamento del pacchetto

**Sintomo segnalato**: dopo aver (re)installato una versione aggiornata del pacchetto senza
riavviare Mudlet, le funzionalità nuove/modificate non si attivavano — serviva sempre un riavvio
completo di Mudlet.

**Causa reale**: la parte del pacchetto che crea i trigger dinamici (`installTriggers()`) aveva un
controllo "una volta per sempre a sessione" che, dopo il primissimo avvio della sessione Lua di
Mudlet, impediva a quella funzione di fare qualsiasi cosa per il resto della sessione — anche se nel
frattempo si reinstallava una versione più recente del pacchetto con trigger nuovi o modificati.
Il codice si aggiornava correttamente (le funzioni vengono ridefinite ad ogni installazione), ma i
trigger che li richiamano restavano quelli vecchi, con eventuali trigger nuovi mai creati affatto.

**Fix**: `installTriggers()` ora è idempotente — ad ogni chiamata smonta prima i trigger dinamici
creati in precedenza e li ricrea da zero — ed è invocata sia dallo script che gira ad ogni
(re)installazione del pacchetto sia da quello legato al normale avvio del profilo, quindi ora una
semplice reinstallazione a caldo del pacchetto è sufficiente per attivare tutte le novità, senza
riavviare Mudlet.

## Bug corretto: pannelli grigi alla prima installazione

**Sintomo segnalato**: dopo l'installazione, le due miniconsole sul bordo destro (equip/spell)
apparivano completamente grigie, senza testo, anche subito dopo l'installazione.

**Causa reale (non il vecchio package `nebbie-play-all`)**: `initGUI()` creava le miniconsole con
`createMiniConsole(...)` ma non assegnava mai loro uno sfondo esplicito né ci scriveva dentro nulla
subito dopo la creazione. Una miniconsole Mudlet appena creata resta con il colore di sfondo di
default del widget Qt (grigio) finché non si chiama `setBackgroundColor(...)` e non si scrive
qualcosa con `cecho`/`clearWindow`. Il primo aggiornamento reale del pannello avveniva solo dopo
`nresync`/rilevamento del prompt, quindi tra l'installazione e il primo comando digitato in gioco
il pannello restava grigio.

**Fix applicato** (`nebbie-complete-dashboard-package-core.lua`, funzione `initGUI`):
- aggiunto `setBackgroundColor("NebbieDashEquip"/"NebbieDashSpells", 15, 15, 15, 255)` subito dopo
  la creazione delle miniconsole;
- aggiunta chiamata a `NebbieDash.refreshDashboard()` alla fine di `initGUI()` (quindi anche dentro
  `boot()`), così il pannello mostra subito il testo placeholder
  (`Nessun personaggio rilevato.` / `(vuoto — esegui neq o nresync)`) invece di restare vuoto.

Il `.mpackage` è stato rigenerato con il fix: `docs/mudlet/nebbie-complete-dashboard-package.mpackage`.

**Se dopo aver reinstallato il pacchetto aggiornato il grigio persiste**, è plausibile un residuo
del vecchio package. Verifica (in ordine):
1. `Package Manager`: assicurati che `nebbie-play-all` (o nomi simili) non sia più nell'elenco.
2. `Editor` (Ctrl+E) → cerca script/alias/trigger con prefisso `Nebbie` diverso da `NebbieDash*`:
   se presenti, sono residui del vecchio package da eliminare a mano.
3. Chiudi completamente Mudlet (non solo disconnetti) e riapri il profilo: i widget creati via Lua
   (`createMiniConsole`, `createLabel`) non sono "salvati" nel profilo, vengono ricreati a ogni
   boot dello script che li possiede — se il vecchio script non gira più, i suoi widget non
   dovrebbero ricomparire dopo un riavvio completo.

## Bug corretto: "una sola barra", pannello non si ridimensiona, font piccolo, slot vuoti nascosti

**Sintomi segnalati** (dopo il fix del bug precedente): a schermo si vedeva una sola barra a
destra invece di due (equip sopra, spell sotto); ridimensionando la finestra di Mudlet il pannello
non si aggiornava; il testo era troppo piccolo; gli slot equip vuoti non comparivano affatto (si
vedevano solo quelli occupati, senza modo di capire cosa mancava da equipaggiare).

**Cause reali, tutte nello stesso file**:
- `positionGUI()` veniva chiamata solo alla creazione iniziale della GUI: non esisteva nessun
  handler per l'evento `sysWindowResizeEvent`, quindi ridimensionare la finestra di Mudlet non
  aveva alcun effetto sul layout del pannello.
- Allo stesso avvio, `getMainWindowSize()` può restituire una dimensione non ancora corretta
  (geometria Qt non assestata nell'istante esatto in cui la GUI viene creata): se questo capitava,
  il calcolo `equipH = h * 0.6` produceva un'altezza sbagliata (es. vicina a 0) per la miniconsole
  equip, che risultava quindi invisibile — dando l'impressione di "una sola barra".
- Il font era fissato a 9pt via codice, senza modo di cambiarlo.
- `refreshDashboard()` stampava solo gli slot equip occupati (`if item then ... end`), saltando
  del tutto quelli vuoti.

**Fix applicati** (`nebbie-complete-dashboard-package-core.lua`):
- aggiunto handler `sysWindowResizeEvent` → `NebbieDash.onWindowResize` → richiama
  `positionGUI()` (con `tempTimer(0, ...)` per dare tempo a Qt di aggiornare la geometria) a ogni
  ridimensionamento della finestra o dei bordi;
- aggiunto un secondo richiamo a `positionGUI()` via `tempTimer(0, ...)` subito dopo la creazione
  iniziale della GUI, per correggere l'eventuale altezza sbagliata calcolata all'avvio;
- font di default alzato da 9 a 11pt, e larghezza pannello di default da 260 a 320px, con due nuovi
  comandi (`nfont`, `nwidth`) per regolarli a piacere;
- il pannello equip ora elenca sempre tutti i 21 slot, marcando `(vuoto)` quelli non occupati,
  invece di ometterli.

`.mpackage` rigenerato con questi fix. Va reinstallato allo stesso modo descritto sopra (rimuovi
la versione precedente, riavvia Mudlet, installa il nuovo file, riconnetti).

## Bug corretto: slot equip nell'ordine sbagliato / etichetta sbagliata (es. "guanti ai piedi")

**Sintomo segnalato**: dopo il fix precedente, lo slot "ai piedi" risultava mancante e lo slot
"davanti agli occhi" risultava vuoto, con un oggetto (i guanti) mostrato sotto l'etichetta "ai
piedi" invece che sotto la sua etichetta reale.

**Causa reale**: la primissima versione del package leggeva SOLO il numero di slot e la
descrizione dell'oggetto da ogni riga di `eq` (es. `[ 8] <ai piedi> Gli stivali...`), scartando il
testo tra `< >` (la posizione reale) e sostituendolo con un'etichetta presa da una tabella statica
indicizzata per numero (`EQ_SLOTS[8] = "ai piedi"`), costruita sull'unico esempio di `eq` visto
finora (dove per coincidenza l'ordine corrispondeva). Il numero di slot da solo **non è un
identificatore affidabile della posizione sul corpo** — può variare, quindi affidarsi a una
tabella statica per numero produce etichette sbagliate non appena l'ordine reale differisce anche
di poco da quell'unico esempio.

**Fix applicato**: la posizione ora viene letta sempre dal testo tra `< >` della riga stessa (mai
da una tabella statica), quindi l'etichetta mostrata è sempre quella reale riportata dal gioco per
quello specifico slot, indipendentemente dal numero. Aggiunto anche un test automatico
("eq anomalo") che verifica esplicitamente questo comportamento con un ordine di slot volutamente
diverso da quello del primo esempio.

**Aggiornamento 1.3.0 — slot vuoti di nuovo visibili, ma senza reintrodurre il bug**: su richiesta
esplicita, il pannello equip mostra di nuovo tutte le 21 posizioni note, marcando "(vuoto)" quelle
non occupate. Questa volta però il confronto è sul **testo della posizione** letto dalla riga `eq`
(es. "ai piedi"), non sul numero di slot del gioco: l'elenco delle 21 posizioni note
(`NebbieDash.EQ_SLOT_ORDER` nel codice) serve solo a sapere QUALI posizioni esistono e in che ordine
mostrarle, mai a decidere quale oggetto va in quale slot per numero — quindi il bug delle etichette
sbagliate (fix 1.0.0/fix 3) non può ripresentarsi. Se il gioco riporta un giorno una posizione non
presente in questo elenco, viene comunque mostrata (non scompare mai un oggetto reale). Un 22° slot
"simbolo del clan" è predisposto ma nascosto di default (`nclanslot on` per attivarlo) perché non
ancora confermato in un `eq` reale.

**Aggiornamento 1.3.3 — numero di riga tra parentesi quadre**: ogni riga del pannello equip mostra
di nuovo un numero tra parentesi quadre (es. `[ 1] <sul dito destro> ...`), per somigliare
visivamente al testo di `eq` sul gioco. Da non confondere con il numero di slot del gioco: è solo la
posizione della riga nel nostro elenco (`EQ_SLOT_ORDER`), sempre nello stesso ordine ad ogni
aggiornamento — non viene mai usato per abbinare un oggetto a una posizione (quello resta il testo
tra `< >`, vedi fix sopra), quindi il bug delle etichette scambiate non può ripresentarsi.

## Bug corretto: descrizioni oggetto troppo lunghe vanno sempre a capo

**Fix applicato**: le descrizioni oggetto nel pannello equip vengono ora troncate a 42 caratteri
(con "…" finale) prima di essere mostrate, per ridurre il word-wrap su un pannello stretto. Il
testo completo resta comunque disponibile digitando `eq` normalmente. Regolabile con `nitemlen`
(vedi tabella comandi sopra); allargare il pannello con `nwidth` riduce ulteriormente il word-wrap
residuo.

## nchat — gossip

Il tuo `gossip` (o `gos`) compare come `[gos]` (giallo), non come `[say]`.
Il server usa lo stesso echo "Tu dici …" per say e gossip: il client distingue
dal comando inviato.

## Motore di lancio spell/skill (`c`/`r`/`m`) — 1.15.0

Tre alias Mudlet: `c`, `r`, `m` + argomento. Inviano sempre **`cast`/`recall`/`mind` + apici + bersaglio
esplicito** (il gioco fa l'abbreviazione del nome spell tra apici, vedi `src/spell_parser.cpp`).

| Digitato (PG attivo NomiyaMaki) | Comando al MUD |
|---|---|
| `c heal` | `cast 'heal' NomiyaMaki` |
| `c heal bob` | `cast 'heal' bob` |
| `c word of r` | `cast 'word of r' NomiyaMaki` |
| `r word of recall` | `recall 'word of recall' NomiyaMaki` (se `nclass r`) |

**Regole sintassi `c`/`r`/`m`** (da 1.16.52):

- Il client spezza **spell / bersaglio** col prefisso più lungo che matcha un
  nome spell del server (stessa idea del MUD tra apici).
- Esempi: `c heal` → self; `c heal bob` → bob; `c know monster` → self;
  `c know monster bob` → bob; `c word of r` → self; `c word of recall bob` → bob.
- Shortcut (`wor bob`) restano utili come abbreviazione personalizzata.

Non usiamo più virgola né stacco automatico dell'ultima parola sul nome del tuo PG. Senza PG attivo
(dopo riconnessione, prima del prompt) **non viene inviato nulla** — attendi il prompt o `nchar`.

**`nclass c|r|m`**: salvato **per personaggio** in persistenza (`castPrefix`). Vale per click sul
pannello e per shortcut globali (non per `c`/`r`/`m` digitati a mano, che fissano il prefisso).

Riferimento nomi spell/skill lato server: `MUD-SPELL-SKILL-LIST.md`.

## Shortcut globali (`nebbie-spell-shortcuts.txt`)

File nel profilo Mudlet (creato al primo avvio con esempi `he = heal`, `ts = true sight`):

```
getMudletHomeDir()/nebbie-spell-shortcuts.txt
```

Formato: `shortcut = nome spell` (o `shortcut nome spell`). Sono **globali al profilo**; il
comando cast/recall/mind lo decide `nclass` del PG attivo. Esempi:

- `he` → `cast 'heal' NomiyaMaki`
- `he bob` → `cast 'heal' bob`

Dopo modifiche: `nspellaliasesreload`. Elenco: `nspellaliases`. Non puoi usare come shortcut nomi
riservati (`c`, `r`, `m`, comandi `n*`).

## Pannello spell cliccabili (`nebbie-cast-spells.txt`)

Il pannello **non** elenca più tutte le spell viste un giorno in `attrib`. Mostra solo le righe che
**tu** metti in:

```
getMudletHomeDir()/nebbie-cast-spells.txt
```

Una riga = un nome spell. Metti **solo** ciò che quel personaggio può lanciare **su se stesso** con
un click (es. niente `shield` nel file del mago solo perché un MU te l'ha messo — non potresti
rilanciarla). `attrib`/`nresync` aggiornano solo i **colori/tick** delle spell già in elenco.

Click su una riga → stesso comportamento di `c <spell>` con bersaglio = PG attivo (`cast 'true sight' NomiyaMaki`).

```
nclass c   -- mago/chierico (cast)
nclass r   -- sorcerer (recall)
nclass m   -- psionico (mind)
```

**Colore verde/rosso**: sotto `nspellwarn` tick (default 5) il nome diventa rosso se ancora attiva
con pochi tick; altrimenti verde se `attrib` la conferma attiva, rosso se in elenco ma non attiva.

**Scadenza in tempo reale**: messaggi server noti (sanctuary, armor, aid, true sight, darkness)
spengono subito il verde senza aspettare `nattrib`.

**Rimuovere una voce**: `nforgetspell <nome>` + togli la riga dal file; oppure edita solo il file e
`nspellaliasesreload`.

## Speedwalk (terzo pannello, in basso a destra)

Il pannello aggiunge un terzo riquadro con gli speedwalk, letti da un file di testo che scrivi tu
a mano:

```
profiles/ndashboard/nebbie-speedwalks.txt
```

(stessa cartella condivisa degli identify — `nconfigdir`. Su macOS tipicamente
`~/.config/mudlet/profiles/ndashboard/nebbie-speedwalks.txt`. Alla prima installazione
il file viene creato con istruzioni ed un esempio commentato).

**Pannello floating**: `nswui`. Corsa intelligente: dopo ogni passo attende `Uscite:` (o buio);
se l’uscita è bloccata / cadi / timeout → pausa; poi `nsw resume` (riprova) o `nsw skip`.
Il pannello laterale resta disponibile.

**Sync tra PC**: con **1.16.28+** usa `ncfgsync` (stesso hub/token di
`nidentsync`): merge **additivo** di speedwalks e altri file config (aggiunge
righe/chiavi mancanti, non sovrascrive). Richiede il server aggiornato con
endpoint `/v1/config*`. In alternativa resta Syncthing sulla cartella
`ndashboard`.

**Formato di ogni riga** (deciso insieme, vedi `Q&A.md` Round 5):

```
(descrizione cliccabile) direzioni separate da virgola
```

oppure, equivalente:

```
direzioni separate da virgola (descrizione cliccabile)
```

Una riga **`(>> titolo di sezione)`** (prefisso **`>>`** obbligatorio dentro le parentesi) apre un
**gruppo collassabile** in **`nswui`** (clic su ▼/▶). I percorsi sotto restano in quella
sezione fino alla prossima riga `(>> …)`.

Lo stato aperto/chiuso si salva in `profiles/ndashboard/nebbie-dash-ui.lua`.

**Note** (solo visualizzazione): parentesi **in coda** al percorso `… (testo nota)` oppure riga
separata `(testo nota)` — **senza** `>>`.

- La parte tra parentesi diventa il testo cliccabile nel pannello.
- Le direzioni si scrivono come le invieresti tu in gioco (es. `n`, `s`, `e`, `w`, `u`, `d`, `ne`,
  `nw`...) — non vengono tradotte, vengono inviate esattamente come scritte.
- Un numero subito prima di una direzione (senza spazi) la ripete quel numero di volte.
- Esempio: `(dalla fontana) u,3w,n,s,2d` — cliccando "dalla fontana" nel pannello vengono inviati,
  in sequenza con una piccola pausa tra l'uno e l'altro: `u`, `w`, `w`, `w`, `n`, `s`, `d`, `d`
  (cioè: su, ovest, ovest, ovest, nord, sud, giù, giù).
- Righe vuote e righe che iniziano con `#` vengono ignorate (puoi usarle come commenti).

Dopo aver modificato il file, digita `nspeedwalks` in gioco per ricaricarlo senza riavviare
Mudlet. Il comando stampa il **percorso completo** del file letto, l'elenco dei percorsi
caricati e, se qualche riga non e' valida, il **numero di riga** e il motivo (righe senza
`(descrizione)` iniziale vengono ignorate e prima non compariva alcun avviso). Modifica sempre
il file sotto `getMudletHomeDir()`, non una copia nel repository Git. La pausa tra un movimento
e il successivo (default 0.35s, per evitare di perdere passi se il gioco impone un lag minimo
tra movimenti) si regola con `nspeeddelay <secondi>`.

**Nota**: gli speedwalk sono globali (non per personaggio) — se ti serve una lista diversa per
personaggio, fammelo sapere.

**Istruzioni con virgole/parole multiple**: un token tra virgole che NON inizia con un numero
viene sempre inviato per intero, così com'è, anche se contiene più parole o spazi. Esempio
confermato e testato: `(paul, da astral) u,n,2w,n,u,enter pool,4n,3w,6s` invia in sequenza `u`,
`n`, `w`, `w`, `n`, `u`, `enter pool` (come comando unico), `n`, `n`, `n`, `n`, `w`, `w`, `w`, `s`,
`s`, `s`, `s`, `s`, `s`. Nota anche che una virgola **dentro le parentesi** della descrizione (es.
"paul, da astral") non crea ambiguità: tutto ciò che sta tra la prima `(` e la prima `)` diventa la
descrizione, indipendentemente da quante virgole contiene.

## Layout: equip a sinistra, spell/speedwalk a destra

Dalla 1.3.0 l'equip occupa da solo il **bordo sinistro**, a tutta altezza. Il bordo destro ospita
"Spell attivi" in alto e "Speedwalk" in basso, separati da una sottile barra grigio-blu (per
regolare quanto spazio va all'uno o all'altro, vedi `nheights` sotto).

## Larghezza automatica dei pannelli

Di default (`nwidth auto`, attiva fin dall'installazione) la colonna Equip si allarga o restringe
da sola in base al contenuto più lungo attualmente visibile (posizione/oggetto), così non c'è più
testo che va a capo inutilmente quando ci starebbe su una riga sola, e niente può mai "uscire" dal
bordo dello schermo (la larghezza calcolata non supera mai circa il 38% della finestra di Mudlet).

Se preferisci una larghezza fissa:

- trascina il **bordo destro** della colonna Equip (maniglia verticale sottile), oppure
- usa `nwidth <numero>` (150–900).

Entrambe le azioni disattivano l'automatismo e salvano la scelta in `nebbie-dash-ui.lua`.
`nwidth auto` o `nlayout` tornano alla modalità automatica.

## Altezza Spell attivi / Speedwalk

La colonna destra è divisa verticalmente tra "Spell attivi" (in alto) e "Speedwalk" (in basso), con
una barra divisoria visibile tra i due. Non essendoci un modo affidabile, nella API Lua di Mudlet,
per intercettare il trascinamento del mouse su quella barra, la regolazione si fa con un comando:
`nheights <percentuale>` imposta quanto della colonna va a "Spell attivi" (10–90, default 40; il
resto va a "Speedwalk"). Esempio: `nheights 60` dà il 60% a "Spell attivi" e il 40% a "Speedwalk".

## Bordo nero a sinistra

Questo package non ha mai usato il bordo sinistro (solo quello destro). Se lo vedevi comunque
comparire, era quasi certamente un residuo lasciato da un package precedente (es.
`nebbie-play-all`): i bordi sono un'impostazione del profilo Mudlet, non di uno script, quindi
disinstallare un package non li azzera da solo. Da questa versione il pannello azzera esplicitamente
il bordo sinistro (`setBorderLeft(0)`) ad ogni avvio, indipendentemente da chi l'avesse impostato in
precedenza. Se dovesse persistere anche dopo l'aggiornamento, prova un riavvio completo di Mudlet
(non solo un reload del profilo): potrebbe trattarsi di un widget creato in una sessione precedente
ancora aperta, che non persiste comunque tra riavvii.
