import 'package:flutter/material.dart';
import 'package:cherry_mvp/core/utils/image_provider_helper.dart';

class _Artwork {
  const _Artwork(this.asset, [this.background = Colors.white]);

  final String asset;
  final Color background;
}

// Display copies of the reviewed catalogue artwork. A new image path falls
// back to the supplied image until its background has been reviewed.
const _catalogue = <String, _Artwork>{
  'Alzheimers_Society_Logo_2023.svg.webp': _Artwork('alzheimer_s_society'),
  'World_Animal_Protection_logo.png': _Artwork('world_animal_protection'),
  'Mind-Logo.png': _Artwork('mind'),
  'LAA logo.png': _Artwork('leicester_animal_aid'),
  'BRG logo.jpg': _Artwork('british_red_cross'),
  'british-heart-foundation-logo-1000x1000px.jpg': _Artwork('british_heart_foundation'),
  'unicef.webp': _Artwork('unicef', Color(0xFF00AEEF)),
  'WWF .png': _Artwork('wwf'),
  'RSPCA.webp': _Artwork('rspca', Color(0xFF2722F7)),
  'MCS logo.jpg': _Artwork('macmillan_cancer_support'),
  'HomeStart png.png': _Artwork('home_start'),
  'cherry_Logo-Maxqual-noCPY.png': _Artwork('cherry_cic'),
  'Maudsley-Charity-logo_Purple_RGB.webp': _Artwork('maudsley_charity', Color(0xFF9A61A5)),
  'DAlogo80ht.png': _Artwork('disaster_aid_uk_ireland'),
  'save-the-children.jpg': _Artwork('save_the_children'),
  'prostate cancer research.jpg': _Artwork('prostate_cancer_research'),
  'water aid logo.png': _Artwork('water_aid', Color(0xFFF8F0E5)),
  'shelter png.png': _Artwork('shelter'),
  'CWG logo.webp': _Artwork('cat_welfare_group', Color(0xFF282828)),
};

_Artwork? _artworkFor(String imagePath) {
  final uri = Uri.tryParse(imagePath);
  if (uri == null || uri.host != 'firebasestorage.googleapis.com') return null;
  final path = uri.pathSegments;
  if (path.length != 5 ||
      path[0] != 'v0' ||
      path[1] != 'b' ||
      path[2] != 'cherry-mvp.firebasestorage.app' ||
      path[3] != 'o' ||
      !path.last.startsWith('charities/')) {
    return null;
  }
  return _catalogue[path.last.substring('charities/'.length)];
}

class CharityLogo extends StatelessWidget {
  const CharityLogo.product({super.key, required this.imagePath}) : width = 64, height = 36, padding = 3, radius = 4;

  const CharityLogo.picker({super.key, required this.imagePath}) : width = 80, height = 80, padding = 5, radius = 12;

  final String imagePath;
  final double width;
  final double height;
  final double padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final artwork = _artworkFor(imagePath);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: artwork?.background ?? Colors.white,
        borderRadius: BorderRadius.circular(radius),
      ),
      padding: EdgeInsets.all(padding),
      child: imagePath.isEmpty
          ? null
          : ImageProviderHelper.buildImage(
              imagePath: artwork == null ? imagePath : 'assets/charity_logos/${artwork.asset}.png',
              fit: BoxFit.contain,
              errorWidget: const Icon(Icons.broken_image_outlined, color: Colors.black54),
            ),
    );
  }
}
