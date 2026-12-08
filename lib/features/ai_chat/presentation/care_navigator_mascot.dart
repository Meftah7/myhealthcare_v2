library;

import 'package:flutter/material.dart';

class MascotArt {
  const MascotArt(this.asset, this.content);

  static const double canvas = 1254;

  final String asset;
  final Rect content;

  double get aspect => content.width / content.height;

  ImageProvider provider(double height, double dpr) {
    final scale = height / content.height;
    return ResizeImage(
      AssetImage(asset),
      width: (canvas * scale * dpr).ceil(),
      policy: ResizeImagePolicy.fit,
    );
  }
}

const mascotFullBody = MascotArt(
  'assets/images/care_navigator_full_body.png',
  Rect.fromLTRB(211, 83, 1013, 1153),
);

const mascotHeadLeft = MascotArt(
  'assets/images/care_navigator_head_left.png',
  Rect.fromLTRB(0, 109, 752, 1086),
);

const mascotHeadRight = MascotArt(
  'assets/images/care_navigator_head_right.png',
  Rect.fromLTRB(470, 113, 1254, 1082),
);

class MascotImage extends StatelessWidget {
  const MascotImage(this.art, {required this.height, super.key});

  final MascotArt art;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scale = height / art.content.height;
    final canvas = MascotArt.canvas * scale;
    return SizedBox(
      width: height * art.aspect,
      height: height,
      child: Stack(
        children: [
          Positioned(
            left: -art.content.left * scale,
            top: -art.content.top * scale,
            width: canvas,
            height: canvas,
            child: Image(
              image: art.provider(
                height,
                MediaQuery.devicePixelRatioOf(context),
              ),
              fit: BoxFit.fill,
              gaplessPlayback: true,
              excludeFromSemantics: true,
            ),
          ),
        ],
      ),
    );
  }
}

class CareNavigatorAvatar extends StatelessWidget {
  const CareNavigatorAvatar({this.size = 56, super.key});

  final double size;

  static const double mascotShare = 44 / 56;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.primary,
    shape: const CircleBorder(),
    clipBehavior: Clip.antiAlias,
    child: SizedBox(
      width: size,
      height: size,
      child: Center(
        child: MascotImage(mascotFullBody, height: size * mascotShare),
      ),
    ),
  );
}
