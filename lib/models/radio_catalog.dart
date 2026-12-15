import 'package:flutter/material.dart';

enum ViceFmStation {
  flashFm,
  emotion983,
  vRock,
  fever105,
  viceWave,
}

class ViceFmTrack {
  const ViceFmTrack(this.title, this.artist, this.vibe);

  final String title;
  final String artist;
  final String vibe;
}

extension ViceFmStationX on ViceFmStation {
  List<ViceFmTrack> get playlist => switch (this) {
        ViceFmStation.flashFm => const [
            ViceFmTrack('Sunset Drive', 'Coral Static', 'Warm Synth-Pop · 118 BPM'),
            ViceFmTrack('Palm Tree Heartbeat', 'The Pastel Hours', 'Retro Gloss · 112 BPM'),
            ViceFmTrack('Ocean Ave 1986', 'Miami Mirage', 'Neon Funk · 124 BPM'),
            ViceFmTrack('Last Call, First Light', 'Lucy & The Lasers', 'Dreamy Pop · 108 BPM'),
          ],
        ViceFmStation.emotion983 => const [
            ViceFmTrack('Hold the Skyline', 'Velvet Harbor', 'Power-Ballade · 72 BPM'),
            ViceFmTrack('Tears in Turbo', 'Dana Crest', 'Soft Synth · 80 BPM'),
            ViceFmTrack('Midnight Promise', 'Heartline 84', 'Slow Burn · 68 BPM'),
            ViceFmTrack('Rain on Collins Ave', 'Silk Cassette', 'Analog Strings · 74 BPM'),
          ],
        ViceFmStation.vRock => const [
            ViceFmTrack('Burnout Boulevard', 'Iron Flamingo', 'Riff-Gewitter · 146 BPM'),
            ViceFmTrack('Dust & Chrome', 'Gator Highway', 'Southern Rock · 132 BPM'),
            ViceFmTrack('Thunder in the Everglades', 'Black Marlin', 'Stadium Rock · 138 BPM'),
            ViceFmTrack('Eleven', 'The Amp Bandits', 'Garage Punk · 160 BPM'),
          ],
        ViceFmStation.fever105 => const [
            ViceFmTrack('Glitterball Getaway', 'Disco Duchess', 'Disco-Bass · 122 BPM'),
            ViceFmTrack('Saturday Night Siren', 'Funk Patrol', 'Groove · 116 BPM'),
            ViceFmTrack('Platform Shoes', 'Mirrorball Mike', 'Strings & Clap · 120 BPM'),
            ViceFmTrack('Boogie at Gunpoint', 'Velour Gang', 'Funk-Heist · 114 BPM'),
          ],
        ViceFmStation.viceWave => const [
            ViceFmTrack('Neon Tide', 'Kairo Vektor', 'Dark Synthwave · 100 BPM'),
            ViceFmTrack('Afterglow Protocol', 'Static Lotus', 'Electro · 126 BPM'),
            ViceFmTrack('Chrome Horizon', 'Nova Pulse', 'Outrun · 132 BPM'),
            ViceFmTrack('4 AM Harbor', 'Glasswave', 'Deep Chill · 96 BPM'),
          ],
      };

  String get title => switch (this) {
        ViceFmStation.flashFm => 'Flash FM',
        ViceFmStation.emotion983 => 'Emotion 98.3',
        ViceFmStation.vRock => 'V-Rock',
        ViceFmStation.fever105 => 'Fever 105',
        ViceFmStation.viceWave => 'Vice Wave',
      };

  String get frequency => switch (this) {
        ViceFmStation.flashFm => '98.4',
        ViceFmStation.emotion983 => '98.3',
        ViceFmStation.vRock => '105.9',
        ViceFmStation.fever105 => '105.0',
        ViceFmStation.viceWave => '91.2',
      };

  String get format => switch (this) {
        ViceFmStation.flashFm => 'SUNSHINE POP',
        ViceFmStation.emotion983 => 'POWER BALLADS',
        ViceFmStation.vRock => 'PURE ROCK',
        ViceFmStation.fever105 => 'DISCO FEVER',
        ViceFmStation.viceWave => 'AFTER-HOURS ELECTRO',
      };

  String get hostLine => switch (this) {
        ViceFmStation.flashFm =>
          'Sonnenuntergang im Rückspiegel, Flash FM auf Anschlag. Bleib dran!',
        ViceFmStation.emotion983 =>
          'Atme tief durch, Leonida. Für diese Nacht gehört die Straße dir.',
        ViceFmStation.vRock =>
          'Motor an, Verstärker auf elf – hier kommt die Nacht in voller Lautstärke.',
        ViceFmStation.fever105 =>
          'Vice City, die Tanzfläche ist überall dort, wo deine Reifen landen.',
        ViceFmStation.viceWave =>
          'Zwischen Neon und Ozean: Du hörst die Frequenz der Nacht.',
      };

  Color get accent => switch (this) {
        ViceFmStation.flashFm => const Color(0xFFFF65C3),
        ViceFmStation.emotion983 => const Color(0xFFFFB2D7),
        ViceFmStation.vRock => const Color(0xFFFF6258),
        ViceFmStation.fever105 => const Color(0xFFFFD35C),
        ViceFmStation.viceWave => const Color(0xFF52E5F2),
      };
}
