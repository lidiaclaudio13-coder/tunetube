# TuneTube — Step 1

App personale simil-Spotify per iPhone e Mac. Catalogo: YouTube.
Nome provvisorio, si cambia in un minuto.

## Cosa fa già

- Ricerca canzoni su YouTube (YouTube Data API v3 ufficiale), con cache locale: ricerche ripetute a quota zero per 7 giorni
- Riproduzione con player ufficiale YouTube sempre visibile
- Coda con avanzamento automatico a fine brano, avanti/indietro
- Preferiti, playlist e ascoltati di recente, salvati in locale sul dispositivo
- Unico progetto SwiftUI per iOS e macOS, nessuna dipendenza esterna

## Limiti noti (imposti da YouTube, non dall'app)

- Su iPhone niente riproduzione in background o a schermo spento
- Niente download offline
- Il video resta visibile: piccolo nella barra, grande quando espandi il player
- Ricerca: quota gratuita circa 99 ricerche al giorno

## 1. Installa Xcode

App Store sul Mac, cerca **Xcode**, installa. È pesante: diversi GB e un po' di tempo.
Al primo avvio accetta la licenza e lascia installare i componenti aggiuntivi.

## 2. Crea il progetto

1. Xcode → **Create New Project**
2. Scheda **Multiplatform** → **App** → Next
3. Product Name: `TuneTube`
4. Interface: **SwiftUI**, Language: **Swift**, Storage: **None**
5. Salva dove vuoi, per esempio in `~/Desktop`
6. Nel progetto appena creato, cancella i file `ContentView.swift` e
   `TuneTubeApp.swift` generati da Xcode (Move to Trash)
7. Trascina dentro Xcode la cartella `TuneTube` di questo ZIP
   (contiene 7 file .swift). Nella finestra che si apre spunta
   **Copy items if needed** e il target TuneTube

## 3. Firma gratuita (Personal Team)

1. Seleziona il progetto TuneTube nella colonna sinistra
2. Scheda **Signing & Capabilities**
3. Spunta **Automatically manage signing**
4. Team: **Add an Account** → accedi col tuo Apple ID → scegli il tuo
   **Personal Team**
5. Se segnala che il Bundle Identifier è già in uso, cambialo in qualcosa
   di unico, per esempio `it.claudio.tunetube`

La firma gratuita dura **7 giorni** su iPhone: scaduta, ricolleghi il
telefono al Mac e premi di nuovo Play in Xcode. Sul Mac non scade.

## 4. Chiave API YouTube (gratis, 5 minuti)

1. Vai su https://console.cloud.google.com e accedi con Google
2. Crea un progetto, per esempio `TuneTube`
3. Menu **API e servizi → Libreria** → cerca **YouTube Data API v3** → **Abilita**
4. **API e servizi → Credenziali → Crea credenziali → Chiave API**
5. Copia la chiave. Non mandarmela in chat: incollala solo nell'app,
   scheda **Impostazioni**

## 5. Avvia

- **Mac**: in alto in Xcode scegli destinazione **My Mac**, premi Play (▶)
- **iPhone**: collega col cavo, sblocca il telefono, fidati del computer,
  scegli il tuo iPhone come destinazione, premi Play.
  La prima volta su iPhone: **Impostazioni → Generali → VPN e gestione
  dispositivi** → autorizza il tuo Apple ID come sviluppatore.

Poi nell'app: Impostazioni → incolla la chiave API → Cerca → cerca una
canzone → tocca un risultato.

## Se Xcode segnala errori

Mandami lo screenshot o copia il testo dell'errore: correggo io e ti rimando
il file completo aggiornato. Questo step non è stato compilato da me:
la mia macchina non ha Xcode, la prima build vera è la tua.
