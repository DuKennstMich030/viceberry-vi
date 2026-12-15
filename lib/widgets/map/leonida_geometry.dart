// GENERATED geometry for the Leonida atlas (0-1000 map space).
import 'dart:ui';

class LeonidaDistrict {
  const LeonidaDistrict(this.id, this.name, this.center, this.zoomBoost);
  final String id;
  final String name;
  final Offset center;
  final double zoomBoost;
}

class LeonidaGeometry {
  const LeonidaGeometry._();

  static const List<Offset> mainland = <Offset>[Offset(-700, -700), Offset(660, -700), Offset(655, -80), Offset(668, 20), Offset(640, 90), Offset(662, 150), Offset(632, 205), Offset(650, 262), Offset(622, 318), Offset(640, 365), Offset(600, 395), Offset(560, 425), Offset(540, 470), Offset(552, 515), Offset(585, 545), Offset(610, 585), Offset(602, 640), Offset(625, 690), Offset(598, 745), Offset(578, 790), Offset(540, 835), Offset(470, 862), Offset(400, 838), Offset(330, 868), Offset(250, 850), Offset(170, 878), Offset(90, 858), Offset(-700, 880)];
  static const List<Offset> barrierNorth = <Offset>[Offset(700, 50), Offset(735, 40), Offset(768, 92), Offset(760, 170), Offset(774, 240), Offset(764, 310), Offset(776, 380), Offset(762, 450), Offset(772, 520), Offset(752, 578), Offset(718, 565), Offset(706, 490), Offset(722, 420), Offset(702, 350), Offset(718, 280), Offset(700, 210), Offset(716, 140), Offset(698, 95)];
  static const List<Offset> barrierSouth = <Offset>[Offset(690, 630), Offset(728, 608), Offset(750, 664), Offset(742, 742), Offset(708, 805), Offset(676, 772), Offset(684, 690)];
  static const List<Offset> starfish = <Offset>[Offset(585, 455), Offset(610, 432), Offset(648, 436), Offset(670, 466), Offset(662, 500), Offset(625, 512), Offset(594, 492)];
  static const List<List<Offset>> keys = <List<Offset>>[
    <Offset>[Offset(617, 885), Offset(614, 893), Offset(609, 902), Offset(594, 907), Offset(580, 912), Offset(569, 910), Offset(565, 904), Offset(563, 897), Offset(574, 890), Offset(585, 882), Offset(599, 880), Offset(609, 881)],
    <Offset>[Offset(552, 915), Offset(553, 923), Offset(538, 932), Offset(524, 938), Offset(507, 943), Offset(491, 943), Offset(487, 935), Offset(491, 926), Offset(497, 917), Offset(516, 912), Offset(534, 906), Offset(544, 910)],
    <Offset>[Offset(480, 939), Offset(477, 946), Offset(469, 953), Offset(455, 960), Offset(440, 959), Offset(426, 958), Offset(419, 952), Offset(424, 944), Offset(434, 936), Offset(450, 933), Offset(464, 932), Offset(476, 934)],
    <Offset>[Offset(417, 953), Offset(412, 960), Offset(401, 966), Offset(387, 970), Offset(372, 969), Offset(362, 965), Offset(354, 959), Offset(358, 951), Offset(371, 946), Offset(385, 942), Offset(400, 942), Offset(414, 945)],
    <Offset>[Offset(352, 966), Offset(344, 974), Offset(336, 982), Offset(317, 981), Offset(300, 982), Offset(285, 978), Offset(285, 970), Offset(286, 962), Offset(301, 957), Offset(315, 952), Offset(334, 953), Offset(346, 959)],
    <Offset>[Offset(279, 973), Offset(271, 979), Offset(262, 985), Offset(246, 986), Offset(231, 985), Offset(220, 979), Offset(213, 973), Offset(217, 966), Offset(231, 962), Offset(246, 959), Offset(259, 963), Offset(273, 966)],
    <Offset>[Offset(209, 973), Offset(207, 981), Offset(192, 985), Offset(175, 983), Offset(159, 980), Offset(146, 974), Offset(148, 967), Offset(149, 960), Offset(163, 958), Offset(177, 958), Offset(191, 961), Offset(206, 965)],
    <Offset>[Offset(135, 960), Offset(131, 965), Offset(121, 968), Offset(107, 969), Offset(96, 962), Offset(85, 957), Offset(82, 949), Offset(85, 943), Offset(97, 940), Offset(113, 941), Offset(125, 947), Offset(134, 953)],
  ];
  static const List<List<Offset>> islets = <List<Offset>>[
    <Offset>[Offset(834, 124), Offset(829, 128), Offset(820, 129), Offset(811, 125), Offset(805, 119), Offset(806, 112), Offset(815, 111), Offset(825, 113), Offset(833, 118)],
    <Offset>[Offset(848, 211), Offset(843, 214), Offset(834, 213), Offset(827, 206), Offset(827, 199), Offset(833, 196), Offset(842, 198), Offset(847, 204)],
    <Offset>[Offset(812, 864), Offset(805, 870), Offset(792, 871), Offset(778, 867), Offset(771, 860), Offset(773, 853), Offset(783, 851), Offset(796, 851), Offset(804, 857)],
    <Offset>[Offset(852, 790), Offset(849, 795), Offset(840, 797), Offset(831, 795), Offset(828, 790), Offset(831, 785), Offset(840, 783), Offset(849, 785)],
    <Offset>[Offset(669, 612), Offset(665, 615), Offset(659, 616), Offset(652, 613), Offset(651, 608), Offset(654, 605), Offset(661, 604), Offset(667, 607)],
  ];
  static const List<List<Offset>> bridges = <List<Offset>>[
    <Offset>[Offset(590, 402), Offset(650, 382), Offset(712, 364)],
    <Offset>[Offset(598, 572), Offset(650, 580), Offset(716, 570)],
    <Offset>[Offset(550, 472), Offset(588, 472)],
    <Offset>[Offset(664, 472), Offset(704, 482)],
    <Offset>[Offset(690, 640), Offset(655, 628), Offset(612, 615)],
    <Offset>[Offset(540, 835), Offset(590, 885), Offset(520, 925), Offset(450, 944), Offset(380, 956), Offset(310, 969), Offset(245, 973), Offset(175, 971), Offset(110, 953)],
  ];
  static const List<List<Offset>> highways = <List<Offset>>[
    <Offset>[Offset(380, -200), Offset(400, 0), Offset(430, 150), Offset(470, 260), Offset(480, 380), Offset(470, 480), Offset(490, 580), Offset(510, 700), Offset(490, 800), Offset(470, 850)],
    <Offset>[Offset(-100, 300), Offset(80, 330), Offset(220, 300), Offset(350, 360), Offset(480, 380), Offset(590, 402)],
    <Offset>[Offset(-100, 610), Offset(60, 600), Offset(200, 640), Offset(330, 600), Offset(490, 580), Offset(598, 572)],
    <Offset>[Offset(735, 60), Offset(748, 150), Offset(742, 240), Offset(752, 330), Offset(745, 420), Offset(748, 500), Offset(740, 560)],
  ];
  static const List<List<Offset>> mainRoads = <List<Offset>>[
    <Offset>[Offset(120, 100), Offset(240, 160), Offset(330, 200), Offset(430, 150)],
    <Offset>[Offset(100, 480), Offset(230, 450), Offset(350, 430), Offset(470, 430)],
    <Offset>[Offset(250, 720), Offset(350, 700), Offset(430, 740), Offset(490, 800)],
    <Offset>[Offset(520, 420), Offset(530, 500), Offset(560, 560), Offset(598, 572)],
    <Offset>[Offset(150, 760), Offset(250, 720)],
    <Offset>[Offset(300, 200), Offset(310, 300), Offset(350, 360)],
    <Offset>[Offset(540, 600), Offset(590, 640), Offset(560, 720), Offset(520, 780)],
    <Offset>[Offset(715, 110), Offset(722, 200), Offset(712, 290), Offset(728, 400), Offset(722, 480)],
    <Offset>[Offset(480, 260), Offset(560, 270), Offset(630, 240)],
  ];
  static const List<List<Offset>> piers = <List<Offset>>[
    <Offset>[Offset(603, 592), Offset(640, 592)],
    <Offset>[Offset(604, 618), Offset(646, 618)],
    <Offset>[Offset(606, 644), Offset(636, 644)],
    <Offset>[Offset(609, 668), Offset(650, 668)],
    <Offset>[Offset(604, 700), Offset(634, 700)],
  ];
  static const List<List<Offset>> docks = <List<Offset>>[
    <Offset>[Offset(572, 458), Offset(572, 430)],
    <Offset>[Offset(630, 512), Offset(630, 534)],
  ];
  static const List<List<Offset>> rivers = <List<Offset>>[
    <Offset>[Offset(120, 600), Offset(190, 640), Offset(260, 690), Offset(320, 740), Offset(335, 800), Offset(350, 866)],
    <Offset>[Offset(260, 690), Offset(340, 670), Offset(420, 690), Offset(465, 750), Offset(470, 860)],
    <Offset>[Offset(200, 520), Offset(290, 520), Offset(380, 560), Offset(450, 590), Offset(530, 600), Offset(604, 606)],
    <Offset>[Offset(140, 700), Offset(200, 760), Offset(240, 820), Offset(250, 852)],
    <Offset>[Offset(380, 560), Offset(400, 640), Offset(430, 690)],
  ];
  static const List<List<Offset>> swamps = <List<Offset>>[
    <Offset>[Offset(150, 560), Offset(230, 570), Offset(280, 610), Offset(250, 660), Offset(170, 650)],
    <Offset>[Offset(330, 720), Offset(400, 720), Offset(440, 780), Offset(400, 820), Offset(340, 800)],
    <Offset>[Offset(180, 760), Offset(240, 770), Offset(260, 820), Offset(200, 830)],
    <Offset>[Offset(300, 580), Offset(380, 600), Offset(400, 650), Offset(330, 660)],
  ];

  static const List<LeonidaDistrict> districts = <LeonidaDistrict>[
    LeonidaDistrict('vice_beach', 'Vice Beach', Offset(735, 180), 1.7),
    LeonidaDistrict('ocean_drive', 'Ocean Drive', Offset(738, 430), 1.7),
    LeonidaDistrict('downtown_vice', 'Downtown Vice', Offset(465, 475), 1.6),
    LeonidaDistrict('port_vice', 'Vice Port', Offset(540, 655), 1.7),
    LeonidaDistrict('starfish_island', 'Starfish Island', Offset(627, 472), 2.6),
    LeonidaDistrict('grassrivers', 'Grassrivers', Offset(300, 690), 1.3),
    LeonidaDistrict('ambrosia', 'Ambrosia', Offset(285, 200), 1.3),
    LeonidaDistrict('leonida_keys', 'Leonida Keys', Offset(350, 950), 1.5),
  ];
}
