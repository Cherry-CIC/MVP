import 'package:cherry_mvp/core/config/app_images.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'listing_choice.dart';

// Original 24 px outlines, shared across departments and item types.
const _outlines = {
  'tops': 'M9 3Q12 8 15 3L19 4L22 10L18 12L17 10V21H7V10L6 12L2 10L5 4Z',
  'shirts': 'M8 3H16L20 5L22 19H18L17 10V21H7V10L6 19H2L4 5Z M8 3L12 8L16 3M12 8V21',
  'knitwear': 'M9 3Q12 7 15 3L19 5L22 18L18 19L17 11V21H7V11L6 19L2 18L5 5Z M7 17H17M8 11L10 13L12 11L14 13L16 11',
  'hoodies':
      'M7 7Q7 2 12 2T17 7L20 8L22 19L18 20L17 14V22H7V14L6 20L2 19L4 8Z M7 7L12 10L17 7M10 10V13M14 10V13M9 19L10 16H14L15 19',
  'dresses': 'M9 2V5Q12 8 15 5V2M8 5L10 10L4 21Q12 23 20 21L14 10L16 5M10 10H14',
  'skirts': 'M8 4H16L21 19Q12 22 3 19Z M7 7H17M10 11L9 20M14 11L15 20',
  'coats': 'M9 3H15L19 5L22 17L18 18L17 12L18 22H6L7 12L6 18L2 17L5 5Z M9 3L12 11L15 3M12 11V22M8 15L10 14M14 14L16 15',
  'jeans': 'M7 2H17L19 22H14L12 10L10 22H5Z M7 5H17M7 9Q10 9 10 5M17 9Q14 9 14 5',
  'trousers': 'M7 2H17L20 22H14L12 9L10 22H4Z M7 5H17M12 5V9',
  'shorts': 'M6 5H18L20 19H14L12 12L10 19H4Z M6 8H18M8 10L6 12M16 10L18 12',
  'jumpsuits': 'M8 2V5Q12 10 16 5V2M7 5L8 11L5 22H10L12 14L14 22H19L16 11L17 5M8 11H16',
  'socks': 'M10 2H19V14L10 21A4 4 0 0 1 5 15L10 11Z M10 6H19M15 17Q13 13 19 11M6 15L10 20',
  'underwear': 'M2 6H22L18 15L14 19H10L6 15Z M3 9H21M4 10Q10 12 10 18M20 10Q14 12 14 18',
  'footwear': 'M3 8Q8 12 10 6L16 12L20 13Q22 14 22 17V19H2V12Z M2 16H22M10 12L12 10M13 13L15 11',
  'suits': 'M8 2H16L20 5L22 19H18L17 12V22H7V12L6 19H2L4 5Z M8 2L12 14L16 2M12 14V22M8 5L6 8L12 14L18 8L16 5',
};

const _symbols = {
  'fiction': '📖',
  'non-fiction': '📚',
  'science-fiction': '🚀',
  'fantasy': '🐉',
  'crime-and-mystery': '🔎',
  'thrillers-and-suspense': '🕵️',
  'romance': '💌',
  'historical': '🏛️',
  'contemporary': '🏙️',
  'literary': '✒️',
  'horror': '👻',
  'adventure': '⛰️',
  'classics': '📜',
  'humour-and-satire': '🎭',
  'dystopian': '🌆',
  'western': '🤠',
  'short-stories': '📓',
  'comics-and-graphic-novels': '💬',
  'manga': '🗯️',
  'poetry-and-plays': '🎭',
  'biography-and-memoir': '🖋️',
  'history': '🏛️',
  'true-crime': '🔎',
  'science-and-nature': '🔬',
  'environment': '🌱',
  'technology-and-computing': '💻',
  'business-and-economics': '📊',
  'personal-finance': '🪙',
  'politics-and-society': '🏛️',
  'law': '⚖️',
  'psychology': '🧠',
  'philosophy': '💭',
  'religion-and-spirituality': '🕊️',
  'health-and-wellbeing': '🌿',
  'self-help': '🧭',
  'parenting-and-family': '🏠',
  'food-and-drink': '🍲',
  'travel-and-guides': '🗺️',
  'sport-and-outdoors': '⚽',
  'art-design-and-photography': '📷',
  'music-film-and-performing-arts': '🎬',
  'crafts-and-hobbies': '🧶',
  'home-and-garden': '🪴',
  'fashion-and-beauty': '👗',
  'education-and-textbooks': '🎓',
  'languages': '🌍',
  'reference': '📔',
  'essays-and-journalism': '📰',
  'humour': '😄',
};

class CategoryIcon extends StatelessWidget {
  const CategoryIcon(this.item, {super.key});
  final ListingChoice item;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final colour = dark ? const Color(0xffff8eb3) : const Color(0xffdf0048);
    final branch = item.path.isEmpty ? item.root : item.branch;
    if (item.root == 'books' && !item.bundle && item.path.isNotEmpty) {
      return ExcludeSemantics(child: Text(_symbols[item.leaf] ?? '📖', style: const TextStyle(fontSize: 21)));
    }
    final outline = _outlines[branch];
    if (outline != null) {
      return SvgPicture.string(
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
        '<path d="$outline" stroke="black" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.8" fill="none"/></svg>',
        width: 24,
        height: 24,
        excludeFromSemantics: true,
        colorFilter: ColorFilter.mode(colour, BlendMode.srcIn),
      );
    }
    final icon = switch (branch) {
      'bundles' => Icons.inventory_2_outlined,
      'bags' || 'wallets' => Icons.shopping_bag_outlined,
      'toys' || 'toys & games' => Icons.toys_outlined,
      'tabletop' => Icons.casino_outlined,
      'music' => Icons.album_outlined,
      'film-and-tv' || 'film & games' => Icons.movie_outlined,
      'video-games' => Icons.sports_esports_outlined,
      'school' => Icons.school_outlined,
      'baby' => Icons.child_care_outlined,
      'sportswear' => Icons.sports_soccer_outlined,
      'maternity' => Icons.pregnant_woman_outlined,
      'footwear' || 'socks' => Icons.directions_walk_outlined,
      'swimwear' => Icons.pool_outlined,
      'nightwear' => Icons.bedtime_outlined,
      'bric-a-brac' || 'home-decor' => Icons.chair_outlined,
      'stationery' => Icons.edit_outlined,
      'collectables' => Icons.collections_bookmark_outlined,
      'jewellery' => Icons.diamond_outlined,
      'travel' => Icons.luggage_outlined,
      'books' => Icons.menu_book_outlined,
      _ => Icons.checkroom_outlined,
    };
    final fallback = Icon(icon, color: colour, size: 24);
    if (item.path.isNotEmpty ||
        const {'bric-a-brac', 'film & games', 'music', 'toys & games'}.contains(item.parent.name.toLowerCase())) {
      return fallback;
    }
    return Image.asset(
      AppImages.getCategoryIcon(item.parent.name),
      width: 24,
      height: 24,
      color: colour,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}
