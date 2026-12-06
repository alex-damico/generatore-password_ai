namespace Backend.Services;

/// <summary>
/// Curated dictionary of common, ASCII-only Italian words for passphrase generation.
/// All entries use lowercase letters (a-z) without accents for cross-platform typing reliability.
/// </summary>
internal static class ItalianWordList
{
    public static readonly string[] Words =
    [
        // Nature, weather & landscape
        "acqua", "alba", "albero", "alpe", "ambra", "arena", "argine", "aria",
        "astro", "aurora", "autunno", "baia", "bosco", "brezza", "brina", "calma",
        "campo", "canale", "cascata", "caverna", "cielo", "cima", "clivo", "colle",
        "collina", "cometa", "corallo", "costa", "cratere", "cresta", "duna", "eclissi",
        "estate", "fiocco", "fiore", "fiume", "foglia", "foresta", "foschia", "fronda",
        "fulmine", "gelo", "ghiaccio", "glicine", "golfo", "grandine", "grotta", "inverno",
        "isola", "lago", "lampo", "lava", "legno", "luce", "luna", "marea",
        "mare", "monte", "muschio", "nebbia", "neve", "nube", "nuvola", "oceano",
        "ombra", "onda", "orizzonte", "pietra", "pioggia", "pianura", "pineta", "polline",
        "prato", "quercia", "radice", "raggio", "ramo", "riva", "roccia", "rugiada",
        "sabbia", "salice", "scoglio", "selva", "seme", "sentiero", "sereno", "sole",
        "sorgente", "spiga", "stella", "stagno", "tempesta", "terra", "tramonto", "tuono",
        "valle", "vento", "verde", "vetta", "vulcano", "zefiro",

        // Animals
        "airone", "alce", "aquila", "balena", "bradipo", "camaleonte", "cammello", "canarino",
        "capra", "capriolo", "castoro", "cavallo", "cervo", "cicogna", "cigno", "cobra",
        "colomba", "coniglio", "corvo", "coyote", "delfino", "elefante", "ermellino", "falco",
        "faraona", "farfalla", "fenice", "foca", "formica", "furetto", "gabbiano", "gatto",
        "gazzella", "geco", "giraffa", "granchio", "grillo", "gufo", "iena", "iguana",
        "koala", "lama", "leone", "lepre", "libellula", "lince", "lucertola", "lupo",
        "marmotta", "medusa", "merlo", "mulo", "nutria", "oca", "orca", "orso",
        "panda", "pantera", "papera", "pavone", "pecora", "pellicano", "pinguino", "polpo",
        "puma", "rana", "riccio", "rondine", "salmone", "scoiattolo", "squalo", "stambecco",
        "struzzo", "tasso", "tigre", "tonno", "topo", "tortora", "trota", "tucano",
        "upupa", "volpe", "zebra",

        // Food, plants & kitchen
        "acero", "acino", "aglio", "albicocca", "alloro", "ananas", "anice", "arancia",
        "avena", "avocado", "banana", "basilico", "betulla", "biscotto", "brioche", "burro",
        "cacao", "calice", "cannella", "carota", "castagna", "cedro", "cece", "ciliegia",
        "cipolla", "cocco", "confetto", "crema", "crostata", "cumino", "dattero", "erba",
        "farina", "farro", "fava", "fico", "finocchio", "focaccia", "fragola", "frumento",
        "frutto", "fungo", "gelato", "girasole", "grano", "lampone", "latte", "lenticchia",
        "limone", "mandorla", "mango", "mela", "melograno", "melone", "menta", "miele",
        "miglio", "mirtillo", "mora", "noce", "oliva", "origano", "orzo", "pane",
        "panna", "papaya", "pasta", "patata", "pepe", "pera", "pesca", "pinolo",
        "pistacchio", "pizza", "polenta", "pomodoro", "prugna", "radicchio", "rapa", "riso",
        "rosmarino", "rucola", "sale", "salvia", "sedano", "sesamo", "sorbetto", "spinacio",
        "susina", "tartufo", "timo", "torta", "vaniglia", "zenzero", "zucca", "zucchero",

        // Objects, home & craft
        "ago", "alambicco", "ancora", "anello", "antenna", "arco", "armadio", "arpa",
        "atlante", "baule", "bilancia", "binocolo", "bussola", "calamaio", "campana", "candela",
        "cappello", "carbone", "carta", "catena", "chiave", "chitarra", "cintura", "clessidra",
        "coltello", "corda", "cornice", "corona", "culla", "cuscino", "dado", "diario",
        "disco", "elmo", "faro", "fiaccola", "fischio", "flauto", "foglio", "forbice",
        "forno", "fune", "gabbia", "gemma", "giacca", "globo", "gomma", "incudine",
        "lampada", "lanterna", "lente", "libro", "liuto", "lucchetto", "maglia", "mappa",
        "martello", "maschera", "matita", "medaglia", "mensola", "moneta", "motore", "nastro",
        "nodo", "occhiale", "ombrello", "orologio", "pala", "palla", "panca", "penna",
        "pennello", "pergamena", "perla", "piatto", "piuma", "porta", "quaderno", "quadro",
        "remo", "rete", "ruota", "sacco", "scala", "scatola", "scettro", "scudo",
        "sedia", "sella", "sigillo", "spada", "specchio", "spilla", "stivale", "tappeto",
        "tazza", "telaio", "tenda", "timone", "torcia", "tromba", "vaso", "vela",
        "vetro", "violino", "zaino",

        // Places, architecture & travel
        "abbazia", "agora", "albergo", "androne", "arcata", "atelier", "atrio",
        "balcone", "banchina", "bastione", "borgo", "bottega", "cabina", "camino", "campanile",
        "cantiere", "cappella", "casa", "casale", "castello", "chiostro", "colonna", "cortile",
        "cupola", "darsena", "dimora", "dogana", "duomo", "edificio", "fabbrica", "fattoria",
        "ferrovia", "fontana", "fortezza", "galleria", "giardino", "hangar", "locanda", "loggia",
        "molo", "mulino", "museo", "nave", "officina", "ospedale", "palazzo", "parco",
        "piazza", "ponte", "portale", "portico", "porto", "rifugio", "rocca", "salone",
        "scuola", "stazione", "strada", "teatro", "tempio", "terrazza", "torre",
        "treno", "tunnel", "veliero", "viale", "vicolo", "villa", "villaggio",

        // Concepts, colors, music & science
        "accordo", "acciaio", "allegro", "amico", "argento", "armonia", "atomo", "avventura",
        "azzurro", "ballata", "bandiera", "bianco", "bronzo", "calore", "canto", "carattere",
        "celeste", "cerchio", "cifra", "codice", "colore", "coraggio", "cosmo", "cristallo",
        "cuore", "danza", "destino", "diamante", "disegno", "dolce", "eco", "energia",
        "enigma", "epoca", "equinozio", "esempio", "favola", "festa", "fibra", "figura",
        "filo", "fioritura", "forma", "fortuna", "forza", "fuoco", "futuro", "galassia",
        "giallo", "gioco", "gioia", "giorno", "giro", "grazia", "grigio", "idea",
        "impronta", "indaco", "inizio", "istante", "leggenda", "linea", "logica", "magia",
        "marmo", "materia", "melodia", "memoria", "merito", "metallo", "metodo", "mistero",
        "misura", "mito", "modulo", "momento", "mondo", "musica", "natura", "nero",
        "nota", "notte", "numero", "ocra", "orbita", "ordine", "oro", "ottone",
        "pace", "parola", "passo", "pensiero", "percorso", "pianeta", "piano", "poema",
        "poesia", "polo", "potere", "premio", "prisma", "progetto", "promessa", "prova",
        "punto", "quarzo", "quiete", "radiazione", "rame", "ricordo", "rima", "risorsa",
        "ritmo", "ritratto", "rosa", "rosso", "rubino", "scena", "scienza", "scintilla",
        "segno", "segreto", "senso", "segnale", "silenzio", "simbolo", "sintesi", "sistema",
        "smeraldo", "sogno", "suono", "storia", "stile", "studio", "talento", "tempo",
        "teorema", "tesoro", "tono", "traccia", "trama", "tregua", "trionfo", "turchese",
        "valore", "vapore", "vettore", "viaggio", "viola", "virtu", "visione", "vita",
        "voce", "volo", "zaffiro"
    ];
}
