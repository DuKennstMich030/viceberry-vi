import 'package:flutter/material.dart';

class DistrictDossierData {
  const DistrictDossierData({
    required this.tagline,
    required this.accent,
    required this.icon,
    required this.atmosphere,
    required this.characters,
    required this.secrets,
    required this.activities,
    required this.vehicles,
  });

  final String tagline;
  final Color accent;
  final IconData icon;
  final String atmosphere;
  final List<String> characters;
  final List<String> secrets;
  final List<String> activities;
  final List<String> vehicles;
}

const Map<String, DistrictDossierData> kDistrictDossiers = {
  'vice_beach': DistrictDossierData(
    tagline: 'Neon, Rollerblades und Sonnenöl',
    accent: Color(0xFFFF4FA3),
    icon: Icons.beach_access,
    atmosphere:
        'Die Promenade pulsiert bis zum Morgengrauen: Neonreklamen spiegeln '
        'sich im nassen Sand, Skater drängen sich durch Touristen, und aus '
        'jedem zweiten Café dröhnt Synthwave.',
    characters: [
      'Lucia & Jason – Stammgäste an den Strandbars',
      'Influencer-Schwärme, die im Einsatz-Ticker posten',
    ],
    secrets: [
      'Unter dem Pier versteckt sich oft ein Bargeld-Päckchen.',
      'Nachts lohnt der Blick zu den Dächern der Hotels.',
    ],
    activities: [
      'Strand-Sprints und Jetski-Rennen',
      'Fotospots für den 100-%-Fortschritt',
      'Ruhige Beute bei Straßenhändlern',
    ],
    vehicles: ['Cabrio-Supersportwagen', 'Jetski', 'Strand-Quad'],
  ),
  'ocean_drive': DistrictDossierData(
    tagline: 'Art-déco-Fassaden und Luxus-Hotels',
    accent: Color(0xFF29D3FF),
    icon: Icons.hotel,
    atmosphere:
        'Pastellfarbene Art-déco-Hotels, Valet-Parker und glänzende '
        'Sportwagen: Ocean Drive ist Leonidas Schaufenster – und ein '
        'beliebter Treffpunkt für Gangster mit Geschmack.',
    characters: [
      'Hotel-Concierges mit Insiderwissen',
      'Reiche Sammler, die seltene Wagen horten',
    ],
    secrets: [
      'Tiefgaragen führen manchmal zu seltenen Fahrzeugen.',
      'Auf den Hoteldächern liegen versteckte Sammelobjekte.',
    ],
    activities: [
      'Cruisen entlang der Strandpromenade',
      'Fahrzeugdiebstähle für die Taktik-Werkstatt',
      'Nächtliche Straßenrennen',
    ],
    vehicles: ['Supersportwagen', 'Muscle-Car', 'Luxus-Limousine'],
  ),
  'downtown_vice': DistrictDossierData(
    tagline: 'Glas, Beton und schmutzige Deals',
    accent: Color(0xFFB388FF),
    icon: Icons.location_city,
    atmosphere:
        'Zwischen Wolkenkratzern und Banktürmen wird in Hinterzimmern über '
        'Millionen verhandelt. Tagsüber Anzugträger, nachts Wachposten und '
        'Sirenen.',
    characters: [
      'Banker und Broker der Leonida Exchange',
      'Bewaffnete Geldtransporter-Fahrer',
    ],
    secrets: [
      'Banktresore bieten Safe-Codes und hohe Beute.',
      'Baukräne sind Aussichtspunkte mit Bonus-Sammelobjekten.',
    ],
    activities: [
      'Heist-Vorbereitung und Auskundschaften',
      'Safe-Knacker-Missionen',
      'Verfolgungsjagden durch das Straßenraster',
    ],
    vehicles: ['Schneller Viertürer', 'Motorrad', 'Gepanzerter Transporter'],
  ),
  'port_vice': DistrictDossierData(
    tagline: 'Container, Docks und Schmuggel',
    accent: Color(0xFFFFB74D),
    icon: Icons.directions_boat,
    atmosphere:
        'Salzige Luft, rostige Kräne und das Quietschen von Containern. Im '
        'Hafen werden Waren – und manchmal Menschen – ohne Fragen bewegt.',
    characters: [
      'Dockarbeiter mit losem Mundwerk',
      'Schmuggler, die Boote nachts beladen',
    ],
    secrets: [
      'Containerstapel verbergen Waffenkisten.',
      'Am Ende der Piers liegen Taucher-Schätze.',
    ],
    activities: [
      'Boots-Missionen und Schmuggelfahrten',
      'Frachter-Heists',
      'Waffenkauf bei Ammu-Nation-Kurieren',
    ],
    vehicles: ['Schnellboot', 'Lastwagen', 'Helikopter'],
  ),
  'starfish_island': DistrictDossierData(
    tagline: 'Villen, Partys und Panoramablick',
    accent: Color(0xFF00E5A8),
    icon: Icons.stars,
    atmosphere:
        'Eine abgeriegelte Insel voller Luxusvillen. Hinter Pools und '
        'Palmen feiern Prominente, während private Sicherheitsdienste die '
        'Brücke im Auge behalten.',
    characters: [
      'Villenbesitzer mit dunkler Vergangenheit',
      'Private Wachdienste',
    ],
    secrets: [
      'Gästehäuser enthalten verstecktes Bargeld.',
      'Nachts sind die Tore schwächer bewacht.',
    ],
    activities: [
      'Einbrüche und Luxus-Heists',
      'Helikopter-Landungen auf Villendächern',
      'Partys mit Bonus-Ereignissen',
    ],
    vehicles: ['Helikopter', 'Luxus-Yacht', 'Cabrio'],
  ),
  'grassrivers': DistrictDossierData(
    tagline: 'Sumpf, Alligatoren und Schwarzbrenner',
    accent: Color(0xFF8BC34A),
    icon: Icons.grass,
    atmosphere:
        'Schilf, Nebel und das Brummen von Luftkissenbooten: Im Sumpf von '
        'Grassrivers gelten andere Regeln. Fremde werden misstrauisch '
        'beäugt, Gesetz ist ein dehnbarer Begriff.',
    characters: [
      'Sumpfbewohner und Schwarzbrenner',
      'Alligator-Jäger auf Luftkissenbooten',
    ],
    secrets: [
      'Versteckte Hütten tief im Schilf.',
      'Alte Wracks mit überraschender Beute.',
    ],
    activities: [
      'Sumpf-Jagd und Bootsrennen',
      'Offroad-Touren',
      'Verstecke für Fahndungslevel-Flucht',
    ],
    vehicles: ['Luftkissenboot', 'Offroader', 'Quad'],
  ),
  'ambrosia': DistrictDossierData(
    tagline: 'Vorstadt, Felder und Landstraßen',
    accent: Color(0xFFFFD54F),
    icon: Icons.agriculture,
    atmosphere:
        'Weite Felder, einsame Tankstellen und Wohnwagenparks. In Ambrosia '
        'passiert wenig – genug Ruhe, damit sich Verbrecher in Frieden '
        'verstecken können.',
    characters: [
      'Farmer mit Schrotflinten',
      'Trucker auf der Durchreise',
    ],
    secrets: [
      'Scheunen verbergen Oldtimer.',
      'Feldwege führen zu abgelegenen Schätzen.',
    ],
    activities: [
      'Ruhige Überlandfahrten',
      'Fahrzeug-Sammlung',
      'Versteck für niedrige Fahndungslevel',
    ],
    vehicles: ['Muscle-Car', 'Pick-up', 'Dirt-Bike'],
  ),
  'leonida_keys': DistrictDossierData(
    tagline: 'Inselkette mit Palmen und Piraten',
    accent: Color(0xFF4DD0E1),
    icon: Icons.sailing,
    atmosphere:
        'Eine Perlenkette aus Mini-Inseln, verbunden durch einen einzigen '
        'Highway. Türkises Wasser, Angler und Tauchschiffe – und wer weiß, '
        'was auf den einsamen Atollen vergraben liegt.',
    characters: [
      'Angler und Tauchlehrer',
      'Aussteiger, die für immer bleiben',
    ],
    secrets: [
      'Unterwasser-Wracks mit Beute.',
      'Geheime Anlegestellen auf den kleinsten Inseln.',
    ],
    activities: [
      'Tauchen und Schnorcheln',
      'Insel-Hopping per Boot oder Helikopter',
      'Schatzsuche',
    ],
    vehicles: ['Boot', 'Wasserflugzeug', 'Helikopter'],
  ),
};

Future<void> showDistrictDossier(
  BuildContext context, {
  required String districtId,
  required String name,
  required int pinCount,
  VoidCallback? onShowOnMap,
}) {
  final data = kDistrictDossiers[districtId];
  if (data == null) return Future<void>.value();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _DossierSheet(
      name: name,
      data: data,
      pinCount: pinCount,
      onShowOnMap: onShowOnMap,
    ),
  );
}

class _DossierSheet extends StatelessWidget {
  const _DossierSheet({
    required this.name,
    required this.data,
    required this.pinCount,
    this.onShowOnMap,
  });

  final String name;
  final DistrictDossierData data;
  final int pinCount;
  final VoidCallback? onShowOnMap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DraggableScrollableSheet(
      initialChildSize: 0.62,
      minChildSize: 0.35,
      maxChildSize: 0.92,
      expand: false,
      builder: (ctx, scroll) {
        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.alphaBlend(
                  data.accent.withValues(alpha: 0.22),
                  const Color(0xFF12121C),
                ),
                const Color(0xFF0B0B12),
              ],
            ),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border.all(color: data.accent.withValues(alpha: 0.5)),
          ),
          child: ListView(
            controller: scroll,
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              28 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: data.accent.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: data.accent),
                    ),
                    child: Icon(data.icon, color: Colors.white),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Bezirks-Dossier · $name',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          data.tagline,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: data.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                data.atmosphere,
                style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
              ),
              const SizedBox(height: 8),
              Text(
                '$pinCount Pins in diesem Bezirk',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: Colors.white60,
                ),
              ),
              _section(context, 'Charaktere', Icons.people_alt_outlined,
                  data.characters),
              _section(context, 'Geheimnisse', Icons.visibility_outlined,
                  data.secrets),
              _section(context, 'Aktivitäten', Icons.flag_outlined,
                  data.activities),
              _section(context, 'Empfohlene Fahrzeuge',
                  Icons.directions_car_outlined, data.vehicles),
              const SizedBox(height: 18),
              if (onShowOnMap != null)
                FilledButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    onShowOnMap!();
                  },
                  icon: const Icon(Icons.my_location),
                  label: const Text('Auf der Karte zeigen'),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _section(
    BuildContext context,
    String title,
    IconData icon,
    List<String> items,
  ) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: data.accent),
              const SizedBox(width: 8),
              Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(left: 26, top: 3),
              child: Text('• $item', style: theme.textTheme.bodyMedium),
            ),
        ],
      ),
    );
  }
}
