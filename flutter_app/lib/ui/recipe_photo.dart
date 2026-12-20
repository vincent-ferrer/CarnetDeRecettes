import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import 'app_scope.dart';
import 'theme.dart';

/// Photo d'une recette (ou un pictogramme si elle n'en a pas).
class RecipePhoto extends StatefulWidget {
  const RecipePhoto({
    super.key,
    required this.recipe,
    required this.height,
    this.width,
    this.radius = 14,
  });

  final Recipe recipe;
  final double height;
  final double? width;
  final double radius;

  @override
  State<RecipePhoto> createState() => _RecipePhotoState();
}

class _RecipePhotoState extends State<RecipePhoto> {
  Future<Uint8List?>? _future;
  String? _file;
  bool _ready = false;

  void _refresh() {
    final file = widget.recipe.photoFile;
    if (_ready && file == _file) return;
    _ready = true;
    _file = file;
    _future = file == null ? null : AppScope.of(context).photoBytes(widget.recipe);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _refresh();
  }

  @override
  void didUpdateWidget(RecipePhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    _refresh();
  }

  Widget _placeholder(AppColors c) {
    return Container(
      width: widget.width,
      height: widget.height,
      color: c.sage.withAlpha(46),
      alignment: Alignment.center,
      child: Icon(Icons.restaurant_menu, color: c.sage, size: widget.height > 80 ? 40 : 24),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final future = _future;
    final Widget content = future == null
        ? _placeholder(c)
        : FutureBuilder<Uint8List?>(
            future: future,
            builder: (context, snapshot) {
              final bytes = snapshot.data;
              if (bytes == null) return _placeholder(c);
              return Image.memory(
                bytes,
                width: widget.width,
                height: widget.height,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (context, error, stack) => _placeholder(c),
              );
            },
          );
    return ClipRRect(borderRadius: BorderRadius.circular(widget.radius), child: content);
  }
}
