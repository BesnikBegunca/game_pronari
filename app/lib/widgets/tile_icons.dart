import 'package:flutter/material.dart';
import 'package:pronari_engine/pronari_engine.dart';

import '../theme.dart';

/// Ikona për çdo fushë (Material Icons, të gatshme në iOS pa asete shtesë).
const Map<String, IconData> tileIcons = {
  'start': Icons.keyboard_double_arrow_left,
  'jail': Icons.lock_outline,
  'coffee': Icons.coffee,
  'police': Icons.local_police_outlined,
  'chance': Icons.help_outline,
  'chest': Icons.inventory_2_outlined,
  'tax': Icons.payments_outlined,
  'diamond': Icons.diamond_outlined,
  'bus': Icons.directions_bus,
  'train': Icons.train,
  'road': Icons.add_road,
  'plane': Icons.flight,
  'bolt': Icons.bolt,
  'drop': Icons.water_drop_outlined,
  'peak': Icons.landscape,
  'ski': Icons.downhill_skiing,
  'rivers': Icons.merge_type,
  'factory': Icons.factory_outlined,
  'wheat': Icons.grass,
  'grapes': Icons.wine_bar_outlined,
  'oak': Icons.park_outlined,
  'lake': Icons.water,
  'bridge': Icons.architecture,
  'barn': Icons.agriculture,
  'sunflower': Icons.local_florist_outlined,
  'pickaxe': Icons.construction,
  'apple': Icons.eco_outlined,
  'clock': Icons.access_time,
  'rails': Icons.tram,
  'mountains': Icons.terrain,
  'castle': Icons.castle,
  'column': Icons.account_balance_outlined,
  'block': Icons.apartment,
  'sunhill': Icons.wb_sunny_outlined,
  'villa': Icons.villa,
  'skyline': Icons.location_city,
};

IconData iconForTile(Tile t) => tileIcons[t.icon] ?? Icons.place_outlined;

Color tileBackground(Tile t) {
  switch (t.type) {
    case TileType.go:
    case TileType.jail:
    case TileType.parking:
    case TileType.goToJail:
      return const Color(0xFFFCE7B0);
    case TileType.chance:
      return const Color(0xFFFDEBD8);
    case TileType.chest:
      return const Color(0xFFE3F1F8);
    case TileType.station:
      return const Color(0xFFECEFF3);
    default:
      return const Color(0xFFFBF8F1);
  }
}

Color tileInk(Tile t) {
  switch (t.type) {
    case TileType.chance:
      return const Color(0xFF8A4A0F);
    case TileType.chest:
      return const Color(0xFF1E5675);
    case TileType.utility:
      return t.icon == 'bolt' ? const Color(0xFFC98A00) : const Color(0xFF2A7FB8);
    default:
      return AppColors.paperInk;
  }
}

Color? groupColor(Tile t) => t.type == TileType.property ? AppColors.groups[t.group] : null;
