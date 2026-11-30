// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math';
import 'dart:ui';

/// Input image on the canvas (device uploading).
///
/// The image copies to the data folder of the app and here only the reference is saved [localPath]
/// and its position / size / rotation in the "world."
class ImageItem {
  final String id;
  final String localPath;

  /// The centre of the item at world coordinates.
  double x;
  double y;

  /// Wide and high in world units (true dimension ratio of the image).
  double width;
  double height;

  /// Rotation in radian (time sense).
  double rotation;

  /// Index of the layer to which this image belongs (0 = default layer).
  final int layerIndex;

  /// Pinned to the page: it cannot be moved, resized, rotated or caught by the lasso until it is
  /// unlocked from its menu.
  final bool locked;

  /// The part of the source picture that is shown, as fractions of its width and height
  /// (left, top, right, bottom). Null shows all of it. The file itself is never cut.
  final Rect? crop;

  static const Rect fullCrop = Rect.fromLTRB(0, 0, 1, 1);

  ImageItem({
    required this.id,
    required this.localPath,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.rotation = 0,
    this.layerIndex = 0,
    this.locked = false,
    this.crop,
  });

  /// [v], given along the picture's own axes, turned into world axes.
  Offset _turn(Offset v) {
    if (rotation == 0) return v;
    final c = cos(rotation), s = sin(rotation);
    return Offset(v.dx * c - v.dy * s, v.dx * s + v.dy * c);
  }

  /// A world point in the picture's own axes, measured from its centre.
  Offset toLocal(Offset worldPoint) {
    final d = worldPoint - Offset(x, y);
    if (rotation == 0) return d;
    final c = cos(-rotation), s = sin(-rotation);
    return Offset(d.dx * c - d.dy * s, d.dx * s + d.dy * c);
  }

  /// A point in the picture's own axes (from its centre) as a world point.
  Offset toWorld(Offset local) => Offset(x, y) + _turn(local);

  /// The four corners as drawn (rotated): top left, top right, bottom right, bottom left.
  List<Offset> get corners => [
        toWorld(Offset(-width / 2, -height / 2)),
        toWorld(Offset(width / 2, -height / 2)),
        toWorld(Offset(width / 2, height / 2)),
        toWorld(Offset(-width / 2, height / 2)),
      ];

  /// The upright rectangle that holds the picture as drawn.
  Rect get bounds {
    if (rotation == 0) return rect;
    final c = corners;
    var r = Rect.fromPoints(c[0], c[1]);
    r = r.expandToInclude(Rect.fromPoints(c[2], c[3]));
    return r;
  }

  /// Where the resize handle sits: the drawn bottom right corner.
  Offset get resizeHandle => toWorld(Offset(width / 2, height / 2));

  /// Where the rotate handle sits: [stem] beyond the middle of the drawn top edge.
  Offset rotateHandle(double stem) => toWorld(Offset(0, -height / 2 - stem));

  /// The middle of the drawn top edge (the foot of the rotate handle's stem).
  Offset get topCenter => toWorld(Offset(0, -height / 2));

  /// The source rectangle to draw from a picture of [sourceSize] pixels.
  Rect sourceRect(Size sourceSize) {
    final c = crop ?? fullCrop;
    return Rect.fromLTRB(
      c.left * sourceSize.width,
      c.top * sourceSize.height,
      c.right * sourceSize.width,
      c.bottom * sourceSize.height,
    );
  }

  Rect get rect => Rect.fromCenter(
        center: Offset(x, y),
        width: width,
        height: height,
      );

  bool contains(Offset worldPoint) => Rect.fromCenter(
        center: Offset.zero,
        width: width,
        height: height,
      ).inflate(6).contains(toLocal(worldPoint));

  ImageItem copyWith({
    String? id,
    String? localPath,
    double? x,
    double? y,
    double? width,
    double? height,
    double? rotation,
    int? layerIndex,
    bool? locked,
    Rect? crop,
    bool clearCrop = false,
  }) =>
      ImageItem(
        id: id ?? this.id,
        localPath: localPath ?? this.localPath,
        x: x ?? this.x,
        y: y ?? this.y,
        width: width ?? this.width,
        height: height ?? this.height,
        rotation: rotation ?? this.rotation,
        layerIndex: layerIndex ?? this.layerIndex,
        locked: locked ?? this.locked,
        crop: clearCrop ? null : (crop ?? this.crop),
      );

  static Rect? _cropFrom(Object? json) {
    if (json is! List || json.length != 4 || json.any((v) => v is! num)) return null;
    final v = [for (final n in json) (n as num).toDouble().clamp(0.0, 1.0)];
    // A crop that is empty or turned inside out would draw nothing: show the whole picture.
    if (v[2] - v[0] < 0.01 || v[3] - v[1] < 0.01) return null;
    final r = Rect.fromLTRB(v[0], v[1], v[2], v[3]);
    return r == fullCrop ? null : r;
  }

  factory ImageItem.fromJson(Map<String, dynamic> json) => ImageItem(
        id: json['id'] as String,
        localPath: json['path'] as String,
        x: (json['x'] as num).toDouble(),
        y: (json['y'] as num).toDouble(),
        width: (json['w'] as num).toDouble(),
        height: (json['h'] as num).toDouble(),
        rotation: (json['rotation'] as num?)?.toDouble() ?? 0,
        layerIndex: (json['layer'] as num?)?.toInt() ?? 0,
        locked: json['locked'] == true,
        crop: _cropFrom(json['crop']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'path': localPath,
        'x': x,
        'y': y,
        'w': width,
        'h': height,
        if (rotation != 0) 'rotation': rotation,
        if (layerIndex != 0) 'layer': layerIndex,
        if (locked) 'locked': true,
        if (crop != null) 'crop': [crop!.left, crop!.top, crop!.right, crop!.bottom],
      };
}
