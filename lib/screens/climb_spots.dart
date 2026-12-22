// Written by tool/climb_art/make_climb.py with assets/climb/mountain.png: do not edit.
import 'dart:ui' show Offset;

/// mountain.png's width over its height.
const kClimbAspect = 1.3213;

/// Where people stand on each layer (front right to front left), the sea's edge
/// (right, front, left, back) and the Lantern's light, as fractions of the picture.
const kClimbSpots = <String, List<Offset>>{
  'shore': [Offset(0.8187, 0.743), Offset(0.7278, 0.8064), Offset(0.6176, 0.8442), Offset(0.4996, 0.8656), Offset(0.3742, 0.8605), Offset(0.2653, 0.8123), Offset(0.1813, 0.7426)],
  'meadow': [Offset(0.7762, 0.6498), Offset(0.6979, 0.7054), Offset(0.6072, 0.7491), Offset(0.4996, 0.7746), Offset(0.3898, 0.754), Offset(0.297, 0.7094), Offset(0.2249, 0.649)],
  'woods': [Offset(0.7303, 0.5463), Offset(0.6719, 0.5993), Offset(0.5915, 0.6337), Offset(0.4996, 0.644), Offset(0.4116, 0.6256), Offset(0.3367, 0.5903), Offset(0.268, 0.5469)],
  'river': [Offset(0.7035, 0.5204), Offset(0.6436, 0.5593), Offset(0.576, 0.5873), Offset(0.4996, 0.5949), Offset(0.4254, 0.5827), Offset(0.352, 0.5629), Offset(0.295, 0.5207)],
  'hills': [Offset(0.6643, 0.4172), Offset(0.6188, 0.4513), Offset(0.5631, 0.475), Offset(0.4996, 0.486), Offset(0.4342, 0.4795), Offset(0.374, 0.4575), Offset(0.3303, 0.4196)],
  'mtn': [Offset(0.6101, 0.309), Offset(0.5802, 0.331), Offset(0.544, 0.3502), Offset(0.4996, 0.3515), Offset(0.4554, 0.3498), Offset(0.415, 0.3357), Offset(0.39, 0.3084)],
  'cloud': [Offset(0.5576, 0.2181), Offset(0.5389, 0.2247), Offset(0.5202, 0.2313), Offset(0.4996, 0.231), Offset(0.4797, 0.2292), Offset(0.4628, 0.2214), Offset(0.4443, 0.2157)],
  'peak': [Offset(0.5418, 0.1626), Offset(0.4996, 0.1697), Offset(0.4593, 0.1612)],
  'sea': [Offset(1.0, 0.6192), Offset(0.4996, 0.9926), Offset(-0.0007, 0.6192), Offset(0.4996, 0.2459)],
  'lantern': [Offset(0.4996, 0.0387)],
};
