import 'package:flutter/material.dart';

enum HubAction {
  map,
  codes,
  checklist,
  saves,
  cheats,
  guides,
  device,
  oledHud,
  viceCustoms,
  viceFm,
  heistPlanner,
  lifeInvader,
  vaultCracker,
  exchange,
  vehicleCatalog,
  arsenal,
  legal,
  lexicon,
}

class HubActionEntry {
  const HubActionEntry(this.action, this.label, this.icon);

  final HubAction action;
  final String label;
  final IconData icon;
}

const List<HubActionEntry> hubActionEntries = [
  HubActionEntry(HubAction.map, 'Karte', Icons.map_outlined),
  HubActionEntry(HubAction.codes, 'Codes & Tresore', Icons.dialpad_outlined),
  HubActionEntry(
    HubAction.checklist,
    'Fortschritt',
    Icons.checklist_outlined,
  ),
  HubActionEntry(
    HubAction.heistPlanner,
    'Einsatzplanung',
    Icons.route_outlined,
  ),
  HubActionEntry(
    HubAction.viceCustoms,
    'Taktik-Werkstatt',
    Icons.build_outlined,
  ),
  HubActionEntry(HubAction.viceFm, 'Funk-Kanal', Icons.radio_outlined),
  HubActionEntry(
    HubAction.lifeInvader,
    'Einsatz-Ticker',
    Icons.feed_outlined,
  ),
  HubActionEntry(
    HubAction.vaultCracker,
    'Tresortraining',
    Icons.lock_outline,
  ),
  HubActionEntry(
    HubAction.exchange,
    'Syndikat-Börse',
    Icons.show_chart_outlined,
  ),
  HubActionEntry(
    HubAction.lexicon,
    'Lexikon',
    Icons.menu_book_outlined,
  ),
];
