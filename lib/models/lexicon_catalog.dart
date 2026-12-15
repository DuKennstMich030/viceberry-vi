import 'package:flutter/material.dart';

class LexiconTopic {
  const LexiconTopic(this.title, this.icon, this.color, this.tips);

  final String title;
  final IconData icon;
  final Color color;
  final List<String> tips;
}

const List<LexiconTopic> lexiconTopics = [
  LexiconTopic(
    'Geld-Farming',
    Icons.attach_money,
    Color(0xFF00E676),
    [
      'Geldtransporter und Banken in Downtown sind die schnellsten Quellen.',
      'Verkaufe gestohlene Fahrzeuge in der Taktik-Werkstatt statt sie zu horten.',
      'Beobachte die Syndikat-Börse nach Story-Ereignissen: '
          'Kurse reagieren auf Nachrichten.',
      'Nutze das Tresortraining – Gewinne landen direkt auf deinem '
          'Crew-Guthaben.',
      'Gib erst Geld für Garage und Arsenal aus, wenn der Heist-Puffer steht.',
    ],
  ),
  LexiconTopic(
    'Fahndungslevel-Tricks',
    Icons.local_police_outlined,
    Color(0xFFFF5252),
    [
      'Wechsle früh das Fahrzeug: Ein neuer Wagen macht dich schwerer '
          'erkennbar.',
      'Sumpf in Grassrivers und die Keys-Brücke bieten gute Verstecke.',
      'Fahre durch Tunnel oder unter Brücken, um Hubschrauber abzuschütteln.',
      'Boote und Jetskis sind auf dem offenen Meer fast nicht zu verfolgen.',
      'Nicht kämpfen, wenn es nicht nötig ist – jeder Schuss erhöht die '
          'Sterne.',
    ],
  ),
  LexiconTopic(
    'Heist-Vorbereitung',
    Icons.account_balance,
    Color(0xFFFFB300),
    [
      'Plane im Heist-Planer erst die Fluchtroute, dann die Crew.',
      'Kundschafte jeden Tresor vorab aus; Wachwechsel sind meist planbar.',
      'Halte ein gepanzertes Fluchtfahrzeug in der Garage bereit.',
      'Nimm Schalldämpfer mit, wenn der Plan leise sein soll.',
      'Teile die Beute immer fest ein – Gier bringt Fahndungssterne.',
    ],
  ),
  LexiconTopic(
    'Safe-Knacker-Profi-Tipps',
    Icons.lock_open,
    Color(0xFF40C4FF),
    [
      'Prüfe zuerst im Codex, ob ein Code bereits bekannt ist.',
      'Achte auf Hinweise in der Umgebung: Poster, Notizen, Kalenderdaten.',
      'Im Vault Cracker immer langsam drehen und auf das Klicken achten.',
      'Notiere dir Fehlversuche, damit du keine Kombination doppelt testest.',
      'Spoiler-Schutz aktiv lassen, wenn du ohne Hinweise spielen willst.',
    ],
  ),
  LexiconTopic(
    '100-%-Checklisten-Strategie',
    Icons.checklist,
    Color(0xFFE040FB),
    [
      'Arbeite nach Region: Ein Bezirk komplett, dann der nächste.',
      'Nutze die Karten-Filter, um nur offene Pins anzuzeigen.',
      'Sammle Fahrzeuge und Waffen parallel, nicht am Ende.',
      'Speichere vor riskanten Aktionen – Rückschritte kosten Zeit.',
      'Gehe am Schluss alle Story-Missionen gegen die Checkliste durch.',
    ],
  ),
];
