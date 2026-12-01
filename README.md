# Serre RTOS — application iOS (Bluetooth Low Energy)

Application iPhone (SwiftUI + CoreBluetooth) qui pilote la serre automatisée ESP32 en Bluetooth Low Energy, sans Wi-Fi : le téléphone garde sa connexion Internet habituelle.

- **Cible** : iPhone, iOS 16 ou plus récent.
- **Firmware associé** : dossier `Serre_RTOS` (module `ble_server.cpp`).
- **Compilation** : GitHub Actions, sur un Mac fourni par GitHub. Aucun Mac n'est nécessaire.
- **Installation** : appdb, qui signe l'IPA avec le compte Apple Developer.

## Fonctions
- Connexion automatique à la carte « Serre RTOS », avec reconnexion si elle sort de portée.
- Température et humidité du sol en direct (1 mesure par seconde), état de la pompe et du ventilateur.
- Bascule AUTO / MANUEL.
- Consignes avec boutons − / + et préréglages. Mêmes bornes que le firmware : 15–35 °C par pas de 1 °C, 20–80 % par pas de 5 %.
- Commandes directes de la pompe et du ventilateur en MANUEL.
- Arrêt d'urgence, disponible dans les deux modes.
- Graphiques des 5 dernières minutes, tensions ADC brutes, temps de fonctionnement de l'ESP32.

## Structure
```text
App_iOS/
├── project.yml                     # Description du projet pour XcodeGen
├── .github/workflows/build-ipa.yml # Compilation automatique -> SerreRTOS.ipa
└── SerreRTOS/
    ├── SerreRTOSApp.swift          # Point d'entrée
    ├── BLEManager.swift            # Connexion BLE, réception de l'état, envoi des commandes
    ├── SerreProtocol.swift         # UUID, format des trames, bornes des consignes
    ├── ContentView.swift           # Interface
    └── Assets.xcassets             # Icône
```

## Protocole Bluetooth (identique à `Serre_RTOS/ble_server.h`)
| Élément | UUID | Accès |
| :--- | :--- | :--- |
| Service | `a6cf0001-dc14-434b-a518-53fca24dc156` | — |
| État | `a6cf0002-dc14-434b-a518-53fca24dc156` | Lecture + notification, 16 octets |
| Commande | `a6cf0003-dc14-434b-a518-53fca24dc156` | Écriture, 1 à 2 octets |

**Trame d'état** (little-endian) :

| Octets | Contenu |
| :--- | :--- |
| 0 | Version (1) |
| 1-2 | Température × 10 (int16, °C) |
| 3-4 | Humidité × 10 (uint16, %) |
| 5 | Consigne de température (°C) |
| 6 | Consigne d'humidité (%) |
| 7 | Indicateurs : bit 0 AUTO, bit 1 pompe, bit 2 ventilateur, bit 3 cible humidité, bit 4 mesures valides |
| 8-9 | Tension TMP235 (mV) |
| 10-11 | Tension du capteur d'humidité (mV) |
| 12-15 | Temps de fonctionnement (s) |

**Commandes** : octet 0 = code, octet 1 = valeur.

| Code | Valeur | Effet |
| :--- | :--- | :--- |
| `0x01` | 0/1 | Mode MANUEL / AUTO |
| `0x02` | °C | Consigne de température |
| `0x03` | % | Consigne d'humidité |
| `0x04` | 0/1 | Pompe ; passe en MANUEL si nécessaire |
| `0x05` | 0/1 | Ventilateur ; passe en MANUEL si nécessaire |
| `0x06` | — | Arrêt d'urgence |
| `0x07` | 0/1 | Cible affichée par l'étoile du LCD (température / humidité) |

## Compiler l'IPA avec GitHub Actions
1. Chaque push sur `main` lance la compilation. Pour la relancer à la main : onglet **Actions** > **Compilation IPA** > **Run workflow**. Elle dure environ 5 à 10 minutes.
2. Une fois la compilation réussie, ouvre l'exécution et télécharge l'artefact **SerreRTOS-ipa** : c'est un zip qui contient `SerreRTOS.ipa`.

L'IPA produite n'est **pas signée**.

## Installer avec appdb
1. Sur l'iPhone relié à appdb, importe `SerreRTOS.ipa` dans tes IPA personnelles (« My apps (ipa files) »).
2. Lance l'installation : appdb signe l'application avec ton compte Apple Developer.
3. Au premier lancement, autorise le Bluetooth.

## Utilisation et limites
- La carte annonce le nom **Serre RTOS**. L'application la trouve et s'y connecte seule.
- Un seul téléphone à la fois : la carte arrête de s'annoncer pendant une connexion et reprend après la déconnexion.
- Portée de l'ordre de 10 m en intérieur.
- Sans l'application, l'appli gratuite **nRF Connect** permet de tester le firmware : lire la caractéristique État ou écrire une commande, par exemple `04 01` pour allumer la pompe.
