import 'package:flutter/material.dart';
import 'package:cherry_mvp/core/utils/image_provider_helper.dart';
import 'logo_edge_colour.dart';

class _Artwork {
  const _Artwork(this.asset, [this.background = Colors.white]);

  final String asset;
  final Color background;
}

// Display copies of the reviewed catalogue artwork. A new image path falls
// back to the supplied image and its sampled edge colour.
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

String resolveCharityLogoPath(String imagePath) {
  final artwork = _artworkFor(imagePath);
  return artwork == null ? imagePath : 'assets/charity_logos/${artwork.asset}.png';
}

class CharityLogo extends StatelessWidget {
  const CharityLogo.product({super.key, required this.imagePath}) : _isPicker = false;

  const CharityLogo.picker({super.key, required this.imagePath}) : _isPicker = true;

  final String imagePath;
  final bool _isPicker;

  @override
  Widget build(BuildContext context) {
    final artwork = _artworkFor(imagePath);
    final path = resolveCharityLogoPath(imagePath);
    final child = path.isEmpty
        ? null
        : ImageProviderHelper.buildImage(
            imagePath: path,
            fit: BoxFit.contain,
            frameBuilder: (_, child, frame, _) => frame == null ? const SizedBox.expand() : child,
            errorWidget: const Icon(Icons.broken_image_outlined, color: Colors.black54),
          );

    Widget badge(Color background) {
      final logo = Container(
        decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(_isPicker ? 12 : 4)),
        padding: EdgeInsets.all(_isPicker ? 5 : 4),
        child: child,
      );
      if (_isPicker) return SizedBox.square(dimension: 80, child: logo);
      // Keep the product's tap area stable while the background fits the artwork.
      return SizedBox(width: 64, height: 36, child: Center(child: logo));
    }

    if (artwork != null || path.isEmpty) return badge(artwork?.background ?? Colors.white);
    return _AutomaticLogoFill(key: ValueKey(path), image: ImageProviderHelper.getImageProvider(path), badge: badge);
  }
}

class _AutomaticLogoFill extends StatefulWidget {
  const _AutomaticLogoFill({super.key, required this.image, required this.badge});

  final ImageProvider image;
  final Widget Function(Color) badge;

  @override
  State<_AutomaticLogoFill> createState() => _AutomaticLogoFillState();
}

class _AutomaticLogoFillState extends State<_AutomaticLogoFill> {
  // Share the sample for as long as Flutter caches this decoded image.
  static final _samples = Expando<Future<Color>>();
  ImageStream? _stream;
  late final _listener = ImageStreamListener(_onFrame, onError: (Object _, StackTrace? _) => _stopListening());
  bool _listening = false;
  Color _background = Colors.white;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stream = widget.image.resolve(createLocalImageConfiguration(context));
    if (stream.key == _stream?.key) return;
    _stopListening();
    _background = Colors.white;
    _stream = stream;
    _listening = true;
    stream.addListener(_listener);
  }

  void _stopListening() {
    if (!_listening) return;
    _listening = false;
    _stream!.removeListener(_listener);
  }

  Future<void> _onFrame(ImageInfo frame, bool synchronousCall) async {
    final stream = _stream!;
    final key = stream.key;
    final sample = _samples[key] ??= sampleLogoEdgeColour(frame.image);
    frame.dispose();
    _stopListening();
    final colour = await sample;
    if (mounted && identical(stream, _stream) && _background != colour) {
      setState(() => _background = colour);
    }
  }

  @override
  void dispose() {
    _stopListening();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.badge(_background);
}
